%-------------------------------------------------------------------------------%
% PPP班イチゴ                                                         %
%                                                                               %
% メインプログラム                                                        %
% 保存するファイル名を確認すること
%-------------------------------------------------------------------------------%
if exist('main_mix_ini','var')
    main_mix_ini_input = main_mix_ini;
else
    main_mix_ini_input = '';
end
if exist('main_mix_overrides','var')
    main_mix_overrides_input = main_mix_overrides;
else
    main_mix_overrides_input = struct();
end

clearvars -except main_mix_ini_input main_mix_overrides_input
clc

addpath('./G-RitZ_toolbox');
addpath('./LAMBDA');
addpath('./mat');

cd('./INI/');
if isempty(main_mix_ini_input)
    main_mix_ini_input = getenv('MAIN_MIX_INI');
end

if isempty(main_mix_ini_input)
    inifile=input('初期設定ファイル名を拡張子なしで入力して下さい>> \n','s');
else
    inifile = char(main_mix_ini_input);
    fprintf('INI file: %s\n', inifile);
end
eval(inifile);
cd ..

if isstruct(main_mix_overrides_input) && ~isempty(fieldnames(main_mix_overrides_input))
    [est_prm, bias, biasmode, satcomb_mode] = apply_main_mix_overrides( ...
        est_prm, bias, biasmode, satcomb_mode, main_mix_overrides_input);
end

set_global;
% global message
% %衛星間一重差計算
% DD_Carrier_time_test6; 
% 
% save('./mat/Base6A.mat');
% 
% if ~biasmode
%     load('./mat/bias/u2KKK4_bias.mat');
%     clearvars -except satcomb subbias;
%     load('./mat/Base6A.mat');
% end
% 
% %提案手法計算
% KKK4; 
% if biasmode
%     save('./mat/bias/u2KKK4_bias.mat');
% else
%     save('./mat/u2KKK4.mat');
% end
% load RTK202305.mat

orgxyz = est_prm.orgxyz;                                        % ENU原点をセット
rejG = est_prm.reject.G;                                        % 除外するGPS衛星をセット
[Eph, Ion, put, freq] = read_eph(est_prm);                      % エフェメリスを読み取り
[fido, Head] = rinexo_hread3(est_prm.file.rovobs);              % ヘッダ部分を読み取り

x = [0; 0; 0];                                                  % 初期値セット
x_SD = [0; 0; 0];                                                  % 初期値セット
b = 0;

epoch=0;

if est_prm.gps; dimsat=32; end
if est_prm.qzs; dimsat=307;end


ResultKF = NaN(Head.totalEpoch,3);
ResultKFnorm = NaN(Head.totalEpoch,1);

% ===== バイアス補正なしKF積算位置：事前確保 =====
uk_nobias = NaN(3, Head.totalEpoch);
Result.lspp.pos_KF_nobias = NaN(Head.totalEpoch, 3);

Single_enu = NaN(Head.totalEpoch, 3);
SatCount_C1 = NaN(Head.totalEpoch, 1);
SatCount_C2 = NaN(Head.totalEpoch, 1);
SatCount_L1 = NaN(Head.totalEpoch, 1);
SatCount_L2 = NaN(Head.totalEpoch, 1);
RefSatEpoch = NaN(Head.totalEpoch, 1);

base_ref = est_prm.coord.refpos(:);
refpos   = est_prm.coord.rovpos(:);

if biasmode
    satcomb=zeros(dimsat+4,100);
end

global message

if isempty(est_prm.stime)                                       % 開始時刻を設定
    time_s = Head.firstObsTime;
else
    time_s = set_time_struct(est_prm.stime);
end

if isempty(est_prm.etime)                                       % 終了時刻を設定
    time_e = Head.lastObsTime;
else
    time_e = set_time_struct(est_prm.etime);
end

while 1
    Rnx = rinexo_dread3(fido, Head);                            % データを1エポック分読み取り

    % end 判定
    %--------------------------------------------
    if isempty(Rnx)                                             % エポックデータが読込まれなかった場合演算終了
        break;
    elseif tdiff(time_e, Rnx.time) < 0                          % エポック時刻(Rnx.time)が終了指定時刻(time_s)に到達したら演算終了
        break;
    end
    
    %--- start 判定
    %--------------------------------------------
    if tdiff(time_s, Rnx.time) > 0                              % エポック時刻(Rnx.time)が開始指定時刻(time_s)に到達したら演算開始
        continue;
    end

    epoch = epoch + 1;

%     if epoch==1
%         xA=[];
%     else
%         x=pos_SDA(epoch-1,:)';
%         x_SD=pos_SDA(epoch-1,:)';
%         xA=pos_SDA(epoch-1,:)';
%     end

    [datastore, x, x_SD, xA, x_SDA, b, all_ele]=PPSSSD(est_prm, Rnx, Eph, epoch, dimsat, [], x, x_SD, b, []);
    % ===== 単独測位結果をENUで保存 =====
    if epoch == 1
        single_orgxyz = x_SDA;
    end

    Single_enu(epoch,:) = xyz2enu(x_SDA, single_orgxyz)';

    if epoch==1
        pos_SDA(epoch,1:3)=x_SDA';
        orgxyz_DD=(pos_SDA(1,1:3))'; %1エポック目の座標
%     else
%         pos_SDA(epoch,1:3)=x_SDA';
    end

    ref_sat=mode(all_ele);

    %     new_SD_2{epoch,1} = NaN(32,8); %[1:仰角　2:衛星座標x 3:y座標 4:z座標 5:コード1　6:衛星時計誤差 7:衛星と受信機のノルム(c1) ★8:使用衛星番号]
    %     new_SD_2{epoch,2} = NaN(32,8); %[1:仰角　2:衛星座標x 3:y座標 4:z座標 5:コード2　6:衛星時計誤差 7:衛星と受信機のノルム(c2) ★8:使用衛星番号]
    %     new_SD_5{epoch,1} = NaN(32,9); %[1:仰角　2:衛星座標x　3:y 4:z 5:L1 6:衛星時計誤差 7:衛星と受信機のノルム(L1) ★8:衛星番号 9:整数値バイアス]
    %     new_SD_5{epoch,2} = NaN(32,9); %[1:仰角　2:衛星座標x　3:y 4:z 5:L2 6:衛星時計誤差 7:衛星と受信機のノルム(L2) ★8:衛星番号 9:整数値バイアス]
    %
    %     new_SD_3{epoch,1} = NaN(32,4); %[1:コード衛星間差rho　2:衛星時計誤差 3:衛星と受信機のノルム(rho1) ★4:基準衛星以外の衛星番号(rho1)]
    %     new_SD_3{epoch,2} = NaN(32,4); %[1:コード衛星間差rho2　2:衛星時計誤差2 3:衛星と受信機のノルム(rho2) ★4:基準衛星以外の衛星番号(rho2)]
    %     new_SD_4{epoch,1} = NaN(32,4); %[1:搬送波位相L1　2:衛星時計誤差 3:衛星と受信機のノルム(L1) ★4:基準衛星以外の衛星番号(L1)]
    %     new_SD_4{epoch,2} = NaN(32,4); %[1:搬送波位相L2　2:衛星時計誤差2 3:衛星と受信機のノルム(L2) ★4:基準衛星以外の衛星番号(L2)]
    %
    %     new_SD_6{epoch,1} = NaN(32,4); %KF付き二重差計算用のnew_SD_3
    %     new_SD_6{epoch,2} = NaN(32,4);
    %     new_SD_7{epoch,1} = NaN(32,4); %KF付き二重差計算用のnew_SD_4
    %     new_SD_7{epoch,2} = NaN(32,4);


    new_SD_2a{epoch,1} = datastore{1,1}; %[1:仰角　2:衛星座標x 3:y座標 4:z座標 5:コード1　6:衛星時計誤差 7:衛星と受信機のノルム(c1) ★8:使用衛星番号]
    new_SD_2a{epoch,2} = datastore{1,2}; %[1:仰角　2:衛星座標x 3:y座標 4:z座標 5:コード2　6:衛星時計誤差 7:衛星と受信機のノルム(c2) ★8:使用衛星番号]
    new_SD_5a{epoch,1} = datastore{2,1}; %[1:仰角　2:衛星座標x　3:y 4:z 5:L1 6:衛星時計誤差 7:衛星と受信機のノルム(L1) ★8:衛星番号 9:整数値バイアス]
    new_SD_5a{epoch,2} = datastore{2,2}; %[1:仰角　2:衛星座標x　3:y 4:z 5:L2 6:衛星時計誤差 7:衛星と受信機のノルム(L2) ★8:衛星番号 9:整数値バイアス]

    new_SD_3a{epoch,1} = datastore{3,1}; %[1:コード衛星間差rho　2:衛星時計誤差 3:衛星と受信機のノルム(rho1) ★4:基準衛星以外の衛星番号(rho1)]
    new_SD_3a{epoch,2} = datastore{3,2}; %[1:コード衛星間差rho2　2:衛星時計誤差2 3:衛星と受信機のノルム(rho2) ★4:基準衛星以外の衛星番号(rho2)]
    new_SD_4a{epoch,1} = datastore{4,1}; %[1:搬送波位相L1　2:衛星時計誤差 3:衛星と受信機のノルム(L1) ★4:基準衛星以外の衛星番号(L1)]
    new_SD_4a{epoch,2} = datastore{4,2}; %[1:搬送波位相L2　2:衛星時計誤差2 3:衛星と受信機のノルム(L2) ★4:基準衛星以外の衛星番号(L2)]

    new_SD_6a{epoch,1} = datastore{5,1}; %KF付き二重差計算用のnew_SD_3
    new_SD_6a{epoch,2} = datastore{5,2};
    new_SD_7a{epoch,1} = datastore{6,1}; %KF付き二重差計算用のnew_SD_4
    new_SD_7a{epoch,2} = datastore{6,2};


    SDprn{epoch,1}=rmmissing(new_SD_2a{epoch,1}(:,8))';
    SDprn{epoch,2}=rmmissing(new_SD_2a{epoch,2}(:,8))';
    SDprn{epoch,3}=rmmissing(new_SD_5a{epoch,1}(:,8))';
    SDprn{epoch,4}=rmmissing(new_SD_5a{epoch,2}(:,8))';
    SatCount_C1(epoch,1) = length(SDprn{epoch,1});
    SatCount_C2(epoch,1) = length(SDprn{epoch,2});
    SatCount_L1(epoch,1) = length(SDprn{epoch,3});
    SatCount_L2(epoch,1) = length(SDprn{epoch,4});
    RefSatEpoch(epoch,1) = ref_sat;

    %SDprnで各観測量で観測された衛星は操作して表示すること
    s1=sprintf("%7d | ",epoch);
    s2=sprintf("%4d %02d %02d %02d:%02d:%06.3f | ",Rnx.time.ymdhms);
    s3=sprintf("%2d | ",length(SDprn{epoch,1}));
    s4=sprintf("PRN: ");
    s5=sprintf("%2d  ",sort(SDprn{epoch,1}));
    s6=sprintf(" |ref_sat: %3d| ",ref_sat);
    s=strcat(s1,s2,s3,s4,s5,s6);
    message = '';
    fprintf("%s\n", s);

    if epoch~=1
        %epoch k-1とkの観測量を用いてプログラム回す
        EE=epoch-1;%epoch-epochの計算でできた新しい行列はこれで表現している．

        rho_dtsv_tr_DD_nan{EE,1}=new_SD_3a{epoch-1,1}-new_SD_3a{epoch,1};
        rho2_dtsv_tr_DD_nan{EE,1}=new_SD_3a{epoch-1,2}-new_SD_3a{epoch,2};
        L1_dtsv_tr_DD_nan{EE,1}=new_SD_4a{epoch-1,1}-new_SD_4a{epoch,1};
        L2_dtsv_tr_DD_nan{EE,1}=new_SD_4a{epoch-1,2}-new_SD_4a{epoch,2};

        [prnc1,indexxa1,indexxb1]=intersect(new_SD_3a{epoch-1,1}(:,4),new_SD_3a{epoch,1}(:,4));
        [prnc2,indexxa2,indexxb2]=intersect(new_SD_3a{epoch-1,2}(:,4),new_SD_3a{epoch,2}(:,4));
        [prn,indexa1,indexb1]=intersect(new_SD_4a{epoch-1,1}(:,4),new_SD_4a{epoch,1}(:,4));
        [prn2,indexa2,indexb2]=intersect(new_SD_4a{epoch-1,2}(:,4),new_SD_4a{epoch,2}(:,4));

        %------------★rho★とNaNの数を合わせるための道具--------------------------------------------
        NaN_fit{EE,1}=ismissing(rho_dtsv_tr_DD_nan{EE,1}(:,1));
        NaN_fit_1{EE,1}=double(NaN_fit{EE,1});
        NaN_fit_2{EE,1}=standardizeMissing(NaN_fit_1{EE,1}(:,1),1);     %次元が合わない場合NaN_fit_2を足す

        %------------★rho2★とNaNの数を合わせるための道具--------------------------------------------
        NaN_fit_3{EE,1}=ismissing(rho2_dtsv_tr_DD_nan{EE,1}(:,1));
        NaN_fit_4{EE,1}=double(NaN_fit_3{EE,1});
        NaN_fit_5{EE,1}=standardizeMissing(NaN_fit_4{EE,1}(:,1),1);     %次元が合わない場合NaN_fit_5を足す

        %------------★L1★とNaNの数を合わせるための道具--------------------------------------------
        NaN_fit_6{EE,1}=ismissing(L1_dtsv_tr_DD_nan{EE,1}(:,1));
        NaN_fit_7{EE,1}=double(NaN_fit_6{EE,1});
        NaN_fit_8{EE,1}=standardizeMissing(NaN_fit_7{EE,1}(:,1),1);     %次元が合わない場合NaN_fit_8を足す

        %------------★L2★とNaNの数を合わせるための道具--------------------------------------------
        NaN_fit_9{EE,1}=ismissing(L2_dtsv_tr_DD_nan{EE,1}(:,1));
        NaN_fit_10{EE,1}=double(NaN_fit_9{EE,1});
        NaN_fit_11{EE,1}=standardizeMissing(NaN_fit_10{EE,1}(:,1),1);     %次元が合わない場合NaN_fit_11を足す

        %------------★衛星座標★とNaNの数を合わせる--------------------------------------------------
        satxyz_SD_nan{EE,1}(:,1:3) = new_SD_2a{epoch,1}(:,2:4)+NaN_fit_2{EE,1};
        satxyz2_SD_nan{EE,1}(:,1:3) = new_SD_2a{epoch,2}(:,2:4)+NaN_fit_5{EE,1};
        satxyz_SD_nan_L1{EE,1}(:,1:3) = new_SD_5a{epoch,1}(:,2:4)+NaN_fit_8{EE,1};
        satxyz_SD_nan_L2{EE,1}(:,1:3) = new_SD_5a{epoch,2}(:,2:4)+NaN_fit_11{EE,1};
        
%         presatxyz_SD_nan{EE,1}(:,1:3) = new_SD_2a{epoch-1,1}(:,2:4)+NaN_fit_2{EE,1};
%         presatxyz2_SD_nan{EE,1}(:,1:3) = new_SD_2a{epoch-1,2}(:,2:4)+NaN_fit_5{EE,1};
%         presatxyz_SD_nan_L1{EE,1}(:,1:3) = new_SD_5a{epoch-1,1}(:,2:4)+NaN_fit_8{EE,1};
%         presatxyz_SD_nan_L2{EE,1}(:,1:3) = new_SD_5a{epoch-1,2}(:,2:4)+NaN_fit_11{EE,1};        

        satxyz_SD{EE,1}(:,1:3)=rmmissing(satxyz_SD_nan{EE,1}(:,1:3));
        satxyz2_SD{EE,1}(:,1:3)=rmmissing(satxyz2_SD_nan{EE,1}(:,1:3));
        satxyz_SD_L1{EE,1}(:,1:3)=rmmissing(satxyz_SD_nan_L1{EE,1}(:,1:3));
        satxyz_SD_L2{EE,1}(:,1:3)=rmmissing(satxyz_SD_nan_L2{EE,1}(:,1:3));

%         presatxyz_SD{EE,1}(:,1:3)=rmmissing(presatxyz_SD_nan{EE,1}(:,1:3));
%         presatxyz2_SD{EE,1}(:,1:3)=rmmissing(presatxyz2_SD_nan{EE,1}(:,1:3));
%         presatxyz_SD_L1{EE,1}(:,1:3)=rmmissing(presatxyz_SD_nan_L1{EE,1}(:,1:3));
%         presatxyz_SD_L2{EE,1}(:,1:3)=rmmissing(presatxyz_SD_nan_L2{EE,1}(:,1:3));
        %-----------------------rho_DD--------------------------------------------------------
        rho_DD_nan{EE,1}(:,1)=rho_dtsv_tr_DD_nan{EE,1}(:,1);
        rho_DD = rho_DD_nan{EE,1}(~isnan(rho_DD_nan{EE,1}));            %rho_DD　NaN行削除
        %-----------------------rho2_DD--------------------------------------------------------
        rho2_DD_nan{EE,1}(:,1)=rho2_dtsv_tr_DD_nan{EE,1}(:,1);
        rho2_DD = rho2_DD_nan{EE,1}(~isnan(rho2_DD_nan{EE,1}));            %rho2_DD　NaN行削除
        % ----------------------L1_DD---------------------------------------------------------
        L1_DD_nan{EE,1}(:,1) = L1_dtsv_tr_DD_nan{EE,1}(:,1);
        L1_DD = L1_DD_nan{EE,1}(~isnan(L1_DD_nan{EE,1}));
        % ----------------------L2_DD---------------------------------------------------------
        L2_DD_nan{EE,1}(:,1) = L2_dtsv_tr_DD_nan{EE,1}(:,1);
        L2_DD = L2_DD_nan{EE,1}(~isnan(L2_DD_nan{EE,1}));

        %--------------------R(観測雑音の分散)------------------------------------------------------
        %    R_DD = eye(length(rho_DD)+length(L1_DD));                                             % 重み行列なし    ->単位行列セット
        R_DD = blkdiag(R_code1*eye(length(rho_DD)), R_code2*eye(length(rho2_DD)), R_carrier*eye(length(L1_DD)+length(L2_DD)));
        %   R_DD = blkdiag(eye(length(rho_DD)), eye(length(rho2_DD)), eye(length(L1_DD)), eye(length(L2_DD)));

        %---------------trの準備-----------------------------------------------------
        tr_DD_A_p=norm((pos_SDA(epoch-1,1:3))-(new_SD_2a{epoch,1}(ref_sat,2:4)));      %★①x_SDと後半エポックのノルム
        tr_DD2_A_p=norm((pos_SDA(epoch-1,1:3))-(new_SD_2a{epoch,2}(ref_sat,2:4)));
        tr_DD_A_p_L1=norm((pos_SDA(epoch-1,1:3))-(new_SD_5a{epoch,1}(ref_sat,2:4)));
        tr_DD_A_p_L2=norm((pos_SDA(epoch-1,1:3))-(new_SD_5a{epoch,2}(ref_sat,2:4)));

        %---------------k-1のときの幾何学的距離--------------------------------------
        pretr_DD_A_p=norm(pos_SDA(epoch-1,1:3)-new_SD_2a{epoch-1,1}(ref_sat,2:4));
        pretr_DD2_A_p=norm(pos_SDA(epoch-1,1:3)-new_SD_2a{epoch-1,2}(ref_sat,2:4));
        pretr_DD_A_p_L1=norm(pos_SDA(epoch-1,1:3)-new_SD_5a{epoch-1,1}(ref_sat,2:4));
        pretr_DD_A_p_L2=norm(pos_SDA(epoch-1,1:3)-new_SD_5a{epoch-1,2}(ref_sat,2:4));
        

        for i=1:dimsat
            tr_DD_A_q_nan_1(i,:)=norm(( pos_SDA(epoch-1,1:3))-(satxyz_SD_nan{EE,1}(i,1:3))); %★②nanあり
            tr_DD2_A_q_nan_1(i,:)=norm(( pos_SDA(epoch-1,1:3))-(satxyz2_SD_nan{EE,1}(i,1:3))); %★②nanあり
            tr_DD_A_q_nan_1_L1(i,:)=norm(( pos_SDA(epoch-1,1:3))-(satxyz_SD_nan_L1{EE,1}(i,1:3))); %★②nanあり
            tr_DD_A_q_nan_1_L2(i,:)=norm(( pos_SDA(epoch-1,1:3))-(satxyz_SD_nan_L2{EE,1}(i,1:3))); %★②nanあり


            pretr_DD_A_q_nan_1(i,:)=norm(pos_SDA(epoch-1,1:3)-new_SD_2a{epoch-1,1}(i,2:4)); %★②nanあり
            pretr_DD2_A_q_nan_1(i,:)=norm(pos_SDA(epoch-1,1:3)-new_SD_2a{epoch-1,2}(i,2:4)); %★②nanあり
            pretr_DD_A_q_nan_1_L1(i,:)=norm(pos_SDA(epoch-1,1:3)-new_SD_5a{epoch-1,1}(i,2:4)); %★②nanあり
            pretr_DD_A_q_nan_1_L2(i,:)=norm(pos_SDA(epoch-1,1:3)-new_SD_5a{epoch-1,2}(i,2:4)); %★②nanあり

        end
        tr_DD_A_q_nan=tr_DD_A_q_nan_1+NaN_fit_2{EE,1};                         %追加
        tr_DD2_A_q_nan=tr_DD2_A_q_nan_1+NaN_fit_5{EE,1};                         %追加
        tr_DD_A_q_nan_L1=tr_DD_A_q_nan_1_L1+NaN_fit_8{EE,1};                         %追加
        tr_DD_A_q_nan_L2=tr_DD_A_q_nan_1_L2+NaN_fit_11{EE,1};                         %追加

        pretr_DD_A_q_nan=pretr_DD_A_q_nan_1+NaN_fit_2{EE,1};                         %追加
        pretr_DD2_A_q_nan=pretr_DD2_A_q_nan_1+NaN_fit_5{EE,1};                         %追加
        pretr_DD_A_q_nan_L1=pretr_DD_A_q_nan_1_L1+NaN_fit_8{EE,1};                         %追加
        pretr_DD_A_q_nan_L2=pretr_DD_A_q_nan_1_L2+NaN_fit_11{EE,1};                         %追加


        tr_DD_A_q=rmmissing(tr_DD_A_q_nan);                                                           %★②
        tr_DD2_A_q=rmmissing(tr_DD2_A_q_nan);
        tr_DD_A_q_L1=rmmissing(tr_DD_A_q_nan_L1);                                                           %★②
        tr_DD_A_q_L2=rmmissing(tr_DD_A_q_nan_L2);
        
%         pretr_DD_A_q=rmmissing(pretr_DD_A_q_nan);                                                           %★②
%         pretr_DD2_A_q=rmmissing(pretr_DD2_A_q_nan);
%         pretr_DD_A_q_L1=rmmissing(pretr_DD_A_q_nan_L1);                                                           %★②
%         pretr_DD_A_q_L2=rmmissing(pretr_DD_A_q_nan_L2);

        tr_DD_p=(pos_SDA(epoch-1,1:3)-new_SD_2a{epoch,1}(ref_sat,2:4))./tr_DD_A_p;    %③
        tr_DD2_p=(pos_SDA(epoch-1,1:3)-new_SD_2a{epoch,2}(ref_sat,2:4))./tr_DD2_A_p;
        tr_DD_p_L1=(pos_SDA(epoch-1,1:3)-new_SD_5a{epoch,1}(ref_sat,2:4))./tr_DD_A_p_L1;    %③
        tr_DD_p_L2=(pos_SDA(epoch-1,1:3)-new_SD_5a{epoch,2}(ref_sat,2:4))./tr_DD_A_p_L2;
        
%         %(k-1)のときのtr_DD_p
%         pretr_DD_p=(pos_SDA(epoch-1,1:3)-new_SD_2a{epoch-1,1}(ref_sat,2:4))./pretr_DD_A_p;    %③
%         pretr_DD2_p=(pos_SDA(epoch-1,1:3)-new_SD_2a{epoch-1,2}(ref_sat,2:4))./pretr_DD2_A_p;
%         pretr_DD_p_L1=(pos_SDA(epoch-1,1:3)-new_SD_5a{epoch-1,1}(ref_sat,2:4))./pretr_DD_A_p_L1;    %③
%         pretr_DD_p_L2=(pos_SDA(epoch-1,1:3)-new_SD_5a{epoch-1,2}(ref_sat,2:4))./pretr_DD_A_p_L2;        

        for j=1:length(tr_DD_A_q)
            tr_DD_q(j,:)=(pos_SDA(epoch-1,1:3)-satxyz_SD{EE,1}(j,1:3))./tr_DD_A_q(j,1);    %④
%             pretr_DD_q(j,:)=(pos_SDA(epoch-1,1:3)-presatxyz_SD{EE,1}(j,1:3))./pretr_DD_A_q(j,1);    %④
        end
        for j=1:length(tr_DD2_A_q)
            tr_DD2_q(j,:)=(pos_SDA(epoch-1,1:3)-satxyz2_SD{EE,1}(j,1:3))./tr_DD2_A_q(j,1);    %④
%             pretr_DD2_q(j,:)=(pos_SDA(epoch-1,1:3)-presatxyz2_SD{EE,1}(j,1:3))./pretr_DD2_A_q(j,1);    %④
        end

        for j=1:length(tr_DD_A_q_L1)
            tr_DD_q_L1(j,:)=(pos_SDA(epoch-1,1:3)-satxyz_SD_L1{EE,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④
%             pretr_DD_q_L1(j,:)=(pos_SDA(epoch-1,1:3)-presatxyz_SD_L1{EE,1}(j,1:3))./pretr_DD_A_q_L1(j,1);    %④
        end
        for j=1:length(tr_DD_A_q_L2)
            tr_DD_q_L2(j,:)=(pos_SDA(epoch-1,1:3)-satxyz_SD_L2{EE,1}(j,1:3))./tr_DD_A_q_L2(j,1);    %④
%             pretr_DD_q_L2(j,:)=(pos_SDA(epoch-1,1:3)-presatxyz_SD_L2{EE,1}(j,1:3))./pretr_DD_A_q_L2(j,1);    %④
        end

        
        for k=1:dimsat
            tr_DD_nan(k,1)=pretr_DD_A_p-pretr_DD_A_q_nan(k,1)-tr_DD_A_p+tr_DD_A_q_nan(k,1);  %⑤
            tr_DD2_nan(k,1)=pretr_DD2_A_p-pretr_DD2_A_q_nan(k,1)-tr_DD2_A_p+tr_DD2_A_q_nan(k,1);  %⑤
            tr_DD_nan_L1(k,1)=pretr_DD_A_p_L1-pretr_DD_A_q_nan_L1(k,1)-tr_DD_A_p_L1+tr_DD_A_q_nan_L1(k,1);  %⑤
            tr_DD_nan_L2(k,1)=pretr_DD_A_p_L2-pretr_DD_A_q_nan_L2(k,1)-tr_DD_A_p_L2+tr_DD_A_q_nan_L2(k,1);

%             tr_DD_nan(k,1)=new_SD_6a{epoch-1,1}(k,3)-tr_DD_A_p+tr_DD_A_q_nan(k,1);  %⑤
%             tr_DD2_nan(k,1)=new_SD_6a{epoch-1,2}(k,3)-tr_DD2_A_p+tr_DD2_A_q_nan(k,1);  %⑤
%             tr_DD_nan_L1(k,1)=new_SD_7a{epoch-1,1}(k,3)-tr_DD_A_p_L1+tr_DD_A_q_nan_L1(k,1);  %⑤
%             tr_DD_nan_L2(k,1)=new_SD_7a{epoch-1,2}(k,3)-tr_DD_A_p_L2+tr_DD_A_q_nan_L2(k,1);
% %             h_nan_L1(k,1)=new_SD_7a{epoch-1,1}(k,3)-new_SD_7a{epoch,1}(k,3);
% %             h_nan_L2(k,1)=new_SD_7a{epoch-1,2}(k,3)-new_SD_7a{epoch,2}(k,3);
        end
        tr_DD=rmmissing(tr_DD_nan);
        tr_DD2=rmmissing(tr_DD2_nan);
        tr_DD_L1=rmmissing(tr_DD_nan_L1);
        tr_DD_L2=rmmissing(tr_DD_nan_L2);

        %H_DD（エポック間偏微分係数）の準備,整数値バイアスなし-----------
        H_DD_rho = zeros(length(prnc1),3);
        H_DD_rho(:,1:3) = -tr_DD_p+tr_DD_q;
        H_DD2_rho = zeros(length(prnc2),3);
        H_DD2_rho(:,1:3) = -tr_DD2_p+tr_DD2_q;
        H_DD_L1 = zeros(length(prn),3);
        H_DD_L1(:,1:3) = -tr_DD_p_L1+tr_DD_q_L1;
        H_DD_L2 = zeros(length(prn2),3);
        H_DD_L2(1:length(prn2),1:3) = -tr_DD_p_L2+tr_DD_q_L2;

        H_rho=[H_DD_rho; H_DD2_rho];
        H_L=[H_DD_L1; H_DD_L2];

        H_DD=[H_rho;H_L];
        


        %H_DD(k-1)
%         h_DD_rho = zeros(length(prnc1),3);
%         h_DD_rho(:,1:3) = -pretr_DD_p+pretr_DD_q;
%         h_DD2_rho = zeros(length(prnc2),3);
%         h_DD2_rho(:,1:3) = -pretr_DD2_p+pretr_DD2_q;
%         h_DD_L1 = zeros(length(prn),3);
%         h_DD_L1(:,1:3) = -pretr_DD_p_L1+pretr_DD_q_L1;
%         h_DD_L2 = zeros(length(prn2),3);
%         h_DD_L2(1:length(prn2),1:3) = -pretr_DD_p_L2+pretr_DD_q_L2;
% 
%         h_rho=[h_DD_rho; h_DD2_rho];
%         h_L=[h_DD_L1; h_DD_L2];
% 
%         h_DD=[h_rho;h_L];        

        %エポック間観測量の準備--------------------
        yc1=rho_DD-tr_DD;
        yL1=L1_DD-tr_DD_L1;
        yc2=rho2_DD-tr_DD2;
        yL2=L2_DD-tr_DD_L2;
        yc=[yc1;yc2];
        yL=[yL1;yL2];
        ykf=[yc;yL];

        %観測量の数合わせチェック（テスト段階のため今は動かない）
        if satcomb_mode
            [prni,a,bb]=intersect(prnc1,prn);
            H_DD_rho=H_DD_rho(a,:);
            H_DD_L1=H_DD_L1(bb,:);
            yc1=yc1(a);
            yL1=yL1(bb);

            [prnii,c,d]=intersect(prnc2,prn2);
            H_DD2_rho=H_DD2_rho(c,:);
            H_DD_L2=H_DD_L2(d,:);
            yc2=yc2(c);
            yL2=yL2(d);

            [prnc,i,ii]=intersect(prni,prnii);
            H_DD_rho=H_DD_rho(i,:);
            H_DD_L1=H_DD_L1(i,:);
            yc1=yc1(i);
            yL1=yL1(i);
            H_DD2_rho=H_DD2_rho(ii,:);
            H_DD_L2=H_DD_L2(ii,:);
            yc2=yc2(ii);
            yL2=yL2(ii);

            prnc1=prnc;
            prn=prnc;
            prnc2=prnc;
            prn2=prnc;

            H_rho=[H_DD_rho; H_DD2_rho];
            H_L=[H_DD_L1; H_DD_L2];
            H_DD=[H_rho;H_L];

            R_DD = blkdiag(R_code1*eye(length(prnc1)), R_code2*eye(length(prnc2)), R_carrier*eye(length(prn)+length(prn2)));

            yc=[yc1;yc2];
            yL=[yL1;yL2];
            ykf=[yc;yL];
        end


        %前の値格納---
        Pp_o=Pp;
        xp_o=xp;
        %-------

%         if RTbiasmode
%             if EE==1    %初期値設定
%                 c1bias=zeros(1,32);
%                 L1bias=zeros(1,32);
%                 c2bias=zeros(1,32);
%                 L2bias=zeros(1,32);
% 
%                 c1bias(prnc1)=0;
%                 L1bias(prn)=0;
%                 c2bias(prnc2)=0;
%                 L2bias(prn2)=0;
% 
%                 H_c1b=zeros(length(prnc1),32);
%                 H_L1b=zeros(length(prn),32);
%                 H_c2b=zeros(length(prnc2),32);
%                 H_L2b=zeros(length(prn2),32);
%             end
% 
%             for k=1:length(prnc1)
%                 H_c1b(k,prnc1(k))=1;
%             end
%             for k=1:length(prn)
%                 H_L1b(k,prn(k))=1;
%             end
%             for k=1:length(prnc2)
%                 H_c2b(k,prnc2(k))=1;
%             end
%             for k=1:length(prn2)
%                 H_L2b(k,prn2(k))=1;
%             end
% 
%             H_b=blkdiag(H_c1b,H_L1b,H_c2b,H_L2b);
% 
%             Pp_c1b=0.01*eye(32);
%             Pp_L1b=0.01*eye(32);
%             Pp_c2b=0.01*eye(32);
%             Pp_L2b=0.01*eye(32);
%             Pp_b=blkdiag(Pp_c1b,Pp_L1b,Pp_c2b,Pp_L2b);
% 
%             xp=[xp;L1bias;L2bias];
%             H_DD=[H_DD H_b];
%             Pp=blkdiag(Pp,Pp_b);
%             continue;
%         end

        %カルマンフィルタ（観測更新）
        %リアルタイムバイアス誤差推定検証 ボツ
        RT_Biasestimation=0;
        if RT_Biasestimation==1
            H_DD=[H_DD zeros(length(prnc1)+length(prnc2)+length(prn)+length(prn2),3)];
            if EE==1
                xp=[xp;zeros(3,1)];
                Q1=0.001;
                Q2=0.0001;
                Pp_b=0.01*eye(3);
                Pp=blkdiag(Pp,Pp_b);
                Q=blkdiag(Q1*eye(3),Q2*eye(3));
                F=[eye(3) -eye(3);zeros(3,3) eye(3)];
            end
        end

        pretest =H_DD*Pp*H_DD' + R_DD;
        test =inv(H_DD*Pp*H_DD' + R_DD);
        Kkf = Pp * H_DD' * inv(H_DD*Pp*H_DD' + R_DD);
        xf = xp + Kkf * (ykf - H_DD*xp);
        K_x = xf(1:3);
        

        %test
%         Hmiss(:,EE)=ykf-H_DD*(K_x);
%         missingh(EE,:)=inv(h_DD'*h_DD)*h_DD'*Hmiss;

        %     K_N = xf(4:end);

        Pf = Pp - Kkf * H_DD * Pp;
        %KF結果表示------
        ResultKF(EE,:) = K_x';
        ResultKFnorm(EE,1) = norm(K_x);
        %---------------------

        %カルマンフィルタ（時間更新）

        xp = xf;
        Pp = Pf + Q*eye(3);
%        %     Pp = Pf + 0.001*eye(3+32+32);
        
%         xp = F*xf;  
%         Pp = F*Pf*F' + Q;


        %バイアス誤差格納
        %satcomb(satellite combination)=[（横列）1:dismat行 衛星組み合わせ, dismat+1:dismat+3行 bias誤差, dismat+4行 衛星組み合わせカウント　（縦列）衛星組み合わせ]
        if biasmode
            pre_satcomb=zeros(dimsat,1);
            for i=1:length(prnc)
                pre_satcomb(prnc(i),1)=prnc(i);
            end
            B_x=K_x;
            if EE==1
                satcomb(1:dimsat+3,1)=[pre_satcomb;B_x];
                satcomb(dimsat+4,1)=1;
            else
                for i=1:length(find(satcomb(dimsat+4,:)))
                    if satcomb(1:dimsat,i)==pre_satcomb
                        satcomb(dimsat+1:dimsat+3,i)=satcomb(dimsat+1:dimsat+3,i)+B_x;  %その衛星組み合わせ内でバイアス誤差加算（あとで平均とる）
                        satcomb(dimsat+4,i)=satcomb(dimsat+4,i)+1;  %何回その組み合わせが現れたのかカウントする
                        newflag=0;  %新しい衛星組み合わせはなし
                        break;
                    else
                        newflag=1; %新しい衛星組み合わせ発見
                    end
                end
                if newflag
                    satcomb(1:dimsat+3,length(find(satcomb(dimsat+4,:)))+1)=[pre_satcomb;B_x];  %既存列のすぐ横に新しい衛星配置格納
                    satcomb(dimsat+4,length(find(satcomb(dimsat+4,:)))+1)=1;    %カウント開始
                    newflag=0;  %newflagを0に戻す
                end
            end
            %     else
            %         pre_satcomb=zeros(dimsat,1);
            %         for i=1:length(prnc)
            %             pre_satcomb(prnc(i),1)=prnc(i);
            %         end
            %         for i=1:length(find(satcomb(dimsat+4,:)))
            %             if satcomb(1:dimsat,i)==pre_satcomb
            %                 bias=satcomb(dimsat+1:dimsat+3,i);
            %                 nonflag=0;
            %                 break;
            %             else
            %                 nonflag=1;
            %             end
            %         end
            %         if nonflag
            %             bias=subbias'; %全観測エポックで平均とったもの(要検討)
            %         end
        end

        %ResultRelative：毎エポック計算する移動ベクトルu[k]-u[k-1]の成分
        %ResultRnorm：各エポック時点での開始地点からの移動距離（計算エポック時点で開始地点からどれだけ移動したか，そのノルムを計算）
        %Resultnorm：総移動距離（毎エポック計算する移動ベクトルu2-u1のノルムを計算し，1エポック目から加算してく）
        %nonbias：ResultKF（推定される移動ベクトル）からbiasを引いた値を格納する
        nonbias(EE,1:3)=ResultKF(EE,1:3)- bias';
        if EE==1
            ResultRelative(EE,1:3) = ResultKF(EE,1:3) - bias';
            ResultRnorm(EE,1) = ResultKFnorm(EE,1);
            Resultnorm(EE,1) = ResultKFnorm(EE,1);
        else
            ResultRelative(EE,1:3) = ResultKF(EE,1:3)+ResultRelative(EE-1,1:3) -bias';
            ResultRnorm(EE,1) = norm(ResultRelative(EE,1:3));
            Resultnorm(EE,1) = ResultKFnorm(EE,1) + Resultnorm(EE - 1,1);
        end

        if EE==1
            uk(1:3,EE)=orgxyz_DD+ResultKF(EE,1:3)' -bias;
            RTKhikaku(EE,1:3) = refpos' + nonbias(EE,1:3);
        else
            uk(1:3,EE)=uk(1:3,EE-1)+ResultKF(EE,1:3)' -bias;
            RTKhikaku(EE,1:3)=RTKhikaku(EE-1,1:3)+nonbias(EE,1:3);
        end
        % ===== バイアス補正なし：KF推定移動量をそのまま積算 =====
        if EE == 1
            uk_nobias(1:3,EE) = orgxyz_DD + ResultKF(EE,1:3)';
        else
            uk_nobias(1:3,EE) = uk_nobias(1:3,EE-1) + ResultKF(EE,1:3)';
        end

enu_KF_nobias = xyz2enu(uk_nobias(1:3,EE), orgxyz_DD);
Result.lspp.pos_KF_nobias(EE,:) = enu_KF_nobias;
        enu_KF = xyz2enu(uk(1:3,EE), orgxyz_DD);
        enu_KFnorm(EE,1)=norm(enu_KF(1:2,1));

        newRTKhikaku=RTKhikaku(EE,1:3)';
        enu_RTKhikaku = xyz2enu(newRTKhikaku, base_ref);
%         if EE==1
%             abc=enu_RTKhikaku;
%         end

        %Dop（精度低下率）について--------
        dop_Pp=inv(H_DD'*H_DD);
        Dop.x(EE,1)=sqrt(dop_Pp(1,1));
        Dop.y(EE,1)=sqrt(dop_Pp(2,2));
        Dop.z(EE,1)=sqrt(dop_Pp(3,3));
        %-------------------------------


        %確率楕円の確認
        %------------------------------------------------------------------------------------  
%         [test1, T1]=xyz2enuT(befpos,base_ref);   
        [enuNO, Turn]=xyz2enuT(newRTKhikaku,base_ref);    %基地局を原点とした移動局のENU座標の回転行列抽出する
%         [enuNO, Turn]=xyz2enuT(newRTKhikaku,RTK(EE,:)');
        e_Pp=Turn * Pf * Turn';     %enuの推定誤差共分散行列へ変換
        e_Pp=e_Pp(1:2,1:2);         %e,n座標しか使わないため，2,2の共分散行列にする
        [V,D]=eig(e_Pp);    %V: 固有ベクトル（解）　D: 固有値からなる対角行列
%         [V,D]=eig(test_Pp);
        if D(1,1)>D(2,2)    %A: 固有値（数値が大きい順）　B: 固有ベクトル（固有値の大小に対応）
            A(1,1)=D(1,1); A(1,2)=D(2,2);
            B(:,1)=V(:,1); B(:,2)=V(:,2);
        else
            A(1,2)=D(1,1); A(1,1)=D(2,2);
            B(:,2)=V(:,1); B(:,1)=V(:,2);
        end
        theta=atan(B(2,1)/B(1,1));  %長軸回転
        l1=sqrt(A(1,1));    %固有値が大きい固有ベクトルの方向ほど楕円の幅が広い
        l2=sqrt(A(1,2));    %楕円の各主軸の半径はsqrt(固有値)

        x0=enu_RTKhikaku(1);    %楕円の中心座標
        y0=enu_RTKhikaku(2);    
%         x0=enuNO(1);
%         y0=enuNO(2);
%         x0=abc(1);
%         y0=abc(2);       

        R=[cos(theta) -sin(theta); sin(theta) cos(theta)];
%         tt=-pi:0.1:pi+0.1;
        tt=-pi:0.1:pi;
        n=length(tt);
        o=[x0*ones(1,n);y0*ones(1,n)]; %円の中心
        X1=[l1*cos(tt); l2*sin(tt)];
        ellipse{EE,1}=R*X1+o;

%         figure
%         plot(X{EE,1}(1,:),X{EE,1}(2,:))
        %--------------------------------------------------------------------------------------------------- 

        
        % 測位結果格納_二重差
        %--------------------------------------------
        %Result.lspp.pos_DD(epoch_2, :)  = [x_DD(1:3)' llh_DD' enu_DD'];
        %     Result.lspp.dtr(epoch, 1)  = b/CC;
        % %     Result.lspp.res(epoch, prn_u-1) = res';
        %     Result.lspp.prn.v_DD(epoch, prn_v)  =prn_v';
        %     Result.lspp.prn.a_DD(epoch, prn_a)  =prn_a';
        %     Result.lspp.prn.u_dD(epoch, prn_u)  =prn_u';
        %     Result.lspp.satnum_SD(epoch, :) = [length(prn_v) length(prn_a) length(prn_u)];

        %s0=sprintf("%3d",ref_sat);
        s1=sprintf("%7d-%3d [epochs] | %3d [s]",epoch-1,epoch,EE);
        %    s2=sprintf("%4d %02d %02d %02d:%02d:%06.3f | ",Rnx.time.ymdhms);
        %     s3=sprintf("%11.4f %11.4f %11.4f | ", x_DD(1:3));
        s2=sprintf("| c1:%3d  L1:%3d  c2:%3d  L2:%3d | ",length(prnc1),length(prn),length(prnc2),length(prn2));
        s3=sprintf("%11.4f %11.4f %11.4f | ", uk(1:3));
        %     s4=sprintf("PRN: ");
        %     s5=sprintf("%2d  ",sort(prnc));
        s=strcat(s1,s2,s3);
        %     s=strcat(s1,s2,s3,s4,s5);
        message = '';
        fprintf("%s\n", s);

        % 測位結果格納_KF&LAMBDA
        %--------------------------------------------
        Result.lspp.pos_KF(EE, :) = enu_KF;
        Result.lspp.pos_RTKhikaku(EE, :) = enu_RTKhikaku(1:3);
        
%         Result.lspp.pos_u1(epoch_2, :) = enu_u1;
%         Result.lspp.simplepos_u1(epoch_2, :) = enu_simu1;
        %     Result.lspp.biastest(epoch_2, :)=enu_bias;



        H_DD=[];
        H_DD_rho=[];
        H_DD2_rho=[];
        H_DD_L1=[];
        H_DD_L2=[];

        tr_DD_A_p=[];
        tr_DD2_A_p=[];
        tr_DD_A_p_L1=[];
        tr_DD_A_p_L2=[];

        pretr_DD_A_p=[];
        pretr_DD2_A_p=[];
        pretr_DD_A_p_L1=[];
        pretr_DD_A_p_L2=[];

        tr_DD_A_q_nan_1=[];
        tr_DD2_A_q_nan_1=[];
        tr_DD_A_q_nan_1_L1=[];
        tr_DD_A_q_nan_1_L2=[];

        pretr_DD_A_q_nan_1=[];
        pretr_DD2_A_q_nan_1=[];
        pretr_DD_A_q_nan_1_L1=[];
        pretr_DD_A_q_nan_1_L2=[];

        tr_DD_A_q_nan=[];
        tr_DD2_A_q_nan=[];
        tr_DD_A_q_nan_L1=[];
        tr_DD_A_q_nan_L2=[];

        pretr_DD_A_q_nan=[];
        pretr_DD2_A_q_nan=[];
        pretr_DD_A_q_nan_L1=[];
        pretr_DD_A_q_nan_L2=[];

        tr_DD_A_q=[];
        tr_DD2_A_q=[];
        tr_DD_A_q_L1=[];
        tr_DD_A_q_L2=[];

        tr_DD_p=[];
        tr_DD2_p=[];
        tr_DD_p_L1=[];
        tr_DD_p_L2=[];

        tr_DD_nan=[];
        tr_DD2_nan=[];
        tr_DD_nan_L1=[];
        tr_DD_nan_L2=[];

        tr_DD=[];
        tr_DD2=[];
        tr_DD_L1=[];
        tr_DD_L2=[];

        tr_DD_q=[];
        tr_DD2_q=[];
        tr_DD_q_L1=[];
        tr_DD_q_L2=[];
        L1_DD=[];
        L2_DD=[];
        yc=[];
        yL=[];

        %  N_DD=[];
        prn_o=prn;
        prn2_o=prn2;
        prn=[];
        prn2=[];

        pos_SDA(epoch,1:3)=uk(1:3,EE)';

    end


end

PM_uk=zeros(epoch,3);
PM_uk(1,1:3)=refpos';
PM_uk(2:end,1:3)=RTKhikaku;


if biasmode
    valid_satcomb = find(satcomb(dimsat+4,:) > 0);
    for i=valid_satcomb
        satcomb(dimsat+1:dimsat+3,i)=satcomb(dimsat+1:dimsat+3,i)/satcomb(dimsat+4,i);  %バイアス誤差の平均をその衛星配置ごとに計算し格納
    end
    %バイアス誤差推定においてこだわりがないならここでresultKFの平均をとったものを補正量に用いる．人力でiniファイルにいれること
    bias_skip_epochs = 0;
    if isfield(est_prm,'bias') && isfield(est_prm.bias,'skip_epochs')
        bias_skip_epochs = round(est_prm.bias.skip_epochs);
    end
    if bias_skip_epochs < 0
        bias_skip_epochs = 0;
    end
    if bias_skip_epochs >= EE
        warning('bias.skip_epochs (%d) >= available epochs (%d). Using %d instead.', bias_skip_epochs, EE, EE-1);
        bias_skip_epochs = EE - 1;
    end

    bias_epoch_index = (bias_skip_epochs + 1):EE;
    subbias=mean(ResultKF(bias_epoch_index,:), 1, 'omitnan');
    bias_enu_per_epoch = xyz2enu(orgxyz_DD + subbias(:), orgxyz_DD);
    sB=sprintf("bias=[ %11.10f; %11.10f; %11.10f ];",subbias(1:3));
    fprintf("Bias(Average of epochs %d-%d): %s\n", bias_epoch_index(1), bias_epoch_index(end), sB);
    fprintf("Bias ENU per epoch: E=%11.10f, N=%11.10f, U=%11.10f [m]\n", bias_enu_per_epoch(1), bias_enu_per_epoch(2), bias_enu_per_epoch(3));

    if isfield(est_prm,'save') && isfield(est_prm.save,'bias_enable') && est_prm.save.bias_enable
        bias_outdir = est_prm.save.kf_outdir;
        if ~exist(bias_outdir, 'dir')
            mkdir(bias_outdir);
        end

        if isfield(est_prm.save,'condition')
            bias_condition = string(est_prm.save.condition);
        else
            bias_condition = "";
        end

        block_enable = false;
        block_az_min = NaN;
        block_az_max = NaN;
        block_ele_max = NaN;
        if isfield(est_prm,'block')
            if isfield(est_prm.block,'enable')
                block_enable = logical(est_prm.block.enable);
            end
            if isfield(est_prm.block,'az_min')
                block_az_min = est_prm.block.az_min;
            end
            if isfield(est_prm.block,'az_max')
                block_az_max = est_prm.block.az_max;
            end
            if isfield(est_prm.block,'ele_max')
                block_ele_max = est_prm.block.ele_max;
            end
        end

        bias_table = table( ...
            bias_condition, string(inifile), string(est_prm.stime), string(est_prm.etime), ...
            bias_skip_epochs, bias_epoch_index(1), bias_epoch_index(end), numel(bias_epoch_index), ...
            block_enable, block_az_min, block_az_max, block_ele_max, ...
            subbias(1), subbias(2), subbias(3), ...
            bias_enu_per_epoch(1), bias_enu_per_epoch(2), bias_enu_per_epoch(3), ...
            'VariableNames', { ...
                'condition','ini_file','start_time','end_time', ...
                'bias_skip_epochs','bias_average_start_epoch','bias_average_end_epoch','bias_average_epoch_count', ...
                'block_enable','block_az_min_deg','block_az_max_deg','block_ele_max_deg', ...
                'bias_X_m','bias_Y_m','bias_Z_m', ...
                'bias_E_m_per_epoch','bias_N_m_per_epoch','bias_U_m_per_epoch'} ...
        );

        bias_filename = est_prm.save.bias_filename;
        writetable(bias_table, fullfile(bias_outdir, [bias_filename '.csv']));
        save(fullfile(bias_outdir, [bias_filename '.mat']), ...
            'bias_table', 'subbias', 'satcomb', 'est_prm');
        fprintf('Bias saved: %s\n', fullfile(bias_outdir, [bias_filename '.csv']));
    end

    bias_enu=Result.lspp.pos_KF(1:EE,1:3);
    %u0に対してどれだけ移動していたか
    fprintf("\n u0に対してどれだけ移動していたか")
    fprintf("\nE: %s [m]\n", bias_enu(end,1))
    fprintf("\nN: %s [m]\n", bias_enu(end,2))
    fprintf("\n um地点での水平誤差のノルム: %s [m]\n", norm(bias_enu(end,1:2)))

    %バイアス誤差の1エポック目に対するEとNのRMS誤差
    RMS_bias=zeros(1,3);
    for i=1:EE
        RMS_bias_E=(bias_enu(i,1)-bias_enu(1,1))^2;
        RMS_bias_N=(bias_enu(i,2)-bias_enu(1,2))^2;
        RMS_bias_U=(bias_enu(i,3)-bias_enu(1,3))^2;
        RMS_bias(1,1)=RMS_bias(1,1)+RMS_bias_E;
        RMS_bias(1,2)=RMS_bias(1,2)+RMS_bias_N;
        RMS_bias(1,3)=RMS_bias(1,3)+RMS_bias_U;
    end
    for i=1:3
        RMS_bias(1,i)=sqrt(RMS_bias(1,i)/EE);
    end
    fprintf("\n 1エポック目を基準としてRMS誤差をENU表示する\n")
    fprintf("\nRMS値_E: %s [m]\n", RMS_bias(1,1))
    fprintf("\nRMS値_N: %s [m]\n", RMS_bias(1,2))
    fprintf("\nRMS値_U: %s [m]\n", RMS_bias(1,3))

    biasTotal(1:3)=inv(Turn)*bias_enu(end,1:3)';
    
    figure
    plot(bias_enu(1:end,1))
    xticks(0:20:epoch)
    yticks(-0.15:0.05:0.25)
    xlim([0 epoch])
    ylim([-0.2 0.2])
    xlabel('time [s]');
    ylabel('E [m]');
    grid on
    
    figure
    plot(bias_enu(1:end,2))
    xticks(0:20:epoch)
    yticks(-0.15:0.05:0.25)
    xlim([0 epoch])
    ylim([-0.2 0.2])
    xlabel('time [s]');
    ylabel('N [m]');
    grid on
    
end

%ベクトル確認
enu_RTKhikaku_00 = xyz2enu(refpos, base_ref);
enu_u02N(1,:)=enu_RTKhikaku_00;
enu_u02N(2:EE+1,:)=Result.lspp.pos_RTKhikaku(1:end,:);
for k=1:epoch-1
    finalvec(k,:)=enu_u02N(k+1,:)-enu_u02N(k,:);
end

%-----------------------カワナミ----------------------------------------------

%測位開始地点と終了地点の距離を表示することで，バイアス推定による測位精度を評価
dist_relative=norm([Result.lspp.pos_KF(epoch-1,1),Result.lspp.pos_KF(epoch-1,2)] ...
    -[Result.lspp.pos_KF(1,1),Result.lspp.pos_KF(1,2)]);
fprintf('開始点と最終点との距離：%.4f [m]\n',dist_relative)

%測位開始地点と基準局との距離を表示することで，バイアス推定による測位精度を評価
sdist_origin=norm(Result.lspp.pos_RTKhikaku(1,1:2));
fprintf('開始点と基準局との距離：%.4f [m]\n',sdist_origin)

%測位終了地点と基準局との距離を表示することで，バイアス推定による測位精度を評価
edist_origin=norm(Result.lspp.pos_RTKhikaku(epoch-1,1:2));
fprintf('最終点と基準局との距離：%.4f [m]\n',edist_origin)

%-----------------------------------------------------------------------------


% 測位結果のプロット
%--------------------------------------------

% ===== EN平面座標：KF軌跡 =====
enu_kf = Result.lspp.pos_KF(:,1:3);

figure
scatter(enu_kf(:,1), enu_kf(:,2), 20, 'filled')
hold on
scatter(0, 0, 80, 'g', 'filled')
xlabel('E [m]');
ylabel('N [m]');
title('KF trajectory on EN plane');
axis equal
grid on

% range()を使わない
rangeE = max(enu_kf(:,1)) - min(enu_kf(:,1));
rangeN = max(enu_kf(:,2)) - min(enu_kf(:,2));

marginE = max(rangeE * 0.1, 0.1);
marginN = max(rangeN * 0.1, 0.1);

xlim([min(enu_kf(:,1))-marginE, max(enu_kf(:,1))+marginE])
ylim([min(enu_kf(:,2))-marginN, max(enu_kf(:,2))+marginN])


% ===== EN平面座標：RTK比較用 =====
enu_rtk = Result.lspp.pos_KF(:,1:3);

figure
scatter(enu_rtk(:,1), enu_rtk(:,2), 20, 'filled')
hold on
scatter(0, 0, 80, 'g', 'filled')
xlabel('E [m]');
ylabel('N [m]');
title('RTK comparison trajectory');
axis equal
grid on

rangeE = max(enu_rtk(:,1)) - min(enu_rtk(:,1));
rangeN = max(enu_rtk(:,2)) - min(enu_rtk(:,2));

marginE = max(rangeE * 0.1, 0.1);
marginN = max(rangeN * 0.1, 0.1);

xlim([min(enu_rtk(:,1))-marginE, max(enu_rtk(:,1))+marginE])
ylim([min(enu_rtk(:,2))-marginN, max(enu_rtk(:,2))+marginN])


% ===== E, N, U 時系列：RTK比較用 =====
t_rtk = 1:size(enu_rtk,1);

figure
plot(t_rtk, enu_rtk(:,1), 'LineWidth', 1.2)
xlabel('Epoch [s]');
ylabel('E [m]');
title('RTK comparison E time series');
grid on
xlim([1 length(t_rtk)])

figure
plot(t_rtk, enu_rtk(:,2), 'LineWidth', 1.2)
xlabel('Epoch [s]');
ylabel('N [m]');
title('RTK comparison N time series');
grid on
xlim([1 length(t_rtk)])

figure
plot(t_rtk, enu_rtk(:,3), 'LineWidth', 1.2)
xlabel('Epoch [s]');
ylabel('U [m]');
title('RTK comparison U time series');
grid on
xlim([1 length(t_rtk)])

if isfield(est_prm,'save') && isfield(est_prm.save,'kf_enable') && est_prm.save.kf_enable

% ===== 実際に使ったエポック分だけ切り出す =====
KF_enu = Result.lspp.pos_KF(1:EE,1:3);
KF_nobias_enu = Result.lspp.pos_KF_nobias(1:EE,1:3);

% KFはepoch2以降なので，単独測位もepoch2以降に合わせる
Single_enu_save = Single_enu(2:EE+1,1:3);
SatCount_C1_save = SatCount_C1(2:EE+1,1);
SatCount_C2_save = SatCount_C2(2:EE+1,1);
SatCount_L1_save = SatCount_L1(2:EE+1,1);
SatCount_L2_save = SatCount_L2(2:EE+1,1);
RefSat_save = RefSatEpoch(2:EE+1,1);

epoch_save = (1:EE)';

KF_table = table( ...
    epoch_save, ...
    KF_enu(:,1), KF_enu(:,2), KF_enu(:,3), ...
    KF_nobias_enu(:,1), KF_nobias_enu(:,2), KF_nobias_enu(:,3), ...
    Single_enu_save(:,1), Single_enu_save(:,2), Single_enu_save(:,3), ...
    SatCount_C1_save, SatCount_C2_save, SatCount_L1_save, SatCount_L2_save, RefSat_save, ...
    'VariableNames', { ...
        'epoch', ...
        'KF_E_m','KF_N_m','KF_U_m', ...
        'KF_nobias_E_m','KF_nobias_N_m','KF_nobias_U_m', ...
        'Single_E_m','Single_N_m','Single_U_m', ...
        'C1_sat_count','C2_sat_count','L1_sat_count','L2_sat_count','ref_sat'} ...
);

outdir = est_prm.save.kf_outdir;
filename = est_prm.save.kf_filename;

if ~exist(outdir, 'dir')
    mkdir(outdir);
end

writetable(KF_table, fullfile(outdir, [filename '.csv']));

save(fullfile(outdir, [filename '.mat']), ...
    'KF_table', ...
    'KF_enu', ...
    'KF_nobias_enu', ...
    'Single_enu_save', ...
    'est_prm');

fprintf('KF ENU saved: %s\n', fullfile(outdir, [filename '.csv']));

end

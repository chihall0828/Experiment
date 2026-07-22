%
%
%　　課　題
%　　　　　　基準衛星が固定出ないと対応できない
%           コード擬似距離が無くて搬送波がある場合には対応しない
%20220413　           移動体の相対測位確認（novatel基準局）
%KKK5.m , DD_Carrier_time_test6_b_ROVER.m と一緒に使う
%BASE

clear
addpath('./G-RitZ_toolbox');
addpath('./LAMBDA');

set_global;
est_prm.orgxyz = [-3.717385001215032e+06;3.708666803044834e+06;3.608714720015201e+06];                                     % ENU座標の原点 empty
est_prm.qzs = 0;
est_prm.c1j=0;
est_prm.c2j=0;
est_prm.l1j=0;
est_prm.l2j=0;
est_prm.d1j=0;
est_prm.d2j=0;

est_prm.gps=1;
est_prm.c1g=1;
est_prm.c2g=1;
est_prm.l1g=1;
est_prm.l2g=1;
est_prm.d1g=1;
est_prm.d2g=1;

est_prm.name.GL1code=['C1'];
est_prm.name.GL2code=['P2'];
est_prm.name.GL1phase=['L1'];
est_prm.name.GL2phase=['L2'];
est_prm.name.GL1doppler=['D1'];
est_prm.name.GL2doppler=['D2'];

est_prm.file.rovobs = './Data/20220420/novatel/BFN15463150_20-04-2022_18-05-32.22O';          % 観測データファイル
est_prm.file.rovnav = {'./Data/20220420/novatel/BFN15463150_20-04-2022_18-05-32.22N'};        % 航法データファイル



% est_prm.stime  = '2022/04/20/09/35/00';                         % 開始時刻
% est_prm.etime  = '2022/04/20/09/40/00';                         % 終了時刻

% est_prm.stime  = '2022/04/20/09/42/00';                         % 開始時刻
% est_prm.etime  = '2022/04/20/09/45/00';                         % 終了時刻

est_prm.stime  = '2022/04/20/09/42/18';                         % 開始時刻
est_prm.etime  = '2022/04/20/09/44/01';                         % 終了時刻

% est_prm.stime  = '2022/04/20/09/44/01';                         % 開始時刻
% est_prm.etime  = '2022/04/20/09/45/00';                         % 終了時刻
% est_prm.stime  = '2022/04/20/09/46/00';                         % 開始時刻
% est_prm.etime  = '2022/04/20/09/51/00';                         % 終了時刻
est_prm.reject.G = [];                                          % 除外対象の衛星
est_prm.mask = 30;                                               % 仰角マスク
est_prm.trop = 0;                                               % 対流圏計算(ON:1 OFF:0)
t_mode = 4;                                                     % 対流圏

orgxyz = est_prm.orgxyz;                                        % ENU原点をセット
rejG = est_prm.reject.G;                                        % 除外するGPS衛星をセット
[Eph, Ion, put, freq] = read_eph(est_prm);                      % エフェメリスを読み取り
[fido, Head] = rinexo_hread3(est_prm.file.rovobs);              % ヘッダ部分を読み取り

x = [0; 0; 0];                                                  % 初期値セット
x_SD = [0; 0; 0];                                                  % 初期値セット
x_SD_B = [0; 0; 0];
x_DD = [0; 0; 0];

global message

b = 0;
x0 =x;
b0 =b;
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

% 結果格納用構造体準備
%--------------------------------------------
te = Head.totalEpoch;
Result.lspp.time   = NaN(te, 9);
Result.lspp.pos    = NaN(te, 9);
Result.lspp.dtr    = NaN(te, 1);
Result.lspp.res    = NaN(te, 32);
Result.lspp.prn.v  = NaN(te, 32);
Result.lspp.prn.a  = NaN(te, 32);
Result.lspp.prn.u  = NaN(te, 32);
Result.lspp.satnum = NaN(te, 6);




epoch = 0;
while 1                                                         % 無限ループ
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
    [data,prn]=data_select_snow2(Rnx,[],[],[],[],[],[],[],[],est_prm);
  
    tut = Rnx.time.sow;                                         % エポック時刻(SOW)を格納
    prn_v = prn.r.c1g;                              % 記録されている全GPS衛星prnを抽出(C1)
    prn_v_L1a = prn.r.l1g;                          % 記録されている全GPS衛星prnを抽出(L1)
    
    prn_v_c2 = prn.r.c2g;                           % 記録されている全GPS衛星prnを抽出(C2)
    prn_v_L2a = prn.r.l2g;                          % 記録されている全GPS衛星prnを抽出(L2)
    
    rho_v = data.C1G_rov;                           % C1Cの全データを抽出
    L1a = data.L1G_rov;                             % L1Cの全データを抽出 L1波長はすでに乗算済み
    
    rho_v_c2 = data.C2G_rov;                        %C2Cの全データを抽出
    L2a = data.L2G_rov;                             %L2Cの全データを抽出 L1波長はすでに乗算済み
    

    %-----------L1準備------------------------------------------------------------------

    ephi = eph_search(Rnx.time, prn_v_L1a, Eph);                                          % 最適なエフェメリスの探索
    noeph = prn_v_L1a(isnan(ephi));
    if ~isempty(noeph)
        tmp = strcat('->No eph:', sprintf('%d,', noeph));                       % エフェメリスが無い衛星PRNを格納（表示用）
        message = strcat(message, tmp);  
    end
    exclude = find( isnan(ephi) | isnan(L1a));                                  % エフェメリスが無い，擬似距離データが無い衛星を除外する
    if ~isempty(exclude)
        prn_v_L1a(exclude) = [];
        ephi(exclude) = [];
        L1a(exclude) = [];
    end
    
    %-----------L2準備------------------------------------------------------------------

    ephi = eph_search(Rnx.time, prn_v_L2a, Eph);                                          % 最適なエフェメリスの探索
    noeph = prn_v_L2a(isnan(ephi));
    if ~isempty(noeph)
        tmp = strcat('->No eph:', sprintf('%d,', noeph));                       % エフェメリスが無い衛星PRNを格納（表示用）
        message = strcat(message, tmp);  
    end
    exclude = find( isnan(ephi) | isnan(L2a));                                  % エフェメリスが無い，擬似距離データが無い衛星を除外する
    if ~isempty(exclude)
        prn_v_L2a(exclude) = [];
        ephi(exclude) = [];
        L2a(exclude) = [];
    end    
%---------------C1,C2準備-----------
    num =2; 
    prn =zeros(32,2);
    rho =zeros(32,2);
    for k=1:length(prn_v)
        prn(prn_v(k,1),1)=prn_v(k,1);
        rho(prn_v(k,1),1)=rho_v(k,1);
    end
    for k=1:length(prn_v_c2)
        prn(prn_v_c2(k,1),2)=prn_v_c2(k,1);
        rho(prn_v_c2(k,1),2)=rho_v_c2(k,1);
    end    

%　単独測位，仰角マスク------------------------------------------------------------------------------------  
    [prn_a, rho_a, sat_xyz_a, sat_vel_a, dtsv_a] = sat_posG(Rnx.time, prn, Eph, rho, 1, num);%prnで指定された衛星の座標，衛星時計誤差を求めて返します  
    irejG = ismember(prn_a{1,1}, rejG);                              % 除外衛星に対してtrue
    iuG = ~irejG;                                               % 使用衛星に対してtrue

    prn_a{1,1} = prn_a{1,1}(iuG);                                         % 使用衛星のデータを抽出(C1データ)
    rho_a{1,1} = rho_a{1,1}(iuG);
    sat_xyz_a{1,1} = sat_xyz_a{1,1}(:,iuG);
    dtsv_a{1,1} = dtsv_a{1,1}(iuG);   
    
    irejG = ismember(prn_a{1,2}, rejG);
    iuG = ~irejG;
    prn_a{1,2} = prn_a{1,2}(iuG);  %C2データ
    rho_a{1,2} = rho_a{1,2}(iuG);
    sat_xyz_a{2,1} = sat_xyz_a{2,1}(:,iuG);
    dtsv_a{1,2} = dtsv_a{1,2}(iuG);    

%   
    [x, b, res] = ppls_simple0(sat_xyz_a{1,1}, rho_a{1,1}, dtsv_a{1,1}, x, b, [], [], []);
    [ele,azi,ee] = azel(x,sat_xyz_a{1,1});
    ii = find(ele*180/pi > est_prm.mask);
    prn_u{1,1} = prn_a{1,1}(ii);        %仰角マスク使用のC1データ
    rho_u{1,1} = rho_a{1,1}(ii);
    sat_xyz_u{1,1} = sat_xyz_a{1,1}(:,ii);  
    dtsv_u{1,1} = dtsv_a{1,1}(ii);  
    ele = ele(ii);

    [prn_c,index_rho1,index_carrier1] = intersect(prn_u{1,1},prn_v_L1a); %C1とL1で観測できた共通の衛星
    prn_v_L1 = prn_c;
    L1 = L1a(index_carrier1);    

%  
    [x2, b2, res2] = ppls_simple0(sat_xyz_a{2,1}, rho_a{1,2}, dtsv_a{1,2}, x0, b0, [], [], []);
    [ele2,azi2,ee2] = azel(x2,sat_xyz_a{2,1});
    iii = find(ele2*180/pi>est_prm.mask);
    prn_u{1,2} = prn_a{1,2}(iii);
    rho_u{1,2} = rho_a{1,2}(iii);        %仰角マスク使用のC2データ
    sat_xyz_u{2,1} = sat_xyz_a{2,1}(:,iii);
    dtsv_u{1,2} = dtsv_a{1,2}(iii);
    ele2 = ele2(iii);
    
    [prn_c,index_rho2,index_carrier2] = intersect(prn_u{1,2},prn_v_L2a); %C2とL2で観測できた共通の衛星
    prn_v_L2 = prn_c;
    L2 = L2a(index_carrier2);

    %------------対流圏遅延推定用
%     [Md1,Mw1]=mapf_chao(ele);         %chaoマッピング関数
%     [Md2,Mw2]=mapf_chao(ele2);
    
    for k=1:length(prn_u{1,1})
        [trop{1,1}(k,1),tzd1,tzw1]=cal_trop(ele(k),x,sat_xyz_u{1,1}(:,k),t_mode);   %C1の衛星数分の対流圏遅延推定量
    end
    for k=1:length(prn_u{1,2})
        [trop{1,2}(k,1),tzd2,tzw2]=cal_trop(ele2(k),x2,sat_xyz_u{2,1}(:,k),t_mode);   %C2の衛星数分の対流圏遅延推定量
    end
    
    trop{1,3}=trop{1,1}(index_rho1);    %L1の衛星数分の対流圏遅延推定量（C1と同じ衛星分のデータ）
    trop{1,4}=trop{1,2}(index_rho2);    %L2の衛星数分の対流圏遅延推定量（C2と同じ衛星分のデータ）

    %-----------------------
    
    %------------一重差をとって座標を求める+α--------------------------------------
    [x, b, res, x_SD, SD_A1_1, SD_A1_2, SD_A1_L1, SD_A1_L2, H_SD_L1, H_SD_L2, satnum_L1, satnum_L2, SD_all_L, SD_all_rho, N, N1, N2, N_SD, N1_SD, N2_SD] = ppls_simple_DD_carrier_3(sat_xyz_u, rho_u, dtsv_u, x_SD, x, b, [], trop, [], prn_u, epoch, L1, prn_v_L1, L2, prn_v_L2, est_prm);
    if epoch==1
        xA = x_SD;
    end
    B = b;
    %------------2重差の計算で固定する1エポック目のSDの値(xA)と各エポック毎の受信機時計誤差(B)の値を格納--------------------------------------   
    [x_SDA, SD_all_LA, SD_all_rhoA] = ppls_simple_DD_carrier_4(sat_xyz_u, rho_u, dtsv_u, x_SD, xA, B, [], trop, [], prn_u, epoch, L1, prn_v_L1, L2, prn_v_L2, est_prm);

% -----------------------------確認用（rhoとL1の数，基準衛星)--------------------------------
              All_satnum_L1(epoch,:)=[length(L1); length(L2); length(rho_u{1,1}); length(rho_u{1,2})];
              All_ele(epoch,:)=[SD_A1_1(1,8) SD_A1_2(1,8) SD_A1_L1(1,8) SD_A1_L2(1,8)];                             %基準衛星を記録（rho）
              for i=1:length(prn_v_L1)
                  N_1(prn_v_L1(i,:),epoch) = N1(i,:);   
              end
              for i=1:length(prn_v_L2)
                  N_2(prn_v_L2(i,:),epoch) = N2(i,:);
              end
              for i=1:length(prn_v_L1)-1
                  N_SD_1(SD_A1_L1(i+1,8),epoch) = N1_SD(i,:);
              end
              for i=1:length(prn_v_L2)-1
                  N_SD_2(SD_A1_L2(i+1,8),epoch) = N2_SD(i,:);
              end              
            %-------------------------------------------------------------------------------------------           
            
            
%     %-------------SD_A_1のセル配列-----------------------------------------------
% 
%           ref_sat_conf(epoch,1)=SD_A1_1(1,8);                                       %reference satellite(基準衛星)　確認用
%           ref_sat_conf(epoch,2)=SD_A1_2(1,8);
%           SD_2{epoch,1} = SD_A1; %SD_A1=[1:仰角　2:衛星座標x 3:y座標 4:z座標 5:コード　6:衛星時計誤差 7:衛星と受信機のノルム 8:使用衛星番号]
%           SD_3{epoch,1} = SD_all_rho; %SD_A_2=[1:コード衛星間差rho　2:衛星時計誤差 3:衛星と受信機のノルム 4:基準衛星以外の衛星番号]
%          H_SD_sat=horzcat(H_SD(:,1:3),SD_A1(2:end,8));
%        
%          SD_5{epoch,1}=SD_A1_L1;
%         H_SD{epoch,1} = H_SD_sat;
% 
%         
%-------------二重差準備(衛星整理)前のエポックと後のエポックの衛星の数を合わせる------------------------------------------------------     
      
        %GPSは衛星最大32機．空行列を用意する(1列目がc1,2列目がc2)(1列目がL1,2列目がL2)
        new_SD_2a{epoch,1} = NaN(32,8); %[1:仰角　2:衛星座標x 3:y座標 4:z座標 5:コード1　6:衛星時計誤差 7:衛星と受信機のノルム(c1) ★8:使用衛星番号]
        new_SD_2a{epoch,2} = NaN(32,8); %[1:仰角　2:衛星座標x 3:y座標 4:z座標 5:コード2　6:衛星時計誤差 7:衛星と受信機のノルム(c2) ★8:使用衛星番号]
        new_SD_3a{epoch,1} = NaN(32,4); %[1:コード衛星間差rho　2:衛星時計誤差 3:衛星と受信機のノルム(rho1) ★4:基準衛星以外の衛星番号(rho1)]
        new_SD_3a{epoch,2} = NaN(32,4); %[1:コード衛星間差rho2　2:衛星時計誤差2 3:衛星と受信機のノルム(rho2) ★4:基準衛星以外の衛星番号(rho2)]
        new_H_SD{epoch,1} = NaN(32,4);
        new_H_SD{epoch,2} = NaN(32,4);
        new_SD_4a{epoch,1} = NaN(32,4); %[1:搬送波位相L1　2:衛星時計誤差 3:衛星と受信機のノルム(L1) ★4:基準衛星以外の衛星番号(L1)]
        new_SD_4a{epoch,2} = NaN(32,4); %[1:搬送波位相L2　2:衛星時計誤差2 3:衛星と受信機のノルム(L2) ★4:基準衛星以外の衛星番号(L2)]
        new_SD_5a{epoch,1} = NaN(32,9); %[1:仰角　2:衛星座標x　3:y 4:z 5:L1 6:衛星時計誤差 7:衛星と受信機のノルム(L1) ★8:衛星番号 9:整数値バイアス]
        new_SD_5a{epoch,2} = NaN(32,9); %[1:仰角　2:衛星座標x　3:y 4:z 5:L2 6:衛星時計誤差 7:衛星と受信機のノルム(L2) ★8:衛星番号 9:整数値バイアス]
        
        new_SD_6a{epoch,1} = NaN(32,4); %KF付き二重差計算用のnew_SD_3
        new_SD_6a{epoch,2} = NaN(32,4);
        new_SD_7a{epoch,1} = NaN(32,4); %KF付き二重差計算用のnew_SD_4     
        new_SD_7a{epoch,2} = NaN(32,4);
        
%    
    for i=1:length(prn_u{1,1})
        new_SD_2a{epoch,1}(SD_A1_1(i,8),:) = SD_A1_1(i,:);                     %一重差とる前の値
    end
    for i=1:length(prn_u{1,2})
        new_SD_2a{epoch,2}(SD_A1_2(i,8),:) = SD_A1_2(i,:);                     %一重差とる前の値
    end   
    
    for i=1:length(prn_u{1,1})-1
        new_SD_3a{epoch,1}(SD_all_rho{1,1}(i,4),:) = SD_all_rho{1,1}(i,:);             %二つの衛星（基準衛星とその他）を引いたrho        
        new_SD_6a{epoch,1}(SD_all_rhoA{1,1}(i,4),:) = SD_all_rhoA{1,1}(i,:);             %二つの衛星（基準衛星とその他）を引いたrho
    end
    for i=1:length(prn_u{1,2})-1
        new_SD_3a{epoch,2}(SD_all_rho{1,2}(i,4),:) = SD_all_rho{1,2}(i,:);             %二つの衛星（基準衛星とその他）を引いたrho        
        new_SD_6a{epoch,2}(SD_all_rhoA{1,2}(i,4),:) = SD_all_rhoA{1,2}(i,:);             %二つの衛星（基準衛星とその他）を引いたrho
    end    
    
    for i=1:satnum_L1
        new_SD_5a{epoch,1}(SD_A1_L1(i,8),:) = SD_A1_L1(i,:);                     %一重差とる前の値
    end
    for i=1:satnum_L2
        new_SD_5a{epoch,2}(SD_A1_L2(i,8),:) = SD_A1_L2(i,:);                     %一重差とる前の値
    end
    
    for i=1:satnum_L1-1
        new_SD_4a{epoch,1}(SD_all_L{1,1}(i,4),:)=SD_all_L{1,1}(i,:);                 %二つの衛星（基準衛星とその他)を引いたL1
        new_SD_7a{epoch,1}(SD_all_LA{1,1}(i,4),:)=SD_all_LA{1,1}(i,:);                 %二つの衛星（基準衛星とその他)を引いたL1
    end
    for i=1:satnum_L2-1
        new_SD_4a{epoch,2}(SD_all_L{1,2}(i,4),:)=SD_all_L{1,2}(i,:);                 %二つの衛星（基準衛星とその他)を引いたL1
        new_SD_7a{epoch,2}(SD_all_LA{1,2}(i,4),:)=SD_all_LA{1,2}(i,:);                 %二つの衛星（基準衛星とその他)を引いたL1
    end    
%   --------------------サイクルスリップしているかチェックする--------------------      
%擬似距離と搬送波×λ（波長）の差をとって，それがゼロに近づけば，サイクルスリップの心配はない？ことになる．
%--------------------------------------------------------------------------------
%     for i=1:length(prn_u)-1
%         check_rho(SD_all_rho(i,4),:) = SD_all_rho(i,:);             %二つの衛星（基準衛星とその他）を引いたrho 
%     end
%     for i=1:satnum_L1-1
%         check_L1(SD_all_rho(i,4),:) = SD_all_L1(i,:);             %二つの衛星（基準衛星とその他）を引いたrho 
%     end
%    cycleslip_check(:,epoch)=check_rho(:,1)-lam1G*check_L1(:,1);
%  ----------------------------------------------------------------                      
    if isempty(orgxyz) && ~isnan(b)         % ENU座標原点が未指定なら測位結果を使う
    orgxyz = x;
    orgxyz_SD =x_SD;
    end
        
    
    
    enu = xyz2enu(x, orgxyz);                                   % ENU座標
    enu_SD = xyz2enu(x_SD, orgxyz);                                   % ENU座標


    llh = xyz2llh(x).*[RAD2DEG; RAD2DEG; 1];                    % 測地座標
    llh_SD = xyz2llh(x_SD).*[RAD2DEG; RAD2DEG; 1];                    % 測地座標



      % 測位結果格納
    %--------------------------------------------
    Result.lspp.time(epoch, :) = [epoch Rnx.time.week Rnx.time.sow Rnx.time.ymdhms];
    Result.lspp.pos(epoch, :)  = [x' llh' enu'];
%     Result.lspp.dtr(epoch, 1)  = b/CC;
%     Result.lspp.res(epoch, prn_u-1) = res'; 
    Result.lspp.prn.v(epoch, prn_v)  =prn_v';
    Result.lspp.prn.vc2(epoch, prn_v_c2)  =prn_v_c2';
    Result.lspp.prn.a1(epoch, prn_a{1,1})  =prn_a{1,1}';
    Result.lspp.prn.a2(epoch, prn_a{1,2})  =prn_a{1,2}';
    Result.lspp.prn.u1(epoch, prn_u{1,1})  =prn_u{1,1}';
    Result.lspp.prn.u2(epoch, prn_u{1,2})  =prn_u{1,2}';   
    Result.lspp.satnum(epoch, :) = [length(prn_v) length(prn_v_c2) length(prn_a{1,1}) length(prn_a{1,2}) length(prn_u{1,1}) length(prn_u{1,2})];

    % 測位結果格納_一重差
    %--------------------------------------------
    Result.lspp.time_SD(epoch, :) = [epoch Rnx.time.week Rnx.time.sow Rnx.time.ymdhms];
    Result.lspp.pos_SD(epoch, :)  = [x_SD' llh_SD' enu_SD'];
    Result.lspp.pos_SDA(epoch, :)  = [x_SDA' llh_SD' enu_SD']; 
%     Result.lspp.dtr(epoch, 1)  = b/CC;
%     Result.lspp.res(epoch, prn_u-1) = res'; 
    Result.lspp.prn.v_SD(epoch, prn_v)  =prn_v';
    Result.lspp.prn.a1_SD(epoch, prn_a{1,1})  =prn_a{1,1}';
    Result.lspp.prn.a2_SD(epoch, prn_a{1,2})  =prn_a{1,2}';
    Result.lspp.prn.u1_SD(epoch, prn_u{1,1})  =prn_u{1,1}';
    Result.lspp.prn.u2_SD(epoch, prn_u{1,2})  =prn_u{1,2}';
    Result.lspp.satnum_SD(epoch, :) = [length(prn_v) length(prn_v_c2) length(prn_a{1,1}) length(prn_a{1,2}) length(prn_u{1,1}) length(prn_u{1,2})];

    % 測位結果表示
    %--------------------------------------------
%     s1=sprintf("%7d | ",epoch);
%     s2=sprintf("%4d %02d %02d %02d:%02d:%06.3f | ",Rnx.time.ymdhms);
%     s3=sprintf("%11.4f %11.4f %11.4f | ", enu);
%     s4=sprintf("%2d | ",length(prn_u));
%     s5=sprintf("PRN: ");
%     s6=sprintf("%2d  ",sort(prn_u));
%     s=strcat(s1,s2,s3,s4,s5,s6);
%     message = '';
%     fprintf("%s\n", s);    
    s1=sprintf("%7d | ",epoch);
    s2=sprintf("%4d %02d %02d %02d:%02d:%06.3f | ",Rnx.time.ymdhms);
    s3=sprintf("%11.4f %11.4f %11.4f | ", enu_SD);
    s4=sprintf("%2d | ",length(prn_u{1,1}));
    s5=sprintf("PRN: ");
    s6=sprintf("%2d  ",sort(prn_u{1,1}));
    s=strcat(s1,s2,s3,s4,s5,s6);
    message = '';
    fprintf("%s\n", s);    
    


    
    
    SD = [];
    dtsv_SD = [];
    trop = [];
end % end of [while 1]
fclose(fido);

how_epoch=260;                                                              %何エポック分二重差をとるか


%---------------------------------------------------------------------------
% MEAN_s_E=mean(Result.lspp.pos(1:60,7));
% MEAN_e_E=mean(Result.lspp.pos(end-60:end,7));
% MEAN_s_N=mean(Result.lspp.pos(1:60,8));
% MEAN_e_N=mean(Result.lspp.pos(end-60:end,8));
% x_mean=mean(Result.lspp.pos_SD(1:60,1)); 
% y_mean=mean(Result.lspp.pos_SD(1:60,2)); 
% z_mean=mean(Result.lspp.pos_SD(1:60,3));
MEAN_s_E=mean(Result.lspp.pos(1:how_epoch,7));
MEAN_e_E=mean(Result.lspp.pos(end-how_epoch:end,7));
MEAN_s_N=mean(Result.lspp.pos(1:how_epoch,8));
MEAN_e_N=mean(Result.lspp.pos(end-how_epoch:end,8));
% x_mean=mean(Result.lspp.pos_SD(1:how_epoch,1)); 
% y_mean=mean(Result.lspp.pos_SD(1:how_epoch,2)); 
% z_mean=mean(Result.lspp.pos_SD(1:how_epoch,3));
% 
% xyz_mean=[x_mean; y_mean; z_mean]';


% %      satxyz_kouhan{1:281,1}=
%      A=new_SD_2{361:641,1}(1:32,2:4);
%      satxyz_kouhan{1:281,1}=new_SD_2{360:641,1};
ref_sat=19;                             

save('Base66NOVA.mat');



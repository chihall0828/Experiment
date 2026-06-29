%
%
%　　課　題
%　　　　　　基準衛星が固定出ないと対応できない
%           コード擬似距離が無くて搬送波がある場合には対応しない
%
%KKK2.m , DD_Carrier_time_test3_a_ROVER.m と一緒に使う
%BASE





clear
set_global;
est_prm.orgxyz = [-3.717385001215032e+06;3.708666803044834e+06;3.608714720015201e+06];                                     % ENU座標の原点 empty
est_prm.gps=1;
est_prm.c1g=1;
est_prm.l1g=1;
est_prm.name.GL1code=['C1'];
est_prm.name.GL1phase=['L1'];


est_prm.file.rovobs = './Data/Comparison/base/COM7_211209_064115_BASE.obs';          % 観測データファイル
est_prm.file.rovnav = {'./Data/Comparison/base/COM7_211209_064115_BASE.nav'};        % 航法データファイル


est_prm.stime  = '2021/12/09/06/30/00';                         % 開始時刻
est_prm.etime  = '2021/12/09/06/50/00';                         % 終了時刻
est_prm.reject.G = [];                                          % 除外対象の衛星
est_prm.mask = 30;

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
Result.lspp.satnum = NaN(te, 3);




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
    prn_v = prn.r.c1g;                               % 記録されている全GPS衛星prnを抽出
    prn_v_L1a = prn.r.l1g;                               % 記録されている全GPS衛星prnを抽出
    rho_v = data.C1G_rov;                                     % C1Cの全データを抽出
    L1a= data.L1G_rov;                                    % L1Cの全データを抽出 L1波長はすでに乗算済み
    
    [prn_x,index_rho,index_c] = intersect(prn_v,prn_v_L1a);
    prn_v = prn_x;
    prn_v_L1a = prn_x;
    rho_v = rho_v(index_rho);
    L1a = L1a(index_c);

%     rho_v
%     L1=carrier*lam1G;

    %     -----------L1準備------------------------------------------------------------------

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
%　単独測位，仰角マスク------------------------------------------------------------------------------------  
    [prn_a, rho_a, sat_xyz_a, sat_vel_a, dtsv_a] = sat_posG(Rnx.time, prn_v, Eph, rho_v, 1);%prnで指定された衛星の座標，衛星時計誤差を求めて返します

    irejG = ismember(prn_a, rejG);                              % 除外衛星に対してtrue
    iuG = ~irejG;                                               % 使用衛星に対してtrue
    prn_u = prn_a(iuG);                                         % 使用衛星のデータを抽出
    rho_u = rho_a(iuG);
    sat_xyz_u = sat_xyz_a(:,iuG);
    dtsv_u = dtsv_a(iuG);
    
    [x, b, res] = ppls_simple0(sat_xyz_u, rho_u, dtsv_u, x, b, [], [], []);
    [ele,azi,ee] = azel(x,sat_xyz_a);
    ii = find(ele*180/pi>est_prm.mask);
    prn_u = prn_a(ii);                                         % 使用衛星のデータを抽出
    rho_u = rho_a(ii);
    sat_xyz_u = sat_xyz_a(:,ii);
    dtsv_u = dtsv_a(ii);    
    
    [prn_c,index_rho,index_carrier] = intersect(prn_u,prn_v_L1a);
    prn_v_L1 = prn_c;
    L1 = L1a(index_carrier);
          

    
    %------------一重差をとって座標を求める+α--------------------------------------
    xA = [-3760890.06495621; 3636674.54749793; 3636528.59537573];   %固定する1エポック目のSDの値(xA)とその受信機時計誤差(B)の値
    B = -693061.543802196;
    [x, b, res, x_SD, SD_A_1,  H_SD, SD_A_L1_1, H_SD_L1,satnum_L1, SD_all_L1, SD_all_rho, N, N_SD, x_SDA, SD_A_1A, SD_A_L1_1A, SD_all_L1A, SD_all_rhoA] = ppls_simple_DD_carrier_2(sat_xyz_u, rho_u, dtsv_u, x_SD, x, xA, b, B, [], [], [], prn_u, rho_u, epoch, L1, prn_v_L1);
%     [x, b, res, x_SD, SD_A_1,  H_SD, SD_A_L1_1, H_SD_L1, satnum_L1, SD_all_L1, SD_all_rho, N, N_SD] = ppls_simple_DD_carrier(sat_xyz_u, rho_u, dtsv_u, x_SD, x, b, [], [], [], prn_u, rho_u, epoch, L1, prn_v_L1);
    


            % -----------------------------確認用（rhoとL1の数，基準衛星)--------------------------------
              All_satnum_L1(epoch,:)=[length(L1); length(rho_u)];
              All_ele(epoch,:)=[SD_A_1(1,8) SD_A_L1_1(1,8)];                             %基準衛星を記録（rho）
              for i=1:length(prn_v_L1)
                   N_1(prn_v_L1(i,:),epoch) = N(i,:);   
              end
              for i=1:length(prn_v_L1)-1
                  N_SD_1(SD_A_L1_1(i+1,8),epoch) = N_SD(i,:);
              end
            %-------------------------------------------------------------------------------------------
            
            
            
%     %-------------SD_A_1のセル配列-----------------------------------------------
% 
%         ref_sat(epoch,1)=SD_A_1(1,8);                                       %reference satellite(基準衛星)　確認用
          SD_2{epoch,1} = SD_A_1; %SD_A_1=[1:仰角　2:衛星座標x 3:y座標 4:z座標 5:コード　6:衛星時計誤差 7:衛星と受信機のノルム 8:使用衛星番号]
          SD_3{epoch,1} = SD_all_rho; %SD_A_2=[1:コード衛星間差rho　2:衛星時計誤差 3:衛星と受信機のノルム 4:基準衛星以外の衛星番号]
          H_SD_sat=horzcat(H_SD(:,1:3),SD_A_1(2:end,8));
%        
          SD_5{epoch,1}=SD_A_L1_1;
%         H_SD{epoch,1} = H_SD_sat;
% 
%         
%-------------二重差準備(衛星整理)前のエポックと後のエポックの衛星の数を合わせる------------------------------------------------------     
      
        %GPSは衛星最大32機．空行列を用意する
        new_SD_2a{epoch,1} = NaN(32,8);
        new_SD_3a{epoch,1} = NaN(32,4);
        new_H_SD{epoch,1} = NaN(32,4);
        new_SD_4a{epoch,1} = NaN(32,4);
        new_SD_5a{epoch,1} = NaN(32,9);
        new_SD_6a{epoch,1} = NaN(32,4); %KF付き二重差計算用のnew_SD_3
        new_SD_7a{epoch,1} = NaN(32,4); %KF付き二重差計算用のnew_SD_4       
        
%    
    for i=1:length(prn_u)
        new_SD_2a{epoch,1}(SD_A_1(i,8),:) = SD_A_1(i,:);                     %一重差とる前の値
    end
    
    for i=1:length(prn_u)-1
        new_SD_3a{epoch,1}(SD_all_rho(i,4),:) = SD_all_rho(i,:);             %二つの衛星（基準衛星とその他）を引いたrho
        new_SD_6a{epoch,1}(SD_all_rho(i,4),:) = SD_all_rhoA(i,:);             %二つの衛星（基準衛星とその他）を引いたrho
        new_H_SD{epoch,1}(H_SD_sat(i,4),:) = H_SD_sat(i,:);
    end
    
    for i=1:satnum_L1
        new_SD_5a{epoch,1}(SD_A_L1_1(i,8),:) = SD_A_L1_1(i,:);                     %一重差とる前の値
    end
    
    for i=1:satnum_L1-1
        new_SD_4a{epoch,1}(SD_all_L1(i,4),:)=SD_all_L1(i,:);                 %二つの衛星（基準衛星とその他)を引いたL1
        new_SD_7a{epoch,1}(SD_all_L1(i,4),:)=SD_all_L1A(i,:);                 %二つの衛星（基準衛星とその他)を引いたL1
    end
%   --------------------サイクルスリップしているかチェックする--------------------      
%擬似距離と搬送波×λ（波長）の差をとって，それがゼロに近づけば，サイクルスリップの心配はない？ことになる．
%--------------------------------------------------------------------------------
    for i=1:length(prn_u)-1
        check_rho(SD_all_rho(i,4),:) = SD_all_rho(i,:);             %二つの衛星（基準衛星とその他）を引いたrho 
    end
    for i=1:satnum_L1-1
        check_L1(SD_all_rho(i,4),:) = SD_all_L1(i,:);             %二つの衛星（基準衛星とその他）を引いたrho 
    end
   cycleslip_check(:,epoch)=check_rho(:,1)-lam1G*check_L1(:,1);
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
    Result.lspp.prn.a(epoch, prn_a)  =prn_a';
    Result.lspp.prn.u(epoch, prn_u)  =prn_u';
    Result.lspp.satnum(epoch, :) = [length(prn_v) length(prn_a) length(prn_u)];

    % 測位結果格納_一重差
    %--------------------------------------------
    Result.lspp.time_SD(epoch, :) = [epoch Rnx.time.week Rnx.time.sow Rnx.time.ymdhms];
    Result.lspp.pos_SD(epoch, :)  = [x_SD' llh_SD' enu_SD'];
    Result.lspp.pos_SDA(epoch, :)  = [x_SDA' llh_SD' enu_SD']; 
%     Result.lspp.dtr(epoch, 1)  = b/CC;
%     Result.lspp.res(epoch, prn_u-1) = res'; 
    Result.lspp.prn.v_SD(epoch, prn_v)  =prn_v';
    Result.lspp.prn.a_SD(epoch, prn_a)  =prn_a';
    Result.lspp.prn.u_SD(epoch, prn_u)  =prn_u';
    Result.lspp.satnum_SD(epoch, :) = [length(prn_v) length(prn_a) length(prn_u)];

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
    s4=sprintf("%2d | ",length(prn_u));
    s5=sprintf("PRN: ");
    s6=sprintf("%2d  ",sort(prn_u));
    s=strcat(s1,s2,s3,s4,s5,s6);
    message = '';
    fprintf("%s\n", s);    
    


    
    
    SD = [];
    dtsv_SD = [];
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
x_mean=mean(Result.lspp.pos_SD(1:how_epoch,1)); 
y_mean=mean(Result.lspp.pos_SD(1:how_epoch,2)); 
z_mean=mean(Result.lspp.pos_SD(1:how_epoch,3));

xyz_mean=[x_mean; y_mean; z_mean]';


% %      satxyz_kouhan{1:281,1}=
%      A=new_SD_2{361:641,1}(1:32,2:4);
%      satxyz_kouhan{1:281,1}=new_SD_2{360:641,1};
ref_sat=32;                             

save('kokomadea.mat');



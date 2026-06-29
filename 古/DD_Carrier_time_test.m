%
%
%　　課　題
%　　　　　　基準衛星が固定出ないと対応できない
%           コード擬似距離が無くて搬送波がある場合には対応しない






clear
set_global;
est_prm.orgxyz = [-3.717385001215032e+06;3.708666803044834e+06;3.608714720015201e+06];                                     % ENU座標の原点 empty
est_prm.gps=1;
est_prm.c1g=1;
est_prm.l1g=1;
est_prm.name.GL1code=['C1C'];
est_prm.name.GL1phase=['L1C'];


est_prm.file.rovobs = './Data/Kinematic/COM6_210612_050644_rover1.obs';          % 観測データファイル
est_prm.file.rovnav = {'./Data/Kinematic/COM6_210612_050644_rover1.nav'};        % 航法データファイル
est_prm.stime  = '2021/06/12/05/54/40';                         % 開始時刻
est_prm.etime  = '2021/06/12/06/04/30';                         % 終了時刻
est_prm.reject.G = [];                                          % 除外対象の衛星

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
    prn_v_L1 = prn.r.l1g;                               % 記録されている全GPS衛星prnを抽出
    rho_v = data.C1G_rov;                                     % C1Cの全データを抽出
    L1= data.L1G_rov;                                    % L1Cの全データを抽出
    
%     rho_v
%     L1=carrier*lam1G;

    %     -----------L1準備------------------------------------------------------------------

    ephi = eph_search(Rnx.time, prn_v_L1, Eph);                                          % 最適なエフェメリスの探索
    noeph = prn_v_L1(isnan(ephi));
    if ~isempty(noeph)
        tmp = strcat('->No eph:', sprintf('%d,', noeph));                       % エフェメリスが無い衛星PRNを格納（表示用）
        message = strcat(message, tmp);  
    end
    exclude = find( isnan(ephi) | isnan(L1));                                  % エフェメリスが無い，擬似距離データが無い衛星を除外する
    if ~isempty(exclude)
        prn_v_L1(exclude) = [];
        ephi(exclude) = [];
        L1(exclude) = [];
    end
%　------------------------------------------------------------------------------------  
    [prn_a, rho_a, sat_xyz_a, sat_vel_a, dtsv_a] = sat_posG(Rnx.time, prn_v, Eph, rho_v, 1);%prnで指定された衛星の座標，衛星時計誤差を求めて返します

    
    irejG = ismember(prn_a, rejG);                              % 除外衛星に対してtrue
    iuG = ~irejG;                                               % 使用衛星に対してtrue
    prn_u = prn_a(iuG);                                         % 使用衛星のデータを抽出
    rho_u = rho_a(iuG);
    sat_xyz_u = sat_xyz_a(:,iuG);
    dtsv_u = dtsv_a(iuG);

    
    %------------一重差をとって座標を求める--------------------------------------
    [x, b, res, x_SD, SD_A_1,  H_SD, SD_A_L1_1, H_SD_L1, satnum_L1, SD_all_L1, SD_all_rho, N, N_SD] = ppls_simple_DD_carrier(sat_xyz_u, rho_u, dtsv_u, x_SD, x, b, [], [], [], prn_u, rho_u, epoch, L1, prn_v_L1);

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
        new_SD_2{epoch,1} = NaN(32,8);
        new_SD_3{epoch,1} = NaN(32,4);
        new_H_SD{epoch,1} = NaN(32,4);
        new_SD_4{epoch,1} = NaN(32,4);
        new_SD_5{epoch,1} = NaN(32,9);

   
    for i=1:length(prn_u)
        new_SD_2{epoch,1}(SD_A_1(i,8),:) = SD_A_1(i,:);                     %一重差とる前の値
    end
    
    for i=1:length(prn_u)-1
        new_SD_3{epoch,1}(SD_all_rho(i,4),:) = SD_all_rho(i,:);             %二つの衛星（基準衛星とその他）を引いたrho 
        new_H_SD{epoch,1}(H_SD_sat(i,4),:) = H_SD_sat(i,:);
    end
    
    for i=1:satnum_L1
        new_SD_5{epoch,1}(SD_A_L1_1(i,8),:) = SD_A_L1_1(i,:);                     %一重差とる前の値
    end
    
    for i=1:satnum_L1-1
        new_SD_4{epoch,1}(SD_all_L1(i,4),:)=SD_all_L1(i,:);                 %二つの衛星（基準衛星とその他)を引いたL1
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
ref_sat=17;  


%基準衛星17
% % % %-------------二重差をとって座標を求める(基準衛星が一定であることを前提とする．)---------------------------------------
epoch_2=0;
% starttime_f=
% 
% starttime_l=

while epoch_2 < how_epoch

 epoch_2 = epoch_2 + 1;
   orgxyz_DD=(Result.lspp.pos_SD(epoch_2,1:3))';

if  isempty(x_DD)||any(isnan(x_DD)); x_DD=[0;0;0]; end                      % xの初期値が空またはNaNが含まれる->原点をセット
  
  rho_dtsv_tr_DD_nan{epoch_2,1}=new_SD_3{epoch_2,1}-new_SD_3{epoch_2+300,1}; %rho:{}(:,1), dtsv:{}(:,2)
  L1_dtsv_tr_DD_nan{epoch_2,1}=new_SD_4{epoch_2,1}-new_SD_4{epoch_2+300,1};
  
  
%------------★rho★とNaNの数を合わせるための道具--------------------------------------------
     NaN_fit{epoch_2,1}=ismissing(rho_dtsv_tr_DD_nan{epoch_2,1}(:,1));
     NaN_fit_1{epoch_2,1}=double(NaN_fit{epoch_2,1});
     NaN_fit_2{epoch_2,1}=standardizeMissing(NaN_fit_1{epoch_2,1}(:,1),1);     %次元が合わない場合NaN_fit_2を足す

     
%------------★L1★とNaNの数を合わせるための道具--------------------------------------------
     NaN_fit_4{epoch_2,1}=ismissing(L1_dtsv_tr_DD_nan{epoch_2,1}(:,1));
     NaN_fit_5{epoch_2,1}=double(NaN_fit_4{epoch_2,1});
     NaN_fit_6{epoch_2,1}=standardizeMissing(NaN_fit_5{epoch_2,1}(:,1),1);     %次元が合わない場合NaN_fit_2を足す 
     
     
   satxyz_SD_nan{epoch_2,1}(:,1:3) = new_SD_2{epoch_2+300,1}(:,2:4)+NaN_fit_2{epoch_2,1};
   satxyz_SD_nan_L1{epoch_2,1}(:,1:3)=new_SD_5{epoch_2+300,1}(:,2:4)+NaN_fit_6{epoch_2,1};
%-------------------------------------------------------------------------------------- 
  
  satxyz_SD{epoch_2,1}(:,1:3)=rmmissing(satxyz_SD_nan{epoch_2,1}(:,1:3));
  satxyz_SD_L1{epoch_2,1}(:,1:3)=rmmissing(satxyz_SD_nan_L1{epoch_2,1}(:,1:3));
%-----------------------rho_DD--------------------------------------------------------
  rho_DD_nan{epoch_2,1}(:,1)=rho_dtsv_tr_DD_nan{epoch_2,1}(:,1);
  rho_DD = rho_DD_nan{epoch_2,1}(~isnan(rho_DD_nan{epoch_2,1}));            %rho_DD　NaN行削除 
% ----------------------L1_DD---------------------------------------------------------
  L1_DD_nan{epoch_2,1}(:,1) = L1_dtsv_tr_DD_nan{epoch_2,1}(:,1);
  L1_DD = L1_DD_nan{epoch_2,1}(~isnan(L1_DD_nan{epoch_2,1}));
    

%--------------------R------------------------------------------------------
    R_DD = eye(length(rho_DD)+length(L1_DD));                                             % 重み行列なし    ->単位行列セット

    
%---------------trの準備-----------------------------------------------------

   tr_DD_A_p=norm((Result.lspp.pos_SD(epoch_2,1:3))-(new_SD_2{epoch_2+300,1}(ref_sat,2:4)));      %★①x_SDと後半エポックのノルム
   tr_DD_A_p_L1=norm((Result.lspp.pos_SD(epoch_2,1:3))-(new_SD_5{epoch_2+300,1}(ref_sat,2:4)));
  for i=1:32
      tr_DD_A_q_nan_1(i,:)=norm(( Result.lspp.pos_SD(epoch_2,1:3))-(satxyz_SD_nan{epoch_2,1}(i,1:3))); %★②nanあり
      tr_DD_A_q_nan_1_L1(i,:)=norm(( Result.lspp.pos_SD(epoch_2,1:3))-(satxyz_SD_nan_L1{epoch_2,1}(i,1:3))); %★②nanあり
  end
%   AAA{epoch_2,1}(:,1)=tr_DD_A_q_nan_1;
  tr_DD_A_q_nan=tr_DD_A_q_nan_1+NaN_fit_2{epoch_2,1};                         %追加
  tr_DD_A_q_nan_L1=tr_DD_A_q_nan_1_L1+NaN_fit_6{epoch_2,1};                         %追加

  tr_DD_A_q=rmmissing(tr_DD_A_q_nan);                                                           %★②  
  tr_DD_A_q_L1=rmmissing(tr_DD_A_q_nan_L1);                                                           %★②                                                                 

  tr_DD_p=(Result.lspp.pos_SD(epoch_2,1:3)-new_SD_2{epoch_2+300,1}(ref_sat,2:4))./tr_DD_A_p;    %③
  tr_DD_p_L1=(Result.lspp.pos_SD(epoch_2,1:3)-new_SD_5{epoch_2+300,1}(ref_sat,2:4))./tr_DD_A_p_L1;    %③

  
      for j=1:length(tr_DD_A_q)
          tr_DD_q(j,:)=(Result.lspp.pos_SD(epoch_2,1:3)-satxyz_SD{epoch_2,1}(j,1:3))./tr_DD_A_q(j,1);    %④
      end
      for j=1:length(tr_DD_A_q_L1)
%           A(j,:)=(Result.lspp.pos_SD(epoch_2,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3));
%           B(j,:)=tr_DD_A_q_L1(j,1);
%           C(j,:)=A./B;
          tr_DD_q_L1(j,:)=(Result.lspp.pos_SD(epoch_2,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④
      end
%   EEE{epoch_2,1}(:,1:3)=tr_DD_q_1;
%   DDD{epoch_2,1}(:,1:3)=tr_DD_q;
  
  for k=1:32
      tr_DD_nan(k,1)=new_SD_3{epoch_2,1}(k,3)-tr_DD_A_p+tr_DD_A_q_nan(k,1);  %⑤
      tr_DD_nan_L1(k,1)=new_SD_4{epoch_2,1}(k,3)-tr_DD_A_p_L1+tr_DD_A_q_nan_L1(k,1);  %⑤
  end
%   tr_DD_nan=tr_DD_nan_1+NaN_fit_2{epoch_2,1}
  tr_DD=rmmissing(tr_DD_nan);
  tr_DD_L1=rmmissing(tr_DD_nan_L1);

  
%   tr_DD_B_nan=new_SD_3{epoch_2,1}(:,3);                                      %tr_SD
%   tr_DD_nan=-tr_DD_B_nan+tr_DD_A_nan;                                        %tr_DD
%   tr_DD =tr_DD_nan(~isnan(tr_DD_nan));                                       %tr_DD　NaN行削除
%   tr_DD_A =rmmissing(tr_DD_A_nan);                                           %tr_DD　NaN行削除
%   tr_DD_B =rmmissing(tr_DD_B_nan);                                 %tr_DD　NaN行削除
    
    tx_DD=(Result.lspp.pos_SD(epoch_2,1:3))';
 
%-----------------H_DDの準備---- N(整数値バイアスを推定するときの） ---------------------------------------------
% %    H_DD_rho(:,1:3) = -tr_DD_p+tr_DD_q; 
% %    H_DD_rho(:,4:3+length(L1_DD))=zeros(length(rho_DD),length(L1_DD));
% %    H_DD_L1(:,1:3) = -tr_DD_p_L1+tr_DD_q_L1;
% %    H_DD_L1(:,4:3+length(L1_DD))=lam1G*eye(length(L1_DD));
% %    H_DD=[H_DD_rho; H_DD_L1];
   
%-----------------H_DDの準備---- N(整数値バイアスを推定しないときの） ---------------------------------------------

   H_DD_rho(:,1:3) = -tr_DD_p+tr_DD_q; 
   H_DD_L1(:,1:3) = -tr_DD_p_L1+tr_DD_q_L1;
   H_DD=[H_DD_rho; H_DD_L1];
   
%-----------------二重差最小二乗-----------------------------------------------------------------------------------
    for i = 1 
        y_DD_rho = rho_DD - tr_DD + H_DD_rho(:,1:3)*tx_DD;
        y_DD_L1 = L1_DD - tr_DD_L1 + H_DD_L1(:,1:3)*tx_DD;
        y_DD=[y_DD_rho; y_DD_L1];
        x_DD = inv(H_DD'*inv(R_DD)*H_DD)*H_DD'*inv(R_DD)*y_DD;
    end
 %-----------------------------------------------------------------------------------------------------------------
 N_DD=x_DD(4:end);
% 
%     if isempty(orgxyz) && ~isnan(b)                                         % ENU座標原点が未指定なら測位結果を使う
%         orgxyz_DD =x_DD;
%     end
% %
% N_DD_1{epoch_2,1}=N_DD;

%           N_DD_1(epoch,1) = NaN(32,epoch);
%--------------------- 整数値バイアスを考えるとき整数値バイアスのcheck--------------------------
% %               for i=1:length(L1_DD)
% %                   NaNNaN=find(NaN_fit_6{epoch_2,1}==0);
% %                   N_DD_1(NaNNaN(i,1),epoch_2)=N_DD(i,1);
% %               end
% % %         
% --------------------------------------------------------------------------------------------
    DD(epoch_2,1)=norm(x_DD(1:3));
    
 %------------------------------プログラム確認用格納----------------------------------------------------------------
 
 DD_result.tr_DD_p_A(epoch_2,1)=tr_DD_A_p;                                %①
 DD_result.tr_DD_q_A{epoch_2,1}=tr_DD_A_q;                                %②
 DD_result.tr_DD_p(epoch_2,:)=tr_DD_p;                                    %③
 DD_result.tr_DD_q{epoch_2,1}=tr_DD_q;                                    %④
 DD_result.rho_DD{epoch_2,1}=rho_DD;
 DD_result.tr_DD{epoch_2,1}=tr_DD;
 DD_result.H_DD{epoch_2,1}=H_DD;
 DD_result.x_DD(epoch_2,:)=x_DD(1:3)';
%  DD_result.
%  DD_result.
%  DD_result.
 
 DD_result.length(epoch_2,:)=[length(rho_DD) length(tr_DD) length(H_DD) length(tr_DD_p) length(tr_DD_q) length(tr_DD_A_q)];

 
   
    enu_DD = xyz2enu(x_DD(1:3), orgxyz_DD);                                   % ENU座標
    enu_norm(epoch_2,1)=norm(enu_DD(1:2,1));
    enu_SA = enu_norm - 5;
    enu_mean=mean(enu_norm(2:end,1));
    llh_DD = xyz2llh(x_DD(1:3)).*[RAD2DEG; RAD2DEG; 1];                    % 測地座標

 
 
    
    
    
     % 測位結果格納_二重差
    %--------------------------------------------
    Result.lspp.pos_DD(epoch_2, :)  = [x_DD(1:3)' llh_DD' enu_DD'];
%     Result.lspp.dtr(epoch, 1)  = b/CC;
% %     Result.lspp.res(epoch, prn_u-1) = res'; 
%     Result.lspp.prn.v_DD(epoch, prn_v)  =prn_v';
%     Result.lspp.prn.a_DD(epoch, prn_a)  =prn_a';
%     Result.lspp.prn.u_dD(epoch, prn_u)  =prn_u';
%     Result.lspp.satnum_SD(epoch, :) = [length(prn_v) length(prn_a) length(prn_u)];
   s1=sprintf("%7d | ",epoch_2);
%     s2=sprintf("%4d %02d %02d %02d:%02d:%06.3f | ",Rnx.time.ymdhms);
    s3=sprintf("%11.4f %11.4f %11.4f | ", x_DD(1:3));
%     s4=sprintf("%2d | ",length(prn_u));
%     s5=sprintf("PRN: ");
%     s6=sprintf("%2d  ",sort(prn_u));
    s=strcat(s1,s3);
    message = '';
    fprintf("%s\n", s);    
 
    

 H_DD=[];
 H_DD_rho=[];
 H_DD_L1=[];
 
 tr_DD_A_p=[];
 tr_DD_A_p_L1=[];

 tr_DD_A_q_nan_1=[];
 tr_DD_A_q_nan_1_L1=[];
 
 tr_DD_A_q_nan=[];
 tr_DD_A_q_nan_L1=[];
 
 tr_DD_A_q=[];
 tr_DD_A_q_L1=[];
 
 tr_DD_p=[];
 tr_DD_p_L1=[];
 
 tr_DD_nan=[];
 tr_DD_nan_L1=[];
 
 tr_DD=[];
 tr_DD_L1=[];
 
 tr_DD_q=[];
 tr_DD_q_L1=[];
 N_DD=[];
 
end


%   enu_mean=mean(enu_norm(2:end,1));
     enu_mean=mean(enu_norm(1:end,1));




% Resultの余分を削除
%--------------------------------------------
if epoch < te
    drow = epoch+1 : te;
    Result.lspp.time(drow, :) = [];
    Result.lspp.pos(drow, :)  = [];
    Result.lspp.dtr(drow)  = [];
    Result.lspp.res(drow, :) = [];
    Result.lspp.prn.v(drow, :)  = [];
    Result.lspp.prn.a(drow, :)  = [];
    Result.lspp.prn.u(drow, :)  = [];
    Result.lspp.satnum(drow, :) = [];
end

% 測位結果のプロット
%--------------------------------------------
% % % % % EN平面座標
% % EN平面座標
figure
% scatter(Result.lspp.pos(1:60,7),Result.lspp.pos(1:60,8))

scatter(Result.lspp.pos(end-how_epoch:end,7)-MEAN_s_E,Result.lspp.pos(end-how_epoch:end,8)-MEAN_s_N) 
hold on
% scatter(Result.lspp.pos_DD(2:60,7),Result.lspp.pos_DD(2:60,8))
 scatter(Result.lspp.pos_DD(2:how_epoch,7),Result.lspp.pos_DD(2:how_epoch,8))

hold on
scatter(MEAN_s_E-MEAN_s_E,MEAN_s_N-MEAN_s_N,'g')
legend('単独測位 一重差','単独測位　二重差')
xticks(-5:1:1)
yticks(0.5:1:5.5)
% hold on
% scatter(Result.lspp.pos_SD(1:60,7),Result.lspp.pos_SD(1:60,8))   
% hold on
% scatter(Result.lspp.pos_SD(end-60:end,7),Result.lspp.pos_SD(end-60:end,8))   

xlabel('E [m]');
ylabel('N [m]');
axis equal
grid on



figure
% % E座標時系列
subplot(2,1,1)
plot(Result.lspp.time(:,1),Result.lspp.pos(:,7))                            %xyz最小二乗推定値
hold on
plot(Result.lspp.time_SD(:,1),Result.lspp.pos_SD(:,7))                      %一重差(受信機時計誤差あり）
 

xlabel('Epoch');
ylabel('E [m]');
grid on

% % N座標時系列
subplot(2,1,2)
plot(Result.lspp.time(:,1),Result.lspp.pos(:,8))
hold on
plot(Result.lspp.time_SD(:,1),Result.lspp.pos_SD(:,8))
hold on
plot(Result.lspp.time_SD(1:how_epoch,1),Result.lspp.pos_SD(1:how_epoch,8))

xlabel('Epoch');
ylabel('N [m]');
% grid on
% 
% %二重差移動距離
figure
plot(enu_norm(2:end,1))
axis([0 260 0 9])
xlabel('エポック');
ylabel('移動距離[m]');

figure
plot(enu_SA(2:end,1))
axis([0 260 -5 5])
xlabel('エポック');
ylabel('差分');

enu_SA2 = enu_SA.^2;
figure
plot(enu_SA2(2:end,1))
axis([0 260 0 9])
xlabel('エポック');
ylabel('差分二乗');


% 
% 
% % % U座標時系列
% % subplot(3,1,3)
% % plot(Result.lspp.time(:,1),Result.lspp.pos(:,9))
% % hold on
% % plot(Result.lspp.time(:,1),Result.lspp.pos_SD(:,9))
% % hold on
% % plot(Result.lspp.time(1:281,1),Result.lspp.pos_SD(1:281,9))
% % hold on
% % plot(Result.lspp.time(301:end,1),Result.lspp.pos_SD(301:end,9))
% % hold on
% % plot(Result.lspp.time(301:360,1),Result.lspp.pos_SD(301:360,9))
% % % hold on
% % % plot(Result.lspp.time(:,1),Result.lspp.pos_SD_B(:,9),'g')
% % 
% % 
% % xlabel('Epoch');
% % ylabel('U [m]');
% % grid on
% 
output_kml('kinematic.kml',[Result.lspp.time(:,4:9),Result.lspp.pos(:,4:6)],'B','G');









% % % % figure
% % % % scatter(Result.lspp.pos(:,7),Result.lspp.pos(:,8))
% % % % hold on
% % % % scatter(Result.lspp.pos_SD(:,7),Result.lspp.pos_SD(:,8))   
% % % % hold on
% % % % scatter(Result.lspp.pos_SD(1:281,7),Result.lspp.pos_SD(1:281,8))       %移動前
% % % % hold on
% % % % scatter(Result.lspp.pos_SD(301:end-281,7),Result.lspp.pos_SD(301:end-281,8))   %移動後
% % % % hold on
% % % % scatter(Result.lspp.pos_SD(end-281:end,7),Result.lspp.pos_SD(end-281:end,8))   %移動後計算には含まない場所
% % % % hold on 
% % % % % hold on
% % % % % scatter(Result.lspp.pos_SD_B(:,7),Result.lspp.pos_SD_B(:,8),'g')
% % % % 
% % % % % figure
% % % % % scatter(enu_norm(:,7),Result.lspp.pos_DD(:,8))
% % % % 
% % % % 
% % % % xlabel('E [m]');
% % % % ylabel('N [m]');
% % % % axis equal
% % % % grid on
% % % % 
% % % % 
% % % % figure
% % % % % E座標時系列
% % % % subplot(3,1,1)
% % % % plot(Result.lspp.time(:,1),Result.lspp.pos(:,7))                            %xyz最小二乗推定値
% % % % hold on
% % % % plot(Result.lspp.time_SD(:,1),Result.lspp.pos_SD(:,7))                      %一重差(受信機時計誤差あり）
% % % % hold on
% % % % plot(Result.lspp.time_SD(1:281,1),Result.lspp.pos_SD(1:281,7))                      %一重差(受信機時計誤差あり）
% % % % hold on
% % % % plot(Result.lspp.time_SD(301:end-281,1),Result.lspp.pos_SD(301:end-281,7))                      %一重差(受信機時計誤差あり）
% % % % hold on
% % % % plot(Result.lspp.time_SD(end-281:end,1),Result.lspp.pos_SD(end-281:end,7)) 
% % % % 
% % % % 
% % % % 
% % % % % hold on
% % % % % plot(Result.lspp.time_SD_B(:,1),Result.lspp.pos_SD_B(:,7),'g')              %一重差（受信機時計誤差なし）
% % % % 
% % % % 
% % % % 
% % % % xlabel('Epoch');
% % % % ylabel('E [m]');
% % % % grid on
% % % % 
% % % % % N座標時系列
% % % % subplot(3,1,2)
% % % % plot(Result.lspp.time(:,1),Result.lspp.pos(:,8))
% % % % hold on
% % % % plot(Result.lspp.time_SD(:,1),Result.lspp.pos_SD(:,8))
% % % % hold on
% % % % plot(Result.lspp.time_SD(1:281,1),Result.lspp.pos_SD(1:281,8))
% % % % hold on
% % % % plot(Result.lspp.time_SD(301:end-281,1),Result.lspp.pos_SD(301:end-281,8))
% % % % hold on
% % % % plot(Result.lspp.time_SD(end-281:end,1),Result.lspp.pos_SD(end-281:end,8))
% % % % 
% % % % 
% % % % % hold on
% % % % % plot(Result.lspp.time_SD_B(:,1),Result.lspp.pos_SD_B(:,8),'g')
% % % % 
% % % % xlabel('Epoch');
% % % % ylabel('N [m]');
% % % % % grid on
% % % % 
% % % % %二重差移動距離
% % % % figure
% % % % plot(enu_norm)
% % % % 
% % % % 
% % % % 
% % % % % % U座標時系列
% % % % % subplot(3,1,3)
% % % % % plot(Result.lspp.time(:,1),Result.lspp.pos(:,9))
% % % % % hold on
% % % % % plot(Result.lspp.time(:,1),Result.lspp.pos_SD(:,9))
% % % % % hold on
% % % % % plot(Result.lspp.time(1:281,1),Result.lspp.pos_SD(1:281,9))
% % % % % hold on
% % % % % plot(Result.lspp.time(301:end,1),Result.lspp.pos_SD(301:end,9))
% % % % % hold on
% % % % % plot(Result.lspp.time(301:360,1),Result.lspp.pos_SD(301:360,9))
% % % % % % hold on
% % % % % % plot(Result.lspp.time(:,1),Result.lspp.pos_SD_B(:,9),'g')
% % % % % 
% % % % % 
% % % % % xlabel('Epoch');
% % % % % ylabel('U [m]');
% % % % % grid on
% % % % 
% % % % output_kml('kinematic.kml',[Result.lspp.time(:,4:9),Result.lspp.pos(:,4:6)],'B','G');

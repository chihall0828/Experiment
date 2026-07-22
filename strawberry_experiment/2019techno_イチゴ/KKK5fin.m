%DD_Carrier_time_test6_a,b一緒に使う
%受信機間一重差
%次元調整は各エポックごとに行列を作成，衛星の観測分は可変(行)，変数(列)を固定することで解決した．
%L2帯,LAMBDA法実装
%結果表示，KKK4と併用

clear
addpath('./G-RitZ_toolbox');
addpath('./LAMBDA');

load('./mat/u2KKK4.mat');
KKK4relative=ResultKF;
clearvars -except KKK4relative nonbias

load('u2KKK5.mat');
KKK5hikaku=Result.lspp.pos_KF(19:end, :);
clearvars -except KKK4relative nonbias KKK5hikaku;

% load('Base66A.mat');
load('Base66NOVA.mat');
pos_SDA = Result.lspp.pos_SDA;
prn_c1a = Result.lspp.prn.u1;
prn_c2a = Result.lspp.prn.u2;

clearvars -except pos_SDA new_SD_3a new_SD_4a new_SD_6a new_SD_7a prn_c1a prn_c2a KKK4relative nonbias KKK5hikaku

load('Rover66B.mat');
prn_c1b = Result.lspp.prn.u1;
prn_c2b = Result.lspp.prn.u2;

%基準局と移動局それぞれで観測できたc1,c2の使用衛星を値として格納しておく
% 
befpos=[-3760900.96950805	3636673.46283256	3636516.85745061];
% befpos=[-3760900.92730490 3636673.44428280 3636516.79835381]; %移動中over
befnova=[-3760902.19766942;3636675.13782755;3636516.30206792];

%基準衛星
% % % %-------------二重差をとって座標を求める(基準衛星が一定であることを前提とする．)---------------------------------------
epoch_2=0;

%-----KF初期値設定-----
xf = zeros(3+32+32,1);
% Pp = 100*eye(3+32+32);
% Pp = blkdiag(6.25*eye(3),2500*eye(32+32));
Pp = blkdiag(6.25*eye(3),625*eye(32+32));
% xf(1:3,1) = 3*ones(3,1);

xp = xf;  
ResultKF = [];
ResultKFnorm = [];

%-----mode設定（interval=移動時間+how_epoch．）---------
interval = 0;   %interval=0 :受信機間一重差　 interval＞0 :エポック間一重差
how_epoch = 103;    %どれだけエポック間一重差計算する？


while epoch_2 < how_epoch

 epoch_2 = epoch_2 + 1;
%     orgxyz_DD=(Result.lspp.pos_SD(epoch_2,1:3))';
%      orgxyz_DD=(pos_SDA(1,1:3))'; %baseの1エポック目の座標
     orgxyz_DD=befnova;
if  isempty(x_DD)||any(isnan(x_DD)); x_DD=[0;0;0]; end                      % xの初期値が空またはNaNが含まれる->原点をセット
  
%   rho_dtsv_tr_DD_nan{epoch_2,1}=new_SD_3{epoch_2,1}-new_SD_3{epoch_2+300,1}; %rho:{}(:,1), dtsv:{}(:,2)
%   L1_dtsv_tr_DD_nan{epoch_2,1}=new_SD_4{epoch_2,1}-new_SD_4{epoch_2+300,1};
  rho_dtsv_tr_DD_nan{epoch_2,1}=new_SD_3a{epoch_2,1}-new_SD_3b{epoch_2+interval,1};
  rho2_dtsv_tr_DD_nan{epoch_2,1}=new_SD_3a{epoch_2,2}-new_SD_3b{epoch_2+interval,2};
  L1_dtsv_tr_DD_nan{epoch_2,1}=new_SD_4a{epoch_2,1}-new_SD_4b{epoch_2+interval,1};
  L2_dtsv_tr_DD_nan{epoch_2,1}=new_SD_4a{epoch_2,2}-new_SD_4b{epoch_2+interval,2};

  [prnc1,indexxa1,indexxb1]=intersect(new_SD_3a{epoch_2,1}(:,4),new_SD_3b{epoch_2+interval,1}(:,4));
  [prnc2,indexxa2,indexxb2]=intersect(new_SD_3a{epoch_2,2}(:,4),new_SD_3b{epoch_2+interval,2}(:,4));
  [prn,indexa1,indexb1]=intersect(new_SD_4a{epoch_2,1}(:,4),new_SD_4b{epoch_2+interval,1}(:,4));
  [prn2,indexa2,indexb2]=intersect(new_SD_4a{epoch_2,2}(:,4),new_SD_4b{epoch_2+interval,2}(:,4));
  
%------------★rho★とNaNの数を合わせるための道具--------------------------------------------
     NaN_fit{epoch_2,1}=ismissing(rho_dtsv_tr_DD_nan{epoch_2,1}(:,1));
     NaN_fit_1{epoch_2,1}=double(NaN_fit{epoch_2,1});
     NaN_fit_2{epoch_2,1}=standardizeMissing(NaN_fit_1{epoch_2,1}(:,1),1);     %次元が合わない場合NaN_fit_2を足す
  
%------------★rho2★とNaNの数を合わせるための道具--------------------------------------------
     NaN_fit_3{epoch_2,1}=ismissing(rho2_dtsv_tr_DD_nan{epoch_2,1}(:,1));
     NaN_fit_4{epoch_2,1}=double(NaN_fit_3{epoch_2,1});
     NaN_fit_5{epoch_2,1}=standardizeMissing(NaN_fit_4{epoch_2,1}(:,1),1);     %次元が合わない場合NaN_fit_5を足す     
   
%------------★L1★とNaNの数を合わせるための道具--------------------------------------------
     NaN_fit_6{epoch_2,1}=ismissing(L1_dtsv_tr_DD_nan{epoch_2,1}(:,1));
     NaN_fit_7{epoch_2,1}=double(NaN_fit_6{epoch_2,1});
     NaN_fit_8{epoch_2,1}=standardizeMissing(NaN_fit_7{epoch_2,1}(:,1),1);     %次元が合わない場合NaN_fit_8を足す 

%------------★L2★とNaNの数を合わせるための道具--------------------------------------------
     NaN_fit_9{epoch_2,1}=ismissing(L2_dtsv_tr_DD_nan{epoch_2,1}(:,1));
     NaN_fit_10{epoch_2,1}=double(NaN_fit_9{epoch_2,1});
     NaN_fit_11{epoch_2,1}=standardizeMissing(NaN_fit_10{epoch_2,1}(:,1),1);     %次元が合わない場合NaN_fit_11を足す 

   satxyz_SD_nan{epoch_2,1}(:,1:3) = new_SD_2b{epoch_2+interval,1}(:,2:4)+NaN_fit_2{epoch_2,1};
   satxyz2_SD_nan{epoch_2,1}(:,1:3) = new_SD_2b{epoch_2+interval,2}(:,2:4)+NaN_fit_5{epoch_2,1};
   satxyz_SD_nan_L1{epoch_2,1}(:,1:3)=new_SD_5b{epoch_2+interval,1}(:,2:4)+NaN_fit_8{epoch_2,1};
   satxyz_SD_nan_L2{epoch_2,1}(:,1:3)=new_SD_5b{epoch_2+interval,2}(:,2:4)+NaN_fit_11{epoch_2,1};
   
% %計算に使うprn番号(基準衛星以外)を取り出す----------------------------------------------
%    A = isnan(satxyz_SD_nan{epoch_2,1}(:,1));
%    A = ~A;
%    B = isnan(satxyz2_SD_nan{epoch_2,1}(:,1));
%    B = ~B;
%    C = isnan(satxyz_SD_nan_L1{epoch_2,1}(:,1));
%    C = ~C;
%    D = isnan(satxyz_SD_nan_L2{epoch_2,1}(:,1));
%    D = ~D;
%    prn = find(A==1);
%    prn2 = find(B==1);
%    prn_L1 = find(C==1);
%    prn_L2 = find(D==1);
%-------------------------------------------------------------------------------------- 
 
  satxyz_SD{epoch_2,1}(:,1:3)=rmmissing(satxyz_SD_nan{epoch_2,1}(:,1:3));
  satxyz2_SD{epoch_2,1}(:,1:3)=rmmissing(satxyz2_SD_nan{epoch_2,1}(:,1:3));
  satxyz_SD_L1{epoch_2,1}(:,1:3)=rmmissing(satxyz_SD_nan_L1{epoch_2,1}(:,1:3));
  satxyz_SD_L2{epoch_2,1}(:,1:3)=rmmissing(satxyz_SD_nan_L2{epoch_2,1}(:,1:3));  
%-----------------------rho_DD--------------------------------------------------------
  rho_DD_nan{epoch_2,1}(:,1)=rho_dtsv_tr_DD_nan{epoch_2,1}(:,1);
  rho_DD = rho_DD_nan{epoch_2,1}(~isnan(rho_DD_nan{epoch_2,1}));            %rho_DD　NaN行削除 
%-----------------------rho2_DD--------------------------------------------------------
  rho2_DD_nan{epoch_2,1}(:,1)=rho2_dtsv_tr_DD_nan{epoch_2,1}(:,1);
  rho2_DD = rho2_DD_nan{epoch_2,1}(~isnan(rho2_DD_nan{epoch_2,1}));            %rho2_DD　NaN行削除   
% ----------------------L1_DD---------------------------------------------------------
  L1_DD_nan{epoch_2,1}(:,1) = L1_dtsv_tr_DD_nan{epoch_2,1}(:,1);
  L1_DD = L1_DD_nan{epoch_2,1}(~isnan(L1_DD_nan{epoch_2,1}));
% ----------------------L2_DD---------------------------------------------------------
  L2_DD_nan{epoch_2,1}(:,1) = L2_dtsv_tr_DD_nan{epoch_2,1}(:,1);
  L2_DD = L2_DD_nan{epoch_2,1}(~isnan(L2_DD_nan{epoch_2,1}));    
 
%--------------------R(観測雑音の分散)------------------------------------------------------
%    R_DD = eye(length(rho_DD)+length(L1_DD));                                             % 重み行列なし    ->単位行列セット 
  R_DD = blkdiag(3*eye(length(rho_DD)), 3*eye(length(rho2_DD)), 0.001*eye(length(L1_DD)), 0.001*eye(length(L2_DD)));

%---------------trの準備-----------------------------------------------------

%    Result.lspp.pos_SD(1,1:3)=xyz_mean;
%     tr_DD_A_p=norm((Result.lspp.pos_SD(epoch_2,1:3))-(new_SD_2{epoch_2+300,1}(ref_sat,2:4)));      %★①x_SDと後半エポックのノルム
%     tr_DD_A_p_L1=norm((Result.lspp.pos_SD(epoch_2,1:3))-(new_SD_5{epoch_2+300,1}(ref_sat,2:4)));
%     tr_DD_A_p=norm((Result.lspp.pos_SD(1,1:3))-(new_SD_2{epoch_2+300,1}(ref_sat,2:4)));      %★①x_SDと後半エポックのノルム
%     tr_DD_A_p_L1=norm((Result.lspp.pos_SD(1,1:3))-(new_SD_5{epoch_2+300,1}(ref_sat,2:4)));
    tr_DD_A_p=norm((pos_SDA(epoch_2,1:3))-(new_SD_2b{epoch_2+interval,1}(ref_sat,2:4)));      %★①x_SDと後半エポックのノルム
    tr_DD2_A_p=norm((pos_SDA(epoch_2,1:3))-(new_SD_2b{epoch_2+interval,2}(ref_sat,2:4)));
    tr_DD_A_p_L1=norm((pos_SDA(epoch_2,1:3))-(new_SD_5b{epoch_2+interval,1}(ref_sat,2:4)));   
    tr_DD_A_p_L2=norm((pos_SDA(epoch_2,1:3))-(new_SD_5b{epoch_2+interval,2}(ref_sat,2:4)));   
    
  for i=1:32
%       tr_DD_A_q_nan_1(i,:)=norm(( Result.lspp.pos_SD(epoch_2,1:3))-(satxyz_SD_nan{epoch_2,1}(i,1:3))); %★②nanあり
%       tr_DD_A_q_nan_1_L1(i,:)=norm(( Result.lspp.pos_SD(epoch_2,1:3))-(satxyz_SD_nan_L1{epoch_2,1}(i,1:3))); %★②nanあり
%       tr_DD_A_q_nan_1(i,:)=norm(( Result.lspp.pos_SD(1,1:3))-(satxyz_SD_nan{epoch_2,1}(i,1:3))); %★②nanあり
%       tr_DD_A_q_nan_1_L1(i,:)=norm(( Result.lspp.pos_SD(1,1:3))-(satxyz_SD_nan_L1{epoch_2,1}(i,1:3))); %★②nanあり
      tr_DD_A_q_nan_1(i,:)=norm(( pos_SDA(epoch_2,1:3))-(satxyz_SD_nan{epoch_2,1}(i,1:3))); %★②nanあり
      tr_DD2_A_q_nan_1(i,:)=norm(( pos_SDA(epoch_2,1:3))-(satxyz2_SD_nan{epoch_2,1}(i,1:3))); %★②nanあり
      tr_DD_A_q_nan_1_L1(i,:)=norm(( pos_SDA(epoch_2,1:3))-(satxyz_SD_nan_L1{epoch_2,1}(i,1:3))); %★②nanあり
      tr_DD_A_q_nan_1_L2(i,:)=norm(( pos_SDA(epoch_2,1:3))-(satxyz_SD_nan_L2{epoch_2,1}(i,1:3))); %★②nanあり
      
  end
  tr_DD_A_q_nan=tr_DD_A_q_nan_1+NaN_fit_2{epoch_2,1};                         %追加
  tr_DD2_A_q_nan=tr_DD2_A_q_nan_1+NaN_fit_5{epoch_2,1};                         %追加
  tr_DD_A_q_nan_L1=tr_DD_A_q_nan_1_L1+NaN_fit_8{epoch_2,1};                         %追加
  tr_DD_A_q_nan_L2=tr_DD_A_q_nan_1_L2+NaN_fit_11{epoch_2,1};                         %追加

  tr_DD_A_q=rmmissing(tr_DD_A_q_nan);                                                           %★②  
  tr_DD2_A_q=rmmissing(tr_DD2_A_q_nan);
  tr_DD_A_q_L1=rmmissing(tr_DD_A_q_nan_L1);                                                           %★②                                                                 
  tr_DD_A_q_L2=rmmissing(tr_DD_A_q_nan_L2);
  
%   tr_DD_p=(Result.lspp.pos_SD(epoch_2,1:3)-new_SD_2{epoch_2+300,1}(ref_sat,2:4))./tr_DD_A_p;    %③
%   tr_DD_p_L1=(Result.lspp.pos_SD(epoch_2,1:3)-new_SD_5{epoch_2+300,1}(ref_sat,2:4))./tr_DD_A_p_L1;    %③
%   tr_DD_p=(Result.lspp.pos_SD(1,1:3)-new_SD_2{epoch_2+300,1}(ref_sat,2:4))./tr_DD_A_p;    %③
%   tr_DD_p_L1=(Result.lspp.pos_SD(1,1:3)-new_SD_5{epoch_2+300,1}(ref_sat,2:4))./tr_DD_A_p_L1;    %③
  tr_DD_p=(pos_SDA(epoch_2,1:3)-new_SD_2b{epoch_2+interval,1}(ref_sat,2:4))./tr_DD_A_p;    %③
  tr_DD2_p=(pos_SDA(epoch_2,1:3)-new_SD_2b{epoch_2+interval,2}(ref_sat,2:4))./tr_DD2_A_p;
  tr_DD_p_L1=(pos_SDA(epoch_2,1:3)-new_SD_5b{epoch_2+interval,1}(ref_sat,2:4))./tr_DD_A_p_L1;    %③
  tr_DD_p_L2=(pos_SDA(epoch_2,1:3)-new_SD_5b{epoch_2+interval,2}(ref_sat,2:4))./tr_DD_A_p_L2;
  
      for j=1:length(tr_DD_A_q)
%           tr_DD_q(j,:)=(Result.lspp.pos_SD(epoch_2,1:3)-satxyz_SD{epoch_2,1}(j,1:3))./tr_DD_A_q(j,1);    %④
%           tr_DD_q(j,:)=(Result.lspp.pos_SD(1,1:3)-satxyz_SD{epoch_2,1}(j,1:3))./tr_DD_A_q(j,1);    %④
          tr_DD_q(j,:)=(pos_SDA(epoch_2,1:3)-satxyz_SD{epoch_2,1}(j,1:3))./tr_DD_A_q(j,1);    %④
      end
      for j=1:length(tr_DD2_A_q)
%           tr_DD_q(j,:)=(Result.lspp.pos_SD(epoch_2,1:3)-satxyz_SD{epoch_2,1}(j,1:3))./tr_DD_A_q(j,1);    %④
%           tr_DD_q(j,:)=(Result.lspp.pos_SD(1,1:3)-satxyz_SD{epoch_2,1}(j,1:3))./tr_DD_A_q(j,1);    %④
          tr_DD2_q(j,:)=(pos_SDA(epoch_2,1:3)-satxyz2_SD{epoch_2,1}(j,1:3))./tr_DD2_A_q(j,1);    %④
      end      
      
      for j=1:length(tr_DD_A_q_L1)
%           tr_DD_q_L1(j,:)=(Result.lspp.pos_SD(epoch_2,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④
%           tr_DD_q_L1(j,:)=(Result.lspp.pos_SD(1,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④
          tr_DD_q_L1(j,:)=(pos_SDA(epoch_2,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④
      end
      for j=1:length(tr_DD_A_q_L2)
%           tr_DD_q_L1(j,:)=(Result.lspp.pos_SD(epoch_2,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④
%           tr_DD_q_L1(j,:)=(Result.lspp.pos_SD(1,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④
          tr_DD_q_L2(j,:)=(pos_SDA(epoch_2,1:3)-satxyz_SD_L2{epoch_2,1}(j,1:3))./tr_DD_A_q_L2(j,1);    %④
      end
      
  for k=1:32
%        tr_DD_nan(k,1)=new_SD_3{epoch_2,1}(k,3)-tr_DD_A_p+tr_DD_A_q_nan(k,1);  %⑤
%        tr_DD_nan_L1(k,1)=new_SD_4{epoch_2,1}(k,3)-tr_DD_A_p_L1+tr_DD_A_q_nan_L1(k,1);  %⑤
%        tr_DD_nan(k,1)=new_SD_6{epoch_2,1}(k,3)-tr_DD_A_p+tr_DD_A_q_nan(k,1);  %⑤
%        tr_DD_nan_L1(k,1)=new_SD_7{epoch_2,1}(k,3)-tr_DD_A_p_L1+tr_DD_A_q_nan_L1(k,1);  %⑤
       tr_DD_nan(k,1)=new_SD_6a{epoch_2,1}(k,3)-tr_DD_A_p+tr_DD_A_q_nan(k,1);  %⑤
       tr_DD2_nan(k,1)=new_SD_6a{epoch_2,2}(k,3)-tr_DD2_A_p+tr_DD2_A_q_nan(k,1);  %⑤
       tr_DD_nan_L1(k,1)=new_SD_7a{epoch_2,1}(k,3)-tr_DD_A_p_L1+tr_DD_A_q_nan_L1(k,1);  %⑤ 
       tr_DD_nan_L2(k,1)=new_SD_7a{epoch_2,2}(k,3)-tr_DD_A_p_L2+tr_DD_A_q_nan_L2(k,1);
  end
  tr_DD=rmmissing(tr_DD_nan);
  tr_DD2=rmmissing(tr_DD2_nan);
  tr_DD_L1=rmmissing(tr_DD_nan_L1);
  tr_DD_L2=rmmissing(tr_DD_nan_L2);
  
    
%    tx_DD=(Result.lspp.pos_SD(epoch_2,1:3))';
%      tx_DD=(Result.lspp.pos_SD(1,1:3))';
%   tx_DD=(pos_SDA(epoch_2,1:3))';


%-----------------H_DDの準備---- N(整数値バイアス） --------------------------------------------- 
   H_DD_rho = zeros(length(prnc1),3+32+32);
   H_DD_rho(1:length(prnc1),1:3) = -tr_DD_p+tr_DD_q;
   H_DD2_rho = zeros(length(prnc2),3+32+32);
   H_DD2_rho(1:length(prnc2),1:3) = -tr_DD2_p+tr_DD2_q;      
   H_DD_L1 = zeros(length(prn),3+32+32);
   H_DD_L1(1:length(prn),1:3) = -tr_DD_p_L1+tr_DD_q_L1;
   H_DD_L2 = zeros(length(prn2),3+32+32);
   H_DD_L2(1:length(prn2),1:3) = -tr_DD_p_L2+tr_DD_q_L2;   
   for k=1:length(prn)
       H_DD_L1(k,3+prn(k))=lam1G;
   end    
   for k=1:length(prn2)
       H_DD_L2(k,3+32+prn2(k))=lam2G;
   end       
   H_DD=[H_DD_rho; H_DD2_rho; H_DD_L1; H_DD_L2]; 
   

%別に計算-----------
%    H_DD_rho(:,1:3) = -tr_DD_p+tr_DD_q;
%    H_DD2_rho(1:length(prn2),1:3) = -tr_DD2_p+tr_DD2_q;    
%    H_DD_L1(:,1:3) = -tr_DD_p_L1+tr_DD_q_L1;
%    H_DD_L2(1:length(prn2),1:3) = -tr_DD_p_L2+tr_DD_q_L2;  
%    H_DD_rho(:,4:3+length(prn)+length(prn2)) = zeros(length(prn),length(prn)+length(prn2));
%    H_DD2_rho(:,4:3+length(prn)+length(prn2)) = zeros(length(prn2),length(prn)+length(prn2));
%    H_DD_L1 = zeros(length(prn),3+length(prn)+length(prn2));
%    H_DD_L1(:,4:3+length(prn)) = lam1G*eye(length(prn));
%    H_DD_L2 = zeros(length(prn2),3+length(prn)+length(prn2));
%    H_DD_L2(:,4+length(prn):3+length(prn)+length(prn2)) = lam2G*eye(length(prn2));
%    H_DD=[H_DD_rho; H_DD2_rho; H_DD_L1; H_DD_L2]; 
   
%-----------------二重差最小二乗-----------------------------------------------------------------------------------
%     for i = 1 
% %         y_DD_rho = rho_DD - tr_DD + H_DD_rho(:,1:3)*tx_DD;
% %         y_DD_L1 = L1_DD - tr_DD_L1 + H_DD_L1(:,1:3)*tx_DD;
% %         y_DD_rho = rho_DD - tr_DD + H_DD_rho*tx_DD;
% %         y_DD_L1 = L1_DD - tr_DD_L1 + H_DD_L1*tx_DD;
%         y_DD_rho = rho_DD - tr_DD;
%         y_DD_rho2 = rho2_DD- tr_DD2;
%         y_DD_L1 = L1_DD - tr_DD_L1;
%         y_DD_L2 = L2_DD - tr_DD_L2;
%         y_DD=[y_DD_rho; y_DD_rho2; y_DD_L1; y_DD_L2];
%         tmp_DD = inv(H_DD'*inv(R_DD)*H_DD)*H_DD'*inv(R_DD)*y_DD;
%         x_DD = tmp_DD(1:3);
%         N_DD = tmp_DD(4:end);
%     end

 %-----------------次元調節(test)-------
% if epoch_2~=1
%      if length(prn_o)~=length(prn) || length(prn2_o)~=length(prn2)      
%          i = find(xp);
%          xpp = xp(i);
%          L1N = xpp(4:3+length(prn));
%          L2N = xpp(4+length(prn):end);
%        
%          [xp,Pp]=state_adjust2(prn,prn2,prn_o,prn2_o,xp,Pp,L1N,L2N,[],epoch_2);
%              1
%      end 
%  end
 %-----------------カルマンフィルタ------------------------------------------------------------------------------------------------
 if epoch_2==1
% %      Pp = eye(3+length(prn)+length(prn2));
% %      xf = ones(3+length(prn)+length(prn2),1);
% %      xp = xf;  
%整数値バイアス初期値設定----
     NH_DD=[H_DD_L1; H_DD_L2]; 
     index_Nprn=prn'+3;
     index_Nprn2=prn2'+3+32;
     NH_DD=NH_DD(:,[index_Nprn,index_Nprn2]);
     yN = [L1_DD; L2_DD]-[tr_DD_L1; tr_DD_L2];
     N = inv(NH_DD)*yN;
     index_N=[index_Nprn';index_Nprn2'];
     xf(index_N)=N;
     xp=xf;
%---------------------------
 end
    %確認用
%     yR = [rho_DD; rho2_DD] - [tr_DD; tr_DD2];
%     slip(epoch_2,1:12)=yR-yN;

    ykf = [rho_DD; rho2_DD; L1_DD; L2_DD] - [tr_DD; tr_DD2; tr_DD_L1; tr_DD_L2];
    
    pretest =H_DD*Pp*H_DD' + R_DD;
    test =inv(H_DD*Pp*H_DD' + R_DD);
    Kkf = Pp * H_DD' * inv(H_DD*Pp*H_DD' + R_DD);
    xf = xp + Kkf * (ykf - H_DD*xp);
    K_x = xf(1:3);
    K_N = xf(4:end);
    
    Pf = Pp - Kkf * H_DD * Pp;
%KFのみの結果表示------    
%     ResultKF = [ResultKF; K_x'];
%     ResultKFnorm = [ResultKFnorm; norm(K_x)];
%--------------------- 
    xp = xf;
%     Pp = Pf + eye(3+32+32);
    Pp = Pf + 0.001*eye(3+32+32);

%行列減らす--------------------
    index_prn=3+prn;
    index_prn2=3+32+prn2;
    index_KN=prn;
    index_KN2=32+prn2;
    PP=Pp([1:3,index_prn',index_prn2'],[1:3,index_prn',index_prn2']);
    KN=K_N([index_KN; index_KN2]);
%LAMBDA---------------
%     nh = K_N;
%     Qn = Pp(4:end,4:end);
%     m=length(nh);
    nh = KN;
    Qn = PP(4:end,4:end);
    m=length(nh);

    [ncheck Jcheck Jall] = lambda(Qn,nh,m,-1);


    Nche{epoch_2,1}=ncheck; 
    Ntrue{epoch_2,1}=ncheck;

%     if epoch_2==1;
%         Qxn = PP(1:3,4:end);
%         Kx = K_x -  Qxn*inv(Qn)*(nh - ncheck);
%     else
%         valid=Jall(2)/Jall(1)>=3;
%         if valid
%             Qxn = PP(1:3,4:end);
%             Kx = K_x -  Qxn*inv(Qn)*(nh - ncheck);
%         else
%             ncheck_o=Nche{epoch_2-1,1};
%             Qxn = PP(1:3,4:end);
%             Kx = K_x -  Qxn*inv(Qn)*(nh - ncheck_o);
%             Nche{epoch_2,1}=ncheck_o;
%         end
%     end


    Qxn = PP(1:3,4:end);
    Kx = K_x -  Qxn*inv(Qn)*(nh - ncheck);
    


    ResultKF = [ResultKF; Kx'];
    ResultKFnorm = [ResultKFnorm; norm(Kx)];

    %ResultRelative：毎エポック計算する移動ベクトルu2-u1のノルム
    %ResultRnorm：各エポック時点での開始地点からの移動距離（計算エポック時点で開始地点からどれだけ移動したか，そのノルムを計算）
    %Resultnorm：総移動距離（毎エポック計算する移動ベクトルu2-u1のノルムを計算し，1エポック目から加算してく）
%     bias=[-0.003343 0.003912 0.004015];   %オレンジ
%     bias=[-0.0023 0.003811 0.005554]; %緑
%     bias=[-0.001895 0.003429 0.004583]; %茶
    bias=[0.005542 0.000004534 -0.003058];  %黒
%     bias=[0.005148 0.00003814 -0.002455];%mazennta
%    kakunin(epoch_2,1:3)=KKK4relative(epoch_2,1:3) - bias;
    if epoch_2==1
        ResultRelative(epoch_2,1:3) = ResultKF(epoch_2,1:3);
        ResultRnorm(epoch_2,1) = ResultKFnorm(epoch_2,1);
        Resultnorm(epoch_2,1) = ResultKFnorm(epoch_2,1);
        ResultKKK4(epoch_2,1:3) = befpos+nonbias(epoch_2,1:3);%KKK4relative(epoch_2,1:3) - bias;
    else
        ResultRelative(epoch_2,1:3) = ResultKF(epoch_2,1:3)+ResultRelative(epoch_2-1,1:3);
        ResultRnorm(epoch_2,1) = norm(ResultRelative(epoch_2,1:3));
        Resultnorm(epoch_2,1) = ResultKFnorm(epoch_2,1) + Resultnorm(epoch_2 - 1,1); 
        ResultKKK4(epoch_2,1:3)=ResultKKK4(epoch_2-1,1:3)+nonbias(epoch_2,1:3);%KKK4relative(epoch_2,1:3) - bias;
    end
    
    

    position(epoch_2,1:3)=pos_SDA(1,1:3)+ResultRelative(epoch_2,1:3);
%行列を元の数に戻す------------------------------    
    Pp([1:3,index_prn',index_prn2'],[1:3,index_prn',index_prn2'])=PP;
    %K_N([index_KN; index_KN2])=ncheck;
    xp=[K_x;K_N];
%---------------------    
    
%  N_DD=x_DD(4:end);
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
%---------------------------------------------------------------------------------------------
    DD(epoch_2,1)=norm(x_DD(1:3));
    
%------------------------------プログラム確認用格納--------------------------------------------
 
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
    enu_mean=mean(enu_norm(2:end,1));
    llh_DD = xyz2llh(x_DD(1:3)).*[RAD2DEG; RAD2DEG; 1];                    % 測地座標

    u2 = orgxyz_DD + ResultKF(epoch_2,1:3)';
    enu_KF = xyz2enu(u2(1:3), orgxyz_DD);
    KKK4U2 = ResultKKK4(epoch_2,1:3)';
    enu_KKK4 = xyz2enu(KKK4U2, orgxyz_DD);
    enu_KFnorm(epoch_2,1) = norm(enu_KF(1:2,1));
    
    tempKKK5=KKK5hikaku(epoch_2,1:2)';
    Sa(epoch_2,1)=norm(enu_KKK4(1:2)-tempKKK5); %RTK測位との誤差
    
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
    s3=sprintf("%11.4f %11.4f %11.4f | ", position(1:3));
%     s4=sprintf("%2d | ",length(prn_u));
%     s5=sprintf("PRN: ");
%     s6=sprintf("%2d  ",sort(prn_u));
    s=strcat(s1,s3);
    message = '';
    fprintf("%s\n", s);    
 
% 測位結果格納_KF&LAMBDA
%--------------------------------------------
    Result.lspp.pos_KF(epoch_2, :) = enu_KF;
    Result.lspp.pos_KKK4(epoch_2,:) = enu_KKK4;
    Result.lspp.pos_u2(epoch_2,:) = u2;
    

 H_DD=[];
 H_DD_rho=[];
 H_DD2_rho=[];
 H_DD_L1=[];
 H_DD_L2=[];
 
 tr_DD_A_p=[];
 tr_DD2_A_p=[];
 tr_DD_A_p_L1=[];
 tr_DD_A_p_L2=[];
 
 tr_DD_A_q_nan_1=[];
 tr_DD2_A_q_nan_1=[];
 tr_DD_A_q_nan_1_L1=[];
 tr_DD_A_q_nan_1_L2=[];
 
 tr_DD_A_q_nan=[];
 tr_DD2_A_q_nan=[];
 tr_DD_A_q_nan_L1=[];
 tr_DD_A_q_nan_L2=[];
 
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
 
%  N_DD=[];
 prn_o=prn;
 prn2_o=prn2;
 prn=[];
 prn2=[];
end

    ave(epoch_2,1) = mean(ResultKFnorm);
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
% % % % % EN平面座標41
% % EN平面座標　RTK法
figure
scatter(Result.lspp.pos_KF(1:42,1),Result.lspp.pos_KF(1:42,2)) 
hold on
scatter(0,0,'g')
%legend('単独測位 一重差','単独測位　二重差')
xticks(0:0.5:4.0)
yticks(-4.5:0.5:0)
xlabel('E [m]');
ylabel('N [m]');
axis equal
grid on

%提案手法結果のみのプロット
figure
scatter(Result.lspp.pos_KKK4(1:41,1),Result.lspp.pos_KKK4(1:41,2)) 
hold on
scatter(0,0,'g')
%legend('単独測位 一重差','単独測位　二重差')
xticks(0:0.5:4.0)
yticks(-4.5:0.5:0)
xlabel('E [m]');
ylabel('N [m]');
axis equal
grid on


enu_befpos = xyz2enu(befpos(1,:)', orgxyz_DD);
figure
scatter(enu_befpos(1,1),enu_befpos(2,1))
hold on
scatter(Result.lspp.pos_KF(42,1),Result.lspp.pos_KF(42,2))
hold on
scatter(0,0,'g')
%legend('単独測位 一重差','単独測位　二重差')
xticks(0:0.5:4.0)
yticks(-4.5:0.5:0)
xlabel('E [m]');
ylabel('N [m]');
axis equal
grid on

%バイアス誤差導入前手法とRTKの差分（ENU）
load nonbiasenu.mat
load biasenu.mat

prewithRTKerror=nonbiasENU(1:41,:)-Result.lspp.pos_KF(2:42,:);
curwithRTKerror=biasENU(1:41,:)-Result.lspp.pos_KF(2:42,:);

figure
plot(prewithRTKerror(:,1))
hold on
plot(curwithRTKerror(:,1))
xticks(0:5:45)
yticks(-0.2:0.1:1.2)
ylim([-0.2 0.2])
xlabel('time [s]');
ylabel('East Error [m]');
grid on

figure
plot(prewithRTKerror(:,2))
hold on
plot(curwithRTKerror(:,2))
xticks(0:5:45)
yticks(-0.2:0.1:1)
ylim([-0.2 0.2])
xlabel('time [s]');
ylabel('North Error [m]');
grid on

figure
plot(prewithRTKerror(:,3))
hold on
plot(curwithRTKerror(:,3))
xticks(0:5:45)
yticks(0:0.2:1)
ylim([-0.2 0.2])
xlabel('time [s]');
ylabel('Upper Error [m]');
grid on
% figure
% scatter(prewithRTKerror(:,1),prewithRTKerror(:,2))
% xlabel('East error [m]');
% ylabel('North error [m]');
% grid on

load posKF.mat

%RTKと提案手法によるゴール地点のノルム誤差
testans41=norm(Result.lspp.pos_KKK4(41,1:2) - Result.lspp.pos_KF(42,1:2))
NEWtestans41=norm(methodposKF(41,1:2) - Result.lspp.pos_KF(42,1:2))


for k=1:41
    testans(k,1)=norm(Result.lspp.pos_KKK4(k,1:2) - Result.lspp.pos_KF(k+1,1:2));
end

finalpos.relative(1,:)=enu_befpos(1:2)';
finalpos.relative(2:42,:)=Result.lspp.pos_KF(2:42,1:2);
finalpos.propose(1,:)=enu_befpos(1:2)';
% finalpos.propose(2:42,:)=Result.lspp.pos_KKK4(1:41,1:2);
finalpos.propose(2:42,:)=methodposKF(1:41,1:2);
for k=1:41
    finalpos.relavec(k,1)=norm(finalpos.relative(k+1,1:2)-finalpos.relative(k,1:2));
    finalpos.provec(k,1)=norm(finalpos.propose(k+1,1:2)-finalpos.propose(k,1:2));
    finalpos.vecerror(k,1)=finalpos.relavec(k,1)-finalpos.provec(k,1);
end
RTKaveragevector=mean(finalpos.relavec(6:end))
Proaveragevector=mean(finalpos.provec(1:end))
averageerror=mean(finalpos.vecerror(6:end))
RTK=Result.lspp.pos_KF(2:end,1:3);

% save('RTK202305.mat','RTK')
%移動ベクトルの精度比較
%RTKと提案手法による移動ベクトルのノルム誤差
figure
plot(finalpos.vecerror(1:41,1))
xticks(0:5:45)
yticks(-0.1:0.025:0.15)
xlim([0 45])
ylim([-0.1 0.1])
Ax=gca;
Ax.YAxis.Exponent=-2; 
xlabel('time [s]');
ylabel('vector error [m]');
grid on

%befpos=[-3760900.96950805	3636673.46283256	3636516.85745061];
% % % % % Result.lspp.pos_KKK4
% % E座標時系列
% subplot(2,1,1)
% plot(Result.lspp.time(:,1),Result.lspp.pos(:,7))                            %xyz最小二乗推定値
% hold on
% plot(Result.lspp.time_SD(:,1),Result.lspp.pos_SD(:,7))                      %一重差(受信機時計誤差あり）
%  
% 
% xlabel('Epoch');
% ylabel('E [m]');
% grid on
% 
% % % N座標時系列
% subplot(2,1,2)
% plot(Result.lspp.time(:,1),Result.lspp.pos(:,8))
% hold on
% plot(Result.lspp.time_SD(:,1),Result.lspp.pos_SD(:,8))
% hold on
% plot(Result.lspp.time_SD(1:how_epoch,1),Result.lspp.pos_SD(1:how_epoch,8))
% 
% xlabel('Epoch');
% ylabel('N [m]');
% grid on
% 
% % % % % % %二重差移動距離
% % % % % figure
% % % % % %plot(enu_norm(2:end,1))
% % % % % plot(DD(2:end,1))
% % % % % axis([0 260 0 9])
% % % % % xlabel('時間更新ステップT[s]');
% % % % % ylabel('移動距離[m]');
% % % % % hold on
% % % % % plot(ResultKFnorm)
% % % % % axis([0 how_epoch 0 9])

% %カルマンフィルタ
figure
plot(ResultKFnorm)
axis([0 how_epoch 0 4])
xlabel('時間更新ステップk[s]');
ylabel('移動距離[m]');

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
%output_kml('kinematic.kml',[Result.lspp.time(:,4:9),Result.lspp.pos(:,4:6)],'B','G');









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

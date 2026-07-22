%DD_Carrier_time_test6と一緒に使う
%受信機間一重差
%次元調整は各エポックごとに行列を作成，衛星の観測分は可変(行)，変数(列)を固定することで解決した．
%L2帯,LAMBDA法実装

% clear
% load('./mat/Base6A.mat');
pos_SDA = Result.lspp.pos_SDA;
prn_c1a = Result.lspp.prn.u1;
prn_c2a = Result.lspp.prn.u2;

simpleC1x = Result.lspp.simplepos1;
simpleC2x = Result.lspp.simplepos2;

%基準局と移動局それぞれで観測できたc1,c2の使用衛星を値として格納しておく

%基準衛星
% % % %-------------二重差をとって座標を求める(基準衛星が一定であることを前提とする．)---------------------------------------
epoch_2=0;
% 
% %-----KF初期値設定-----
% % xf = zeros(3+32+32,1);
% % Pp = blkdiag(25*eye(3),2500*eye(32+32));
% xf = zeros(3,1);     %xyz座標とxyz速度
% Pp = blkdiag(6.25*eye(3));        %xyz座標
% xf(1:3,1) = 0.02*ones(3,1);
% 
% xp = xf;  
ResultKF = [];
ResultKFnorm = [];
% 
% %-----そのほか設定（interval=1[s]）---------
% interval = 1;   %interval=0 :受信機間一重差　 interval＞0 :エポック間一重差

No=size(EpochNo);
how_epoch = No(1,1)-1;    %どれだけエポック間一重差計算する？
if biasmode
    satcomb=zeros(dimsat+4,100);
end
% 
% bias=[0.005542 0.000004534 -0.003058];

while epoch_2 < how_epoch

  epoch_2 = epoch_2 + 1;
%     orgxyz_DD=(Result.lspp.pos_SD(epoch_2,1:3))';
%      orgxyz_DD=(pos_SDA(epoch_2,1:3))'; %baseの1エポック目の座標
     orgxyz_DD=(pos_SDA(1,1:3))'; %baseの1エポック目の座標

  if  isempty(x_DD)||any(isnan(x_DD)); x_DD=[0;0;0]; end                      % xの初期値が空またはNaNが含まれる->原点をセット
  
%   rho_dtsv_tr_DD_nan{epoch_2,1}=new_SD_3{epoch_2,1}-new_SD_3{epoch_2+300,1}; %rho:{}(:,1), dtsv:{}(:,2)
%   L1_dtsv_tr_DD_nan{epoch_2,1}=new_SD_4{epoch_2,1}-new_SD_4{epoch_2+300,1};
  rho_dtsv_tr_DD_nan{epoch_2,1}=new_SD_3a{epoch_2,1}-new_SD_3a{epoch_2+interval,1};
  rho2_dtsv_tr_DD_nan{epoch_2,1}=new_SD_3a{epoch_2,2}-new_SD_3a{epoch_2+interval,2};
  L1_dtsv_tr_DD_nan{epoch_2,1}=new_SD_4a{epoch_2,1}-new_SD_4a{epoch_2+interval,1};
  L2_dtsv_tr_DD_nan{epoch_2,1}=new_SD_4a{epoch_2,2}-new_SD_4a{epoch_2+interval,2};

  [prnc1,indexxa1,indexxb1]=intersect(new_SD_3a{epoch_2,1}(:,4),new_SD_3a{epoch_2+interval,1}(:,4));
  [prnc2,indexxa2,indexxb2]=intersect(new_SD_3a{epoch_2,2}(:,4),new_SD_3a{epoch_2+interval,2}(:,4));
  [prn,indexa1,indexb1]=intersect(new_SD_4a{epoch_2,1}(:,4),new_SD_4a{epoch_2+interval,1}(:,4));
  [prn2,indexa2,indexb2]=intersect(new_SD_4a{epoch_2,2}(:,4),new_SD_4a{epoch_2+interval,2}(:,4));
  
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

  satxyz_SD_nan{epoch_2,1}(:,1:3) = new_SD_2a{epoch_2+interval,1}(:,2:4)+NaN_fit_2{epoch_2,1};
  satxyz2_SD_nan{epoch_2,1}(:,1:3) = new_SD_2a{epoch_2+interval,2}(:,2:4)+NaN_fit_5{epoch_2,1};
  satxyz_SD_nan_L1{epoch_2,1}(:,1:3)=new_SD_5a{epoch_2+interval,1}(:,2:4)+NaN_fit_8{epoch_2,1};
  satxyz_SD_nan_L2{epoch_2,1}(:,1:3)=new_SD_5a{epoch_2+interval,2}(:,2:4)+NaN_fit_11{epoch_2,1};
 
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
  R_DD = blkdiag(R_code1*eye(length(rho_DD)), R_code2*eye(length(rho2_DD)), R_carrier*eye(length(L1_DD)+length(L2_DD)));
%   R_DD = blkdiag(eye(length(rho_DD)), eye(length(rho2_DD)), eye(length(L1_DD)), eye(length(L2_DD)));

%---------------trの準備-----------------------------------------------------

%   Result.lspp.pos_SD(1,1:3)=xyz_mean;
%   tr_DD_A_p=norm((Result.lspp.pos_SD(epoch_2,1:3))-(new_SD_2{epoch_2+300,1}(ref_sat,2:4)));      %★①x_SDと後半エポックのノルム
%   tr_DD_A_p_L1=norm((Result.lspp.pos_SD(epoch_2,1:3))-(new_SD_5{epoch_2+300,1}(ref_sat,2:4)));
%   tr_DD_A_p=norm((Result.lspp.pos_SD(1,1:3))-(new_SD_2{epoch_2+300,1}(ref_sat,2:4)));      %★①x_SDと後半エポックのノルム
%   tr_DD_A_p_L1=norm((Result.lspp.pos_SD(1,1:3))-(new_SD_5{epoch_2+300,1}(ref_sat,2:4)));
  tr_DD_A_p=norm((pos_SDA(epoch_2,1:3))-(new_SD_2a{epoch_2+interval,1}(ref_sat,2:4)));      %★①x_SDと後半エポックのノルム
  tr_DD2_A_p=norm((pos_SDA(epoch_2,1:3))-(new_SD_2a{epoch_2+interval,2}(ref_sat,2:4)));
  tr_DD_A_p_L1=norm((pos_SDA(epoch_2,1:3))-(new_SD_5a{epoch_2+interval,1}(ref_sat,2:4)));   
  tr_DD_A_p_L2=norm((pos_SDA(epoch_2,1:3))-(new_SD_5a{epoch_2+interval,2}(ref_sat,2:4)));   
    
  for i=1:dimsat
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
  tr_DD_p=(pos_SDA(epoch_2,1:3)-new_SD_2a{epoch_2+interval,1}(ref_sat,2:4))./tr_DD_A_p;    %③
  tr_DD2_p=(pos_SDA(epoch_2,1:3)-new_SD_2a{epoch_2+interval,2}(ref_sat,2:4))./tr_DD2_A_p;
  tr_DD_p_L1=(pos_SDA(epoch_2,1:3)-new_SD_5a{epoch_2+interval,1}(ref_sat,2:4))./tr_DD_A_p_L1;    %③
  tr_DD_p_L2=(pos_SDA(epoch_2,1:3)-new_SD_5a{epoch_2+interval,2}(ref_sat,2:4))./tr_DD_A_p_L2;
  
  for j=1:length(tr_DD_A_q)
%       tr_DD_q(j,:)=(Result.lspp.pos_SD(epoch_2,1:3)-satxyz_SD{epoch_2,1}(j,1:3))./tr_DD_A_q(j,1);    %④
%       tr_DD_q(j,:)=(Result.lspp.pos_SD(1,1:3)-satxyz_SD{epoch_2,1}(j,1:3))./tr_DD_A_q(j,1);    %④
      tr_DD_q(j,:)=(pos_SDA(epoch_2,1:3)-satxyz_SD{epoch_2,1}(j,1:3))./tr_DD_A_q(j,1);    %④
  end
  for j=1:length(tr_DD2_A_q)
%       tr_DD_q(j,:)=(Result.lspp.pos_SD(epoch_2,1:3)-satxyz_SD{epoch_2,1}(j,1:3))./tr_DD_A_q(j,1);    %④
%       tr_DD_q(j,:)=(Result.lspp.pos_SD(1,1:3)-satxyz_SD{epoch_2,1}(j,1:3))./tr_DD_A_q(j,1);    %④
      tr_DD2_q(j,:)=(pos_SDA(epoch_2,1:3)-satxyz2_SD{epoch_2,1}(j,1:3))./tr_DD2_A_q(j,1);    %④
  end      
      
  for j=1:length(tr_DD_A_q_L1)
%       tr_DD_q_L1(j,:)=(Result.lspp.pos_SD(epoch_2,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④
%       tr_DD_q_L1(j,:)=(Result.lspp.pos_SD(1,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④
      tr_DD_q_L1(j,:)=(pos_SDA(epoch_2,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④
  end
  for j=1:length(tr_DD_A_q_L2)
%       tr_DD_q_L1(j,:)=(Result.lspp.pos_SD(epoch_2,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④
%       tr_DD_q_L1(j,:)=(Result.lspp.pos_SD(1,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④
     tr_DD_q_L2(j,:)=(pos_SDA(epoch_2,1:3)-satxyz_SD_L2{epoch_2,1}(j,1:3))./tr_DD_A_q_L2(j,1);    %④
  end
      
  for k=1:dimsat
%        tr_DD_nan(k,1)=new_SD_3{epoch_2,1}(k,3)-tr_DD_A_p+tr_DD_A_q_nan(k,1);  %⑤
%        tr_DD_nan_L1(k,1)=new_SD_4{epoch_2,1}(k,3)-tr_DD_A_p_L1+tr_DD_A_q_nan_L1(k,1);  %⑤
%        tr_DD_nan(k,1)=new_SD_6{epoch_2,1}(k,3)-tr_DD_A_p+tr_DD_A_q_nan(k,1);  %⑤
%        tr_DD_nan_L1(k,1)=new_SD_7{epoch_2,1}(k,3)-tr_DD_A_p_L1+tr_DD_A_q_nan_L1(k,1);  %⑤
       tr_DD_nan(k,1)=new_SD_6a{epoch_2,1}(k,3)-tr_DD_A_p+tr_DD_A_q_nan(k,1);  %⑤
       tr_DD2_nan(k,1)=new_SD_6a{epoch_2,2}(k,3)-tr_DD2_A_p+tr_DD2_A_q_nan(k,1);  %⑤
       tr_DD_nan_L1(k,1)=new_SD_7a{epoch_2,1}(k,3)-tr_DD_A_p_L1+tr_DD_A_q_nan_L1(k,1);  %⑤ 
       tr_DD_nan_L2(k,1)=new_SD_7a{epoch_2,2}(k,3)-tr_DD_A_p_L2+tr_DD_A_q_nan_L2(k,1);

       h_nan_L1(k,1)=new_SD_7a{epoch_2,1}(k,3)-new_SD_7a{epoch_2+1,1}(k,3);
       h_nan_L2(k,1)=new_SD_7a{epoch_2,2}(k,3)-new_SD_7a{epoch_2+1,2}(k,3);
  end
  tr_DD=rmmissing(tr_DD_nan);
  tr_DD2=rmmissing(tr_DD2_nan);
  tr_DD_L1=rmmissing(tr_DD_nan_L1);
  tr_DD_L2=rmmissing(tr_DD_nan_L2);
  
  %観測モデルベクトル
%   h_L1=rmmissing(h_nan_L1);
%   h_L2=rmmissing(h_nan_L2);
%   h=[h_L1;h_L2];
    
%    tx_DD=(Result.lspp.pos_SD(epoch_2,1:3))';
%      tx_DD=(Result.lspp.pos_SD(1,1:3))';
%   tx_DD=(pos_SDA(epoch_2,1:3))';


%-----------------H_DDの準備,整数値バイアスあり----------------------------------------------- 
%    H_DD_rho = zeros(length(prnc1),3+32+32);
%    H_DD_rho(1:length(prnc1),1:3) = -tr_DD_p+tr_DD_q;
%    H_DD2_rho = zeros(length(prnc2),3+32+32);
%    H_DD2_rho(1:length(prnc2),1:3) = -tr_DD2_p+tr_DD2_q;      
%    H_DD_L1 = zeros(length(prn),3+32+32);
%    H_DD_L1(1:length(prn),1:3) = -tr_DD_p_L1+tr_DD_q_L1;
%    H_DD_L2 = zeros(length(prn2),3+32+32);
%    H_DD_L2(1:length(prn2),1:3) = -tr_DD_p_L2+tr_DD_q_L2;   
%    for k=1:length(prn)
%        H_DD_L1(k,3+prn(k))=lam1G;
%    end    
%    for k=1:length(prn2)
%        H_DD_L2(k,3+32+prn2(k))=lam2G;
%    end       
%    H_DD=[H_DD_rho; H_DD2_rho; H_DD_L1; H_DD_L2]; 
   

%H_DDの準備,整数値バイアスなし-----------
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

 %-----------------次元調節(試し)-------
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
%  if epoch_2==1
% %整数値バイアス初期値設定----
%      NH_DD=[H_DD_L1; H_DD_L2]; 
%      index_Nprn=prn'+3;
%      index_Nprn2=prn2'+3+32;
%      NH_DD=NH_DD(:,[index_Nprn,index_Nprn2]);
%      yN = [L1_DD; L2_DD]-[tr_DD_L1; tr_DD_L2];
%      N = inv(NH_DD)*yN;
%      index_N=[index_Nprn';index_Nprn2'];
%      xf(index_N)=N;
%      xp=xf;
% %---------------------------
%  end

    %サイクルスリップ三重差---------------------------------------------------------
%     yR1 = rho_DD-tr_DD;
%     yR2 = rho2_DD-tr_DD2;
%     yR=[yR1;yR2];
%     yN1 = L1_DD-tr_DD_L1;
%     yN2 = L2_DD-tr_DD_L2;
%     yN = [yN1;yN2];
%     lenyN=length(yN);
%     lenyR=length(yR);
%     if lenyN~=lenyR
%        if length(rho_DD)~=length(L1_DD)
%            [pc1,indc1,indl1]=intersect(prnc1,prn);
%            sliprho1=rho_DD(indc1);
%            slipL1=L1_DD(indl1);
%            sliprho2=yR2;
%            slipL2=yN2;
%            yR=[sliprho1;sliprho2];
%            yN=[slipL1;slipL2];
%        end
%        if length(rho2_DD)~=length(L2_DD)
%            [pc2,indc2,indl2]=intersect(prnc2,prn2);
%            sliprho2=rho_DD(indc2);
%            slipL2=L2_DD(indl2);
%            sliprho1=yR1;
%            slipL1=yN1;
%            yR=[sliprho1;sliprho2];
%            yN=[slipL1;slipL2];           
%        end
%     end
%     slip{epoch_2,1}(1,:)=yR'-yN';

    %---------------------------------------------------------

%     ykf = [rho_DD; rho2_DD; L1_DD; L2_DD] - [tr_DD; tr_DD2; tr_DD_L1; tr_DD_L2];
    yc1=rho_DD-tr_DD;
    yL1=L1_DD-tr_DD_L1;
    yc2=rho2_DD-tr_DD2;
    yL2=L2_DD-tr_DD_L2;
    yc=[yc1;yc2];
    yL=[yL1;yL2];
    ykf=[yc;yL];



    if satcomb_mode
       [prni,a,b]=intersect(prnc1,prn);
       H_DD_rho=H_DD_rho(a,:);
       H_DD_L1=H_DD_L1(b,:);
       yc1=yc1(a);
       yL1=yL1(b);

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

    
%     if est_prm.caronly  %使用する観測量はL1L2のみである
%         H_DD=H_L;
%         R_DD = blkdiag(R_carrier*eye(length(prn)+length(prn2)));
%         ykf=yL;
%     end
    
    if slip_mode %没　新たに使用する場合は確認する
        [c1,A,B]=intersect(prn,prnc1);
        [c2,C,D]=intersect(prn2,prnc2);
        cPRN=[c1;c2];
        yc1s=yc1(B);
        yL1s=yL1(A);
        yc2s=yc2(D);
        yL2s=yL2(C);
        ycs=[yc1s;yc2s];
        yLs=[yL1s;yL2s];
        slip=yLs-ycs;
        slip_index = find(slip > 0.2);
        if ~isempty(slip_index)
            yLs(slip_index)=[];
            H_L(slip_index,:)=[];

            sPRN=cPRN(slip_index);

            ykf=[yc;yLs];
            H_DD=[H_rho;H_L];
            R_DD = blkdiag(R_code1*eye(length(rho_DD)), R_code2*eye(length(rho2_DD)), R_carrier*eye(length(yLs)));            
        end
    end



    %前の値格納---
    Pp_o=Pp;
    xp_o=xp;
    %-------
    
    
    pretest =H_DD*Pp*H_DD' + R_DD;
    test =inv(H_DD*Pp*H_DD' + R_DD);
    Kkf = Pp * H_DD' * inv(H_DD*Pp*H_DD' + R_DD);
    xf = xp + Kkf * (ykf - H_DD*xp);
    K_x = xf(1:3);

%     K_N = xf(4:end);
    
    Pf = Pp - Kkf * H_DD * Pp;
%KF結果表示------    
    ResultKF = [ResultKF; K_x'];
    ResultKFnorm = [ResultKFnorm; norm(K_x)];       
%--------------------- 
    xp = xf;
%     Pp = Pf + 0.001*eye(3+32+32);
    Pp = Pf + Q*eye(3);
    
%イノベーション用いたサイクルスリップ検出（バイアスの関係上没）
%     zz=[L1_DD; L2_DD]-h; %イノベーション
%     index=find(zz> 0.2);
% %     %搬送波の式のイノベーションが1波長分より大きいなら異常
%     if ~isempty(index)  %異常値を検出したらもう一度やり直す
%         epoch_2;   
%     end
%     

    %衛星ごとにバイアス組み合わせ格納
    if biasmode
        pre_satcomb=zeros(dimsat,1);
        for i=1:length(prnc)
            pre_satcomb(prnc(i),1)=prnc(i);
        end
        B_x=K_x;
        if epoch_2==1
            satcomb(1:dimsat+3,1)=[pre_satcomb;B_x];
            satcomb(dimsat+4,1)=1;
        else
            for i=1:length(find(satcomb(dimsat+4,:)))
                if satcomb(1:dimsat,i)==pre_satcomb
                    satcomb(dimsat+1:dimsat+3,i)=satcomb(dimsat+1:dimsat+3,i)+B_x;
                    satcomb(dimsat+4,i)=satcomb(dimsat+4,i)+1;
                    newflag=0;
                    break;
                else
                    newflag=1;
                end
            end
            if newflag
                satcomb(1:dimsat+3,length(find(satcomb(dimsat+4,:)))+1)=[pre_satcomb;B_x];
                satcomb(dimsat+4,length(find(satcomb(dimsat+4,:)))+1)=1;
                newflag=0;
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

    %ResultRelative：毎エポック計算する移動ベクトルu2-u1の成分
    %ResultRnorm：各エポック時点での開始地点からの移動距離（計算エポック時点で開始地点からどれだけ移動したか，そのノルムを計算）
    %Resultnorm：総移動距離（毎エポック計算する移動ベクトルu2-u1のノルムを計算し，1エポック目から加算してく）
    %nonbias：ResultKF（推定される移動ベクトル）からbiasを引いた値を格納する

    nonbias(epoch_2,1:3)=ResultKF(epoch_2,1:3)- bias';
    if epoch_2==1
        ResultRelative(epoch_2,1:3) = ResultKF(epoch_2,1:3) - bias';
        ResultRnorm(epoch_2,1) = ResultKFnorm(epoch_2,1);
        Resultnorm(epoch_2,1) = ResultKFnorm(epoch_2,1);
    else
        ResultRelative(epoch_2,1:3) = ResultKF(epoch_2,1:3)+ResultRelative(epoch_2-1,1:3) -bias';
        ResultRnorm(epoch_2,1) = norm(ResultRelative(epoch_2,1:3));
        Resultnorm(epoch_2,1) = ResultKFnorm(epoch_2,1) + Resultnorm(epoch_2 - 1,1); 
    end
    
    position(epoch_2,1:3)=pos_SDA(1,1:3)+ResultRelative(epoch_2,1:3);
    
    
%行列減らす--------------------
%     index_prn=3+prn;
%     index_prn2=3+32+prn2;
%     index_KN=prn;
%     index_KN2=32+prn2;
%     PP=Pp([1:3,index_prn',index_prn2'],[1:3,index_prn',index_prn2']);
%     KN=K_N([index_KN; index_KN2]);
% %LAMBDA---------------
%     nh = KN;
%     Qn = PP(4:end,4:end);
%     m=length(nh);
% 
%     [ncheck Jcheck Jall] = lambda(Qn,nh,m,-1);
% 
% 
%     Nche{epoch_2,1}=ncheck; 
%     Ntrue{epoch_2,1}=ncheck;
%     if epoch_2==1;
%         Qxn = PP(1:3,4:end);
%         Kx = K_x -  Qxn*inv(Qn)*(nh - ncheck);
%     else
%         valid=Jall(2)/Jall(1)>=3;
%         if valid
%             Qxn = PP(1:3,4:end);
%             Kx = K_x -  Qxn*inv(Qn)*(nh - ncheck);
%         else
%             ncheck_o=Nche{epoch_2-1};
%             Qxn = PP(1:3,4:end);
%             Kx = K_x -  Qxn*inv(Qn)*(nh - ncheck_o);
%             Nche{epoch_2,1}=ncheck_o;
%         end
%     end
% 
%     ResultKF = [ResultKF; Kx'];
%     ResultKFnorm = [ResultKFnorm; norm(Kx)];

%行列を元の数に戻す------------------------------    
%     Pp([1:3,index_prn',index_prn2'],[1:3,index_prn',index_prn2'])=PP;
%     xp=[K_x;K_N];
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
%     DD_result.zz{epoch_2,1}=zz;
    
%%三重差で確認（衛星数変化に注意）
%     DD_result.ykf(epoch_2,:)=ykf;
%     if epoch_2==1
%         DD_result.MD(epoch_2,:)=DD_result.ykf(epoch_2,:);
%     else
%         DD_result.MD(epoch_2,:)=DD_result.ykf(epoch_2,:)-DD_result.ykf(epoch_2-1,:);
%     end
%  DD_result.
%  DD_result.
%  DD_result.
 
    DD_result.length(epoch_2,:)=[length(rho_DD) length(tr_DD) length(H_DD) length(tr_DD_p) length(tr_DD_q) length(tr_DD_A_q)];

 
   
    enu_DD = xyz2enu(x_DD(1:3), orgxyz_DD);                                   % ENU座標
    enu_norm(epoch_2,1)=norm(enu_DD(1:2,1));
    enu_mean=mean(enu_norm(2:end,1));
    llh_DD = xyz2llh(x_DD(1:3)).*[RAD2DEG; RAD2DEG; 1];                    % 測地座標

    if epoch_2==1
        u2(1:3,epoch_2)=orgxyz_DD+ResultKF(epoch_2,1:3)' -bias;
    else
        u2(1:3,epoch_2)=u2(1:3,epoch_2-1)+ResultKF(epoch_2,1:3)' -bias;
    end
    enu_KF = xyz2enu(u2(1:3,epoch_2), orgxyz_DD);
    enu_KFnorm(epoch_2,1)=norm(enu_KF(1:2,1));


%     %バイアス誤差があることの証明（静止のみ）
%     befpos=[-3760900.96950805;	3636673.46283256;	3636516.85745061];
%     testbs=befpos + K_x;
%     enu_bias=xyz2enu(testbs,befpos);

    %衛星間一重差までの結果
    uu1(epoch_2,:) = pos_SDA(epoch_2,1:3);
    if epoch_2==1
        u1SD(epoch_2,:) = uu1(epoch_2,:) - orgxyz_DD';
    else
        u1SD(epoch_2,:) = uu1(epoch_2,:)-uu1(epoch_2-1,:);
    end
    
    u1SDnorm(epoch_2,1)=norm(u1SD);
    if epoch_2==1
        u1SDkyori(epoch_2,1)=u1SDnorm(epoch_2,1);
    else
        u1SDkyori(epoch_2,1)=u1SDnorm(epoch_2,1)+u1SDkyori(epoch_2-1,1);
    end

    u1 = pos_SDA(epoch_2,1:3)';
    enu_u1 = xyz2enu(u1, orgxyz_DD);


    %単独測位のみの結果
    u1kakunou(epoch_2,:) = simpleC1x(epoch_2,1:3);
    if epoch_2==1
        simplepos(epoch_2,:) = u1kakunou(epoch_2,:) - orgxyz_DD';
    else
        simplepos(epoch_2,:) = u1kakunou(epoch_2,:)-u1kakunou(epoch_2-1,:);
    end

    simplenorm(epoch_2,1)=norm(simplepos);
    if epoch_2==1
        u1simplekyori(epoch_2,1)=simplenorm(epoch_2,1);
    else
        u1simplekyori(epoch_2,1)=simplenorm(epoch_2,1) + u1simplekyori(epoch_2-1 , 1);
    end

    u1simple = simpleC1x(epoch_2,1:3)';
    enu_simu1 = xyz2enu(u1simple, orgxyz_DD);
    
    
    
     % 測位結果格納_二重差
    %--------------------------------------------
    Result.lspp.pos_DD(epoch_2, :)  = [x_DD(1:3)' llh_DD' enu_DD'];
%     Result.lspp.dtr(epoch, 1)  = b/CC;
% %     Result.lspp.res(epoch, prn_u-1) = res'; 
%     Result.lspp.prn.v_DD(epoch, prn_v)  =prn_v';
%     Result.lspp.prn.a_DD(epoch, prn_a)  =prn_a';
%     Result.lspp.prn.u_dD(epoch, prn_u)  =prn_u';
%     Result.lspp.satnum_SD(epoch, :) = [length(prn_v) length(prn_a) length(prn_u)];

    s1=sprintf("%7d [s] | ",epoch_2);
%     s2=sprintf("%4d %02d %02d %02d:%02d:%06.3f | ",Rnx.time.ymdhms);
%     s3=sprintf("%11.4f %11.4f %11.4f | ", x_DD(1:3));
    s2=sprintf("c1:%3d  L1:%3d  c2:%3d  L2:%3d | ",length(prnc1),length(prn),length(prnc2),length(prn2));
    s3=sprintf("%11.4f %11.4f %11.4f | ", position(1:3));
%     s4=sprintf("PRN: ");
%     s5=sprintf("%2d  ",sort(prnc));
    s=strcat(s1,s2,s3);
%     s=strcat(s1,s2,s3,s4,s5);
    message = '';
    fprintf("%s\n", s);    
 
% 測位結果格納_KF&LAMBDA
%--------------------------------------------
    Result.lspp.pos_KF(epoch_2, :) = enu_KF;
    Result.lspp.pos_u1(epoch_2, :) = enu_u1;
    Result.lspp.simplepos_u1(epoch_2, :) = enu_simu1;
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
    yc=[];
    yL=[];

   %  N_DD=[];
    prn_o=prn;
    prn2_o=prn2;
    prn=[];
    prn2=[];
end

ave(epoch_2,1) = mean(ResultKFnorm);
%   enu_mean=mean(enu_norm(2:end,1));
enu_mean=mean(enu_norm(1:end,1));
SumResultKF=sum(ResultKF);
SumResultKFnorm=norm(SumResultKF);

if biasmode
    for i=1:length(find(~isnan(satcomb(36,:))))
        satcomb(dimsat+1:dimsat+3,i)=satcomb(dimsat+1:dimsat+3,i)/satcomb(dimsat+4,i);
    end

    subbias=mean(ResultKF);
    sB=sprintf("%11.10f %11.10f %11.10f",subbias(1:3));
    fprintf("Bias(Average of all observation epochs): %s\n", sB);
end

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
%KFで導出した移動ベクトル(u2 - u1)をu1に加え，u2の軌跡を見る
figure
scatter(Result.lspp.pos_KF(1:end,1),Result.lspp.pos_KF(1:end,2)) 
hold on
scatter(0,0,'g')
%legend('単独測位 一重差','単独測位　二重差')
xticks(0:0.1:0.4)
yticks(0:0.1:0.4)
xlabel('E [m]');
ylabel('N [m]');
axis equal
grid on

%移動するu1をenu(1エポック目のu1を基準とする)で表示
figure
scatter(Result.lspp.pos_u1(1:end,1),Result.lspp.pos_u1(1:end,2)) 
hold on
scatter(0,0,'g')
%legend('単独測位 一重差','単独測位　二重差')
xticks(0:0.1:0.4)
yticks(0:0.1:0.4)
xlabel('E [m]');
ylabel('N [m]');
axis equal
grid on

% %単独測位のみ
% figure
% scatter(Result.lspp.simplepos_u1(1:end,1),Result.lspp.simplepos_u1(1:end,2)) 
% hold on
% scatter(0,0,'g')
% %legend('単独測位 一重差','単独測位　二重差')
% xticks(-5:1:0)
% yticks(-5:1:0)
% xlabel('E [m]');
% ylabel('N [m]');
% axis equal
% grid on

%バイアスをチェック
% figure
% scatter(Result.lspp.biastest(1:end,1),Result.lspp.biastest(1:end,2))
% hold on
% scatter(0,0,'g')
% xticks(0:0.1:0.4)
% yticks(0:0.1:0.4)
% xlabel('e [m]');
% ylabel('n [m]');
% axis equal
% grid on

% % % % % figure
% % % % % % % E座標時系列
% % % % % subplot(2,1,1)
% % % % % plot(Result.lspp.time(:,1),Result.lspp.pos(:,7))                            %xyz最小二乗推定値
% % % % % hold on
% % % % % plot(Result.lspp.time_SD(:,1),Result.lspp.pos_SD(:,7))                      %一重差(受信機時計誤差あり）
% % % % %  
% % % % % 
% % % % % xlabel('Epoch');
% % % % % ylabel('E [m]');
% % % % % grid on
% % % % % 
% % % % % % % N座標時系列
% % % % % subplot(2,1,2)
% % % % % plot(Result.lspp.time(:,1),Result.lspp.pos(:,8))
% % % % % hold on
% % % % % plot(Result.lspp.time_SD(:,1),Result.lspp.pos_SD(:,8))
% % % % % hold on
% % % % % plot(Result.lspp.time_SD(1:how_epoch,1),Result.lspp.pos_SD(1:how_epoch,8))
% % % % % 
% % % % % xlabel('Epoch');
% % % % % ylabel('N [m]');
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
axis([0 how_epoch 0 1])
xlabel('時間更新ステップk[s]');
ylabel('移動距離[m]');

figure
plot(ResultRnorm)
axis([0 how_epoch 0 3])
xlabel('時間更新ステップk[s]');
ylabel('移動距離[m]');

figure
plot(Resultnorm)
axis([0 how_epoch 0 3])
xlabel('時間更新ステップk[s]');
ylabel('総移動距離[m]');


% save('u2KKK4.mat');

% 
% Resultnorm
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

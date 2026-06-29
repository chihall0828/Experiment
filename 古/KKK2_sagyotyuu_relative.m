%DD_Carrier_time_test3_a,bと一緒に使う
%受信機間一重差
%2022/1/12衛星増えたらその整数値バイアスの値を0,誤差共分散行列に1を加える，衛星減ったらカット！

clear
load('kokomadea.mat');
pos_SDA = Result.lspp.pos_SDA;
clearvars -except pos_SDA new_SD_3a new_SD_4a new_SD_6a new_SD_7a

load('kokomadeb.mat');

%基準衛星17
% % % %-------------二重差をとって座標を求める(基準衛星が一定であることを前提とする．)---------------------------------------
epoch_2=0;
% starttime_f=
% 
% starttime_l=

% Pp = eye(3);
%xf = zeros(3,1);
xf = ones(3,1);
xp = xf;
ResultKF = [];
ResultKFnorm = [];


while epoch_2 < how_epoch

 epoch_2 = epoch_2 + 1;
%     orgxyz_DD=(Result.lspp.pos_SD(epoch_2,1:3))';
     orgxyz_DD=(pos_SDA(epoch_2,1:3))';

if  isempty(x_DD)||any(isnan(x_DD)); x_DD=[0;0;0]; end                      % xの初期値が空またはNaNが含まれる->原点をセット
  
%   rho_dtsv_tr_DD_nan{epoch_2,1}=new_SD_3{epoch_2,1}-new_SD_3{epoch_2+300,1}; %rho:{}(:,1), dtsv:{}(:,2)
%   L1_dtsv_tr_DD_nan{epoch_2,1}=new_SD_4{epoch_2,1}-new_SD_4{epoch_2+300,1};
  rho_dtsv_tr_DD_nan{epoch_2,1}=new_SD_3a{epoch_2,1}-new_SD_3b{epoch_2,1};
  L1_dtsv_tr_DD_nan{epoch_2,1}=new_SD_4a{epoch_2,1}-new_SD_4b{epoch_2,1};
%   rho_dtsv_tr_DD_nan{epoch_2,1}=new_SD_3a{epoch_2,1}-new_SD_3b{epoch_2+260,1};
%   L1_dtsv_tr_DD_nan{epoch_2,1}=new_SD_4a{epoch_2,1}-new_SD_4b{epoch_2+260,1};
  
  
%------------★rho★とNaNの数を合わせるための道具--------------------------------------------
     NaN_fit{epoch_2,1}=ismissing(rho_dtsv_tr_DD_nan{epoch_2,1}(:,1));
     NaN_fit_1{epoch_2,1}=double(NaN_fit{epoch_2,1});
     NaN_fit_2{epoch_2,1}=standardizeMissing(NaN_fit_1{epoch_2,1}(:,1),1);     %次元が合わない場合NaN_fit_2を足す
     
   
%------------★L1★とNaNの数を合わせるための道具--------------------------------------------
     NaN_fit_4{epoch_2,1}=ismissing(L1_dtsv_tr_DD_nan{epoch_2,1}(:,1));
     NaN_fit_5{epoch_2,1}=double(NaN_fit_4{epoch_2,1});
     NaN_fit_6{epoch_2,1}=standardizeMissing(NaN_fit_5{epoch_2,1}(:,1),1);     %次元が合わない場合NaN_fit_2を足す 
     
     
%    satxyz_SD_nan{epoch_2,1}(:,1:3) = new_SD_2{epoch_2+300,1}(:,2:4)+NaN_fit_2{epoch_2,1};
%    satxyz_SD_nan_L1{epoch_2,1}(:,1:3)=new_SD_5{epoch_2+300,1}(:,2:4)+NaN_fit_6{epoch_2,1};
   satxyz_SD_nan{epoch_2,1}(:,1:3) = new_SD_2b{epoch_2,1}(:,2:4)+NaN_fit_2{epoch_2,1};
   satxyz_SD_nan_L1{epoch_2,1}(:,1:3)=new_SD_5b{epoch_2,1}(:,2:4)+NaN_fit_6{epoch_2,1};
%    satxyz_SD_nan{epoch_2,1}(:,1:3) = new_SD_2b{epoch_2+260,1}(:,2:4)+NaN_fit_2{epoch_2,1};
%    satxyz_SD_nan_L1{epoch_2,1}(:,1:3)=new_SD_5b{epoch_2+260,1}(:,2:4)+NaN_fit_6{epoch_2,1};
%-------------------------------------------------------------------------------------- 
%計算に使うprn番号(基準衛星以外)を取り出す----------------------------------------------
   A = isnan(satxyz_SD_nan{epoch_2,1}(:,1));
   A = ~A;
   B = isnan(satxyz_SD_nan_L1{epoch_2,1}(:,1));
   B = ~B;
   prn = find(A==1);
   prn_L1 = find(B==1);
%-------------------------------------------------------------------------------------

  satxyz_SD{epoch_2,1}(:,1:3)=rmmissing(satxyz_SD_nan{epoch_2,1}(:,1:3));
  satxyz_SD_L1{epoch_2,1}(:,1:3)=rmmissing(satxyz_SD_nan_L1{epoch_2,1}(:,1:3));
%-----------------------rho_DD--------------------------------------------------------
  rho_DD_nan{epoch_2,1}(:,1)=rho_dtsv_tr_DD_nan{epoch_2,1}(:,1);
  rho_DD = rho_DD_nan{epoch_2,1}(~isnan(rho_DD_nan{epoch_2,1}));            %rho_DD　NaN行削除 
% ----------------------L1_DD---------------------------------------------------------
  L1_DD_nan{epoch_2,1}(:,1) = L1_dtsv_tr_DD_nan{epoch_2,1}(:,1);
  L1_DD = L1_DD_nan{epoch_2,1}(~isnan(L1_DD_nan{epoch_2,1}));
    

%--------------------R------------------------------------------------------
%    R_DD = eye(length(rho_DD)+length(L1_DD));                                             % 重み行列なし    ->単位行列セット
    R_DD = blkdiag(3*eye(length(rho_DD)), 0.001*eye(length(L1_DD)));                                             % 重み行列なし    ->単位行列セット

    
%---------------trの準備-----------------------------------------------------

%    Result.lspp.pos_SD(1,1:3)=xyz_mean;
%     tr_DD_A_p=norm((Result.lspp.pos_SD(epoch_2,1:3))-(new_SD_2{epoch_2+300,1}(ref_sat,2:4)));      %★①x_SDと後半エポックのノルム
%     tr_DD_A_p_L1=norm((Result.lspp.pos_SD(epoch_2,1:3))-(new_SD_5{epoch_2+300,1}(ref_sat,2:4)));
%     tr_DD_A_p=norm((Result.lspp.pos_SD(1,1:3))-(new_SD_2{epoch_2+300,1}(ref_sat,2:4)));      %★①x_SDと後半エポックのノルム
%     tr_DD_A_p_L1=norm((Result.lspp.pos_SD(1,1:3))-(new_SD_5{epoch_2+300,1}(ref_sat,2:4)));
%     tr_DD_A_p=norm((Result.lspp.pos_SDA(epoch_2,1:3))-(new_SD_2{epoch_2+300,1}(ref_sat,2:4)));      %★①x_SDと後半エポックのノルム
%     tr_DD_A_p_L1=norm((Result.lspp.pos_SDA(epoch_2,1:3))-(new_SD_5{epoch_2+300,1}(ref_sat,2:4))); 
    tr_DD_A_p=norm((pos_SDA(epoch_2,1:3))-(new_SD_2b{epoch_2,1}(ref_sat,2:4)));      %★①x_SDと後半エポックのノルム
    tr_DD_A_p_L1=norm((pos_SDA(epoch_2,1:3))-(new_SD_5b{epoch_2,1}(ref_sat,2:4)));   
%     tr_DD_A_p=norm((pos_SDA(epoch_2,1:3))-(new_SD_2b{epoch_2+260,1}(ref_sat,2:4)));      %★①x_SDと後半エポックのノルム
%     tr_DD_A_p_L1=norm((pos_SDA(epoch_2,1:3))-(new_SD_5b{epoch_2+260,1}(ref_sat,2:4)));   
    
  for i=1:32
%       tr_DD_A_q_nan_1(i,:)=norm(( Result.lspp.pos_SD(epoch_2,1:3))-(satxyz_SD_nan{epoch_2,1}(i,1:3))); %★②nanあり
%       tr_DD_A_q_nan_1_L1(i,:)=norm(( Result.lspp.pos_SD(epoch_2,1:3))-(satxyz_SD_nan_L1{epoch_2,1}(i,1:3))); %★②nanあり
%       tr_DD_A_q_nan_1(i,:)=norm(( Result.lspp.pos_SD(1,1:3))-(satxyz_SD_nan{epoch_2,1}(i,1:3))); %★②nanあり
%       tr_DD_A_q_nan_1_L1(i,:)=norm(( Result.lspp.pos_SD(1,1:3))-(satxyz_SD_nan_L1{epoch_2,1}(i,1:3))); %★②nanあり
      tr_DD_A_q_nan_1(i,:)=norm(( pos_SDA(epoch_2,1:3))-(satxyz_SD_nan{epoch_2,1}(i,1:3))); %★②nanあり
      tr_DD_A_q_nan_1_L1(i,:)=norm(( pos_SDA(epoch_2,1:3))-(satxyz_SD_nan_L1{epoch_2,1}(i,1:3))); %★②nanあり
      
  end
  tr_DD_A_q_nan=tr_DD_A_q_nan_1+NaN_fit_2{epoch_2,1};                         %追加
  tr_DD_A_q_nan_L1=tr_DD_A_q_nan_1_L1+NaN_fit_6{epoch_2,1};                         %追加

  tr_DD_A_q=rmmissing(tr_DD_A_q_nan);                                                           %★②  
  tr_DD_A_q_L1=rmmissing(tr_DD_A_q_nan_L1);                                                           %★②                                                                 

%   tr_DD_p=(Result.lspp.pos_SD(epoch_2,1:3)-new_SD_2{epoch_2+300,1}(ref_sat,2:4))./tr_DD_A_p;    %③
%   tr_DD_p_L1=(Result.lspp.pos_SD(epoch_2,1:3)-new_SD_5{epoch_2+300,1}(ref_sat,2:4))./tr_DD_A_p_L1;    %③
%   tr_DD_p=(Result.lspp.pos_SD(1,1:3)-new_SD_2{epoch_2+300,1}(ref_sat,2:4))./tr_DD_A_p;    %③
%   tr_DD_p_L1=(Result.lspp.pos_SD(1,1:3)-new_SD_5{epoch_2+300,1}(ref_sat,2:4))./tr_DD_A_p_L1;    %③
%   tr_DD_p=(Result.lspp.pos_SDA(epoch_2,1:3)-new_SD_2{epoch_2+300,1}(ref_sat,2:4))./tr_DD_A_p;    %③
%   tr_DD_p_L1=(Result.lspp.pos_SDA(epoch_2,1:3)-new_SD_5{epoch_2+300,1}(ref_sat,2:4))./tr_DD_A_p_L1;    %③
  tr_DD_p=(pos_SDA(epoch_2,1:3)-new_SD_2b{epoch_2,1}(ref_sat,2:4))./tr_DD_A_p;    %③
  tr_DD_p_L1=(pos_SDA(epoch_2,1:3)-new_SD_5b{epoch_2,1}(ref_sat,2:4))./tr_DD_A_p_L1;    %③
%   tr_DD_p=(pos_SDA(epoch_2,1:3)-new_SD_2b{epoch_2+260,1}(ref_sat,2:4))./tr_DD_A_p;    %③
%   tr_DD_p_L1=(pos_SDA(epoch_2,1:3)-new_SD_5b{epoch_2+260,1}(ref_sat,2:4))./tr_DD_A_p_L1;    %③
  
      for j=1:length(tr_DD_A_q)
%           tr_DD_q(j,:)=(Result.lspp.pos_SD(epoch_2,1:3)-satxyz_SD{epoch_2,1}(j,1:3))./tr_DD_A_q(j,1);    %④
%           tr_DD_q(j,:)=(Result.lspp.pos_SD(1,1:3)-satxyz_SD{epoch_2,1}(j,1:3))./tr_DD_A_q(j,1);    %④
          tr_DD_q(j,:)=(pos_SDA(epoch_2,1:3)-satxyz_SD{epoch_2,1}(j,1:3))./tr_DD_A_q(j,1);    %④
      end
      for j=1:length(tr_DD_A_q_L1)
%           tr_DD_q_L1(j,:)=(Result.lspp.pos_SD(epoch_2,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④
%           tr_DD_q_L1(j,:)=(Result.lspp.pos_SD(1,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④
          tr_DD_q_L1(j,:)=(pos_SDA(epoch_2,1:3)-satxyz_SD_L1{epoch_2,1}(j,1:3))./tr_DD_A_q_L1(j,1);    %④

      end
  
  for k=1:32
%        tr_DD_nan(k,1)=new_SD_3{epoch_2,1}(k,3)-tr_DD_A_p+tr_DD_A_q_nan(k,1);  %⑤
%        tr_DD_nan_L1(k,1)=new_SD_4{epoch_2,1}(k,3)-tr_DD_A_p_L1+tr_DD_A_q_nan_L1(k,1);  %⑤
%        tr_DD_nan(k,1)=new_SD_6{epoch_2,1}(k,3)-tr_DD_A_p+tr_DD_A_q_nan(k,1);  %⑤
%        tr_DD_nan_L1(k,1)=new_SD_7{epoch_2,1}(k,3)-tr_DD_A_p_L1+tr_DD_A_q_nan_L1(k,1);  %⑤
       tr_DD_nan(k,1)=new_SD_6a{epoch_2,1}(k,3)-tr_DD_A_p+tr_DD_A_q_nan(k,1);  %⑤
       tr_DD_nan_L1(k,1)=new_SD_7a{epoch_2,1}(k,3)-tr_DD_A_p_L1+tr_DD_A_q_nan_L1(k,1);  %⑤       
  end
  tr_DD=rmmissing(tr_DD_nan);
  tr_DD_L1=rmmissing(tr_DD_nan_L1);

  
    
%    tx_DD=(Result.lspp.pos_SD(epoch_2,1:3))';
%      tx_DD=(Result.lspp.pos_SD(1,1:3))';
    tx_DD=(pos_SDA(epoch_2,1:3))';
    
    if epoch_2==1
        N_DD = zeros(length(L1_DD),1);
    end
    
    tx_DD=[tx_DD;N_DD];
    

%-----------------H_DDの準備---- N(整数値バイアスを推定しないときの） ---------------------------------------------

   H_DD_rho(:,1:3) = -tr_DD_p+tr_DD_q;
   H_DD_L1(:,1:3) = -tr_DD_p_L1+tr_DD_q_L1;
   H_DD_rho(:,4:3+length(L1_DD)) = zeros(length(rho_DD),length(L1_DD));
   H_DD_L1(:,4:3+length(L1_DD)) = lam1G*eye(length(L1_DD));
   H_DD=[H_DD_rho; H_DD_L1];
   
   

   
%-----------------二重差最小二乗-----------------------------------------------------------------------------------
    for i = 1 
%         y_DD_rho = rho_DD - tr_DD + H_DD_rho(:,1:3)*tx_DD;
%         y_DD_L1 = L1_DD - tr_DD_L1 + H_DD_L1(:,1:3)*tx_DD;
%         y_DD_rho = rho_DD - tr_DD + H_DD_rho*tx_DD;
%         y_DD_L1 = L1_DD - tr_DD_L1 + H_DD_L1*tx_DD;
        y_DD_rho = rho_DD - tr_DD;
        y_DD_L1 = L1_DD - tr_DD_L1;
        y_DD=[y_DD_rho; y_DD_L1];
        tmp_DD = inv(H_DD'*inv(R_DD)*H_DD)*H_DD'*inv(R_DD)*y_DD;
        x_DD = tmp_DD(1:3);
        N_DD = tmp_DD(4:end);
    end
 %-----------------カルマンフィルタ------------------------------------------------------------------------------------------------
    if epoch_2==1
        %最初のエポックで初期値設定する
        K_N = zeros(length(L1_DD),1);
        Pp = blkdiag(eye(3),eye(length(L1_DD)));
        xf = [xf;K_N];
        xp = xf;
        KAZU_1=[];%衛星変化数(増)チェック箱
        KAZU_2=[];%衛星変化数(減)チェック箱
    else
        %1以降のエポック(ここで衛星増えたか減ったか確認)
        if length(prn_L1)-length(prn_L1_o) >0
            %衛星増えた
            Kax_p=xp(1:3,1);
            KaxN_p= xp(4:end,1);
                                    
            [prncheck_L1,indexL1o]=setdiff(prn_L1,prn_L1_o);
            KAZU_1(epoch_2,1)=length(prncheck_L1);%衛星変化数チェック
            KAZU_1(epoch_2,2)=prncheck_L1;
          
            check = find(prn_L1_o < prncheck_L1);
            ii = find(check);
            i=ii(end,1);
            
            tmp_x=zeros(length(prn_L1),1);
            tmp_x(1:i,1)=KaxN_p(1:i,1);
            tmp_x(i+2:end,1)=KaxN_p(i+1:end,1);
            KaxN_p=tmp_x;
            
            tmp_P=eye(3+length(prn_L1));
            tmp_P(1:3+i,1:3+i)=Pp(1:3+i,1:3+i);
            tmp_P(3+i+2:end,1:3+i)=Pp(3+i+1:end,1:3+i);
            tmp_P(1:3+i,3+i+2:end)=Pp(1:3+i,3+i+1:end);
            tmp_P(3+i+2:end,3+i+2:end)=Pp(3+i+1:end,3+i+1:end);
            
%             xp(end+length(prncheck_L1))=zeros(length(prncheck_L1),1);
%             Ppcheck=eye(3+length(prn_L1));
%             Ppcheck(1:3+length(prn_L1_o),1:3+length(prn_L1_o)) = Pp;
%             Pp = Ppcheck;
            Pp=tmp_P;
            xp=cat(1,Kax_p,KaxN_p);
        elseif length(prn_L1)-length(prn_L1_o) <0
            %衛星減った
            [prncheck_L1,indexL1o]=setdiff(prn_L1_o,prn_L1);
            KAZU_2(epoch_2,1)=length(prncheck_L1);%衛星変化数チェック
            KAZU_2(epoch_2,2)=prncheck_L1;
                 
            xp(3+indexL1o)=[];
            Pp(3+indexL1o,:)=[];
            Pp(:,3+indexL1o)=[];
        end
    end
    
    ykf = [rho_DD; L1_DD] - [tr_DD; tr_DD_L1];
    Kkf = Pp * H_DD' * inv(H_DD*Pp*H_DD' + R_DD);
%    xf = xp + Kkf * (ykf - [tr_DD; tr_DD_L1]);
    xf = xp + Kkf * (ykf - H_DD*xp);
    K_x = xf(1:3);
    K_N = xf(4:end);
    

    Pf = Pp - Kkf * H_DD * Pp;
%     ResultKF = [ResultKF; K_x'];
%     ResultKFnorm = [ResultKFnorm; norm(K_x)];
    
    xp = xf;
    Pp = Pf + 0.001*eye(3+length(L1_DD));
 
%---------------LAMBDA法    
%     
    nh = K_N;
    Qn = Pp(4:end,4:end);
    m=length(nh);
    [ncheck Jzcheck] = lambda(Qn,nh,m,-1);
    
    Qxn = Pp(1:3,4:end);
    
    
    K_x = K_x -  Qxn*inv(Qn)*(nh - ncheck);
    ResultKF = [ResultKF; K_x'];
    ResultKFnorm = [ResultKFnorm; norm(K_x)];
    
    
%     
%-----------------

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
 L1_DD=[];
 
 prn_L1_o=prn_L1;
 
%  N_DD=[];
 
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
xlabel('時間更新ステップT[s]');
ylabel('移動距離[m]');
hold on
plot(ResultKFnorm)
axis([0 260 0 9])

% %カルマンフィルタ
figure
plot(ResultKFnorm)
axis([0 260 0 9])
xlabel('時間更新ステップT[s]');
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

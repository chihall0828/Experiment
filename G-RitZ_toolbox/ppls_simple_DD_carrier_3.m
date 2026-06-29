function [x, b, res, x_SD, SD_A1_1, SD_A1_2, SD_A1_L1, SD_A1_L2, H_SD_L1, H_SD_L2, satnum_L1, satnum_L2, SD_all_L, SD_all_rho, N, N1, N2, N_SD, N1_SD, N2_SD] = ppls_simple_DD_carrier_3(sat_xyz_u, rho_u, dtsv_u, x_SD, x, b, ion, trop, R, prn, epoch, L1, prn_v_L1, L2, prn_v_L2, est_prm)

%2周波用のppls_simple_DD_carrier_2

% [Syntax]
% [prn, rho, sat_xyz, sat_vel, dtsv] = sat_posG(time, prn, eph, rho, gtgd)
%
% [Argin]
% time:    エポック時刻（構造体）
% prn:     PRN番号
% eph:    エフェメリスが格納された配列
% rho:    擬似距離観測データ
% gtgd:   群遅延補正量TGDの係数
% 
% [Argout]
% prn:     PRN番号
% rho:     擬似距離観測データ
% sat_xyz: 衛星座標
% sat_vel: 衛星速度
% dtsv:    衛星時計誤差
% [Description]
% 時刻，PRN番号，放送暦，擬似距離を受け取り，prnで指定された衛星の座標，衛星時計誤差を求めて返します
% C1,C2,L1,L2が観測された衛星数は同じものとする

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% ppls_simple.m                                                                 %
%                                                                               %
%-------------------------------------------------------------------------------%

global CC OMGE_G message lam1G lam2G
    OMGE = OMGE_G;
rho = rho_u{1,1};
rho2 = rho_u{1,2};

prn_u = prn{1,1};
prn2_u = prn{1,2};

sat_xyz = sat_xyz_u{1,1};
sat_xyz2 = sat_xyz_u{2,1};

dtsv = dtsv_u{1,1};
dtsv2 = dtsv_u{1,2};

trop1 = trop{1,1};
trop2 = trop{1,2};
if est_prm.trop == 0
    trop1 = [];
    trop2 = [];
end
trop_L1 = trop{1,3};
trop_L2 = trop{1,4};

satnum1 = length(rho);
satnum2 = length(rho2);
satnum = satnum1+satnum2;
satnum_L1 = length(L1);
satnum_L2 = length(L2);
satnum_L = satnum_L1+satnum_L2;
satnum_rho_L=length(rho)+length(rho2)+length(prn_v_L1)+length(prn_v_L2);

if satnum < 4                                               % 衛星が4未満のとき測位結果をNaNにして戻す
    x = NaN(3,1); 
    x_SD= NaN(3,1);
    b = NaN; 
    res = NaN(satnum,1);
    message = strcat(message, '->sat less than 4');
    return;
end
% --------------L1の使用衛星　準備------------------------------------

% % % % 観測雑音設定
% % % %--------------------------------------------
% % % est_prm.obsnoise.PR1 = 0.3^2;                           % CAの分散
% % % est_prm.obsnoise.PR2 = 0.3^2;                           % PYの分散
% % % est_prm.obsnoise.Ph1 = 0.003^2;                         % L1の分散
% % % est_prm.obsnoise.Ph2 = 0.003^2;                         % L2の分散



if isempty(x)||any(isnan(x))|| isempty(x_SD)||any(isnan(x_SD)); x= [0; 0; 0]; x_SD=[0; 0; 0]; x_SD_B=[0; 0; 0]; end            % xの初期値が空またはNaNが含まれる->原点をセット
if isempty(b)||isnan(b); b = 0; end                         % bの初期値が空またはNaN->ゼロをセット
if isempty(ion); ion1 = zeros(satnum1,1); ion2 = zeros(satnum2,1); ion_L1 = zeros(satnum_L1,1); ion_L2 = zeros(satnum_L2,1); ion_SD = zeros(satnum-1,1);end                 % 電離圏補正値なし->ゼロをセット
if isempty(trop1); trop1 = zeros(satnum1,1); trop_L1 = zeros(satnum_L1,1); trop1_SD = zeros(satnum1-1,1); tropL1_SD = zeros(satnum_L1-1,1); end               % c1,L1対流圏補正値なし->ゼロをセット
if isempty(trop2); trop2 = zeros(satnum2,1); trop_L2 = zeros(satnum_L2,1); trop2_SD = zeros(satnum2-1,1); tropL2_SD = zeros(satnum_L2-1,1); end               % c2,L2対流圏補正値なし->ゼロをセット
if isempty(R); R = eye(satnum_rho_L); R_SD = eye(satnum_rho_L-4);  end                         % 重み行列なし    ->単位行列セット


for i = 1 : 10
    tx = x;
    H1 = zeros(satnum1,4+satnum_L1+satnum_L2);
    H2 = zeros(satnum2,4+satnum_L1+satnum_L2);
    tr1 = zeros(satnum1,1);
    tr2 = zeros(satnum2,1);
   
    for j = 1 : satnum1
        tau = rho(j)/CC - b/CC + dtsv(j);                   % 伝搬時間の計算
        omegatup = OMGE * tau;
        Rz = [ cos(omegatup) sin(omegatup) 0; ...           % 回転行列の作成
              -sin(omegatup) cos(omegatup) 0; ...
                          0             0  1];
        satxyz = Rz * sat_xyz(:,j);                         % 衛星座標回転
        tr1(j,1) = norm( tx - satxyz );
        H1(j,1:3) = ( tx - satxyz )'./ tr1(j,1);
    end
    for j = 1 : satnum2
        tau = rho(j)/CC - b/CC + dtsv2(j);                   % 伝搬時間の計算
        omegatup = OMGE * tau;
        Rz = [ cos(omegatup) sin(omegatup) 0; ...           % 回転行列の作成
              -sin(omegatup) cos(omegatup) 0; ...
                          0             0  1];
        satxyz = Rz * sat_xyz2(:,j);                         % 衛星座標回転
        tr2(j,1) = norm( tx - satxyz );
        H2(j,1:3) = ( tx - satxyz )'./ tr2(j,1);
    end 
%     ------------L1に必要な要素を抽出-------------------------------
  A1=[prn_u H1(:,1:4) tr1 dtsv sat_xyz'];    
    for i=1:satnum_L1
        row=find(A1(:,1)==prn_v_L1(i,1));
        H_L1(i,:)=A1(row,2:5);
        tr_L1(i,:)=A1(row,6);
        dtsv_L1(i,:)=A1(row,7);
        sat_xyz_L1(:,i)=A1(row,8:10);
    end
    
  %     ------------L2に必要な要素を抽出-------------------------------
  A2=[prn2_u H2(:,1:4) tr2 dtsv2 sat_xyz2'];
    H_L2=zeros(satnum_L2,4);
    tr_L2=zeros(satnum_L2,1);
    dtsv_L2=zeros(satnum_L2,1);
    sat_xyz_L2=zeros(3,satnum_L2);
    for i=1:satnum_L2
        row=find(A2(:,1)==prn_v_L2(i,1));
        H_L2(i,:)=A2(row,2:5);
        tr_L2(i,:)=A2(row,6);
        dtsv_L2(i,:)=A2(row,7);
        sat_xyz_L2(:,i)=A2(row,8:10);
    end   
    
    y_1= rho  -ion1 -trop1- tr1 + CC*dtsv + H1(:,1:3)*tx;
    y_2= rho2  -ion2 -trop2- tr2 + CC*dtsv2 + H2(:,1:3)*tx;
    y_3 = L1  -ion_L1 -trop_L1 - tr_L1 + CC*dtsv_L1 + H_L1(:,1:3)*tx;
    y_4 = L2  -ion_L2 -trop_L2 - tr_L2 + CC*dtsv_L2 + H_L2(:,1:3)*tx;
    H1(:,4) = ones(satnum1,1);
    H2(:,4) = ones(satnum2,1);
    H1(:,5:4+satnum_L1)=zeros(satnum1,satnum_L1);
    H2(:,4+satnum_L1+1:4+satnum_L1+satnum_L2)=zeros(satnum2,satnum_L2);
    H_L1(:,4)=ones(satnum_L1,1);
    H_L1(:,5:4+satnum_L1)=lam1G*eye(satnum_L1);
    H_L1(:,4+satnum_L1+1:4+satnum_L1+satnum_L2)=zeros(satnum_L1,satnum_L2);
    H_L2(:,4)=ones(satnum_L2,1);
    H_L2(:,5:4+satnum_L1)=zeros(satnum_L2,satnum_L1);
    H_L2(:,4+satnum_L1+1:4+satnum_L1+satnum_L2)=lam2G*eye(satnum_L2);
    H_all=[H1;H2;H_L1;H_L2];
    y=[y_1;y_2;y_3;y_4];
    tmp = inv(H_all'*inv(R)*H_all)*H_all'*inv(R)*y;
    x = tmp(1:3);                                           % x: 座標推定値
    b = tmp(4);                                             % b: 受信機時計誤差推定値
    N = tmp(5:end);
    N1 =tmp(5:4+satnum_L1);
    N2 =tmp(4+satnum_L1+1:end);
    if norm(x - tx) < 5e-3                                  % 反復終了判定
        res = y - H_all*tmp;                                    % 残差の計算
        break;
    end
    H_L1=[];

end

%--------------------------------------------------------------------------
% N_1=N;
%---------------------------------------------------------------------------------------------------------
%   Single deference
% 
%\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\
% memo
% 
% 
%---------------------------------------------------------------------------------------------------------
% ---------------仰角の高いものを基準衛星とする（コード擬似距離での基準衛星を搬送波でも選ぶ）-----------
for i=1:length(prn_u)
    [ele(i,1),azi(i,1),ee(i,:)]=azel(x,sat_xyz(:,i));
end   
for i=1:length(prn2_u)
    [ele2(i,1),azi2(i,1),ee2(i,:)]=azel(x,sat_xyz2(:,i));
end 
% %----★コード★SDの計算準備（要素をまとめたもの）SD_A=[1:仰角　2:衛星座標x 3:y座標 4:z座標 5:コード　6:衛星時計誤差 7:衛星と受信機のノルム 8:衛星番号 ]
SD_A_rho1=horzcat(ele, sat_xyz', rho, dtsv, tr1 ,prn_u);  
SD_A_rho2=horzcat(ele2, sat_xyz2', rho2, dtsv2, tr2 ,prn2_u);
SD_A1_1=sortrows(SD_A_rho1,1,'descend');
SD_A1_2=sortrows(SD_A_rho2,1,'descend');
      
    for i=1:satnum1-1
        rho1_SD(i,1)=SD_A1_1(1,5)-SD_A1_1(i+1,5);                            %rho_p-rho_q
        dtsv1_SD(i,1)=SD_A1_1(1,6)-SD_A1_1(i+1,6);                           %dtsv_p(受信機時計誤差)-dtsv_q
        trop1_SD(i,1)=trop1(i)-trop1(i+1);
    end    
    for i=1:satnum2-1
        rho2_SD(i,1)=SD_A1_2(1,5)-SD_A1_2(i+1,5);                            %rho_p-rho_q
        dtsv2_SD(i,1)=SD_A1_2(1,6)-SD_A1_2(i+1,6);                           %dtsv_p(受信機時計誤差)-dtsv_q
        trop2_SD(i,1)=trop2(i)-trop2(i+1);
    end 
    
% -----★L1★SDの計算準備----------------------------------------------------
    % -----------------------------------------------------
    % prn_v_L1に存在する衛星の仰角をピックアップ
    %------------------------------------------------------- 

    for i=1:satnum_L1
        row_1=find(SD_A_rho1(:,8)==prn_v_L1(i,1));
        ele_L1(i,:)=SD_A_rho1(row_1,1);
    end
    for i=1:satnum_L2
        row_2=find(SD_A_rho2(:,8)==prn_v_L2(i,1));
        ele_L2(i,:)=SD_A_rho2(row_2,1);
    end        

    %  -SD計算準備　(要素をまとめたもの) SD_A_L1=[1:仰角　2:衛星座標x　3:y 4:z 5:L1 6:衛星時計誤差 7:衛星と受信機のノルム 8:衛星番号 9:整数値バイアス]    
    SD_A_L1=horzcat(ele_L1, sat_xyz_L1', L1, dtsv_L1, tr_L1, prn_v_L1, N1 );
    SD_A1_L1=sortrows(SD_A_L1,1,'descend');    
    SD_A_L2=horzcat(ele_L2, sat_xyz_L2', L2, dtsv_L2, tr_L2, prn_v_L2, N2 );
    SD_A1_L2=sortrows(SD_A_L2,1,'descend');             

    for i=1:satnum_L1-1
        L1_SD(i,1)=SD_A1_L1(1,5)-SD_A1_L1(i+1,5);                           
        dtsv_SD_L1(i,1)=SD_A1_L1(1,6)-SD_A1_L1(i+1,6);   
        tropL1_SD(i,1)=trop_L1(i)-trop_L1(i+1);
    end
    for i=1:satnum_L2-1
        L2_SD(i,1)=SD_A1_L2(1,5)-SD_A1_L2(i+1,5);                            
        dtsv_SD_L2(i,1)=SD_A1_L2(1,6)-SD_A1_L2(i+1,6); 
        tropL2_SD(i,1)=trop_L2(i)-trop_L2(i+1);
    end

% %---------------------------------------------------------------------------------------------------------
% %              SD
% %---------------------------------------------------------------------------------------------------------

%     
% % -----衛星組み合わせ全通り-------------------------------------------------
%   C=combnk(1:length(prn_u),2);                                            % 衛星の組み合わせ
%   for i=1:length(C)
%   rho_SD(i,1) = rho_u(C(i,1)) - rho_u(C(i,2));                            % rho : コード擬似距離 
%   dtsv_SD(i,1) = dtsv(C(i,1)) -dtsv(C(i,2));                              % dtsv : 衛星時計誤差
%   end
  
%----SD----------------------------------------------------------------------
%     x_SD=x;
    
 for i = 1 : 10
    tx_SD = x_SD;
    H1_SD = zeros(satnum1-1,3);
    H2_SD = zeros(satnum2-1,3);
    H_SD_L1=zeros(satnum_L1-1,3);
    H_SD_L2=zeros(satnum_L2-1,3);

    for k=1:satnum1
        tr_SD_1(k,1) = norm( tx_SD - (SD_A1_1(k,2:4))');
    end    
    for k=1:satnum2
        tr_SD_2(k,1) = norm( tx_SD - (SD_A1_2(k,2:4))');
    end    

    for i = 1:satnum_L1
        tr_SD1_L1(i,1)=norm( tx_SD - (SD_A1_L1(i,2:4))');
    end    
    for i = 1:satnum_L2
        tr_SD1_L2(i,1)=norm( tx_SD - (SD_A1_L2(i,2:4))');
    end   

    for j = 1 : satnum1-1
        tr1_SD(j,1) = tr_SD_1(1,1)-tr_SD_1(j+1,1);
        H1_SD(j,1:3) = ( tx_SD - (SD_A1_1(1,2:4))')./tr_SD_1(1,1)  - ( tx_SD - (SD_A1_1(j+1,2:4))')./tr_SD_1(j+1,1);
    end    
    for j = 1 : satnum2-1
        tr2_SD(j,1) = tr_SD_2(1,1)-tr_SD_2(j+1,1);
        H2_SD(j,1:3) = ( tx_SD - (SD_A1_2(1,2:4))')./tr_SD_2(1,1)  - ( tx_SD - (SD_A1_2(j+1,2:4))')./tr_SD_2(j+1,1);
    end  

    for i = 1 : satnum_L1-1
        tr_SD_L1(i,1) = tr_SD1_L1(1,1)-tr_SD1_L1(i+1,1);
        H_SD_L1(i,1:3) = ( tx_SD - (SD_A1_L1(1,2:4))')./tr_SD1_L1(1,1)  - ( tx_SD - (SD_A1_L1(i+1,2:4))')./tr_SD1_L1(i+1,1);
    end
    for i = 1 : satnum_L2-1
        tr_SD_L2(i,1) = tr_SD1_L2(1,1)-tr_SD1_L2(i+1,1);
        H_SD_L2(i,1:3) = ( tx_SD - (SD_A1_L2(1,2:4))')./tr_SD1_L2(1,1)  - ( tx_SD - (SD_A1_L2(i+1,2:4))')./tr_SD1_L2(i+1,1);
    end    
%     
%     -------------------------------------------------------------------------------------
    y1_SD_rho = rho1_SD - tr1_SD - trop1_SD + CC*dtsv1_SD+ H1_SD(:,1:3)*tx_SD;
    y2_SD_rho = rho2_SD - tr2_SD - trop2_SD + CC*dtsv2_SD+ H2_SD(:,1:3)*tx_SD;
    y3_SD_L1 = L1_SD  - tr_SD_L1 - tropL1_SD + CC*dtsv_SD_L1 + H_SD_L1(:,1:3)*tx_SD;    
    y4_SD_L2 = L2_SD  - tr_SD_L2 - tropL2_SD + CC*dtsv_SD_L2 + H_SD_L2(:,1:3)*tx_SD;      

    H1_SD(:,4:3+satnum_L1-1)=zeros(satnum1-1,satnum_L1-1);
    H1_SD(:,3+satnum_L1-1+1:3+satnum_L1-1+satnum_L2-1)=zeros(satnum1-1,satnum_L2-1);
    
    H2_SD(:,4:3+satnum_L1-1)=zeros(satnum2-1,satnum_L1-1);
    H2_SD(:,3+satnum_L1-1+1:3+satnum_L1-1+satnum_L2-1)=zeros(satnum2-1,satnum_L2-1);
    
    H_SD_L1(:,4:3+satnum_L1-1)=lam1G*eye(satnum_L1-1);
    H_SD_L1(:,3+satnum_L1-1+1:3+satnum_L1-1+satnum_L2-1)=zeros(satnum_L1-1,satnum_L2-1);
    
    H_SD_L2(:,4:3+satnum_L1-1)=zeros(satnum_L2-1,satnum_L1-1);
    H_SD_L2(:,3+satnum_L1-1+1:3+satnum_L1-1+satnum_L2-1)=lam2G*eye(satnum_L2-1);    
    
    H_SD_all=[H1_SD;H2_SD;H_SD_L1;H_SD_L2];
    y_SD=[y1_SD_rho;y2_SD_rho; y3_SD_L1; y4_SD_L2];
    
    test=H_SD_all'*inv(R_SD)*H_SD_all;
    tmp_SD = inv(H_SD_all'*inv(R_SD)*H_SD_all)*H_SD_all'*inv(R_SD)*y_SD;                  % x_SD: 座標推定値
    
    x_SD=tmp_SD(1:3);
    N_SD=tmp_SD(4:end);
    N1_SD=tmp_SD(4:3+satnum_L1-1);
    N2_SD=tmp_SD(3+satnum_L1-1+1:end);
 %----------------------------------------------------------------------------------------------   
    prn_nonref1(:,1)=SD_A1_1(2:end,8);
    prn_nonref2(:,1)=SD_A1_2(2:end,8);

    %SD_all_rho=horzcat(rho1_SD, rho2_SD, dtsv1_SD, tr1_SD, tr2_SD, SD_A1_1(2:end,8), SD_A1_2(2:end,8));
    SD_all_rho{1,1}=horzcat(rho1_SD, dtsv1_SD, tr1_SD, SD_A1_1(2:end,8));
    SD_all_rho{1,2}=horzcat(rho2_SD, dtsv2_SD, tr2_SD, SD_A1_2(2:end,8));
    %衛星時計誤差はC1とC2では変わらない（そもそも同じ衛星から発信されている）ため一つのみ格納する.Lも同じ
    %SD_all_L=horzcat(L1_SD, L2_SD, dtsv_SD_L1, tr_SD_L1, tr_SD_L2, SD_A1_L1(2:end,8), SD_A1_L2(2:end,8));
    SD_all_L{1,1}=horzcat(L1_SD, dtsv_SD_L1, tr_SD_L1, SD_A1_L1(2:end,8));
    SD_all_L{1,2}=horzcat(L2_SD, dtsv_SD_L2, tr_SD_L2, SD_A1_L2(2:end,8));
 %----------------------------------------------------------------------------------------------
    if norm(x_SD - tx_SD) < 5e-3                                            % 反復終了判定
        res_SD = y_SD - H_SD_all*tmp_SD;                                          % 残差の計算
        break;
    end

 end
 

 
 
 
 
 
 %-------------------------------------------------------------------------------------------------------------------------------------

function [x, b, res, x_SD, SD_A1,  H_SD, SD_A1_L1, H_SD_L1, satnum_L1, satnum_L2, SD_all_L1, SD_all_rho, N, N_SD, x_SDA, SD_all_L1A, SD_all_rhoA] = ppls_simple_DD_carrier_3(sat_xyz, rho, rho2, dtsv, x_SD, x, xA, b, B, ion, trop, R, prn_u, epoch, L1, prn_v_L1, L2, prn_v_L2)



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
%
% SD_A1:   [1:仰角　2:衛星座標x 3:y座標 4:z座標 5:コード　6:衛星時計誤差 7:衛星と受信機のノルム 8:使用衛星番号]
% SD_all_rho:   [1:コード衛星間差rho　2:衛星時計誤差 3:衛星と受信機のノルム 4:基準衛星以外の衛星番号]
%SD_A_L1:   [1:仰角　2:衛星座標x　3:y 4:z 5:L1 6:衛星時計誤差 7:衛星と受信機のノルム 8:衛星番号 9:整数値バイアス]
% [Description]
% 時刻，PRN番号，放送暦，擬似距離を受け取り，prnで指定された衛星の座標，衛星時計誤差を求めて返します
% C1,C2,L1,L2が観測された衛星数は同じものとする

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% ppls_simple.m                                                                 %
%                                                                               %
%-------------------------------------------------------------------------------%

global CC OMGE_G message lam1G
    OMGE = OMGE_G;

satnum = length(rho);
% satnum1 = length(rho);
% satnum2 = length(rho2);
% satnum = satnum1+satnum2;
satnum_L1 = length(L1);
satnum_L2 = length(L2);
%satnum_L = satnum_L1+satnum_L2;
satnum_rho_L1=length(rho)+length(prn_v_L1);
%satnum_rho_L=length(rho)+length(rho2)+length(prn_v_L1)+length(prn_v_L2);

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
if isempty(ion); ion = zeros(satnum,1); ion_L1 = zeros(satnum_L1,1);   ion_SD = zeros(satnum-1,1);end                 % 電離圏補正値なし->ゼロをセット
if isempty(trop); trop = zeros(satnum,1); trop_L1 = zeros(satnum_L1,1); trop_SD = zeros(satnum-1,1); end               % 対流圏補正値なし->ゼロをセット
if isempty(R); R = eye(satnum_rho_L1); R_SD = eye(satnum_rho_L1-2);  end                         % 重み行列なし    ->単位行列セット

% if isempty(ion); ion1 = zeros(satnum1,1); ion2 = zeros(satnum2,1); ion_L1 = zeros(satnum_L1,1); ion_L2 = zeros(satnum_L2,1); ion_SD = zeros(satnum-1,1);end                 % 電離圏補正値なし->ゼロをセット
% if isempty(trop); trop1 = zeros(satnum1,1); trop2 = zeros(satnum2,1); trop_L1 = zeros(satnum_L1,1); trop_L2 = zeros(satnum_L2,1); trop_SD = zeros(satnum-1,1); end               % 対流圏補正値なし->ゼロをセット
% if isempty(R); R = eye(satnum_rho_L); R_SD = eye(satnum_rho_L-2);  end                         % 重み行列なし    ->単位行列セット


Asat_xyz = sat_xyz;                                         % 衛星座標をコピーしておく(一応)

for i = 1 : 10
    tx = x;
    H = zeros(satnum,4+satnum_L1);
    H = zeros(satnum,4);
    H_all=zeros(satnum_rho_L1,4);
    tr = zeros(satnum,1);
    %H1 = zeros(satnum1,4+satnum_L1);
    %H2 = zeros(satnum2,4+satnum_L1);
    %H_all=zeros(satnum_rho_L,4);
    %tr_1 = zeros(satnum1,1);
    %tr_2 = zeros(satnum1,1);
   
    for j = 1 : satnum
        tau = rho(j)/CC - b/CC + dtsv(j);                   % 伝搬時間の計算
        omegatup = OMGE * tau;
        Rz = [ cos(omegatup) sin(omegatup) 0; ...           % 回転行列の作成
              -sin(omegatup) cos(omegatup) 0; ...
                          0             0  1];
        satxyz = Rz * sat_xyz(:,j);                         % 衛星座標回転
        tr(j,1) = norm( tx - satxyz );
        H(j,1:3) = ( tx - satxyz )'./ tr(j,1);
    end
%     for j = 1 : satnum1
%         tau = rho(j)/CC - b/CC + dtsv(j);                   % 伝搬時間の計算
%         omegatup = OMGE * tau;
%         Rz = [ cos(omegatup) sin(omegatup) 0; ...           % 回転行列の作成
%               -sin(omegatup) cos(omegatup) 0; ...
%                           0             0  1];
%         satxyz = Rz * sat_xyz(:,j);                         % 衛星座標回転
%         tr1(j,1) = norm( tx - satxyz );
%         H1(j,1:3) = ( tx - satxyz )'./ tr1(j,1);
%     end
%     for j = 1 : satnum2
%         tau = rho(j)/CC - b/CC + dtsv(j);                   % 伝搬時間の計算
%         omegatup = OMGE * tau;
%         Rz = [ cos(omegatup) sin(omegatup) 0; ...           % 回転行列の作成
%               -sin(omegatup) cos(omegatup) 0; ...
%                           0             0  1];
%         satxyz = Rz * sat_xyz(:,j);                         % 衛星座標回転
%         tr2(j,1) = norm( tx - satxyz );
%         H2(j,1:3) = ( tx - satxyz )'./ tr2(j,1);
%     end 
%     ------------L1に必要な要素を抽出-------------------------------
    A=[prn_u H(:,1:4) tr dtsv sat_xyz'];
    for i=1:satnum_L1
        row=find(A(:,1)==prn_v_L1(i,1));
        H_L1(i,:)=A(row,2:5);
        tr_L1(i,:)=A(row,6);
        dtsv_L1(i,:)=A(row,7);
        sat_xyz_L1(:,i)=A(row,8:10);
    end
%   A1=[prn_u H1(:,1:4) tr1 dtsv sat_xyz'];    
%     for i=1:satnum_L1
%         row=find(A1(:,1)==prn_v_L1(i,1));
%         H_L1(i,:)=A1(row,2:5);
%         tr_L1(i,:)=A1(row,6);
%         dtsv_L1(i,:)=A1(row,7);
%         sat_xyz_L1(:,i)=A1(row,8:10);
%     end    
%     ------------L2に必要な要素を抽出-------------------------------
%   A2=[prn_u H2(:,1:4) tr2 dtsv sat_xyz'];
%     for i=1:satnum_L2
%         row=find(A2(:,1)==prn_v_L2(i,1));
%         H_L2(i,:)=A2(row,2:5);
%         tr_L2(i,:)=A2(row,6);
%         dtsv_L2(i,:)=A2(row,7);
%         sat_xyz_L2(:,i)=A2(row,8:10);
%     end   
    
    y_1= rho  -ion -trop- tr + CC*dtsv + H(:,1:3)*tx;
    y_2 = L1  -ion_L1 -trop_L1 - tr_L1 + CC*dtsv_L1 + H_L1(:,1:3)*tx;
    %y_1= rho  -ion1 -trop1- tr1 + CC*dtsv + H1(:,1:3)*tx;
    %y_2= rho  -ion2 -trop2- tr2 + CC*dtsv + H2(:,1:3)*tx;
    %y_3 = L1  -ion_L1 -trop_L1 - tr_L1 + CC*dtsv_L1 + H_L1(:,1:3)*tx;
    %y_4 = L2  -ion_L2 -trop_L2 - tr_L2 + CC*dtsv_L2 + H_L2(:,1:3)*tx;
    H(:,4) = ones(satnum,1);
    H(:,5:4+satnum_L1)=zeros(satnum,satnum_L1);
    H_L1(:,4)=ones(satnum_L1,1);
    H_L1(:,5:4+satnum_L1)=lam1G*eye(satnum_L1);
    %H1(:,4) = ones(satnum1,1);
    %H2(:,4) = ones(satnum2,1);
    %H1(:,5:4+satnum_L1)=zeros(satnum,satnum_L1);
    %H2(:,5:4+satnum_L1)=zeros(satnum,satnum_L2);
    %H_L1(:,4)=ones(satnum_L1,1);
    %H_L1(:,5:4+satnum_L1)=lam1G*eye(satnum_L1);
    %H_L2(:,4)=ones(satnum_L2,1);
    %H_L2(:,5:4+satnum_L2)=lam2G*eye(satnum_L2);
    H_all=[H;H_L1];
    %H_all=[H1;H2;H_L1;H_L2];
    y=[y_1;y_2];
    %y=[y_1;y_2;y_3;y_4];
    tmp = inv(H_all'*inv(R)*H_all)*H_all'*inv(R)*y;
    x = tmp(1:3);                                           % x: 座標推定値
    b = tmp(4);                                             % b: 受信機時計誤差推定値
    N= tmp(5:end);    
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
    [ele(i,1),azi(i,1),ee1(i,:)]=azel(x,sat_xyz(:,i));
end
   
% %----★コード★SDの計算準備（要素をまとめたもの）SD_A=[1:仰角　2:衛星座標x 3:y座標 4:z座標 5:コード　6:衛星時計誤差 7:衛星と受信機のノルム 8:衛星番号 ]
SD_A_rho=horzcat(ele, sat_xyz', rho, dtsv, tr ,prn_u);   
SD_A1=sortrows(SD_A_rho,1,'descend');  
%SD_A_rho1=horzcat(ele, sat_xyz', rho, dtsv, tr1 ,prn_u);  
%SD_A_rho2=horzcat(ele, sat_xyz', rho2, dtsv, tr2 ,prn_u);
%SD_A1_1=sortrows(SD_A_rho1,1,'descend');
%SD_A1_2=sortrows(SD_A_rho2,1,'descend');
    
    for i=1:satnum-1
        rho_SD(i,1)=SD_A1(1,5)-SD_A1(i+1,5);                            %rho_p-rho_q
        dtsv_SD(i,1)=SD_A1(1,6)-SD_A1(i+1,6);                           %dtsv_p(受信機時計誤差)-dtsv_q
    end
    
%     for i=1:satnum1-1
%         rho1_SD(i,1)=SD_A1_1(1,5)-SD_A1_1(i+1,5);                            %rho_p-rho_q
%         dtsv1_SD(i,1)=SD_A1_1(1,6)-SD_A1_1(i+1,6);                           %dtsv_p(受信機時計誤差)-dtsv_q
%     end    
%     for i=1:satnum2-1
%         rho2_SD(i,1)=SD_A1_2(1,5)-SD_A1_2(i+1,5);                            %rho_p-rho_q
%         dtsv2_SD(i,1)=SD_A1_2(1,6)-SD_A1_2(i+1,6);                           %dtsv_p(受信機時計誤差)-dtsv_q
%     end 
    
% -----★L1★SDの計算準備----------------------------------------------------
    % -----------------------------------------------------
    % prn_v_L1に存在する衛星の仰角をピックアップ
    %------------------------------------------------------- 

    for i=1:satnum_L1
        row_1=find(SD_A_rho(:,8)==prn_v_L1(i,1));
        ele_L1(i,:)=SD_A_rho(row_1,1);
    end

%     for i=1:satnum_L1
%         row_1=find(SD_A_rho1(:,8)==prn_v_L1(i,1));
%         ele_L1(i,:)=SD_A_rho1(row_1,1);
%     end
%     for i=1:satnum_L2
%         row_2=find(SD_A_rho2(:,8)==prn_v_L2(i,1));
%         ele_L2(i,:)=SD_A_rho2(row_1,1);
%     end        

    %  -SD計算準備　(要素をまとめたもの) SD_A_L1=[1:仰角　2:衛星座標x　3:y 4:z 5:L1 6:衛星時計誤差 7:衛星と受信機のノルム 8:衛星番号 9:整数値バイアス]
    SD_A_L1=horzcat(ele_L1, sat_xyz_L1', L1, dtsv_L1, tr_L1, prn_v_L1, N );
    SD_A1_L1=sortrows(SD_A_L1,1,'descend');
    
%     SD_A_L1=horzcat(ele_L1, sat_xyz_L1', L1, dtsv_L1, tr_L1, prn_v_L1, N );
%     SD_A1_L1=sortrows(SD_A_L1,1,'descend');    
%     SD_A_L2=horzcat(ele_L2, sat_xyz_L2', L2, dtsv_L2, tr_L2, prn_v_L2, N );
%     SD_A1_L2=sortrows(SD_A_L2,1,'descend');             

    for i=1:satnum_L1-1
        L1_SD(i,1)=SD_A1_L1(1,5)-SD_A1_L1(i+1,5);                            %L1_p-L1_q
        dtsv_SD_L1(i,1)=SD_A1_L1(1,6)-SD_A1_L1(i+1,6);                       %dtsv_p(受信機時計誤差)-dtsv_q
%         N_SD(i,1)=SD_A_L1(1,9)-SD_A_L1_1(i+1,9);
    end

%     for i=1:satnum_L1-1
%         L1_SD(i,1)=SD_A1_L1(1,5)-SD_A1_L1(i+1,5);                           
%         dtsv_SD_L1(i,1)=SD_A1_L1(1,6)-SD_A1_L1(i+1,6);                       
%     end
%     for i=1:satnum_L2-1
%         L2_SD(i,1)=SD_A1_L2(1,5)-SD_A1_L2(i+1,5);                            
%         dtsv_SD_L2(i,1)=SD_A1_L2(1,6)-SD_A1_L2(i+1,6);                       
%     end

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
    H_SD = zeros(satnum-1,3);
    H_SD_L1=zeros(satnum_L1-1,3);
    %H1_SD = zeros(satnum1-1,3);
    %H2_SD = zeros(satnum2-1,3);
    %H_SD_L1=zeros(satnum_L1-1,3);
    %H_SD_L2=zeros(satnum_L2-1,3);
    for k=1:satnum
        tr_SD_1(k,1) = norm( tx_SD - (SD_A1(k,2:4))');
    end
%     for k=1:satnum1
%         tr_SD_1(k,1) = norm( tx_SD - (SD_A1_1(k,2:4))');
%     end    
%     for k=1:satnum2
%         tr_SD_2(k,1) = norm( tx_SD - (SD_A1_2(k,2:4))');
%     end    
    for i = 1:satnum_L1
        tr_SD_L1_1(i,1)=norm( tx_SD - (SD_A1_L1(i,2:4))');
    end
%     for i = 1:satnum_L1
%         tr_SD1_L1(i,1)=norm( tx_SD - (SD_A1_L1(i,2:4))');
%     end    
%     for i = 1:satnum_L2
%         tr_SD1_L2(i,1)=norm( tx_SD - (SD_A1_L2(i,2:4))');
%     end   
    for j = 1 : satnum-1
        tr_SD(j,1) = tr_SD_1(1,1)-tr_SD_1(j+1,1);
        H_SD(j,1:3) = ( tx_SD - (SD_A1(1,2:4))')./tr_SD_1(1,1)  - ( tx_SD - (SD_A1(j+1,2:4))')./tr_SD_1(j+1,1);
    end
%     for j = 1 : satnum1-1
%         tr1_SD(j,1) = tr_SD_1(1,1)-tr_SD_1(j+1,1);
%         H1_SD(j,1:3) = ( tx_SD - (SD_A1_1(1,2:4))')./tr_SD_1(1,1)  - ( tx_SD - (SD_A1_1(j+1,2:4))')./tr_SD_1(j+1,1);
%     end    
%     for j = 1 : satnum2-1
%         tr2_SD(j,1) = tr_SD_2(1,1)-tr_SD_2(j+1,1);
%         H2_SD(j,1:3) = ( tx_SD - (SD_A1_2(1,2:4))')./tr_SD_2(1,1)  - ( tx_SD - (SD_A1_2(j+1,2:4))')./tr_SD_2(j+1,1);
%     end  
    
    for i = 1 : satnum_L1-1
        tr_SD_L1(i,1) = tr_SD_L1_1(1,1)-tr_SD_L1_1(i+1,1);
        H_SD_L1(i,1:3) = ( tx_SD - (SD_A1_L1(1,2:4))')./tr_SD_L1_1(1,1)  - ( tx_SD - (SD_A1_L1(i+1,2:4))')./tr_SD_L1_1(i+1,1);
    end
%     for i = 1 : satnum_L1-1
%         tr_SD_L1(i,1) = tr_SD1_L1(1,1)-tr_SD1_L1(i+1,1);
%         H_SD_L1(i,1:3) = ( tx_SD - (SD_A1_L1(1,2:4))')./tr_SD1_L1(1,1)  - ( tx_SD - (SD_A1_L1(i+1,2:4))')./tr_SD1_L1(i+1,1);
%     end
%     for i = 1 : satnum_L2-1
%         tr_SD_L2(i,1) = tr_SD1_L2(1,1)-tr_SD1_L2(i+1,1);
%         H_SD_L2(i,1:3) = ( tx_SD - (SD_A1_L2(1,2:4))')./tr_SD1_L2(1,1)  - ( tx_SD - (SD_A1_L2(i+1,2:4))')./tr_SD1_L2(i+1,1);
%     end    
%     
%     -------------------------------------------------------------------------------------
    y_SD_rho = rho_SD - tr_SD + CC*dtsv_SD+ H_SD(:,1:3)*tx_SD;
    y_SD_L1 = L1_SD  - tr_SD_L1 + CC*dtsv_SD_L1 + H_SD_L1(:,1:3)*tx_SD;
%     y1_SD_rho = rho1_SD - tr1_SD + CC*dtsv1_SD+ H1_SD(:,1:3)*tx_SD;
%     y2_SD_rho = rho2_SD - tr2_SD + CC*dtsv2_SD+ H2_SD(:,1:3)*tx_SD;
%     y3_SD_L1 = L1_SD  - tr_SD_L1 + CC*dtsv_SD_L1 + H_SD_L1(:,1:3)*tx_SD;    
%     y4_SD_L2 = L2_SD  - tr_SD_L2 + CC*dtsv_SD_L2 + H_SD_L2(:,1:3)*tx_SD;      
    H_SD(:,4:3+satnum_L1-1)=zeros(satnum-1,satnum_L1-1);
    H_SD_L1(:,4:3+satnum_L1-1)=lam1G*eye(satnum_L1-1);
%     H1_SD(:,4:3+satnum_L1-1)=zeros(satnum-1,satnum_L1-1);
%     H2_SD(:,4:3+satnum_L1-1)=zeros(satnum-1,satnum_L1-1);
%     H_SD_L1(:,4:3+satnum_L1-1)=lam1G*eye(satnum_L1-1);    
%     H_SD_L2(:,4:3+satnum_L2-1)=lam2G*eye(satnum_L2-1);    
    H_SD_all=[H_SD;H_SD_L1];
    %H_SD_all=[H1_SD;H2_SD;H_SD_L1;H_SD_L2];
    y_SD=[y_SD_rho; y_SD_L1];
    %y_SD=[y1_SD_rho;y2_SD_rho; y_SD_L1; y_SD_L2];
    tmp_SD = inv(H_SD_all'*inv(R_SD)*H_SD_all)*H_SD_all'*inv(R_SD)*y_SD;                  % x_SD: 座標推定値
    
    x_SD=tmp_SD(1:3);
    N_SD=tmp_SD(4:end);
 %----------------------------------------------------------------------------------------------   
    prn_nonref(:,1)=SD_A1(2:end,8);
    %prn_nonref1(:,1)=SD_A1_1(2:end,8);
    %prn_nonref2(:,1)=SD_A1_2(2:end,8);
    SD_all_rho=horzcat(rho_SD, dtsv_SD, tr_SD, prn_nonref);
    %SD_all_rho=horzcat(rho1_SD, rho2_SD, dtsv1_SD, tr1_SD, tr2_SD, SD_A1_1(2:end,8), SD_A1_2(2:end,8));
    %衛星時計誤差はC1とC2では変わらない（そもそも同じ衛星から発信されている）ため一つのみ格納する.Lも同じ
    SD_all_L1=horzcat(L1_SD, dtsv_SD_L1, tr_SD_L1, SD_A1_L1(2:end,8));
    %SD_all_L=horzcat(L1_SD, L2_SD, dtsv_SD_L1, tr_SD_L1, tr_SD_L2, SD_A1_L1(2:end,8), SD_A1_L2(2:end,8));
 %----------------------------------------------------------------------------------------------
    if norm(x_SD - tx_SD) < 5e-3                                            % 反復終了判定
        res_SD = y_SD - H_SD_all*tmp_SD;                                          % 残差の計算
        break;
    end
   
 end
 
 
 
 
 
 
 %---------------------------カルマンフィルタ付きの二重差計算で固定する1エポック目でのSDの値(xA)でもう一度計算，格納する----------------------------------------------
HA = zeros(satnum,4+satnum_L1);
HA = zeros(satnum,4);
H_allA=zeros(satnum_rho_L1,4);
trA = zeros(satnum,1);
%H1A = zeros(satnum1,4+satnum_L1);
%H2A = zeros(satnum2,4+satnum_L1);
%H_allA=zeros(satnum_rho_L,4);
%tr_1A = zeros(satnum1,1);
%tr_2A = zeros(satnum1,1);
tx = xA;
for j = 1 : satnum
    tau = rho(j)/CC - B/CC + dtsv(j);                   % 伝搬時間の計算
    omegatup = OMGE * tau;
    Rz = [ cos(omegatup) sin(omegatup) 0; ...           % 回転行列の作成
           -sin(omegatup) cos(omegatup) 0; ...
                       0             0  1];
    Asatxyz = Rz * Asat_xyz(:,j);                         % 衛星座標回転
    trA(j,1) = norm( tx - Asatxyz );
    HA(j,1:3) = ( tx - Asatxyz )'./ trA(j,1);
end
%     for j = 1 : satnum1
%         tau = rho(j)/CC - b/CC + dtsv(j);                   % 伝搬時間の計算
%         omegatup = OMGE * tau;
%         Rz = [ cos(omegatup) sin(omegatup) 0; ...           % 回転行列の作成
%               -sin(omegatup) cos(omegatup) 0; ...
%                           0             0  1];
%         satxyz = Rz * sat_xyz(:,j);                         % 衛星座標回転
%         tr1A(j,1) = norm( tx - satxyz );
%         H1A(j,1:3) = ( tx - satxyz )'./ tr1A(j,1);
%     end
%     for j = 1 : satnum2
%         tau = rho(j)/CC - b/CC + dtsv(j);                   % 伝搬時間の計算
%         omegatup = OMGE * tau;
%         Rz = [ cos(omegatup) sin(omegatup) 0; ...           % 回転行列の作成
%               -sin(omegatup) cos(omegatup) 0; ...
%                           0             0  1];
%         satxyz = Rz * sat_xyz(:,j);                         % 衛星座標回転
%         tr2A(j,1) = norm( tx - satxyz );
%         H2A(j,1:3) = ( tx - satxyz )'./ tr2A(j,1);
%     end 
%-----L1に必要な要素を抽出
AA=[prn_u HA(:,1:4) trA dtsv Asat_xyz'];
for i=1:satnum_L1
row=find(AA(:,1)==prn_v_L1(i,1));
H_L1A(i,:)=AA(row,2:5);
tr_L1A(i,:)=AA(row,6);
dtsv_L1A(i,:)=AA(row,7);
sat_xyz_L1A(:,i)=AA(row,8:10);
end
%   AA1=[prn_u H1A(:,1:4) tr1A dtsv sat_xyz'];    
%     for i=1:satnum_L1
%         row=find(AA1(:,1)==prn_v_L1(i,1));
%         H_L1A(i,:)=AA1(row,2:5);
%         tr_L1A(i,:)=AA1(row,6);
%         dtsv_L1A(i,:)=AA1(row,7);
%         sat_xyz_L1A(:,i)=AA1(row,8:10);
%     end    
%-----L2に必要な要素を抽出
%   AA2=[prn_u H2(:,1:4) tr2 dtsv sat_xyz'];
%     for i=1:satnum_L2
%         row=find(AA2(:,1)==prn_v_L2(i,1));
%         H_L2A(i,:)=AA2(row,2:5);
%         tr_L2A(i,:)=AA2(row,6);
%         dtsv_L2A(i,:)=AA2(row,7);
%         sat_xyz_L2A(:,i)=AA2(row,8:10);
%     end 

y_1A= rho  -ion -trop- trA + CC*dtsv + HA(:,1:3)*tx;
y_2A = L1  -ion_L1 -trop_L1 - tr_L1A + CC*dtsv_L1A + H_L1A(:,1:3)*tx;
%y_1A= rho  -ion1 -trop1- tr1 + CC*dtsv + H1A(:,1:3)*tx;
%y_2A= rho  -ion2 -trop2- tr2 + CC*dtsv + H2A(:,1:3)*tx;
%y_3A = L1  -ion_L1 -trop_L1 - tr_L1A + CC*dtsv_L1 + H_L1(:,1:3)*tx;
%y_4A = L2  -ion_L2 -trop_L2 - tr_L2A + CC*dtsv_L2 + H_L2(:,1:3)*tx;
HA(:,4) = ones(satnum,1);
HA(:,5:4+satnum_L1)=zeros(satnum,satnum_L1);
H_L1A(:,4)=ones(satnum_L1,1);
H_L1A(:,5:4+satnum_L1)=lam1G*eye(satnum_L1);
%H1A(:,4) = ones(satnum1,1);
%H2A(:,4) = ones(satnum2,1);
%H1A(:,5:4+satnum_L1)=zeros(satnum,satnum_L1);
%H2A(:,5:4+satnum_L1)=zeros(satnum,satnum_L2);
%H_L1A(:,4)=ones(satnum_L1,1);
%H_L1A(:,5:4+satnum_L1)=lam1G*eye(satnum_L1);
%H_L2A(:,4)=ones(satnum_L2,1);
%H_L2A(:,5:4+satnum_L2)=lam2G*eye(satnum_L2);
H_allA=[HA;H_L1A];
%H_allA=[H1;H2;H_L1;H_L2];
yA=[y_1A;y_2A];
%yA=[y_1;y_2;y_3;y_4];
% %----★コード★SDの計算準備（要素をまとめたもの）SD_A=[1:仰角　2:衛星座標x 3:y座標 4:z座標 5:コード　6:衛星時計誤差 7:衛星と受信機のノルム 8:衛星番号 ]
SD_A_rhoA=horzcat(ele, Asat_xyz', rho, dtsv, trA ,prn_u);   
SD_A_1A=sortrows(SD_A_rhoA,1,'descend'); 
%SD_A_rho1A=horzcat(ele, sat_xyz', rho, dtsv, tr1 ,prn_u);  
%SD_A_rho2A=horzcat(ele, sat_xyz', rho2, dtsv, tr2 ,prn_u);
%SD_A1_1A=sortrows(SD_A_rho1,1,'descend');
%SD_A1_2A=sortrows(SD_A_rho2,1,'descend'); 
  for i=1:satnum-1
    rho_SDA(i,1)=SD_A_1A(1,5)-SD_A_1A(i+1,5);
    dtsv_SDA(i,1)=SD_A_1A(1,6)-SD_A_1A(i+1,6);
  end
%     for i=1:satnum1-1
%         rho1_SDA(i,1)=SD_A1_1A(1,5)-SD_A1_1A(i+1,5);                            %rho_p-rho_q
%         dtsv1_SDA(i,1)=SD_A1_1A(1,6)-SD_A1_1A(i+1,6);                           %dtsv_p(受信機時計誤差)-dtsv_q
%     end    
%     for i=1:satnum2-1
%         rho2_SDA(i,1)=SD_A1_2A(1,5)-SD_A1_2A(i+1,5);                            %rho_p-rho_q
%         dtsv2_SDA(i,1)=SD_A1_2A(1,6)-SD_A1_2A(i+1,6);                           %dtsv_p(受信機時計誤差)-dtsv_q
%     end 
  % -----★L1★SDの計算準備----------------------------------------------------
    % -----------------------------------------------------
    % prn_v_L1に存在する衛星の仰角をピックアップ
    %------------------------------------------------------- 
  for i=1:satnum_L1
    row_1=find(SD_A_rho(:,8)==prn_v_L1(i,1));
    ele_L1(i,:)=SD_A_rho(row_1,1);
  end
%     for i=1:satnum_L1
%         row_1=find(SD_A_rho1(:,8)==prn_v_L1(i,1));
%         ele_L1(i,:)=SD_A_rho1(row_1,1);
%     end
%     for i=1:satnum_L2
%         row_2=find(SD_A_rho2(:,8)==prn_v_L2(i,1));
%         ele_L2(i,:)=SD_A_rho2(row_1,1);
%     end     
    %  -SD計算準備　(要素をまとめたもの) SD_A_L1=[1:仰角　2:衛星座標x　3:y 4:z 5:L1 6:衛星時計誤差 7:衛星と受信機のノルム 8:衛星番号 9:整数値バイアス]
SD_A_L1A=horzcat(ele_L1, sat_xyz_L1A', L1, dtsv_L1, tr_L1A, prn_v_L1, N );
SD_A_L1_1A=sortrows(SD_A_L1A,1,'descend');
%     SD_A_L1A=horzcat(ele_L1, sat_xyz_L1', L1, dtsv_L1, tr_L1, prn_v_L1, N );
%     SD_A1_L1A=sortrows(SD_A_L1,1,'descend');    
%     SD_A_L2A=horzcat(ele_L2, sat_xyz_L2', L2, dtsv_L2, tr_L2, prn_v_L2, N );
%     SD_A1_L2A=sortrows(SD_A_L2,1,'descend');
  for i=1:satnum_L1-1
    L1_SDA(i,1)=SD_A_L1_1A(1,5)-SD_A_L1_1A(i+1,5);                            %L1_p-L1_q
    dtsv_SD_L1A(i,1)=SD_A_L1_1A(1,6)-SD_A_L1_1A(i+1,6);
  end
%     for i=1:satnum_L1-1
%         L1_SDA(i,1)=SD_A1_L1A(1,5)-SD_A1_L1A(i+1,5);                           
%         dtsv_SD_L1A(i,1)=SD_A1_L1A(1,6)-SD_A1_L1A(i+1,6);                       
%     end
%     for i=1:satnum_L2-1
%         L2_SDA(i,1)=SD_A1_L2A(1,5)-SD_A1_L2A(i+1,5);                            
%         dtsv_SD_L2A(i,1)=SD_A1_L2A(1,6)-SD_A1_L2A(i+1,6);                       
%     end 
 
% %---------------------------------------------------------------------------------------------------------
% %              SD格納
% %---------------------------------------------------------------------------------------------------------
 
  for i = 1 : 10
    tx_SD = xA;
    H_SDA = zeros(satnum-1,3);
    H_SD_L1A=zeros(satnum_L1-1,3);
    %H1_SDA = zeros(satnum1-1,3);
    %H2_SDA = zeros(satnum2-1,3);
    %H_SD_L1A=zeros(satnum_L1-1,3);
    %H_SD_L2A=zeros(satnum_L2-1,3);
    for k=1:satnum
        tr_SD_1A(k,1) = norm( tx_SD - (SD_A_1A(k,2:4))');
    end
%     for k=1:satnum1
%         tr_SD_1A(k,1) = norm( tx_SD - (SD_A1_1A(k,2:4))');
%     end    
%     for k=1:satnum2
%         tr_SD_2A(k,1) = norm( tx_SD - (SD_A1_2A(k,2:4))');
%     end 
    for i = 1:satnum_L1
        tr_SD_L1_1A(i,1)=norm( tx_SD - (SD_A_L1_1A(i,2:4))');
    end
%     for i = 1:satnum_L1
%         tr_SD1_L1A(i,1)=norm( tx_SD - (SD_A1_L1A(i,2:4))');
%     end    
%     for i = 1:satnum_L2
%         tr_SD1_L2A(i,1)=norm( tx_SD - (SD_A1_L2A(i,2:4))');
%     end
    for j = 1 : satnum-1
        tr_SDA(j,1) = tr_SD_1A(1,1)-tr_SD_1A(j+1,1);
        H_SDA(j,1:3) = ( tx_SD - (SD_A_1A(1,2:4))')./tr_SD_1A(1,1)  - ( tx_SD - (SD_A_1A(j+1,2:4))')./tr_SD_1A(j+1,1);
    end
%     for j = 1 : satnum1-1
%         tr1_SDA(j,1) = tr_SD_1A(1,1)-tr_SD_1A(j+1,1);
%         H1_SDA(j,1:3) = ( tx_SD - (SD_A1_1A(1,2:4))')./tr_SD_1A(1,1)  - ( tx_SD - (SD_A1_1A(j+1,2:4))')./tr_SD_1A(j+1,1);
%     end    
%     for j = 1 : satnum2-1
%         tr2_SDA(j,1) = tr_SD_2A(1,1)-tr_SD_2A(j+1,1);
%         H2_SDA(j,1:3) = ( tx_SD - (SD_A1_2A(1,2:4))')./tr_SD_2A(1,1)  - ( tx_SD - (SD_A1_2A(j+1,2:4))')./tr_SD_2A(j+1,1);
%     end 
    for i = 1 : satnum_L1-1
        tr_SD_L1A(i,1) = tr_SD_L1_1A(1,1)-tr_SD_L1_1A(i+1,1);
        H_SD_L1A(i,1:3) = ( tx_SD - (SD_A_L1_1A(1,2:4))')./tr_SD_L1_1A(1,1)  - ( tx_SD - (SD_A_L1_1A(i+1,2:4))')./tr_SD_L1_1A(i+1,1);
    end
%     for i = 1 : satnum_L1-1
%         tr_SD_L1A(i,1) = tr_SD1_L1A(1,1)-tr_SD1_L1A(i+1,1);
%         H_SD_L1A(i,1:3) = ( tx_SD - (SD_A1_L1A(1,2:4))')./tr_SD1_L1A(1,1)  - ( tx_SD - (SD_A1_L1A(i+1,2:4))')./tr_SD1_L1A(i+1,1);
%     end
%     for i = 1 : satnum_L2-1
%         tr_SD_L2A(i,1) = tr_SD1_L2A(1,1)-tr_SD1_L2A(i+1,1);
%         H_SD_L2A(i,1:3) = ( tx_SD - (SD_A1_L2A(1,2:4))')./tr_SD1_L2A(1,1)  - ( tx_SD - (SD_A1_L2A(i+1,2:4))')./tr_SD1_L2A(i+1,1);
%     end        

%     -------------------------------------------------------------------------------------
    y_SD_rhoA = rho_SDA - tr_SDA + CC*dtsv_SDA+ H_SDA(:,1:3)*tx_SD;
    y_SD_L1A = L1_SDA  - tr_SD_L1A + CC*dtsv_SD_L1A + H_SD_L1A(:,1:3)*tx_SD;
%     y1_SD_rhoA = rho1_SDA - tr1_SDA + CC*dtsv1_SDA+ H1_SDA(:,1:3)*tx_SD;
%     y2_SD_rhoA = rho2_SDA - tr2_SDA + CC*dtsv2_SDA+ H2_SDA(:,1:3)*tx_SD;
%     y3_SD_L1A = L1_SDA  - tr_SD_L1A + CC*dtsv_SD_L1A + H_SD_L1A(:,1:3)*tx_SD;    
%     y4_SD_L2A = L2_SDA  - tr_SD_L2A + CC*dtsv_SD_L2A + H_SD_L2A(:,1:3)*tx_SD;
    H_SDA(:,4:3+satnum_L1-1)=zeros(satnum-1,satnum_L1-1);
    H_SD_L1A(:,4:3+satnum_L1-1)=lam1G*eye(satnum_L1-1);
%     H1_SDA(:,4:3+satnum_L1-1)=zeros(satnum-1,satnum_L1-1);
%     H2_SDA(:,4:3+satnum_L1-1)=zeros(satnum-1,satnum_L1-1);
%     H_SD_L1A(:,4:3+satnum_L1-1)=lam1G*eye(satnum_L1-1);    
%     H_SD_L2A(:,4:3+satnum_L2-1)=lam2G*eye(satnum_L2-1);  
    H_SD_allA=[H_SDA;H_SD_L1A];
    %H_SD_allA=[H1_SD;H2_SD;H_SD_L1;H_SD_L2];
    y_SDA=[y_SD_rhoA; y_SD_L1A];
    %y_SDA=[y1_SD_rho;y2_SD_rho; y_SD_L1; y_SD_L2];
    tmp_SD = inv(H_SD_allA'*inv(R_SD)*H_SD_allA)*H_SD_allA'*inv(R_SD)*y_SDA;                  % x_SD: 座標推定値
    
    x_SDA=tmp_SD(1:3);
    N_SDA=tmp_SD(4:end);
 %----------------------------------------------------------------------------------------------   
      prn_nonrefA(:,1)=SD_A_1A(2:end,8);
      %prn_nonref1(:,1)=SD_A1_1A(2:end,8);
      %prn_nonref2(:,1)=SD_A1_2A(2:end,8);
     SD_all_rhoA=horzcat(rho_SDA, dtsv_SDA, tr_SDA, prn_nonrefA);
     SD_all_L1A=horzcat(L1_SDA, dtsv_SD_L1A, tr_SD_L1A, SD_A_L1_1A(2:end,8));
     %SD_all_rhoA=horzcat(rho1_SD, rho2_SD, dtsv1_SD, tr1_SD, tr2_SD);
     %SD_all_L1=horzcat(L1_SD, L2_SD, dtsv_SD_L1, tr_SD_L1, tr_SD_L2);
 %----------------------------------------------------------------------------------------------
    if norm(x_SDA - tx_SD) < 5e-3                                            % 反復終了判定
        res_SD = y_SDA - H_SD_allA*tmp_SD;                                          % 残差の計算
        break;
    end
  end
 %-------------------------------------------------------------------------------------------------------------------------------------

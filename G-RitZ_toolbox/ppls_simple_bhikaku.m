function [x, b, res, x_SD, SD_A_1, SD_A_2,H_SD] = ppls_simple(sat_xyz, rho, dtsv, x_SD, x, b, ion, trop, R, prn_u, rho_u, epoch)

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
% [Description]
% 時刻，PRN番号，放送暦，擬似距離を受け取り，prnで指定された衛星の座標，衛星時計誤差を求めて返します

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% ppls_simple.m                                                                 %
%                                                                               %
%-------------------------------------------------------------------------------%

global CC OMGE_G message
    OMGE = OMGE_G;

satnum = length(rho);

if satnum < 4                                               % 衛星が4未満のとき測位結果をNaNにして戻す
    x = NaN(3,1); 
    x_SD= NaN(3,1);
    b = NaN; 
    res = NaN(satnum,1);
    message = strcat(message, '->sat less than 4');
    return;
end

if isempty(x)||any(isnan(x))|| isempty(x_SD)||any(isnan(x_SD)); x= [0; 0; 0]; x_SD=[0; 0; 0]; x_SD_B=[0; 0; 0]; end            % xの初期値が空またはNaNが含まれる->原点をセット
if isempty(b)||isnan(b); b = 0; end                         % bの初期値が空またはNaN->ゼロをセット
if isempty(ion); ion = zeros(satnum,1);  ion_SD = zeros(satnum-1,1);end                 % 電離圏補正値なし->ゼロをセット
if isempty(trop); trop = zeros(satnum,1); trop_SD = zeros(satnum-1,1); end               % 対流圏補正値なし->ゼロをセット
if isempty(R); R = eye(satnum); R_SD = eye(satnum-1);  end                         % 重み行列なし    ->単位行列セット

for i = 1 : 10
    tx = x;
    H = zeros(satnum,4);
    tr = zeros(satnum,1);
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
    y= rho -ion -trop - tr + CC*dtsv + H(:,1:3)*tx;
%     y_2 = L1 -ion -trop - tr + CC*dtsv + H(:,1:3)*tx;
%     y=[y_1;y_2];
    H(:,4) = ones(satnum,1);
    tmp = inv(H'*inv(R)*H)*H'*inv(R)*y;
    x = tmp(1:3);                                           % x: 座標推定値
    b = tmp(4);                                             % b: 受信機時計誤差推定値
    if norm(x - tx) < 5e-3                                  % 反復終了判定
        res = y - H*tmp;                                    % 残差の計算
        break;
    end
end

%---------------------------------------------------------------------------------------------------------
%              SD
%---------------------------------------------------------------------------------------------------------
% 基準衛星の選出
    for i=1:length(prn_u)
    [ele(i,1),azi(i,1),ee1(i,:)]=azel(x,sat_xyz(:,i));
    end
%---------SDの計算準備（要素をまとめたもの）SD_A=[1:仰角　2:衛星座標x 3:y座標 4:z座標 5:コード　6:衛星時計誤差 7:衛星と受信機のノルム]
    SD_A=horzcat(ele, sat_xyz', rho, dtsv, tr ,prn_u);                            
    SD_A_1=sortrows(SD_A,1,'descend');                                      %SDをeleで降順にソート
   
    for i=1:satnum-1
%         tr_SD(i,1)=SD_A_1(1,7)-SD_A_1(i+1,7);
        rho_SD(i,1)=SD_A_1(1,5)-SD_A_1(i+1,5);
        dtsv_SD(i,1)=SD_A_1(1,6)-SD_A_1(i+1,6);
    end
   
    
% -----衛星組み合わせ全通り-------------------------------------------------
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
    for k=1:satnum
        tr_SD_1(k,1) = norm( tx_SD - (SD_A_1(k,2:4))' );
    end
    for j = 1 : satnum-1
        tr_SD(j,1) = tr_SD_1(1,1)-tr_SD_1(j+1,1);
        H_SD(j,1:3) = ( tx_SD - (SD_A_1(1,2:4))')./tr_SD_1(1,1)  - ( tx_SD - (SD_A_1(j+1,2:4))')./tr_SD_1(j+1,1);
    end
    y_SD = rho_SD -ion_SD -trop_SD - tr_SD + CC*dtsv_SD+ H_SD(:,1:3)*tx_SD;
    x_SD = inv(H_SD'*inv(R_SD)*H_SD)*H_SD'*inv(R_SD)*y_SD;                  % x_SD: 座標推定値
    if norm(x_SD - tx_SD) < 5e-3                                            % 反復終了判定
        res_SD = y_SD - H_SD*x_SD;                                          % 残差の計算
        break;
    end
    prn_nonref(:,1)=SD_A_1(2:end,8);
    SD_A_2=horzcat(rho_SD, dtsv_SD, tr_SD, prn_nonref);
 end

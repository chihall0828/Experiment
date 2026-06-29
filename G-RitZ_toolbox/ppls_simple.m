function [x, b, res, x_SD] = ppls_simple(sat_xyz, rho, dtsv, x_SD, x, b, ion, trop, R, prn_u)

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
% ppls_simple.m                                                                    %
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

if isempty(x)||any(isnan(x))|| isempty(x_SD)||any(isnan(x_SD)); x= [0; 0; 0]; x_SD=[0; 0; 0]; end            % xの初期値が空またはNaNが含まれる->原点をセット
if isempty(b)||isnan(b); b = 0; end                         % bの初期値が空またはNaN->ゼロをセット
if isempty(ion); ion = zeros(satnum,1);  ion_SD = zeros(satnum-1,1);end                 % 電離圏補正値なし->ゼロをセット
if isempty(trop); trop = zeros(satnum,1); trop_SD = zeros(satnum-1,1); end               % 対流圏補正値なし->ゼロをセット
if isempty(R); R = eye(satnum); R_SD = eye(satnum-1); end                         % 重み行列なし    ->単位行列セット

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
    y = rho -ion -trop - tr + CC*dtsv + H(:,1:3)*tx;
    H(:,4) = ones(satnum,1);
    tmp = inv(H'*inv(R)*H)*H'*inv(R)*y;
    x = tmp(1:3);                                           % x: 座標推定値
    b = tmp(4);                                         % b: 受信機時計誤差推定値
    if norm(x - tx) < 5e-3                                      % 反復終了判定
        res = y - H*tmp;                                    % 残差の計算
        break;
    end
end
%---------------------------------------------------------------------------------------------------------
%              SD
%---------------------------------------------------------------------------------------------------------



% if isempty(x)||any(isnan(x)); x = [0; 0; 0]; end            % xの初期値が空またはNaNが含まれる->原点をセット
% if isempty(b)||isnan(b); b = 0; end                         % bの初期値が空またはNaN->ゼロをセット
% if isempty(ion); ion_SD = zeros(satnum-1,1); end                 % 電離圏補正値なし->ゼロをセット
% if isempty(trop); trop_SD = zeros(satnum-1,1); end               % 対流圏補正値なし->ゼロをセット
% if isempty(R); R_SD = eye(satnum-1); end                         % 重み行列なし    ->単位行列セット




% 基準衛星の選出
    for i=1:length(prn_u)
    [ele(i,1),azi(i,1),ee1(i,:)]=azel(x,sat_xyz(:,i));
    end
%---------SDの計算準備（要素をまとめたもの）SD_A=[1:仰角　2:衛星座標x 3:y座標 4:z座標 5:コード　6:衛星時計誤差]
    SD_A=horzcat(ele, sat_xyz', rho, dtsv);                            
    SD_A_1=sortrows(SD_A,1,'descend');                     %SDをeleで降順にソート
    for i=1:satnum-1
        rho_SD(i,1)=SD_A_1(1,5)-SD_A_1(i+1,5);
        dtsv_SD(i,1)=SD_A_1(1,6)-SD_A_1(i+1,6);
    end
    
% -----衛星組み合わせ全通り-------------------------------------------------
%   C=combnk(1:length(prn_u),2);                                  % 衛星の組み合わせ
%   for i=1:length(C)
%   rho_SD(i,1) = rho_u(C(i,1)) - rho_u(C(i,2));                      % rho : コード擬似距離 
%   dtsv_SD(i,1) = dtsv(C(i,1)) -dtsv(C(i,2));                % dtsv : 衛星時計誤差
%   end
  
%----SD----------------------------------------------------------------------

for i = 1 : 10
    tx_SD = x_SD;
    H_SD = zeros(satnum-1,3);
    tr1 = zeros(satnum-1,1);
    tr2 = zeros(satnum-1,1);
    for j = 1 : satnum-1
         tau_SD = rho_SD(j)/CC - b/CC + dtsv_SD(j);              % 伝搬時間の計算
%          tau = rho(j)/CC + dtsv(j);                            % 伝搬時間の計算
        omegatup_SD = OMGE * tau_SD;
        Rz_SD = [ cos(omegatup_SD) sin(omegatup_SD) 0; ...                % 回転行列の作成
              -sin(omegatup_SD) cos(omegatup_SD) 0; ...
                          0             0  1];
      
        satxyz1 = Rz_SD * (SD_A_1(1,2:4))';                         % 衛星座標回転
        satxyz2 = Rz_SD * (SD_A_1(j+1,2:4))';                       % 衛星座標回転
       
        tr1(j,1) = norm( tx - satxyz1 );                         %受信機1と衛星の間の距離
        tr2(j,1) = norm( tx - satxyz2 );                         %受信機2と衛星の間の距離
        H_SD(j,1:3) = ( tx - satxyz1 )'./ tr1(j,1)-( tx - satxyz2 )'./ tr2(j,1);
    end
    y_SD = rho_SD -ion_SD -trop_SD-tr1 + tr2 + CC*dtsv_SD + H_SD(:,1:3)*tx;
%     H(:,4) = ones(satnum,1);
    tmp_SD = inv(H_SD'*inv(R_SD)*H_SD)*H_SD'*inv(R_SD)*y_SD;
    x_SD = tmp_SD(1:3);                                           % x: 座標推定値
%     b = tmp(4);                                             % b: 受信機時計誤差推定値
    if norm(x_SD - tx) < 5e-3                                  % 反復終了判定
        res_SD = y_SD - H_SD*tmp_SD;                                    % 残差の計算
        break;
    end
end
  
  

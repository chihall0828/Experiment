function [x, res] = ppls_simple_SD(sat_xyz, rho, dtsv, x, ion, trop, R,prn_u)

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
    b = NaN; 
    res = NaN(satnum,1);
    message = strcat(message, '->sat less than 4');
    return;
end

if isempty(x)||any(isnan(x)); x = [0; 0; 0]; end            % xの初期値が空またはNaNが含まれる->原点をセット
% if isempty(b)||isnan(b); b = 0; end                         % bの初期値が空またはNaN->ゼロをセット
if isempty(ion); ion = zeros(satnum,1); end                 % 電離圏補正値なし->ゼロをセット
if isempty(trop); trop = zeros(satnum,1); end               % 対流圏補正値なし->ゼロをセット
if isempty(R); R = eye(satnum); end                         % 重み行列なし    ->単位行列セット
  C=combnk(1:length(prn_u),2);
for i = 1 : 10
    tx = x;
    H = zeros(satnum,3);
    tr1 = zeros(satnum,1);
    tr2 = zeros(satnum,1);
    for j = 1 : satnum
%         tau = rho(j)/CC - b/CC + dtsv(j);                   % 伝搬時間の計算
         tau = rho(j)/CC + dtsv(j);                           % 伝搬時間の計算
        omegatup = OMGE * tau;
        Rz = [ cos(omegatup) sin(omegatup) 0; ...           % 回転行列の作成
              -sin(omegatup) cos(omegatup) 0; ...
                          0             0  1];
      
        satxyz1 = Rz * sat_xyz(:,C(j,1));                         % 衛星座標回転
        satxyz2 = Rz * sat_xyz(:,C(j,2));                         % 衛星座標回転
       
        tr1(j,1) = norm( tx - satxyz1 );                         %受信機1と衛星の間の距離
        tr2(j,1) = norm( tx - satxyz2 );                         %受信機2と衛星の間の距離
        H(j,1:3) = ( tx - satxyz1 )'./ tr1(j,1)-( tx - satxyz2 )'./ tr2(j,1);
    end
    y = rho -ion -trop - tr1 + tr2 + CC*dtsv + H(:,1:3)*tx;
%     H(:,4) = ones(satnum,1);
    tmp = inv(H'*inv(R)*H)*H'*inv(R)*y;
    x = tmp(1:3);                                           % x: 座標推定値
%     b = tmp(4);                                             % b: 受信機時計誤差推定値
    if norm(x - tx) < 5e-3                                  % 反復終了判定
        res = y - H*tmp;                                    % 残差の計算
        break;
    end
end


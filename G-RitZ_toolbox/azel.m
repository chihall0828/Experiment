function [ele, azi, ee]=azel(usrxyz, satxyz)

% [Syntax]
% [ele, azi, ee]=azel(usrxyz, satxyz)
%
% [Argin]
% usrxyz: [x; y; z] 受信機XYZ座標[m]
% satxyz: 衛星XYZ座標[m]
% 
% [Argout]
% ele: 衛星仰角[rad]
% azi: 衛星方位角[rad]
% ee: 受信機から衛星への視線ベクトルのXYZ軸に対する方向余弦
%
% [Description]
% 受信機から見た衛星の仰角，方位角および視線ベクトルの方向余弦を求めます．

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% azel.m                                                                        %
%                                                                               %
%-------------------------------------------------------------------------------%

satnum = size(satxyz, 2);                       % 衛星数を判別(satxyzの列数)
ele = zeros(satnum, 1);                         % 出力用変数を初期化
azi = zeros(satnum, 1);
ee = zeros(satnum, 3);

for i = 1 : satnum
    satenu = xyz2enu(satxyz(:,i), usrxyz(1:3)); % 衛星座標をENUに変換
    e = satenu(1);
    n = satenu(2);
    u = satenu(3);
    p = sqrt(e^2 + n^2);
    ele(i) = atan(u/p);                         % 仰角
    azi(i) = atan2(e,n);                        % 方位角
    
    rrs = satxyz(:,i) - usrxyz(1:3);
    rho = norm(rrs);
    ee(i,:) = (rrs / rho)';                     % 方向余弦
end
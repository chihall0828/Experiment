function posxyz = llh2xyz(posllh)

% [Syntax]
% posxyz = llh2xyz(posllh)
%
% [Argin]
% posllh   : [lat; lon; h] lat: 緯度[rad], lon: 経度[rad]，h: 楕円体高[m]
% 
% [Argout]
% posxyz: [x; y; z] XYZ座標[m]
%
% [Description]
% 測地座標posllhをECEF座標系（WGS-84座標系）の座標posxyzに変換します．

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% llh2xyz.m                                                                     %
%                                                                               %
%-------------------------------------------------------------------------------%

phi = posllh(1);
lam = posllh(2);
h   = posllh(3);

a = 6378137.0;          %WGS-84準拠楕円体長半径
f = 1/298.257223563;    %WGS-84準拠楕円扁平率
e2 = f * (2 - f);

sphi = sin(phi);
cphi = cos(phi);
slam = sin(lam);
clam = cos(lam);
N = a / sqrt(1-e2*sphi*sphi);
Nh = N+h;

posxyz(1,1) = Nh * cphi * clam;
posxyz(2,1) = Nh * cphi * slam;
posxyz(3,1) = (Nh-N*e2) * sphi;
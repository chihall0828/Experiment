function [enu, T] = xyz2enuT(posxyz, orgxyz)

% [Syntax]
% enu = xyz2enu(posxyz, orgxyz)
%
% [Argin]
% posxyz: [x; y; z] XYZ座標[m]
% orgxyz: [x; y; z] 原点とするXYZ座標[m]
% 
% [Argout]
% enu   : [e; n; u] orgxyzを原点とするposxyzのENU座標 [m]
%
% [Description]
% ECEF座標系（WGS-84座標系）の座標 posxyz を， orgxyz を原点とするENU座標に変換します．

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% xyz2enu.m                                                                     %
%                                                                               %
%-------------------------------------------------------------------------------%

if isempty(posxyz) || any(isnan(posxyz))
    enu = NaN(3,1);
    return;
end

orgllh = xyz2llh(orgxyz);
phi = orgllh(1);
lam = orgllh(2);

cosphi = cos(phi);
coslam = cos(lam);
sinphi = sin(phi);
sinlam = sin(lam);
T = [        -sinlam         coslam      0;
      -sinphi*coslam -sinphi*sinlam cosphi;
       cosphi*coslam  cosphi*sinlam sinphi];

enu = T*(posxyz-orgxyz);
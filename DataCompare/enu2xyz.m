function posxyz = enu2xyz(enu, orgxyz)

% [Syntax]
% posxyz = enu2xyz(enu, orgxyz)
%
% [Argin]
% enu   : [e; n; u] ENU座標[m]
% orgxyz: [x; y; z] ENU座標系の原点のXYZ座標[m]
% 
% [Argout]
% posxyz: [x; y; z] ECEF座標系でのXYZ座標[m]
%
% [Description]
% orgxyzを原点とするENU座標系の座標enuを，ECEF座標系（WGS-84）の座標posxyzに変換します．

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% enu2xyz.m                                                                     %
%                                                                               %
%-------------------------------------------------------------------------------%

orgllh = xyz2llh(orgxyz);
phi = orgllh(1);
lam = orgllh(2);

cosphi = cos(phi);
coslam = cos(lam);
sinphi = sin(phi);
sinlam = sin(lam);
Ti = [ -sinlam   -sinphi*coslam   cosphi*coslam;
        coslam   -sinphi*sinlam   cosphi*sinlam;
             0           cosphi          sinphi];

posxyz = Ti*enu + orgxyz;
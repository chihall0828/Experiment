function posllh = xyz2llh(posxyz, method)

% [Syntax]
% posllh = xyz2llh(posxyz)
% posllh = xyz2llh(posxyz, method)
%
% [Argin]
% posxyz: [x; y; z] XYZ座標[m]
% method: 変換アルゴリズム指定子(Bowring,Bowring2,Iteration,Heikkinen)
% 
% [Argout]
% posllh   : [lat; lon; h] lat: 緯度[rad], lon: 経度[rad]，h: 楕円体高[m]
%
% [Description]
% ECEF座標系（WGS-84座標系）の座標posxyzを測地座標（緯度，経度，楕円体高）に変換します．
% 変換アルゴリズムをmethodにより指定することができます．methodを省略した場合はBowringが
% 使用されます．

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% xyz2enu.m                                                                     %
%                                                                               %
%-------------------------------------------------------------------------------%

if isempty(posxyz) || any(isnan(posxyz))
    posllh = NaN(3,1);
    return;
end

if nargin == 1
    method = 'Bowring';
end
x = posxyz(1);
y = posxyz(2);
z = posxyz(3);
a = 6378137.0;
f = 1/298.257223563;                                                        %WGS-84楕円
% f = 1/298.257222101;                                                      %GRS80楕円
b = a*(1-f);
e2 = f*(2-f);
m2 = 1/(1-e2) - 1;
p = sqrt(x^2 + y^2);

switch method
    case 'Bowring'                                                          %Bowring(default)
        theta = atan(z*a/(p*b));
        phi = atan((z+m2*b*sin(theta)^3)/(p-e2*a*cos(theta)^3));
        N = a/sqrt(1-e2*sin(phi)^2);
        h = p/cos(phi)-N;
        posllh(1,1) = phi;
        posllh(2,1) = atan2(y,x);
        posllh(3,1) = h;
    case 'Iteration'                                                        %Iteration
        phi = atan(z/(p*(1-e2)));
        delta = 1e6;
        while(delta>1e-12)
            N = a/sqrt(1-e2*sin(phi)*sin(phi));
            h = p/cos(phi) - N;
            phi_old = phi;
            phi = atan(z/(p*(1-e2*N/(N+h))));
            delta = abs(phi-phi_old);
        end
        posllh(1,1) = phi;
        posllh(2,1) = atan2(y,x);
        posllh(3,1) = h;
    case 'Bowring2'                                                         %Bowring2
        tantheta = z*a/(p*b);
        delta = 1e6;
        while(delta>1e-12)
            theta = atan(tantheta);
            tanphi = (z+m2*b*sin(theta)^3)/(p-e2*a*cos(theta)^3);
            tantheta_old = tantheta;
            tantheta = b*tanphi/a;
            delta = abs(tantheta - tantheta_old);
        end
        phi = atan(tanphi);
        N = a/sqrt(1-e2*sin(phi)^2);
        h = p/cos(phi) -N;
        posllh(1,1) = phi;
        posllh(2,1) = atan2(y,x);
        posllh(3,1) = h;
    case 'Heikkinen'                                                        %Heikkinen
        x2 = x^2;
        y2 = y^2;
        z2 = z^2;
        a2 = a^2;
        b2 = b^2;
        r2 = x2+y2;
        r = sqrt(r2);
        E2 = a2-b2;
        F = 54*b2*z2;
        G = r2 + (1-e2)*z2 - e2*E2;
        c = (e2^2*F*r2) / G^3;
        s = (1+c+sqrt(c^2+2*c))^(1/3);
        P = F / (3*(s+1/s+1)^2 * G^2);
        Q = sqrt(1+2*e2^2*P);
        r0 = -(P*e2*r)/(1+Q) + sqrt(0.5*a2*(1+1/Q)-P*(1-e2)*z^2/(Q*(1+Q)) - 0.5*P*r^2);
        temp = (r-e2*r0)^2;
        U = sqrt(temp + z2);
        V = sqrt(temp + (1-e2)*z2);
        z0 = b2*z/(a*V);
        posllh(1,1) = atan((z+m2*z0)/r);
        posllh(2,1) = atan2(y,x);
        posllh(3,1) = U*(1-b^2/(a*V));
end
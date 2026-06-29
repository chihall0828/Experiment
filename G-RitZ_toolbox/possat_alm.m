function sat = possat_alm(time, Alm)

% [Syntax]
% sat = possat_alm(time, Alm)
%
% [Argin]
% time  : Žži\‘¢‘Ìj
% 
% [Argout]
% sat : ‰q¯À•W‚ªŠi”[‚³‚ê‚½\‘¢‘Ì”z—ñ
%
% [Description]
% ƒAƒ‹ƒ}ƒiƒbƒNƒpƒ‰ƒ[ƒ^Alm‚ð—p‚¢‚ÄCŽžtime‚Å‚Ì‰q¯À•W‚ðŒvŽZ‚µ‚Ü‚·D

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% possat_alm.m                                                                  %
%                                                                               %
%-------------------------------------------------------------------------------%

Mu         = 3.986005e14;                              % WGS-84 ‚Ì’nSd—Í’è” [m^3s^{-2}]
Earth_rate = 7.2921151467e-5;                          % WGS-84 Ì—p’n‹…‰ñ“]Šp‘¬“x [rad/s]
PI         = 3.1415926535898;                          % WGS-84 Ì—p‰~Žü—¦

t = time.sow;                                          % T•b‚ðt‚ÉƒZƒbƒg
ns = length(Alm);                                      % ‰q¯”‚ðŽæ“¾
sat.prn = [Alm.id];                                    % prnŠi”[

for i = 1 : ns
    a = Alm(i).sqrta * Alm(i).sqrta;                   % 2. ‹O“¹’·”¼Œa‚ðŒvŽZ
    n = sqrt(Mu/a^3);                                  % 3. •½‹Ï‰^“®‚ð‹‚ß‚é

    t_toa = t - Alm(i).toa;                            % t-(t_oe)‚ðŒvŽZ
    if ( t_toa > 302400)
        t_toa = t_toa - 604800;
    elseif (t_toa < -302400)
        t_toa = t_toa + 604800;
    end

    M = Alm(i).M0 + n*t_toa;                           % 4. •½‹Ï‹ß“_ŠpM‚ð‹‚ß‚é

    E = M;
    for j = 1 : 10                                     % 5. ƒPƒvƒ‰[•û’öŽ®‚ð‰ð‚­
        E_old = E;
        E = E - (M - E + Alm(i).e*sin(E)) / (Alm(i).e*cos(E) - 1);
        if abs(E - E_old) < 1e-14
            break;
        end
    end

    % 6. ^‹ß“_Šp‚ðŒvŽZ
    nu = atan2(sqrt(1-Alm(i).e*Alm(i).e)*sin(E), cos(E)-Alm(i).e);

    % 8. ˆÜ“xˆø”C‹O“¹”¼ŒaC‹O“¹ŒXŽÎŠp‚ð‹‚ß‚é
    Phi = nu + Alm(i).omega;                           % ˆÜ“xˆø”‚ðŒvŽZ
    r = a*(1-Alm(i).e*cos(E));                         % ‹O“¹”¼Œa‚ðŒvŽZ
    I = 0.3*PI + Alm(i).deltai;                        % ‹O“¹ŒXŽÎŠp‚ðŒvŽZ
    I = Alm(i).deltai;                                 % ‹O“¹ŒXŽÎŠp‚ðŒvŽZ

    % 9. ¸Œð“_Œo“x‚ð‹‚ß‚é
    Omegal = Alm(i).Omega0 + (Alm(i).Omegadot - Earth_rate)*t_toa - Earth_rate*Alm(i).toa;
    Omegal = rem(Omegal+2*PI,2*PI);

    % 10. ‹O–Ê“à‚Å‚Ì’¼ŒðÀ•W‚ðŒvŽZ
    xI = r*cos(Phi);
    yI = r*sin(Phi);

    % 11. WGS-84Œn‚Å‚ÌÀ•W‚ðŒvŽZ
    satxyz(1,1) = xI*cos(Omegal) - yI*cos(I)*sin(Omegal);
    satxyz(2,1) = xI*sin(Omegal) + yI*cos(I)*cos(Omegal);
    satxyz(3,1) = yI*sin(I);
    
    sat.pos(:,i) = satxyz;
end

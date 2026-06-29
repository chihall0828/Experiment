function [prn, rho, sat_xyz, sat_vel, dtsv] = sat_posG(time, prn_v, eph, rho_v, gtgd,num)

% [Syntax]
% [prn, rho, sat_xyz, sat_vel, dtsv] = sat_posG(time, prn, eph, rho, gtgd)
%
% [Argin]
% time:    ƒGƒ|ƒbƒNŽži\‘¢‘Ìj
% prn:     PRN”Ô†
% eph:    ƒGƒtƒFƒƒŠƒX‚ªŠi”[‚³‚ê‚½”z—ñ
% rho:    ‹[Ž—‹——£ŠÏ‘ªƒf[ƒ^
% gtgd:   ŒQ’x‰„•â³—ÊTGD‚ÌŒW”
% 
% [Argout]
% prn:     PRN”Ô†
% rho:     ‹[Ž—‹——£ŠÏ‘ªƒf[ƒ^
% sat_xyz: ‰q¯À•W
% sat_vel: ‰q¯‘¬“x
% dtsv:    ‰q¯ŽžŒvŒë·
%
% [Description]
% ŽžCPRN”Ô†C•ú‘——ïC‹[Ž—‹——£‚ðŽó‚¯Žæ‚èCprn‚ÅŽw’è‚³‚ê‚½‰q¯‚ÌÀ•WC‰q¯ŽžŒvŒë·‚ð‹‚ß‚Ä•Ô‚µ‚Ü‚·

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% sat_posG.m                                                                    %
%                                                                               %
%-------------------------------------------------------------------------------%

% ’è”(ƒOƒ[ƒoƒ‹•Ï”)
%--------------------------------------------
global  CC FF_G OMGE_G Mu_G PI message
F     = FF_G;
OMGE  = OMGE_G;
Mu    = Mu_G;

for N=1:num    
prnx = prn_v(:,N);
rhox = rho_v(:,N);
ephi = eph_search(time, prnx, eph);                                          % Å“K‚ÈƒGƒtƒFƒƒŠƒX‚Ì’Tõ
noeph = prnx(isnan(ephi));
if ~isempty(noeph)
    tmp = strcat('->No eph:', sprintf('%d,', noeph));                       % ƒGƒtƒFƒƒŠƒX‚ª–³‚¢‰q¯PRN‚ðŠi”[i•\Ž¦—pj
    message = strcat(message, tmp);
end
exclude = find( isnan(ephi) | isnan(rhox));                                  % ƒGƒtƒFƒƒŠƒX‚ª–³‚¢C‹[Ž—‹——£ƒf[ƒ^‚ª–³‚¢‰q¯‚ðœŠO‚·‚é
if ~isempty(exclude)
    prnx(exclude) = [];
    ephi(exclude) = [];
    rhox(exclude) = [];
end
prn{1,N}=prnx;
rho{1,N}=rhox;
eph = eph(:, ephi);                                                         % ‰q¯À•WŒvŽZ‚ÉŽg—p‚·‚é•ú‘——ï‚ð’Šo

satnum = length(rhox);                                                       % ‰q¯” (—˜—p‰Â”\‰q¯” _available)
tut = time.sow;                                                             % ŽžÝ’è (ƒGƒ|ƒbƒNŽžCŽóM‹@Žž)

sat_xyz{N,1} = NaN(3,satnum);                                                    % o—Í•Ï”‚ð‰Šú‰»
sat_vel{N,1} = NaN(3,satnum);
dtsv{1,N} = NaN(satnum,1);

% •ú‘——ï‚©‚ç‰q¯À•WC‘¬“x‚ð‹‚ß‚é
%--------------------------------------------
for i = 1 : satnum
%     eph_prn      = eph(1,i);
    eph_year     = eph(2,i);
    eph_month    = eph(3,i);
    eph_day      = eph(4,i);
    eph_hour     = eph(5,i);
    eph_min      = eph(6,i);
    eph_sec      = eph(7,i);
    eph_a0       = eph(8,i);
    eph_a1       = eph(9,i);
    eph_a2       = eph(10,i);
    % iode       = eph(11,i);
    eph_Crs      = eph(12,i);
    eph_Deln     = eph(13,i);
    eph_M0       = eph(14,i);
    eph_Cuc      = eph(15,i);
    eph_e        = eph(16,i);
    eph_Cus      = eph(17,i);
    eph_sqrta    = eph(18,i);
    eph_toe      = eph(19,i);
    eph_Cic      = eph(20,i);
    eph_Omega0   = eph(21,i);
    eph_Cis      = eph(22,i);
    eph_I0       = eph(23,i);
    eph_Crc      = eph(24,i);
    eph_omega    = eph(25,i);
    eph_Omegadot = eph(26,i);
    eph_Idot     = eph(27,i);
    % L2code     = eph(28,i);
    % week       = eph(29,i);
    % L2data     = eph(30,i);
    % accu       = eph(31,i);
    % health     = eph(32,i);
    eph_tgd      = eph(33,i);
%     eph_tgd2     = 0;
    % iodc       = eph(34,i);
    % ttm        = eph(35,i);
    % fit        = eph(36,i);
    % spare      = eph(37,i);
    % spare      = eph(38,i);
    
    
    Toc = set_time_struct([eph_year, eph_month, eph_day, eph_hour,...
                           eph_min, eph_sec]);                              % Žž\‘¢‘Ì‚Étoc‚ðƒZƒbƒg
    toc = Toc.sow;
    
    a = eph_sqrta * eph_sqrta;                                              %2. ‹O“¹’·”¼Œa
    n = sqrt(Mu/a^3) + eph_Deln;                                            %3. •½‹Ï‰^“®

    dtp = 0;                                                                %4. ‰q¯ŽžŒvŒë·‚ð‹‚ß‚é
    for k = 1 : 10
        dtp_old = dtp;                                                      %4-(a)
        tp = tut - (rhox(i) / CC) - dtp_old;                                 %4-(b) 

        t_toe = tp - eph_toe;                                               %tp-(t_oe)‚ðŒvŽZ
        if ( t_toe > 302400)
            t_toe = t_toe - 604800;
        elseif (t_toe < -302400)
            t_toe = t_toe + 604800;
        end
        
        M = eph_M0 + n*t_toe;                                               %4-(c) •½‹Ï‹ß“_Šp

        E = M;
        for j = 1 : 10                                                      %4-(d) —£S‹ß“_Šp
            E_old = E;                                                      %4-(d)-i
            E = E - (M - E + eph_e*sin(E)) ...                              %4-(d)-ii
                / (eph_e*cos(E) - 1);
            if abs(E - E_old) < 1e-14                                       %4-(d)-iii
                break;
            end
        end
        dtr = F * eph_e * eph_sqrta * sin(E);                               %4-(e) ‘Š‘Î˜_•â³’l
        t_toc = tp - toc;                                                   %t-(t_oc)‚ðŒvŽZ
        if ( t_toc > 302400)
            t_toc = t_toc - 604800;
        elseif (t_toc < -302400)
            t_toc = t_toc + 604800;
        end
        dtp = eph_a0 + eph_a1 * (t_toc) ...                                 %4-(f) ‰q¯ŽžŒvŒë·
              + eph_a2*(t_toc)*(t_toc) + dtr - gtgd*eph_tgd;
        if abs(dtp - dtp_old) < 1e-14                                       %4-(g)
            break;
        end
    end
    dtsv{1,N}(i) = dtp;                                                          % ‰q¯ŽžŒvŒë·‚ðŠi”[
    
    %5. ^‹ß“_Šp
    nu = atan2(sqrt(1-eph_e*eph_e)*sin(E), cos(E)-eph_e);

    %6. ˆÜ“xˆø”C‹O“¹”¼ŒaC‹O“¹ŒXŽÎŠp 
    Phit = eph_omega + nu;
    dPhi = eph_Cus*sin(2*Phit) + eph_Cuc*cos(2*Phit);
    dr   = eph_Crs*sin(2*Phit) + eph_Crc*cos(2*Phit);
    dI   = eph_Cis*sin(2*Phit) + eph_Cic*cos(2*Phit);

    %7. ˆÜ“xˆø”C‹O“¹”¼ŒaC‹O“¹ŒXŽÎŠp
    Phi = Phit + dPhi;
    r = a*(1-eph_e*cos(E)) + dr;
    I = eph_I0 + eph_Idot*t_toe + dI;

    %8. ¸Œð“_Œo“x
    Omegal = eph_Omega0 + (eph_Omegadot - OMGE)*t_toe - OMGE*eph_toe;
    Omegal = rem(Omegal+2*PI,2*PI);                                         % 2pi‚Ì®””{‚ðœ‹Ž

    %9. ‹O–Ê“à‚Å‚Ì’¼ŒðÀ•W
    xI = r*cos(Phi);
    yI = r*sin(Phi);

    %10. WGS-84Œn‚Å‚ÌÀ•W
    sat_xyz{N,1}(1,i) = xI*cos(Omegal) - yI*cos(I)*sin(Omegal);
    sat_xyz{N,1}(2,i) = xI*sin(Omegal) + yI*cos(I)*cos(Omegal);
    sat_xyz{N,1}(3,i) = yI*sin(I);

    %‰q¯‘¬“x‚ÌŒvŽZi‚±‚±‚©‚çj-------------------------------
    Mdot = n;
    Edot = Mdot/(1-eph_e*cos(E));
    nudot = Edot*sin(E)*(1+eph_e*cos(nu))/((1-eph_e*cos(E))*sin(nu));
    dPhidot = (2*nudot)*(eph_Cus*cos(2*Phit) - eph_Cuc*sin(2*Phit));
    drdot = (2*nudot)*(eph_Crs*cos(2*Phit) - eph_Crc*sin(2*Phit));
    dIdot = (2*nudot)*(eph_Cis*cos(2*Phit) - eph_Cic*sin(2*Phit));
    Phidot = nudot + dPhidot;
    rdot = a*Edot*eph_e*sin(E) + drdot;
    Omegaldot = eph_Omegadot-OMGE;
    Idot = eph_Idot + dIdot;
    xIdot = rdot*cos(Phi) - yI*Phidot;
    yIdot = rdot*sin(Phi) + xI*Phidot;
    sat_vel{N,1}(1,i) = ( xIdot-yI*cos(I)*Omegaldot )*cos(Omegal) ...
        - ( xI*Omegaldot+yIdot*cos(I)-yI*sin(I)*Idot )*sin(Omegal);
    sat_vel{N,1}(2,i) = ( xIdot-yI*cos(I)*Omegaldot )*sin(Omegal) ...
        + ( xI*Omegaldot+yIdot*cos(I)-yI*sin(I)*Idot )*cos(Omegal);
    sat_vel{N,1}(3,i) = yIdot*sin(I) + yI*cos(I)*Idot;
    %i‚±‚±‚Ü‚Åj---------------------------------------------
end
end

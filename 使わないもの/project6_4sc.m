clear
Mu         = 3.986005e14;                       % ’nSd—Í’è” [m^3s^{-2}](WGS-84)
OMGE       = 7.2921151467e-5;                   % ’n‹…Ž©“]Šp‘¬“x [rad/s](WGS-84)
CC         = 299792458;                         % Œõ‘¬ [m/s](WGS-84)
PI         = 3.1415926535898;                   % ‰~Žü—¦(IS-GPS-200)(WGS-84)
FF         = -4.442807633e-10;                  % ‘Š‘Î˜_‚ÉŠÖ‚·‚éŒë·•â³ŒW”(IS-GPS-200)

time = set_time_struct([2018 04 22 00 00 00]);  
tut = time.sow;

rho = [21500616.984;    % PRN 10
       21459263.242;    % PRN 12
       22679901.836;    % PRN 14
       23732702.031;    % PRN 24
       20225344.398];   % PRN 25 

eph = [
    10                   12                   14                   24                   25                ;  % 1  prn
    2018                 2018                 2018                 2018                 2018              ;  % 2  year(toc)
    4                    4                    4                    4                    4                 ;  % 3  month(toc)
    22                   22                   22                   21                   22                ;  % 4  day(toc)
    0                    0                    0                    23                   0                 ;  % 5  hour(toc)
    0                    0                    0                    59                   0                 ;  % 6  minute(toc)
    0                    0                    0                    44                   0                 ;  % 7  second(toc)
    1.805094070733E-04   3.382079303265E-04  -9.635090827942E-05  -4.880735650659E-05  -5.733254365623E-04;  % 8  a0
    2.501110429876E-12  -2.273736754432E-12  -3.410605131648E-13  -4.547473508865E-13  -6.025402399246E-12;  % 9  a1
    0                    0                    0                    0                    0                 ;  % 10 a2
    NaN                  NaN                  NaN                  NaN                  NaN               ;  % 11 ƒ_ƒ~[
   -1.056250000000E+01   8.171875000000E+01   3.000000000000E+00   3.640625000000E+01   6.893750000000E+01;  % 12 Crs
    4.546617956316E-09   4.046239970707E-09   4.517331022112E-09   4.823058042584E-09   4.377325190307E-09;  % 13 Deln
   -5.382612299750E-01   2.846455517155E-01  -2.896733818625E+00   1.812460978149E+00  -1.770509669292E-01;  % 14 M0
   -7.338821887970E-07   4.068017005920E-06   1.732259988785E-07   1.871958374977E-06   3.704801201820E-06;  % 15 Cuc
    3.458480234258E-03   7.180928951129E-03   9.656378766522E-03   6.908266223036E-03   7.455781102180E-03;  % 16 e
    8.746981620789E-06   6.500631570816E-06   7.521361112595E-06   9.456649422646E-06   6.467103958130E-06;  % 17 Cus
    5.153665075302E+03   5.153609823227E+03   5.153749963760E+03   5.153653789520E+03   5.153657258987E+03;  % 18 sqrta
    0                    0                    0                    604784               0                 ;  % 19 toe
    6.332993507385E-08  -3.725290298462E-08   8.940696716309E-08  -1.285225152969E-07   7.450580596924E-09;  % 20 Cic
   -1.080623070528E+00   2.126566595669E+00   4.622977662719E-02   1.095651407056E+00   2.067231008492E+00;  % 21 Omega0
   -5.587935447693E-09   5.774199962616E-08  -8.009374141693E-08   2.235174179077E-08   6.332993507385E-08;  % 22 Cis
    9.607842359256E-01   9.867675540294E-01   9.614975884282E-01   9.420185533225E-01   9.744083993124E-01;  % 23 I0
    2.122500000000E+02   2.714062500000E+02   2.340312500000E+02   1.853125000000E+02   2.665312500000E+02;  % 24 Crc
   -2.755967534207E+00   9.623982646650E-01  -1.957621123852E+00   5.465971990530E-01   8.459167348903E-01;  % 25 omega
   -8.021405552310E-09  -8.076765001110E-09  -7.853898574972E-09  -8.228199880409E-09  -8.194627053395E-09;  % 26 Omegad
    1.428630936784E-10   1.785788670980E-10  -1.507205638307E-10  -3.353711124101E-10   1.746501320219E-10;  % 27 Idot
    NaN                  NaN                  NaN                  NaN                  NaN               ;  % 28 ƒ_ƒ~[
    NaN                  NaN                  NaN                  NaN                  NaN               ;  % 29 ƒ_ƒ~[
    NaN                  NaN                  NaN                  NaN                  NaN               ;  % 30 ƒ_ƒ~[
    NaN                  NaN                  NaN                  NaN                  NaN               ;  % 31 ƒ_ƒ~[
    NaN                  NaN                  NaN                  NaN                  NaN               ;  % 32 ƒ_ƒ~[
    1.862645149231E-09  -1.257285475731E-08  -9.778887033463E-09   2.793967723846E-09   6.053596735001E-09;  % 33 TGD
];


for i = 1 : 5                                                   % ‰q¯–ˆ,5‰q¯•ª‚­‚è•Ô‚µ  
    eph_year     = eph(2,i);
    eph_month    = eph(3,i);
    eph_day      = eph(4,i);
    eph_hour     = eph(5,i);
    eph_min      = eph(6,i);
    eph_sec      = eph(7,i);
    eph_a0       = eph(8,i);
    eph_a1       = eph(9,i);
    eph_a2       = eph(10,i);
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
    eph_tgd      = eph(33,i);

    Toc = set_time_struct([eph_year, eph_month, eph_day, eph_hour,...
                           eph_min, eph_sec]);                  % Žž\‘¢‘Ì‚Étoc‚ðƒZƒbƒg
    eph_toc = Toc.sow;

    a = eph_sqrta * eph_sqrta;                                  % 2. ‹O“¹’·”¼Œa
    n = sqrt(Mu/a^3) + eph_Deln;                                % 3. •½‹Ï‰^“®

    dtp = 0;                                                    % 4. ‰q¯ŽžŒvŒë·‚ð‹‚ß‚é
    for k = 1 : 10
        dtp_old = dtp;                                          % 4-(a)
        tp = tut - (rho(i) / CC) - dtp_old;                     % 4-(b) 

        t_toe = tp - eph_toe;                                   % tp-(t_oe)‚ðŒvŽZ
        if ( t_toe > 302400)
            t_toe = t_toe - 604800;
        elseif (t_toe < -302400)
            t_toe = t_toe + 604800;
        end
        
        M = eph_M0 + n*t_toe;                                   % 4-(c) •½‹Ï‹ß“_Šp

        E = M;
        for j = 1 : 10                                          % 4-(d) —£S‹ß“_Šp
            E_old = E;                                          % 4-(d)-i
            E = E - (M - E + eph_e*sin(E)) ...                  % 4-(d)-ii
                / (eph_e*cos(E) - 1);
            if abs(E - E_old) < 1e-14                           % 4-(d)-iii
                break;
            end
        end
        dtr = FF*eph_e*eph_sqrta*sin(E);                        % 4-(e) ‘Š‘Î˜_•â³’l
        t_toc = tp - eph_toc;                                   % t-(t_oc)‚ðŒvŽZ
        if ( t_toc > 302400)
            t_toc = t_toc - 604800;
        elseif (t_toc < -302400)
            t_toc = t_toc + 604800;
        end
        dtp = eph_a0 + eph_a1*(t_toc) ...                       % 4-(f) ‰q¯ŽžŒvŒë·
              + eph_a2*(t_toc)*(t_toc) + dtr - eph_tgd;
        if abs(dtp - dtp_old) < 1e-14                           % 4-(g)
            break;
        end
    end
    dtsv(i,1) = dtp;                                            % ‰q¯ŽžŒvŒë·‚ðŠi”[
    
    %5. ^‹ß“_Šp
    nu = atan2(sqrt(1-eph_e*eph_e)*sin(E), cos(E)-eph_e);

    %6. ˆÜ“xˆø”C‹O“¹”¼ŒaC‹O“¹ŒXŽÎŠp 
    Phit = eph_omega + nu;
    dPhi = eph_Cus*sin(2*Phit) + eph_Cuc*cos(2*Phit);
    dr   = eph_Crs*sin(2*Phit) + eph_Crc*cos(2*Phit);
    dI   = eph_Cis*sin(2*Phit) + eph_Cic*cos(2*Phit);

    %7. ˆÜ“xˆø”C‹O“¹”¼ŒaC‹O“¹ŒXŽÎŠp
    Phi = Phit + eph_Cus*sin(2*Phit) + eph_Cuc*cos(2*Phit);
    r = a*(1-eph_e*cos(E)) + dr;
    I = eph_I0 + eph_Idot*t_toe + dI;

    %8. ¸Œð“_Œo“x
    Omegal = eph_Omega0 + (eph_Omegadot - OMGE)*t_toe ...
             - OMGE*eph_toe;
    Omegal = rem(Omegal+2*PI,2*PI);                             % 2pi‚Ì®””{‚ðœ‹Ž

    %9. ‹O–Ê“à‚Å‚Ì’¼ŒðÀ•W
    xI = r*cos(Phi);
    yI = r*sin(Phi);

    %10. WGS-84Œn‚Å‚ÌÀ•W
    sat_xyz(1,1) = xI*cos(Omegal) - yI*cos(I)*sin(Omegal);
    sat_xyz(2,1) = xI*sin(Omegal) + yI*cos(I)*cos(Omegal);
    sat_xyz(3,1) = yI*sin(I);
    
    s(:,i) = sat_xyz;                                           % ‰q¯À•W‚ðŠi”[
end

x = [0; 0; 0];                                                  % 11.‰Šú’lƒZƒbƒg
b = 0;

for i = 1: 10
    tx = x;                                                     % 12.
    H = zeros(5,3);
    tr = zeros(5,1);
    for j = 1 : 5                                               % ‰q¯–ˆ,5‰q¯•ª‚­‚è•Ô‚µ 
        tau = rho(j)/CC - b/CC + dtsv(j,1);                     % 13. “`”ÀŽžŠÔ
%         tau = 0;                                                %13. “`”ÀŽžŠÔ
        fprintf(" %.12E", tau);
        omegatup = OMGE * tau;                                  % 14. ‰q¯À•W‰ñ“]
        Rz = [ cos(omegatup) sin(omegatup) 0; ...               
              -sin(omegatup) cos(omegatup) 0; ...
                          0            0 1];                               
        satxyz = Rz * [s(:,j)];                                 
        tr(j,1) = norm( tx - satxyz );
        H(j,:) = ( tx - satxyz )'./ tr(j,1);
    end
    fprintf("\n");
    y = rho - tr + CC*dtsv + H*tx;                              % üŒ`‰»Œã‚ÌŠÏ‘ªƒxƒNƒgƒ‹ì¬
    H = [H ones(5,1)];
    tmp = inv(H'*H)*H'*y;                                       % Å¬2æ„’è’l
    x = tmp(1:3);                                               % À•W„’è’l‚ðŠi”[
    b = tmp(4);                                                 % ŽóM‹@ŽžŒvŒë·„’è’l‚ðŠi”[
    if norm(x-tx) < 5e-3
%         break;
    end
end

orgxyz = [-3748111.7048; 3635877.3894; 3650437.2133];           % “úX‚ÌÀ•W’l‚ðƒZƒbƒg
err_XYZ = x - orgxyz                                            % XYZŒë·
d_XYZ = norm(err_XYZ)                                           % 3ŽŸŒ³Œë·i‹——£j
err_ENU = xyz2enu(x, orgxyz)                                    % ENUŒë·
d_EN = norm(err_ENU(1:2))                                       % …•½•ûŒü‚ÌŒë·i‹——£j

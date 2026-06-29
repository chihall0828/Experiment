%-------------------------------------------------------------------------------%
% G-Ritz Ver. 0.1                                                               %
%                                                                               %
% set_global_const.m (script)                                                   %
%                                                                               %
%-------------------------------------------------------------------------------%
%
% ï®óùíËêîÇªÇÃëºÇÉOÉçÅ[ÉoÉãïœêîÇ≈íËã`

global CC; CC = 299792458;                                     % åıë¨[m/s]
global PI; PI = 3.1415926535898;                               % pi

global f1G;     f1G    = 1575420000;                           % GPS L1é¸îgêî[Hz]
global lam1G;   lam1G  = 299792458/1575420000;                 % GPS L1îgí∑[m]
global f2G;     f2G    = 1227600000;                           % GPS L2é¸îgêî[Hz]
global lam2G;   lam2G  = 299792458/1227600000;                 % GPS L2îgí∑[m]
global f5G;     f5G    = 1176450000;                           % GPS L5é¸îgêî[Hz]
global lam5G;   lam5G  = 299792458/1176450000;                 % GPS L5îgí∑[m]

global f1J;     f1J    = 1575420000;
global lam1J;   lam1J  = 299792458/1575420000;
global f2J;     f2J    = 1227600000;
global lam2J;   lam2J  = 299792458/1227600000;
global f5J;     f5J    = 1176450000;
global lam5J;   lam5J  = 299792458/1176450000;
global f6J;     f6J    = 1278750000;
global lam6J;   lam6J  = 299792458/1278750000;

global f1E;     f1E    = 1575420000;
global lam1E;   lam1E  = 299792458/1575420000;
global f5Ea;    f5Ea   = 1176450000;
global lam5Ea;  lam5Ea = 299792458/1176450000;
global f5Eb;    f5Eb   = 1207140000;
global lam5Eb;  lam5Eb = 299792458/1207140000;
global f5E;     f5E    = 1191795000;
global lam5E;   lam5E  = 299792458/1191795000;
global f6E;     f6E    = 1278750000;
global lam6E;   lam6E  = 299792458/1278750000;



global OMGE_G;  OMGE_G = 7.2921151467e-5;                      % ínãÖé©ì]äpë¨ìx [rad/s](WGS-84)
global OMGE_R;  OMGE_R = 7.292115e-5;
global OMGE_E;  OMGE_E = 7.2921151467e-5;
global OMGE_J;  OMGE_J = 7.2921151467e-5;
global OMGE_C;  OMGE_C = 7.292115e-5;

global Mu_G;    Mu_G   = 3.986005e14;                          % ínêSèdóÕíËêî [m^3s^{-2}](WGS-84)
global Mu_R;    Mu_R   = 3.9860044e14;
global Mu_E;    Mu_E   = 3.986004418e14;
global Mu_J;    Mu_J   = 3.986005e14;
global Mu_C;    Mu_C   = 3.986004418e14;

global FF_G;    FF_G   = -4.442807633e-10;                     % ëäëŒò_Ç…ä÷Ç∑ÇÈåÎç∑ï‚ê≥åWêî(IS-GPS-200)
global FF_E;    FF_E   = -4.4428073090e-10;
global FF_J;    FF_J   = -4.442807633e-10;
global FF_C;    FF_C   = -4.442807309043978e-10;

global DEG2RAD
       DEG2RAD = pi / 180;
       
global RAD2DEG
       RAD2DEG = 180 / pi;


global message       
       message = '';


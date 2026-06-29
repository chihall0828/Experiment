%-----------------------------------------------------------------------------------------
% "初期設定"
% マルチ
%-----------------------------------------------------------------------------------------

%衛星間一重差計算-----------------------------------------------------------------------------------------

est_prm.orgxyz = [];

est_prm.gps = 1;                                        % GPSを測位に使用[0:OFF 1:ON]
% est_prm.glo = 0;                                        % GLONASSを測位に使用[0:OFF 1:ON]
% est_prm.gal = 0;                                        % GALILEOを測位に使用[0:OFF 1:ON]
est_prm.qzs = 0;                                        % QZSSを測位に使用[0:OFF 1:ON]
% est_prm.bds = 0;                                        % BEIDOUを測位に使用[0:OFF 1:ON]
% est_prm.irn = 0;                                        % IRNSSを測位に使用[0:OFF 1:ON]
% est_prm.sbs = 0;                                        % SBASを測位に使用[0:OFF 1:ON]

est_prm.c1g=1;
est_prm.c2g=1;
est_prm.l1g=1;
est_prm.l2g=1;
est_prm.d1g=0;  
est_prm.d2g=0;
est_prm.name.GL1code=['C1C'];
est_prm.name.GL2code=['C2W'];
est_prm.name.GL1phase=['L1C'];
est_prm.name.GL2phase=['L2W'];
est_prm.name.GL1doppler=['D1C'];
est_prm.name.GL2doppler=['D2W'];
 
est_prm.c1j=0;
est_prm.c2j=0;
est_prm.l1j=0;
est_prm.l2j=0;
est_prm.d1j=0; 
est_prm.d2j=0;
est_prm.name.c1jname = ['C1C'];               % QZSS L1 C/A コード擬似距離として用いるobservationcode
est_prm.name.c2jname = ['C2L'];                    % QZSS L2 C/A コード擬似距離として用いるobservationcode
est_prm.name.l1jname = ['L1C'];                    % QZSS L1 搬送波として用いるobservationcode
est_prm.name.l2jname = ['L2L'];                    % QZSS L2 搬送波として用いるobservationcode
est_prm.name.d1jname = ['D1C'];                    % QZSS L1 dopplerとして用いるobservationcode
est_prm.name.d2jname = ['D2L'];                    % QZSS L2 dopplerとして用いるobservationcode

%搬送波のみにする
% est_prm.caronly=0;
% est_prm.file.rovobs = './Data/20231010/rover/SEPT2830.23O';          % 観測データファイル
% est_prm.file.rovnav = {'./Data/20231010/rover/SEPT2830.23P'};        % 航法データファイル

%-----------------------カワナミ----------------------------------------------

est_prm.file.rovobs = 'D:\2025\strawberry_experiment\ROVER\20251023_r_s120d1m34\SEPT2960.25O';          % 観測データファイル
est_prm.file.rovnav = {'D:\2025\strawberry_experiment\ROVER\20251023_r_s120d1m34\SEPT2961.25P'};        % 航法データファイル

%-----------------------------------------------------------------------------

% est_prm.stime  = '2023/10/10/11/07/18';                         % 開始時刻
% est_prm.etime  = '2023/10/10/11/07/58';                         % 終了時刻 

%-----------------------カワナミ----------------------------------------------

est_prm.stime  = '2025/10/23/11/02/00';                         % 開始時刻
est_prm.etime  = '2025/10/23/11/02/30';                         % 終了時刻 
%20250123

%-----------------------------------------------------------------------------



est_prm.reject.G = [];                                          % 除外対象の衛星
est_prm.mask = 15;                                               % 仰角マスク
est_prm.trop = 0;                                               % 対流圏計算(ON:1 OFF:0)
t_mode = 4;                                                     % 対流圏


%提案手法計算-----------------------------------------------------------------------------------------------------------


%基準衛星
% % % %-------------二重差をとって座標を求める(基準衛星が一定であることを前提とする．)---------------------------------------

%-----KF初期値設定-----
xf = zeros(3,1);     %xyz座標とxyz速度
m=1; %取りうる最大の値（基線は最大何m？）
%もしくは基線の2倍（2σ）を考えても良いかも．
mx_p=m^2;   %基線ベクトルの共分散
Pp = mx_p*eye(3);
persec=0.033;
xf(1:3,1) = persec*ones(3,1);

xp = xf;  

%-----mode設定（interval=1[s]）---------
interval = 1;   %interval=0 :受信機間一重差　 interval＞0 :エポック間一重差
% 
% bias=[0;0;0];
% bias=[-0.0041708139; 0.0050467448; 0.0078531870];%1
% bias=[-0.0041077991; 0.0048414456; 0.0078484331];%2
% bias=[-0.0040335987; 0.0048177084; 0.0078283241];%3
% bias=[-0.0041428783; 0.0048505332; 0.0078381690];%4
% bias=[-0.0042147327; 0.0048621752; 0.0078496745];%6

% bias=[-0.0002343176; 0.0008724996; 0.0061821003];%1GPSOnly
% bias=[0.0015393232; -0.0006397628; 0.0048023187];%2GPSOnly
% bias=[0.0010466575; -0.0002968958; 0.0053241300];%4GPSOnly
% bias=[0.0010210264; -0.0003130663; 0.0053698773];%6GPSOnly

%-----------------------カワナミ----------------------------------------------

bias=[ -0.0058430600; 0.0039382135; 0.0063701788 ]; %20251023

%-----------------------------------------------------------------------------
%実験状況保存
Exp_condtn.persec=persec;
Exp_condtn.meter=m;
Exp_condtn.bias=bias;

biasmode=0;%(0:biasを引いていく，1:biasを推定する)
slip_mode=0;%0:OFF,1;:サイクルスリップ検出後，対象となる搬送波の要素排除 組み合わせしにくくなるから没
satcomb_mode=0;%衛星の組み合わせを揃える(テスト段階のため今は0にする)

%観測雑音，実験的に決定
R_code1=3;
R_code2=3;
R_carrier=0.001;

%システム雑音
Q=0.001;




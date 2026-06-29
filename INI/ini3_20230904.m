%-----------------------------------------------------------------------------------------
% "初期設定"
% マルチ
%-----------------------------------------------------------------------------------------

%衛星間一重差計算-----------------------------------------------------------------------------------------

est_prm.orgxyz = [];

est_prm.gps = 1;                                        % GPSを測位に使用[0:OFF 1:ON]
% est_prm.glo = 0;                                        % GLONASSを測位に使用[0:OFF 1:ON]
% est_prm.gal = 0;                                        % GALILEOを測位に使用[0:OFF 1:ON]
est_prm.qzs = 1;                                        % QZSSを測位に使用[0:OFF 1:ON]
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
 
est_prm.c1j=1;
est_prm.c2j=1;
est_prm.l1j=1;
est_prm.l2j=1;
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
est_prm.file.rovobs = './Data/20230904/SEPT2470.23O';          % 観測データファイル
est_prm.file.rovnav = {'./Data/20230904/SEPT2471.23P'};        % 航法データファイル

est_prm.stime  = '2023/09/04/07/20/18';                         % 開始時刻
est_prm.etime  = '2023/09/04/07/21/24';                         % 終了時刻 

est_prm.reject.G = [18 24 303 304];                                          % 除外対象の衛星
est_prm.mask = 15;                                               % 仰角マスク
est_prm.trop = 0;                                               % 対流圏計算(ON:1 OFF:0)
t_mode = 4;                                                     % 対流圏


%提案手法計算-----------------------------------------------------------------------------------------------------------


%基準衛星
% % % %-------------二重差をとって座標を求める(基準衛星が一定であることを前提とする．)---------------------------------------

%-----KF初期値設定-----
xf = zeros(3,1);     %xyz座標とxyz速度
m=1;
mx_p=m^2;   %基線ベクトルの共分散
Pp = mx_p*eye(3);

xf(1:3,1) = 0.0149*ones(3,1);

xp = xf;  

%-----mode設定（interval=1[s]）---------
interval = 1;   %interval=0 :受信機間一重差　 interval＞0 :エポック間一重差
% 
% bias=[0;0;0];
% bias=[0.0040167244; -0.0026740010; -0.0030520520];
% bias=[0.0051265900; -0.0041892995; -0.0043197702];

% bias=[-0.0026250364; 0.0033201603; 0.0039763261];
% bias=[-0.0026039316; 0.0032586941; 0.0039737682];

bias=[-0.0040114344; 0.0028786882; 0.0056662944];


biasmode=0;%(0:biasを引いていく，1:biasを推定する)
slip_mode=0;%0:OFF,1;:サイクルスリップ検出後，対象となる搬送波の要素排除 組み合わせしにくくなるから没
satcomb_mode=0;%衛星の組み合わせを揃える(テスト段階のため今は0にする)

%観測雑音
R_code1=3;
R_code2=3;
R_carrier=0.001;

%システム雑音
Q=0.001;




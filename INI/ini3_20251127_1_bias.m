%-----------------------------------------------------------------------------------------
% "初期設定"
% マルチ
%-----------------------------------------------------------------------------------------

%%%%%【プログラムを回す際，変更する箇所】%%%%%

% Oファイル，Nファイル，停止開始時刻，停止終了時刻

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

%衛星間一重差計算-----------------------------------------------------------------------------------------

est_prm.orgxyz = [];

est_prm.gps = 1;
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
est_prm.file.rovobs = 'D:\2025\strawberry_experiment\ROVER\20251127_r_s120d1m20(block)\SEPT3310.25O';          % 観測データファイル
est_prm.file.rovnav = {'D:\2025\strawberry_experiment\ROVER\20251127_r_s120d1m20(block)\SEPT3311.25P'};        % 航法データファイル

% est_prm.stime  = '2023/10/10/10/59/00';                         % 開始時刻
% est_prm.stime  = '2023/10/10/11/01/00';                         % 開始時刻
% est_prm.stime  = '2023/10/10/11/02/00';                         % 開始時刻
% est_prm.stime  = '2023/10/10/11/03/00';                         % 開始時刻
% est_prm.stime  = '2023/10/10/11/04/00';                         % 開始時刻
% est_prm.etime  = '2023/10/10/11/05/00';                         % 終了時刻 

%-----------------------カワナミ----------------------------------------------

est_prm.stime  = '2025/11/27/02/05/25';                         % 開始時刻
est_prm.etime  = '2025/11/27/02/07/25';                         % 終了時刻 
%20251127⓷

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
Pp = blkdiag(0.01*eye(3));        %xyz座標
% Pp = blkdiag(6.25*eye(3));        %xyz座標
% xf(1:3,1) = 0.02*ones(3,1);

xp = xf;  

%-----mode設定（interval=1[s]）---------
interval = 1;   %interval=0 :受信機間一重差　 interval＞0 :エポック間一重差

bias=[0; 0; 0];
% bias=[-0.0041077991; 0.0048414456; 0.0078484331];%2

% bias=[0.0015393232; -0.0006397628; 0.0048023187];%2GPSOnly
% bias=[ 0.0023960144; -0.0004993279; 0.0033952836 ];

biasmode=1;%(0:biasを引いて測位演算，1:biasを推定する)
slip_mode=0;%0:OFF,1;:サイクルスリップ検出後，対象となる搬送波の要素排除 組み合わせしにくくなるから没
satcomb_mode=1;%衛星の組み合わせを揃える

%観測雑音
R_code1=3;
R_code2=3;
R_carrier=0.001;

%システム雑音（受信機は非常にゆっくり動くため状態モデル等速で加速度0にする．代わりにシステム雑音で操作する）
Q=0.001;




%-----------------------------------------------------------------------------------------
% "初期設定"
% マルチ
%-----------------------------------------------------------------------------------------

%衛星間一重差計算-----------------------------------------------------------------------------------------

est_prm.orgxyz = [];

est_prm.gps = 1;
% est_prm.glo = 0;                                                         % GLONASSを測位に使用[0:OFF 1:ON]
% est_prm.gal = 0;                                                         % GALILEOを測位に使用[0:OFF 1:ON]
est_prm.qzs = 1;                                                           % QZSSを測位に使用[0:OFF 1:ON]
% est_prm.bds = 0;                                                         % BEIDOUを測位に使用[0:OFF 1:ON]
% est_prm.irn = 0;                                                         % IRNSSを測位に使用[0:OFF 1:ON]
% est_prm.sbs = 0;                                                         % SBASを測位に使用[0:OFF 1:ON]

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
est_prm.name.c1jname = ['C1C'];                                            % QZSS L1 C/A コード擬似距離として用いるobservationcode
est_prm.name.c2jname = ['C2L'];                                            % QZSS L2 C/A コード擬似距離として用いるobservationcode
est_prm.name.l1jname = ['L1C'];                                            % QZSS L1 搬送波として用いるobservationcode
est_prm.name.l2jname = ['L2L'];                                            % QZSS L2 搬送波として用いるobservationcode
est_prm.name.d1jname = ['D1C'];                                            % QZSS L1 dopplerとして用いるobservationcode
est_prm.name.d2jname = ['D2L'];                                            % QZSS L2 dopplerとして用いるobservationcode

%搬送波のみにする
% est_prm.caronly=0;
est_prm.file.rovobs = './Data/20260520/rSEPT1400.26O';                     % 観測データファイル
est_prm.file.rovnav = {'./Data/20260520/rSEPT1400.26N'};                   % 航法データファイル

est_prm.stime  = '2026/05/20/09/17/44';                                    % 開始時刻
est_prm.etime  = '2026/05/20/09/19/44';                                    % 終了時刻

% ===== 基準座標設定 =====
est_prm.coord.refpos = [-3761115.8502; 3636659.8154; 3636354.7704];
est_prm.coord.rovpos   = [-3761267.4928 3636878.2829 3635931.4700];

% ===== KF結果保存設定 =====
est_prm.save.kf_enable   = 0;
est_prm.save.kf_outdir   = './Data/20260520';                              %ENUデータを保存するディレクトリ設定
est_prm.save.condition   = 'uniform_az60_120_ele85_seed1';
est_prm.save.bias_enable = 1;
est_prm.save.bias_filename = '20260520Bias_uniform_az60_120_ele85_seed1';

% ===== 擬似遮蔽設定 =====
est_prm.block.enable  = 1;
est_prm.block.az_min  = 60;   % [deg]                                     %方位角の下限
est_prm.block.az_max  = 120;   % [deg]                                     %方位角の上限
est_prm.block.ele_max = 85;    % [deg]                                     %仰角のしきい値
est_prm.block.mode = 'uniform';
est_prm.block.uniform.match_sector_count = 1;
est_prm.block.uniform.min_keep = 3;
est_prm.block.uniform.seed = 1;
est_prm.block.uniform.protect_reference = 1;

est_prm.reject.G = [];                                                     % 除外対象の衛星
est_prm.mask = 15;                                                         % 仰角マスク
est_prm.trop = 0;                                                          % 対流圏計算(ON:1 OFF:0)
t_mode = 4;                                                                % 対流圏


%提案手法計算-----------------------------------------------------------------------------------------------------------


%基準衛星
% % % %-------------二重差をとって座標を求める(基準衛星が一定であることを前提とする．)---------------------------------------

%-----KF初期値設定-----
xf = zeros(3,1);                                                           %xyz座標とxyz速度
Pp = blkdiag(0.01*eye(3));                                                 %xyz座標

xp = xf;  

%-----mode設定（interval=1[s]）---------
interval = 1;                                                              %interval=0 :受信機間一重差　 interval＞0 :エポック間一重差

bias=[0; 0; 0];

% bias=[0.0095196722; -0.0146898652; -0.0059165151];%GPSOnly2

biasmode=1;                                                                %(0:biasを引いて測位演算，1:biasを推定する)
slip_mode=0;                                                               %0:OFF,1;:サイクルスリップ検出後，対象となる搬送波の要素排除 組み合わせしにくくなるから没
satcomb_mode=1;                                                            %衛星の組み合わせを揃える

%観測雑音
R_code1=0.75;
R_code2=0.75;
R_carrier=0.00025;
est_prm.R.diff_diag_coeff=4;
est_prm.R.diff_offdiag_coeff=2;

%システム雑音（受信機は非常にゆっくり動くため状態モデル等速で加速度0にする．代わりにシステム雑音で操作する）
Q=0.001;




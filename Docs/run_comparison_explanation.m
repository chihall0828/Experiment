%% run_comparisonを動かすと何が起きるか
% このLive Scriptは，`run_20260525_2_comparison.m` のような
% `run_comparison` 系のスクリプトを動かしたときに，何が順番に動き，
% どんなデータが作られるのかを説明するための資料です。
%
% たとえるなら，`run_comparison` は「実験の自動調理ボタン」です。
%
% * `experiment_*.m` はレシピカードです。
% * `Main_mix.m` は調理ロボットです。
% * `INI` は材料の置き場所メモです。
% * `DataCompare_all.m` は味見係です。
% * CSVは完成した料理の記録ノートです。
%
% ボタンを押すと，レシピカードを見て，普通の空の状態と，建物で空が
% かくれたような状態を順番に計算し，最後に相対測位と比べた表や図を
% 作ります。

drawMainFlowchart();

%% まず何を実行するのか
% 例として，MATLABで次を実行します。
%
%   run_20260525_2_comparison
%
% このファイルの中身はとても短く，実際には次を呼んでいます。
%
%   run_positioning_experiment(experiment_20260525_2());
%
% つまり，`experiment_20260525_2()` で設定を作り，
% `run_positioning_experiment` がその設定を使って全部を回します。

drawEntryPointFlowchart();

%% 小学生向けのたとえ
% イメージは，運動会の徒競走をビデオ判定する係です。
%
% * まず，スタート前に止まっている時間を見ます。
%   ここで「このカメラは少し右にずれて見えるな」というクセを調べます。
%   これがバイアス推定です。
% * 次に，走っている時間を見ます。
%   ここで単独測位，KF補正なし，KF補正ありを計算します。
% * さらに，空の一部を手でかくしたような条件も試します。
%   これは建物で衛星が見えない状況をまねしています。
% * 最後に，ほぼ正しいものとして扱う相対測位と比べて，
%   どの方法がどれくらい近いかを表にします。

drawKitchenAnalogy();

%% 設定データ spec と config
% `experiment_20260525_2.m` では，まず `spec` という小さな設定メモを作ります。
% ここに書くのは，日付ID，バイアス区間，測位区間，遮蔽条件などです。
%
% そのあと `make_positioning_config(spec)` が，実行に必要な大きな設定
% `config` を自動で作ります。
%
% `spec` は「人が書く短いメモ」，`config` は「プログラムが使う詳しい指示書」です。

drawSpecConfigMap();

specTable = table( ...
    ["dataset_id"; "bias_start_time / bias_end_time"; "run_start_time / run_end_time"; "bias_skip_epochs"; "block_ranges"], ...
    ["データ名。例: 20260525_2"; "止まっている区間。ここから補正値を作る"; "走らせて比較する区間"; "バイアス平均から最初に捨てるエポック数"; "遮蔽条件。[az_min az_max ele_max] の表"], ...
    'VariableNames', {'specの名前', '意味'});
disp(specTable)

%% 条件 conditions の形
% `block_ranges` に2行書くと，実際には3条件になります。
%
% * normal
% * block_az0_60_ele70
% * block_az60_150_ele70
%
% normalは自動で追加されます。つまり，遮蔽条件だけを書けば，
% 普通の条件との比較も一緒にできます。

drawConditionsMap();

conditionTable = table( ...
    ["normal"; "block_az0_60_ele70"; "block_az60_150_ele70"], ...
    [0; 1; 1], ...
    ["なし"; "0から60度"; "60から150度"], ...
    ["なし"; "70度以下"; "70度以下"], ...
    'VariableNames', {'condition', 'block_enable', '方位角の遮蔽', '仰角の遮蔽'});
disp(conditionTable)

%% run_positioning_experiment の中で起きること
% `run_positioning_experiment` は，条件ごとに次の2回 `Main_mix.m` を動かします。
%
% 1. バイアス推定モード
% 2. 測位モード
%
% バイアス推定モードでは，止まっている区間の平均的なずれを求めます。
% 測位モードでは，その補正値を使ってKF結果を補正します。
%
% この2回セットを，normal，block_az0_60_ele70，block_az60_150_ele70
% のような条件ごとにくり返します。

drawLoopFlowchart();

%% Main_mixへ渡す overrides
% `Main_mix.m` はもともとINIファイルを読んで動きます。
% ただし，条件ごとにINIを何個も手で作ると間違えやすくなります。
%
% そこで `run_positioning_experiment` は `main_mix_overrides` という
% 上書きメモを作ってから `Main_mix.m` を呼びます。
%
% 上書きされる主なものは次です。
%
% * `est_prm.stime`, `est_prm.etime`
% * `est_prm.block`
% * `est_prm.save`
% * `bias`
% * `biasmode`
% * `satcomb_mode`

drawOverridesMap();

overrideTable = table( ...
    ["est_prm.block"; "est_prm.save"; "biasmode"; "satcomb_mode"; "bias"], ...
    ["遮蔽条件。方位角と仰角で衛星を落とす"; "CSV保存名と保存先"; "1ならバイアス推定，0なら通常測位"; "1なら衛星組み合わせごとにバイアス集計"; "測位時に使う補正値"], ...
    'VariableNames', {'構造体または変数', '役割'});
disp(overrideTable)

%% Main_mix の中の大きな流れ
% `Main_mix.m` は次の順番で動きます。
%
% 1. INIを読む
% 2. `apply_main_mix_overrides` で条件を上書きする
% 3. 航法ファイルと観測ファイルを読む
% 4. エポックを1つずつ読む
% 5. `PPSSSD` で単独測位，衛星選択，遮蔽処理をする
% 6. KF用の観測式を作る
% 7. 結果をCSVに保存する
%
% ここで作られるCSVには，KF補正あり，KF補正なし，単独測位，衛星数，
% 基準衛星などが入ります。

drawMainMixFlowchart();

%% est_prm 構造体
% `est_prm` は，測位のための大きな設定箱です。
% 重要なのは，観測ファイル，時間，遮蔽，保存先，座標です。

drawEstPrmMap();

estPrmTable = table( ...
    ["est_prm.file"; "est_prm.stime / est_prm.etime"; "est_prm.block"; "est_prm.save"; "est_prm.coord"; "est_prm.mask"; "est_prm.reject"], ...
    ["観測ファイル・航法ファイルの場所"; "計算する時間の始まりと終わり"; "方位角・仰角による擬似遮蔽"; "CSV保存のON/OFFと名前"; "基準座標や受信機座標"; "仰角マスク"; "使わない衛星の指定"], ...
    'VariableNames', {'est_prmの箱', '中身'});
disp(estPrmTable)

%% Rnx と Eph
% `Rnx` は，観測ファイルから1エポック分だけ読んだデータです。
% たとえるなら，「その1秒に見えた衛星と距離のメモ」です。
%
% `Eph` は，衛星が空のどこにいるかを計算するための航法データです。
%
% `Main_mix` は，`Rnx` と `Eph` を使って衛星位置を計算し，
% 受信機の位置を求めます。

drawRnxEphMap();

%% PPSSSD と遮蔽
% `PPSSSD` は，1エポックごとの測位材料を作る係です。
%
% * RINEXからC1, C2, L1, L2などの観測を取り出す
% * 衛星位置を計算する
% * 仰角マスクをかける
% * `est_prm.block` がONなら，方位角と仰角で衛星を落とす
% * 残った衛星で単独測位やKF用データを作る
%
% 遮蔽は「その方角に建物があって衛星が見えない」とまねる処理です。

drawPpsssdFlowchart();

%% 保存されるKF結果CSV
% 測位モードの `Main_mix` が保存するCSVには，主に次の列があります。
%
% * `KF_E_m`, `KF_N_m`, `KF_U_m`
% * `KF_nobias_E_m`, `KF_nobias_N_m`, `KF_nobias_U_m`
% * `Single_E_m`, `Single_N_m`, `Single_U_m`
% * `C1_sat_count`, `C2_sat_count`, `L1_sat_count`, `L2_sat_count`
% * `ref_sat`
%
% このCSVを後で `DataCompare_all.m` が読みます。

drawCsvStructure();

csvTable = table( ...
    ["KF_*"; "KF_nobias_*"; "Single_*"; "C1/C2/L1/L2_sat_count"; "ref_sat"], ...
    ["バイアス補正ありKF"; "バイアス補正なしKF"; "単独測位"; "各観測で使えた衛星数"; "基準衛星"], ...
    'VariableNames', {'CSV列', '意味'});
disp(csvTable)

%% DataCompare_all がすること
% `DataCompare_all.m` は味見係です。
% `Main_mix` のCSVと相対測位CSVを読み，行の先頭からそろえて差を計算します。
%
% 作る主なものは次です。
%
% * `<dataset_id>_Comparison_timeseries.csv`
% * `<dataset_id>_Comparison_summary.csv`
% * `<dataset_id>_Comparison_origin_aligned_summary.csv`
% * `plots` フォルダ内のPNG/FIG
%
% summaryには，`RMS_E_m`, `RMS_N_m`, `RMS_U_m`, `RMS_EN_m`,
% `final_EN_error_m` が入ります。

drawCompareFlowchart();

%% 1回の実行でできるファイル
% 例として `dataset_id = 20260525_2` の場合，保存先はおおむね次です。
%
%   D:\2025\strawberry_experiment\2019techno_イチゴ\Data\20260525_2
%
% 条件ごとにバイアスCSVと測位CSVができ，最後に比較CSVと図ができます。

drawOutputTree();

%% まとめ
% `run_comparison` は，次の仕事を自動でつないでいます。
%
% 1. 実験設定を読む
% 2. 条件リストを作る
% 3. 条件ごとにバイアス推定をする
% 4. 条件ごとに測位をする
% 5. 相対測位と比べる
% 6. CSVと図を保存する
%
% つまり，手で1つずつ動かす代わりに，実験一式をまとめて回すための
% 自動ボタンです。

drawSummaryFlowchart();

%% ローカル関数
function drawMainFlowchart()
fig = newDocFigure('run_comparison 全体像');
ax = newFlowAxes(fig);
box(ax, .04, .67, .20, .18, "run_comparison\newline自動ボタン", blue());
box(ax, .30, .67, .22, .18, "experiment_*.m\newline短い設定メモ", green());
box(ax, .58, .67, .22, .18, "run_positioning\newline全部を順番に実行", orange());
box(ax, .18, .34, .22, .18, "Main_mix\newline測位を計算", purple());
box(ax, .48, .34, .22, .18, "DataCompare\newline相対測位と比較", red());
box(ax, .76, .34, .18, .18, "CSV・図\newline結果", gray());
arrow(ax, .24, .76, .30, .76);
arrow(ax, .52, .76, .58, .76);
arrow(ax, .69, .67, .31, .52);
arrow(ax, .40, .43, .48, .43);
arrow(ax, .70, .43, .76, .43);
caption(ax, "ボタンを押すと，設定を読み，測位して，比較結果を保存する。");
end

function drawEntryPointFlowchart()
fig = newDocFigure('入口ファイル');
ax = newFlowAxes(fig);
box(ax, .05, .62, .25, .20, "run_20260525_2\newline_comparison.m", blue());
box(ax, .38, .62, .25, .20, "experiment_20260525_2()\newlinespecを作る", green());
box(ax, .70, .62, .25, .20, "run_positioning\newline_experiment(config)", orange());
box(ax, .38, .25, .25, .18, "config\newline詳しい指示書", gray());
arrow(ax, .30, .72, .38, .72);
arrow(ax, .63, .72, .70, .72);
arrow(ax, .50, .62, .50, .43);
caption(ax, "入口ファイルは短く，設定関数と実行関数をつないでいる。");
end

function drawKitchenAnalogy()
fig = newDocFigure('たとえ話');
ax = newFlowAxes(fig);
box(ax, .05, .62, .18, .20, "レシピカード\newlineexperiment", green());
box(ax, .29, .62, .18, .20, "調理ロボット\newlineMain_mix", orange());
box(ax, .53, .62, .18, .20, "味見係\newlineDataCompare", red());
box(ax, .77, .62, .18, .20, "記録ノート\newlineCSV・図", gray());
box(ax, .17, .26, .25, .16, "止まっている区間\newlineクセを調べる", purple());
box(ax, .58, .26, .25, .16, "動いている区間\newline位置を比べる", blue());
arrow(ax, .23, .72, .29, .72);
arrow(ax, .47, .72, .53, .72);
arrow(ax, .71, .72, .77, .72);
arrow(ax, .38, .62, .30, .42);
arrow(ax, .38, .62, .70, .42);
caption(ax, "料理のように，材料を読み，計算し，最後に味見して記録する。");
end

function drawSpecConfigMap()
fig = newDocFigure('spec と config');
ax = newFlowAxes(fig);
box(ax, .05, .30, .28, .42, "spec\newline\newline・dataset_id\newline・時刻\newline・遮蔽条件\newline・保存ON/OFF", green());
box(ax, .43, .30, .22, .42, "make_positioning\newline_config", orange());
box(ax, .75, .20, .20, .62, "config\newline\newline・INI名\newline・出力先\newline・ファイル名\newline・conditions\newline・相対測位CSV", blue());
arrow(ax, .33, .51, .43, .51);
arrow(ax, .65, .51, .75, .51);
caption(ax, "人は短いspecを書く。プログラムが詳しいconfigを作る。");
end

function drawConditionsMap()
fig = newDocFigure('条件リスト');
ax = newFlowAxes(fig);
box(ax, .06, .62, .25, .20, "block_ranges\newline[0 60 70]\newline[60 150 70]", green());
box(ax, .39, .62, .22, .20, "make_block\newline_conditions", orange());
box(ax, .70, .70, .22, .13, "normal", gray());
box(ax, .70, .50, .22, .13, "block_az0_60\newline_ele70", blue());
box(ax, .70, .30, .22, .13, "block_az60_150\newline_ele70", blue());
arrow(ax, .31, .72, .39, .72);
arrow(ax, .61, .72, .70, .76);
arrow(ax, .61, .72, .70, .56);
arrow(ax, .61, .72, .70, .36);
caption(ax, "遮蔽条件だけを書くと，normalも自動で足される。");
end

function drawLoopFlowchart()
fig = newDocFigure('条件ごとの2回実行');
ax = newFlowAxes(fig);
box(ax, .05, .65, .20, .17, "condition\newline1つ選ぶ", green());
box(ax, .34, .65, .24, .17, "Main_mix 1回目\newlineバイアス推定", purple());
box(ax, .69, .65, .24, .17, "Bias CSV\newline補正値", gray());
box(ax, .34, .31, .24, .17, "Main_mix 2回目\newline測位", orange());
box(ax, .69, .31, .24, .17, "KF CSV\newlineSingle/KF/衛星数", gray());
arrow(ax, .25, .74, .34, .74);
arrow(ax, .58, .74, .69, .74);
arrow(ax, .46, .65, .46, .48);
arrow(ax, .58, .40, .69, .40);
caption(ax, "1条件につき，止まっている区間で補正値を作り，動く区間で測位する。");
end

function drawOverridesMap()
fig = newDocFigure('main_mix_overrides');
ax = newFlowAxes(fig);
box(ax, .04, .30, .28, .45, "config + condition\newline\newline時刻\newline遮蔽条件\newline保存名", green());
box(ax, .41, .30, .22, .45, "buildOverrides\newline\newline上書きメモを作る", orange());
box(ax, .72, .22, .23, .62, "main_mix_overrides\newline\newlineest_prm.block\newlineest_prm.save\newlinebiasmode\newlinebias", blue());
arrow(ax, .32, .52, .41, .52);
arrow(ax, .63, .52, .72, .52);
caption(ax, "INIを毎回コピーせず，必要なところだけ上書きしてMain_mixに渡す。");
end

function drawMainMixFlowchart()
fig = newDocFigure('Main_mix の中');
ax = newFlowAxes(fig);
labels = ["INIを読む"; "overridesで上書き"; "観測・航法を読む"; "エポックを読む"; "PPSSSD"; "KF計算"; "CSV保存"];
x = linspace(.05, .80, numel(labels));
for i = 1:numel(labels)
    box(ax, x(i), .55, .14, .18, labels(i), palette(i));
    if i < numel(labels)
        arrow(ax, x(i)+.14, .64, x(i+1), .64);
    end
end
box(ax, .18, .23, .22, .16, "biasmode=1\newlineBias CSV", purple());
box(ax, .58, .23, .22, .16, "biasmode=0\newlineKF result CSV", orange());
arrow(ax, .50, .55, .29, .39);
arrow(ax, .60, .55, .69, .39);
caption(ax, "Main_mixは観測を1秒ずつ読み，衛星選択とKF計算をしてCSVにする。");
end

function drawEstPrmMap()
fig = newDocFigure('est_prm の中身');
ax = newFlowAxes(fig);
box(ax, .38, .38, .22, .22, "est_prm\newline大きな設定箱", orange());
box(ax, .05, .70, .22, .14, "file\newline観測・航法", blue());
box(ax, .38, .70, .22, .14, "stime/etime\newline時間", green());
box(ax, .70, .70, .22, .14, "block\newline遮蔽", purple());
box(ax, .05, .16, .22, .14, "save\newline出力設定", gray());
box(ax, .38, .16, .22, .14, "coord\newline座標", red());
box(ax, .70, .16, .22, .14, "mask/reject\newline使う衛星", blue());
arrow(ax, .27, .70, .38, .55);
arrow(ax, .49, .70, .49, .60);
arrow(ax, .70, .70, .60, .55);
arrow(ax, .27, .30, .38, .43);
arrow(ax, .49, .30, .49, .38);
arrow(ax, .70, .30, .60, .43);
caption(ax, "est_prmは測位に必要な設定をまとめた箱。");
end

function drawRnxEphMap()
fig = newDocFigure('Rnx と Eph');
ax = newFlowAxes(fig);
box(ax, .05, .60, .26, .22, "RINEX観測ファイル\newline受信機が見た値", blue());
box(ax, .05, .22, .26, .22, "航法ファイル\newline衛星の動き情報", green());
box(ax, .42, .60, .22, .22, "Rnx\newline1エポック分", gray());
box(ax, .42, .22, .22, .22, "Eph\newline衛星位置計算用", gray());
box(ax, .74, .41, .20, .22, "衛星位置と\newline擬似距離", orange());
arrow(ax, .31, .71, .42, .71);
arrow(ax, .31, .33, .42, .33);
arrow(ax, .64, .71, .74, .52);
arrow(ax, .64, .33, .74, .52);
caption(ax, "Rnxは今見えている観測値，Ephは衛星の場所を求める説明書。");
end

function drawPpsssdFlowchart()
fig = newDocFigure('PPSSSD と遮蔽処理');
ax = newFlowAxes(fig);
box(ax, .05, .66, .18, .16, "観測を取り出す\newlineC1 C2 L1 L2", blue());
box(ax, .30, .66, .18, .16, "衛星位置\newline仰角方位角", green());
box(ax, .55, .66, .18, .16, "mask/block\newline衛星を選ぶ", purple());
box(ax, .78, .66, .18, .16, "残った衛星", gray());
box(ax, .30, .28, .18, .16, "単独測位", orange());
box(ax, .55, .28, .18, .16, "KF用データ", orange());
arrow(ax, .23, .74, .30, .74);
arrow(ax, .48, .74, .55, .74);
arrow(ax, .73, .74, .78, .74);
arrow(ax, .87, .66, .39, .44);
arrow(ax, .87, .66, .64, .44);
caption(ax, "遮蔽条件に入った衛星は，建物で見えないものとして落とす。");
end

function drawCsvStructure()
fig = newDocFigure('KF result CSV');
ax = newFlowAxes(fig);
box(ax, .05, .58, .22, .22, "KF_* \newline補正ありKF", blue());
box(ax, .30, .58, .22, .22, "KF_nobias_* \newline補正なしKF", green());
box(ax, .55, .58, .22, .22, "Single_* \newline単独測位", orange());
box(ax, .30, .24, .22, .20, "衛星数\newlineC1 C2 L1 L2", purple());
box(ax, .55, .24, .22, .20, "ref_sat\newline基準衛星", gray());
box(ax, .80, .40, .15, .20, "1つのCSV", red());
arrow(ax, .27, .69, .80, .50);
arrow(ax, .52, .69, .80, .50);
arrow(ax, .77, .69, .80, .50);
arrow(ax, .52, .34, .80, .50);
arrow(ax, .77, .34, .80, .50);
caption(ax, "1行が1エポック。方法ごとのENUと衛星数が一緒に入る。");
end

function drawCompareFlowchart()
fig = newDocFigure('DataCompare');
ax = newFlowAxes(fig);
box(ax, .05, .62, .22, .20, "Main_mix CSV\newlineKF/Single/衛星数", blue());
box(ax, .05, .26, .22, .20, "Relative CSV\newline基準にする軌跡", green());
box(ax, .40, .44, .22, .20, "DataCompare_all\newline行をそろえて差分", orange());
box(ax, .75, .62, .20, .18, "timeseries CSV", gray());
box(ax, .75, .39, .20, .18, "summary CSV", gray());
box(ax, .75, .16, .20, .18, "plots", gray());
arrow(ax, .27, .72, .40, .54);
arrow(ax, .27, .36, .40, .54);
arrow(ax, .62, .54, .75, .71);
arrow(ax, .62, .54, .75, .48);
arrow(ax, .62, .54, .75, .25);
caption(ax, "相対測位との差を計算し，RMSなどの見やすい表にする。");
end

function drawOutputTree()
fig = newDocFigure('出力ファイル');
ax = newFlowAxes(fig);
box(ax, .05, .70, .25, .14, "Data/20260525_2", blue());
box(ax, .38, .78, .30, .12, "Bias_normal.csv", gray());
box(ax, .38, .62, .30, .12, "Bias_block_....csv", gray());
box(ax, .38, .46, .30, .12, "KF_result_ENU_....csv", gray());
box(ax, .38, .30, .30, .12, "Comparison_summary.csv", gray());
box(ax, .38, .14, .30, .12, "plots/*.png, *.fig", gray());
arrow(ax, .30, .77, .38, .84);
arrow(ax, .30, .77, .38, .68);
arrow(ax, .30, .77, .38, .52);
arrow(ax, .30, .77, .38, .36);
arrow(ax, .30, .77, .38, .20);
caption(ax, "条件名つきで保存されるので，あとからどの結果かわかる。");
end

function drawSummaryFlowchart()
fig = newDocFigure('まとめ');
ax = newFlowAxes(fig);
box(ax, .05, .60, .16, .16, "設定", green());
box(ax, .25, .60, .16, .16, "補正値", purple());
box(ax, .45, .60, .16, .16, "測位", orange());
box(ax, .65, .60, .16, .16, "比較", red());
box(ax, .45, .24, .20, .16, "CSVと図\newline完成", gray());
arrow(ax, .21, .68, .25, .68);
arrow(ax, .41, .68, .45, .68);
arrow(ax, .61, .68, .65, .68);
arrow(ax, .73, .60, .55, .40);
caption(ax, "run_comparisonは，実験一式を最後まで走らせる自動ボタン。");
end

function fig = newDocFigure(name)
fig = figure('Name', name, 'Color', 'w', 'Position', [100 100 980 560]);
end

function ax = newFlowAxes(fig)
ax = axes(fig, 'Position', [0 0 1 1]);
axis(ax, [0 1 0 1]);
axis(ax, 'off');
hold(ax, 'on');
end

function box(ax, x, y, w, h, label, colorValue)
rectangle(ax, 'Position', [x y w h], 'Curvature', 0.06, ...
    'FaceColor', colorValue, 'EdgeColor', [0.18 0.18 0.18], 'LineWidth', 1.3);
text(ax, x + w/2, y + h/2, label, 'HorizontalAlignment', 'center', ...
    'VerticalAlignment', 'middle', 'FontName', 'Meiryo', 'FontSize', 12, ...
    'Color', [0.08 0.08 0.08], 'Interpreter', 'tex');
end

function arrow(ax, x1, y1, x2, y2)
quiver(ax, x1, y1, x2 - x1, y2 - y1, 0, 'Color', [0.15 0.15 0.15], ...
    'LineWidth', 1.2, 'MaxHeadSize', 0.18);
end

function caption(ax, label)
text(ax, .5, .05, label, 'HorizontalAlignment', 'center', 'FontName', 'Meiryo', ...
    'FontSize', 12, 'Color', [0.20 0.20 0.20], 'Interpreter', 'none');
end

function c = blue()
c = [0.78 0.88 1.00];
end

function c = green()
c = [0.82 0.94 0.82];
end

function c = orange()
c = [1.00 0.90 0.72];
end

function c = purple()
c = [0.90 0.84 1.00];
end

function c = red()
c = [1.00 0.82 0.82];
end

function c = gray()
c = [0.90 0.90 0.90];
end

function c = palette(i)
colors = {blue(), green(), orange(), purple(), red(), gray(), [0.86 0.96 1.00]};
c = colors{mod(i-1, numel(colors)) + 1};
end

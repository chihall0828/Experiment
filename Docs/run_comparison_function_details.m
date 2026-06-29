%% run_comparison の中で使う関数とデータの中身
% この Live Script は，run_comparison 系の処理を「どんな数値が入り，どんな形で出るか」
% という視点で読むための資料です。
%
% ここでは重い測位計算そのものは回さず，次の2種類を組み合わせます。
%
% * 実際のコードから重要部分を抜き出して表示する
% * 小さいサンプル数値を入れて，構造体，table，CSV，誤差計算の形を確認する
%
% 例として主に `run_20260525_2_comparison.m` から呼ばれる処理を追います。

clear
clc
format compact

doc_dir = fileparts(mfilename('fullpath'));
root_dir = fileparts(doc_dir);

addpath(root_dir)
addpath(fullfile(root_dir, 'DataCompare'))
addpath(fullfile(root_dir, 'G-RitZ_toolbox'))

fprintf("root_dir = %s\n", root_dir);

%% 0. 全体を「値の受け渡し」として見る
% run_comparison は，ファイルを順番に呼んでいるだけではありません。
% 実際には，設定値を入れた構造体 `config` を作り，その中から条件ごとの
% `main_mix_overrides` を作り，`Main_mix.m` に渡しています。
%
% 大きな流れは次のようになります。

drawValueFlowchart()

%% 1. 入口: run_20260525_2_comparison.m
% まず実際の入口ファイルを見ます。

entry_file = fullfile(root_dir, 'run_20260525_2_comparison.m');
showCodeBlock(entry_file, 1, 4)

%%
% 中身は短く，次の1行が本体です。
%
% `experiment_20260525_2()` が「設定を作る関数」，
% `run_positioning_experiment(...)` が「その設定で全部回す関数」です。
%
% ここで重要なのは，`experiment_20260525_2()` は測位結果を作る関数ではなく，
% 測位に必要な設定値をまとめた `config` 構造体を返す関数だという点です。

config = experiment_20260525_2();

whos config

%% 2. experiment_20260525_2 が作る値
% 実際の `experiment_20260525_2.m` の中身です。

experiment_file = fullfile(root_dir, 'experiment_20260525_2.m');
showCodeBlock(experiment_file, 1, 22)

%%
% ここで作っている `spec` は，まだ「短いメモ」です。
% 例えば，次のような値が入っています。

spec_demo = struct();
spec_demo.dataset_id = '20260525_2';
spec_demo.bias_start_time = '2026/05/25/12/06/25';
spec_demo.bias_end_time = '2026/05/25/12/09/25';
spec_demo.run_start_time = '2026/05/25/12/09/26';
spec_demo.run_end_time = '2026/05/25/12/17/36';
spec_demo.bias_skip_epochs = 60;
spec_demo.block_ranges = [
    0 60 70
    60 150 70
];
disp(spec_demo)

%%
% `spec.block_ranges` は，遮蔽条件を数字だけで表した行列です。
%
% 1行目 `[0 60 70]` は，
% 「方位角 0 度から 60 度，仰角 70 度以下の衛星を落とす」という意味です。
%
% 2行目 `[60 150 70]` は，
% 「方位角 60 度から 150 度，仰角 70 度以下の衛星を落とす」という意味です。

block_ranges_table = array2table( ...
    spec_demo.block_ranges, ...
    'VariableNames', {'az_min_deg','az_max_deg','ele_max_deg'});
disp(block_ranges_table)

%% 3. make_positioning_config: 短い spec を実行用 config に広げる
% `experiment_20260525_2()` の最後では，`make_positioning_config(spec)` を呼びます。
% この関数は，短い設定メモ `spec` から，実行に必要なファイル名や保存先を補って
% `config` を作ります。

make_config_file = fullfile(root_dir, 'make_positioning_config.m');
showAroundPattern(make_config_file, "function config = make_positioning_config", 0, 45)

%%
% 実際に `spec_demo` を入れて `config_demo` を作ると，次のようになります。

config_demo = make_positioning_config(spec_demo);

selected_config = struct( ...
    'name', config_demo.name, ...
    'base_bias_ini', config_demo.base_bias_ini, ...
    'base_run_ini', config_demo.base_run_ini, ...
    'output_dir', config_demo.output_dir, ...
    'relative_file', config_demo.relative_file, ...
    'bias_filename_template', config_demo.bias_filename_template, ...
    'kf_filename_template', config_demo.kf_filename_template, ...
    'comparison_timeseries_filename', config_demo.comparison_timeseries_filename, ...
    'comparison_summary_filename', config_demo.comparison_summary_filename);

disp(selected_config)

%%
% ここで `bias_filename_template` と `kf_filename_template` は，
% `%s` の場所に条件名を入れて使います。
%
% 例として `normal` と `block_az0_60_ele70` を入れると，保存ファイル名はこうなります。

example_conditions = ["normal"; "block_az0_60_ele70"];
filename_example = table( ...
    example_conditions, ...
    compose(config_demo.bias_filename_template, example_conditions), ...
    compose(config_demo.kf_filename_template, example_conditions), ...
    'VariableNames', {'condition','bias_filename','kf_filename'});
disp(filename_example)

%% 4. make_block_conditions: 行列を条件構造体に変換する
% `spec.block_ranges` はただの数値行列なので，そのままでは `Main_mix.m` に渡しにくいです。
% そこで `make_block_conditions` が，条件名つきの構造体配列に変換します。

block_file = fullfile(root_dir, 'make_block_conditions.m');
showCodeBlock(block_file, 1, 35)

%%
% 実際に変換すると，こうなります。

conditions_demo = make_block_conditions(spec_demo.block_ranges);
conditions_table = struct2table(conditions_demo);
disp(conditions_table)

%%
% この出力の見方は次の通りです。
%
% * `normal`: 衛星を落とさない通常条件
% * `block_enable = 1`: 擬似遮蔽を使う
% * `az_min`, `az_max`: 落とす方位角の範囲
% * `ele_max`: この仰角以下なら落とす

%% 5. run_positioning_experiment: 条件ごとに bias と run を作る
% `run_positioning_experiment` は，条件を1つずつ取り出して，
% その条件について次の2回 `Main_mix.m` を動かします。
%
% 1回目: bias 推定モード
%
% 2回目: 測位モード
%
% 実際のコードの中心部分です。

runner_file = fullfile(root_dir, 'run_positioning_experiment.m');
showAroundPattern(runner_file, "for k = 1:numel(conditions)", 0, 35)

%%
% bias 推定と測位実行の違いは，`main_mix_overrides` の中身で決まります。
% `buildOverrides` は `run_positioning_experiment.m` の中にある入れ子関数なので，
% ここでは同じロジックを `demoBuildOverrides` として使います。

showAroundPattern(runner_file, "function overrides = buildOverrides", 0, 48)

%%
% まず条件を1つ選びます。

condition = config_demo.conditions(2);  % block_az0_60_ele70
disp(condition)

%%
% bias 推定モードで作られる `overrides` です。
% `biasmode = 1` になり，`bias = [0;0;0]` から始まります。

bias_filename = sprintf(config_demo.bias_filename_template, condition.name);
bias_overrides = demoBuildOverrides(config_demo, condition, 'bias', bias_filename, [0;0;0]);

disp(bias_overrides)
disp(bias_overrides.est_prm.block)
disp(bias_overrides.est_prm.save)

%%
% 次に測位モードです。
% 実際には bias CSV を読んで `bias_vec` を作りますが，ここでは例として
% XYZ 方向の補正値を入れます。

bias_vec_example = [0.021; -0.014; 0.006];  % [m]
kf_filename = sprintf(config_demo.kf_filename_template, condition.name);
run_overrides = demoBuildOverrides(config_demo, condition, 'run', kf_filename, bias_vec_example);

disp(run_overrides)
disp(run_overrides.est_prm.block)
disp(run_overrides.est_prm.save)

%%
% bias 推定モードと測位モードを表にすると，違いは次のようになります。

override_compare = table( ...
    ["bias"; "run"], ...
    [bias_overrides.biasmode; run_overrides.biasmode], ...
    [bias_overrides.satcomb_mode; run_overrides.satcomb_mode], ...
    [bias_overrides.est_prm.save.bias_enable; run_overrides.est_prm.save.bias_enable], ...
    [bias_overrides.est_prm.save.kf_enable; run_overrides.est_prm.save.kf_enable], ...
    [string(bias_overrides.est_prm.stime); string(run_overrides.est_prm.stime)], ...
    [string(bias_overrides.est_prm.etime); string(run_overrides.est_prm.etime)], ...
    'VariableNames', {'mode','biasmode','satcomb_mode','save_bias','save_kf','stime','etime'});
disp(override_compare)

%% 6. apply_main_mix_overrides: INI の値を外から上書きする
% `Main_mix.m` は最初に INI を読みます。
% その後，外から渡された `main_mix_overrides` があれば，
% INI の値を上書きします。

main_file = fullfile(root_dir, 'Main_mix.m');
showCodeBlock(main_file, 7, 42)

%%
% 上書きに使う関数が `apply_main_mix_overrides.m` です。

override_file = fullfile(root_dir, 'apply_main_mix_overrides.m');
showCodeBlock(override_file, 1, 35)

%%
% 小さい例で確認します。
% まず INI を読んだ直後の値が次のようだったとします。

est_prm_before = struct();
est_prm_before.stime = 'old_start_time';
est_prm_before.etime = 'old_end_time';
est_prm_before.block = struct('enable', 0, 'az_min', 0, 'az_max', 360, 'ele_max', 90);
est_prm_before.save = struct('condition', 'old_condition', 'kf_enable', 0);
bias_before = [0;0;0];
biasmode_before = 99;
satcomb_mode_before = 99;

disp(est_prm_before)
fprintf("bias_before = [%g %g %g]^T\n", bias_before)
fprintf("biasmode_before = %d, satcomb_mode_before = %d\n", biasmode_before, satcomb_mode_before)

%%
% そこに，先ほど作った `run_overrides` を適用します。

[est_prm_after, bias_after, biasmode_after, satcomb_mode_after] = ...
    apply_main_mix_overrides( ...
        est_prm_before, bias_before, biasmode_before, satcomb_mode_before, run_overrides);

disp(est_prm_after)
fprintf("bias_after = [%g %g %g]^T [m]\n", bias_after)
fprintf("biasmode_after = %d, satcomb_mode_after = %d\n", biasmode_after, satcomb_mode_after)

%%
% つまり，手で INI ファイルを何個も書き換える代わりに，
% `run_positioning_experiment` が `main_mix_overrides` を作って，
% `Main_mix.m` の中の設定をその場で差し替えています。

%% 7. PPSSSD の衛星除去: 方位角・仰角でどの衛星を落とすか
% 擬似遮蔽は `PPSSSD.m` の中で行われます。
% C1 側では，衛星の方位角 `azi_deg` と仰角 `ele_deg` を計算してから，
% ブロック範囲に入る衛星を落とします。

ppsssd_file = fullfile(root_dir, 'G-RitZ_toolbox', 'PPSSSD.m');
showCodeBlock(ppsssd_file, 137, 157)

%%
% 小さい例で見ます。
% 5機の衛星が見えていたとして，方位角と仰角が次の値だったとします。

sat_demo = table( ...
    [10;12;15;18;20], ...
    [30;80;130;210;300], ...
    [20;45;65;30;75], ...
    'VariableNames', {'PRN','azi_deg','ele_deg'});
disp(sat_demo)

%%
% 遮蔽条件を `az_min = 60`, `az_max = 150`, `ele_max = 70` とします。
% これは「方位角 60 から 150 度にあり，仰角 70 度以下の衛星を落とす」
% という意味です。

est_prm_block = struct();
est_prm_block.mask = 15;
est_prm_block.block = struct('enable', 1, 'az_min', 60, 'az_max', 150, 'ele_max', 70);

ind_block = ...
    sat_demo.azi_deg >= est_prm_block.block.az_min & ...
    sat_demo.azi_deg <= est_prm_block.block.az_max & ...
    sat_demo.ele_deg <= est_prm_block.block.ele_max;

ii = find(sat_demo.ele_deg > est_prm_block.mask & ~ind_block);
sat_demo.blocked_by_building_model = ind_block;
sat_demo.used_after_block = false(height(sat_demo), 1);
sat_demo.used_after_block(ii) = true;
disp(sat_demo)

fprintf("除去前の衛星数 = %d\n", height(sat_demo));
fprintf("除去後の衛星数 = %d\n", numel(ii));
fprintf("残った PRN = %s\n", mat2str(sat_demo.PRN(ii)'));

%%
% この例では PRN 12 と PRN 15 が落ちます。
% これが各エポックで起きるため，出力 CSV の `C1_sat_count` などが変化します。

%% 8. bias 推定: ResultKF の平均から補正値を作る
% bias 推定モードでは，`Main_mix.m` の中で `ResultKF` の平均を取り，
% その値を補正値として CSV に保存します。

showCodeBlock(main_file, 815, 879)

%%
% 小さい例で見ます。
% `ResultKF` は，1エポックごとの XYZ 移動量または推定量が行方向に並んだものです。
% ここでは5エポック分だけ作ります。

ResultKF_demo = [
    0.10  -0.04   0.02
    0.08  -0.03   0.01
    0.05  -0.02   0.00
    0.06  -0.01  -0.01
    0.04  -0.02   0.00
];
bias_skip_epochs_demo = 2;
EE_demo = size(ResultKF_demo, 1);

bias_epoch_index_demo = (bias_skip_epochs_demo + 1):EE_demo;
subbias_demo = mean(ResultKF_demo(bias_epoch_index_demo, :), 1, 'omitnan');

ResultKF_table_demo = array2table( ...
    ResultKF_demo, ...
    'VariableNames', {'X_m','Y_m','Z_m'});
ResultKF_table_demo.epoch = (1:EE_demo)';
ResultKF_table_demo = movevars(ResultKF_table_demo, 'epoch', 'Before', 1);
disp(ResultKF_table_demo)

fprintf("bias_skip_epochs = %d なので，平均に使うエポック = %s\n", ...
    bias_skip_epochs_demo, mat2str(bias_epoch_index_demo));
fprintf("subbias = mean(epoch 3-5) = [% .4f, % .4f, % .4f] [m]\n", subbias_demo)

%%
% つまり，最初の2エポックは平均から除外され，
% 3から5エポック目だけで bias が作られます。
%
% 実際に保存される bias CSV の形も作ってみます。

orgxyz_demo = llh2xyz([deg2rad(34.7); deg2rad(135.2); 50]);
bias_enu_demo = xyz2enu(orgxyz_demo + subbias_demo(:), orgxyz_demo);

bias_table_demo = table( ...
    "block_az60_150_ele70", "ini3_20260525_2_bias", ...
    "2026/05/25/12/06/25", "2026/05/25/12/09/25", ...
    bias_skip_epochs_demo, bias_epoch_index_demo(1), bias_epoch_index_demo(end), numel(bias_epoch_index_demo), ...
    true, 60, 150, 70, ...
    subbias_demo(1), subbias_demo(2), subbias_demo(3), ...
    bias_enu_demo(1), bias_enu_demo(2), bias_enu_demo(3), ...
    'VariableNames', { ...
        'condition','ini_file','start_time','end_time', ...
        'bias_skip_epochs','bias_average_start_epoch','bias_average_end_epoch','bias_average_epoch_count', ...
        'block_enable','block_az_min_deg','block_az_max_deg','block_ele_max_deg', ...
        'bias_X_m','bias_Y_m','bias_Z_m', ...
        'bias_E_m_per_epoch','bias_N_m_per_epoch','bias_U_m_per_epoch'});
disp(bias_table_demo)

%% 9. 実際に生成済みの bias CSV を読む
% すでに結果ファイルがある場合は，実ファイルの先頭も確認できます。

actual_bias_file = fullfile(root_dir, 'Data', '20260525_2', '20260525_2_Bias_normal.csv');
if exist(actual_bias_file, 'file')
    actual_bias = readtable(actual_bias_file);
    fprintf("実ファイルを読みました: %s\n", actual_bias_file);
    disp(actual_bias)
else
    fprintf("この環境では実 bias CSV が見つかりませんでした: %s\n", actual_bias_file);
end

%% 10. 測位結果 CSV: KF，KF_nobias，Single が横に並ぶ
% 測位モードでは，`Main_mix.m` の最後で `KF_table` を作って CSV に保存します。

showCodeBlock(main_file, 1038, 1076)

%%
% 小さいサンプルで，保存される table の形を作ります。

epoch_save = (1:4)';
KF_enu = [
    0.00 0.00 0.00
    0.20 0.04 0.01
    0.45 0.10 0.02
    0.80 0.13 0.03
];
KF_nobias_enu = [
    0.02 -0.01 0.00
    0.23  0.02 0.01
    0.49  0.07 0.02
    0.85  0.09 0.03
];
Single_enu_save = [
    -0.10 0.05 0.08
     0.15 0.02 0.07
     0.52 0.16 0.05
     0.92 0.21 0.04
];
SatCount_C1_save = [8;8;7;7];
SatCount_C2_save = [8;8;7;7];
SatCount_L1_save = [7;7;6;6];
SatCount_L2_save = [7;7;6;6];
RefSat_save = [23;23;18;18];

KF_table_demo = table( ...
    epoch_save, ...
    KF_enu(:,1), KF_enu(:,2), KF_enu(:,3), ...
    KF_nobias_enu(:,1), KF_nobias_enu(:,2), KF_nobias_enu(:,3), ...
    Single_enu_save(:,1), Single_enu_save(:,2), Single_enu_save(:,3), ...
    SatCount_C1_save, SatCount_C2_save, SatCount_L1_save, SatCount_L2_save, RefSat_save, ...
    'VariableNames', { ...
        'epoch', ...
        'KF_E_m','KF_N_m','KF_U_m', ...
        'KF_nobias_E_m','KF_nobias_N_m','KF_nobias_U_m', ...
        'Single_E_m','Single_N_m','Single_U_m', ...
        'C1_sat_count','C2_sat_count','L1_sat_count','L2_sat_count','ref_sat'});
disp(KF_table_demo)

%%
% 1行が1エポックです。
% 横方向には，同じエポックに対する3種類の測位結果が並びます。
%
% * `KF_*`: bias 補正ありの KF 結果
% * `KF_nobias_*`: bias 補正なしの KF 結果
% * `Single_*`: 単独測位結果
% * `*_sat_count`: そのエポックで使えた衛星数
% * `ref_sat`: 基準衛星

%% 11. 実際に生成済みの KF CSV を読む
% 実ファイルがあれば，先頭5行を確認します。

actual_kf_file = fullfile(root_dir, 'Data', '20260525_2', '20260525_2_KF_result_ENU_normal.csv');
if exist(actual_kf_file, 'file')
    actual_kf = readtable(actual_kf_file);
    fprintf("実ファイルを読みました: %s\n", actual_kf_file);
    disp(actual_kf(1:min(5,height(actual_kf)), :))
else
    fprintf("この環境では実 KF CSV が見つかりませんでした: %s\n", actual_kf_file);
end

%% 12. DataCompare_all: 相対測位との差分を作る
% `DataCompare_all.m` は，KF 結果 CSV と Relative CSV を読み，
% 同じ行番号どうしで差を取ります。

compare_file = fullfile(root_dir, 'DataCompare', 'DataCompare_all.m');
showAroundPattern(compare_file, "REL = readtable", 0, 65)

%%
% 小さい例で比較します。
% Relative 側を「ほぼ真値」として，KF との差を取ります。

Relative_demo = table( ...
    epoch_save, ...
    [0.00;0.18;0.43;0.78], ...
    [0.00;0.05;0.11;0.15], ...
    [0.00;0.00;0.01;0.02], ...
    'VariableNames', {'epoch','Relative_E_m','Relative_N_m','Relative_U_m'});
disp(Relative_demo)

rel_enu = [Relative_demo.Relative_E_m, Relative_demo.Relative_N_m, Relative_demo.Relative_U_m];
kf_enu = [KF_table_demo.KF_E_m, KF_table_demo.KF_N_m, KF_table_demo.KF_U_m];
kf_nobias_enu = [KF_table_demo.KF_nobias_E_m, KF_table_demo.KF_nobias_N_m, KF_table_demo.KF_nobias_U_m];
single_enu = [KF_table_demo.Single_E_m, KF_table_demo.Single_N_m, KF_table_demo.Single_U_m];

err_kf = kf_enu - rel_enu;
err_nobias = kf_nobias_enu - rel_enu;
err_single = single_enu - rel_enu;

compare_demo = table( ...
    epoch_save, ...
    err_kf(:,1), err_kf(:,2), err_kf(:,3), hypot(err_kf(:,1), err_kf(:,2)), ...
    err_nobias(:,1), err_nobias(:,2), err_nobias(:,3), hypot(err_nobias(:,1), err_nobias(:,2)), ...
    err_single(:,1), err_single(:,2), err_single(:,3), hypot(err_single(:,1), err_single(:,2)), ...
    'VariableNames', { ...
        'epoch', ...
        'KF_error_E_m','KF_error_N_m','KF_error_U_m','KF_error_EN_m', ...
        'KF_nobias_error_E_m','KF_nobias_error_N_m','KF_nobias_error_U_m','KF_nobias_error_EN_m', ...
        'Single_error_E_m','Single_error_N_m','Single_error_U_m','Single_error_EN_m'});
disp(compare_demo)

%%
% 例えば2エポック目では，
%
% `KF_E_m = 0.20`, `Relative_E_m = 0.18` なので，
%
% `KF_error_E_m = 0.20 - 0.18 = 0.02 [m]`
%
% になります。

%% 13. summary: RMS はどう計算されるか
% summary では，E/N/U 方向の RMS と水平 EN の RMS を出します。
% 実コードの `summaryRow` に近い計算を小さい例で行います。

showAroundPattern(compare_file, "function S = summaryRow", 0, 30)

%%

summary_demo = [
    demoSummaryRow("normal", "KF_corrected", err_kf, KF_table_demo)
    demoSummaryRow("normal", "KF_no_bias", err_nobias, KF_table_demo)
    demoSummaryRow("normal", "Single", err_single, KF_table_demo)
];
disp(summary_demo)

%%
% ここで `RMS_E_m` は，E方向の誤差を2乗して平均し，最後に平方根を取ります。
%
% 例えば KF の E 方向なら，次と同じです。

manual_rms_e = sqrt(mean(err_kf(:,1).^2, 'omitnan'));
fprintf("manual RMS_E_m for KF = %.6f [m]\n", manual_rms_e)

%%
% `RMS_EN_m` は，エポックごとの水平誤差
%
% `sqrt(E_error^2 + N_error^2)`
%
% をまとめて RMS にした値です。

manual_rms_en = sqrt(mean(sum(err_kf(:,1:2).^2, 2), 'omitnan'));
fprintf("manual RMS_EN_m for KF = %.6f [m]\n", manual_rms_en)

%% 14. 実際に生成済みの comparison summary を読む
% 実ファイルがあれば，summary CSV も確認します。

actual_summary_file = fullfile(root_dir, 'Data', '20260525_2', '20260525_2_Comparison_summary.csv');
if exist(actual_summary_file, 'file')
    actual_summary = readtable(actual_summary_file);
    fprintf("実ファイルを読みました: %s\n", actual_summary_file);
    disp(actual_summary)
else
    fprintf("この環境では実 summary CSV が見つかりませんでした: %s\n", actual_summary_file);
end

%% 15. 原点合わせ: alignOrigin の意味
% DataCompare では，通常比較に加えて，原点を合わせた比較も作ります。
% これは各系列の1行目を0にしてから差分を取る処理です。

showAroundPattern(compare_file, "function aligned = alignOrigin", 0, 10)

%%
% 小さい例で見ます。

rel_origin = demoAlignOrigin(rel_enu);
kf_origin = demoAlignOrigin(kf_enu);
err_kf_origin = kf_origin - rel_origin;

origin_demo = table( ...
    epoch_save, ...
    rel_enu(:,1), kf_enu(:,1), err_kf(:,1), ...
    rel_origin(:,1), kf_origin(:,1), err_kf_origin(:,1), ...
    'VariableNames', { ...
        'epoch', ...
        'Relative_E_original','KF_E_original','E_error_original', ...
        'Relative_E_origin_aligned','KF_E_origin_aligned','E_error_origin_aligned'});
disp(origin_demo)

%%
% 原点合わせ後は，最初の位置ずれはゼロになります。
% そのため，「スタート地点のずれ」ではなく，「移動の形のずれ」を見やすくなります。

%% 16. 座標変換: XYZ bias と ENU bias の方向を確認する
% `Main_mix.m` と `DataCompare_all.m` では，XYZ と ENU の変換に
% `xyz2enu.m` と `enu2xyz.m` を使います。

xyz2enu_file = fullfile(root_dir, 'DataCompare', 'xyz2enu.m');
enu2xyz_file = fullfile(root_dir, 'DataCompare', 'enu2xyz.m');
showCodeBlock(xyz2enu_file, 1, 35)
showCodeBlock(enu2xyz_file, 1, 33)

%%
% 例として，ENU で `[E; N; U] = [1; 2; 0.5] [m]` 動いた点を
% XYZ に変換し，さらに ENU に戻します。

orgllh = [deg2rad(34.7); deg2rad(135.2); 50];
orgxyz = llh2xyz(orgllh);

enu_input = [1; 2; 0.5];
xyz_output = enu2xyz(enu_input, orgxyz);
enu_roundtrip = xyz2enu(xyz_output, orgxyz);

coord_demo = table( ...
    ["input ENU"; "XYZ - origin XYZ"; "roundtrip ENU"], ...
    [enu_input(1); xyz_output(1)-orgxyz(1); enu_roundtrip(1)], ...
    [enu_input(2); xyz_output(2)-orgxyz(2); enu_roundtrip(2)], ...
    [enu_input(3); xyz_output(3)-orgxyz(3); enu_roundtrip(3)], ...
    'VariableNames', {'kind','col1','col2','col3'});
disp(coord_demo)

%%
% XYZ の差分は，そのまま E/N/U とは一致しません。
% しかし `xyz2enu` を通して戻すと，元の `[1; 2; 0.5]` に戻ります。
% したがって，XYZ bias の向きが ENU でどう見えるかを確認したい場合は，
% 次の形で見るのが安全です。

xyz_bias_example = [0.05; -0.02; 0.01];
enu_bias_example = xyz2enu(orgxyz + xyz_bias_example, orgxyz);

bias_direction_demo = table( ...
    ["XYZ bias"; "ENU view of same bias"], ...
    [xyz_bias_example(1); enu_bias_example(1)], ...
    [xyz_bias_example(2); enu_bias_example(2)], ...
    [xyz_bias_example(3); enu_bias_example(3)], ...
    'VariableNames', {'kind','component1','component2','component3'});
disp(bias_direction_demo)

%%
% この表で分かるように，XYZ の `[X,Y,Z]` と ENU の `[E,N,U]` は
% 軸そのものが違うため，数値の並びは一致しません。
% 「同じ物理的な bias を別の座標系で見た値」として扱う必要があります。

%% 17. よく使う MATLAB 関数の意味
% このワークフローでよく出てくる MATLAB 関数を，サンプル値で確認します。

matlab_builtin_demo = table( ...
    ["struct"; "table"; "sprintf"; "fullfile"; "readtable"; "writetable"; "mean"; "hypot"; "sqrt"; "exist"], ...
    [ ...
        "名前付きの入れ物を作る"; ...
        "列名つきの表を作る"; ...
        "%s などに値を入れて文字列を作る"; ...
        "フォルダ名とファイル名を安全につなぐ"; ...
        "CSV を table として読む"; ...
        "table を CSV として保存する"; ...
        "平均を計算する"; ...
        "sqrt(x^2+y^2) を計算する"; ...
        "平方根を計算する"; ...
        "ファイルや変数が存在するか調べる" ...
    ], ...
    'VariableNames', {'function_name','role'});
disp(matlab_builtin_demo)

%%
% 具体例です。

name_example = sprintf(config_demo.kf_filename_template, "normal");
path_example = fullfile(root_dir, 'Data', config_demo.name, [name_example '.csv']);
mean_example = mean([1 2 3 4]);
hypot_example = hypot(3, 4);

fprintf("sprintf example = %s\n", name_example)
fprintf("fullfile example = %s\n", path_example)
fprintf("mean([1 2 3 4]) = %.1f\n", mean_example)
fprintf("hypot(3,4) = %.1f\n", hypot_example)

%% 18. まとめ: どこを見れば何が分かるか
% 最後に，関数と出力の対応を整理します。

function_map = table( ...
    [ ...
        "run_20260525_2_comparison.m"; ...
        "experiment_20260525_2.m"; ...
        "make_positioning_config.m"; ...
        "make_block_conditions.m"; ...
        "run_positioning_experiment.m"; ...
        "apply_main_mix_overrides.m"; ...
        "Main_mix.m"; ...
        "PPSSSD.m"; ...
        "DataCompare_all.m"; ...
        "xyz2enu.m / enu2xyz.m" ...
    ], ...
    [ ...
        "処理の入口"; ...
        "短い設定 spec を作る"; ...
        "実行用 config に広げる"; ...
        "遮蔽条件を構造体配列にする"; ...
        "条件ごとに bias 推定と測位を回す"; ...
        "INI の設定を外部設定で上書きする"; ...
        "測位，bias CSV，KF CSV を作る"; ...
        "衛星を方位角・仰角で落とす"; ...
        "Relative と比較し，差分と RMS を作る"; ...
        "XYZ と ENU を変換する" ...
    ], ...
    [ ...
        "なし"; ...
        "config"; ...
        "config"; ...
        "conditions"; ...
        "bias CSV, KF CSV, comparison CSV"; ...
        "est_prm, biasmode, bias"; ...
        "20260525_2_Bias_*.csv, 20260525_2_KF_result_ENU_*.csv"; ...
        "使用衛星，衛星数，基準衛星の元になるデータ"; ...
        "Comparison_timeseries.csv, Comparison_summary.csv"; ...
        "ENU 値，XYZ 値" ...
    ], ...
    'VariableNames', {'file_or_function','main_role','main_output'});
disp(function_map)

%% Local functions
function showCodeBlock(file_path, first_line, last_line)
    lines = readFileLines(file_path);
    last_line = min(last_line, numel(lines));
    first_line = max(first_line, 1);
    fprintf("\n--- %s (%d-%d) ---\n", file_path, first_line, last_line);
    for i = first_line:last_line
        fprintf("%4d  %s\n", i, lines(i));
    end
end

function showAroundPattern(file_path, pattern, before_count, after_count)
    lines = readFileLines(file_path);
    idx = find(contains(lines, pattern), 1, 'first');
    if isempty(idx)
        fprintf("\n--- pattern not found: %s in %s ---\n", pattern, file_path);
        return
    end
    first_line = max(1, idx - before_count);
    last_line = min(numel(lines), idx + after_count);
    showCodeBlock(file_path, first_line, last_line)
end

function lines = readFileLines(file_path)
    try
        lines = readlines(file_path);
    catch
        lines = splitlines(string(fileread(file_path)));
    end
end

function overrides = demoBuildOverrides(config, condition, mode_name, output_filename, bias_vec)
    condition_name = char(condition.name);

    overrides = struct();
    overrides.est_prm = struct();
    overrides.est_prm.block = struct( ...
        'enable', condition.block_enable, ...
        'az_min', condition.az_min, ...
        'az_max', condition.az_max, ...
        'ele_max', condition.ele_max);
    overrides.est_prm.save = struct( ...
        'condition', condition_name, ...
        'kf_outdir', config.output_dir);

    switch mode_name
        case 'bias'
            overrides.est_prm.stime = config.bias_start_time;
            overrides.est_prm.etime = config.bias_end_time;
            overrides.est_prm.bias.skip_epochs = config.bias_skip_epochs;
            overrides.est_prm.save.bias_enable = 1;
            overrides.est_prm.save.bias_filename = output_filename;
            overrides.est_prm.save.kf_enable = 0;
            overrides.bias = [0; 0; 0];
            overrides.biasmode = 1;
            overrides.satcomb_mode = 1;

        case 'run'
            overrides.est_prm.stime = config.run_start_time;
            overrides.est_prm.etime = config.run_end_time;
            overrides.est_prm.save.bias_enable = 0;
            overrides.est_prm.save.kf_enable = 1;
            overrides.est_prm.save.kf_filename = output_filename;
            overrides.bias = bias_vec(:);
            overrides.biasmode = 0;
            overrides.satcomb_mode = 0;

        otherwise
            error('Unknown mode: %s', mode_name);
    end
end

function S = demoSummaryRow(condition, method, err, KF_table)
    en_err = hypot(err(:,1), err(:,2));
    S = table( ...
        condition, method, size(err,1), ...
        sqrt(mean(err(:,1).^2, 'omitnan')), ...
        sqrt(mean(err(:,2).^2, 'omitnan')), ...
        sqrt(mean(err(:,3).^2, 'omitnan')), ...
        sqrt(mean(sum(err(:,1:2).^2, 2), 'omitnan')), ...
        en_err(end), ...
        mean(KF_table.C1_sat_count, 'omitnan'), ...
        mean(KF_table.C2_sat_count, 'omitnan'), ...
        mean(KF_table.L1_sat_count, 'omitnan'), ...
        mean(KF_table.L2_sat_count, 'omitnan'), ...
        'VariableNames', { ...
            'condition','method','valid_epoch_count', ...
            'RMS_E_m','RMS_N_m','RMS_U_m','RMS_EN_m','final_EN_error_m', ...
            'mean_C1_sat_count','mean_C2_sat_count','mean_L1_sat_count','mean_L2_sat_count'});
end

function aligned = demoAlignOrigin(enu)
    if isempty(enu)
        aligned = enu;
        return
    end
    aligned = enu - enu(1,:);
end

function drawValueFlowchart()
    fig = figure('Color','w','Position',[100 100 1000 520]);
    ax = axes(fig);
    axis(ax, [0 10 0 6])
    axis(ax, 'off')
    hold(ax, 'on')

    drawBox(ax, [0.6 4.3 1.7 0.8], "run_*.m" + newline + "入口");
    drawBox(ax, [3.0 4.3 1.7 0.8], "experiment_*.m" + newline + "spec");
    drawBox(ax, [5.4 4.3 1.7 0.8], "make_config" + newline + "config");
    drawBox(ax, [7.8 4.3 1.7 0.8], "conditions" + newline + "normal/block");

    drawBox(ax, [2.0 2.3 1.9 0.8], "buildOverrides" + newline + "main_mix_overrides");
    drawBox(ax, [4.6 2.3 1.7 0.8], "Main_mix" + newline + "bias/KF CSV");
    drawBox(ax, [7.0 2.3 1.8 0.8], "DataCompare" + newline + "差分/RMS");

    drawBox(ax, [2.0 0.7 1.8 0.7], "PPSSSD" + newline + "衛星除去");
    drawBox(ax, [4.8 0.7 1.8 0.7], "xyz2enu" + newline + "座標変換");
    drawBox(ax, [7.4 0.7 1.8 0.7], "CSV/table" + newline + "保存結果");

    drawArrow(ax, [2.3 4.7], [3.0 4.7]);
    drawArrow(ax, [4.7 4.7], [5.4 4.7]);
    drawArrow(ax, [7.1 4.7], [7.8 4.7]);
    drawArrow(ax, [8.6 4.3], [3.0 3.1]);
    drawArrow(ax, [3.9 2.7], [4.6 2.7]);
    drawArrow(ax, [6.3 2.7], [7.0 2.7]);
    drawArrow(ax, [5.2 2.3], [2.9 1.4]);
    drawArrow(ax, [5.5 2.3], [5.7 1.4]);
    drawArrow(ax, [7.9 2.3], [8.3 1.4]);

    text(ax, 5, 5.75, "run_comparison の値の流れ", ...
        'HorizontalAlignment','center','FontSize',16,'FontWeight','bold');
end

function drawBox(ax, rect, label)
    rectangle(ax, 'Position', rect, 'Curvature', 0.05, ...
        'FaceColor', [0.90 0.95 1.00], 'EdgeColor', [0.20 0.30 0.40], 'LineWidth', 1.2);
    text(ax, rect(1)+rect(3)/2, rect(2)+rect(4)/2, label, ...
        'HorizontalAlignment','center','VerticalAlignment','middle', ...
        'FontSize',10,'Interpreter','none');
end

function drawArrow(ax, p1, p2)
    annotation(ax.Parent, 'arrow', ...
        normalizeX(ax, [p1(1), p2(1)]), ...
        normalizeY(ax, [p1(2), p2(2)]), ...
        'Color', [0.15 0.15 0.15], 'LineWidth', 1.1);
end

function x = normalizeX(ax, xdata)
    xl = xlim(ax);
    pos = ax.Position;
    x = pos(1) + (xdata - xl(1)) / diff(xl) * pos(3);
end

function y = normalizeY(ax, ydata)
    yl = ylim(ax);
    pos = ax.Position;
    y = pos(2) + (ydata - yl(1)) / diff(yl) * pos(4);
end

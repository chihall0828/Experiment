function config = experiment_20260525_1()
%EXPERIMENT_20260525_1 Minimal settings for the 2026/05/25 dataset.

spec.dataset_id = '20260525_1';
spec.filename_style = 'compact';

spec.bias_start_time = '2026/05/25/11/36/49';
spec.bias_end_time = '2026/05/25/11/39/49';
spec.run_start_time = '2026/05/25/11/39/50';
spec.run_end_time = '2026/05/25/11/47/10';
spec.bias_skip_epochs = 60;

% ===== R setting tag =====
% r_tagは，R設定をファイル名やフォルダ名に入れるための文字列
% 例：
%     R42 は対角4，非対角2
%     R10 は対角1，非対角0
r_tag = 'R10';

% Rの係数をここでまとめて設定する
% この２つの値だけを変えれば，R設定を切り替えられる
r_diag_coeff = 1;
r_offdiag_coeff = 0;

% Main_mix.mへ渡すR設定
spec.R.diff_diag_coeff = r_diag_coeff;

% Main_mix.mへ渡すR設定
spec.R.diff_diag_coeff = r_diag_coeff;
spec.R.diff_offdiag_coeff = r_offdiag_coeff;

% 出力先フォルダをR設定ごとに分ける
% fullfileは，OSに合った区切り文字でパスを作る関数
% 例：Data\20260525_1_R42
spec.output_dir = fullfile('Data', [spec.dataset_id '_' r_tag]);

% 保存ファイル名にもRタグを入れる
% %s には condition_name が入る
% 例：20260525_1_R42KF_result_ENU_block_az0_160_ele70.csv
spec.bias_filename_template = [spec.dataset_id '_' r_tag 'Bias_%s'];
spec.kf_filename_template = [spec.dataset_id '_' r_tag 'KF_result_ENU_%s'];

% 比較CSVの保存名をR設定ごとに分ける
spec.comparison_timeseries_filename = [spec.dataset_id '_' r_tag 'Comparison_timeseries.csv'];
spec.comparison_origin_aligned_timeseries_filename = ...
    [spec.dataset_id '_' r_tag 'Comparison_origin_aligned_timeseries.csv'];
spec.comparison_origin_aligned_timeseries_mat_filename = ...
    [spec.dataset_id '_' r_tag 'Comparison_origin_aligned_timeseries.mat'];
spec.comparison_summary_filename = [spec.dataset_id '_' r_tag 'Comparison_summary.csv'];
spec.comparison_origin_aligned_summary_filename = ...
    [spec.dataset_id '_' r_tag 'Comparison_origin_aligned_summary.csv'];

% R設定ごとの結果フォルダを表にまとめる
% tableは，列名つきの表データを作る関数
if false
runs = table( ...
    ["R42"; "R10"], ...
    ["Data\20260525_1_R42"; "Data\20260525_1_R10"], ...
    ["20260525_1_R42Comparison_summary.csv"; "20260525_1_R10Comparison_summary.csv"], ...
    'VariableNames',{'R_tag','output_dir','summary_file'});

% 各R設定のsummaryを入れるためのcell配列
% cellは，中身のサイズが違うデータを一次的に入れられる箱
summary_parts = cell(height(runs), 1);

for i = 1:height(runs)
    % fullfileはフォルダ名とファイル名をつないでパスを作る
    summary_parts = fullfile(runs.output_dir(i), runs.summary_file(i));

    % readtabelはCSVをtableとして読み込む
    S = readtable(summary_parts);

    % どのR設定の結果か分かるように列を追加する
    S.R_tag = repmat(runs.R_tag(i), height(S), 1);

    % cellに１つずつ保存
    summary_parts{i} = S;
end

% vertcatはtableを縦方向に結合する関数
all_R_summary = vertcat(summary_parts{:});
end

spec.block_ranges = [
    0 60 70
    60 120 70
    0 160 70
];

% Each row is [az_min az_max ele_max min_keep seed].
% mode='uniform' removes satellites evenly while using the sector range
% only to decide how many satellites should be removed.
spec.uniform_ranges = [
    0 60 70 3 1
    60 120 70 3 1
    0 160 70 3 1
];

spec.compare_enable = true;
spec.save_plots = true;
spec.save_origin_aligned_plots = true;
spec.plot_formats = {'png', 'fig'};

config = make_positioning_config(spec);
end

if exist('data_compare_config','var')
    data_compare_config_input = data_compare_config;
else
    data_compare_config_input = struct();
end

clearvars -except data_compare_config_input
clc

script_dir = fileparts(mfilename('fullpath'));
root_dir = fileparts(script_dir);

default_rel_file = fullfile( ...
    'D:\2025\strawberry_experiment\relative_study_20260520\GritZ_relative_matlab_final-main_study\Data\20260520', ...
    '20260520Relative_result_ENU.csv');

kf_dir = makeAbsolutePath(configValue(data_compare_config_input, 'kf_dir', fullfile(root_dir, 'Data', '20260520')), root_dir);
rel_file = makeAbsolutePath(configValue(data_compare_config_input, 'rel_file', default_rel_file), root_dir);
conditions = string(configValue(data_compare_config_input, 'conditions', ["normal"; "block_az60_120_ele85"; "block_az120_240_ele85"]));
conditions = conditions(:);
methods = ["KF_corrected"; "KF_no_bias"; "Single"];
kf_file_template = char(configValue(data_compare_config_input, 'kf_file_template', '20260520KF_result_ENU_%s.csv'));
timeseries_filename = char(configValue(data_compare_config_input, 'timeseries_filename', '20260520Comparison_timeseries.csv'));
origin_aligned_timeseries_filename = char(configValue( ...
    data_compare_config_input, 'origin_aligned_timeseries_filename', ...
    '20260520Comparison_origin_aligned_timeseries.csv'));
origin_aligned_timeseries_mat_filename = char(configValue( ...
    data_compare_config_input, 'origin_aligned_timeseries_mat_filename', ...
    '20260520Comparison_origin_aligned_timeseries.mat'));
summary_filename = char(configValue(data_compare_config_input, 'summary_filename', '20260520Comparison_summary.csv'));
summary_origin_aligned_filename = char(configValue(data_compare_config_input, 'summary_origin_aligned_filename', '20260520Comparison_origin_aligned_summary.csv'));

% ===== Plot save switch =====
save_plots = configValue(data_compare_config_input, 'save_plots', true);                         % true: save plots, false: CSV only
save_origin_aligned_plots = configValue(data_compare_config_input, 'save_origin_aligned_plots', true);          % true: also save plots aligned at each first epoch
plot_formats = configValue(data_compare_config_input, 'plot_formats', {'png', 'fig'});             % supported: 'png', 'fig'
plot_dir = makeAbsolutePath(configValue(data_compare_config_input, 'plot_dir', fullfile(kf_dir, 'plots')), root_dir);
origin_aligned_plot_dir = fullfile(plot_dir, 'origin_aligned');

if save_plots && ~exist(plot_dir, 'dir')
    mkdir(plot_dir);
end
if save_plots && save_origin_aligned_plots && ~exist(origin_aligned_plot_dir, 'dir')
    mkdir(origin_aligned_plot_dir);
end

REL = readtable(rel_file);

fix_enu = [REL.fix_E_rov_m, REL.fix_N_rov_m, REL.fix_U_rov_m];
float_enu = [REL.float_E_rov_m, REL.float_N_rov_m, REL.float_U_rov_m];
valid_fix = all(~isnan(fix_enu), 2);
rel_enu_all = float_enu;
rel_enu_all(valid_fix,:) = fix_enu(valid_fix,:);

timeseries_parts = cell(numel(conditions), 1);
timeseries_origin_aligned_parts = cell(numel(conditions), 1);
summary_parts = cell(numel(conditions) * numel(methods), 1);
summary_origin_aligned_parts = cell(numel(conditions) * numel(methods), 1);
summary_idx = 0;
summary_origin_aligned_idx = 0;

for i = 1:numel(conditions)
    condition = conditions(i);
    kf_file = fullfile(kf_dir, sprintf(kf_file_template, char(condition)));
    if ~exist(kf_file, 'file')
        error('KF result file not found: %s', kf_file);
    end

    KF = readtable(kf_file);

    kf_enu = getEnu(KF, 'KF');
    kf_nobias_enu = getEnu(KF, 'KF_nobias');
    single_enu = getEnu(KF, 'Single');

    % 今回の相対測位CSVのepochは541始まり，Main_mixのepochは1始まり
    % epoch番号そのものは一致しないため，ここでは先頭行から順番に対応させる
    % Use matching epoch numbers when possible.
    % If KF and Relative use different epoch numbering, use row order instead.
    has_epoch = ismember('epoch', KF.Properties.VariableNames) && ...
        ismember('epoch', REL.Properties.VariableNames);
    use_epoch_match = false;

    if has_epoch
        [common_epoch, idx_kf, idx_rel] = intersect(KF.epoch, REL.epoch);
        use_epoch_match = ~isempty(common_epoch);
    end

    if ~use_epoch_match
        rel_start_idx = 1;
        if height(REL) == height(KF) + 1
            rel_start_idx = 2;
        end

        N = min([height(REL) - rel_start_idx + 1, height(KF), size(kf_enu,1), size(kf_nobias_enu,1), size(single_enu,1)]);
        idx_kf = (1:N)';
        idx_rel = (rel_start_idx:(rel_start_idx + N - 1))';
        if has_epoch
            fprintf(['No common epoch numbers for %s. ', ...
                'Using row-order alignment: KF epoch %g-%g, REL epoch %g-%g, REL start row %d.\n'], ...
                char(condition), min(KF.epoch), max(KF.epoch), min(REL.epoch), max(REL.epoch), rel_start_idx);
        end
    end

    rel_enu = rel_enu_all(idx_rel,:);
    kf_enu = kf_enu(idx_kf,:);
    kf_nobias_enu = kf_nobias_enu(idx_kf,:);
    single_enu = single_enu(idx_kf,:);

    epoch = optionalVar(KF, 'epoch', idx_kf);
    rel_epoch = optionalVar(REL, 'epoch', idx_rel);
    rel_time_s = optionalVar(REL, 'time_s', idx_rel);
    c1_count = optionalVar(KF, 'C1_sat_count', idx_kf);
    c2_count = optionalVar(KF, 'C2_sat_count', idx_kf);
    l1_count = optionalVar(KF, 'L1_sat_count', idx_kf);
    l2_count = optionalVar(KF, 'L2_sat_count', idx_kf);
    ref_sat = optionalVar(KF, 'ref_sat', idx_kf);

    % R係数をKF結果CSVから読む
    % optionalVarは，列が存在すればその列を取り出し，
    % なければNaN列を作る関数
    R_diag_coeff = optionalVar(KF, 'R_diff_diag_coeff', idx_kf);
    R_offdiag_coeff = optionalVar(KF, 'R_diff_offdiag_coeff', idx_kf);

    % condition名から除去方式を判定する
    % startsWithは，文字列が指定文字で始まるかを判定する関数
    condition_text = string(condition);

    if condition_text == "normal"
        removal_mode = "normal";
    elseif startsWith(condition_text, "block")
        removal_mode = "sector";
    elseif startsWith(condition_text, "uniform")
        removal_mode = "uniform";
    else
        removal_mode = "unknown";
    end

    % tableに入れるため，各epoch数と同じ行数に増やす
    % repmatは，同じ値を指定回数だけ繰り返す関数
    removal_mode_col = repmat(removal_mode, numel(idx_kf), 1);

    valid = all(~isnan(rel_enu), 2) & ...
        all(~isnan(kf_enu), 2) & ...
        all(~isnan(kf_nobias_enu), 2) & ...
        all(~isnan(single_enu), 2);

    rel_enu = rel_enu(valid,:);
    kf_enu = kf_enu(valid,:);
    kf_nobias_enu = kf_nobias_enu(valid,:);
    single_enu = single_enu(valid,:);
    epoch = epoch(valid);
    rel_epoch = rel_epoch(valid);
    rel_time_s = rel_time_s(valid);
    c1_count = c1_count(valid);
    c2_count = c2_count(valid);
    l1_count = l1_count(valid);
    l2_count = l2_count(valid);
    ref_sat = ref_sat(valid);

    R_diag_coeff = R_diag_coeff(valid);
    R_offdiag_coeff = R_offdiag_coeff(valid);
    removal_mode_col = removal_mode_col(valid);

    err_kf = kf_enu - rel_enu;
    err_nobias = kf_nobias_enu - rel_enu;
    err_single = single_enu - rel_enu;

    en_err_kf = hypot(err_kf(:,1), err_kf(:,2));
    en_err_nobias = hypot(err_nobias(:,1), err_nobias(:,2));
    en_err_single = hypot(err_single(:,1), err_single(:,2));

    rel_enu_origin = alignOrigin(rel_enu);
    kf_enu_origin = alignOrigin(kf_enu);
    kf_nobias_enu_origin = alignOrigin(kf_nobias_enu);
    single_enu_origin = alignOrigin(single_enu);

    err_kf_origin = kf_enu_origin - rel_enu_origin;
    err_nobias_origin = kf_nobias_enu_origin - rel_enu_origin;
    err_single_origin = single_enu_origin - rel_enu_origin;

    en_err_kf_origin = hypot(err_kf_origin(:,1), err_kf_origin(:,2));
    en_err_nobias_origin = hypot(err_nobias_origin(:,1), err_nobias_origin(:,2));
    en_err_single_origin = hypot(err_single_origin(:,1), err_single_origin(:,2));

    condition_col = repmat(condition, numel(epoch), 1);
    timeseries_parts{i} = table( ...
        condition_col, removal_mode_col, R_diag_coeff, R_offdiag_coeff,epoch, rel_epoch, rel_time_s, ...
        rel_enu(:,1), rel_enu(:,2), rel_enu(:,3), ...
        kf_enu(:,1), kf_enu(:,2), kf_enu(:,3), ...
        kf_nobias_enu(:,1), kf_nobias_enu(:,2), kf_nobias_enu(:,3), ...
        single_enu(:,1), single_enu(:,2), single_enu(:,3), ...
        err_kf(:,1), err_kf(:,2), err_kf(:,3), en_err_kf, ...
        err_nobias(:,1), err_nobias(:,2), err_nobias(:,3), en_err_nobias, ...
        err_single(:,1), err_single(:,2), err_single(:,3), en_err_single, ...
        c1_count, c2_count, l1_count, l2_count, ref_sat, ...
        'VariableNames', { ...
            'condition','removal_mode','R_diff_diag_coeff','R_diff_offdiag_coeff','epoch','relative_epoch','relative_time_s', ...
            'Relative_E_m','Relative_N_m','Relative_U_m', ...
            'KF_E_m','KF_N_m','KF_U_m', ...
            'KF_nobias_E_m','KF_nobias_N_m','KF_nobias_U_m', ...
            'Single_E_m','Single_N_m','Single_U_m', ...
            'KF_error_E_m','KF_error_N_m','KF_error_U_m','KF_error_EN_m', ...
            'KF_nobias_error_E_m','KF_nobias_error_N_m','KF_nobias_error_U_m','KF_nobias_error_EN_m', ...
            'Single_error_E_m','Single_error_N_m','Single_error_U_m','Single_error_EN_m', ...
            'C1_sat_count','C2_sat_count','L1_sat_count','L2_sat_count','ref_sat'} ...
    );

    timeseries_origin_aligned_parts{i} = table( ...
        condition_col, removal_mode_col, R_diag_coeff, R_offdiag_coeff, epoch, rel_epoch, rel_time_s, ...
        rel_enu_origin(:,1), rel_enu_origin(:,2), rel_enu_origin(:,3), ...
        kf_enu_origin(:,1), kf_enu_origin(:,2), kf_enu_origin(:,3), ...
        kf_nobias_enu_origin(:,1), kf_nobias_enu_origin(:,2), kf_nobias_enu_origin(:,3), ...
        single_enu_origin(:,1), single_enu_origin(:,2), single_enu_origin(:,3), ...
        err_kf_origin(:,1), err_kf_origin(:,2), err_kf_origin(:,3), en_err_kf_origin, ...
        err_nobias_origin(:,1), err_nobias_origin(:,2), err_nobias_origin(:,3), en_err_nobias_origin, ...
        err_single_origin(:,1), err_single_origin(:,2), err_single_origin(:,3), en_err_single_origin, ...
        c1_count, c2_count, l1_count, l2_count, ref_sat, ...
        'VariableNames', { ...
            'condition','removal_mode','R_diff_diag_coeff','R_diff_offdiag_coeff','epoch','relative_epoch','relative_time_s', ...
            'Relative_E_origin_m','Relative_N_origin_m','Relative_U_origin_m', ...
            'KF_E_origin_m','KF_N_origin_m','KF_U_origin_m', ...
            'KF_nobias_E_origin_m','KF_nobias_N_origin_m','KF_nobias_U_origin_m', ...
            'Single_E_origin_m','Single_N_origin_m','Single_U_origin_m', ...
            'KF_error_E_origin_m','KF_error_N_origin_m','KF_error_U_origin_m','KF_error_EN_origin_m', ...
            'KF_nobias_error_E_origin_m','KF_nobias_error_N_origin_m','KF_nobias_error_U_origin_m','KF_nobias_error_EN_origin_m', ...
            'Single_error_E_origin_m','Single_error_N_origin_m','Single_error_U_origin_m','Single_error_EN_origin_m', ...
            'C1_sat_count','C2_sat_count','L1_sat_count','L2_sat_count','ref_sat'} ...
    );

    summary_idx = summary_idx + 1;
    summary_parts{summary_idx} = summaryRow(condition, "KF_corrected", err_kf, c1_count, c2_count, l1_count, l2_count);
    summary_idx = summary_idx + 1;
    summary_parts{summary_idx} = summaryRow(condition, "KF_no_bias", err_nobias, c1_count, c2_count, l1_count, l2_count);
    summary_idx = summary_idx + 1;
    summary_parts{summary_idx} = summaryRow(condition, "Single", err_single, c1_count, c2_count, l1_count, l2_count);

    summary_origin_aligned_idx = summary_origin_aligned_idx + 1;
    summary_origin_aligned_parts{summary_origin_aligned_idx} = summaryRow(condition, "KF_corrected", err_kf_origin, c1_count, c2_count, l1_count, l2_count);
    summary_origin_aligned_idx = summary_origin_aligned_idx + 1;
    summary_origin_aligned_parts{summary_origin_aligned_idx} = summaryRow(condition, "KF_no_bias", err_nobias_origin, c1_count, c2_count, l1_count, l2_count);
    summary_origin_aligned_idx = summary_origin_aligned_idx + 1;
    summary_origin_aligned_parts{summary_origin_aligned_idx} = summaryRow(condition, "Single", err_single_origin, c1_count, c2_count, l1_count, l2_count);

    if save_plots
        saveConditionPlots( ...
            plot_dir, plot_formats, condition, epoch, ...
            rel_enu, kf_enu, kf_nobias_enu, single_enu, ...
            en_err_kf, en_err_nobias, en_err_single, ...
            c1_count, c2_count, l1_count, l2_count);

        if save_origin_aligned_plots
            saveConditionPlots( ...
                origin_aligned_plot_dir, plot_formats, condition, epoch, ...
                rel_enu_origin, kf_enu_origin, kf_nobias_enu_origin, single_enu_origin, ...
                en_err_kf_origin, en_err_nobias_origin, en_err_single_origin, ...
                c1_count, c2_count, l1_count, l2_count, ...
                ' origin aligned', '_origin_aligned');
        end
    end
end

timeseries_table = vertcat(timeseries_parts{:});
origin_aligned_timeseries_table = vertcat(timeseries_origin_aligned_parts{:});
summary_table = vertcat(summary_parts{:});

% normal条件のSingleだけを，①単独測位として採用する
is_single_normal = summary_table.condition == "normal" & ...
    summary_table.method == "Single";

% 各条件のKF_correctedを，②～③ Main_mix結果として採用する
is_kf_corrected = summary_table.method == "KF_corrected";

% 4結果比較用のsummary
% 実際には，条件が3つなら
% Single normal + KF normal + KF block + KF uniform の4種類になる
summary_four_results = summary_table(is_single_normal | is_kf_corrected, :);

% writetableはtableをCSVとして保存する関数
writetable(summary_four_results, fullfile(kf_dir, 'Comparison_4results_summary.csv'));

summary_origin_aligned_table = vertcat(summary_origin_aligned_parts{:});

timeseries_file = fullfile(kf_dir, timeseries_filename);
origin_aligned_timeseries_file = fullfile(kf_dir, origin_aligned_timeseries_filename);
origin_aligned_timeseries_mat_file = fullfile(kf_dir, origin_aligned_timeseries_mat_filename);
summary_file = fullfile(kf_dir, summary_filename);
summary_origin_aligned_file = fullfile(kf_dir, summary_origin_aligned_filename);

origin_aligned_metadata = struct();
origin_aligned_metadata.format_version = 1;
origin_aligned_metadata.coordinate_system = 'ENU';
origin_aligned_metadata.alignment_method = ...
    'Each trajectory is shifted by its first valid synchronized epoch';
origin_aligned_metadata.alignment_equation = 'aligned = enu - enu(1,:)';
origin_aligned_metadata.conditions = conditions;
origin_aligned_metadata.relative_file = rel_file;
origin_aligned_metadata.kf_directory = kf_dir;
origin_aligned_metadata.kf_file_template = kf_file_template;
origin_aligned_metadata.csv_filename = origin_aligned_timeseries_filename;
origin_aligned_metadata.mat_filename = origin_aligned_timeseries_mat_filename;

writetable(timeseries_table, timeseries_file);
writetable(origin_aligned_timeseries_table, origin_aligned_timeseries_file);
save(origin_aligned_timeseries_mat_file, ...
    'origin_aligned_timeseries_table', 'origin_aligned_metadata', '-v7');
writetable(summary_table, summary_file);
writetable(summary_origin_aligned_table, summary_origin_aligned_file);

fprintf('Comparison timeseries saved: %s\n', timeseries_file);
fprintf('Origin-aligned comparison timeseries saved: %s\n', origin_aligned_timeseries_file);
fprintf('Origin-aligned comparison MAT saved: %s\n', origin_aligned_timeseries_mat_file);
fprintf('Comparison summary saved: %s\n', summary_file);
fprintf('Origin-aligned comparison summary saved: %s\n', summary_origin_aligned_file);

if save_plots
    saveSummaryPlots(plot_dir, plot_formats, summary_table, 'summary_RMS_E', 'RMS E comparison', 'RMS_E_m', 'RMS E [m]');
    saveSummaryPlots(plot_dir, plot_formats, summary_table, 'summary_RMS_N', 'RMS N comparison', 'RMS_N_m', 'RMS N [m]');
    saveSummaryPlots(plot_dir, plot_formats, summary_table, 'summary_RMS_U', 'RMS U comparison', 'RMS_U_m', 'RMS U [m]');
    saveSummaryPlots(plot_dir, plot_formats, summary_table, 'summary_RMS_EN', 'RMS EN comparison', 'RMS_EN_m', 'RMS EN [m]');
    saveSummaryPlots(plot_dir, plot_formats, summary_table, 'summary_final_EN_error', 'Final EN error comparison', 'final_EN_error_m', 'Final EN error [m]');
    saveSatelliteSummaryPlot(plot_dir, plot_formats, summary_table, 'summary_satellite_count', 'Remaining satellite count summary');
    if save_origin_aligned_plots
        saveSummaryPlots(origin_aligned_plot_dir, plot_formats, summary_origin_aligned_table, ...
            'summary_RMS_E_origin_aligned', 'RMS E comparison (origin aligned)', 'RMS_E_m', 'RMS E [m]');
        saveSummaryPlots(origin_aligned_plot_dir, plot_formats, summary_origin_aligned_table, ...
            'summary_RMS_N_origin_aligned', 'RMS N comparison (origin aligned)', 'RMS_N_m', 'RMS N [m]');
        saveSummaryPlots(origin_aligned_plot_dir, plot_formats, summary_origin_aligned_table, ...
            'summary_RMS_U_origin_aligned', 'RMS U comparison (origin aligned)', 'RMS_U_m', 'RMS U [m]');
        saveSummaryPlots(origin_aligned_plot_dir, plot_formats, summary_origin_aligned_table, ...
            'summary_RMS_EN_origin_aligned', 'RMS EN comparison (origin aligned)', 'RMS_EN_m', 'RMS EN [m]');
        saveSummaryPlots(origin_aligned_plot_dir, plot_formats, summary_origin_aligned_table, ...
            'summary_final_EN_error_origin_aligned', 'Final EN error comparison (origin aligned)', 'final_EN_error_m', 'Final EN error [m]');
        saveSatelliteSummaryPlot(origin_aligned_plot_dir, plot_formats, summary_origin_aligned_table, ...
            'summary_satellite_count_origin_aligned', 'Remaining satellite count summary (origin aligned)');
    end
    fprintf('Comparison plots saved: %s\n', plot_dir);
    if save_origin_aligned_plots
        fprintf('Origin-aligned comparison plots saved: %s\n', origin_aligned_plot_dir);
    end
end

disp(summary_table);
disp(summary_origin_aligned_table);

function enu = getEnu(T, prefix)
    names = T.Properties.VariableNames;
    candidates = {
        {sprintf('%s_E_m', prefix), sprintf('%s_N_m', prefix), sprintf('%s_U_m', prefix)}
        {'E_m', 'N_m', 'U_m'}
    };

    for k = 1:numel(candidates)
        cols = candidates{k};
        if all(ismember(cols, names))
            enu = [T.(cols{1}), T.(cols{2}), T.(cols{3})];
            return
        end
    end

    error('ENU columns for %s were not found.', prefix);
end

function values = optionalVar(T, name, row_idx)
    if isscalar(row_idx)
        row_idx = (1:row_idx)';
    else
        row_idx = row_idx(:);
    end

    if ismember(name, T.Properties.VariableNames)
        values = T.(name)(row_idx);
    else
        values = NaN(numel(row_idx), 1);
    end
end

function value = configValue(config, name, default_value)
    if isstruct(config) && isfield(config, name) && ~isempty(config.(name))
        value = config.(name);
    else
        value = default_value;
    end
end

function path_out = makeAbsolutePath(path_in, root_dir)
    if isstring(path_in)
        path_in = char(path_in);
    end

    if isempty(path_in) || isAbsolutePath(path_in)
        path_out = path_in;
    else
        path_out = fullfile(root_dir, path_in);
    end
end

function tf = isAbsolutePath(path_in)
    if isstring(path_in)
        path_in = char(path_in);
    end

    tf = startsWith(path_in, filesep) || ...
        (~isempty(regexp(path_in, '^[A-Za-z]:[\\/]', 'once')));
end

function aligned = alignOrigin(enu)
    if isempty(enu)
        aligned = enu;
        return
    end

    aligned = enu - enu(1,:);
end

function S = summaryRow(condition, method, err, c1_count, c2_count, l1_count, l2_count)
    en_err = hypot(err(:,1), err(:,2));
    if isempty(en_err)
        final_en = NaN;
    else
        final_en = en_err(end);
    end

    [c1_mean, c1_min, c1_max] = countStats(c1_count);
    [c2_mean, c2_min, c2_max] = countStats(c2_count);
    [l1_mean, l1_min, l1_max] = countStats(l1_count);
    [l2_mean, l2_min, l2_max] = countStats(l2_count);

    S = table( ...
        condition, method, size(err,1), ...
        sqrt(mean(err(:,1).^2, 'omitnan')), ...
        sqrt(mean(err(:,2).^2, 'omitnan')), ...
        sqrt(mean(err(:,3).^2, 'omitnan')), ...
        sqrt(mean(sum(err(:,1:2).^2, 2), 'omitnan')), ...
        final_en, ...
        c1_mean, c2_mean, l1_mean, l2_mean, ...
        c1_min, c2_min, l1_min, l2_min, ...
        c1_max, c2_max, l1_max, l2_max, ...
        'VariableNames', { ...
            'condition','method','valid_epoch_count', ...
            'RMS_E_m','RMS_N_m','RMS_U_m','RMS_EN_m','final_EN_error_m', ...
            'mean_C1_sat_count','mean_C2_sat_count','mean_L1_sat_count','mean_L2_sat_count', ...
            'min_C1_sat_count','min_C2_sat_count','min_L1_sat_count','min_L2_sat_count', ...
            'max_C1_sat_count','max_C2_sat_count','max_L1_sat_count','max_L2_sat_count'} ...
    );
end

function saveConditionPlots(plot_dir, plot_formats, condition, epoch, rel_enu, kf_enu, kf_nobias_enu, single_enu, en_err_kf, en_err_nobias, en_err_single, c1_count, c2_count, l1_count, l2_count, title_suffix, file_suffix)

% ===== フォントサイズ設定 =====
FONT_AXIS   = 20;                                                          % 軸ラベル
FONT_TITLE  = 22;                                                          % タイトル
FONT_TICK   = 18;                                                          % 目盛り
FONT_LEGEND = 18;                                                          % 凡例

    if nargin < 16
        title_suffix = '';
    end
    if nargin < 17
        file_suffix = '';
    end

    condition_name = char(condition);
    title_name = [condition_name title_suffix];
    file_prefix = [safeFileName(condition_name) file_suffix];
    sat_count_text = satelliteCountText(c1_count, c2_count, l1_count, l2_count);

    fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1000 820]);
    createMainPlotAxes(fig);
    plot(rel_enu(:,1), rel_enu(:,2), 'LineWidth', 1.8)
    hold on
    plot(kf_enu(:,1), kf_enu(:,2), 'LineWidth', 1.4)
    plot(kf_nobias_enu(:,1), kf_nobias_enu(:,2), 'LineWidth', 1.4)
    plot(single_enu(:,1), single_enu(:,2), 'LineWidth', 1.4)
    scatter(rel_enu(1,1), rel_enu(1,2), 60, 'filled')
    scatter(rel_enu(end,1), rel_enu(end,2), 60, 'filled')
    xlabel('E [m]','FontSize',FONT_AXIS)
    ylabel('N [m]','FontSize',FONT_AXIS)
    title(sprintf('%s EN plane comparison', title_name), 'Interpreter', 'none','FontSize',FONT_TITLE)
    legend('Relative', 'KF corrected', 'KF no bias', 'Single', 'Start', 'End', 'Location', 'best','FontSize',FONT_LEGEND)
    ax = gca;
    ax.FontSize = FONT_TICK;
    axis equal
    grid on
    addSatelliteCountPanel(fig, sat_count_text);
    savePlot(fig, plot_dir, [file_prefix '_EN_plane'], plot_formats);
    close(fig)

    axis_names = {'E', 'N', 'U'};
    for axis_i = 1:3
        fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1100 820]);
        createMainPlotAxes(fig);
        plot(epoch, rel_enu(:,axis_i), 'LineWidth', 1.8)
        hold on
        plot(epoch, kf_enu(:,axis_i), 'LineWidth', 1.4)
        plot(epoch, kf_nobias_enu(:,axis_i), 'LineWidth', 1.4)
        plot(epoch, single_enu(:,axis_i), 'LineWidth', 1.4)
        xlabel('epoch [s]','FontSize',FONT_AXIS)
        ylabel(sprintf('%s [m]', axis_names{axis_i}),'FontSize',FONT_AXIS)
        title(sprintf('%s %s time series', title_name, axis_names{axis_i}), 'Interpreter', 'none','FontSize',FONT_TITLE)
        legend('Relative', 'KF corrected', 'KF no bias', 'Single', 'Location', 'best','FontSize',FONT_LEGEND)
        ax = gca;
        ax.FontSize = FONT_TICK;
        grid on
        addSatelliteCountPanel(fig, sat_count_text);
        savePlot(fig, plot_dir, sprintf('%s_%s_timeseries', file_prefix, axis_names{axis_i}), plot_formats);
        close(fig)
    end

    fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1100 820]);
    createMainPlotAxes(fig);
    plot(epoch, en_err_kf, 'LineWidth', 1.6)
    hold on
    plot(epoch, en_err_nobias, 'LineWidth', 1.6)
    plot(epoch, en_err_single, 'LineWidth', 1.6)
    xlabel('epoch [s]','FontSize',FONT_AXIS)
    ylabel('EN error norm [m]','FontSize',FONT_AXIS)
    title(sprintf('%s EN error norm vs Relative', title_name), 'Interpreter', 'none','FontSize',FONT_TITLE)
    legend('KF corrected', 'KF no bias', 'Single', 'Location', 'best','FontSize',FONT_LEGEND)
    ax = gca;
    ax.FontSize = FONT_TICK;
    grid on
    addSatelliteCountPanel(fig, sat_count_text);
    savePlot(fig, plot_dir, [file_prefix '_EN_error'], plot_formats);
    close(fig)

    fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1100 820]);
    createMainPlotAxes(fig);
    plot(epoch, c1_count, 'LineWidth', 1.5)
    hold on
    plot(epoch, c2_count, 'LineWidth', 1.5)
    plot(epoch, l1_count, 'LineWidth', 1.5)
    plot(epoch, l2_count, 'LineWidth', 1.5)
    xlabel('epoch [s]','FontSize',FONT_AXIS)
    ylabel('satellite count','FontSize',FONT_AXIS)
    title(sprintf('%s satellite count', title_name), 'Interpreter', 'none','FontSize',FONT_TITLE)
    legend('C1', 'C2', 'L1', 'L2', 'Location', 'best','FontSize',FONT_LEGEND)
    ax = gca;
    ax.FontSize = FONT_TICK;
    grid on
    addSatelliteCountPanel(fig, sat_count_text);
    savePlot(fig, plot_dir, [file_prefix '_satellite_count'], plot_formats);
    close(fig)
end

function ax = createMainPlotAxes(fig)
    ax = axes('Parent', fig, 'Units', 'normalized', 'Position', [0.10 0.38 0.84 0.51]);
end

function addSatelliteCountPanel(fig, sat_count_text)
    panel_ax = axes('Parent', fig, 'Units', 'normalized', 'Position', [0.10 0.05 0.84 0.20]);
    axis(panel_ax, 'off')
    text(panel_ax, 0.01, 0.82, sat_count_text, ...
        'Units', 'normalized', ...
        'Interpreter', 'none', ...
        'FontSize', 12, ...
        'VerticalAlignment', 'top', ...
        'HorizontalAlignment', 'left');
end

function text_out = satelliteCountText(c1_count, c2_count, l1_count, l2_count)
    [c1_mean, c1_min, c1_max] = countStats(c1_count);
    [c2_mean, c2_min, c2_max] = countStats(c2_count);
    [l1_mean, l1_min, l1_max] = countStats(l1_count);
    [l2_mean, l2_min, l2_max] = countStats(l2_count);

    text_out = sprintf([ ...
        'Remaining satellites after removal (mean / min / max): C1 %.1f / %.0f / %.0f    C2 %.1f / %.0f / %.0f\n', ...
        'L1 %.1f / %.0f / %.0f    L2 %.1f / %.0f / %.0f'], ...
        c1_mean, c1_min, c1_max, ...
        c2_mean, c2_min, c2_max, ...
        l1_mean, l1_min, l1_max, ...
        l2_mean, l2_min, l2_max);
end

function [mean_value, min_value, max_value] = countStats(values)
    values = values(:);
    values = values(~isnan(values));

    if isempty(values)
        mean_value = NaN;
        min_value = NaN;
        max_value = NaN;
        return
    end

    mean_value = mean(values);
    min_value = min(values);
    max_value = max(values);
end

function saveSummaryPlots(plot_dir, plot_formats, summary_table, file_stem, plot_title, value_name, y_label)

% ===== フォントサイズ設定 =====
FONT_AXIS   = 20;                                                          % 軸ラベル
FONT_TITLE  = 22;                                                          % タイトル
FONT_TICK   = 18;                                                          % 目盛り
FONT_LEGEND = 18;                                                          % 凡例

    if nargin < 4
        file_stem = 'summary_RMS_EN';
    end
    if nargin < 5
        plot_title = 'RMS EN comparison';
    end
    if nargin < 6
        value_name = 'RMS_EN_m';
    end
    if nargin < 7
        y_label = 'RMS EN [m]';
    end

    conditions = unique(summary_table.condition, 'stable');
    methods = unique(summary_table.method, 'stable');
    metric_values = NaN(numel(conditions), numel(methods));

    for i = 1:numel(conditions)
        for j = 1:numel(methods)
            idx = summary_table.condition == conditions(i) & summary_table.method == methods(j);
            if any(idx)
                metric_values(i,j) = summary_table.(value_name)(find(idx, 1));
            end
        end
    end

    fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1800 600]);
    bar(categorical(cellstr(conditions)), metric_values)
    xlabel('condition','FontSize',FONT_AXIS);
    ylabel(y_label,'FontSize',FONT_AXIS)
    title(plot_title,'FontSize',FONT_TITLE)
    lgd = legend(cellstr(methods), 'Location', 'best','FontSize',FONT_LEGEND);
    lgd.Interpreter = 'none';
    ax = gca;
    ax.FontSize = FONT_TICK;
    ax.TickLabelInterpreter = 'none';
    grid on
    savePlot(fig, plot_dir, file_stem, plot_formats);
    close(fig)
end

function saveSatelliteSummaryPlot(plot_dir, plot_formats, summary_table, file_stem, plot_title)
    FONT_AXIS = 20;
    FONT_TITLE = 22;
    FONT_TICK = 18;
    FONT_LEGEND = 18;
    conditions = unique(summary_table.condition, 'stable');
    count_names = {'mean_C1_sat_count', 'mean_C2_sat_count', 'mean_L1_sat_count', 'mean_L2_sat_count'};
    count_labels = {'C1 mean', 'C2 mean', 'L1 mean', 'L2 mean'};
    count_values = NaN(numel(conditions), numel(count_names));

    for i = 1:numel(conditions)
        idx = find(summary_table.condition == conditions(i), 1);
        if ~isempty(idx)
            for j = 1:numel(count_names)
                count_values(i,j) = summary_table.(count_names{j})(idx);
            end
        end
    end

    fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1800 600]);
    bar(categorical(cellstr(conditions)), count_values)
    xlabel('condition','FontSize',FONT_AXIS);
    ylabel('satellite count','FontSize',FONT_AXIS)
    title(plot_title,'FontSize',FONT_TITLE)
    lgd = legend(count_labels, 'Location', 'best','FontSize',FONT_LEGEND);
    lgd.Interpreter = 'none';
    ax = gca;
    ax.FontSize = FONT_TICK;
    ax.TickLabelInterpreter = 'none';
    grid on
    savePlot(fig, plot_dir, file_stem, plot_formats);
    close(fig)
end

function savePlot(fig, plot_dir, file_stem, plot_formats)
    for k = 1:numel(plot_formats)
        fmt = lower(plot_formats{k});
        out_file = fullfile(plot_dir, [file_stem '.' fmt]);
        switch fmt
            case 'png'
                exportgraphics(fig, out_file, 'Resolution', 200);
            case 'fig'
                savefig(fig, out_file);
            otherwise
                warning('Unsupported plot format skipped: %s', fmt);
        end
    end
end

function name = safeFileName(name)
    name = regexprep(name, '[^\w\-]', '_');
end

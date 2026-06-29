function normal_kf_compare_results(config, conditions, result_files)
%NORMAL_KF_COMPARE_RESULTS Compare NormalKF, Main_mix, and relative results.

if ~exist(config.relative_file_abs, 'file')
    error('Relative result file not found: %s', config.relative_file_abs);
end

rel_table = readtable(config.relative_file_abs);
rel_enu = readRelativeEnu(rel_table);

all_timeseries = table();
all_summary = table();

for i = 1:numel(conditions)
    condition_name = char(conditions(i).name);
    normal_table = readtable(result_files(i));
    main_file = findMainMixFile(config, condition_name);
    if exist(main_file, 'file')
        main_table = readtable(main_file);
    else
        main_table = table();
    end

    n = min([height(normal_table), size(rel_enu, 1), max(height(main_table), 1)]);
    if isempty(main_table)
        n = min(height(normal_table), size(rel_enu, 1));
    end

    rel = rel_enu(1:n, :);
    normal = [normal_table.NormalKF_E_m(1:n), normal_table.NormalKF_N_m(1:n), normal_table.NormalKF_U_m(1:n)];

    condition_col = repmat(string(condition_name), n, 1);
    ts = table( ...
        condition_col, normal_table.epoch(1:n), ...
        rel(:, 1), rel(:, 2), rel(:, 3), ...
        normal(:, 1), normal(:, 2), normal(:, 3), ...
        normal(:, 1) - rel(:, 1), normal(:, 2) - rel(:, 2), normal(:, 3) - rel(:, 3), ...
        hypot(normal(:, 1) - rel(:, 1), normal(:, 2) - rel(:, 2)), ...
        normal_table.C1_sat_count(1:n), normal_table.C2_sat_count(1:n), ...
        normal_table.unique_sat_count(1:n), normal_table.rank_H(1:n), normal_table.valid_update(1:n), ...
        'VariableNames', { ...
            'condition', 'epoch', ...
            'Relative_E_m', 'Relative_N_m', 'Relative_U_m', ...
            'NormalKF_E_m', 'NormalKF_N_m', 'NormalKF_U_m', ...
            'NormalKF_dE_m', 'NormalKF_dN_m', 'NormalKF_dU_m', 'NormalKF_dEN_m', ...
            'C1_sat_count', 'C2_sat_count', 'unique_sat_count', 'rank_H', 'valid_update'});

    summary = summarizeMethod(condition_name, 'NormalKF', normal, rel);

    if ~isempty(main_table)
        main_methods = { ...
            'MainMix_KF', {'KF_E_m', 'KF_N_m', 'KF_U_m'}; ...
            'MainMix_KF_nobias', {'KF_nobias_E_m', 'KF_nobias_N_m', 'KF_nobias_U_m'}; ...
            'MainMix_Single', {'Single_E_m', 'Single_N_m', 'Single_U_m'}};

        for k = 1:size(main_methods, 1)
            cols = main_methods{k, 2};
            if all(ismember(cols, main_table.Properties.VariableNames))
                values = [main_table.(cols{1})(1:n), main_table.(cols{2})(1:n), main_table.(cols{3})(1:n)];
                ts.([main_methods{k, 1} '_E_m']) = values(:, 1);
                ts.([main_methods{k, 1} '_N_m']) = values(:, 2);
                ts.([main_methods{k, 1} '_U_m']) = values(:, 3);
                summary = [summary; summarizeMethod(condition_name, main_methods{k, 1}, values, rel)]; %#ok<AGROW>
            end
        end
    end

    all_timeseries = [all_timeseries; ts]; %#ok<AGROW>
    all_summary = [all_summary; summary]; %#ok<AGROW>

    if config.save_plots
        saveConditionPlots(config, condition_name, ts);
    end
end

timeseries_file = fullfile(config.output_dir_abs, sprintf('%s_NormalKF_comparison_timeseries.csv', config.dataset_id));
summary_file = fullfile(config.output_dir_abs, sprintf('%s_NormalKF_comparison_summary.csv', config.dataset_id));
writetable(all_timeseries, timeseries_file);
writetable(all_summary, summary_file);
fprintf('Saved %s\n', timeseries_file);
fprintf('Saved %s\n', summary_file);
end

function rel_enu = readRelativeEnu(rel_table)
names = rel_table.Properties.VariableNames;
if all(ismember({'fix_E_rov_m', 'fix_N_rov_m', 'fix_U_rov_m'}, names))
    rel_enu = [rel_table.fix_E_rov_m, rel_table.fix_N_rov_m, rel_table.fix_U_rov_m];
elseif all(ismember({'float_E_rov_m', 'float_N_rov_m', 'float_U_rov_m'}, names))
    rel_enu = [rel_table.float_E_rov_m, rel_table.float_N_rov_m, rel_table.float_U_rov_m];
elseif all(ismember({'E_m', 'N_m', 'U_m'}, names))
    rel_enu = [rel_table.E_m, rel_table.N_m, rel_table.U_m];
else
    error('Could not find ENU columns in relative result CSV.');
end
end

function main_file = findMainMixFile(config, condition_name)
date_token = regexp(config.dataset_id, '^\d{8}', 'match', 'once');
candidates = { ...
    fullfile(config.main_mix_dir_abs, sprintf('%s_KF_result_ENU_%s.csv', config.dataset_id, condition_name)), ...
    fullfile(config.main_mix_dir_abs, sprintf('%sKF_result_ENU_%s.csv', config.dataset_id, condition_name))};
if ~isempty(date_token)
    candidates{end + 1} = fullfile(config.main_mix_dir_abs, sprintf('%sKF_result_ENU_%s.csv', date_token, condition_name));
end

main_file = candidates{1};
for i = 1:numel(candidates)
    if exist(candidates{i}, 'file')
        main_file = candidates{i};
        return
    end
end
end

function summary = summarizeMethod(condition_name, method_name, values, rel)
diff = values - rel;
valid = all(isfinite(diff), 2);
if any(valid)
    rms_e = rmsLocal(diff(valid, 1));
    rms_n = rmsLocal(diff(valid, 2));
    rms_u = rmsLocal(diff(valid, 3));
    rms_en = rmsLocal(hypot(diff(valid, 1), diff(valid, 2)));
    final_en = hypot(diff(find(valid, 1, 'last'), 1), diff(find(valid, 1, 'last'), 2));
else
    rms_e = NaN;
    rms_n = NaN;
    rms_u = NaN;
    rms_en = NaN;
    final_en = NaN;
end

summary = table( ...
    string(condition_name), string(method_name), sum(valid), ...
    rms_e, rms_n, rms_u, rms_en, final_en, ...
    'VariableNames', { ...
        'condition', 'method', 'valid_rows', ...
        'RMS_E_m', 'RMS_N_m', 'RMS_U_m', 'RMS_EN_m', 'final_EN_error_m'});
end

function value = rmsLocal(x)
value = sqrt(mean(x.^2, 'omitnan'));
end

function saveConditionPlots(config, condition_name, ts)
plot_dir = fullfile(config.output_dir_abs, 'plots');
if ~exist(plot_dir, 'dir')
    mkdir(plot_dir);
end

fig = figure('Visible', 'off');
plot(ts.Relative_E_m, ts.Relative_N_m, 'k-', 'DisplayName', 'Relative');
hold on
plot(ts.NormalKF_E_m, ts.NormalKF_N_m, 'b-', 'DisplayName', 'NormalKF');
if ismember('MainMix_KF_nobias_E_m', ts.Properties.VariableNames)
    plot(ts.MainMix_KF_nobias_E_m, ts.MainMix_KF_nobias_N_m, 'r-', 'DisplayName', 'MainMix KF nobias');
end
if ismember('MainMix_Single_E_m', ts.Properties.VariableNames)
    plot(ts.MainMix_Single_E_m, ts.MainMix_Single_N_m, 'g-', 'DisplayName', 'MainMix Single');
end
axis equal
grid on
xlabel('E [m]');
ylabel('N [m]');
title(sprintf('NormalKF EN: %s', condition_name), 'Interpreter', 'none');
legend('Location', 'best');
saveFigureFormats(fig, plot_dir, sprintf('%s_NormalKF_EN_%s', config.dataset_id, condition_name), config.plot_formats);
close(fig);

fig = figure('Visible', 'off');
plot(ts.epoch, ts.NormalKF_dEN_m, 'b-', 'DisplayName', 'NormalKF');
grid on
xlabel('epoch');
ylabel('EN error [m]');
title(sprintf('NormalKF EN error: %s', condition_name), 'Interpreter', 'none');
legend('Location', 'best');
saveFigureFormats(fig, plot_dir, sprintf('%s_NormalKF_EN_error_%s', config.dataset_id, condition_name), config.plot_formats);
close(fig);
end

function saveFigureFormats(fig, plot_dir, stem, formats)
for i = 1:numel(formats)
    fmt = lower(char(formats{i}));
    filename = fullfile(plot_dir, [stem '.' fmt]);
    switch fmt
        case 'fig'
            savefig(fig, filename);
        otherwise
            exportgraphics(fig, filename);
    end
end
end

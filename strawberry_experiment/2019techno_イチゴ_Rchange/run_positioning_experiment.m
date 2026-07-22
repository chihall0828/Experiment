function run_positioning_experiment(config)
%RUN_POSITIONING_EXPERIMENT Run bias estimation, positioning, and comparison.

if nargin < 1
    error('Pass an experiment config struct or config function name.');
end

if ischar(config) || isstring(config)
    config = feval(char(config));
end

if isstruct(config) && isfield(config, 'dataset_id') && ~isfield(config, 'name')
    config = make_positioning_config(config);
end

root_dir = fileparts(mfilename('fullpath'));
old_dir = pwd;
cleanup = onCleanup(@() cd(old_dir));

cd(root_dir);
set(0, 'DefaultFigureVisible', 'off');

config = normalizeConfig(config, root_dir);
conditions = config.conditions;

for k = 1:numel(conditions)
    condition = conditions(k);
    condition_name = char(condition.name);

    bias_filename = sprintf(config.bias_filename_template, condition_name);
    bias_csv = fullfile(config.output_dir_abs, [bias_filename '.csv']);

    fprintf('\n===== Bias estimation: %s =====\n', condition_name);
    bias_overrides = buildOverrides(config, condition, 'bias', bias_filename, [0; 0; 0]);
    runMainMix(root_dir, config.base_bias_ini, bias_overrides);
    close all force

    if ~exist(bias_csv, 'file')
        error('Bias file was not created: %s', bias_csv);
    end

    bias_table = readtable(bias_csv);
    bias_vec = [bias_table.bias_X_m(1); bias_table.bias_Y_m(1); bias_table.bias_Z_m(1)];

    kf_filename = sprintf(config.kf_filename_template, condition_name);

    fprintf('\n===== Positioning: %s =====\n', condition_name);
    run_overrides = buildOverrides(config, condition, 'run', kf_filename, bias_vec);
    runMainMix(root_dir, config.base_run_ini, run_overrides);
    close all force
end

if config.compare_enable
    if ~exist(config.relative_file_abs, 'file')
        available_files = dir(fullfile(fileparts(config.relative_file_abs), '*Relative_result_ENU.csv'));
        if isempty(available_files)
            available_text = '(none)';
        else
            available_text = strjoin({available_files.name}, ', ');
        end
        error( ...
            'Relative result file not found: %s\nAvailable relative CSVs in the folder: %s', ...
            config.relative_file_abs, available_text);
    end

    fprintf('\n===== Comparison CSV/plots =====\n');
    data_compare_config = buildCompareConfig(config); %#ok<NASGU>
    run(fullfile(root_dir, 'DataCompare', 'DataCompare_all.m'));
    close all force
end
end

function runMainMix(root_dir, ini_name, overrides)
cd(root_dir);
main_mix_ini = ini_name; %#ok<NASGU>
main_mix_overrides = overrides; %#ok<NASGU>
run(fullfile(root_dir, 'Main_mix.m'));
end

function overrides = buildOverrides(config, condition, mode_name, output_filename, bias_vec)
condition_name = char(condition.name);

overrides = struct();
overrides.est_prm = struct();

% config.Rには，experiment_2026○○○○.mで設定したR係数が入る
% overrides.est_prm.Rに入れることで，
% Main_mix.mのest_prm.R.diff_diag_coeffなどに反映される
if isfield(config, 'R') && isstruct(config.R)
    overrides.est_prm.R = config.R;
end

% condition.modeをMain_mix側へ必ず渡す
% ここで明示しないと，INIに残っているest_prm.block.modeの値に引きずられ，
% 条件名はblockなのに実際はuniformで計算する，という取り違えが起きる．
condition_mode = 'sector';
if isfield(condition, 'mode') && ~isempty(condition.mode)
    condition_mode = char(condition.mode);
end

overrides.est_prm.block = struct( ...
    'enable', condition.block_enable, ...
    'mode', condition_mode, ...
    'az_min', condition.az_min, ...
    'az_max', condition.az_max, ...
    'ele_max', condition.ele_max);

if isfield(condition, 'uniform') && isstruct(condition.uniform)
    overrides.est_prm.block.uniform = condition.uniform;
end

overrides.est_prm.save = struct( ...
    'condition', condition_name, ...
    'kf_outdir', config.output_dir_abs);

switch mode_name
    case 'bias'
        overrides.est_prm.stime = config.bias_start_time;
        overrides.est_prm.etime = config.bias_end_time;
        overrides.est_prm.bias.skip_epochs = config.bias_skip_epochs;
        overrides.est_prm.bias.application_enabled = false;
        overrides.est_prm.bias.application_mode = 'disabled';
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
        overrides.est_prm.bias.application_enabled = true;
        overrides.est_prm.bias.application_mode = 'fixed';
        overrides.bias = bias_vec(:);
        overrides.biasmode = 0;
        overrides.satcomb_mode = 0;

    otherwise
        error('Unknown mode: %s', mode_name);
end
end

function data_compare_config = buildCompareConfig(config)
data_compare_config = struct();
data_compare_config.kf_dir = config.output_dir_abs;
data_compare_config.rel_file = config.relative_file_abs;
data_compare_config.conditions = string({config.conditions.name})';
data_compare_config.kf_file_template = [config.kf_filename_template '.csv'];
data_compare_config.timeseries_filename = config.comparison_timeseries_filename;
data_compare_config.timeseries_mat_filename = config.comparison_timeseries_mat_filename;
data_compare_config.en_plane_coordinates_filename = ...
    config.comparison_en_plane_coordinates_filename;
data_compare_config.en_plane_coordinates_mat_filename = ...
    config.comparison_en_plane_coordinates_mat_filename;
data_compare_config.origin_aligned_timeseries_filename = ...
    config.comparison_origin_aligned_timeseries_filename;
data_compare_config.origin_aligned_timeseries_mat_filename = ...
    config.comparison_origin_aligned_timeseries_mat_filename;
data_compare_config.summary_filename = config.comparison_summary_filename;
data_compare_config.summary_origin_aligned_filename = config.comparison_origin_aligned_summary_filename;
data_compare_config.save_plots = config.save_plots;
data_compare_config.save_origin_aligned_plots = config.save_origin_aligned_plots;
data_compare_config.save_corrected_kf_relative_en_plots = ...
    config.save_corrected_kf_relative_en_plots;
data_compare_config.plot_formats = config.plot_formats;
data_compare_config.plot_dir = fullfile(config.output_dir_abs, 'plots');
end

function config = normalizeConfig(config, root_dir)
required = { ...
    'name', 'base_bias_ini', 'base_run_ini', ...
    'output_dir', 'bias_start_time', 'bias_end_time', ...
    'run_start_time', 'run_end_time', ...
    'bias_skip_epochs', 'conditions', ...
    'bias_filename_template', 'kf_filename_template'};

for i = 1:numel(required)
    if ~isfield(config, required{i}) || isempty(config.(required{i}))
        error('Missing config field: %s', required{i});
    end
end

config.output_dir_abs = makeAbsolutePath(config.output_dir, root_dir);
if ~exist(config.output_dir_abs, 'dir')
    mkdir(config.output_dir_abs);
end

config.compare_enable = configValue(config, 'compare_enable', true);
config.relative_file = configValue(config, 'relative_file', '');
config.relative_file_abs = makeAbsolutePath(config.relative_file, root_dir);
config.save_plots = configValue(config, 'save_plots', true);
config.save_origin_aligned_plots = configValue(config, 'save_origin_aligned_plots', true);
config.save_corrected_kf_relative_en_plots = configValue( ...
    config, 'save_corrected_kf_relative_en_plots', false);
config.plot_formats = configValue(config, 'plot_formats', {'png', 'fig'});

config.comparison_timeseries_filename = configValue( ...
    config, 'comparison_timeseries_filename', [config.name '_Comparison_timeseries.csv']);
config.comparison_timeseries_mat_filename = configValue( ...
    config, 'comparison_timeseries_mat_filename', [config.name '_Comparison_timeseries.mat']);
config.comparison_en_plane_coordinates_filename = configValue( ...
    config, 'comparison_en_plane_coordinates_filename', ...
    [config.name '_Comparison_EN_plane_coordinates.csv']);
config.comparison_en_plane_coordinates_mat_filename = configValue( ...
    config, 'comparison_en_plane_coordinates_mat_filename', ...
    [config.name '_Comparison_EN_plane_coordinates.mat']);
config.comparison_origin_aligned_timeseries_filename = configValue( ...
    config, 'comparison_origin_aligned_timeseries_filename', ...
    [config.name '_Comparison_origin_aligned_timeseries.csv']);
config.comparison_origin_aligned_timeseries_mat_filename = configValue( ...
    config, 'comparison_origin_aligned_timeseries_mat_filename', ...
    [config.name '_Comparison_origin_aligned_timeseries.mat']);
config.comparison_summary_filename = configValue( ...
    config, 'comparison_summary_filename', [config.name '_Comparison_summary.csv']);
config.comparison_origin_aligned_summary_filename = configValue( ...
    config, 'comparison_origin_aligned_summary_filename', [config.name '_Comparison_origin_aligned_summary.csv']);

condition_names = string({config.conditions.name});
if numel(condition_names) ~= numel(unique(condition_names))
    error('Condition names must be unique.');
end
end

function value = configValue(config, name, default_value)
if isfield(config, name) && ~isempty(config.(name))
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

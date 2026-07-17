function config = make_positioning_config(spec)
%MAKE_POSITIONING_CONFIG Derive a full run config from one dataset spec.

if nargin < 1 || ~isstruct(spec)
    error('Pass a spec struct.');
end

dataset_id = char(requiredValue(spec, 'dataset_id'));
date_token = datasetDateToken(dataset_id);
filename_style = lower(char(optionalValue(spec, 'filename_style', 'underscore')));

switch filename_style
    case {'underscore', 'default'}
        file_sep = '_';
    case {'compact', 'legacy'}
        file_sep = '';
    otherwise
        error('Unknown filename_style: %s', filename_style);
end

base_ini_prefix = char(optionalValue(spec, 'base_ini_prefix', ['ini3_' dataset_id]));

config = struct();
config.name = dataset_id;
config.base_bias_ini = char(optionalValue(spec, 'base_bias_ini', [base_ini_prefix '_bias']));
config.base_run_ini = char(optionalValue(spec, 'base_run_ini', base_ini_prefix));
config.output_dir = char(optionalValue(spec, 'output_dir', fullfile('Data', dataset_id)));

config.bias_start_time = char(requiredValue(spec, 'bias_start_time'));
config.bias_end_time = char(requiredValue(spec, 'bias_end_time'));
config.run_start_time = char(requiredValue(spec, 'run_start_time'));
config.run_end_time = char(requiredValue(spec, 'run_end_time'));
config.bias_skip_epochs = optionalValue(spec, 'bias_skip_epochs', 0);

default_bias_template = [dataset_id file_sep 'Bias_%s'];
default_kf_template = [dataset_id file_sep 'KF_result_ENU_%s'];
config.bias_filename_template = char(optionalValue( ...
    spec, 'bias_filename_template', default_bias_template));
config.kf_filename_template = char(optionalValue( ...
    spec, 'kf_filename_template', default_kf_template));

if isfield(spec, 'conditions') && ~isempty(spec.conditions)
    config.conditions = spec.conditions;
else

    % block_ranges：
    %   建物遮蔽を模擬する条件
    %   指定した方位角範囲の衛星をまとめて除去する
    %
    % uniform_ranges：
    %   衛星数低下だけの影響を見るための対照条件
    %   方位角遮蔽なら何機落ちるかを数え，その同数を満遍なく除去する
    %
    % block_ranges と uniform_ranges を spec から受け取る
    % optionValueは，指定したfieldがあればその値を使い，
    % なければ第三引数のデフォルト値を使う関数
    block_ranges = optionalValue(spec, 'block_ranges', zeros(0, 3));
    uniform_ranges = optionalValue(spec, 'uniform_ranges', zeros(0, 5));

    config.conditions = make_block_conditions(block_ranges, uniform_ranges);
end

% spec.Rがあれば，それをconfig.Rにコピーする
% なければMain_mix側のデフォルト4，2が使われる
if isfield(spec, 'R') && isstruct(spec.R)
    config.R = spec.R;
end

config.compare_enable = optionalValue(spec, 'compare_enable', true);
config.relative_file = char(optionalValue(spec, 'relative_file', defaultRelativeFile(spec, dataset_id, date_token)));
config.comparison_timeseries_filename = char(optionalValue( ...
    spec, 'comparison_timeseries_filename', [dataset_id file_sep 'Comparison_timeseries.csv']));
config.comparison_origin_aligned_timeseries_filename = char(optionalValue( ...
    spec, 'comparison_origin_aligned_timeseries_filename', ...
    [dataset_id file_sep 'Comparison_origin_aligned_timeseries.csv']));
config.comparison_origin_aligned_timeseries_mat_filename = char(optionalValue( ...
    spec, 'comparison_origin_aligned_timeseries_mat_filename', ...
    [dataset_id file_sep 'Comparison_origin_aligned_timeseries.mat']));
config.comparison_summary_filename = char(optionalValue( ...
    spec, 'comparison_summary_filename', [dataset_id file_sep 'Comparison_summary.csv']));
config.comparison_origin_aligned_summary_filename = char(optionalValue( ...
    spec, 'comparison_origin_aligned_summary_filename', ...
    [dataset_id file_sep 'Comparison_origin_aligned_summary.csv']));

config.save_plots = optionalValue(spec, 'save_plots', true);
config.save_origin_aligned_plots = optionalValue(spec, 'save_origin_aligned_plots', true);
config.plot_formats = optionalValue(spec, 'plot_formats', {'png', 'fig'});
end

function value = requiredValue(spec, name)
if ~isfield(spec, name) || isempty(spec.(name))
    error('Missing spec field: %s', name);
end
value = spec.(name);
end

function value = optionalValue(spec, name, default_value)
if isfield(spec, name) && ~isempty(spec.(name))
    value = spec.(name);
else
    value = default_value;
end
end

function date_token = datasetDateToken(dataset_id)
token = regexp(dataset_id, '^\d{8}', 'match', 'once');
if isempty(token)
    date_token = '';
else
    date_token = token;
end
end

function relative_file = defaultRelativeFile(spec, dataset_id, date_token)
if isempty(date_token)
    relative_file = '';
    return
end

relative_root = char(optionalValue( ...
    spec, ...
    'relative_root', ...
    fullfile( ...
        'D:\2025\strawberry_experiment', ...
        ['relative_study_' date_token], ...
        'GritZ_relative_matlab_final-main_study', ...
        'Data', ...
        dataset_id)));

if isfield(spec, 'relative_filename') && ~isempty(spec.relative_filename)
    relative_filename = char(spec.relative_filename);
    relative_file = fullfile(relative_root, relative_filename);
    return
end

relative_filename_candidates = { ...
    [dataset_id '_Relative_result_ENU.csv'], ...
    [date_token 'Relative_result_ENU.csv'], ...
    [dataset_id 'Relative_result_ENU.csv']};

relative_filename = relative_filename_candidates{1};
for i = 1:numel(relative_filename_candidates)
    candidate_file = fullfile(relative_root, relative_filename_candidates{i});
    if exist(candidate_file, 'file')
        relative_file = candidate_file;
        return
    end
end

relative_file = findRelativeFileFallback(relative_root, dataset_id, relative_filename);
end

function relative_file = findRelativeFileFallback(relative_root, dataset_id, default_filename)
relative_file = fullfile(relative_root, default_filename);

folder_matches = dir(fullfile(relative_root, '*Relative_result_ENU.csv'));
if numel(folder_matches) == 1
    relative_file = fullfile(folder_matches(1).folder, folder_matches(1).name);
    return
end

dataset_matches = folder_matches(startsWith({folder_matches.name}, dataset_id));
if numel(dataset_matches) == 1
    relative_file = fullfile(dataset_matches(1).folder, dataset_matches(1).name);
    return
end

data_root = fileparts(relative_root);
recursive_matches = dir(fullfile(data_root, '**', '*Relative_result_ENU.csv'));
if isempty(recursive_matches)
    return
end

match_paths = fullfile({recursive_matches.folder}, {recursive_matches.name});
folder_token = [filesep dataset_id];
same_dataset = contains(match_paths, folder_token) | startsWith({recursive_matches.name}, dataset_id);
recursive_matches = recursive_matches(same_dataset);

if numel(recursive_matches) == 1
    relative_file = fullfile(recursive_matches(1).folder, recursive_matches(1).name);
end
end

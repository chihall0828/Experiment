function run_normal_kf_experiment(config)
%RUN_NORMAL_KF_EXPERIMENT Run an absolute-position Kalman filter.

if nargin < 1
    config = normal_kf_experiment();
end
if ischar(config) || isstring(config)
    config = feval(char(config));
end

normal_kf_dir = fileparts(mfilename('fullpath'));
root_dir = fileparts(normal_kf_dir);
old_dir = pwd;
cleanup = onCleanup(@() cd(old_dir));

cd(root_dir);
addpath(normal_kf_dir);
addpath(fullfile(root_dir, 'G-RitZ_toolbox'));
addpath(fullfile(root_dir, 'LAMBDA'));
addpath(fullfile(root_dir, 'mat'));

set(0, 'DefaultFigureVisible', 'off');
set_global;

config = normalizeConfig(config, root_dir);
conditions = normal_kf_make_conditions(config.block_ranges);

result_files = strings(numel(conditions), 1);
for i = 1:numel(conditions)
    condition = conditions(i);
    fprintf('\n===== NormalKF: %s =====\n', condition.name);
    result_files(i) = runOneCondition(config, condition, root_dir);
    close all force
end

if config.compare_enable
    normal_kf_compare_results(config, conditions, result_files);
    close all force
end
end

function result_file = runOneCondition(config, condition, root_dir)
est_prm = loadIni(root_dir, config.base_ini);
est_prm.stime = config.stime;
est_prm.etime = config.etime;
est_prm.block = struct( ...
    'enable', condition.block_enable, ...
    'az_min', condition.az_min, ...
    'az_max', condition.az_max, ...
    'ele_max', condition.ele_max);

[Eph, ~, ~, ~] = read_eph(est_prm);
[fido, Head] = rinexo_hread3(est_prm.file.rovobs);
file_cleanup = onCleanup(@() fclose(fido));

if est_prm.gps
    dimsat = 32;
elseif est_prm.qzs
    dimsat = 307;
else
    dimsat = 32;
end

if isempty(est_prm.stime)
    time_s = Head.firstObsTime;
else
    time_s = set_time_struct(est_prm.stime);
end

if isempty(est_prm.etime)
    time_e = Head.lastObsTime;
else
    time_e = set_time_struct(est_prm.etime);
end

epoch = 0;
state = NaN(4, 1);
P = diag([ ...
    config.initial_position_sigma_m^2, ...
    config.initial_position_sigma_m^2, ...
    config.initial_position_sigma_m^2, ...
    config.initial_clock_sigma_m^2]);
Q = diag([ ...
    config.process_position_sigma_m^2, ...
    config.process_position_sigma_m^2, ...
    config.process_position_sigma_m^2, ...
    config.process_clock_sigma_m^2]);

rows = table();
origin_xyz = [];
single_origin_xyz = [];
last_angle_xyz = getInitialAnglePosition(est_prm);
last_clock = 0;

while true
    Rnx = rinexo_dread3(fido, Head);
    if isempty(Rnx) || tdiff(time_e, Rnx.time) < 0
        break
    end
    if tdiff(time_s, Rnx.time) > 0
        continue
    end

    epoch = epoch + 1;
    obs = normal_kf_epoch_observations(est_prm, Rnx, Eph, dimsat, last_angle_xyz, last_clock, config);

    single_xyz = obs.single_xyz;
    if isempty(single_origin_xyz) && all(isfinite(single_xyz))
        single_origin_xyz = single_xyz;
    end

    if any(isnan(state))
        if all(isfinite(single_xyz))
            state = [single_xyz(:); obs.single_clock_m];
            last_clock = obs.single_clock_m;
        elseif obs.unique_sat_count >= config.min_unique_sats
            state = [last_angle_xyz(:); 0];
        end
    end

    valid_update = false;
    rank_H = NaN;
    innovation_norm_m = NaN;
    normal_xyz = NaN(3, 1);

    if all(isfinite(state))
        state_pred = state;
        P_pred = P + Q;
        [H, innovation, R] = buildMeasurementModel(obs, state_pred, config);
        rank_H = rank(H);

        if obs.unique_sat_count >= config.min_unique_sats && ...
                (~config.require_full_rank || rank_H >= 4)
            S = H * P_pred * H' + R;
            K = (P_pred * H') / S;
            state = state_pred + K * innovation;
            P = (eye(4) - K * H) * P_pred * (eye(4) - K * H)' + K * R * K';
            normal_xyz = state(1:3);
            valid_update = true;
            innovation_norm_m = norm(innovation);
            last_angle_xyz = normal_xyz;
            last_clock = state(4);
        else
            state = state_pred;
            P = P_pred;
        end
    end

    if isempty(origin_xyz) && all(isfinite(normal_xyz))
        origin_xyz = normal_xyz;
    end

    normal_enu = xyzToEnuOrNan(normal_xyz, origin_xyz);
    single_enu = xyzToEnuOrNan(single_xyz, single_origin_xyz);

    rows = [rows; table( ...
        epoch, string(formatEpochTime(Rnx.time)), ...
        normal_xyz(1), normal_xyz(2), normal_xyz(3), ...
        normal_enu(1), normal_enu(2), normal_enu(3), ...
        single_enu(1), single_enu(2), single_enu(3), ...
        obs.c1_sat_count, obs.c2_sat_count, obs.unique_sat_count, obs.obs_count, ...
        rank_H, valid_update, innovation_norm_m, ...
        'VariableNames', { ...
            'epoch', 'time', ...
            'NormalKF_X_m', 'NormalKF_Y_m', 'NormalKF_Z_m', ...
            'NormalKF_E_m', 'NormalKF_N_m', 'NormalKF_U_m', ...
            'SingleSPP_E_m', 'SingleSPP_N_m', 'SingleSPP_U_m', ...
            'C1_sat_count', 'C2_sat_count', 'unique_sat_count', 'obs_count', ...
            'rank_H', 'valid_update', 'innovation_norm_m'})]; %#ok<AGROW>
end

result_file = fullfile(config.output_dir_abs, sprintf('%s_NormalKF_result_ENU_%s.csv', config.dataset_id, condition.name));
writetable(rows, result_file);
fprintf('Saved %s (%d rows)\n', result_file, height(rows));
end

function est_prm = loadIni(root_dir, ini_name)
old_dir = pwd;
cleanup = onCleanup(@() cd(old_dir));
cd(fullfile(root_dir, 'INI'));
eval(ini_name);
end

function config = normalizeConfig(config, root_dir)
required = {'dataset_id', 'base_ini', 'stime', 'etime'};
for i = 1:numel(required)
    if ~isfield(config, required{i}) || isempty(config.(required{i}))
        error('Missing NormalKF config field: %s', required{i});
    end
end

config.dataset_id = char(config.dataset_id);
config.base_ini = char(config.base_ini);
config.block_ranges = configValue(config, 'block_ranges', zeros(0, 3));
config.use_c2 = configValue(config, 'use_c2', false);
config.min_unique_sats = configValue(config, 'min_unique_sats', 4);
config.require_full_rank = configValue(config, 'require_full_rank', true);

config.initial_position_sigma_m = configValue(config, 'initial_position_sigma_m', 50);
config.initial_clock_sigma_m = configValue(config, 'initial_clock_sigma_m', 300);
config.process_position_sigma_m = configValue(config, 'process_position_sigma_m', 2);
config.process_clock_sigma_m = configValue(config, 'process_clock_sigma_m', 50);
config.obs_sigma_c1_m = configValue(config, 'obs_sigma_c1_m', 3);
config.obs_sigma_c2_m = configValue(config, 'obs_sigma_c2_m', 3);

config.compare_enable = configValue(config, 'compare_enable', true);
config.save_plots = configValue(config, 'save_plots', true);
config.plot_formats = configValue(config, 'plot_formats', {'png', 'fig'});

if ~isfield(config, 'output_dir') || isempty(config.output_dir)
    config.output_dir = fullfile('Data', config.dataset_id, 'NormalKF');
end
config.output_dir_abs = makeAbsolutePath(config.output_dir, root_dir);
if ~exist(config.output_dir_abs, 'dir')
    mkdir(config.output_dir_abs);
end

if ~isfield(config, 'main_mix_dir') || isempty(config.main_mix_dir)
    config.main_mix_dir = fullfile('Data', config.dataset_id);
end
config.main_mix_dir_abs = makeAbsolutePath(config.main_mix_dir, root_dir);

if ~isfield(config, 'relative_file') || isempty(config.relative_file)
    config.relative_file = defaultRelativeFile(config.dataset_id);
end
config.relative_file_abs = makeAbsolutePath(config.relative_file, root_dir);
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
if isempty(path_in) || startsWith(path_in, filesep) || ~isempty(regexp(path_in, '^[A-Za-z]:[\\/]', 'once'))
    path_out = path_in;
else
    path_out = fullfile(root_dir, path_in);
end
end

function relative_file = defaultRelativeFile(dataset_id)
date_token = regexp(dataset_id, '^\d{8}', 'match', 'once');
if isempty(date_token)
    relative_file = '';
    return
end

relative_root = fullfile( ...
    'D:\2025\strawberry_experiment', ...
    ['relative_study_' date_token], ...
    'GritZ_relative_matlab_final-main_study', ...
    'Data', ...
    dataset_id);

candidates = { ...
    [dataset_id '_Relative_result_ENU.csv'], ...
    [date_token 'Relative_result_ENU.csv'], ...
    [dataset_id 'Relative_result_ENU.csv']};

for i = 1:numel(candidates)
    candidate_file = fullfile(relative_root, candidates{i});
    if exist(candidate_file, 'file')
        relative_file = candidate_file;
        return
    end
end

matches = dir(fullfile(relative_root, '*Relative_result_ENU.csv'));
if numel(matches) == 1
    relative_file = fullfile(matches(1).folder, matches(1).name);
else
    relative_file = fullfile(relative_root, candidates{1});
end
end

function xyz0 = getInitialAnglePosition(est_prm)
if isfield(est_prm, 'coord') && isfield(est_prm.coord, 'rovpos')
    xyz0 = est_prm.coord.rovpos(:);
elseif isfield(est_prm, 'orgxyz')
    xyz0 = est_prm.orgxyz(:);
else
    xyz0 = [0; 0; 0];
end
end

function [H, innovation, R] = buildMeasurementModel(obs, state_pred, config)
global CC OMGE_G

if isempty(obs.rho)
    H = zeros(0, 4);
    innovation = zeros(0, 1);
    R = zeros(0, 0);
    return
end

pos = state_pred(1:3);
clock_m = state_pred(4);
obs_count = numel(obs.rho);
H = zeros(obs_count, 4);
innovation = zeros(obs_count, 1);
sigma = zeros(obs_count, 1);

for i = 1:obs_count
    tau = obs.rho(i) / CC - clock_m / CC + obs.dtsv(i);
    omegatup = OMGE_G * tau;
    Rz = [cos(omegatup) sin(omegatup) 0; -sin(omegatup) cos(omegatup) 0; 0 0 1];
    sat_xyz = Rz * obs.sat_xyz(:, i);
    range_m = norm(pos - sat_xyz);
    H(i, 1:3) = (pos - sat_xyz)' ./ range_m;
    H(i, 4) = 1;
    predicted_rho = range_m + clock_m - CC * obs.dtsv(i);
    innovation(i) = obs.rho(i) - predicted_rho;
    if obs.obs_type(i) == 2
        sigma(i) = config.obs_sigma_c2_m;
    else
        sigma(i) = config.obs_sigma_c1_m;
    end
end

R = diag(sigma.^2);
end

function enu = xyzToEnuOrNan(xyz, origin_xyz)
if isempty(origin_xyz) || any(~isfinite(xyz)) || any(~isfinite(origin_xyz))
    enu = NaN(3, 1);
else
    enu = xyz2enu(xyz(:), origin_xyz(:));
end
end

function text = formatEpochTime(time_struct)
ymdhms = time_struct.ymdhms;
text = sprintf('%04d-%02d-%02d %02d:%02d:%06.3f', ymdhms(1), ymdhms(2), ymdhms(3), ymdhms(4), ymdhms(5), ymdhms(6));
end

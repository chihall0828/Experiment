function normal_kf_estimate_noise(config)
%NORMAL_KF_ESTIMATE_NOISE Estimate R and Q candidates from the dataset.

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
set_global;

config = normalizeNoiseConfig(config, root_dir);
conditions = normal_kf_make_conditions(config.block_ranges);

condition_rows = table();
clock_diffs_by_condition = cell(numel(conditions), 1);

for i = 1:numel(conditions)
    condition = conditions(i);
    fprintf('\n===== Noise estimation: %s =====\n', condition.name);
    [row, clock_diffs] = estimateConditionNoise(config, condition, root_dir);
    condition_rows = [condition_rows; row]; %#ok<AGROW>
    clock_diffs_by_condition{i} = clock_diffs;
end

relative_stats = estimateRelativeProcessNoise(config);
summary = buildNoiseSummary(config, condition_rows, relative_stats, clock_diffs_by_condition);

condition_file = fullfile(config.output_dir_abs, sprintf('%s_NormalKF_noise_by_condition.csv', config.dataset_id));
summary_file = fullfile(config.output_dir_abs, sprintf('%s_NormalKF_noise_summary.csv', config.dataset_id));
snippet_file = fullfile(config.output_dir_abs, sprintf('%s_NormalKF_noise_suggested_config.m', config.dataset_id));

writetable(condition_rows, condition_file);
writetable(summary, summary_file);
writeSuggestedConfig(snippet_file, summary);

fprintf('Saved %s\n', condition_file);
fprintf('Saved %s\n', summary_file);
fprintf('Saved %s\n', snippet_file);
end

function [row, clock_diffs] = estimateConditionNoise(config, condition, root_dir)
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

obs_config = config;
obs_config.use_c2 = true;
angle_xyz = initialPosition(est_prm);
clock_m = 0;

residual_c1 = [];
residual_c2 = [];
clock_samples = [];
epoch_count = 0;
used_epochs_c1 = 0;
used_epochs_c2 = 0;
dof_c1 = 0;
dof_c2 = 0;
c1_counts = [];
c2_counts = [];
unique_counts = [];

while true
    Rnx = rinexo_dread3(fido, Head);
    if isempty(Rnx) || tdiff(time_e, Rnx.time) < 0
        break
    end
    if tdiff(time_s, Rnx.time) > 0
        continue
    end

    epoch_count = epoch_count + 1;
    obs = normal_kf_epoch_observations(est_prm, Rnx, Eph, dimsat, angle_xyz, clock_m, obs_config);
    c1_counts(end + 1, 1) = obs.c1_sat_count; %#ok<AGROW>
    c2_counts(end + 1, 1) = obs.c2_sat_count; %#ok<AGROW>
    unique_counts(end + 1, 1) = obs.unique_sat_count; %#ok<AGROW>

    if all(isfinite(obs.single_xyz))
        angle_xyz = obs.single_xyz;
        clock_m = obs.single_clock_m;
        clock_samples(end + 1, 1) = clock_m; %#ok<AGROW>
    end

    idx_c1 = obs.obs_type == 1;
    if nnz(idx_c1) >= config.noise_min_residual_sats && all(isfinite(obs.single_xyz))
        [v_c1, rank_c1] = pseudorangeResiduals(obs, idx_c1, obs.single_xyz, obs.single_clock_m);
        if rank_c1 >= 4
            residual_c1 = [residual_c1; v_c1(:)]; %#ok<AGROW>
            dof_c1 = dof_c1 + max(nnz(idx_c1) - 4, 0);
            used_epochs_c1 = used_epochs_c1 + 1;
        end
    end

    idx_c2 = obs.obs_type == 2;
    if nnz(idx_c2) >= config.noise_min_residual_sats && all(isfinite(obs.single_xyz))
        [v_c2, rank_c2] = pseudorangeResiduals(obs, idx_c2, obs.single_xyz, obs.single_clock_m);
        if rank_c2 >= 4
            residual_c2 = [residual_c2; v_c2(:)]; %#ok<AGROW>
            dof_c2 = dof_c2 + max(nnz(idx_c2) - 4, 0);
            used_epochs_c2 = used_epochs_c2 + 1;
        end
    end
end

c1_stats = residualStats(residual_c1, dof_c1, config.noise_clip_sigma);
c2_stats = residualStats(residual_c2, dof_c2, config.noise_clip_sigma);
clock_diffs = diff(clock_samples);
clock_stats = incrementStats(clock_diffs, config.noise_clip_sigma);

row = table( ...
    string(condition.name), epoch_count, ...
    minOrNan(c1_counts), medianOrNan(c1_counts), minOrNan(c2_counts), medianOrNan(c2_counts), ...
    minOrNan(unique_counts), medianOrNan(unique_counts), ...
    used_epochs_c1, c1_stats.sample_count, dof_c1, ...
    c1_stats.sigma_dof_m, c1_stats.sigma_mad_m, c1_stats.sigma_clipped_rms_m, c1_stats.suggested_sigma_m, ...
    used_epochs_c2, c2_stats.sample_count, dof_c2, ...
    c2_stats.sigma_dof_m, c2_stats.sigma_mad_m, c2_stats.sigma_clipped_rms_m, c2_stats.suggested_sigma_m, ...
    clock_stats.rms_m, clock_stats.mad_sigma_m, clock_stats.clipped_rms_m, ...
    'VariableNames', { ...
        'condition', 'epochs_total', ...
        'min_C1_sat_count', 'median_C1_sat_count', 'min_C2_sat_count', 'median_C2_sat_count', ...
        'min_unique_sat_count', 'median_unique_sat_count', ...
        'C1_epochs_used', 'C1_residual_count', 'C1_dof', ...
        'C1_sigma_dof_m', 'C1_sigma_mad_m', 'C1_sigma_clipped_rms_m', 'C1_suggested_obs_sigma_m', ...
        'C2_epochs_used', 'C2_residual_count', 'C2_dof', ...
        'C2_sigma_dof_m', 'C2_sigma_mad_m', 'C2_sigma_clipped_rms_m', 'C2_suggested_obs_sigma_m', ...
        'clock_diff_rms_m', 'clock_diff_mad_sigma_m', 'clock_diff_clipped_rms_m'});
end

function relative_stats = estimateRelativeProcessNoise(config)
relative_stats = table( ...
    NaN, NaN, NaN, NaN, NaN, NaN, ...
    'VariableNames', { ...
        'relative_diff_E_rms_m', 'relative_diff_N_rms_m', 'relative_diff_U_rms_m', ...
        'relative_diff_E_mad_sigma_m', 'relative_diff_N_mad_sigma_m', 'relative_diff_U_mad_sigma_m'});

if isempty(config.relative_file_abs) || ~exist(config.relative_file_abs, 'file')
    return
end

rel_table = readtable(config.relative_file_abs);
rel_enu = readRelativeEnu(rel_table);
if size(rel_enu, 1) < 2
    return
end

drel = diff(rel_enu, 1, 1);
stats_e = incrementStats(drel(:, 1), config.noise_clip_sigma);
stats_n = incrementStats(drel(:, 2), config.noise_clip_sigma);
stats_u = incrementStats(drel(:, 3), config.noise_clip_sigma);

relative_stats.relative_diff_E_rms_m(1) = stats_e.rms_m;
relative_stats.relative_diff_N_rms_m(1) = stats_n.rms_m;
relative_stats.relative_diff_U_rms_m(1) = stats_u.rms_m;
relative_stats.relative_diff_E_mad_sigma_m(1) = stats_e.mad_sigma_m;
relative_stats.relative_diff_N_mad_sigma_m(1) = stats_n.mad_sigma_m;
relative_stats.relative_diff_U_mad_sigma_m(1) = stats_u.mad_sigma_m;
end

function summary = buildNoiseSummary(config, condition_rows, relative_stats, clock_diffs_by_condition)
normal_idx = find(condition_rows.condition == "normal", 1);
if isempty(normal_idx)
    normal_idx = 1;
end

obs_sigma_c1 = condition_rows.C1_suggested_obs_sigma_m(normal_idx);
obs_sigma_c2 = condition_rows.C2_suggested_obs_sigma_m(normal_idx);
if isnan(obs_sigma_c2)
    obs_sigma_c2 = obs_sigma_c1;
end

process_position_sigma = max([ ...
    relative_stats.relative_diff_E_rms_m(1), ...
    relative_stats.relative_diff_N_rms_m(1), ...
    relative_stats.relative_diff_U_rms_m(1)], [], 'omitnan');
if isempty(process_position_sigma) || isnan(process_position_sigma)
    process_position_sigma = config.process_position_sigma_m;
end

normal_clock_diffs = clock_diffs_by_condition{normal_idx};
clock_stats = incrementStats(normal_clock_diffs, config.noise_clip_sigma);
process_clock_sigma = clockStatsValue(clock_stats, config.process_clock_sigma_m);

summary = table( ...
    string(config.dataset_id), string(condition_rows.condition(normal_idx)), ...
    obs_sigma_c1, obs_sigma_c2, process_position_sigma, process_clock_sigma, ...
    config.initial_position_sigma_m, config.initial_clock_sigma_m, ...
    relative_stats.relative_diff_E_rms_m(1), relative_stats.relative_diff_N_rms_m(1), relative_stats.relative_diff_U_rms_m(1), ...
    clock_stats.rms_m, clock_stats.mad_sigma_m, clock_stats.clipped_rms_m, ...
    'VariableNames', { ...
        'dataset_id', 'obs_noise_source_condition', ...
        'suggested_obs_sigma_c1_m', 'suggested_obs_sigma_c2_m', ...
        'suggested_process_position_sigma_m', 'suggested_process_clock_sigma_m', ...
        'current_initial_position_sigma_m', 'current_initial_clock_sigma_m', ...
        'relative_diff_E_rms_m', 'relative_diff_N_rms_m', 'relative_diff_U_rms_m', ...
        'clock_diff_rms_m', 'clock_diff_mad_sigma_m', 'clock_diff_clipped_rms_m'});
end

function writeSuggestedConfig(filename, summary)
fid = fopen(filename, 'w');
if fid < 0
    error('Could not write suggested config: %s', filename);
end
cleanup = onCleanup(@() fclose(fid));

fprintf(fid, '%% Suggested NormalKF noise settings generated from data.\n');
fprintf(fid, '%% Copy these lines into normal_kf_experiment.m after the existing noise settings.\n\n');
fprintf(fid, 'config.obs_sigma_c1_m = %.6g;\n', summary.suggested_obs_sigma_c1_m(1));
fprintf(fid, 'config.obs_sigma_c2_m = %.6g;\n', summary.suggested_obs_sigma_c2_m(1));
fprintf(fid, 'config.process_position_sigma_m = %.6g;\n', summary.suggested_process_position_sigma_m(1));
fprintf(fid, 'config.process_clock_sigma_m = %.6g;\n', summary.suggested_process_clock_sigma_m(1));
end

function [residuals, rank_h] = pseudorangeResiduals(obs, idx, pos_xyz, clock_m)
global CC OMGE_G

rho = obs.rho(idx);
sat_xyz = obs.sat_xyz(:, idx);
dtsv = obs.dtsv(idx);
n = numel(rho);
H = zeros(n, 4);
residuals = NaN(n, 1);

for i = 1:n
    tau = rho(i) / CC - clock_m / CC + dtsv(i);
    omegatup = OMGE_G * tau;
    Rz = [cos(omegatup) sin(omegatup) 0; -sin(omegatup) cos(omegatup) 0; 0 0 1];
    rotated_sat = Rz * sat_xyz(:, i);
    range_m = norm(pos_xyz(:) - rotated_sat);
    H(i, 1:3) = (pos_xyz(:) - rotated_sat)' ./ range_m;
    H(i, 4) = 1;
    predicted = range_m + clock_m - CC * dtsv(i);
    residuals(i) = rho(i) - predicted;
end
rank_h = rank(H);
end

function stats = residualStats(residuals, dof, clip_sigma)
residuals = residuals(isfinite(residuals));
stats.sample_count = numel(residuals);
stats.sigma_dof_m = NaN;
stats.sigma_mad_m = NaN;
stats.sigma_clipped_rms_m = NaN;
stats.suggested_sigma_m = NaN;

if isempty(residuals)
    return
end

if dof > 0
    stats.sigma_dof_m = sqrt(sum(residuals.^2) / dof);
end

med = median(residuals);
mad_value = median(abs(residuals - med));
stats.sigma_mad_m = 1.4826 * mad_value;

if stats.sigma_mad_m > 0
    keep = abs(residuals - med) <= clip_sigma * stats.sigma_mad_m;
else
    keep = true(size(residuals));
end
stats.sigma_clipped_rms_m = sqrt(mean(residuals(keep).^2));
stats.suggested_sigma_m = maxFinite([stats.sigma_dof_m, stats.sigma_mad_m, stats.sigma_clipped_rms_m]);
end

function stats = incrementStats(dx, clip_sigma)
dx = dx(isfinite(dx));
stats.rms_m = NaN;
stats.mad_sigma_m = NaN;
stats.clipped_rms_m = NaN;

if isempty(dx)
    return
end

stats.rms_m = sqrt(mean(dx.^2));
med = median(dx);
mad_value = median(abs(dx - med));
stats.mad_sigma_m = 1.4826 * mad_value;

if stats.mad_sigma_m > 0
    keep = abs(dx - med) <= clip_sigma * stats.mad_sigma_m;
else
    keep = true(size(dx));
end
stats.clipped_rms_m = sqrt(mean(dx(keep).^2));
end

function value = clockStatsValue(clock_stats, default_value)
value = maxFinite([clock_stats.clipped_rms_m, clock_stats.mad_sigma_m, clock_stats.rms_m]);
if isnan(value)
    value = default_value;
end
end

function value = maxFinite(values)
values = values(isfinite(values));
if isempty(values)
    value = NaN;
else
    value = max(values);
end
end

function value = minOrNan(x)
x = x(isfinite(x));
if isempty(x)
    value = NaN;
else
    value = min(x);
end
end

function value = medianOrNan(x)
x = x(isfinite(x));
if isempty(x)
    value = NaN;
else
    value = median(x);
end
end

function est_prm = loadIni(root_dir, ini_name)
old_dir = pwd;
cleanup = onCleanup(@() cd(old_dir));
cd(fullfile(root_dir, 'INI'));
eval(ini_name);
end

function xyz0 = initialPosition(est_prm)
if isfield(est_prm, 'coord') && isfield(est_prm.coord, 'rovpos')
    xyz0 = est_prm.coord.rovpos(:);
elseif isfield(est_prm, 'orgxyz')
    xyz0 = est_prm.orgxyz(:);
else
    xyz0 = [0; 0; 0];
end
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

function config = normalizeNoiseConfig(config, root_dir)
required = {'dataset_id', 'base_ini', 'stime', 'etime'};
for i = 1:numel(required)
    if ~isfield(config, required{i}) || isempty(config.(required{i}))
        error('Missing NormalKF config field: %s', required{i});
    end
end

config.dataset_id = char(config.dataset_id);
config.base_ini = char(config.base_ini);
config.block_ranges = configValue(config, 'block_ranges', zeros(0, 3));
config.noise_min_residual_sats = configValue(config, 'noise_min_residual_sats', 5);
config.noise_clip_sigma = configValue(config, 'noise_clip_sigma', 3);
config.process_position_sigma_m = configValue(config, 'process_position_sigma_m', 2);
config.process_clock_sigma_m = configValue(config, 'process_clock_sigma_m', 50);
config.initial_position_sigma_m = configValue(config, 'initial_position_sigma_m', 50);
config.initial_clock_sigma_m = configValue(config, 'initial_clock_sigma_m', 300);

if ~isfield(config, 'output_dir') || isempty(config.output_dir)
    config.output_dir = fullfile('Data', config.dataset_id, 'NormalKF');
end
config.output_dir_abs = makeAbsolutePath(config.output_dir, root_dir);
if ~exist(config.output_dir_abs, 'dir')
    mkdir(config.output_dir_abs);
end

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

function obs = normal_kf_epoch_observations(est_prm, Rnx, Eph, dimsat, angle_xyz, clock_m, config)
%NORMAL_KF_EPOCH_OBSERVATIONS Build masked pseudorange observations.

[data, prn] = data_select_snow2(Rnx, [], [], [], [], [], [], [], [], est_prm);

prn_c1 = prn.r.c1g;
rho_c1 = data.C1G_rov;
[prn_c1, rho_c1] = SetObservables(Rnx, prn_c1, Eph, rho_c1);

prn_c2 = [];
rho_c2 = [];
if isfield(prn.r, 'c2g') && isfield(data, 'C2G_rov')
    prn_c2 = prn.r.c2g;
    rho_c2 = data.C2G_rov;
    [prn_c2, rho_c2] = SetObservables(Rnx, prn_c2, Eph, rho_c2);
end

prn_code = zeros(dimsat, 2);
rho = zeros(dimsat, 2);
for i = 1:numel(prn_c1)
    prn_code(prn_c1(i), 1) = prn_c1(i);
    rho(prn_c1(i), 1) = rho_c1(i);
end
for i = 1:numel(prn_c2)
    prn_code(prn_c2(i), 2) = prn_c2(i);
    rho(prn_c2(i), 2) = rho_c2(i);
end

[prn_a, rho_a, sat_xyz_a, ~, dtsv_a] = sat_posG(Rnx.time, prn_code, Eph, rho, 1, 2);

[prn1, rho1, sat1, dtsv1] = rejectSatellites(prn_a{1, 1}, rho_a{1, 1}, sat_xyz_a{1, 1}, dtsv_a{1, 1}, est_prm);
[prn2, rho2, sat2, dtsv2] = rejectSatellites(prn_a{1, 2}, rho_a{1, 2}, sat_xyz_a{2, 1}, dtsv_a{1, 2}, est_prm);

[prn1, rho1, sat1, dtsv1] = applySkyMask(prn1, rho1, sat1, dtsv1, angle_xyz, est_prm);
[prn2, rho2, sat2, dtsv2] = applySkyMask(prn2, rho2, sat2, dtsv2, angle_xyz, est_prm);

[single_xyz, single_clock_m] = singleSolution(prn1, rho1, sat1, dtsv1, angle_xyz, clock_m);

obs_prn = prn1(:);
obs_rho = rho1(:);
obs_sat = sat1;
obs_dtsv = dtsv1(:);
obs_type = ones(numel(obs_rho), 1);

if config.use_c2
    obs_prn = [obs_prn; prn2(:)];
    obs_rho = [obs_rho; rho2(:)];
    obs_sat = [obs_sat sat2];
    obs_dtsv = [obs_dtsv; dtsv2(:)];
    obs_type = [obs_type; 2 * ones(numel(rho2), 1)];
end

obs = struct();
obs.prn = obs_prn;
obs.rho = obs_rho;
obs.sat_xyz = obs_sat;
obs.dtsv = obs_dtsv;
obs.obs_type = obs_type;
obs.c1_sat_count = numel(prn1);
obs.c2_sat_count = numel(prn2);
obs.unique_sat_count = numel(unique(obs_prn));
obs.obs_count = numel(obs_rho);
obs.single_xyz = single_xyz;
obs.single_clock_m = single_clock_m;
end

function [prn_out, rho_out, sat_out, dtsv_out] = rejectSatellites(prn_in, rho_in, sat_in, dtsv_in, est_prm)
if isempty(prn_in)
    prn_out = [];
    rho_out = [];
    sat_out = zeros(3, 0);
    dtsv_out = [];
    return
end

if isfield(est_prm, 'reject') && isfield(est_prm.reject, 'G')
    reject_list = est_prm.reject.G;
else
    reject_list = [];
end
keep = ~ismember(prn_in, reject_list);
prn_out = prn_in(keep);
rho_out = rho_in(keep);
sat_out = sat_in(:, keep);
dtsv_out = dtsv_in(keep);
end

function [prn_out, rho_out, sat_out, dtsv_out] = applySkyMask(prn_in, rho_in, sat_in, dtsv_in, angle_xyz, est_prm)
if isempty(prn_in)
    prn_out = [];
    rho_out = [];
    sat_out = zeros(3, 0);
    dtsv_out = [];
    return
end

[ele, azi] = azel(angle_xyz(:), sat_in);
azi_deg = mod(azi * 180 / pi, 360);
ele_deg = ele * 180 / pi;

if isfield(est_prm, 'block') && est_prm.block.enable
    blocked = azi_deg >= est_prm.block.az_min & ...
        azi_deg <= est_prm.block.az_max & ...
        ele_deg <= est_prm.block.ele_max;
else
    blocked = false(size(ele_deg));
end

keep = ele_deg > est_prm.mask & ~blocked;
prn_out = prn_in(keep);
rho_out = rho_in(keep);
sat_out = sat_in(:, keep);
dtsv_out = dtsv_in(keep);
end

function [single_xyz, single_clock_m] = singleSolution(prn1, rho1, sat1, dtsv1, angle_xyz, clock_m)
single_xyz = NaN(3, 1);
single_clock_m = NaN;
if numel(prn1) < 4
    return
end

try
    [single_xyz, single_clock_m] = ppls_simple0(sat1, rho1, dtsv1, angle_xyz(:), clock_m, [], [], []);
catch
    single_xyz = NaN(3, 1);
    single_clock_m = NaN;
end
end

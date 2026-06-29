function config = normal_kf_experiment()
%NORMAL_KF_EXPERIMENT Edit this file to run NormalKF on another dataset.

config.dataset_id = '20260525_2';
config.base_ini = 'ini3_20260525_2';

config.stime = '2026/05/25/12/09/26';
config.etime = '2026/05/25/12/17/36';

% Each row is [az_min az_max ele_max]. The normal condition is added automatically.
config.block_ranges = [
    0 60 70
    60 150 70
];

config.use_c2 = false;
config.min_unique_sats = 4;
config.require_full_rank = true;

config.initial_position_sigma_m = 50;
config.initial_clock_sigma_m = 300;
config.process_position_sigma_m = 2;
config.process_clock_sigma_m = 50;
config.obs_sigma_c1_m = 3;
config.obs_sigma_c2_m = 3;

config.compare_enable = true;
config.save_plots = true;
config.plot_formats = {'png', 'fig'};

% Leave these empty for automatic paths based on dataset_id.
config.output_dir = '';
config.relative_file = '';
config.main_mix_dir = '';
end

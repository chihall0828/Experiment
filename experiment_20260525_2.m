function config = experiment_20260525_2()
%EXPERIMENT_20260525_2 Minimal settings for the 2026/05/25 dataset.

spec.dataset_id = '20260525_2';
spec.filename_style = 'compact';

spec.bias_start_time = '2026/05/25/12/06/25';
spec.bias_end_time = '2026/05/25/12/09/25';
spec.run_start_time = '2026/05/25/12/09/26';
spec.run_end_time = '2026/05/25/12/17/36';
spec.bias_skip_epochs = 60;

% ===== Observation covariance setting =====
% Keep the same R coefficients for every condition in this experiment.
% diff_diag_coeff is applied to diagonal terms of the differenced-observation R.
% diff_offdiag_coeff is applied to off-diagonal terms of the same observation type.
spec.R.diff_diag_coeff = 4;
spec.R.diff_offdiag_coeff = 2;

spec.block_ranges = [
    0 60 70
    60 150 70
];

% Each row is [az_min az_max ele_max min_keep seed].
% mode='uniform' removes satellites evenly while using the sector range
% only to decide how many satellites should be removed.
spec.uniform_ranges = [
    0 60 70 3 1
    60 150 70 3 1
];

spec.compare_enable = true;
spec.save_plots = true;
spec.save_origin_aligned_plots = true;
spec.plot_formats = {'png', 'fig'};

config = make_positioning_config(spec);
end

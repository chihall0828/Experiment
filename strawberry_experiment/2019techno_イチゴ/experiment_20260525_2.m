function config = experiment_20260525_2()
%EXPERIMENT_20260525_2 Minimal settings for the 2026/05/25 dataset.

spec.dataset_id = '20260525_2';

spec.bias_start_time = '2026/05/25/12/06/25';
spec.bias_end_time = '2026/05/25/12/09/25';
spec.run_start_time = '2026/05/25/12/09/26';
spec.run_end_time = '2026/05/25/12/17/36';
spec.bias_skip_epochs = 60;

spec.block_ranges = [
    0 60 70
    60 150 70
];

spec.compare_enable = true;
spec.save_plots = true;
spec.save_origin_aligned_plots = true;
spec.plot_formats = {'png', 'fig'};

config = make_positioning_config(spec);
end

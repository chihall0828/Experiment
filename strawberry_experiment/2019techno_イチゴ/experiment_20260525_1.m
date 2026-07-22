function config = experiment_20260525_1()
%EXPERIMENT_20260525_1 Minimal settings for the 2026/05/25 dataset.

spec.dataset_id = '20260525_1';

spec.bias_start_time = '2026/05/25/11/36/49';
spec.bias_end_time = '2026/05/25/11/39/49';
spec.run_start_time = '2026/05/25/11/39/50';
spec.run_end_time = '2026/05/25/11/47/10';
spec.bias_skip_epochs = 60;

spec.block_ranges = [
    0 60 70
    60 120 70
    0 160 70
];

spec.compare_enable = true;
spec.save_plots = true;
spec.save_origin_aligned_plots = true;
spec.plot_formats = {'png', 'fig'};

config = make_positioning_config(spec);
end

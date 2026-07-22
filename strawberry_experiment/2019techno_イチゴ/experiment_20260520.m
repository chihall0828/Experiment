function config = experiment_20260520()
%EXPERIMENT_20260520 Minimal settings for the 2026/05/20 dataset.

spec.dataset_id = '20260520';
spec.filename_style = 'compact';

spec.bias_start_time = '2026/05/20/09/17/44';
spec.bias_end_time = '2026/05/20/09/19/44';
spec.run_start_time = '2026/05/20/09/19/44';
spec.run_end_time = '2026/05/20/09/22/44';
spec.bias_skip_epochs = 10;

spec.block_ranges = [
    120 240 85
    60 120 85
];

spec.compare_enable = true;
spec.save_plots = true;
spec.save_origin_aligned_plots = true;
spec.plot_formats = {'png', 'fig'};

config = make_positioning_config(spec);
end

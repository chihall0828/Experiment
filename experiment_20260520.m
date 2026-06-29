function config = experiment_20260520()
%EXPERIMENT_20260520 Minimal settings for the 2026/05/20 dataset.

spec.dataset_id = '20260520';
spec.filename_style = 'compact';

spec.bias_start_time = '2026/05/20/09/17/44';
spec.bias_end_time = '2026/05/20/09/19/44';
spec.run_start_time = '2026/05/20/09/19/44';
spec.run_end_time = '2026/05/20/09/22/44';
spec.bias_skip_epochs = 10;

% ===== 観測雑音共分散Rの係数 =====
% すべての条件で同じRを使うため，ここで一括管理する
% 対角成分：4
% 非対角成分：2
spec.R.diff_diag_coeff = 4;
spec.R.diff_offdiag_coeff = 2;

% ===== 方位角遮蔽条件 =====
% 各行は[az_min az_max ele_max]
% 指定した方位角範囲にある衛星を除去する
spec.block_ranges = [
    120 240 85
    60 120 85
];

% ===== 満遍なく衛星を除去する条件 =====
% 各行は[az_min az_max ele_max min_keep seed]
% az_min, az_max, ele_max：
%   sectorなら何機落ちるかを数えるために使う
% min_keep：
%   最低限残す衛星数
% seed：
%   満遍なく除去するときの開始位置をずらす値
spec.uniform_ranges = [
    60 120 85 3 1
    120 240 85 3 1
    ];

spec.compare_enable = true;
spec.save_plots = true;
spec.save_origin_aligned_plots = true;
spec.plot_formats = {'png', 'fig'};

config = make_positioning_config(spec);
end

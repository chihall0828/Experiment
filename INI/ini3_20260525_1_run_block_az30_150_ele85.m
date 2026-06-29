ini3_20260525_1;

est_prm.stime = '2026/05/25/11/39/50';
est_prm.etime = '2026/05/25/11/47/10';

est_prm.block.enable  = 1;
est_prm.block.az_min  = 30;
est_prm.block.az_max  = 150;
est_prm.block.ele_max = 85;
est_prm.block.mode = 'sector';

est_prm.save.condition = 'block_az30_150_ele85';
est_prm.save.kf_enable = 1;
est_prm.save.kf_filename = '20260525_1_KF_result_ENU_block_az30_150_ele85';

bias_file = fullfile('..', 'Data', '20260525_1', '20260525_1_Bias_block_az30_150_ele85.csv');
if ~exist(bias_file, 'file')
    error('Bias file not found: %s', bias_file);
end

bias_table = readtable(bias_file);
bias = [bias_table.bias_X_m(1); bias_table.bias_Y_m(1); bias_table.bias_Z_m(1)];

biasmode = 0;
satcomb_mode = 0;

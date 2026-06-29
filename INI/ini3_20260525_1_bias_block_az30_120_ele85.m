ini3_20260525_1_bias;

est_prm.stime = '2026/05/25/11/36/49';
est_prm.etime = '2026/05/25/11/39/49';
est_prm.bias.skip_epochs = 60;

est_prm.block.enable  = 1;
est_prm.block.az_min  = 30;
est_prm.block.az_max  = 120;
est_prm.block.ele_max = 85;
est_prm.block.mode = 'sector';

est_prm.save.condition = 'block_az30_120_ele85';
est_prm.save.bias_enable = 1;
est_prm.save.bias_filename = '20260525_1_Bias_block_az30_120_ele85';
est_prm.save.kf_enable = 0;

bias = [0; 0; 0];
biasmode = 1;
satcomb_mode = 1;

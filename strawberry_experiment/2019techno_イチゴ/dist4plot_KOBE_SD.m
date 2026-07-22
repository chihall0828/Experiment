MEAN_s_E=mean(Result.lspp.pos(1:60,7));
MEAN_e_E=mean(Result.lspp.pos(end-60:end,7));
MEAN_s_N=mean(Result.lspp.pos(1:60,8));
MEAN_e_N=mean(Result.lspp.pos(end-60:end,8));

move=[MEAN_s_E-MEAN_e_E;MEAN_s_N-MEAN_e_N];

MEAN_s_E=mean(Result.lspp.pos_SD(1:60,7));
MEAN_e_E=mean(Result.lspp.pos_SD(end-60:end,7));
MEAN_s_N=mean(Result.lspp.pos_SD(1:60,8));
MEAN_e_N=mean(Result.lspp.pos_SD(end-60:end,8));

move_SD=[MEAN_s_E-MEAN_e_E;MEAN_s_N-MEAN_e_N];
% 
% MEAN_s_E=mean(Result.lspp.pos_SD_B(1:10,7));
% MEAN_e_E=mean(Result.lspp.pos_SD_B(end-9:end,7));
% MEAN_s_N=mean(Result.lspp.pos_SD_B(1:10,8));
% MEAN_e_N=mean(Result.lspp.pos_SD_B(end-9:end,8));
% 
% move_SD_B=[MEAN_s_E-MEAN_e_E;MEAN_s_N-MEAN_e_N];




d=norm(move)
d_SD=norm(move_SD)
% d_SD_B=norm(move_SD_B)
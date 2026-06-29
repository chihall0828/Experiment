function dt = tdiff(time1,time2)

% [Syntax]
% dt = tdiff(time1,time2)
%
% [Argin]
% time1  : time1.week（GPS週番号），time1.sow（週内の秒カウント）が格納された構造体
% time2  : time2.week（GPS週番号），time2.sow（週内の秒カウント）が格納された構造体
% 
% [Argout]
% dt : time1-time2の時刻差 [s]
%
% [Description]
% time1，time2で指定された時刻の差(time1-time2)を求めます．

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% tdiff.m                                                                       %
%                                                                               %
%-------------------------------------------------------------------------------%

dt = (time1.week - time2.week)*604800 + (time1.sow - time2.sow);
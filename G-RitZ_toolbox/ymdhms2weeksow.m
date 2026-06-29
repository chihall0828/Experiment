function weeksow = ymdhms2weeksow(ymdhms)

% [Syntax]
% [week, sow] = ymdhms2weeksow(ymdhms)
%
% [Argin]
% ymdhms  : 年月日時分秒のベクトル(ex. [2016 12 26 1 1 1])
% 
% [Argout]
% weeksow : [GPS週番号, 週内の秒カウント]
%
% [Description]
% ymdhmsで指定された時刻の，GPS週番号(week)と週内の秒カウント(sow: second of week)
% を求めます．weekは通算(ロールオーバー無し)，sowは日曜日0時0分0秒を0とした値です．

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% ymdhms2weeksow.m                                                              %
%                                                                               %
%-------------------------------------------------------------------------------%

Y  = ymdhms(1);
M  = ymdhms(2);
D  = ymdhms(3);
hh = ymdhms(4);
mm = ymdhms(5);
ss = floor(ymdhms(6));
mss = ymdhms(6) - floor(ymdhms(6));

jd = ymd2juliday([Y M D]);
week = fix((jd - 2444245)/7);
dow = mod(jd+1,7);

sow = 86400*dow + 3600*hh + 60*mm + ss + mss;
weeksow = [week, sow];
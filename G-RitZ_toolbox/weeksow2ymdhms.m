function ymdhms = weeksow2ymdhms(weeksow)

% [Syntax]
% ymdhms = weeksow2ymdhms(weeksow)
%
% [Argin]
% weeksow  : [GPS週番号，週内の秒カウント](ex. [1929 90061])
% 
% [Argout]
% ymdhms   : 年月日時分秒のベクトル(ex. [2016 12 26 1 1 1])
%
% [Description]
% weeksowで指定された時刻の年月日時分秒を計算します．

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% weeksow2ymdhms.m                                                              %
%                                                                               %
%-------------------------------------------------------------------------------%

week = weeksow(1);
sow = weeksow(2);
dow = fix(sow/86400);
jd = 2444245 + 7*week + dow;
ymd = juliday2ymd(jd);

a = sow - 86400*dow;
hh = fix(a/3600);
b = a - 3600*hh;
mm = fix(b/60);
ss = b - 60*mm;

ymdhms = [ymd hh mm ss];
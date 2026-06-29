function time = set_time_struct(vec)

% [Syntax]
% time = set_time_struct(vec)
%
% [Argin]
% vec  : 時刻
%        vec = [2010 09 24 12 34 56.001]
%        vec = '2010/9/24/12/34/56.001'
%        vec = [1602 477296]
% 
% [Argout]
% time : 時刻構造体
%
% [Description]
% vecで指定された時刻の，
%  a) 年月日時分秒(ymdhms: year,month,day,hour,minute,second)
%  b) GPS週番号(week)
%  c) 週内の秒カウント(sow: second of week)
%  d) 日内の秒カウント(sod: second of day)
%  e) ユリウス日(jd: Julian day)
%  f) 年内の日カウント(doy: day of year)
%  g) 週内の日カウント(dow: day of week)
% を求め，構造体timeに格納して返します．weekは通算(ロールオーバー無し)，sowは日曜日0時0分0秒を0，
% sodは0時0分0秒を0，jdは整数部分のみ，doyは1月1日を1，dowは日曜日を0とした値です．

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% set_time_struct.m                                                             %
%                                                                               %
%-------------------------------------------------------------------------------%
time = struct('ymdhms', [], 'week', [], 'sow', [], 'sod', [], ...
              'mjd',[], 'jd', [], 'doy', [], 'dow', []);
          
if ischar(vec)                                                  % '2010/09/24/12/34/56'形式の場合
    vec = strrep(vec,'/',' ');                                  % '/'を空白に置換
    vec = str2num(vec);
end

if size(vec, 2) == 6                                            % 年月日時分秒形式を判定
    type = 'ymdhms';
elseif size(vec, 2) == 2                                        % 週番号，週秒形式を判定
    type = 'weeksow';
else
    type = 'NONE';
end    

switch type
    case 'ymdhms'
        time.ymdhms = vec;
        weeksow = ymdhms2weeksow(time.ymdhms);
        time.week = weeksow(1);
        time.sow = weeksow(2);
    case 'weeksow'
        if vec(2) >= 604800 || vec(2) < 0
            w = floor(vec(2)/604800);                           % sowが週をまたいだ場合の処理．
            time.week = vec(1) + w;
            time.sow = vec(2) - 604800 * w;
        else
            time.week = vec(1);
            time.sow = vec(2);
        end
        time.ymdhms = weeksow2ymdhms([time.week time.sow]);
    otherwise
        disp('時刻指定が不正です．')
        return;
end
time.sod = time.ymdhms(4:6) * [3600; 60; 1];
time.mjd = ymd2juliday(time.ymdhms, 'mjd');
time.jd = ymd2juliday(time.ymdhms(1:3));                        % jdは日付部分のみを出力（ymd2julidaiの仕様）
time.doy = time.jd - ymd2juliday([time.ymdhms(1),1,1]) + 1;     % doy計算（1月1日が1）
time.dow = mod(time.jd+1,7);                                    % 曜日計算（日曜日が0）
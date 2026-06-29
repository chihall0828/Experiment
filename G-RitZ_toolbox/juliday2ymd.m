function ymd = juliday2ymd(jd, type)

% [Syntax]
% ymd = juliday2ymd(jd)
% ymd = juliday2ymd(jd, type)
%
% [Argin]
% jd : ユリウス日(type='jd')，または修正ユリウス日(type='mjd')
% type : 'jd'または'mjd'(省略した場合は'jd')
% 
% [Argout]
% ymd  : 年月日のベクトル(ex. [2016 12 26])
%
% [Description]
% jd(ユリウス日または修正ユリウス日)で指定された日の年月日を計算します．
% 本関数は日数部分のみを計算し出力します．時，分，秒を含めた(修正)ユリウス日を引数とすること
% は可能ですが，出力は年月日となります．

%-------------------------------------------------------------------------------%
% G-RitZ Toolbox                                                                %
%                                                                               %
% juliday2ymd.m                                                                 %
%                                                                               %
%-------------------------------------------------------------------------------%

if nargin == 1                                      % デフォルト入力はJD
    type = 'jd';
end

switch type                                         % その日の12時0分0秒に丸める
    case 'jd'                                       % MJDはJDに変換して処理する
        jd = round(jd);
    case 'mjd'
        jd = (round(jd - 0.5) + 0.5) + 2400000.5;
end

a = jd - 1720995 + 13;
Y = fix(a/365.25);

b = fix(jd - ymd2juliday([Y,3,1])) + 1;
if b <= 0
    b = fix(jd - ymd2juliday([Y-1,3,1])) + 1;
    Y = Y - 1;
end
number = [0,31,61,92,122,153,184,214,245,275,306,337];
i=1;
while((i<13)&&(b>number(i)))
    i=i+1;
end
M = i + 1;
D = b - number(i-1);
if M>12
    M = M - 12;
end
if M==1 || M==2
    Y = Y + 1;
end
ymd = [Y,M,D];
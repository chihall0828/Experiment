%-------------------------------------------------------------------------------%
% PPP班イチゴ                                                         %
%                                                                               %
% メインプログラム                                                        %
% 保存するファイル名を確認すること
%-------------------------------------------------------------------------------%
clear
clc

addpath('./G-RitZ_toolbox');
addpath('./LAMBDA');
addpath('./mat');

cd('./INI/');
inifile=input('初期設定ファイル名を拡張子なしで入力して下さい>> \n','s');
eval(inifile);
cd ..

set_global;

%衛星間一重差計算
DD_Carrier_time_test6; 
save('./mat/Base6A.mat');


if ~biasmode
    load('./mat/bias/u2KKK4_bias.mat');
    clearvars -except satcomb subbias;
    load('./mat/Base6A.mat');
end

%提案手法計算
KKK4; 
if biasmode
    save('./mat/bias/u2KKK4_bias.mat');
else
    save('./mat/u2KKK4.mat');
end

%相対測位計算（mainと紐づけるのは危険）
%KKK5
%KKK5fin

fclose('all');
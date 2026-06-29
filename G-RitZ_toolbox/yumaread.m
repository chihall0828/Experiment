function Alm = yumaread(filename)

% [Syntax]
% Alm = yumaread(filename)
%
% [Argin]
% filename  : YUMAアルマナックファイルのファイル名
% 
% [Argout]
% Alm : アルマナックパラメータが格納された構造体配列
%
% [Description]
% filenameで指定されたYUMAアルマナックファイルからアルマナックパラメータを読み取り，
% 構造体配列に格納します．

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% yumaread.m                                                                    %
%                                                                               %
%-------------------------------------------------------------------------------%

Alm(1,35) = struct('id',[],'health',[],'e',[],'toa',[],'deltai',[],...
                   'Omegadot',[],'sqrta',[],'Omega0',[],'omega',[],...
                   'M0',[],'Af0',[],'Af1',[],'week',[]);

yuma_fid = fopen(filename,'rt');
ns = 0;
while 1
    temp = fgetl(yuma_fid);                                 % 1行読み込み
    if temp == -1                                           % EOF の時
        break;
    end
    if ~isempty(temp)
        if strcmp(temp(1:2),'ID')
            ns = ns + 1;
                                     Alm(ns).id       = str2double(temp(28:end));
            temp  = fgetl(yuma_fid); Alm(ns).health   = str2double(temp(28:end));
            temp  = fgetl(yuma_fid); Alm(ns).e        = str2double(temp(28:end));
            temp  = fgetl(yuma_fid); Alm(ns).toa      = str2double(temp(28:end));
            temp  = fgetl(yuma_fid); Alm(ns).deltai   = str2double(temp(28:end));
            temp  = fgetl(yuma_fid); Alm(ns).Omegadot = str2double(temp(28:end));
            temp  = fgetl(yuma_fid); Alm(ns).sqrta    = str2double(temp(28:end));
            temp  = fgetl(yuma_fid); Alm(ns).Omega0   = str2double(temp(28:end));
            temp  = fgetl(yuma_fid); Alm(ns).omega    = str2double(temp(28:end));
            temp  = fgetl(yuma_fid); Alm(ns).M0       = str2double(temp(28:end));
            temp  = fgetl(yuma_fid); Alm(ns).Af0      = str2double(temp(28:end));
            temp  = fgetl(yuma_fid); Alm(ns).Af1      = str2double(temp(28:end));
            temp  = fgetl(yuma_fid); Alm(ns).week     = str2double(temp(28:end));
        end    
    end
end
Alm(ns+1:end) = [];
fclose(yuma_fid);

function [fido, Head] = rinexo_hread3(obs_file)

% [Syntax]
% Head = rinexo_hread3(fid)
%
% [Argin]
% obs_file: RINEX観測データファイル名
% 
% [Argout]
% fido: データファイルのファイル識別子
% Head: ヘッダ情報が格納された構造体
%
% [Description]
% est_prm.rovobsで指定されるRINEX観測データファイルをオープンし，ヘッダ情報を読み取り，
% ファイル識別子fidoとヘッダ情報が格納された構造体Headを返します

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% rinexo_hread3.m                                                               %
%                                                                               %
%-------------------------------------------------------------------------------%

%--- 格納用構造体準備
%--------------------------------------------
Head = struct('Version',   [], 'Markername', [], 'rec_type', [], ...
              'ant_no',    [], 'ant_type',   [], 'app_xyz',  [], ...
              'ant_delta', [], ...
              'no_obs', struct('G', 0, 'R', 0, 'E', 0, 'J', 0, ...
                               'C', 0, 'I',0, 'S',0), ...
              'types',  struct('G', [], 'R', [], 'E', [], 'J', [], ...
                               'C', [], 'I', [], 'S', []), ...
              'dt',        [], 'tofo',       [], 'tolo',     [], ...
              'phase',     [], ...
              'glo',    struct('slot',    [], 'C1C_cpb', [], 'C1P_cpb', [], ...
                               'C2C_cpb', [], 'C2P_cpb', []), ...
              'leap', [], ...
              'firstObsTime', [], 'lastObsTime', [], 'totalEpoch', []);


%--- 観測データファイルのオープン
%--------------------------------------------
fido = fopen(obs_file,'rt');          
if fido == -1
    warning('OBS file (%s) をオープンできません.', obs_file);
    return;
end
          
%--- ヘッダ読み込み
%--------------------------------------------
no_obs = [];                                                                

while ~feof(fido)
    temp = fgetl(fido);
    hlabel = deblank(temp(61:end));                                         % ヘッダラベルによる場合分けを行う
    if strcmp(hlabel, 'END OF HEADER')
        break;
    end
    switch hlabel
        case 'RINEX VERSION / TYPE'
            Head.Version = sscanf(temp(1:9),'%f');
        case 'MARKER NAME'
            Head.Markername = strtrim(temp(1:60));
        case 'REC # / TYPE / VERS'
            Head.rec_type = strtrim(temp(21:40));
        case 'ANT # / TYPE'
            Head.ant_no = strtrim(temp(1:20));
            Head.ant_type = strtrim(temp(21:40));
        case 'APPROX POSITION XYZ'
            Head.app_xyz = sscanf(temp(1:42),'%f%f%f');
        case 'ANTENNA: DELTA H/E/N'
            Head.ant_delta = sscanf(temp(1:42),'%f%f%f');
        case 'SYS / # / OBS TYPES'                                          % ver.3系のヘッダラベル
            sid = strtrim(temp(1));                                         % sid: sat sys id (ex. G, R, E,....)
            no_obs = sscanf(temp(5:7),'%f');
            types = '';
            types = strcat(types,strrep(temp(8:60),' ',''));
            for i = 1 : floor(no_obs / 13)
                temp = fgetl(fido);
                types = strcat(types,strrep(temp(8:60),' ',''));
            end
            Head.no_obs.(sid) = no_obs;                                     % ex.: Head.no_obs.G,R,E....に観測タイプの数を入れる
            for i = 1 : no_obs
                Head.types.(sid){i} = types(3*i-2:3*i);                     % ex.: Head.types.G,R,E...にC1C等を入れる
            end
        case '# / TYPES OF OBSERV'                                          % ver.2系のみのヘッダラベル
            if isempty(no_obs)
                no_obs = sscanf(temp(1:6),'%f');
                types = '';
            end
            types = strcat(types,strrep(temp(11:60),' ',''));
        case 'TIME OF FIRST OBS'                                            % TIME OF FIRST OBS の格納
            dtime = sscanf(temp(1:43),'%6f%6f%6f%6f%6f%13f')';
            if dtime(1) < 80
                dtime(1) = dtime(1) + 2000;
            end
            Head.tofo = set_time_struct(dtime);
        case 'TIME OF LAST OBS'                                             % TIME OF LAST OBS の格納
            dtime = sscanf(temp(1:43),'%6f%6f%6f%6f%6f%13f')';
            if dtime(1) < 80
                dtime(1) = dtime(1) + 2000;
            end
            Head.tolo = set_time_struct(dtime);
        case 'SYS / PHASE SHIFT'                                            % 搬送波シフトの格納
            sid = strtrim(temp(1));
            obs_code = strtrim(temp(3:5));
            cor_app = sscanf(temp(6:14),'%f');
            if ~isempty(sid) && ~isempty(obs_code)
                Head.phase.(sid).(obs_code) = cor_app;                      % Head.phase.(システム名 + 観測量名) に Phase shift の値を格納
            end
        case 'GLONASS SLOT / FRQ #'
            no_slo = sscanf(temp(1:3),'%f');
            sl = 0;
            g = 1;
            for i = 1 : no_slo
                Head.glo.slot(1,g) = sscanf(temp(6+sl*7:7+sl*7),'%d');
                Head.glo.slot(2,g) = sscanf(temp(9+sl*7:10+sl*7),'%d');

                g = g + 1;
                sl = sl + 1;
                if rem(i,8) == 0 && i ~= no_slo
                    temp = fgetl(fido);
                    sl = 0;
                end
            end
        case 'GLONASS COD/PHS/BIS'
            Head.glo.C1C_cpb = sscanf(temp(6:13),'%f');
            Head.glo.C1P_cpb = sscanf(temp(19:26),'%f');
            Head.glo.C2C_cpb = sscanf(temp(32:39),'%f');
            Head.glo.C2P_cpb = sscanf(temp(45:52),'%f');
        case 'INTERVAL'
            Head.dt = sscanf(temp(1:10),'%f');
        case 'LEAP SECONDS'
            Head.leap = sscanf(temp(1:10),'%f');
        otherwise
    end
end

if fix(Head.Version) == 2                                                   % ver2系ではヘッダ情報からシステム毎にデータ数を特定できない
    allsys = {'G', 'R', 'E', 'S', 'J', 'C', 'I'};                           % 全システムに同じ数値，タイプを格納する
    for i = 1 : length(allsys)
        Head.no_obs.(allsys{i}) = no_obs;
        for j = 1 : no_obs
            Head.types.(allsys{i}){j} = types(2*j-1:2*j);
        end
    end
    
end

file_pos = ftell(fido);                                                     % ヘッダ読み込み終了時のファイル位置を記録



%---------------------------------------------------------
%--- 第1エポック，最終エポック時刻，総エポック数を求める
%---------------------------------------------------------
frewind(fido);                                                              % ファイルを初期位置に戻す


txtObs = textscan(fido,'%[^\n\r]');                                         % ファイルの全データを読み込んでtxtObsに1行1セルで格納

tmp = txtObs{:};
S = string(tmp);

nline = length(tmp);                                                        % obsの全行数

switch fix(Head.Version)                                                    % ver2,ver3で分ける
    % ver2系の処理
    case 2
        epoch_ind = regexp(S,'[\d\s]\d\s[\d\s]\d\s[\d\s]\d\s[\d\s]\d\s[\d\s]\d');
                            %epoch timeのパターン(正規表現)で検索.パターンがあれば1
                            %2007/07/10/02/02/02 ->> ?7x7x10?2?2?2 -->> ?:空白または整数, x:空白で検索
        Head.totalEpoch = sum([epoch_ind{:}]);                             %全エポック数

        k = 1;                                                              %はじめのepoch行を探す
        while k <= nline
            if epoch_ind{k} == 1                                                    
                line = tmp{k};
                dtime = sscanf(line(1:25), '%f')';
                if dtime(1) < 80                                            %2079年まで対応
                    dtime(1) = dtime(1) + 2000;
                elseif dtime(1) >= 80
                    dtime(1) = dtime(1) + 1900;
                end
                Head.firstObsTime = set_time_struct(dtime);
                break;
            end
            k = k + 1;
        end
        
        k = nline;                                                          %最後のepoch行を探す
        while k >= 1
            if epoch_ind{k} == 1                                                    
                line = tmp{k};
                dtime = sscanf(line(1:25), '%f')';
                if dtime(1) < 80                                            %2079年まで対応
                    dtime(1) = dtime(1) + 2000;
                elseif dtime(1) >= 80
                    dtime(1) = dtime(1) + 1900;
                end
                Head.lastObsTime = set_time_struct(dtime);
                break;
            end
            k = k - 1;
        end

    % ver3系の処理
    case 3
        epoch_ind = regexp(S,'>');                                          %epoch timeのパターン '>'があれば1
        Head.totalEpoch = sum([epoch_ind{:}]);                              %全エポック数

        k = 1;
        while k <= nline
            if epoch_ind{k} == 1                                                    
                line = tmp{k};
                dtime = sscanf(line(3:29), '%f')';
                Head.firstObsTime = set_time_struct(dtime);
                break;
            end
            k = k + 1;
        end        
        
        k = nline;
        while k >= 1
            if epoch_ind{k} == 1                                                    
                line = tmp{k};
                dtime = sscanf(line(3:29), '%f')';
                Head.lastObsTime = set_time_struct(dtime);
                break;
            end
            k = k - 1;
        end        
end        

fseek(fido, file_pos, 'bof');                                               % ファイル位置をヘッダ読み込み終了位置に戻す


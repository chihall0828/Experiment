function [Eph, Ion, put, freq] = read_eph(est_prm)

% [Syntax]
% [Eph, Ion, put, freq] = read_eph(est_prm)
%
% [Argin]
% est_prm:  データファイル名，読み取り対象システムが指定された構造体
% 
% [Argout]
% Eph:  読み取られた航法データ配列
% Ion:  電離圏補正パラメータ
% put:  時刻変換関連パラメータ
% freq: スロット番号に対応したL1，L2帯中心周波数
%
% [Description]
% ・ RINEX 航法データファイル名，読み取り対象とする衛星システムが指定された構造体
% 　（ est prm ）を受け取り，当該ファイルからデータを読み取って返します．

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% read_eph.m                                                                    %
%                                                                               %
%-------------------------------------------------------------------------------%
             
    eph_file = est_prm.file.rovnav;                                         % navファイル名のセル配列
    nfiles = length(eph_file);                                              % ファイル数
    Ephtmp = cell(1, nfiles);                                               % navファイル毎に読み取り値を一時保存するセル配列を作成
    
    use = struct('G', true, 'R', true, 'J', true, 'E', true, ...            % 読み取り有無を指定．既定値：「読み取り」
                 'C', true, 'I', true, 'S', true);
    if isfield(est_prm, 'gps'); use.G = est_prm.gps; end
    if isfield(est_prm, 'glo'); use.R = est_prm.glo; end
    if isfield(est_prm, 'qzs'); use.J = est_prm.qzs; end
    if isfield(est_prm, 'gal'); use.E = est_prm.gal; end
    if isfield(est_prm, 'bds'); use.C = est_prm.bds; end
    if isfield(est_prm, 'irn'); use.I = est_prm.irn; end
    if isfield(est_prm, 'sbs'); use.S = est_prm.sbs; end

    % 変数初期化
    Ion.gps = struct('a', [], 'b', []);
    Ion.qzs = struct('a', [], 'b', []);
    Ion.gal = struct('a', []);
    Ion.bds = struct('a', [], 'b', []);
    Ion.irn = struct('a', [], 'b', []);
    put = struct('utc', [], 'dtsys', [], 'leap', [], ...
                 'gal2utc', [], 'gps2utc', [], 'sbs2utc', [], ...
                 'glo2utc', [], 'gps2gal', [], 'glo2gps', [], ...
                 'qzs2gps', [], 'qzs2utc', [], 'bds2utc', [], ...
                 'irn2utc', [], 'irn2gps', []);
    
    freq = NaN(2,30);
    
    for j = 1 : nfiles
        if ~isempty(eph_file{j})
            fide = fopen(eph_file{j},'rt');
        else
            continue;
        end
        if fide == -1
            warning('NAV file (%s) をオープンできません.', eph_file{j});
            return;
        end

        eph_f = textscan(fide,'%s','Delimiter', '\n', 'whitespace', '');    % ファイルを一気に読み込み
        if length(eph_f) == 1
            eph_f = eph_f{1};
        end
        fclose(fide);

        %%%----------- ヘッダ部分読み込み --------------------
        [Navhead, Ion, put, n_h] = rinexn_head(eph_f, Ion, put);            % n_h: ヘッダの行数, Ionとputは書き足していく

        %%----------- データ部分読み込み --------------------
        if strcmp(Navhead.type,'N') && ( ...                                % GPS, GALILLEO, QZS, BEIDOU, IRNSS
               (strcmp(Navhead.obs_type, ' ') && use.G) || ...              % ver2-GPS
               (strcmp(Navhead.obs_type, 'G') && use.G) || ...              % ver3-GPS
               (strcmp(Navhead.obs_type, 'E') && use.E) || ...              % ver3(ver2 QZS Ext)-GALILEO
               (strcmp(Navhead.obs_type, 'J') && use.J) || ...              % ver3(ver2 QZS Ext)-QZS
               (strcmp(Navhead.obs_type, 'C') && use.C) || ...              % ver3-BeiDou
               (strcmp(Navhead.obs_type, 'I') && use.I) )                   % ver3-IRNSS
            Ephtmp{j} = read_GEJCI(eph_f, n_h, Navhead);
        elseif (strcmp(Navhead.type,    'G') && use.R) || ...               % ver2-GLONASS
               (strcmp(Navhead.type,    'H') && use.S) || ...               % ver2-SBAS
               (strcmp(Navhead.obs_type,'R') && use.R) || ...               % ver3-GLONASS
               (strcmp(Navhead.obs_type,'S') && use.S)                      % ver3-SBAS
            [Ephtmp{j}, freq] = read_RS(eph_f, n_h, Navhead, put, freq);
        elseif strcmp(Navhead.obs_type,'M')                                 % ver3-Mixed
            [Ephtmp{j}, freq] = read_Mixed(eph_f, n_h, put, freq, use);
        end
    end
    Eph = [Ephtmp{:}];                                                      % セル配列を行列に結合

end % end of function [read_eph]


%%%----------- ヘッダ部分読み込み --------------------
function [Navhead, Ion, put, i] = rinexn_head(eph_f, Ion, put)
    Navhead = struct('Version',[],'type',[],'obs_type',[]);

    i = 0;                                                                  % ヘッダ行カウンタ
    flen = length(eph_f);                                                   % 全行数
    while 1
        i = i + 1;
        if i > flen
            break;
        end
        temp = eph_f{i};

        if contains(temp, 'END OF HEADER')
            break;
        elseif contains(temp,'RINEX VERSION / TYPE')                        % Version 読み込み
            Navhead.Version = sscanf(temp(1:9),'%f');
            Navhead.ver = fix(Navhead.Version);                             % 2or3に丸め込み
            Navhead.type = temp(21);                                        % N,G,H
            Navhead.obs_type = temp(41);                                    % G,R,E,J,C,I,S
        elseif contains(temp,'ION ALPHA')
            Ion.gps.a = formattedread_D(temp,[2,12,12,12,12]);              % Ver 2.10以前は衛星毎のパラメータ区別が無いので
        elseif contains(temp,'ION BETA')                                    % gpsにまとめて格納する
            Ion.gps.b = formattedread_D(temp,[2,12,12,12,12]);
        elseif contains(temp,'IONOSPHERIC CORR')                            % Ion パラメータを読み込み (各種衛星で場合分け)
            if strcmp(temp(1:4),'GPSA')                                     % GPS ION.Alpha
                Ion.gps.a = formattedread_D(temp,[5,12,12,12,12]);
            elseif strcmp(temp(1:4),'GPSB')                                 % GPS ION.Beta
                Ion.gps.b = formattedread_D(temp,[5,12,12,12,12]);
            elseif strcmp(temp(1:4),'QZSA')                                 % QZS ION.Alpha
                Ion.qzs.a = formattedread_D(temp,[5,12,12,12,12]);
            elseif strcmp(temp(1:4),'QZSB')                                 % QZS ION.Beta
                Ion.qzs.b = formattedread_D(temp,[5,12,12,12,12]);
            elseif strcmp(temp(1:3),'GAL')                                  % GALLILEO ION.Alpha
                Ion.gal.a = formattedread_D(temp,[5,12,12,12,12]);
            elseif strcmp(temp(1:4),'BDSA')                                 % Beidou ION.Alpha
                Ion.bds.a = formattedread_D(temp,[5,12,12,12,12]);
            elseif strcmp(temp(1:4),'BDSB')                                 % Beidou ION.Beta
                Ion.bds.b = formattedread_D(temp,[5,12,12,12,12]);
            elseif strcmp(temp(1:4),'IRNA')                                 % IRNSS ION.Alpha
                Ion.irn.a = formattedread_D(temp,[5,12,12,12,12]);
            elseif strcmp(temp(1:4),'IRNB')                                 % IRNSS ION.Beta
                Ion.irn.b = formattedread_D(temp,[5,12,12,12,12]);
            end
        elseif contains(temp,'CORR TO SYSTEM TIME')
            put.dtsys = formattedread_D(temp,[0,6,6,6,22]);
        elseif contains(temp,'DELTA-UTC')                                   % utc (ver2)
            put.utc = formattedread_D(temp,[3,19,19,9,9]);
        elseif contains(temp,'TIME SYSTEM CORR')                            % utc読み込み(各種衛星で場合分け)
            if strcmp(temp(1:4), 'GPUT')                                    % GPS to utc
                put.gps2utc = formattedread_D(temp,[5,17,16,7,5]);
            elseif strcmp(temp(1:4), 'GPGA')                                % GPS to GAL
                put.gps2gal = formattedread_D(temp,[5,17,16,7,5]);
            elseif strcmp(temp(1:4), 'GAUT')                                % GAL to utc
                put.gal2utc = formattedread_D(temp,[5,17,16,7,5]);
            elseif strcmp(temp(1:4), 'SBUT')                                % SBS to utc
                put.sbs2utc = formattedread_D(temp,[5,17,16,7,5]);
            elseif strcmp(temp(1:4), 'GLUT')                                % GLO to utc
                put.glo2utc = formattedread_D(temp,[5,17,16,7,5]);
            elseif strcmp(temp(1:4), 'GLGP')                                % GLO to gps
                put.glo2gps = formattedread_D(temp,[5,17,16,7,5]);
            elseif strcmp(temp(1:4), 'QZUT')                                % QZS to utc
                put.qzs2utc = formattedread_D(temp,[5,17,16,7,5]);
            elseif strcmp(temp(1:4), 'QZGP')                                % QZS to gps
                put.qzs2gps = formattedread_D(temp,[5,17,16,7,5]);
            elseif strcmp(temp(1:4), 'BDUT')                                % BDS to utc
                put.bds2utc = formattedread_D(temp,[5,17,16,7,5]);
            elseif strcmp(temp(1:4), 'IRUT')                                % IRN to utc
                put.irn2utc = formattedread_D(temp,[5,17,16,7,5]);
            elseif strcmp(temp(1:4), 'IRGP')                                % IRN to gps
                put.irn2gps = formattedread_D(temp,[5,17,16,7,5]);
            end
        elseif contains(temp,'LEAP SECONDS')
            put.leap = formattedread_D(temp,[0,6,6,6,6]);
        end
    end % end of while 1
end % end of function [rinexn_head]


%%%----------- データ部分読み込み（GEJCI） --------------------
function [Eph] = read_GEJCI(eph_f, i, Navhead)
    prn_offset = struct('G',0,  'R',100,'E',200,'J',300,...
                        'C',400,'I',500,'S',600);
    Eph_mat = zeros(38,60000);
    prn_time = zeros(7,60000);
    k = 0;
    flen = length(eph_f);                                                   % 全行数
    while 2
        i = i + 1;
        if i > flen                                                         % 最終行を超えたら終了
            break;
        end
        temp = eph_f{i};
        k = k + 1;                                                          % データ(ブロック)数カウント
        if Navhead.ver == 2                                                 % Ver2系
            sys = 'G';
            r1 = formattedread_D(temp,[0,3,3,3,3,3,2,5,19,19,19]);          % データ1行目読み込み
            % ver2の(type:N)はGPSなのでPRNは書き換え無し
            if r1(2) < 80                                                   % 西暦を4桁に変換
                r1(2) = r1(2) + 2000;
            elseif r1(2) >= 80
                r1(2) = r1(2) + 1900;
            end
            i = i + 1;
            temp = eph_f{i};
            r2 = formattedread_D(temp,[3,19,19,19,19]);                     % データ2-8行目読み込み
            i = i + 1;
            temp = eph_f{i};
            r3 = formattedread_D(temp,[3,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r4 = formattedread_D(temp,[3,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r5 = formattedread_D(temp,[3,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r6 = formattedread_D(temp,[3,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r7 = formattedread_D(temp,[3,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r8 = formattedread_D(temp,[3,19,19]);
        elseif Navhead.ver == 3                                             % ver3系
            sys = temp(1);                                                  % 衛星システムGEJCI
            r1 = formattedread_D(temp,[1,3,5,3,3,3,3,2,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r2 = formattedread_D(temp,[4,19,19,19,19]);                     % データ2-8行目読込
            i = i + 1;
            temp = eph_f{i};
            r3 = formattedread_D(temp,[4,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r4 = formattedread_D(temp,[4,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r5 = formattedread_D(temp,[4,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r6 = formattedread_D(temp,[4,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r7 = formattedread_D(temp,[4,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r8 = formattedread_D(temp,[4,19,19]);

            r1(1) = r1(1) + prn_offset.(sys);                               % PRNにオフセットをかける
        end
        
        rdat = [r1 r2 r3 r4 r5 r6 r7 r8 NaN NaN]';
        %必要なデータが欠けている場合は読み込みを中止して次のデータに移る．1～35が必須． GPSのみ
        if any(isnan(rdat(1:35))) && strcmp(sys,'G')  
            k = k-1;
            continue;
        end
        
        % 同じtoc, 同じ衛星番号の時読み込まない
        check_prn = find(prn_time(1,:) == rdat(1) & prn_time(2,:) == rdat(2) ...
            & prn_time(3,:) == rdat(3)  & prn_time(4,:) == rdat(4) ...
            & prn_time(5,:) == rdat(5)  & prn_time(6,:) == rdat(6) ...
            & prn_time(7,:) == rdat(7), 1);
        if ~isempty(check_prn)
            k = k - 1;
            continue;
        end
        prn_time(:,k) = rdat(1:7);
        
        Eph_mat(:,k) = rdat;

    end % end of while 2
    Eph = Eph_mat(:,1:k);                                                   % データのない部分を削除
end % end of function [read_GEJCI]


%%%----------- データ部分読み込み（RS） --------------------
function [Eph, freq] = read_RS(eph_f, i, Navhead, put, freq)
    prn_offset = struct('G',0,  'R',100,'E',200,'J',300,...
                        'C',400,'I',500,'S',600);
    Eph_mat = zeros(38,2000);
    prn_time = zeros(7,60000);
    
    if (Navhead.type == 'G'); sys = 'R'; end                                % システム識別をver3に合わせる
    if (Navhead.type == 'H'); sys = 'S'; end
    
    k = 0;
    flen = length(eph_f);                                                   % 全行数
    while 3
        i = i + 1;
        if i > flen
            break;
        end
        temp = eph_f{i};
        k = k + 1;                                                          % データ(ブロック)数カウント
        if Navhead.ver == 2                                                 % ver2系
            r1 = formattedread_D(temp,[0,3,3,3,3,3,2,5,19,19,19]);          % データ1行目読み込み
            if r1(2) < 80                                                   %西暦を4桁に変換
                r1(2) = r1(2) + 2000;
            elseif r1(2) >= 80
                r1(2) = r1(2) + 1900;
            end
            i = i + 1;
            temp = eph_f{i};
            r2 = formattedread_D(temp,[3,19,19,19,19]);                     % データ2-8行目読み込み
            i = i + 1;
            temp = eph_f{i};
            r3 = formattedread_D(temp,[3,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r4 = formattedread_D(temp,[3,19,19,19,19]);
        elseif Navhead.ver == 3
            sys = temp(1);                                                  % 衛星システム
            r1 = formattedread_D(temp,[1,3,5,3,3,3,3,2,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r2 = formattedread_D(temp,[4,19,19,19,19]);                     % データ2-4行目読み込み
            i = i + 1;
            temp = eph_f{i};
            r3 = formattedread_D(temp,[4,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r4 = formattedread_D(temp,[4,19,19,19,19]);
        end
       
        r5 = NaN(1,4);
        if strcmp(sys,'R')
            if isempty(put.leap)
                put.leap = leap_find(r1(2:7));
            end
            Rgpst = datevec(datenum(r1(2:7)) + (put.leap(1)/86400));        % UTC→GPS Time
            Rtime = set_time_struct(Rgpst);
            r5(1) = Rtime.sow;
            r5(2) = Rtime.week;
            r5(3) = r3(4) * 0.5625e6 + 1.602e9;
            r5(4) = r3(4) * 0.4375e6 + 1.246e9;
            if isnan(freq(1,r1(1)))
                freq(1,r1(1)) = r5(3);
                freq(2,r1(1)) = r5(4);
            end
        elseif strcmp(sys,'S')
            Rtime = set_time_struct(r1(2:7));
            r5(1) = Rtime.sow;
            r5(2) = Rtime.week;
        end
        
        r6 = NaN(1,4);
        r7 = NaN(1,4);
        r8 = NaN(1,2);

        r1(1) = r1(1) + prn_offset.(sys);                                   % PRNにオフセットをかける
        
        rdat = [r1 r2 r3 r4 r5 r6 r7 r8 NaN NaN]';
        
        %必要なデータが欠けている場合は読み込みを中止して次のデータに移る．1～22が必須．
        if any(isnan(rdat(1:22))) && strcmp(sys,'R')
            k = k-1;
            continue;
        end
        
        % 同じtoc, 同じ衛星番号の時読み込まない
        check_prn = find(prn_time(1,:) == rdat(1) & prn_time(2,:) == rdat(2) ...
            & prn_time(3,:) == rdat(3)  & prn_time(4,:) == rdat(4) ...
            & prn_time(5,:) == rdat(5)  & prn_time(6,:) == rdat(6) ...
            & prn_time(7,:) == rdat(7), 1);
        if ~isempty(check_prn)
            k = k - 1;
            continue;
        end
        prn_time(:,k) = rdat(1:7);
        
        Eph_mat(:, k) = rdat;

    end % end of while 3
    Eph = Eph_mat(:,1:k);                                                   % データのない部分を削除
end % end of function [read_RS]


%%%----------- データ部分読み込み（Mixed） --------------------
function [Eph, freq] = read_Mixed(eph_f, i, put, freq, use)
    prn_offset = struct('G',0,  'R',100,'E',200,'J',300,...
                        'C',400,'I',500,'S',600);
    Eph_mat = zeros(38,60000);
    prn_time = zeros(7,60000);
    k = 0;
    flen = length(eph_f);                                                   % 全行数
    while 2
        i = i + 1;
        if i > flen
            break;
        end
        temp = eph_f{i};
        k = k + 1;                                                          % データ(ブロック)数カウント
        
        sys = temp(1);                                                  
        if strcmp(sys,'G') || strcmp(sys,'E') || strcmp(sys,'J') || ...     % GEJCI(8行フォーマット)の処理
                strcmp(sys,'C') || strcmp(sys,'I')
            if use.(sys) == false                                           % 使わないシステムの場合は読み飛ばす
                    rdat = [];
                    i = i + 7;
                    k = k - 1;
                    continue
            end
            r1 = formattedread_D(temp,[1,3,5,3,3,3,3,2,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r2 = formattedread_D(temp,[4,19,19,19,19]);                     % データ2-8行目読み込み
            i = i + 1;
            temp = eph_f{i};
            r3 = formattedread_D(temp,[4,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r4 = formattedread_D(temp,[4,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r5 = formattedread_D(temp,[4,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r6 = formattedread_D(temp,[4,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r7 = formattedread_D(temp,[4,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r8 = formattedread_D(temp,[4,19,19]);
            if length(r8) <= 1
                r8(2) = 0;
            end
                
            r1(1) = r1(1) + prn_offset.(sys);                               % PRNにオフセットをかける
                
            rdat = [r1 r2 r3 r4 r5 r6 r7 r8 NaN NaN]';
            
            %必要なデータが欠けている場合は読み込みを中止して次のデータに移る．1～35が必須．GPSのみ
            if any(isnan(rdat(1:35))) && strcmp(sys,'G')
                k = k-1;
                continue;
            end
            
        elseif strcmp(sys,'R') || strcmp(sys,'S')                           % GS(4行フォーマット)の処理
            if use.(sys) == false 
                    rdat = [];
                    i = i + 3;
                    k = k - 1;
                    continue
            end
            r1 = formattedread_D(temp,[1,3,5,3,3,3,3,2,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r2 = formattedread_D(temp,[4,19,19,19,19]);                     %データの2-8行目を読み込み
            i = i + 1;
            temp = eph_f{i};
            r3 = formattedread_D(temp,[4,19,19,19,19]);
            i = i + 1;
            temp = eph_f{i};
            r4 = formattedread_D(temp,[4,19,19,19,19]);
            
            r5 = NaN(1,4);
            
            if strcmp(sys,'R')
                if isempty(put.leap)
                    put.leap = leap_find(r1(2:7));
                end                                                         % UTC→GPS Time
                Rgpst = datevec(datenum(r1(2:7)) + (put.leap(1)/86400));
                Rtime = set_time_struct(Rgpst);
                r5(1) = Rtime.sow;
                r5(2) = Rtime.week;
                r5(3) = r3(4) * 0.5625e6 + 1.602e9;
                r5(4) = r3(4) * 0.4375e6 + 1.246e9;
                if isnan(freq(1,r1(1)))
                    freq(1,r1(1)) = r5(3);
                    freq(2,r1(1)) = r5(4);
                end
            elseif strcmp(sys,'S')
                Rtime = set_time_struct(r1(2:7));
                r5(1) = Rtime.sow;
                r5(2) = Rtime.week;
            end
            
            r6 = NaN(1,4);
            r7 = NaN(1,4);
            r8 = NaN(1,2);
            
            r1(1) = r1(1) + prn_offset.(sys);                               % PRNにオフセットをかける
            
            rdat = [r1 r2 r3 r4 r5 r6 r7 r8 NaN NaN]';
            %必要なデータが欠けている場合は読み込みを中止して次のデータに移る．1～22が必須．
            if any(isnan(rdat(1:22))) && strcmp(sys,'R')  
                k = k-1;
                continue;
            end
        end
        
        if isempty(rdat)
            continue
        end
        
        % 同じtoc, 同じ衛星番号の時読み込まない
        check_prn = find(prn_time(1,:) == rdat(1) & prn_time(2,:) == rdat(2) ...
            & prn_time(3,:) == rdat(3)  & prn_time(4,:) == rdat(4) ...
            & prn_time(5,:) == rdat(5)  & prn_time(6,:) == rdat(6) ...
            & prn_time(7,:) == rdat(7), 1);
        if ~isempty(check_prn)
            k = k - 1;
            continue;
        end
        prn_time(:,k) = rdat(1:7);
        Eph_mat(:,k) = rdat;
        
    end
    Eph = Eph_mat(:,1:k);
end % end of function [read_Mixed]


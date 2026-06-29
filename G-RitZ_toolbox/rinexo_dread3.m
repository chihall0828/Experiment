function Rnx = rinexo_dread3(fid, Head)

% [Syntax]
% Rnx = rinexo_dread3(fid, Head)
%
% [Argin]
% fid:  RINEX観測データファイルのファイル識別子
% Head: ヘッダ情報が格納された構造体
% 
% [Argout]
% Rnx: 1エポック分のデータが格納された構造体
%
% [Description]
% fidで指定されるRINEX観測データファイルから1エポック分のデータを読み取り，
% 構造体Rnxに格納して返します

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% rinexo_hread3.m                                                               %
%                                                                               %
%-------------------------------------------------------------------------------%
    Version = fix(Head.Version);                                            % Versionを読む
    switch Version
        case 2
            Rnx = read_ver2(fid,Head);
        case 3
            Rnx = read_ver3(fid,Head);
    end

end % end of function [rinexo_dread3]

%------------- RINEX 2.00 ~ 用のデータ読み込み関数 ------------------------------
function [Rnx] = read_ver2(fid, Head)
    prn_offset = struct('G',0,  'R',100,'E',200,'J',300, ...                % PRNオフセット定義
                        'C',400,'I',500,'S',600);
    cnt = struct('G',0,'R',0,'E',0,'S',0,'J',0,'C',0,'I',0);                % cnt.(system名)で各衛星の数をカウントする
    no_obs = Head.no_obs.G;                                                 % ver2系：Head.no_obs.gpsが代表値(rinexo_hread3の仕様)
    types = Head.types.G;                                                   % ver2系：Head.types.gpsが代表値(rinexo_hread3の仕様)
    Rnx = [];

    syslet = 'GREJCIS';
    for i = 1 : 6                                                           % データ格納用構造体準備．既定値はempty
        for j = 1 : no_obs
            data.(syslet(i)).(types{j}) = [];
        end
    end

    while 1 
        temp  = fgetl(fid);                                                 % 1行読み込み
        if isempty(temp) || feof(fid)
            break;
        end

        %イベントフラグの確認-------------------------------------------------------------
        %イベントフラグ>1の場合は読み飛ばし処理を行う
        ef = sscanf(temp(29),'%f');                                         % イベントフラグ読み込み
        if ef > 1
            c_line = sscanf(temp(32),'%f');                                 % コメント行の数
            for i = 1 : c_line
                temp = fgetl(fid);
                fprintf('Skipped: %s\n',temp)                               % 読み飛ばしたコメント行の表示
            end
            temp = fgetl(fid);                                              % コメント行の次の行の読み出し
        end
        %時刻情報読み込み----------------------------------------------------------------
        dtime = sscanf(temp(2:26), '%f')';
        if dtime(1) < 80                                                    % 2079年まで対応
            dtime(1) = dtime(1) + 2000;
        elseif dtime(1) >= 80
            dtime(1) = dtime(1) + 1900;
        end
        time = set_time_struct(dtime);                                      % エポックの時刻情報を格納

        %衛星番号(PRN)と衛星の種類（エポック行）を読み込み---------------------------------
        satnum = sscanf(temp(30:32),'%f');                                  % 衛星数
        if satnum == 0                                                      % 衛星がなければ次のエポックに進む
            Rnx.time = time;                                                % 衛星がなければ時刻だけセットして返す
            return;
        end
        if length(temp) == 80                                               % 受信機時計誤差が記録無し，空白無しで改行になった場合の対処
            dtrc = sscanf(temp(69:80), '%f');                               % 受信機時計誤差情報
        else
            dtrc = NaN;
        end

        sys = blanks(satnum);
        prn = NaN(satnum,1);
        for i = 1 : satnum
            if mod(i,12) == 1
                j = 33;
                if i>12
                    temp = fgetl(fid);
                end
            end
            sys(i) = temp(j);                                               % 例: sys = 'GGRJERGG'   
            prn(i) = sscanf(temp(j+1:j+2), '%f');
            prn(i) = prn(i) + prn_offset.(sys(i));                          % PRNにオフセットをかける
            j = j + 3;
        end

        %-データ行の読み込み----------------------------------------------------------------
        rdat = NaN(satnum, no_obs);
        lldat = NaN(satnum, no_obs);
        strdat = NaN(satnum, no_obs);

        for i = 1 : satnum
            for j = 1 : no_obs
                if mod(j,5)==1
                    t = fgetl(fid);
                    temp = [t blanks(80-length(t))];                        % 規定外：LLI，Strength無しで改行など．80桁に満たない場合の対処
                    k = 1;                                                  % 80桁になるように空白を加える
                end
                r = sscanf(temp(k:k+13), '%f');
                ll = sscanf(temp(k+14),'%f');
                str = sscanf(temp(k+15),'%f');
                if ~isempty(r)
                    rdat(i,j) = r;
                    k = k + 16;
                end
                if ~isempty(ll)
                    lldat(i,j) = ll;
                end
                if ~isempty(str)
                    strdat(i,j) = str;
                end

            end
            cnt.(sys(i)) = cnt.(sys(i)) + 1;
            for j = 1:no_obs
                data.(sys(i)).(types{j})(cnt.(sys(i)),1) = rdat(i,j);
                lli.(sys(i)).(types{j})(cnt.(sys(i)),1) = lldat(i,j);
                strength.(sys(i)).(types{j})(cnt.(sys(i)),1) = strdat(i,j);
            end
        end

        %--------------------------------------------
        Rnx.time = time;                                                    % 出力用構造体に格納
        Rnx.dtrc = dtrc;
        Rnx.prn = prn;
        Rnx.sys = sys;
        Rnx.data = data;
        Rnx.lli = lli;
        Rnx.strength = strength;
        Rnx.index.G = strfind(Rnx.sys,'G');
        Rnx.index.R = strfind(Rnx.sys,'R');
        Rnx.index.S = strfind(Rnx.sys,'S');
        Rnx.index.E = strfind(Rnx.sys,'E');
        Rnx.index.C = strfind(Rnx.sys,'C');
        Rnx.index.J = strfind(Rnx.sys,'J');
        Rnx.index.I = strfind(Rnx.sys,'I');

        return;
    end
end % end of function [read_ver3]

%--------------------- RINEX Ver 3.0 ~用の読み込み関数 -------------------------------------
function [Rnx] = read_ver3(fid,Head)
    prn_offset = struct('G',0,  'R',100,'E',200,'J',300,...                 % PRNオフセット定義
                        'C',400,'I',500,'S',600);
    cnt=struct('G',0,'R',0,'E',0,'J',0,'C',0,'I',0,'S',0);                  % cnt.(system名)で各衛星の数をカウントする
    Rnx = [];

    data=struct('G',[],'R',[],'E',[],'J',[],'C',[],'I',[],'S',[]);          % データ格納用構造体初期化
    lli=struct('G',[],'R',[],'E',[],'J',[],'C',[],'I',[],'S',[]);          % データ格納用構造体初期化
    strength=struct('G',[],'R',[],'E',[],'J',[],'C',[],'I',[],'S',[]);          % データ格納用構造体初期化
    syslet = 'GREJCIS';
    for i = 1 : 6                                                           % データ格納用構造体準備．既定値はempty
        types = Head.types.(syslet(i));
        no_obs = Head.no_obs.(syslet(i));
        for j = 1 : no_obs
            data.(syslet(i)).(types{j}) = [];
            lli.(syslet(i)).(types{j}) = [];
            strength.(syslet(i)).(types{j}) = [];
        end
    end
    
    while 1
        temp  = fgetl(fid);                                                 % 1行読み込み
        if isempty(temp) || feof(fid)
            break;
        end

        %イベントフラグの確認-------------------------------------------------------------
        %イベントフラグ>1の場合は読み飛ばし処理を行う
        ef = sscanf(temp(33),'%f');                                         %イベントフラグ読み込み
        if ef > 1
            c_line = sscanf(temp(34),'%f');                                 %コメント行の数
            for i = 1 : c_line
                temp = fgetl(fid);
                fprintf('Skipped: %s\n',temp)                               % 読み飛ばしたコメント行の表示
            end
            temp = fgetl(fid);                                              % コメント行の次の行の読み出し
        end
        %時刻情報読み込み----------------------------------------------------------------
        dtime = sscanf(temp(2:30), '%f')';
        time = set_time_struct(dtime);                                      % エポックの時刻情報を格納
        if length(temp) == 80                                               % 受信機時計誤差が記録無し，空白無しで改行になった場合の対処
            dtrc = sscanf(temp(69:80), '%f');                               % 受信機時計誤差情報
        else
            dtrc = NaN;
        end
        satnum = sscanf(temp(33:35),'%f');                                  % エポックでの衛星の数

        sys = blanks(satnum);
        prn = NaN(satnum, 1);

        %-データ行の読み込み----------------------------------------------------------------
        rdat = NaN(satnum, 32);
        lldat = NaN(satnum, 32);
        strdat = NaN(satnum, 32);
        for i = 1 : satnum
            temp = fgetl(fid);
            sys(i) = temp(1);
            prn(i) = sscanf(temp(2:3),'%f');

            %-------------------------------- 各種衛星ごとに別の観測量が入っているため分ける -------------------

            no_obs = Head.no_obs.(sys(i)); 
            types = Head.types.(sys(i)); 
            prn(i) = prn(i) + prn_offset.(sys(i));                          % PRNにオフセットをかける
            k = 4;
            %------------------------------ データ部分の読み込み -----------------------------------------
            for j = 1 : no_obs
                r = sscanf(temp(k:min(k+13,length(temp))), '%f');
                ll = sscanf(temp(min(k+14,length(temp))),'%f');
                str = sscanf(temp(min(k+15,length(temp))),'%f');
                if ~isempty(r) 
                    rdat(i,j) = r;
                    k = k + 16;
                else
                    rdat(i,j) = NaN;
                    k = k + 16;
                end
                if ~isempty(ll)
                    lldat(i,j) = ll;
                else
                    lldat(i,j) = NaN;
                end
                if ~isempty(str)
                    strdat(i,j) = str;
                else
                    strdat(i,j) = NaN;
                end
            end

            cnt.(sys(i)) = cnt.(sys(i)) + 1;
            for j = 1:no_obs
                data.(sys(i)).(types{j})(cnt.(sys(i)),1) = rdat(i,j);
                lli.(sys(i)).(types{j})(cnt.(sys(i)),1) = lldat(i,j);
                strength.(sys(i)).(types{j})(cnt.(sys(i)),1) = strdat(i,j);
            end
        end

        Rnx.time = time;                                                    % 出力用構造体に格納
        Rnx.dtrc = dtrc;
        Rnx.prn = prn;
        Rnx.sys = sys;
        Rnx.data = data;
        Rnx.lli = lli;
        Rnx.strength = strength;
        Rnx.index.G = strfind(Rnx.sys,'G');
        Rnx.index.R = strfind(Rnx.sys,'R');
        Rnx.index.S = strfind(Rnx.sys,'S');
        Rnx.index.E = strfind(Rnx.sys,'E');
        Rnx.index.C = strfind(Rnx.sys,'C');
        Rnx.index.J = strfind(Rnx.sys,'J');
        Rnx.index.I = strfind(Rnx.sys,'I');
        return;
    end
end % end of function [read_ver3]

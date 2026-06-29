function column = eph_search(time, prn, Eph_mat)

% [Syntax]
% column = eph_search(Eph_mat, prn, time)
%
% [Argin]
% Eph_mat: エフェメリスが格納された配列(read_ephの出力)
% prn:     対象とする衛星番号
% time:    時刻構造体
% 
% [Argout]
% column: Eph_matの列番号
%
% [Description]
% RINEX 航法データファイルからread eph で読み取ったデータが格納された配列Eph，
% 衛星prn 番号，時刻を受け取り，適切なデータが格納されたEphの列番号を返します

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% eph_search.m                                                                  %
%                                                                               %
%-------------------------------------------------------------------------------%

    satnum = length(prn);
    column = NaN(satnum, 1);                                                % 返戻値初期値
    for i = 1:satnum                                                        
        fit = NaN;
        sys = prn2sys(prn(i));                                              % システム識別 GREJCIS
        switch sys
            case {'G','E','J','C','I'}
                index = find(Eph_mat(1,:) == prn(i));
                if isempty(index)                                           % 適切なエフェメリスが無い場合は次の衛星へ
                    continue;
                end

                ttm = Eph_mat(35,index);                                    % エフェメリス送信時刻(sow)
%               if find(ttm<=time.sow)                                      % 送信時刻が前のデータのみ取り出す
%                   index=index(ttm<=time.sow);
%               end

                toe = Eph_mat(19,index);                                    % 軌道元期(Beidou以外はこのまま）
                ephweek = Eph_mat(29,index);                                % toeのweek

                if sys == 'C'                                               % Beidou
                    toe = toe + 14;
                    ephweek = ephweek + 1356;
                    ttm = ttm + 14;
                end

                time_to_toe = (ephweek - time.week)*604800 ...
                                +(toe - time.sow);                          % toeに対する時刻差

                [~,imin] = min(abs(time_to_toe));                           % 最近点のインデックス(indexの中で)
                mm = time_to_toe(imin);

                if sys == 'G'
                    fit = Eph_mat(36,index(imin))/2;                        % エフェメリス有効期間±[h]
                end
                if isnan(fit) || fit == 0                                   % fitがNaNまたはゼロの場合
                    if     (sys=='G' || sys=='I'); fit = 2;                 % (GPS, IRN)エフェメリス有効期間±2[h]
                    elseif (sys=='E');             fit = 0.5;               % (GAL)エフェメリス有効期間±30[m]
                    elseif (sys=='J' || sys=='C'); fit = 1;                 % (QZS,BDS)エフェメリス有効期間±1[h]
                    end
                end

                if mm <= fit*3600                                           % 有効期間以内にあるかどうかの判定
                    column(i) = index(imin);                                % 最近点のインデックス(エフェメリスの中で)
                end
                if prn(i) == 202
                    column(i) = NaN;
                end
                if ~isnan(column(i))                                        % GPS,BEIDOU のヘルスチェック
                    if sys == 'G'
                        if Eph_mat(32,column(i)) ~= 0                       % 衛星のヘルスをチェック
                            column(i) = NaN;                                % 最適なエフェメリス無しとする
                        end
                    elseif sys == 'C'
                        if Eph_mat(32,column(i)) ~= 0  || ...
                               Eph_mat(36,column(i)) ~= 0                   % 衛星のヘルスをチェック
                            column(i) = NaN;                                % 最適なエフェメリス無しとする
                        end
                    end
                end
            %%%%%%%%%%%%% end of [case GEJCI]
                
            case {'R','S'}
                index = find(Eph_mat(1,:) == prn(i));
                if isempty(index)                                           % 適切なエフェメリスが無い場合は次の衛星へ
                    continue;
                end

                toe = Eph_mat(19,index); 
                ttm = Eph_mat(23,index);                                    % エフェメリス送信時刻(sow)
        %     if find(ttm<=time.sow)                                        % 送信時刻が前のデータのみ取り出す
        %         index=index(find(ttm<=time.sow));
        %         end

                ephweek = Eph_mat(24,index);
                time_to_toe = abs((ephweek - time.week)*604800 ...          % 軌道元期との時間差の絶対値
                    +(ttm - time.sow));
                [~,imin] = min(abs(time_to_toe));                           % 最近点のインデックス(indexの中で)
                mm = time_to_toe(imin);

                if (sys == 'R');  fit = 0.5;    end                         % GLONASSエフェメリス有効期間±30[m]
                if (sys == 'S');  fit = 0.0708; end                         % SBASエフェメリス有効期間±4.25[m]

                if mm <= fit*3600                                           % 有効期間以内にあるかどうかの判定
                    column(i) = index(imin);                                % 最近点のインデックス(エフェメリスの中で)
                end
                if ~isnan(column(i))
                    if Eph_mat(14,column(i)) ~= 0                           % 衛星のヘルスをチェック
                        column(i)=NaN;                                      % 最適なエフェメリス無しとする
                    end
                end
            %%%%%%%%%%%%% end of [case RS]
        end % end of [switch sys]
    end % end of for [i]

end % end of function [eph_search]

function sys = prn2sys(prn)

    name = {'G','R', 'E', 'J', 'C', 'I', 'S'};
    num = fix(prn/100) + 1;
    sys = name{num};

end % end of function [prn2sys]







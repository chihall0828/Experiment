function readvec = formattedread_D(line,form)

%formattedreadの指数文字「D」対応版
%strrepを常用してE,D両対応にすることは出来るが，RINEX読込のパフォーマンスを
%なるべく落とさないように，「E」と「D」で関数を分けた．
%
%RINEX obsファイルでは指数は無いが，strrepを常用したばあい，100エポックの読込で0.15sほど速度低下する
%1000epochで1.5s，3600epochで5.4s．無視できない程度なので，上記対応とした．
%Y.Kubo Sep.30,2016
%
    nc = length(line);
    ndat = size(form,2);
    readvec = NaN(1,ndat-1);
    eend = form(1);
    for k = 2 : ndat
        sstart = eend + 1;
        eend = sstart + form(k) - 1;
        if eend > nc
            continue;
        end
%          tmp = str2num(line(sstart:eend));
%         tmp = sscanf(line(sstart:eend),'%f');      %str2numより2倍くらい速い
        tmp = sscanf(strrep(line(sstart:eend),'D','E'),'%f');      %str2numより2倍くらい速い
        if isempty(tmp)
            continue;
        end
        readvec(k-1) = tmp;
    end
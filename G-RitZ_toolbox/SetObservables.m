function [prn_x, X]=SetObservables(Rnx, prn_x, Eph, X)
global message
%
%
%X:     観測量
%prn_x: 観測量Xについて，記録されている全GNSS衛星prnを抽出したもの

ephi = eph_search(Rnx.time, prn_x, Eph);                                          % 最適なエフェメリスの探索
noeph = prn_x(isnan(ephi));
if ~isempty(noeph)
    tmp = strcat('->No eph:', sprintf('%d,', noeph));                       % エフェメリスが無い衛星PRNを格納（表示用）
    message = strcat(message, tmp);  
end
exclude = find( isnan(ephi) | isnan(X));                                  % エフェメリスが無い，擬似距離データが無い衛星を除外する
if ~isempty(exclude)
    prn_x(exclude) = [];
    ephi(exclude) = [];
    X(exclude) = [];
end
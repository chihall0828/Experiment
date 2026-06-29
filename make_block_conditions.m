function conditions = make_block_conditions(block_ranges,uniform_ranges)
%MAKE_BLOCK_CONDITIONS Build normal plus azimuth/elevation block conditions.
% block_ranges is an N-by-3 matrix: [az_min az_max ele_max].
%
% block_ranges：
%   N-by-3 matrix [az_min az_max ele_max]
%   建物遮蔽を模擬するため，指定した方位角範囲の衛星をまとめて除去する
%
% uniform_ranges：
%   N-by-5 matrix [az_min az_max ele_max min_keep seed]
%   方位角遮蔽で落ちる衛星数と同じ数だけ満遍なく除去する
%   目的は「衛星数が減る影響」と「衛星配置が偏る影響」を分けてみること

if nargin < 1 || isempty(block_ranges)
    block_ranges = zeros(0, 3);
end

if nargin < 2 || isempty(uniform_ranges)
    uniform_ranges = zeros(0, 5);
end

if ~isnumeric(block_ranges) || size(block_ranges, 2) ~= 3
    error('block_ranges must be an N-by-3 numeric matrix: [az_min az_max ele_max].');
end

if ~isnumeric(uniform_ranges) || size(uniform_ranges, 2) ~= 5
    error('uniform_ranges must be an N-by-5 numeric matrix: [az_min az_max ele_max min_keep seed].');
end

template = struct( ...
    'name', '', ...
    'block_enable', 0, ...
    'mode', 'sector', ...
    'az_min', 0, ...
    'az_max', 360, ...
    'ele_max', 90, ...
    'uniform', struct());

conditions = repmat(template, 1, 1 + size(block_ranges, 1) + size(uniform_ranges, 1));

% normal：
%   擬似遮蔽なしの基準条件
%   他条件の誤差増加を評価するため，必ず最初に入れる

idx = 1;
conditions(idx) = template;
conditions(idx).name = 'normal';
conditions(idx).block_enable = 0;
conditions(idx).mode = 'sector';

% sector block：
%   建物がある方向を仮定し，その方位角範囲の衛星を除去する

for i = 1:size(block_ranges, 1)
    idx = idx + 1;

    az_min = block_ranges(i, 1);
    az_max = block_ranges(i, 2);
    ele_max = block_ranges(i, 3);

    conditions(idx) = template;
    conditions(idx).name = sprintf( ...
        'block_az%s_%s_ele%s', ...
        numberToken(az_min), numberToken(az_max), numberToken(ele_max));
    conditions(idx).block_enable = 1;
    conditions(idx).mode = 'sector';
    conditions(idx).az_min = az_min;
    conditions(idx).az_max = az_max;
    conditions(idx).ele_max = ele_max;
end

% uniform removal：
%   sectorと同じ程度の衛星数低下を作るが，特定方向に偏らせず満遍なく除去する

for i = 1:size(uniform_ranges, 1)
    idx = idx + 1;

    az_min = uniform_ranges(i, 1);
    az_max = uniform_ranges(i, 2);
    ele_max = uniform_ranges(i, 3);
    min_keep = uniform_ranges(i, 4);
    seed = uniform_ranges(i, 5);

    conditions(idx) = template;
    conditions(idx).name = sprintf( ...
        'uniform_az%s_%s_ele%s_seed%s', ...
        numberToken(az_min), numberToken(az_max), numberToken(ele_max), numberToken(seed));
    conditions(idx).block_enable = 1;
    conditions(idx).mode = 'uniform';
    conditions(idx).az_min = az_min;
    conditions(idx).az_max = az_max;
    conditions(idx).ele_max = ele_max;
    conditions(idx).uniform.match_sector_count = 1;
    conditions(idx).uniform.min_keep = min_keep;
    conditions(idx).uniform.seed = seed;
    conditions(idx).uniform.protect_reference = 1;
end

end

function token = numberToken(value)
if value == round(value)
    token = sprintf('%d', round(value));
else
    token = strrep(sprintf('%.10g', value), '.', 'p');
end
end

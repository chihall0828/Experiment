function conditions = normal_kf_make_conditions(block_ranges)
%NORMAL_KF_MAKE_CONDITIONS Build normal plus block conditions.

if nargin < 1 || isempty(block_ranges)
    block_ranges = zeros(0, 3);
end

if ~isnumeric(block_ranges) || size(block_ranges, 2) ~= 3
    error('block_ranges must be an N-by-3 numeric matrix: [az_min az_max ele_max].');
end

template = struct('name', '', 'block_enable', 0, 'az_min', 0, 'az_max', 360, 'ele_max', 90);
conditions = repmat(template, 1, size(block_ranges, 1) + 1);
conditions(1) = template;
conditions(1).name = 'normal';

for i = 1:size(block_ranges, 1)
    conditions(i + 1) = template;
    conditions(i + 1).name = sprintf( ...
        'block_az%s_%s_ele%s', ...
        numberToken(block_ranges(i, 1)), ...
        numberToken(block_ranges(i, 2)), ...
        numberToken(block_ranges(i, 3)));
    conditions(i + 1).block_enable = 1;
    conditions(i + 1).az_min = block_ranges(i, 1);
    conditions(i + 1).az_max = block_ranges(i, 2);
    conditions(i + 1).ele_max = block_ranges(i, 3);
end
end

function token = numberToken(value)
if value == round(value)
    token = sprintf('%d', round(value));
else
    token = strrep(sprintf('%.10g', value), '.', 'p');
end
end

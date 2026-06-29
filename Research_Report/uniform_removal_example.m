%% Uniform satellite removal example
% このスクリプトは、方位角遮蔽と満遍ない衛星除去で、
% どの衛星が除去されるかを小さな数値例で確認するための資料です。

clear; clc;

%% 1. 入力データ
% 8 機の衛星が見えていると仮定します。
prn = [10 12 15 18 20 23 24 25];
azi_deg = [20 70 110 160 210 260 310 350];
ele_deg = [50 45 60 40 30 55 35 25];

mask = 15;
az_min = 60;
az_max = 120;
ele_max = 85;
min_keep = 5;
seed = 1;

candidate = ele_deg > mask;

InputTable = table(prn(:), azi_deg(:), ele_deg(:), candidate(:), ...
    'VariableNames', {'PRN','Azimuth_deg','Elevation_deg','Candidate'});

disp('--- Input satellites ---');
disp(InputTable);

%% 2. 方位角遮蔽の場合
% 方位角 60 deg から 120 deg にある衛星を除去します。
sector_remove = candidate & ...
    azi_deg >= az_min & ...
    azi_deg <= az_max & ...
    ele_deg <= ele_max;

disp('--- Sector removal ---');
fprintf('Removed PRN: ');
fprintf('%d ', prn(sector_remove));
fprintf('\n');

n_remove_sector = sum(sector_remove);
fprintf('Number of removed satellites: %d\n\n', n_remove_sector);

%% 3. 満遍なく除去する場合
% 方位角遮蔽で落ちる衛星数と同じ数だけ、方位角順に満遍なく除去します。
candidate_idx = find(candidate);
n_candidate = numel(candidate_idx);

n_remove = min(n_remove_sector, max(0, n_candidate - min_keep));

[azi_sorted, sort_idx] = sort(azi_deg(candidate_idx));
candidate_sorted = candidate_idx(sort_idx);

remove_pos = floor((0:n_remove-1) * n_candidate / n_remove) + 1;

shift = mod(seed - 1, n_candidate);
remove_pos_shifted = mod(remove_pos + shift - 1, n_candidate) + 1;

uniform_remove = false(size(prn));
remove_idx = candidate_sorted(remove_pos_shifted);
uniform_remove(remove_idx) = true;

UniformProcessTable = table((1:n_candidate)', prn(candidate_sorted(:))', azi_sorted(:), ...
    'VariableNames', {'PositionInAzimuthOrder','PRN','Azimuth_deg'});

disp('--- Candidate satellites sorted by azimuth ---');
disp(UniformProcessTable);

fprintf('remove_pos before seed shift: ');
fprintf('%d ', remove_pos);
fprintf('\n');

fprintf('remove_pos after seed shift: ');
fprintf('%d ', remove_pos_shifted);
fprintf('\n');

disp('--- Uniform removal ---');
fprintf('Removed PRN: ');
fprintf('%d ', prn(uniform_remove));
fprintf('\n');

%% 4. 比較表
ResultTable = table(prn(:), azi_deg(:), ele_deg(:), ...
    sector_remove(:), uniform_remove(:), ...
    'VariableNames', {'PRN','Azimuth_deg','Elevation_deg','RemovedBySector','RemovedByUniform'});

disp('--- Comparison ---');
disp(ResultTable);

%% 5. seed を変えた例
% seed を変えると、満遍なく除去する位置を少しずらせます。
for seed_test = 1:4
    shift = mod(seed_test - 1, n_candidate);
    remove_pos_shifted = mod(remove_pos + shift - 1, n_candidate) + 1;
    remove_idx = candidate_sorted(remove_pos_shifted);

    fprintf('seed = %d -> Removed PRN: ', seed_test);
    fprintf('%d ', prn(remove_idx));
    fprintf('\n');
end

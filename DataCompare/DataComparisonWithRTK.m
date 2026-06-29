clear
clc

% ===== 絶対パス設定 =====
kf_file  = 'D:\2025\strawberry_experiment\2019techno_イチゴ\Data\20260520\20260520KF_result_ENU_1remove.csv';
rel_file = 'D:\2025\strawberry_experiment\relative_study_20260520\GritZ_relative_matlab_final-main_study\Data\20260520\20260520Relative_result_ENU.csv';

% ===== データ読込 =====
KF  = readtable(kf_file);
REL = readtable(rel_file);

% ===== 比較するデータを選択 =====
% KF_result_ENU.csv: epoch, E_m, N_m, U_m
kf_epoch = KF.epoch;
if all(ismember({'KF_E_m','KF_N_m','KF_U_m'}, KF.Properties.VariableNames))
    kf_enu = [KF.KF_E_m, KF.KF_N_m, KF.KF_U_m];
else
    kf_enu = [KF.E_m, KF.N_m, KF.U_m];
end

% Relative_result_ENU.csv: fix_E_rov_m など
rel_epoch = REL.epoch;

fix_enu   = [REL.fix_E_rov_m,   REL.fix_N_rov_m,   REL.fix_U_rov_m];
float_enu = [REL.float_E_rov_m, REL.float_N_rov_m, REL.float_U_rov_m];

% FIXが有効な行を判定
valid_fix = all(~isnan(fix_enu), 2);

% まずFLOATを採用
rel_enu = float_enu;

% FIXがあるところだけFIXで上書き
rel_enu(valid_fix,:) = fix_enu(valid_fix,:);

% 使用した解の種類を記録
rel_solution = strings(size(rel_enu,1),1);
rel_solution(:) = "FLOAT";
rel_solution(valid_fix) = "FIX";

% arStatusも残す
rel_arStatus = REL.arStatus;
rel_ratio    = REL.ratio;

% 長さを先にそろえる
N = min(size(kf_enu,1), size(rel_enu,1));

kf_enu  = kf_enu(1:N,:);
rel_enu = rel_enu(1:N,:);

kf_epoch  = kf_epoch(1:N);
rel_epoch = rel_epoch(1:N);

% NaN行を除外
valid = all(~isnan(rel_enu),2) & all(~isnan(kf_enu),2);

kf_enu  = kf_enu(valid,:);
rel_enu = rel_enu(valid,:);

kf_epoch  = kf_epoch(valid);
rel_epoch = rel_epoch(valid);

t = (1:size(kf_enu,1))';

% ===== EN平面比較 =====
figure

% 軌跡
plot(rel_enu(:,1), rel_enu(:,2), 'LineWidth', 1.5)
hold on
plot(kf_enu(:,1), kf_enu(:,2), 'LineWidth', 1.5)

% Relative 開始
scatter(rel_enu(1,1), rel_enu(1,2), 100, 'o', 'filled')

% Relative 終了
scatter(rel_enu(end,1), rel_enu(end,2), 100, 's', 'filled')

% Proposed/KF 開始
scatter(kf_enu(1,1), kf_enu(1,2), 100, '^', 'filled')

% Proposed/KF 終了
scatter(kf_enu(end,1), kf_enu(end,2), 100, 'd', 'filled')

xlabel('E [m]')
ylabel('N [m]')
title('EN plane comparison')

legend( ...
    'Relative positioning', ...
    'Proposed/KF', ...
    'Relative Start', ...
    'Relative End', ...
    'Proposed Start', ...
    'Proposed End', ...
    'Location','best' ...
)

axis equal
grid on

% ===== E時系列比較 =====
figure
plot(t, rel_enu(:,1), 'LineWidth', 1.2)
hold on
plot(t, kf_enu(:,1), 'LineWidth', 1.2)
xlabel('epoch')
ylabel('E [m]')
title('E time series comparison')
legend('Relative positioning', 'Proposed/KF')
grid on

% ===== N時系列比較 =====
figure
plot(t, rel_enu(:,2), 'LineWidth', 1.2)
hold on
plot(t, kf_enu(:,2), 'LineWidth', 1.2)
xlabel('epoch')
ylabel('N [m]')
title('N time series comparison')
legend('Relative positioning', 'Proposed/KF')
grid on

% ===== U時系列比較 =====
figure
plot(t, rel_enu(:,3), 'LineWidth', 1.2)
hold on
plot(t, kf_enu(:,3), 'LineWidth', 1.2)
xlabel('epoch')
ylabel('U [m]')
title('U time series comparison')
legend('Relative positioning', 'Proposed/KF')
grid on

% ===== 差分 =====
enu_error = kf_enu - rel_enu;

figure
plot(t, enu_error(:,1), 'LineWidth', 1.2)
hold on
plot(t, enu_error(:,2), 'LineWidth', 1.2)
plot(t, enu_error(:,3), 'LineWidth', 1.2)
xlabel('epoch')
ylabel('error [m]')
title('ENU error: KF - Relative')
legend('E error','N error','U error')
grid on

fprintf('RMS E: %.4f [m]\n', sqrt(mean(enu_error(:,1).^2,'omitnan')));
fprintf('RMS N: %.4f [m]\n', sqrt(mean(enu_error(:,2).^2,'omitnan')));
fprintf('RMS U: %.4f [m]\n', sqrt(mean(enu_error(:,3).^2,'omitnan')));
fprintf('RMS EN: %.4f [m]\n', sqrt(mean(sum(enu_error(:,1:2).^2,2),'omitnan')));
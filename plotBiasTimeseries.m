function plotBiasTimeseries(bias_timeseries_file, plot_outdir)

% readtable はCSVをtableとして読み込む関数
T = readtable(bias_timeseries_file);

% EN平面バイアス
fig = figure('Visible','off');
plot(T.epoch, T.bias_EN_m, 'LineWidth',1.5);
xlabel('epoch');
ylabel('bias EN [m]');
grid on;

if ~exist(plot_outdir, 'dir')
    mkdir(plot_outdir);
end

% filepartsはファイルパスを分解する関数
% stemには拡張子なしのファイル名が入る
% 例：20260520Bias_normal_timeseries
[~, stem] = fileparts(bias_timeseries_file);

% 条件名を含むstemを保存名に入れることで，条件ごとの上書きを防ぐ
saveas(fig, fullfile(plot_outdir, [stem '_bias_EN_timeseries.png']));
close(fig);

% E方向とN方向を同じ図に重ねる
fig = figure('Visible','off');
plot(T.epoch, T.bias_E_m, 'LineWidth',1.5);
hold on;
plot(T.epoch, T.bias_N_m, 'LineWidth',1.5);
xlabel('epoch');
ylabel('bias [m]');
legend('E','N');
grid on;
saveas(fig, fullfile(plot_outdir, [stem '_bias_E_N_timeseries.png']));
close(fig);

end
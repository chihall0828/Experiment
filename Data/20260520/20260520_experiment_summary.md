# 2026/05/20 Main_mix 測位比較まとめ

作成日: 2026/05/25

このメモは、`Main_mix.m` と `DataCompare_all.m` で生成した 2026/05/20 データの実験条件、バイアス補正値、通常比較、原点合わせ比較、保存済みプロットをまとめたものです。

## 1. 入出力

| 項目 | 内容 |
|---|---|
| 解析対象 | 2026/05/20 観測データ |
| Main script | `D:\2025\strawberry_experiment\2019techno_イチゴ\Main_mix.m` |
| Compare script | `D:\2025\strawberry_experiment\2019techno_イチゴ\DataCompare\DataCompare_all.m` |
| 出力先 | `D:\2025\strawberry_experiment\2019techno_イチゴ\Data\20260520` |
| 相対測位CSV | `D:\2025\strawberry_experiment\relative_study_20260520\GritZ_relative_matlab_final-main_study\Data\20260520\20260520Relative_result_ENU.csv` |
| 通常比較CSV | `20260520Comparison_summary.csv`, `20260520Comparison_timeseries.csv` |
| 原点合わせ比較CSV | `20260520Comparison_origin_aligned_summary.csv` |
| 通常プロット | `plots\*.png`, `plots\*.fig` |
| 原点合わせプロット | `plots\origin_aligned\*.png`, `plots\origin_aligned\*.fig` |

## 2. 実験条件

| 条件名 | 疑似遮蔽 | 方位角範囲 | 仰角条件 | 平均衛星数 |
|---|---:|---:|---:|---:|
| `normal` | なし | - | - | 7 |
| `block_az60_120_ele85` | あり | 60-120 deg | ele <= 85 deg | 5 |
| `block_az120_240_ele85` | あり | 120-240 deg | ele <= 85 deg | 6 |

測位手法:

| 手法 | 内容 |
|---|---|
| `Single` | 単独測位 |
| `KF_no_bias` | カルマンフィルタ結果をバイアス補正せず積算 |
| `KF_corrected` | 静止区間で推定したXYZバイアスを各エポックで差し引いて積算 |

時間設定:

| 区間 | 時刻 | 備考 |
|---|---|---|
| バイアス推定処理区間 | 09:16:44-09:19:44 | INIの `est_prm.stime` / `est_prm.etime` |
| バイアス平均対象 | 61-180 エポック | `est_prm.bias.skip_epochs = 60` により先頭60エポックを除外 |
| 測位比較区間 | 09:19:44-09:22:44 | KF/単独測位と相対測位を行方向で比較 |

注意: 現在保存されているCSVとINIは、先頭10エポック除外ではなく、先頭60エポック除外の条件になっています。これは `est_prm.stime` を平均開始の60エポック前に置き、平均対象を09:17:44以降にする設定です。

## 3. 推定バイアス

XYZバイアスはECEF座標系の1エポックあたり補正量です。ENUバイアスは同じ原点 `orgxyz_DD` で `xyz2enu(orgxyz_DD + bias_XYZ, orgxyz_DD)` により変換したものです。

| 条件 | bias_X | bias_Y | bias_Z | bias_E | bias_N | bias_U |
|---|---:|---:|---:|---:|---:|---:|
| `normal` | -0.003321 | -0.000841 | 0.004002 | 0.002913 | 0.002245 | 0.003772 |
| `block_az60_120_ele85` | -0.007198 | -0.002394 | 0.001529 | 0.006724 | -0.000759 | 0.003753 |
| `block_az120_240_ele85` | -0.004011 | -0.004110 | 0.012653 | 0.005743 | 0.010352 | 0.007275 |

単位: m/epoch

## 4. 通常比較

相対測位側と `Main_mix` 側の原点を合わせず、そのままENUで比較した結果です。原点差も誤差に含まれます。

| 条件 | 手法 | RMS_E | RMS_N | RMS_U | RMS_EN | Final_EN |
|---|---|---:|---:|---:|---:|---:|
| `normal` | `KF_corrected` | 0.803 | 0.476 | 0.307 | 0.933 | 1.176 |
| `normal` | `KF_no_bias` | 0.517 | 0.693 | 0.228 | 0.865 | 1.062 |
| `normal` | `Single` | 0.622 | 0.184 | 0.743 | 0.648 | 0.654 |
| `block_az60_120_ele85` | `KF_corrected` | 0.780 | 0.449 | 0.299 | 0.901 | 1.134 |
| `block_az60_120_ele85` | `KF_no_bias` | 0.225 | 0.382 | 0.237 | 0.443 | 0.376 |
| `block_az60_120_ele85` | `Single` | 0.759 | 0.118 | 0.756 | 0.768 | 0.636 |
| `block_az120_240_ele85` | `KF_corrected` | 0.796 | 0.471 | 0.312 | 0.925 | 1.154 |
| `block_az120_240_ele85` | `KF_no_bias` | 0.274 | 1.513 | 0.529 | 1.537 | 2.320 |
| `block_az120_240_ele85` | `Single` | 0.714 | 0.390 | 0.793 | 0.813 | 0.668 |

### 通常比較プロット

![通常比較 RMS_EN](plots/summary_RMS_EN.png)

| 条件 | EN平面 | EN誤差 | E | N | U | 衛星数 |
|---|---|---|---|---|---|---|
| `normal` | [PNG](plots/normal_EN_plane.png) | [PNG](plots/normal_EN_error.png) | [PNG](plots/normal_E_timeseries.png) | [PNG](plots/normal_N_timeseries.png) | [PNG](plots/normal_U_timeseries.png) | [PNG](plots/normal_satellite_count.png) |
| `block_az60_120_ele85` | [PNG](plots/block_az60_120_ele85_EN_plane.png) | [PNG](plots/block_az60_120_ele85_EN_error.png) | [PNG](plots/block_az60_120_ele85_E_timeseries.png) | [PNG](plots/block_az60_120_ele85_N_timeseries.png) | [PNG](plots/block_az60_120_ele85_U_timeseries.png) | [PNG](plots/block_az60_120_ele85_satellite_count.png) |
| `block_az120_240_ele85` | [PNG](plots/block_az120_240_ele85_EN_plane.png) | [PNG](plots/block_az120_240_ele85_EN_error.png) | [PNG](plots/block_az120_240_ele85_E_timeseries.png) | [PNG](plots/block_az120_240_ele85_N_timeseries.png) | [PNG](plots/block_az120_240_ele85_U_timeseries.png) | [PNG](plots/block_az120_240_ele85_satellite_count.png) |

## 5. 原点合わせ比較

Relative、KF補正あり、KF補正なし、単独測位の各軌跡について、各自の1エポック目を引いて開始点を `(0, 0, 0)` に揃えた比較です。原点差を除き、移動方向・軌跡形状・ドリフト傾向を見ます。

| 条件 | 手法 | RMS_E | RMS_N | RMS_U | RMS_EN | Final_EN |
|---|---|---:|---:|---:|---:|---:|
| `normal` | `KF_corrected` | 0.358 | 0.053 | 0.060 | 0.362 | 0.577 |
| `normal` | `KF_no_bias` | 0.089 | 0.285 | 0.449 | 0.299 | 0.488 |
| `normal` | `Single` | 0.186 | 0.551 | 0.316 | 0.581 | 0.387 |
| `block_az60_120_ele85` | `KF_corrected` | 0.333 | 0.021 | 0.071 | 0.333 | 0.546 |
| `block_az60_120_ele85` | `KF_no_bias` | 0.376 | 0.059 | 0.458 | 0.381 | 0.666 |
| `block_az60_120_ele85` | `Single` | 0.333 | 0.405 | 0.339 | 0.524 | 0.332 |
| `block_az120_240_ele85` | `KF_corrected` | 0.351 | 0.048 | 0.051 | 0.354 | 0.572 |
| `block_az120_240_ele85` | `KF_no_bias` | 0.262 | 1.116 | 0.803 | 1.146 | 1.935 |
| `block_az120_240_ele85` | `Single` | 0.276 | 0.753 | 0.357 | 0.802 | 0.221 |

### 原点合わせプロット

![原点合わせ RMS_EN](plots/origin_aligned/summary_RMS_EN_origin_aligned.png)

| 条件 | EN平面 | EN誤差 | E | N | U | 衛星数 |
|---|---|---|---|---|---|---|
| `normal` | [PNG](plots/origin_aligned/normal_origin_aligned_EN_plane.png) | [PNG](plots/origin_aligned/normal_origin_aligned_EN_error.png) | [PNG](plots/origin_aligned/normal_origin_aligned_E_timeseries.png) | [PNG](plots/origin_aligned/normal_origin_aligned_N_timeseries.png) | [PNG](plots/origin_aligned/normal_origin_aligned_U_timeseries.png) | [PNG](plots/origin_aligned/normal_origin_aligned_satellite_count.png) |
| `block_az60_120_ele85` | [PNG](plots/origin_aligned/block_az60_120_ele85_origin_aligned_EN_plane.png) | [PNG](plots/origin_aligned/block_az60_120_ele85_origin_aligned_EN_error.png) | [PNG](plots/origin_aligned/block_az60_120_ele85_origin_aligned_E_timeseries.png) | [PNG](plots/origin_aligned/block_az60_120_ele85_origin_aligned_N_timeseries.png) | [PNG](plots/origin_aligned/block_az60_120_ele85_origin_aligned_U_timeseries.png) | [PNG](plots/origin_aligned/block_az60_120_ele85_origin_aligned_satellite_count.png) |
| `block_az120_240_ele85` | [PNG](plots/origin_aligned/block_az120_240_ele85_origin_aligned_EN_plane.png) | [PNG](plots/origin_aligned/block_az120_240_ele85_origin_aligned_EN_error.png) | [PNG](plots/origin_aligned/block_az120_240_ele85_origin_aligned_E_timeseries.png) | [PNG](plots/origin_aligned/block_az120_240_ele85_origin_aligned_N_timeseries.png) | [PNG](plots/origin_aligned/block_az120_240_ele85_origin_aligned_U_timeseries.png) | [PNG](plots/origin_aligned/block_az120_240_ele85_origin_aligned_satellite_count.png) |

## 6. 読み取りメモ

通常比較では、相対測位側と `Main_mix` 側の原点差がそのままRMSに入るため、絶対座標としての一致度を見る用途に近いです。

原点合わせ比較では、開始点のオフセットを除いた軌跡形状の比較になります。今回の原点合わせRMS_ENでは、遮蔽条件 `block_az60_120_ele85` と `block_az120_240_ele85` で `KF_corrected` が `KF_no_bias` より小さくなっています。特に `block_az120_240_ele85` は `KF_no_bias` のN方向ドリフトが大きく、補正によりかなり抑えられています。

一方で `normal` では、原点合わせ後も `KF_no_bias` のRMS_ENが `KF_corrected` より小さいです。遮蔽による幾何配置の偏りがない条件では、今回の静止区間平均バイアスを引くことが必ずしも改善につながっていない可能性があります。

単独測位は条件によってFinal_ENが小さい場合がありますが、RMS_ENでは時系列全体のばらつきも反映されます。最終点だけでなく、EN平面図とEN誤差時系列を併せて確認するのがよいです。


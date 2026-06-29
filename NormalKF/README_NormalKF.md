# NormalKF

This folder runs an absolute-position Kalman filter without changing `Main_mix.m`
or the existing comparison runners.

## Edit

Edit `normal_kf_experiment.m`.

- `config.dataset_id`: output dataset name, for example `20260525_2`
- `config.base_ini`: INI script to read observation/navigation settings from
- `config.stime`, `config.etime`: positioning interval
- `config.block_ranges`: one row per pseudo-block condition, `[az_min az_max ele_max]`
- `config.use_c2`: `false` uses C1 only; `true` adds C2 while still requiring
  enough unique satellites and full geometry rank

## Run

In MATLAB:

```matlab
cd('D:\2025\strawberry_experiment\2019techno_イチゴ\NormalKF')
run_normal_kf_comparison
```

To estimate noise values from the same dataset first:

```matlab
cd('D:\2025\strawberry_experiment\2019techno_イチゴ\NormalKF')
estimate_normal_kf_noise
```

This writes a suggested config snippet under the output folder. Copy the
generated `config.obs_sigma_*` and `config.process_*` lines into
`normal_kf_experiment.m`, then run `run_normal_kf_comparison`.

## Output

Outputs are written under:

```text
D:\2025\strawberry_experiment\2019techno_イチゴ\Data\<dataset_id>\NormalKF
```

Main files:

- `<dataset_id>_NormalKF_result_ENU_<condition>.csv`
- `<dataset_id>_NormalKF_comparison_timeseries.csv`
- `<dataset_id>_NormalKF_comparison_summary.csv`
- `<dataset_id>_NormalKF_noise_by_condition.csv`
- `<dataset_id>_NormalKF_noise_summary.csv`
- `<dataset_id>_NormalKF_noise_suggested_config.m`
- `plots\*.png`, `plots\*.fig`

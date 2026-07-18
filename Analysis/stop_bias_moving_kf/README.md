# R42 stop-bias / moving-KF reproducibility audit

This directory contains a fail-closed Phase 0 audit and the reusable code needed
to rebuild the seven R42 conditions once the missing canonical inputs are supplied.
It never edits files under `Data/` and creates every execution in a new
`runs/<timestamp>_<git-sha>/` directory.

The current historical R42 artifacts cannot pass the statistical gate because the
canonical Relative input and its hash are unavailable, the common ECEF-to-ENU
origin was not persisted, and the historical comparison uses a row-order fallback
rather than an exact epoch/time join. Consequently, the pipeline records every R42
condition as `データ不足` and deliberately withholds inferential statistics and
figures. Empty statistical tables are schema-bearing audit artifacts, not a claim
that tests were executed.

## Entry points

- `python run_all.py --config config/r42_rebuild_config.json` creates a new audit run.
- `matlab -batch "run('Analysis/stop_bias_moving_kf/run_all.m')"` performs the
  MATLAB fail-closed preflight/validation path.
- `python -m unittest discover -s Analysis/stop_bias_moving_kf/tests -v` runs the
  deterministic unit tests.

Full regeneration is intentionally blocked until both
`canonical_relative_position_csv` and `common_enu_origin_ecef_m` are non-null and
the remaining integrity requirements pass. Supplying only a permissive tolerance
does not unlock the gate.

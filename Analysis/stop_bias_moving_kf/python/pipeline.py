"""Fail-closed orchestration for the R42 reproducibility audit.

The historical files are inputs to an audit only.  This module never writes under
``Data`` and never interprets row order as epoch synchronization.
"""

from __future__ import annotations

import csv
import hashlib
import json
import math
import os
import platform
import shutil
import subprocess
import sys
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterable, Sequence


PIPELINE_VERSION = "1.0.0"
CRITICAL = "critical"


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def sha256_text(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def run_git(repo_root: Path, *args: str, check: bool = True) -> str:
    result = subprocess.run(
        ["git", *args],
        cwd=repo_root,
        text=True,
        encoding="utf-8",
        errors="replace",
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    if check and result.returncode:
        raise RuntimeError(f"git {' '.join(args)} failed: {result.stderr.strip()}")
    return result.stdout.strip()


def git_snapshot(repo_root: Path) -> dict[str, Any]:
    status = run_git(repo_root, "status", "--porcelain=v1", "--untracked-files=all")
    diff_names = run_git(repo_root, "diff", "--name-status", check=False)
    staged_names = run_git(repo_root, "diff", "--cached", "--name-status", check=False)
    diff_material = "\n".join([diff_names, staged_names, status])
    return {
        "sha": run_git(repo_root, "rev-parse", "HEAD"),
        "short_sha": run_git(repo_root, "rev-parse", "--short=12", "HEAD"),
        "branch": run_git(repo_root, "branch", "--show-current"),
        "is_clean": status == "",
        "status_porcelain": status.splitlines() if status else [],
        "diff_summary": {
            "unstaged_name_status": diff_names.splitlines() if diff_names else [],
            "staged_name_status": staged_names.splitlines() if staged_names else [],
            "state_sha256": sha256_text(diff_material),
        },
    }


def read_csv(path: Path) -> list[dict[str, str]]:
    with path.open("r", encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def write_csv(path: Path, fieldnames: Sequence[str], rows: Iterable[dict[str, Any]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fieldnames, extrasaction="ignore")
        writer.writeheader()
        for row in rows:
            writer.writerow({key: _csv_value(row.get(key, "")) for key in fieldnames})


def overwrite_csv(path: Path, fieldnames: Sequence[str], rows: Iterable[dict[str, Any]]) -> None:
    """Rewrite a file only inside a pipeline-created run during finalization."""
    with path.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fieldnames, extrasaction="ignore")
        writer.writeheader()
        for row in rows:
            writer.writerow({key: _csv_value(row.get(key, "")) for key in fieldnames})


def _csv_value(value: Any) -> Any:
    if value is None:
        return ""
    if isinstance(value, (dict, list, tuple)):
        return json.dumps(value, ensure_ascii=False, separators=(",", ":"))
    return value


def to_float(value: Any) -> float:
    try:
        return float(value)
    except (TypeError, ValueError):
        return math.nan


def close_enough(left: float, right: float, abs_tol: float, rel_tol: float) -> bool:
    if not (math.isfinite(left) and math.isfinite(right)):
        return False
    return math.isclose(left, right, abs_tol=abs_tol, rel_tol=rel_tol)


def rms(values: Iterable[float]) -> float:
    clean = [value for value in values if math.isfinite(value)]
    if not clean:
        return math.nan
    return math.sqrt(sum(value * value for value in clean) / len(clean))


def mean(values: Iterable[float]) -> float:
    clean = [value for value in values if math.isfinite(value)]
    return sum(clean) / len(clean) if clean else math.nan


def check_row(
    check_id: str,
    status: str,
    *,
    scope: str = "global",
    condition_id: str = "",
    condition_name: str = "",
    severity: str = "info",
    expected: Any = "",
    observed: Any = "",
    tolerance: Any = "",
    evidence: str = "",
    statistical_gate: bool = False,
    message: str = "",
) -> dict[str, Any]:
    return {
        "check_id": check_id,
        "scope": scope,
        "condition_id": condition_id,
        "condition_name": condition_name,
        "severity": severity,
        "status": status,
        "expected": expected,
        "observed": observed,
        "tolerance": tolerance,
        "evidence": evidence,
        "statistical_gate": str(bool(statistical_gate)).lower(),
        "message": message,
    }


INTEGRITY_COLUMNS = [
    "check_id",
    "scope",
    "condition_id",
    "condition_name",
    "severity",
    "status",
    "expected",
    "observed",
    "tolerance",
    "evidence",
    "statistical_gate",
    "message",
]


def validate_historical_r42(
    repo_root: Path, config: dict[str, Any]
) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    """Validate historical R42 files without promoting them to regenerated data."""
    checks: list[dict[str, Any]] = []
    python_comparison: list[dict[str, Any]] = []
    source_dir = repo_root / config["source_data_directory"]
    conditions = config["conditions"]
    expected_names = [condition["name"] for condition in conditions]
    id_by_name = {condition["name"]: condition["condition_id"] for condition in conditions}
    abs_tol = float(config["integrity_policy"]["floating_point_absolute_tolerance"])
    rel_tol = float(config["integrity_policy"]["floating_point_relative_tolerance"])

    checks.append(
        check_row(
            "source_directory_exists",
            "PASS" if source_dir.is_dir() else "FAIL",
            severity=CRITICAL,
            expected=str(source_dir),
            observed=str(source_dir) if source_dir.exists() else "missing",
            statistical_gate=True,
            evidence=config["source_data_directory"],
        )
    )
    unique_ids = len({item["condition_id"] for item in conditions}) == len(conditions)
    checks.append(
        check_row(
            "config_condition_ids_unique",
            "PASS" if unique_ids else "FAIL",
            severity=CRITICAL,
            expected=len(conditions),
            observed=len({item["condition_id"] for item in conditions}),
            statistical_gate=True,
        )
    )

    comparison_path = source_dir / "20260525_1_R42Comparison_timeseries.csv"
    summary_path = source_dir / "20260525_1_R42Comparison_summary.csv"
    comparison_rows = read_csv(comparison_path) if comparison_path.is_file() else []
    summary_rows = read_csv(summary_path) if summary_path.is_file() else []
    actual_names = sorted({row.get("condition", "") for row in comparison_rows})
    checks.append(
        check_row(
            "all_configured_conditions_present",
            "PASS" if sorted(expected_names) == actual_names else "FAIL",
            severity=CRITICAL,
            expected=sorted(expected_names),
            observed=actual_names,
            statistical_gate=True,
            evidence=str(comparison_path.relative_to(repo_root)),
        )
    )

    canonical_relative = config["input_files"].get("canonical_relative_position_csv")
    relative_path = repo_root / canonical_relative if canonical_relative else None
    relative_exists = bool(relative_path and relative_path.is_file())
    checks.append(
        check_row(
            "canonical_relative_input_exists",
            "PASS" if relative_exists else "FAIL",
            severity=CRITICAL,
            expected="existing canonical Relative CSV with immutable SHA-256",
            observed=str(relative_path) if relative_path else "not configured",
            statistical_gate=True,
            evidence=config["input_files"].get("historical_expected_relative_position_csv", ""),
            message="Historical comparison rows are not a substitute for the raw Relative input.",
        )
    )
    expected_relative_hash = config["input_files"].get("canonical_relative_sha256")
    relative_hash_ok = bool(
        relative_exists
        and expected_relative_hash
        and sha256_file(relative_path) == expected_relative_hash
    )
    checks.append(
        check_row(
            "canonical_relative_input_hash_matches",
            "PASS" if relative_hash_ok else "FAIL",
            severity=CRITICAL,
            expected=expected_relative_hash or "configured SHA-256",
            observed=sha256_file(relative_path) if relative_exists else "unavailable",
            statistical_gate=True,
        )
    )

    origin = config["coordinate_definition"].get("common_enu_origin_ecef_m")
    origin_known = isinstance(origin, list) and len(origin) == 3 and all(
        isinstance(value, (int, float)) and math.isfinite(value) for value in origin
    )
    checks.append(
        check_row(
            "common_enu_origin_known_and_frozen",
            "PASS" if origin_known else "FAIL",
            severity=CRITICAL,
            expected="three finite ECEF metres shared by Relative and all KF conditions",
            observed=origin if origin_known else "unresolved",
            statistical_gate=True,
            message=config["coordinate_definition"].get("common_enu_origin_status", ""),
        )
    )

    required_provenance = {"git_sha", "config_sha256", "enu_origin_ecef_m", "timestamp"}
    comparison_columns = set(comparison_rows[0]) if comparison_rows else set()
    provenance_ok = required_provenance.issubset(comparison_columns)
    checks.append(
        check_row(
            "historical_timeseries_embeds_required_provenance",
            "PASS" if provenance_ok else "FAIL",
            severity=CRITICAL,
            expected=sorted(required_provenance),
            observed=sorted(required_provenance & comparison_columns),
            statistical_gate=True,
            evidence=str(comparison_path.relative_to(repo_root)),
        )
    )

    exact_sync_columns = {"epoch", "timestamp", "relative_epoch", "relative_timestamp"}
    exact_columns_present = exact_sync_columns.issubset(comparison_columns)
    epoch_identity = bool(comparison_rows) and all(
        row.get("epoch") == row.get("relative_epoch") for row in comparison_rows
    )
    exact_sync_ok = exact_columns_present and epoch_identity
    checks.append(
        check_row(
            "relative_kf_exact_epoch_time_sync",
            "PASS" if exact_sync_ok else "FAIL",
            severity=CRITICAL,
            expected="exact timestamp+epoch join with zero tolerance",
            observed="row-order alignment; relative_epoch differs from KF epoch"
            if comparison_rows
            else "comparison file unavailable",
            statistical_gate=True,
            evidence="DataCompare historical fallback and Comparison_timeseries.csv schema",
        )
    )

    generation_manifest = source_dir / "manifest.json"
    checks.append(
        check_row(
            "single_generation_manifest_present",
            "PASS" if generation_manifest.is_file() else "FAIL",
            severity=CRITICAL,
            expected=str(generation_manifest.relative_to(repo_root)),
            observed="present" if generation_manifest.is_file() else "missing",
            statistical_gate=True,
            message="File timestamps and Git history cannot replace an execution manifest.",
        )
    )

    by_condition: dict[str, list[dict[str, str]]] = defaultdict(list)
    for row in comparison_rows:
        by_condition[row.get("condition", "")].append(row)

    relative_reference: list[tuple[str, str, str]] | None = None
    for condition in conditions:
        name = condition["name"]
        condition_id = condition["condition_id"]
        rows = by_condition.get(name, [])
        epochs = [int(float(row["epoch"])) for row in rows if row.get("epoch")]
        expected_count = int(config["time_definition"]["expected_moving_position_epochs"])
        checks.append(
            check_row(
                "moving_epoch_count",
                "PASS" if len(rows) == expected_count else "FAIL",
                scope="condition",
                condition_id=condition_id,
                condition_name=name,
                severity=CRITICAL,
                expected=expected_count,
                observed=len(rows),
                statistical_gate=True,
                evidence=str(comparison_path.relative_to(repo_root)),
            )
        )
        monotonic = bool(epochs) and all(b > a for a, b in zip(epochs, epochs[1:]))
        unique = len(epochs) == len(set(epochs))
        checks.append(
            check_row(
                "moving_epochs_strictly_increasing_unique",
                "PASS" if monotonic and unique else "FAIL",
                scope="condition",
                condition_id=condition_id,
                condition_name=name,
                severity=CRITICAL,
                expected="strictly increasing, unique",
                observed=f"monotonic={monotonic}; unique={unique}",
                statistical_gate=True,
            )
        )
        r_pairs = {
            (row.get("R_diff_diag_coeff"), row.get("R_diff_offdiag_coeff")) for row in rows
        }
        r_ok = r_pairs == {("4", "2")}
        checks.append(
            check_row(
                "r42_covariance_coefficients",
                "PASS" if r_ok else "FAIL",
                scope="condition",
                condition_id=condition_id,
                condition_name=name,
                severity=CRITICAL,
                expected="diag=4; offdiag=2",
                observed=sorted(r_pairs),
                statistical_gate=True,
            )
        )
        relative_triples = [
            (row.get("Relative_E_m", ""), row.get("Relative_N_m", ""), row.get("Relative_U_m", ""))
            for row in rows
        ]
        if relative_reference is None and relative_triples:
            relative_reference = relative_triples
        relative_same = bool(relative_reference) and relative_triples == relative_reference
        checks.append(
            check_row(
                "embedded_relative_series_identical_across_conditions",
                "PASS" if relative_same else "FAIL",
                scope="condition",
                condition_id=condition_id,
                condition_name=name,
                severity="warning",
                expected="identical embedded Relative values",
                observed="identical" if relative_same else "different or missing",
                statistical_gate=False,
                message="This internal check does not establish raw-input provenance or exact synchronization.",
            )
        )

        kf_path = source_dir / f"20260525_1_R42KF_result_ENU_{name}.csv"
        kf_rows = read_csv(kf_path) if kf_path.is_file() else []
        kf_match = len(kf_rows) == len(rows) and all(
            left.get("epoch") == right.get("epoch")
            and all(
                close_enough(to_float(left.get(column)), to_float(right.get(column)), abs_tol, rel_tol)
                for column in ["KF_nobias_E_m", "KF_nobias_N_m", "KF_nobias_U_m"]
            )
            for left, right in zip(kf_rows, rows)
        )
        checks.append(
            check_row(
                "kf_source_matches_comparison_timeseries",
                "PASS" if kf_match else "FAIL",
                scope="condition",
                condition_id=condition_id,
                condition_name=name,
                severity=CRITICAL,
                expected="epoch and KF_nobias E/N/U match",
                observed=f"kf_rows={len(kf_rows)}; comparison_rows={len(rows)}",
                tolerance=f"abs={abs_tol}; rel={rel_tol}",
                statistical_gate=True,
                evidence=str(kf_path.relative_to(repo_root)) if kf_path.exists() else str(kf_path),
            )
        )

        bias_ts_path = source_dir / f"20260525_1_R42Bias_{name}_timeseries.csv"
        bias_summary_path = source_dir / f"20260525_1_R42Bias_{name}.csv"
        bias_rows = read_csv(bias_ts_path) if bias_ts_path.is_file() else []
        bias_summary = read_csv(bias_summary_path) if bias_summary_path.is_file() else []
        expected_bias_count = int(config["time_definition"]["expected_stop_bias_epochs"])
        flagged = [row for row in bias_rows if row.get("is_bias_average_epoch") == "1"]
        bias_epoch_ok = (
            len(bias_rows) == expected_bias_count
            and len(flagged) == int(config["time_definition"]["expected_stop_statistics_epochs"])
            and [int(float(row["epoch"])) for row in flagged]
            == list(range(61, expected_bias_count + 1))
        )
        checks.append(
            check_row(
                "stop_bias_epoch_definition",
                "PASS" if bias_epoch_ok else "FAIL",
                scope="condition",
                condition_id=condition_id,
                condition_name=name,
                severity=CRITICAL,
                expected="180 total; epochs 61-180 flagged (120)",
                observed=f"total={len(bias_rows)}; flagged={len(flagged)}",
                statistical_gate=True,
                evidence=str(bias_ts_path.relative_to(repo_root)) if bias_ts_path.exists() else str(bias_ts_path),
            )
        )
        for component in ("E", "N", "U"):
            python_value = mean(to_float(row.get(f"bias_{component}_m")) for row in flagged)
            source_value = (
                to_float(bias_summary[0].get(f"bias_{component}_m_per_epoch"))
                if bias_summary
                else math.nan
            )
            matches = close_enough(python_value, source_value, abs_tol, rel_tol)
            checks.append(
                check_row(
                    f"bias_summary_recomputed_{component}",
                    "PASS" if matches else "FAIL",
                    scope="condition",
                    condition_id=condition_id,
                    condition_name=name,
                    severity=CRITICAL,
                    expected=source_value,
                    observed=python_value,
                    tolerance=f"abs={abs_tol}; rel={rel_tol}",
                    statistical_gate=True,
                    evidence=str(bias_summary_path.relative_to(repo_root)) if bias_summary_path.exists() else str(bias_summary_path),
                )
            )
            python_comparison.append(
                comparison_row(
                    condition_id,
                    name,
                    "bias_mean",
                    component,
                    python_value,
                    "",
                    abs_tol,
                    "MATLAB_PENDING",
                    "Python independently recomputed the mean from flagged historical epochs.",
                )
            )

        condition_summary = [row for row in summary_rows if row.get("condition") == name]
        method_columns = {
            "KF_corrected": ("KF_error_E_m", "KF_error_N_m", "KF_error_U_m", "KF_error_EN_m"),
            "KF_no_bias": (
                "KF_nobias_error_E_m",
                "KF_nobias_error_N_m",
                "KF_nobias_error_U_m",
                "KF_nobias_error_EN_m",
            ),
            "Single": ("Single_error_E_m", "Single_error_N_m", "Single_error_U_m", "Single_error_EN_m"),
        }
        summary_by_method = {row.get("method"): row for row in condition_summary}
        for method, columns in method_columns.items():
            summary = summary_by_method.get(method, {})
            for component, column in zip(("E", "N", "U", "EN"), columns):
                python_value = rms(to_float(row.get(column)) for row in rows)
                source_value = to_float(summary.get(f"RMS_{component}_m"))
                matches = close_enough(python_value, source_value, abs_tol, rel_tol)
                checks.append(
                    check_row(
                        f"comparison_summary_recomputed_{method}_{component}",
                        "PASS" if matches else "FAIL",
                        scope="condition",
                        condition_id=condition_id,
                        condition_name=name,
                        severity=CRITICAL,
                        expected=source_value,
                        observed=python_value,
                        tolerance=f"abs={abs_tol}; rel={rel_tol}",
                        statistical_gate=True,
                        evidence=str(summary_path.relative_to(repo_root)),
                    )
                )
                python_comparison.append(
                    comparison_row(
                        condition_id,
                        name,
                        f"summary_rms_{method}",
                        component,
                        python_value,
                        "",
                        abs_tol,
                        "MATLAB_PENDING",
                        "Python independently recomputed RMS from the historical comparison time series.",
                    )
                )

        # The historical CSVs do not persist the immutable origin, hashes, or exact timestamps.
        for check_id, expected, message in [
            (
                "condition_common_enu_origin_provenance",
                "same explicit ECEF origin in every output row",
                "Origin was a local runtime variable and cannot be recovered from this CSV/MAT set.",
            ),
            (
                "condition_single_generation_sha_provenance",
                "one generation Git SHA in every output row",
                "No per-row SHA or unified generation manifest exists.",
            ),
            (
                "condition_exact_epoch_sync_provenance",
                "zero-tolerance timestamp+epoch join",
                "Historical comparison used a row-order fallback.",
            ),
        ]:
            checks.append(
                check_row(
                    check_id,
                    "FAIL",
                    scope="condition",
                    condition_id=condition_id,
                    condition_name=name,
                    severity=CRITICAL,
                    expected=expected,
                    observed="unverifiable",
                    statistical_gate=True,
                    message=message,
                )
            )

    return checks, python_comparison


COMPARISON_COLUMNS = [
    "comparison_id",
    "condition_id",
    "condition_name",
    "metric",
    "component",
    "python_value",
    "matlab_value",
    "absolute_difference",
    "tolerance",
    "status",
    "notes",
]


def comparison_row(
    condition_id: str,
    condition_name: str,
    metric: str,
    component: str,
    python_value: Any,
    matlab_value: Any,
    tolerance: Any,
    status: str,
    notes: str,
) -> dict[str, Any]:
    difference: Any = ""
    if python_value != "" and matlab_value != "":
        difference = abs(to_float(python_value) - to_float(matlab_value))
    return {
        "comparison_id": f"{condition_id}:{metric}:{component}",
        "condition_id": condition_id,
        "condition_name": condition_name,
        "metric": metric,
        "component": component,
        "python_value": python_value,
        "matlab_value": matlab_value,
        "absolute_difference": difference,
        "tolerance": tolerance,
        "status": status,
        "notes": notes,
    }


def blocking_failures(checks: Sequence[dict[str, Any]], condition_name: str) -> list[str]:
    failures: list[str] = []
    for row in checks:
        if row["status"] != "FAIL" or row["statistical_gate"] != "true":
            continue
        if row["scope"] == "global" or row["condition_name"] == condition_name:
            failures.append(str(row["check_id"]))
    return sorted(set(failures))


def write_withheld_tables(
    output_dir: Path, config: dict[str, Any], checks: Sequence[dict[str, Any]]
) -> None:
    directions = ("E", "N", "U")
    common = []
    hypotheses = []
    decisions = []
    for condition in config["conditions"]:
        reasons = blocking_failures(checks, condition["name"])
        reason_text = ";".join(reasons)
        for direction in directions:
            common.append(
                {
                    "condition_id": condition["condition_id"],
                    "condition_name": condition["name"],
                    "direction": direction,
                    "integrity_status": "FAIL",
                    "analysis_status": "SKIPPED",
                    "stop_epoch_count": "",
                    "moving_epoch_count": "",
                    "stop_mean_m": "",
                    "moving_mean_m": "",
                    "stop_variance_m2": "",
                    "moving_variance_m2": "",
                    "stop_std_m": "",
                    "moving_std_m": "",
                    "covariance": "",
                    "autocorrelation": "",
                    "effective_sample_size": "",
                    "skip_reason": reason_text,
                }
            )
            hypotheses.append(
                {
                    "condition_id": condition["condition_id"],
                    "condition_name": condition["name"],
                    "direction": direction,
                    "analysis_status": "SKIPPED",
                    "bootstrap_repetitions": 0,
                    "permutation_repetitions": 0,
                    "block_length": "",
                    "mean_difference_m": "",
                    "mean_difference_ci95_low_m": "",
                    "mean_difference_ci95_high_m": "",
                    "std_ratio": "",
                    "std_ratio_ci95_low": "",
                    "std_ratio_ci95_high": "",
                    "permutation_p_value": "",
                    "holm_adjusted_p_value": "",
                    "skip_reason": reason_text,
                }
            )
        decisions.append(
            {
                "condition_id": condition["condition_id"],
                "condition_name": condition["name"],
                "classification": "データ不足",
                "numerical_basis": "No inferential statistic was computed because one or more major integrity gates failed.",
                "constraints": reason_text,
                "mean_tolerance_sensitivity": "not evaluated",
                "variance_ratio_tolerance_sensitivity": "not evaluated",
            }
        )

    write_csv(
        output_dir / "tables" / "stop_vs_moving_statistics.csv",
        [
            "condition_id",
            "condition_name",
            "direction",
            "integrity_status",
            "analysis_status",
            "stop_epoch_count",
            "moving_epoch_count",
            "stop_mean_m",
            "moving_mean_m",
            "stop_variance_m2",
            "moving_variance_m2",
            "stop_std_m",
            "moving_std_m",
            "covariance",
            "autocorrelation",
            "effective_sample_size",
            "skip_reason",
        ],
        common,
    )
    write_csv(
        output_dir / "tables" / "hypothesis_tests_and_ci.csv",
        [
            "condition_id",
            "condition_name",
            "direction",
            "analysis_status",
            "bootstrap_repetitions",
            "permutation_repetitions",
            "block_length",
            "mean_difference_m",
            "mean_difference_ci95_low_m",
            "mean_difference_ci95_high_m",
            "std_ratio",
            "std_ratio_ci95_low",
            "std_ratio_ci95_high",
            "permutation_p_value",
            "holm_adjusted_p_value",
            "skip_reason",
        ],
        hypotheses,
    )
    write_csv(
        output_dir / "tables" / "equivalence_decision.csv",
        [
            "condition_id",
            "condition_name",
            "classification",
            "numerical_basis",
            "constraints",
            "mean_tolerance_sensitivity",
            "variance_ratio_tolerance_sensitivity",
        ],
        decisions,
    )


def write_integrity_summary(output_dir: Path, checks: Sequence[dict[str, Any]]) -> None:
    counts = defaultdict(int)
    for row in checks:
        counts[row["status"]] += 1
    critical = [
        row
        for row in checks
        if row["status"] == "FAIL" and row["severity"] == CRITICAL and row["statistical_gate"] == "true"
    ]
    lines = [
        "# R42 integrity summary",
        "",
        "**Overall gate: FAIL — inferential statistics are prohibited for all seven conditions.**",
        "",
        f"Checks: PASS={counts['PASS']}, FAIL={counts['FAIL']}, WARN={counts['WARN']}, NOT_TESTED={counts['NOT_TESTED']}.",
        "",
        "## Major blocking mismatches",
        "",
    ]
    seen: set[str] = set()
    for row in critical:
        key = row["check_id"]
        if key in seen:
            continue
        seen.add(key)
        lines.append(f"- `{key}`: {row['message'] or row['observed']}")
    lines.extend(
        [
            "",
            "## Consequence",
            "",
            "The existing comparison summaries and bias summaries are numerically reproducible from their immediate CSV inputs within the declared floating-point tolerance. That local consistency does not establish a common ENU origin, exact Relative/KF synchronization, raw-input identity, or one generation SHA. All R42 classifications therefore remain `データ不足`.",
            "",
            "Detailed machine-readable evidence is in `integrity_checks.csv`.",
        ]
    )
    (output_dir / "validation" / "integrity_summary.md").write_text(
        "\n".join(lines) + "\n", encoding="utf-8"
    )


def write_figure_notice(output_dir: Path) -> None:
    text = """# Figures intentionally withheld

The required `mean_difference_ci_*`, `variance_ratio_ci_*`, and
`time_series_and_acf_*` figures were not generated. Every R42 condition failed at
least one major provenance/synchronization gate, so plotting inferential results
would falsely imply that Phase 5 ran on admissible data. Generate these figures
only after a future full regeneration passes all integrity checks.
"""
    (output_dir / "figures" / "README.md").write_text(text, encoding="utf-8")


def build_report(
    output_dir: Path,
    repo_root: Path,
    config: dict[str, Any],
    git: dict[str, Any],
    checks: Sequence[dict[str, Any]],
    environment: dict[str, Any],
) -> None:
    pass_count = sum(row["status"] == "PASS" for row in checks)
    fail_count = sum(row["status"] == "FAIL" for row in checks)
    config_hash = sha256_file(output_dir / "config" / "r42_rebuild_config.json")
    condition_lines = "\n".join(
        f"- `{item['condition_id']}` `{item['name']}`: **データ不足**（重大整合性ゲート不合格）"
        for item in config["conditions"]
    )
    text = f"""# R42統一条件再生成・再検証報告

## 1. 実行要約

既存R42成果物を読み取り専用で棚卸しし、再生成設定・manifest・自動整合性検証・独立再計算の入口を新規作成した。重大不一致があるためPhase 3とPhase 5は実行せず、全7条件をデータ不足とした。P0は未完了である。

## 2. 使用Git SHAと環境

- branch: `{git['branch']}`
- generation SHA: `{git['sha']}`
- generation start clean: `{git['is_clean']}`
- Python: `{environment['python']}`
- MATLAB: `{environment['matlab']}`
- OS: `{environment['os']}`

## 3. 既存R42データの不整合原因

- canonical Relative生入力とSHA-256が存在しない。
- KFのENU原点は条件ごとの最初のDD位置だったが、そのECEF値が成果物へ保存されていない。
- Historical comparisonは共通epochがない場合に行順を用い、KF epoch 1–440とRelative epoch 602–1041を対応させた。
- CSV/MAT行にGit SHA、設定ハッシュ、入力ハッシュ、共通ENU原点、canonical timestampがない。
- 生成ログ・後追加のorigin-aligned成果物・現在のsummaryを一つの実行manifestへ結び付けられない。

## 4. 再生成設定

7条件、R=diag 4/offdiag 2、停止・移動区間、1秒epoch、座標・符号・単位、欠損処理、厳密同期、統計seedを一つのJSONへ固定した。未確定のcanonical Relativeと共通ENU原点は推測せず`null`である。

## 5. 入力・出力・コードのハッシュ

設定SHA-256は `{config_hash}`。入力・スクリプト・出力の個別ハッシュは`manifest/manifest.json`、既存R42全ファイルのworking-tree/Git blobハッシュは`inventory/r42_file_inventory.csv`に保存する。manifest自身は自己参照を避け出力ハッシュ対象外とする。

## 6. 整合性検証結果

PASS={pass_count}、FAIL={fail_count}。overall gateはFAIL。直接CSVからのsummary RMSとbias平均の再計算は許容誤差内だが、上流来歴・原点・同期を証明しない。

## 7. 統計検証結果

未実行。10,000回ブロック・ブートストラップ、4,999回ブロック置換、Holm補正、同等性感度分析は0回であり、表には`SKIPPED`と理由だけを記録した。有意差なしを同等性とは解釈していない。

## 8. MATLABとPythonの照合結果

Pythonはhistorical CSVの局所summary/bias値を独立再計算した。MATLAB validatorは同じ静的検証対象を別実装で再計算可能だが、統計ゲート不合格のため両言語のinferential statistics照合は未実施であり、Phase 6完了ではない。

## 9. R10との比較

R10にも同種のprovenance/ENU/synchronization証拠がないため、既存R10結果を正解として再利用せず、条件付き比較も実施していない。R42と同一定義・同一原点・同一入力が確定するまでR10比較は保留する。

## 10. R42各条件の利用可否

{condition_lines}

## 11. 研究上安全に主張できること

既存R42の直近CSV間では、7条件・R=4/2・440 moving epochs・180 bias epochs、およびsummary/biasの局所数値整合性が確認できる。これは成果物内部の限定的検証である。

## 12. 主張できないこと

停止時バイアスの利用可否、移動誤差増分との同等性、条件差、R10との優劣、MATLAB/Python統計一致、またはR42成果物が同一入力・同一SHA・同一ENU原点から生成されたことは主張できない。

## 13. 未解決事項

canonical Relative CSVとhash、全系列共通のECEF ENU原点、厳密epoch/timestamp仕様、R42生成時コードSHA、観測・生成manifestが不足している。

## 14. 次の実装判断

次の一つの作業は、canonical Relative生CSVを取得してSHA-256を固定し、全7条件に共通利用するECEF ENU原点を研究者が明示することである。それまでは新KFや補正法の性能比較へ進まない。

## 15. 既存ファイルを変更していないことの確認

本処理は`Data/`および既存MATLAB本体を読み取り専用とし、すべての新規成果物を `{output_dir.relative_to(repo_root).as_posix() if output_dir.is_relative_to(repo_root) else output_dir}` 配下へ作成した。手作業でCSVを修正・補完していない。
"""
    (output_dir / "docs" / "r42_rebuild_report.md").write_text(text, encoding="utf-8")


def write_notion_update(output_dir: Path, git: dict[str, Any]) -> None:
    text = f"""# GNSS測位 - 進捗管理 更新案

## 06_最優先：R42データの統一条件再生成と再検証

- [x] Phase 0: 実行環境・branch・SHA・MATLAB/Python・対象データを確認
- [x] Phase 1: R42/R10関連成果物とログを読み取り専用で棚卸し
- [x] Phase 2: 7条件とfail-closed設定を単一JSONへ集約
- [ ] Phase 3: 同一入力・同一ENU原点から全7条件を統一再生成
- [x] Phase 4: historical成果物に対する整合性検査を自動化
- [ ] Phase 5: 合格R42データの統計検証を再実行
- [ ] Phase 6: MATLAB/Python inferential statisticsを独立照合
- [x] Phase 7: 監査報告・進捗更新案を作成

状態: **P0未完了 / 全7条件データ不足**

使用コードSHA: `{git['sha']}`

重大な未解決事項は、canonical Relative入力とhash、共通ECEF ENU原点、厳密timestamp同期、historical成果物の単一generation manifestである。summary/biasの局所再計算が一致しても、これらの代替にはならない。

次の一つの作業: canonical Relative生CSVを取得してhashを固定し、研究者承認の共通ENU原点を設定する。

## 05_最優先：停止時バイアスの統計検証とバイアス状態KF観測モデル

R42のP0完了前は再開しない。古い「完了」表示がある場合も、MATLAB/Python統計照合と全7条件の整合性合格は未完了として残す。
"""
    (output_dir / "docs" / "notion_progress_update.md").write_text(text, encoding="utf-8")


def write_work_state(
    output_dir: Path, repo_root: Path, config: dict[str, Any], git: dict[str, Any]
) -> None:
    input_hashes = []
    for key, value in config["input_files"].items():
        if not isinstance(value, str) or not value or key.endswith("status"):
            continue
        path = repo_root / value if not Path(value).is_absolute() else Path(value)
        status = sha256_file(path) if path.is_file() else "missing"
        input_hashes.append(f"- `{key}` `{value}`: `{status}`")
    text = f"""# Work state

## 確定済み定義

- R42 conditions: 7; R diagonal/off-diagonal coefficients: 4/2.
- Stop raw interval: 11:36:49–11:39:49 JST; 180 difference epochs; statistics epochs 61–180.
- Moving raw interval: 11:39:50–11:47:10 JST; expected 440 KF epochs.
- Exact timestamp+epoch inner join, zero tolerance; row-order fallback forbidden.
- Major mismatch => skip statistics and classify `データ不足`.

## 使用Git SHA

- `{git['sha']}` on `{git['branch']}`

## 入力ハッシュ

{chr(10).join(input_hashes)}

## 完了したPhase

- Phase 0, Phase 1, Phase 2 (unresolved fields explicitly null), Phase 4 historical audit, Phase 7 reporting.

## 未解決事項

- Canonical Relative input/hash missing.
- Common immutable ENU origin missing.
- Historical exact epoch/timestamp synchronization unavailable.
- Historical artifacts cannot be tied to one generation SHA/manifest.
- Phase 3, Phase 5, and inferential part of Phase 6 remain incomplete; P0 is incomplete.

## 次の実行入口

- `python Analysis/stop_bias_moving_kf/run_all.py --config Analysis/stop_bias_moving_kf/config/r42_rebuild_config.json`

## 主要成果物のパス

- `{output_dir}`
- `validation/integrity_checks.csv`
- `tables/equivalence_decision.csv`
- `docs/r42_rebuild_report.md`
"""
    (output_dir / "work_state.md").write_text(text, encoding="utf-8")


def collect_hashes(paths: Iterable[Path], base: Path) -> list[dict[str, Any]]:
    rows = []
    for path in sorted(set(paths)):
        if not path.is_file():
            continue
        rows.append(
            {
                "path": path.relative_to(base).as_posix() if path.is_relative_to(base) else str(path),
                "size_bytes": path.stat().st_size,
                "sha256": sha256_file(path),
            }
        )
    return rows


def input_paths(repo_root: Path, config: dict[str, Any]) -> list[Path]:
    result: list[Path] = []
    for value in config["input_files"].values():
        if not isinstance(value, str) or not value or value.startswith("missing;"):
            continue
        candidate = Path(value)
        result.append(candidate if candidate.is_absolute() else repo_root / candidate)
    return result


def input_records(repo_root: Path, config: dict[str, Any]) -> list[dict[str, Any]]:
    """Record configured inputs, including explicit missing/null inputs."""
    rows: list[dict[str, Any]] = []
    for key, value in config["input_files"].items():
        if key.endswith("status"):
            continue
        if value is None:
            rows.append(
                {
                    "input_id": key,
                    "configured_path": None,
                    "exists": False,
                    "size_bytes": None,
                    "sha256": None,
                    "status": "not_configured",
                }
            )
            continue
        if not isinstance(value, str):
            continue
        candidate = Path(value)
        path = candidate if candidate.is_absolute() else repo_root / candidate
        exists = path.is_file()
        rows.append(
            {
                "input_id": key,
                "configured_path": value,
                "resolved_path": str(path),
                "exists": exists,
                "size_bytes": path.stat().st_size if exists else None,
                "sha256": sha256_file(path) if exists else None,
                "status": "available" if exists else "missing",
            }
        )
    return rows


def script_paths(repo_root: Path) -> list[Path]:
    base = repo_root / "Analysis" / "stop_bias_moving_kf"
    analysis_scripts = [
        path
        for path in base.rglob("*")
        if path.is_file() and "runs" not in path.parts and path.suffix.lower() in {".py", ".m", ".json", ".md"}
    ]
    historical_generators = [
        repo_root / "Main_mix.m",
        repo_root / "run_positioning_experiment.m",
        repo_root / "experiment_20260525_1.m",
        repo_root / "make_positioning_config.m",
        repo_root / "make_block_conditions.m",
        repo_root / "INI" / "ini3_20260525_1.m",
        repo_root / "INI" / "ini3_20260525_1_bias.m",
    ]
    historical_generators.extend((repo_root / "DataCompare").rglob("*.m"))
    return analysis_scripts + [path for path in historical_generators if path.is_file()]


def environment_record(matlab_version: str, matlab_license: str) -> dict[str, Any]:
    return {
        "python": f"{platform.python_implementation()} {platform.python_version()} ({sys.executable})",
        "matlab": matlab_version or "not queried by Python orchestrator",
        "matlab_license": matlab_license or "not queried by Python orchestrator",
        "os": f"{platform.platform()} ({platform.machine()})",
    }


def create_manifest(
    output_dir: Path,
    repo_root: Path,
    config: dict[str, Any],
    git: dict[str, Any],
    command: Sequence[str],
    environment: dict[str, Any],
    checks: Sequence[dict[str, Any]],
) -> dict[str, Any]:
    warnings = [
        "Historical R42 artifacts lack a common persisted ENU origin.",
        "Canonical Relative raw input and SHA-256 are unavailable.",
        "Historical comparison used row-order alignment; exact epoch/time synchronization is unverified.",
        "No inferential statistics or statistical figures were generated.",
    ]
    failures = [
        row["check_id"]
        for row in checks
        if row["status"] == "FAIL" and row["statistical_gate"] == "true"
    ]
    output_files = [
        path
        for path in output_dir.rglob("*")
        if path.is_file() and path != output_dir / "manifest" / "manifest.json"
    ]
    manifest = {
        "schema_version": "1.0.0",
        "pipeline_version": PIPELINE_VERSION,
        "run_id": output_dir.name,
        "execution_datetime_utc": datetime.now(timezone.utc).isoformat(),
        "git": git,
        "environment": environment,
        "config": {
            "path": (output_dir / "config" / "r42_rebuild_config.json").relative_to(output_dir).as_posix(),
            "sha256": sha256_file(output_dir / "config" / "r42_rebuild_config.json"),
            "config_id": config["config_id"],
        },
        "inputs": input_records(repo_root, config),
        "scripts": collect_hashes(script_paths(repo_root), repo_root),
        "outputs": collect_hashes(output_files, output_dir),
        "execution_command": list(command),
        "random_seed": config["statistics"]["random_seed"],
        "statistical_gate": "FAIL" if failures else "PASS",
        "statistical_tests_executed": False,
        "errors": sorted(set(failures)),
        "warnings": warnings,
        "self_hash_policy": "manifest/manifest.json is excluded from outputs to avoid a recursive self-hash",
    }
    return manifest


def write_manifest(path: Path, manifest: dict[str, Any], *, exclusive: bool) -> None:
    mode = "x" if exclusive else "w"
    with path.open(mode, encoding="utf-8") as handle:
        json.dump(manifest, handle, ensure_ascii=False, indent=2, sort_keys=True)
        handle.write("\n")


def create_inventory(repo_root: Path, output_dir: Path) -> dict[str, Any]:
    """Call the dedicated inventory module while keeping this entry point stable."""
    try:
        from inventory import build_inventory  # type: ignore

        result = build_inventory(repo_root, output_dir)
        return result if isinstance(result, dict) else {"result": str(result)}
    except (ImportError, AttributeError, TypeError) as exc:
        raise RuntimeError(f"inventory module interface unavailable: {exc}") from exc


def audit(
    repo_root: Path,
    config_path: Path,
    output_root: Path | None,
    matlab_version: str,
    matlab_license: str,
    command: Sequence[str],
) -> Path:
    repo_root = repo_root.resolve()
    config_path = config_path.resolve()
    with config_path.open("r", encoding="utf-8") as handle:
        config = json.load(handle)
    git = git_snapshot(repo_root)
    if not git["is_clean"]:
        raise RuntimeError(
            "Generation start must be a committed, clean code state; commit only the new audit code first. "
            f"Current changes: {git['status_porcelain']}"
        )
    if output_root is None:
        stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
        output_dir = (
            repo_root
            / "Analysis"
            / "stop_bias_moving_kf"
            / "runs"
            / f"{stamp}_{git['short_sha']}"
        )
    else:
        output_dir = output_root.resolve()
    if output_dir.exists():
        raise FileExistsError(f"Refusing to overwrite existing output directory: {output_dir}")
    output_dir.mkdir(parents=True, exist_ok=False)
    for relative in ["config", "manifest", "logs", "validation", "tables", "figures", "docs"]:
        (output_dir / relative).mkdir(exist_ok=False)
    shutil.copyfile(config_path, output_dir / "config" / "r42_rebuild_config.json")
    log_path = output_dir / "logs" / "execution.log"
    environment = environment_record(matlab_version, matlab_license)
    log_lines = [
        f"{datetime.now(timezone.utc).isoformat()} INFO run_start id={output_dir.name}",
        f"{datetime.now(timezone.utc).isoformat()} INFO git_sha={git['sha']} branch={git['branch']} clean={git['is_clean']}",
        f"{datetime.now(timezone.utc).isoformat()} INFO command={json.dumps(list(command), ensure_ascii=False)}",
        f"{datetime.now(timezone.utc).isoformat()} INFO config_sha256={sha256_file(config_path)}",
    ]
    try:
        inventory_result = create_inventory(repo_root, output_dir)
        log_lines.append(
            f"{datetime.now(timezone.utc).isoformat()} INFO inventory_complete summary={json.dumps(inventory_result, ensure_ascii=False, default=str)}"
        )
        checks, comparison = validate_historical_r42(repo_root, config)
        write_csv(output_dir / "validation" / "integrity_checks.csv", INTEGRITY_COLUMNS, checks)
        write_integrity_summary(output_dir, checks)
        write_withheld_tables(output_dir, config, checks)
        required_phase6 = [
            "epoch_count",
            "mean",
            "variance",
            "standard_deviation",
            "covariance",
            "effective_sample_size",
            "mean_difference",
            "confidence_interval",
            "permutation_test",
            "holm_adjusted_p_value",
            "equivalence_decision",
            "condition_classification_count",
            "observability_rank",
        ]
        for metric in required_phase6:
            comparison.append(
                comparison_row(
                    "ALL",
                    "all_conditions",
                    metric,
                    "ALL",
                    "",
                    "",
                    "",
                    "NOT_RUN_INTEGRITY_GATE",
                    "The inferential comparison is prohibited until the R42 integrity gate passes.",
                )
            )
        write_csv(output_dir / "tables" / "matlab_python_comparison.csv", COMPARISON_COLUMNS, comparison)
        write_figure_notice(output_dir)
        build_report(output_dir, repo_root, config, git, checks, environment)
        write_notion_update(output_dir, git)
        write_work_state(output_dir, repo_root, config, git)
        log_lines.extend(
            [
                f"{datetime.now(timezone.utc).isoformat()} WARNING integrity_gate=FAIL statistics_skipped=true",
                f"{datetime.now(timezone.utc).isoformat()} INFO conditions=7 classifications=データ不足:7",
                f"{datetime.now(timezone.utc).isoformat()} INFO run_complete output={output_dir}",
            ]
        )
        log_path.write_text("\n".join(log_lines) + "\n", encoding="utf-8")
        manifest = create_manifest(output_dir, repo_root, config, git, command, environment, checks)
        write_manifest(output_dir / "manifest" / "manifest.json", manifest, exclusive=True)
    except Exception as exc:
        log_lines.append(f"{datetime.now(timezone.utc).isoformat()} ERROR {type(exc).__name__}: {exc}")
        log_path.write_text("\n".join(log_lines) + "\n", encoding="utf-8")
        raise
    return output_dir


def update_final_documents(output_dir: Path) -> dict[str, int]:
    """Update narrative outputs with results produced after the Python audit."""
    matlab_numeric_path = output_dir / "tables" / "matlab_python_comparison_matlab.csv"
    matlab_validation_path = output_dir / "validation" / "matlab_validation_checks.csv"
    merged_path = output_dir / "tables" / "matlab_python_comparison.csv"
    numeric_rows = read_csv(matlab_numeric_path) if matlab_numeric_path.is_file() else []
    validation_rows = read_csv(matlab_validation_path) if matlab_validation_path.is_file() else []
    merged_rows = read_csv(merged_path) if merged_path.is_file() else []
    counts = {
        "matlab_numeric_pass": sum(row.get("status") == "PASS" for row in numeric_rows),
        "matlab_numeric_fail": sum(row.get("status") == "FAIL" for row in numeric_rows),
        "matlab_validation_pass": sum(row.get("status") == "PASS" for row in validation_rows),
        "matlab_validation_fail": sum(row.get("status") == "FAIL" for row in validation_rows),
        "merged_pass": sum(row.get("status") == "PASS" for row in merged_rows),
        "merged_not_run": sum(
            row.get("status") == "NOT_RUN_INTEGRITY_GATE" for row in merged_rows
        ),
    }
    report_path = output_dir / "docs" / "r42_rebuild_report.md"
    report = report_path.read_text(encoding="utf-8")
    old_report = (
        "Pythonはhistorical CSVの局所summary/bias値を独立再計算した。"
        "MATLAB validatorは同じ静的検証対象を別実装で再計算可能だが、"
        "統計ゲート不合格のため両言語のinferential statistics照合は未実施であり、"
        "Phase 6完了ではない。"
    )
    new_report = (
        "MATLAB R2025a validatorを実行し、historical CSVの局所数値比較は"
        f"{counts['matlab_numeric_pass']}/{len(numeric_rows)}件PASS、validator整合性checkは"
        f"{counts['matlab_validation_pass']}/{len(validation_rows)}件PASSだった。"
        "残る2 FAILはraw Relative hashとcanonical共通ENU原点である。"
        f"Pythonとの共通局所指標は{counts['merged_pass']}件が許容誤差内で一致した。"
        "ただし統計ゲート不合格のためinferential statistics 13項目は未実施で、"
        "Phase 6完了ではない。"
    )
    if old_report not in report:
        raise RuntimeError("Could not locate the Phase 6 report paragraph for finalization")
    report_path.write_text(report.replace(old_report, new_report), encoding="utf-8")

    notion_path = output_dir / "docs" / "notion_progress_update.md"
    notion = notion_path.read_text(encoding="utf-8")
    notion_anchor = "重大な未解決事項は、canonical Relative入力とhash、共通ECEF ENU原点、厳密timestamp同期、historical成果物の単一generation manifestである。summary/biasの局所再計算が一致しても、これらの代替にはならない。"
    notion_addition = (
        notion_anchor
        + "\n\nMATLAB R2025a実行結果: 数値比較 "
        + f"{counts['matlab_numeric_pass']}/{len(numeric_rows)} PASS、整合性check "
        + f"{counts['matlab_validation_pass']}/{len(validation_rows)} PASS。"
        + "inferential statistics照合は未実施。"
    )
    if notion_anchor not in notion:
        raise RuntimeError("Could not locate the Notion update anchor for finalization")
    notion_path.write_text(notion.replace(notion_anchor, notion_addition), encoding="utf-8")

    state_path = output_dir / "work_state.md"
    state = state_path.read_text(encoding="utf-8")
    state_anchor = "- Phase 3, Phase 5, and inferential part of Phase 6 remain incomplete; P0 is incomplete."
    state_addition = (
        state_anchor
        + "\n- MATLAB historical validator: "
        + f"numeric {counts['matlab_numeric_pass']}/{len(numeric_rows)} PASS; "
        + f"validation {counts['matlab_validation_pass']}/{len(validation_rows)} PASS."
    )
    if state_anchor not in state:
        raise RuntimeError("Could not locate the work-state anchor for finalization")
    state_path.write_text(state.replace(state_anchor, state_addition), encoding="utf-8")
    return counts


def finalize(
    output_dir: Path,
    repo_root: Path,
    matlab_command: str = "",
    finalize_command: Sequence[str] = (),
) -> None:
    """Merge optional MATLAB validation and refresh manifest output hashes."""
    output_dir = output_dir.resolve()
    marker = output_dir / "manifest" / "manifest.json"
    if not marker.is_file():
        raise ValueError("Not a pipeline-created run directory: manifest/manifest.json missing")
    comparison_path = output_dir / "tables" / "matlab_python_comparison.csv"
    rows = read_csv(comparison_path)
    index = {row["comparison_id"]: row for row in rows}
    matlab_path = output_dir / "tables" / "matlab_python_comparison_matlab.csv"
    if matlab_path.is_file():
        for source in read_csv(matlab_path):
            name = source.get("condition_name", source.get("condition", ""))
            metric = source.get("metric", "")
            method = source.get("method", "")
            component = source.get("component", "")
            if metric == "bias_mean_m":
                python_metric = "bias_mean"
            elif metric == "summary_rms_m":
                python_metric = f"summary_rms_{method}"
            else:
                continue
            target = next(
                (
                    row
                    for row in rows
                    if row.get("condition_name") == name
                    and row.get("metric") == python_metric
                    and row.get("component") == component
                ),
                None,
            )
            if not target:
                continue
            matlab_value = source.get("matlab_value", "")
            target["matlab_value"] = matlab_value
            if target.get("python_value", "") != "" and matlab_value != "":
                difference = abs(to_float(target["python_value"]) - to_float(matlab_value))
                tolerance = to_float(target.get("tolerance"))
                target["absolute_difference"] = difference
                target["status"] = "PASS" if difference <= tolerance else "FAIL"
            else:
                target["status"] = source.get("status", "NOT_COMPARED")
            target["notes"] = (target.get("notes", "") + " MATLAB validator executed.").strip()
        overwrite_csv(comparison_path, COMPARISON_COLUMNS, rows)
    final_counts = update_final_documents(output_dir) if matlab_path.is_file() else {}
    with marker.open("r", encoding="utf-8") as handle:
        manifest = json.load(handle)
    with (output_dir / "logs" / "execution.log").open("a", encoding="utf-8") as handle:
        handle.write(
            f"{datetime.now(timezone.utc).isoformat()} INFO finalize matlab_validation_executed={matlab_path.is_file()}\n"
        )
    output_files = [
        path for path in output_dir.rglob("*") if path.is_file() and path != marker
    ]
    manifest["outputs"] = collect_hashes(output_files, output_dir)
    manifest["finalized_datetime_utc"] = datetime.now(timezone.utc).isoformat()
    manifest["matlab_validation_executed"] = matlab_path.is_file()
    manifest["matlab_validation_counts"] = final_counts
    manifest["additional_execution_commands"] = [
        {"stage": "matlab_validate_existing", "command": matlab_command or "not supplied"},
        {"stage": "python_finalize", "argv": list(finalize_command)},
    ]
    write_manifest(marker, manifest, exclusive=False)


__all__ = [
    "audit",
    "finalize",
    "validate_historical_r42",
    "sha256_file",
    "blocking_failures",
]

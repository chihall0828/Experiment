"""Read-only inventory for the historical R42 GNSS artefacts.

The module deliberately treats everything below ``repo_root`` as immutable input.
It writes two files below a *new* ``output_dir/inventory`` directory:

* ``r42_file_inventory.csv`` -- one machine-readable row per inspected file
* ``r42_inconsistencies.md`` -- evidence-backed findings and limitations

Only file headers are read from MATLAB MAT files.  Loading MAT variables would make
the inventory depend on scipy/h5py and, more importantly, would blur the distinction
between a byte-level inventory and the later scientific validation phase.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import re
import subprocess
from collections import Counter, defaultdict
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterable, Mapping, Sequence

import pandas as pd


UNKNOWN = "不明"
R42_RELATIVE = Path("Data/20260525_1_R42")
GENERIC_RELATIVE = Path("Data/20260525_1")
RAW_INPUT_SUFFIXES = {
    ".nmea",
    ".sbf",
    ".obs",
    ".nav",
    ".rinex",
    ".26n",
    ".26o",
    ".26p",
}
TEXT_SUFFIXES = {".csv", ".log", ".txt", ".json", ".md", ".m", ".py"}
CONDITION_RE = re.compile(
    r"(normal|(?:block|uniform)_az\d+_\d+_ele\d+(?:_seed\d+)?)",
    re.IGNORECASE,
)
SHA_CONTEXT_RE = re.compile(r"(?:git|commit|sha)[^\r\n]{0,100}", re.IGNORECASE)
HEX_SHA_RE = re.compile(r"(?<![0-9a-f])[0-9a-f]{7,64}(?![0-9a-f])", re.IGNORECASE)
R_LOG_RE = re.compile(
    r"R\s+coefficients:\s*diagonal\s*=\s*([-+0-9.eE]+),\s*"
    r"off-diagonal\s*=\s*([-+0-9.eE]+)",
    re.IGNORECASE,
)
ALIGNMENT_RE = re.compile(
    r"No common epoch numbers.*?(?:row-order alignment|row order alignment).*",
    re.IGNORECASE,
)


INVENTORY_COLUMNS = [
    "scope",
    "path",
    "file_name",
    "file_type",
    "extension",
    "size_bytes",
    "modified_utc",
    "sha256_worktree_bytes",
    "tracked",
    "git_head_blob_sha",
    "git_index_blob_sha",
    "git_worktree_blob_sha",
    "worktree_matches_head_blob",
    "worktree_matches_index_blob",
    "last_touch_commit_sha",
    "last_touch_commit_time",
    "embedded_git_shas",
    "row_count",
    "column_count",
    "columns",
    "dtypes",
    "epoch_columns",
    "epoch_ranges",
    "time_columns",
    "time_ranges",
    "sampling_periods",
    "conditions",
    "condition_ids",
    "r_settings",
    "coordinate_system",
    "units",
    "enu_conversion_origin",
    "sign_definition",
    "stop_interval",
    "moving_interval",
    "input_files",
    "generator_code",
    "mat_format",
    "mat_header_description",
    "mat_version",
    "mat_endian",
    "counterpart_paths",
    "counterpart_sha256",
    "counterpart_hash_matches",
    "profile_status",
    "profile_error",
]


def _json(value: Any) -> str:
    """Stable JSON for values embedded in the CSV."""

    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def _normalise_scalar(value: Any) -> Any:
    if value is None:
        return None
    try:
        if bool(pd.isna(value)):
            return None
    except (TypeError, ValueError):
        pass
    if hasattr(value, "item"):
        try:
            value = value.item()
        except (TypeError, ValueError):
            pass
    if isinstance(value, (datetime, pd.Timestamp)):
        return value.isoformat()
    if isinstance(value, float):
        if not math.isfinite(value):
            return None
        return float(value)
    if isinstance(value, (int, bool, str)):
        return value
    return str(value)


def _unique_values(series: pd.Series, limit: int = 100) -> list[Any]:
    values: list[Any] = []
    seen: set[str] = set()
    for raw in series.dropna().tolist():
        value = _normalise_scalar(raw)
        marker = _json(value)
        if marker not in seen:
            seen.add(marker)
            values.append(value)
        if len(values) >= limit:
            break
    return values


def _run_git(
    repo_root: Path,
    args: Sequence[str],
    *,
    binary: bool = False,
) -> str | bytes:
    completed = subprocess.run(
        ["git", *args],
        cwd=repo_root,
        check=False,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=not binary,
    )
    if completed.returncode != 0:
        return b"" if binary else ""
    return completed.stdout


def _git_facts(repo_root: Path) -> dict[str, str]:
    def value(*args: str) -> str:
        result = _run_git(repo_root, list(args))
        return result.strip() if isinstance(result, str) and result.strip() else UNKNOWN

    return {
        "head": value("rev-parse", "HEAD"),
        "branch": value("branch", "--show-current"),
        "object_format": value("rev-parse", "--show-object-format"),
    }


def _parse_stage_map(repo_root: Path) -> dict[str, str]:
    raw = _run_git(repo_root, ["ls-files", "--stage", "-z"], binary=True)
    mapping: dict[str, str] = {}
    if not isinstance(raw, bytes):
        return mapping
    for record in raw.split(b"\0"):
        if not record or b"\t" not in record:
            continue
        metadata, raw_path = record.split(b"\t", 1)
        fields = metadata.split()
        if len(fields) >= 3 and fields[2] == b"0":
            mapping[raw_path.decode("utf-8", "surrogateescape")] = fields[1].decode("ascii")
    return mapping


def _parse_head_map(repo_root: Path) -> dict[str, str]:
    raw = _run_git(repo_root, ["ls-tree", "-r", "--full-tree", "-z", "HEAD"], binary=True)
    mapping: dict[str, str] = {}
    if not isinstance(raw, bytes):
        return mapping
    for record in raw.split(b"\0"):
        if not record or b"\t" not in record:
            continue
        metadata, raw_path = record.split(b"\t", 1)
        fields = metadata.split()
        if len(fields) >= 3 and fields[1] == b"blob":
            mapping[raw_path.decode("utf-8", "surrogateescape")] = fields[2].decode("ascii")
    return mapping


def _last_touch_map(repo_root: Path, wanted_paths: set[str]) -> dict[str, tuple[str, str]]:
    """Return the newest reachable commit mentioning each selected path.

    This is intentionally labelled "last touch", not "generating commit": Git cannot
    establish which executable produced an opaque result file.
    """

    raw = _run_git(
        repo_root,
        [
            "log",
            "--format=@@INVENTORY_COMMIT@@%H%x09%cI",
            "--name-only",
            "--",
            R42_RELATIVE.as_posix(),
            GENERIC_RELATIVE.as_posix(),
            "run_R42_full.log",
            "run_R42_compare_only.log",
        ],
    )
    if not isinstance(raw, str):
        return {}
    result: dict[str, tuple[str, str]] = {}
    commit = UNKNOWN
    commit_time = UNKNOWN
    prefix = "@@INVENTORY_COMMIT@@"
    for line in raw.splitlines():
        if line.startswith(prefix):
            parts = line[len(prefix) :].split("\t", 1)
            commit = parts[0]
            commit_time = parts[1] if len(parts) > 1 else UNKNOWN
        elif line and line in wanted_paths and line not in result:
            result[line] = (commit, commit_time)
    return result


def _is_within(path: Path, parent: Path) -> bool:
    try:
        path.relative_to(parent)
        return True
    except ValueError:
        return False


def _counterpart_candidates(relative: Path, generic_dir: Path) -> list[tuple[Path, str]]:
    """Map an R42 relative path to current and legacy generic naming schemes."""

    relative_text = relative.as_posix()
    candidates: list[tuple[Path, str]] = []
    if "20260525_1_R42" in relative_text:
        current = relative_text.replace("20260525_1_R42", "20260525_1")
        legacy = relative_text.replace("20260525_1_R42", "20260525_1_")
        candidates.append((generic_dir / Path(current), "remove _R42"))
        if legacy != current:
            candidates.append((generic_dir / Path(legacy), "replace R42 with legacy underscore"))
    else:
        candidates.append((generic_dir / relative, "same relative path"))
    deduplicated: list[tuple[Path, str]] = []
    seen: set[Path] = set()
    for path, rule in candidates:
        if path not in seen:
            seen.add(path)
            deduplicated.append((path, rule))
    return deduplicated


def _discover_files(
    repo_root: Path,
    r42_dir: Path,
    generic_dir: Path,
) -> tuple[dict[Path, str], list[dict[str, Any]], list[dict[str, str]]]:
    files: dict[Path, str] = {}
    pairs: list[dict[str, Any]] = []
    missing: list[dict[str, str]] = []
    for r42_file in sorted(path for path in r42_dir.rglob("*") if path.is_file()):
        files[r42_file] = "r42"
        relative = r42_file.relative_to(r42_dir)
        for candidate, rule in _counterpart_candidates(relative, generic_dir):
            if candidate.is_file():
                files.setdefault(candidate, "generic_counterpart")
                pairs.append({"r42": r42_file, "generic": candidate, "rule": rule})
            else:
                missing.append(
                    {
                        "r42": r42_file.relative_to(repo_root).as_posix(),
                        "candidate": candidate.relative_to(repo_root).as_posix(),
                        "rule": rule,
                    }
                )

    # Raw receiver/RINEX inputs and logs are part of the measurable provenance chain,
    # even though R42 does not carry private copies of them.
    for generic_file in sorted(path for path in generic_dir.rglob("*") if path.is_file()):
        suffix = generic_file.suffix.lower()
        if suffix in RAW_INPUT_SUFFIXES:
            files.setdefault(generic_file, "generic_input")
        elif suffix == ".log":
            files.setdefault(generic_file, "generic_log")
    for log_path in sorted(repo_root.glob("*R42*.log")):
        if log_path.is_file():
            files.setdefault(log_path, "r42_log")
    return files, pairs, missing


def _hash_file(path: Path, object_format: str) -> tuple[str, str]:
    raw_hash = hashlib.sha256()
    git_algorithm = object_format if object_format in hashlib.algorithms_available else "sha1"
    git_hash = hashlib.new(git_algorithm)
    git_hash.update(f"blob {path.stat().st_size}\0".encode("ascii"))
    with path.open("rb") as handle:
        while True:
            chunk = handle.read(1024 * 1024)
            if not chunk:
                break
            raw_hash.update(chunk)
            git_hash.update(chunk)
    return raw_hash.hexdigest(), git_hash.hexdigest()


def _file_type(path: Path) -> str:
    return {
        ".csv": "CSV",
        ".mat": "MATLAB MAT",
        ".fig": "MATLAB figure",
        ".png": "PNG image",
        ".log": "text log",
        ".nmea": "NMEA receiver data",
        ".sbf": "Septentrio binary receiver data",
        ".26n": "RINEX navigation",
        ".26o": "RINEX observation",
        ".26p": "RINEX navigation",
    }.get(path.suffix.lower(), "binary/other")


def _numeric_range(series: pd.Series) -> dict[str, Any] | None:
    numeric = pd.to_numeric(series, errors="coerce").dropna()
    if numeric.empty:
        return None
    return {
        "min": _normalise_scalar(numeric.min()),
        "max": _normalise_scalar(numeric.max()),
        "count": int(numeric.count()),
    }


def _time_range(series: pd.Series) -> dict[str, Any] | None:
    if pd.api.types.is_numeric_dtype(series):
        return _numeric_range(series)
    parsed = pd.to_datetime(series, errors="coerce")
    parsed = parsed.dropna()
    if parsed.empty:
        return None
    return {
        "min": parsed.min().isoformat(),
        "max": parsed.max().isoformat(),
        "count": int(parsed.count()),
    }


def _sampling_periods(
    frame: pd.DataFrame,
    columns: Sequence[str],
    condition_columns: Sequence[str],
) -> dict[str, Any]:
    result: dict[str, Any] = {}
    groups: Iterable[pd.DataFrame]
    if condition_columns:
        groups = (
            group
            for _, group in frame.groupby(condition_columns[0], sort=False, dropna=False)
        )
    else:
        groups = (frame,)
    cached_groups = list(groups)
    for column in columns:
        positive_differences: list[float] = []
        for group in cached_groups:
            numeric = pd.to_numeric(group[column], errors="coerce").dropna()
            if len(numeric) < 2:
                continue
            differences = numeric.diff().dropna()
            positive_differences.extend(float(value) for value in differences[differences > 0])
        if positive_differences:
            values = pd.Series(positive_differences, dtype="float64")
            result[column] = {
                "median_positive_delta": float(values.median()),
                "min_positive_delta": float(values.min()),
                "max_positive_delta": float(values.max()),
            }
    return result


def _column_units(columns: Sequence[str]) -> dict[str, str]:
    units: dict[str, str] = {}
    for column in columns:
        lower = column.lower()
        if re.search(r"(?:^|_)m(?:_|$)|_m$", lower):
            units[column] = "m"
        elif lower.endswith("_s") or "time_s" in lower:
            units[column] = "s"
        elif lower.endswith("_deg") or "_deg_" in lower:
            units[column] = "deg"
        elif lower.endswith("_count") or "_count_" in lower:
            units[column] = "count"
        elif "epoch" in lower:
            units[column] = "epoch index"
    return units


def _coordinate_system(columns: Sequence[str], path: Path) -> str:
    lower_columns = [column.lower() for column in columns]
    has_enu = any(re.search(r"(?:^|_)(?:e|n|u)(?:_|$)", name) for name in lower_columns)
    has_xyz = any(re.search(r"(?:^|_)(?:x|y|z)(?:_|$)", name) for name in lower_columns)
    evidence: list[str] = []
    if has_enu:
        evidence.append("ENU (column names)")
    if has_xyz:
        evidence.append("XYZ/ECEF candidate (column names; frame not encoded)")
    if not evidence and "enu" in path.name.lower():
        evidence.append("ENU (file name)")
    return "; ".join(evidence) if evidence else UNKNOWN


def _explicit_enu_origin(frame: pd.DataFrame) -> str:
    origin_columns = [
        column
        for column in frame.columns
        if re.search(
            r"enu_origin|origin_(?:lat|lon|lng|height|ecef_[xyz]|[xyz])(?:_|$)",
            column.lower(),
        )
    ]
    if not origin_columns:
        return UNKNOWN
    return _json({column: _unique_values(frame[column]) for column in origin_columns})


def _extract_embedded_shas(text: str) -> list[str]:
    values: set[str] = set()
    for context in SHA_CONTEXT_RE.findall(text):
        values.update(match.lower() for match in HEX_SHA_RE.findall(context))
    return sorted(values)


def _csv_profile(path: Path) -> dict[str, Any]:
    errors: list[str] = []
    try:
        frame = pd.read_csv(path, low_memory=False)
    except UnicodeDecodeError:
        frame = pd.read_csv(path, low_memory=False, encoding="cp932")
    except Exception as exc:  # a malformed historical CSV remains inventory evidence
        return {"profile_status": "error", "profile_error": f"{type(exc).__name__}: {exc}"}

    columns = [str(column) for column in frame.columns]
    lower = {column: column.lower() for column in columns}
    epoch_columns = [column for column in columns if "epoch" in lower[column]]
    time_columns = [
        column
        for column in columns
        if any(token in lower[column] for token in ("time", "timestamp", "datetime"))
    ]
    condition_columns = [column for column in columns if "condition" in lower[column]]
    condition_id_columns = [
        column
        for column in columns
        if lower[column] in {"condition_id", "conditionid"}
    ]
    r_columns = [
        column
        for column in columns
        if re.search(r"(?:^r$|^r_|r_diff|r_setting|r_coeff)", lower[column])
        and not lower[column].startswith("rms")
    ]
    input_columns = [column for column in columns if "file" in lower[column]]
    generator_columns = [
        column for column in columns if lower[column] in {"generator_code", "source_code", "script"}
    ]
    epoch_ranges = {
        column: value
        for column in epoch_columns
        if (value := _numeric_range(frame[column])) is not None
    }
    time_ranges = {
        column: value
        for column in time_columns
        if (value := _time_range(frame[column])) is not None
    }
    stop_fields = [
        column
        for column in columns
        if lower[column]
        in {
            "start_time",
            "end_time",
            "bias_average_start_epoch",
            "bias_average_end_epoch",
            "bias_skip_epochs",
        }
    ]
    stop_interval = (
        _json({column: _unique_values(frame[column]) for column in stop_fields})
        if stop_fields
        else UNKNOWN
    )
    conditions = sorted(
        {
            str(value)
            for column in condition_columns
            for value in _unique_values(frame[column])
            if value is not None
        }
    )
    if not conditions:
        name_match = CONDITION_RE.search(path.name)
        if name_match:
            conditions = [name_match.group(1).lower()]

    try:
        text_prefix = path.read_text(encoding="utf-8", errors="replace")[:2_000_000]
        embedded = _extract_embedded_shas(text_prefix)
    except OSError as exc:
        errors.append(f"text metadata: {exc}")
        embedded = []

    return {
        "row_count": int(len(frame)),
        "column_count": int(len(columns)),
        "columns": _json(columns),
        "dtypes": _json({column: str(frame[column].dtype) for column in columns}),
        "epoch_columns": _json(epoch_columns),
        "epoch_ranges": _json(epoch_ranges),
        "time_columns": _json(time_columns),
        "time_ranges": _json(time_ranges),
        "sampling_periods": _json(
            _sampling_periods(frame, list(dict.fromkeys([*epoch_columns, *time_columns])), condition_columns)
        ),
        "conditions": _json(conditions) if conditions else UNKNOWN,
        "condition_ids": (
            _json({column: _unique_values(frame[column]) for column in condition_id_columns})
            if condition_id_columns
            else UNKNOWN
        ),
        "r_settings": (
            _json({column: _unique_values(frame[column]) for column in r_columns})
            if r_columns
            else UNKNOWN
        ),
        "coordinate_system": _coordinate_system(columns, path),
        "units": _json(_column_units(columns)) if _column_units(columns) else UNKNOWN,
        "enu_conversion_origin": _explicit_enu_origin(frame),
        "sign_definition": UNKNOWN,
        "stop_interval": stop_interval,
        "moving_interval": UNKNOWN,
        "input_files": (
            _json({column: _unique_values(frame[column]) for column in input_columns})
            if input_columns
            else UNKNOWN
        ),
        "generator_code": (
            _json({column: _unique_values(frame[column]) for column in generator_columns})
            if generator_columns
            else UNKNOWN
        ),
        "embedded_git_shas": _json(embedded) if embedded else UNKNOWN,
        "profile_status": "ok" if not errors else "partial",
        "profile_error": "; ".join(errors) if errors else UNKNOWN,
    }


def _mat_profile(path: Path) -> dict[str, Any]:
    try:
        with path.open("rb") as handle:
            header = handle.read(128)
    except OSError as exc:
        return {"profile_status": "error", "profile_error": f"{type(exc).__name__}: {exc}"}
    result: dict[str, Any] = {
        "profile_status": "ok",
        "profile_error": UNKNOWN,
        "mat_format": UNKNOWN,
        "mat_header_description": UNKNOWN,
        "mat_version": UNKNOWN,
        "mat_endian": UNKNOWN,
    }
    if header.startswith(b"\x89HDF\r\n\x1a\n"):
        result["mat_format"] = "MATLAB v7.3 / HDF5"
        result["mat_header_description"] = "HDF5 signature"
        return result
    if len(header) >= 128 and header[126:128] in {b"IM", b"MI"}:
        little = header[126:128] == b"IM"
        description = header[:116].rstrip(b"\x00 ").decode("ascii", "replace")
        version = int.from_bytes(header[124:126], "little" if little else "big")
        result.update(
            {
                "mat_format": "MATLAB Level 5",
                "mat_header_description": description or UNKNOWN,
                "mat_version": f"0x{version:04x}",
                "mat_endian": "little" if little else "big",
            }
        )
    else:
        result["mat_format"] = "MATLAB Level 4 or unrecognised header"
        result["profile_status"] = "partial"
        result["profile_error"] = "No Level-5/HDF5 header signature; variables intentionally not loaded"
    return result


def _log_profile(path: Path) -> dict[str, Any]:
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except OSError as exc:
        return {"profile_status": "error", "profile_error": f"{type(exc).__name__}: {exc}"}
    r_settings = sorted({(float(diag), float(off)) for diag, off in R_LOG_RE.findall(text)})
    conditions = sorted({match.group(1).lower() for match in CONDITION_RE.finditer(text)})
    ini_files = sorted(
        set(re.findall(r"INI\s+file:\s*([^\r\n]+)", text, flags=re.IGNORECASE))
    )
    script_names = sorted(
        set(re.findall(r"(?<![\w.-])([A-Za-z0-9_+.-]+\.m)(?![\w.-])", text))
    )
    return {
        "row_count": len(text.splitlines()),
        "conditions": _json(conditions) if conditions else UNKNOWN,
        "r_settings": (
            _json([{"diag": diag, "offdiag": off} for diag, off in r_settings])
            if r_settings
            else UNKNOWN
        ),
        "coordinate_system": "ENU (log text)" if "ENU" in text else UNKNOWN,
        "input_files": _json(ini_files) if ini_files else UNKNOWN,
        "generator_code": _json(script_names) if script_names else UNKNOWN,
        "embedded_git_shas": (
            _json(_extract_embedded_shas(text)) if _extract_embedded_shas(text) else UNKNOWN
        ),
        "profile_status": "ok",
        "profile_error": UNKNOWN,
    }


def _base_row(
    repo_root: Path,
    path: Path,
    scope: str,
    git_facts: Mapping[str, str],
    head_map: Mapping[str, str],
    stage_map: Mapping[str, str],
    last_touch: Mapping[str, tuple[str, str]],
) -> dict[str, Any]:
    relative = path.relative_to(repo_root).as_posix()
    stat = path.stat()
    sha256, worktree_blob = _hash_file(path, git_facts["object_format"])
    head_blob = head_map.get(relative, UNKNOWN)
    index_blob = stage_map.get(relative, UNKNOWN)
    commit, commit_time = last_touch.get(relative, (UNKNOWN, UNKNOWN))
    row = {column: UNKNOWN for column in INVENTORY_COLUMNS}
    row.update(
        {
            "scope": scope,
            "path": relative,
            "file_name": path.name,
            "file_type": _file_type(path),
            "extension": path.suffix.lower() or UNKNOWN,
            "size_bytes": int(stat.st_size),
            "modified_utc": datetime.fromtimestamp(stat.st_mtime, timezone.utc).isoformat(),
            "sha256_worktree_bytes": sha256,
            "tracked": bool(relative in stage_map or relative in head_map),
            "git_head_blob_sha": head_blob,
            "git_index_blob_sha": index_blob,
            "git_worktree_blob_sha": worktree_blob,
            "worktree_matches_head_blob": (
                worktree_blob == head_blob if head_blob != UNKNOWN else UNKNOWN
            ),
            "worktree_matches_index_blob": (
                worktree_blob == index_blob if index_blob != UNKNOWN else UNKNOWN
            ),
            "last_touch_commit_sha": commit,
            "last_touch_commit_time": commit_time,
            "profile_status": "not_applicable",
            "profile_error": UNKNOWN,
        }
    )
    if path.suffix.lower() == ".csv":
        row.update(_csv_profile(path))
    elif path.suffix.lower() == ".mat":
        row.update(_mat_profile(path))
        row["coordinate_system"] = _coordinate_system([], path)
    elif path.suffix.lower() == ".log":
        row.update(_log_profile(path))
    return row


def _finite_numeric(series: pd.Series) -> pd.Series:
    numeric = pd.to_numeric(series, errors="coerce")
    return numeric.where(numeric.map(lambda value: math.isfinite(value) if pd.notna(value) else False))


def _close(actual: float, expected: float, *, atol: float = 5e-9, rtol: float = 1e-8) -> bool:
    return math.isclose(actual, expected, abs_tol=atol, rel_tol=rtol)


def _summary_checks(r42_dir: Path) -> list[dict[str, Any]]:
    checks: list[dict[str, Any]] = []
    specifications = [
        (
            "20260525_1_R42Comparison_summary.csv",
            "20260525_1_R42Comparison_timeseries.csv",
            False,
        ),
        (
            "20260525_1_R42Comparison_origin_aligned_summary.csv",
            "20260525_1_R42Comparison_origin_aligned_timeseries.csv",
            True,
        ),
    ]
    method_prefix = {
        "KF_corrected": "KF_error",
        "KF_no_bias": "KF_nobias_error",
        "Single": "Single_error",
    }
    for summary_name, timeseries_name, origin_aligned in specifications:
        summary_path = r42_dir / summary_name
        timeseries_path = r42_dir / timeseries_name
        check: dict[str, Any] = {
            "summary": summary_name,
            "timeseries": timeseries_name,
            "status": "not_checked",
            "compared_values": 0,
            "mismatch_count": 0,
            "max_abs_difference": 0.0,
            "details": [],
        }
        if not summary_path.is_file() or not timeseries_path.is_file():
            check["details"] = ["required file missing"]
            checks.append(check)
            continue
        try:
            summary = pd.read_csv(summary_path, low_memory=False)
            timeseries = pd.read_csv(timeseries_path, low_memory=False)
            for _, summary_row in summary.iterrows():
                condition = str(summary_row["condition"])
                method = str(summary_row["method"])
                prefix = method_prefix.get(method)
                if prefix is None:
                    check["details"].append(f"unknown method: {method}")
                    continue
                group = timeseries[timeseries["condition"].astype(str) == condition]
                coordinate_suffix = "_origin_m" if origin_aligned else "_m"
                error_columns = {
                    axis: f"{prefix}_{axis}{coordinate_suffix}" for axis in ("E", "N", "U", "EN")
                }
                if any(column not in group.columns for column in error_columns.values()):
                    check["details"].append(f"missing error column for {condition}/{method}")
                    continue
                values = {axis: _finite_numeric(group[column]) for axis, column in error_columns.items()}
                common_valid = values["E"].notna() & values["N"].notna() & values["U"].notna()
                computed: dict[str, float] = {
                    "valid_epoch_count": float(common_valid.sum()),
                    "RMS_E_m": float(math.sqrt((values["E"].dropna() ** 2).mean())),
                    "RMS_N_m": float(math.sqrt((values["N"].dropna() ** 2).mean())),
                    "RMS_U_m": float(math.sqrt((values["U"].dropna() ** 2).mean())),
                    "RMS_EN_m": float(math.sqrt((values["EN"].dropna() ** 2).mean())),
                    "final_EN_error_m": float(values["EN"].dropna().iloc[-1]),
                }
                for satellite in ("C1", "C2", "L1", "L2"):
                    column = f"{satellite}_sat_count"
                    if column not in group.columns:
                        continue
                    series = _finite_numeric(group[column]).dropna()
                    computed[f"mean_{satellite}_sat_count"] = float(series.mean())
                    computed[f"min_{satellite}_sat_count"] = float(series.min())
                    computed[f"max_{satellite}_sat_count"] = float(series.max())
                for metric, actual in computed.items():
                    if metric not in summary.columns or pd.isna(summary_row[metric]):
                        continue
                    expected = float(summary_row[metric])
                    difference = abs(actual - expected)
                    check["compared_values"] += 1
                    check["max_abs_difference"] = max(check["max_abs_difference"], difference)
                    if not _close(actual, expected):
                        check["mismatch_count"] += 1
                        if len(check["details"]) < 20:
                            check["details"].append(
                                f"{condition}/{method}/{metric}: summary={expected:.17g}, "
                                f"recomputed={actual:.17g}, abs_diff={difference:.3g}"
                            )
            check["status"] = "pass" if check["mismatch_count"] == 0 else "fail"
        except Exception as exc:
            check["status"] = "error"
            check["details"].append(f"{type(exc).__name__}: {exc}")
        checks.append(check)
    return checks


def _bias_checks(r42_dir: Path) -> list[dict[str, Any]]:
    checks: list[dict[str, Any]] = []
    for summary_path in sorted(r42_dir.glob("20260525_1_R42Bias_*.csv")):
        if summary_path.name.endswith("_timeseries.csv"):
            continue
        timeseries_path = summary_path.with_name(f"{summary_path.stem}_timeseries.csv")
        item: dict[str, Any] = {
            "summary": summary_path.name,
            "timeseries": timeseries_path.name,
            "status": "not_checked",
            "compared_values": 0,
            "mismatch_count": 0,
            "max_abs_difference": 0.0,
            "details": [],
        }
        if not timeseries_path.is_file():
            item["details"] = ["bias timeseries missing"]
            checks.append(item)
            continue
        try:
            summary = pd.read_csv(summary_path, low_memory=False).iloc[0]
            timeseries = pd.read_csv(timeseries_path, low_memory=False)
            selected = timeseries[pd.to_numeric(timeseries["is_bias_average_epoch"], errors="coerce") == 1]
            for axis in ("E", "N", "U"):
                expected = float(summary[f"bias_{axis}_m_per_epoch"])
                actual = float(_finite_numeric(selected[f"bias_{axis}_m"]).dropna().mean())
                difference = abs(actual - expected)
                item["compared_values"] += 1
                item["max_abs_difference"] = max(item["max_abs_difference"], difference)
                if not _close(actual, expected):
                    item["mismatch_count"] += 1
                    item["details"].append(
                        f"{axis}: summary={expected:.17g}, mean(timeseries)={actual:.17g}, "
                        f"abs_diff={difference:.3g}"
                    )
            expected_count = int(summary["bias_average_epoch_count"])
            actual_count = int(len(selected))
            item["compared_values"] += 1
            if expected_count != actual_count:
                item["mismatch_count"] += 1
                item["details"].append(
                    f"average count: summary={expected_count}, timeseries={actual_count}"
                )
            item["status"] = "pass" if item["mismatch_count"] == 0 else "fail"
        except Exception as exc:
            item["status"] = "error"
            item["details"].append(f"{type(exc).__name__}: {exc}")
        checks.append(item)
    return checks


def _markdown_table(headers: Sequence[str], rows: Iterable[Sequence[Any]]) -> list[str]:
    lines = [
        "| " + " | ".join(headers) + " |",
        "| " + " | ".join("---" for _ in headers) + " |",
    ]
    for row in rows:
        values = [str(value).replace("|", "\\|").replace("\n", " ") for value in row]
        lines.append("| " + " | ".join(values) + " |")
    return lines


def _json_or_empty(value: Any) -> Any:
    if not isinstance(value, str) or value == UNKNOWN:
        return None
    try:
        return json.loads(value)
    except json.JSONDecodeError:
        return None


def _render_report(
    repo_root: Path,
    rows: list[dict[str, Any]],
    pairs: list[dict[str, Any]],
    missing_pairs: list[dict[str, str]],
    git_facts: Mapping[str, str],
    summary_checks: list[dict[str, Any]],
    bias_checks: list[dict[str, Any]],
) -> str:
    by_path = {row["path"]: row for row in rows}
    scope_counts = Counter(str(row["scope"]) for row in rows)
    r42_rows = [row for row in rows if row["scope"] == "r42"]
    tracked_rows = [row for row in rows if row["tracked"] is True]
    worktree_mismatches = [
        row for row in tracked_rows if row["worktree_matches_index_blob"] is False
    ]
    last_commits = Counter(
        str(row["last_touch_commit_sha"])
        for row in tracked_rows
        if row["last_touch_commit_sha"] != UNKNOWN
    )
    embedded_shas = sorted(
        {
            sha
            for row in rows
            for sha in (_json_or_empty(row["embedded_git_shas"]) or [])
        }
    )
    mat_headers = Counter(
        str(row["mat_header_description"])
        for row in rows
        if row["file_type"] == "MATLAB MAT" and row["mat_header_description"] != UNKNOWN
    )
    r42_mat_created = Counter()
    for row in r42_rows:
        header = str(row["mat_header_description"])
        match = re.search(r"Created on:\s*(.+)$", header)
        if match:
            r42_mat_created[match.group(1)] += 1
    mtime_seconds = Counter(str(row["modified_utc"])[:19] for row in r42_rows)

    pair_results: list[dict[str, Any]] = []
    for pair in pairs:
        r42_path = pair["r42"].relative_to(repo_root).as_posix()
        generic_path = pair["generic"].relative_to(repo_root).as_posix()
        r42_row = by_path[r42_path]
        generic_row = by_path[generic_path]
        pair_results.append(
            {
                "r42": r42_path,
                "generic": generic_path,
                "rule": pair["rule"],
                "match": r42_row["sha256_worktree_bytes"]
                == generic_row["sha256_worktree_bytes"],
                "r42_sha": r42_row["sha256_worktree_bytes"],
                "generic_sha": generic_row["sha256_worktree_bytes"],
            }
        )
    mismatched_pairs = [pair for pair in pair_results if not pair["match"]]
    matched_pairs = [pair for pair in pair_results if pair["match"]]

    explicit_origins = [
        row for row in r42_rows if row["enu_conversion_origin"] != UNKNOWN
    ]
    standalone_relative = [
        row
        for row in rows
        if "relative" in row["file_name"].lower()
        and "comparison" not in row["file_name"].lower()
    ]
    log_rows = [row for row in rows if row["file_type"] == "text log"]
    log_alignment: list[tuple[str, int, str]] = []
    external_output_paths: set[str] = set()
    for row in log_rows:
        path = repo_root / Path(row["path"])
        text = path.read_text(encoding="utf-8", errors="replace")
        for line_number, line in enumerate(text.splitlines(), start=1):
            if ALIGNMENT_RE.search(line):
                log_alignment.append((row["path"], line_number, line.strip()))
            if "saved:" in line.lower():
                match = re.search(r"saved:\s*(.+)$", line, flags=re.IGNORECASE)
                if match:
                    external_output_paths.add(match.group(1).strip())

    r_settings: set[str] = set()
    conditions: set[str] = set()
    epoch_evidence: list[tuple[str, str]] = []
    column_definitions: Counter[str] = Counter()
    for row in r42_rows:
        parsed_r = _json_or_empty(row["r_settings"])
        if parsed_r:
            r_settings.add(_json(parsed_r))
        parsed_conditions = _json_or_empty(row["conditions"])
        if isinstance(parsed_conditions, list):
            conditions.update(str(value) for value in parsed_conditions)
        parsed_epoch = _json_or_empty(row["epoch_ranges"])
        if parsed_epoch:
            epoch_evidence.append((row["path"], _json(parsed_epoch)))
        if row["columns"] != UNKNOWN:
            column_definitions[str(row["columns"])] += 1

    lines: list[str] = [
        "# R42 読み取り専用ファイル棚卸し：不整合・来歴レポート",
        "",
        f"- 棚卸し生成日時 (UTC): `{datetime.now(timezone.utc).isoformat()}`",
        f"- リポジトリ: `{repo_root.as_posix()}`",
        f"- 実行時 HEAD: `{git_facts['head']}`",
        f"- 実行時 branch: `{git_facts['branch']}`",
        f"- Git object format: `{git_facts['object_format']}`",
        "- 入力ファイルへの書き込み: なし（全入力は read-only open）",
        "",
        "## 棚卸し範囲",
        "",
    ]
    lines.extend(_markdown_table(["scope", "files"], sorted(scope_counts.items())))
    lines.extend(
        [
            "",
            f"R42 ディレクトリ内は `{len(r42_rows)}` ファイル。generic 側は、R42 名から機械的に対応付けられる現行名・旧 `_` 名、受信機/RINEX 入力、実行ログだけを含めた。",
            "",
            "## 主要所見",
            "",
            "### 1. Git SHA と作業ツリー bytes",
            "",
            f"tracked 対象 `{len(tracked_rows)}` 件のうち、index blob と作業ツリー blob が異なるものは `{len(worktree_mismatches)}` 件。",
            f"最終 touch commit は `{len(last_commits)}` 種類、ファイル本文に明記された Git/commit/SHA は `{len(embedded_shas)}` 種類。",
            "",
        ]
    )
    if last_commits:
        lines.extend(
            _markdown_table(
                ["last_touch_commit", "files"],
                ((commit, count) for commit, count in last_commits.most_common()),
            )
        )
        lines.append("")
    if embedded_shas:
        lines.append("本文中 SHA: " + ", ".join(f"`{sha}`" for sha in embedded_shas))
        lines.append("")
    lines.extend(
        [
            "`last_touch_commit_sha` は Git 履歴が示す最終更新コミットであり、生成に使ったコードの SHA ではない。生成 manifest がないため、生成時 SHA を推定値で埋めていない。",
            "",
            "### 2. mtime では説明できない MAT 生成世代",
            "",
            f"R42 のファイル mtime（秒単位）は `{len(mtime_seconds)}` 種類だが、R42 MAT ヘッダーの `Created on` は `{len(r42_mat_created)}` 種類。MAT ヘッダーは先頭 128 bytes のみから取得した。",
            "",
        ]
    )
    if r42_mat_created:
        lines.extend(
            _markdown_table(
                ["R42 MAT Created on", "files"], r42_mat_created.most_common()
            )
        )
        lines.append("")
    lines.extend(
        [
            f"全対象 MAT の distinct header description は `{len(mat_headers)}` 種類。checkout/copy で一律化され得る mtime と、MAT 内部の生成日時が一致しないため、mtime 単独では生成順序を説明できない。",
            "",
            "### 3. R42 と generic analog の byte-level 差分",
            "",
            f"存在する対応付け `{len(pair_results)}` 組のうち SHA-256 一致 `{len(matched_pairs)}`、不一致 `{len(mismatched_pairs)}`。不一致は内容差の証拠だが、それ自体を数値的な誤りとは判定しない。",
            "",
        ]
    )
    if mismatched_pairs:
        lines.extend(
            _markdown_table(
                ["R42", "generic", "mapping", "R42 SHA-256", "generic SHA-256"],
                (
                    (
                        pair["r42"],
                        pair["generic"],
                        pair["rule"],
                        pair["r42_sha"][:16],
                        pair["generic_sha"][:16],
                    )
                    for pair in mismatched_pairs
                ),
            )
        )
        lines.append("")
    lines.extend(
        [
            f"機械的な候補名が存在しない対応は `{len(missing_pairs)}` 件。",
            "",
        ]
    )
    if missing_pairs:
        lines.extend(
            _markdown_table(
                ["R42", "missing generic candidate", "mapping"],
                ((item["r42"], item["candidate"], item["rule"]) for item in missing_pairs),
            )
        )
        lines.append("")

    lines.extend(
        [
            "### 4. Relative と epoch 対応",
            "",
            f"棚卸し範囲内の standalone Relative ファイルは `{len(standalone_relative)}` 件。Comparison CSV 内の `relative_*` 列は存在するが、元 Relative の独立ファイル／hash／manifest は確認できない。",
            f"ログに記録された『共通 epoch がなく row-order alignment を使用』という行は `{len(log_alignment)}` 件。これは `epoch` と `relative_epoch` が同一番号で同期していないことの直接的証拠である。",
            "",
        ]
    )
    if log_alignment:
        lines.extend(
            _markdown_table(
                ["log", "line", "evidence"],
                log_alignment,
            )
        )
        lines.append("")

    lines.extend(
        [
            "### 5. ECEF→ENU 原点・座標・単位",
            "",
            f"R42 CSV の明示的な数値 ENU 変換原点フィールドは `{len(explicit_origins)}` 件。`*_origin_m` は初期値を差し引いた系列名の証拠であって、ECEF→ENU の緯度・経度・高さまたは XYZ 原点を特定する metadata ではない。したがって原点は `不明` とした。",
            "列名から ENU/XYZ と単位 suffix は記録したが、E/N/U の正方向、XYZ の測地系、変換式は metadata がないため `不明` とした。",
            "",
            "### 6. 条件、R 設定、列定義、epoch 範囲",
            "",
            "R42 CSV から実測した condition 値: "
            + (", ".join(f"`{value}`" for value in sorted(conditions)) if conditions else UNKNOWN),
            f"distinct R setting 表現は `{len(r_settings)}`、distinct CSV 列定義は `{len(column_definitions)}`。異なる artifact 種別に由来する列差を自動的に異常とはしない。各定義は CSV 棚卸しの `columns` / `r_settings` に完全収録した。",
            f"epoch 列を持つ R42 CSV は `{len(epoch_evidence)}` 件。",
            "",
        ]
    )
    if epoch_evidence:
        lines.extend(_markdown_table(["file", "epoch ranges"], epoch_evidence))
        lines.append("")

    lines.extend(
        [
            "### 7. summary と元時系列の再計算照合",
            "",
        ]
    )
    lines.extend(
        _markdown_table(
            ["summary", "timeseries", "status", "values", "mismatches", "max abs diff"],
            (
                (
                    check["summary"],
                    check["timeseries"],
                    check["status"],
                    check["compared_values"],
                    check["mismatch_count"],
                    f"{check['max_abs_difference']:.6g}",
                )
                for check in summary_checks
            ),
        )
    )
    lines.extend(["", "Bias summary と停止時 timeseries の平均照合:", ""])
    lines.extend(
        _markdown_table(
            ["summary", "timeseries", "status", "values", "mismatches", "max abs diff"],
            (
                (
                    check["summary"],
                    check["timeseries"],
                    check["status"],
                    check["compared_values"],
                    check["mismatch_count"],
                    f"{check['max_abs_difference']:.6g}",
                )
                for check in bias_checks
            ),
        )
    )
    detail_lines = [
        detail
        for check in [*summary_checks, *bias_checks]
        for detail in check.get("details", [])
    ]
    if detail_lines:
        lines.extend(["", "照合 detail:", ""])
        lines.extend(f"- {detail}" for detail in detail_lines)

    lines.extend(
        [
            "",
            "### 8. ログと外部生成場所",
            "",
            f"対象ログは `{len(log_rows)}` 件。ログの `saved:` 行には `{len(external_output_paths)}` 種類の出力先文字列があり、現リポジトリ外の絶対パスを含む。CSV/MAT の生成時 manifest や入力 SHA と結び付かないため、ログと成果物の同一実行由来性は確定できない。",
            "",
            "## 判定",
            "",
            "- Git 作業ツリー bytes と tracked blob の一致可否は機械的に判定済み。",
            "- generic analog の SHA-256 差、MAT header generation time、epoch/Relative row-order alignment は測定済み。",
            "- 生の Relative、数値 ENU 変換原点、生成時 Git SHA、入力 hash manifest が欠けるため、既存 R42 一式を同一来歴・同一設定の完全再現物とは認定できない。",
            "- summary 再計算と bias 平均照合の結果は上表の通り。fail/error があれば後続統計処理の前に解消が必要。",
            "",
            "## 調査限界",
            "",
            "- MAT は 128-byte header のみ。変数、shape、値は読み込んでいない。",
            "- FIG/PNG/SBF/RINEX は byte hash と基礎 metadata のみで、意味内容は検証していない。",
            "- `last_touch_commit_sha` は生成時 SHA の代用ではない。",
            "- SHA 不一致は差分の存在を示すだけで、R42 と generic のどちらが正しいかは示さない。",
            "",
        ]
    )
    return "\n".join(lines)


def build_inventory(repo_root: Path, output_dir: Path) -> dict[str, Any]:
    """Build the read-only R42 inventory below a new output directory.

    ``output_dir`` itself may already exist so a larger orchestrator can create one
    run root.  ``output_dir/inventory`` must not exist; existing results are never
    overwritten.
    """

    repo_root = Path(repo_root).expanduser().resolve(strict=True)
    output_dir = Path(output_dir).expanduser().resolve(strict=False)
    r42_dir = repo_root / R42_RELATIVE
    generic_dir = repo_root / GENERIC_RELATIVE
    if not r42_dir.is_dir():
        raise FileNotFoundError(f"R42 source directory not found: {r42_dir}")
    if not generic_dir.is_dir():
        raise FileNotFoundError(f"generic source directory not found: {generic_dir}")
    if output_dir == repo_root or _is_within(output_dir, r42_dir) or _is_within(output_dir, generic_dir):
        raise ValueError("output_dir must not be the repository root or lie inside a source data directory")
    inventory_dir = output_dir / "inventory"
    if inventory_dir.exists():
        raise FileExistsError(f"refusing to overwrite existing inventory directory: {inventory_dir}")

    files, pairs, missing_pairs = _discover_files(repo_root, r42_dir, generic_dir)
    git_facts = _git_facts(repo_root)
    head_map = _parse_head_map(repo_root)
    stage_map = _parse_stage_map(repo_root)
    wanted_paths = {path.relative_to(repo_root).as_posix() for path in files}
    last_touch = _last_touch_map(repo_root, wanted_paths)
    rows = [
        _base_row(repo_root, path, scope, git_facts, head_map, stage_map, last_touch)
        for path, scope in sorted(files.items(), key=lambda item: item[0].as_posix().lower())
    ]
    by_path = {row["path"]: row for row in rows}
    r42_counterparts: dict[str, list[dict[str, Any]]] = defaultdict(list)
    generic_analogs: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for pair in pairs:
        r42_relative = pair["r42"].relative_to(repo_root).as_posix()
        generic_relative = pair["generic"].relative_to(repo_root).as_posix()
        r42_hash = by_path[r42_relative]["sha256_worktree_bytes"]
        generic_hash = by_path[generic_relative]["sha256_worktree_bytes"]
        item = {
            "path": generic_relative,
            "rule": pair["rule"],
            "sha256": generic_hash,
            "matches": r42_hash == generic_hash,
        }
        r42_counterparts[r42_relative].append(item)
        generic_analogs[generic_relative].append(
            {
                "path": r42_relative,
                "rule": pair["rule"],
                "sha256": r42_hash,
                "matches": r42_hash == generic_hash,
            }
        )
    for row in rows:
        analogs = r42_counterparts.get(row["path"], generic_analogs.get(row["path"], []))
        if analogs:
            row["counterpart_paths"] = _json([item["path"] for item in analogs])
            row["counterpart_sha256"] = _json(
                {item["path"]: item["sha256"] for item in analogs}
            )
            row["counterpart_hash_matches"] = _json(
                {item["path"]: item["matches"] for item in analogs}
            )

    summary_checks = _summary_checks(r42_dir)
    bias_checks = _bias_checks(r42_dir)
    report = _render_report(
        repo_root,
        rows,
        pairs,
        missing_pairs,
        git_facts,
        summary_checks,
        bias_checks,
    )

    # Create outputs only after every input has been inspected.  There is no code
    # path that writes to r42_dir or generic_dir.
    inventory_dir.mkdir(parents=True, exist_ok=False)
    csv_path = inventory_dir / "r42_file_inventory.csv"
    report_path = inventory_dir / "r42_inconsistencies.md"
    pd.DataFrame(rows, columns=INVENTORY_COLUMNS).to_csv(
        csv_path,
        index=False,
        encoding="utf-8-sig",
        lineterminator="\n",
    )
    report_path.write_text(report, encoding="utf-8", newline="\n")

    return {
        "inventory_csv": str(csv_path),
        "inconsistencies_markdown": str(report_path),
        "file_count": len(rows),
        "scope_counts": dict(sorted(Counter(row["scope"] for row in rows).items())),
        "counterpart_pair_count": len(pairs),
        "missing_counterpart_candidate_count": len(missing_pairs),
        "summary_checks": summary_checks,
        "bias_checks": bias_checks,
        "git_head": git_facts["head"],
        "git_branch": git_facts["branch"],
    }


def _default_repo_root() -> Path:
    # inventory.py -> python -> stop_bias_moving_kf -> Analysis -> repository
    return Path(__file__).resolve().parents[3]


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--repo-root",
        type=Path,
        default=_default_repo_root(),
        help="Experiment repository root (default: inferred from this script)",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        required=True,
        help="New run output root; inventory/ must not already exist",
    )
    args = parser.parse_args(argv)
    result = build_inventory(args.repo_root, args.output_dir)
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

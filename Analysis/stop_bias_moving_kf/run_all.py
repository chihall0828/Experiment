#!/usr/bin/env python3
"""Single Python entry point for the R42 fail-closed reproducibility audit."""

from __future__ import annotations

import argparse
import sys
from pathlib import Path


HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE / "python"))

from pipeline import audit, finalize  # noqa: E402


def parser() -> argparse.ArgumentParser:
    result = argparse.ArgumentParser(description=__doc__)
    result.add_argument(
        "--config",
        type=Path,
        default=HERE / "config" / "r42_rebuild_config.json",
        help="Rebuild/audit configuration JSON.",
    )
    result.add_argument(
        "--output-root",
        type=Path,
        help="Optional new output path. It must not already exist.",
    )
    result.add_argument(
        "--matlab-version",
        default="",
        help="Verified MATLAB version to record in the manifest.",
    )
    result.add_argument(
        "--matlab-license",
        default="",
        help="Verified MATLAB license status to record in the manifest.",
    )
    result.add_argument(
        "--finalize",
        type=Path,
        metavar="RUN_DIR",
        help="Merge an optional MATLAB validator table and refresh output hashes.",
    )
    result.add_argument(
        "--matlab-command",
        default="",
        help="Exact MATLAB validation command to record when finalizing a run.",
    )
    return result


def main(argv: list[str] | None = None) -> int:
    args = parser().parse_args(argv)
    if args.finalize:
        finalize(
            args.finalize,
            REPO_ROOT,
            args.matlab_command,
            [sys.executable, str(Path(__file__).resolve()), *(argv if argv is not None else sys.argv[1:])],
        )
        print(args.finalize.resolve())
        return 0
    output = audit(
        REPO_ROOT,
        args.config,
        args.output_root,
        args.matlab_version,
        args.matlab_license,
        [sys.executable, str(Path(__file__).resolve()), *(argv if argv is not None else sys.argv[1:])],
    )
    print(output)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

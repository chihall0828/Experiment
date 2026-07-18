from __future__ import annotations

import csv
import json
import sys
import tempfile
import unittest
from pathlib import Path


HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent
REPO_ROOT = PROJECT.parents[1]
sys.path.insert(0, str(PROJECT / "python"))

from pipeline import blocking_failures, validate_historical_r42, write_withheld_tables  # noqa: E402


class HistoricalIntegrityGateTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.config = json.loads(
            (PROJECT / "config" / "r42_rebuild_config.json").read_text(encoding="utf-8")
        )
        cls.checks, _ = validate_historical_r42(REPO_ROOT, cls.config)

    def test_all_conditions_are_blocked_by_provenance(self) -> None:
        for condition in self.config["conditions"]:
            failures = blocking_failures(self.checks, condition["name"])
            self.assertIn("canonical_relative_input_exists", failures)
            self.assertIn("common_enu_origin_known_and_frozen", failures)
            self.assertIn("relative_kf_exact_epoch_time_sync", failures)

    def test_local_numeric_checks_do_not_unlock_gate(self) -> None:
        local_checks = [
            row
            for row in self.checks
            if row["check_id"].startswith("comparison_summary_recomputed_")
            or row["check_id"].startswith("bias_summary_recomputed_")
        ]
        self.assertEqual(105, len(local_checks))
        self.assertTrue(all(row["status"] == "PASS" for row in local_checks))
        self.assertTrue(any(row["status"] == "FAIL" for row in self.checks))

    def test_withheld_tables_are_schema_bearing_and_non_numeric(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            write_withheld_tables(root, self.config, self.checks)
            with (root / "tables" / "hypothesis_tests_and_ci.csv").open(
                encoding="utf-8", newline=""
            ) as handle:
                rows = list(csv.DictReader(handle))
            self.assertEqual(21, len(rows))
            self.assertTrue(all(row["analysis_status"] == "SKIPPED" for row in rows))
            self.assertTrue(all(row["bootstrap_repetitions"] == "0" for row in rows))
            self.assertTrue(all(row["mean_difference_m"] == "" for row in rows))


if __name__ == "__main__":
    unittest.main()

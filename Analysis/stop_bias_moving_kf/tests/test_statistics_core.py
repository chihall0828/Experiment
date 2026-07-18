"""Synthetic, deterministic tests for :mod:`statistics_core`."""

from __future__ import annotations

import sys
import unittest
from inspect import Parameter, signature
from pathlib import Path

import numpy as np
import pandas as pd


REPOSITORY_ROOT = Path(__file__).resolve().parents[3]
if str(REPOSITORY_ROOT) not in sys.path:
    sys.path.insert(0, str(REPOSITORY_ROOT))

from Analysis.stop_bias_moving_kf.python.statistics_core import (  # noqa: E402
    effective_sample_size,
    effective_sample_size_initial_positive_sequence,
    enu_direction_cosine,
    equivalence_decision,
    equivalence_decisions,
    holm_adjust,
    lag1_autocorrelation,
    moving_block_bootstrap_paired,
    paired_block_sign_permutation_test,
    percentile_interval,
    sample_statistics,
)


class SampleStatisticsTests(unittest.TestCase):
    def test_ddof_one_acf_and_effective_sample_size(self) -> None:
        values = np.array([1.0, 2.0, 3.0, 4.0])

        result = sample_statistics(values)

        self.assertEqual(result["n"], 4)
        self.assertAlmostEqual(result["mean"], 2.5)
        self.assertAlmostEqual(result["variance"], 5.0 / 3.0)
        self.assertAlmostEqual(result["std"], np.sqrt(5.0 / 3.0))
        self.assertAlmostEqual(result["lag1_acf"], 0.25)
        self.assertAlmostEqual(result["effective_sample_size"], 2.4)
        self.assertAlmostEqual(lag1_autocorrelation(values), 0.25)
        self.assertAlmostEqual(effective_sample_size(values), 2.4)
        self.assertAlmostEqual(
            effective_sample_size_initial_positive_sequence(values), 8.0 / 3.0
        )
        self.assertAlmostEqual(
            effective_sample_size(values, method="initial_positive_sequence"),
            8.0 / 3.0,
        )
        ips_statistics = sample_statistics(
            values,
            effective_sample_size_method="initial_positive_sequence",
        )
        self.assertAlmostEqual(ips_statistics["effective_sample_size"], 8.0 / 3.0)

    def test_nan_omission_is_explicit(self) -> None:
        values = np.array([1.0, np.nan, 3.0])
        with self.assertRaises(ValueError):
            sample_statistics(values)

        result = sample_statistics(values, nan_policy="omit")

        self.assertEqual(result["n"], 2)
        self.assertAlmostEqual(result["variance"], 2.0)

    def test_constant_series_has_undefined_acf_and_ess(self) -> None:
        result = sample_statistics(np.ones(5))

        self.assertTrue(np.isnan(result["lag1_acf"]))
        self.assertTrue(np.isnan(result["effective_sample_size"]))


class ConfidenceIntervalTests(unittest.TestCase):
    def test_quantile_method_is_observable(self) -> None:
        values = np.array([0.0, 1.0, 2.0, 3.0])

        linear = percentile_interval(values, confidence_level=0.5, method="linear")
        nearest = percentile_interval(values, confidence_level=0.5, method="nearest")

        np.testing.assert_allclose(linear, (0.75, 2.25))
        np.testing.assert_allclose(nearest, (1.0, 2.0))


class BlockResamplingTests(unittest.TestCase):
    def test_resampling_defaults_and_required_seeds_are_part_of_the_api(self) -> None:
        bootstrap_parameters = signature(moving_block_bootstrap_paired).parameters
        permutation_parameters = signature(
            paired_block_sign_permutation_test
        ).parameters

        self.assertEqual(bootstrap_parameters["n_resamples"].default, 10_000)
        self.assertEqual(permutation_parameters["n_permutations"].default, 4_999)
        self.assertIs(bootstrap_parameters["seed"].default, Parameter.empty)
        self.assertIs(permutation_parameters["seed"].default, Parameter.empty)

    def test_paired_bootstrap_preserves_constant_shift_and_scale(self) -> None:
        second = np.arange(1.0, 9.0)
        first = second + 2.0

        result = moving_block_bootstrap_paired(
            first,
            second,
            block_length=2,
            seed=20260525,
            n_resamples=200,
            confidence_level=0.95,
            quantile_method="linear",
        )

        self.assertEqual(result["seed"], 20260525)
        self.assertEqual(result["n_resamples"], 200)
        self.assertEqual(result["quantile_method"], "linear")
        np.testing.assert_allclose(result["mean_difference_ci"], (2.0, 2.0))
        np.testing.assert_allclose(result["variance_ratio_ci"], (1.0, 1.0))
        np.testing.assert_allclose(result["std_ratio_ci"], (1.0, 1.0))
        distribution = result["bootstrap_distribution"]
        self.assertIsInstance(distribution, pd.DataFrame)
        np.testing.assert_allclose(distribution["mean_difference"], 2.0)
        np.testing.assert_allclose(distribution["variance_ratio"], 1.0)

    def test_bootstrap_is_reproducible_for_an_explicit_seed(self) -> None:
        first = np.array([0.0, 1.0, 1.5, 3.0, 2.0, 5.0, 4.0, 7.0])
        second = np.array([0.2, 0.8, 1.7, 2.5, 2.1, 4.2, 4.4, 6.2])
        arguments = dict(block_length=3, seed=17, n_resamples=64)

        first_result = moving_block_bootstrap_paired(first, second, **arguments)
        second_result = moving_block_bootstrap_paired(first, second, **arguments)

        pd.testing.assert_frame_equal(
            first_result["bootstrap_distribution"],
            second_result["bootstrap_distribution"],
        )
        self.assertEqual(
            first_result["confidence_interval"], second_result["confidence_interval"]
        )

    def test_pairwise_nan_omission_and_length_validation(self) -> None:
        first = np.array([1.0, np.nan, 3.0, 4.0])
        second = np.array([0.0, 2.0, 2.0, 2.5])
        result = moving_block_bootstrap_paired(
            first,
            second,
            block_length=2,
            seed=1,
            n_resamples=16,
            nan_policy="omit",
        )
        self.assertEqual(result["n_observations"], 3)

        with self.assertRaises(ValueError):
            moving_block_bootstrap_paired(
                [1.0, 2.0], [1.0], block_length=1, seed=1, n_resamples=8
            )

    def test_block_sign_permutation_is_reproducible_and_corrected(self) -> None:
        first = np.ones(16)
        second = np.zeros(16)
        arguments = dict(block_length=1, seed=73, n_permutations=999)

        result = paired_block_sign_permutation_test(first, second, **arguments)
        repeated = paired_block_sign_permutation_test(first, second, **arguments)

        np.testing.assert_array_equal(
            result["permutation_distribution"], repeated["permutation_distribution"]
        )
        self.assertAlmostEqual(
            result["p_value"], (result["extreme_count"] + 1.0) / 1000.0
        )
        self.assertLess(result["p_value"], 0.05)

    def test_zero_paired_differences_give_unit_permutation_p_value(self) -> None:
        values = np.arange(8.0)

        result = paired_block_sign_permutation_test(
            values,
            values,
            block_length=2,
            seed=4,
            n_permutations=99,
        )

        self.assertEqual(result["observed_statistic"], 0.0)
        self.assertEqual(result["p_value"], 1.0)


class MultiplicityAndEquivalenceTests(unittest.TestCase):
    def test_holm_adjustment_preserves_original_order(self) -> None:
        p_values = np.array([0.01, 0.04, 0.03, 0.20])

        adjusted = holm_adjust(p_values)

        np.testing.assert_allclose(adjusted, [0.04, 0.09, 0.09, 0.20])

    def test_enu_direction_cosines(self) -> None:
        np.testing.assert_allclose(enu_direction_cosine([3.0, 4.0, 0.0]), [0.6, 0.8, 0.0])
        with self.assertRaises(ValueError):
            enu_direction_cosine([0.0, 0.0, 0.0])

    def test_equivalence_sensitivity_grid(self) -> None:
        decisions = equivalence_decisions(
            (-0.08, 0.06),
            (0.92, 1.06),
            mean_margins=[0.05, 0.10],
            ratio_margins=[(0.90, 1.10), (0.95, 1.05)],
        )

        self.assertEqual(len(decisions), 4)
        np.testing.assert_array_equal(
            decisions["mean_equivalent"], [False, False, True, True]
        )
        np.testing.assert_array_equal(
            decisions["ratio_equivalent"], [True, False, True, False]
        )
        np.testing.assert_array_equal(
            decisions["jointly_equivalent"], [False, False, True, False]
        )

    def test_equivalence_boundaries_are_inclusive(self) -> None:
        decision = equivalence_decision(
            (-0.1, 0.1),
            (0.9, 1.1),
            mean_margin=0.1,
            ratio_margin=(0.9, 1.1),
        )

        self.assertTrue(decision["mean_equivalent"])
        self.assertTrue(decision["ratio_equivalent"])
        self.assertTrue(decision["jointly_equivalent"])


if __name__ == "__main__":
    unittest.main()

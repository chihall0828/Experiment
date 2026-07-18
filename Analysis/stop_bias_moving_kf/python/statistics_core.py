"""Deterministic statistical primitives for stop-versus-moving comparisons.

The functions in this module deliberately avoid SciPy and keep every choice that
affects reproducibility (block length, random seed, and quantile method) visible
in the public API.  Paired comparisons use ``first - second`` throughout.
"""

from __future__ import annotations

from collections.abc import Sequence
from typing import Literal

import numpy as np
import pandas as pd


NanPolicy = Literal["raise", "omit"]
Alternative = Literal["two-sided", "greater", "less"]
EffectiveSampleSizeMethod = Literal["lag1_ar1", "initial_positive_sequence"]


def _validate_nan_policy(nan_policy: str) -> NanPolicy:
    if nan_policy not in {"raise", "omit"}:
        raise ValueError("nan_policy must be 'raise' or 'omit'")
    return nan_policy  # type: ignore[return-value]


def _as_1d_float(
    values: Sequence[float] | np.ndarray | pd.Series,
    *,
    name: str,
    nan_policy: NanPolicy,
) -> np.ndarray:
    """Validate a one-dimensional numeric sample and apply its NaN policy."""

    _validate_nan_policy(nan_policy)
    try:
        array = np.asarray(values, dtype=float)
    except (TypeError, ValueError) as exc:
        raise ValueError(f"{name} must contain numeric values") from exc
    if array.ndim != 1:
        raise ValueError(f"{name} must be one-dimensional")
    if array.size == 0:
        raise ValueError(f"{name} must not be empty")

    nan_mask = np.isnan(array)
    if nan_policy == "raise" and nan_mask.any():
        raise ValueError(f"{name} contains NaN values")
    if nan_policy == "omit":
        array = array[~nan_mask]
        if array.size == 0:
            raise ValueError(f"{name} has no observations after omitting NaNs")
    if not np.isfinite(array).all():
        raise ValueError(f"{name} contains infinite values")
    return array


def _as_paired_1d_float(
    first: Sequence[float] | np.ndarray | pd.Series,
    second: Sequence[float] | np.ndarray | pd.Series,
    *,
    nan_policy: NanPolicy,
) -> tuple[np.ndarray, np.ndarray]:
    """Validate paired one-dimensional samples, omitting NaNs pairwise."""

    _validate_nan_policy(nan_policy)
    try:
        first_array = np.asarray(first, dtype=float)
        second_array = np.asarray(second, dtype=float)
    except (TypeError, ValueError) as exc:
        raise ValueError("paired samples must contain numeric values") from exc
    if first_array.ndim != 1 or second_array.ndim != 1:
        raise ValueError("paired samples must be one-dimensional")
    if first_array.size == 0:
        raise ValueError("paired samples must not be empty")
    if first_array.size != second_array.size:
        raise ValueError("paired samples must have the same length")

    nan_mask = np.isnan(first_array) | np.isnan(second_array)
    if nan_policy == "raise" and nan_mask.any():
        raise ValueError("paired samples contain NaN values")
    if nan_policy == "omit":
        first_array = first_array[~nan_mask]
        second_array = second_array[~nan_mask]
        if first_array.size == 0:
            raise ValueError("paired samples have no complete observations")
    if not np.isfinite(first_array).all() or not np.isfinite(second_array).all():
        raise ValueError("paired samples contain infinite values")
    return first_array, second_array


def _validate_seed(seed: int) -> int:
    """Return a non-negative integer seed without accepting lossy coercions."""

    if isinstance(seed, (bool, np.bool_)) or not isinstance(seed, (int, np.integer)):
        raise TypeError("seed must be an explicit non-negative integer")
    seed_value = int(seed)
    if seed_value < 0:
        raise ValueError("seed must be non-negative")
    return seed_value


def _validate_positive_integer(value: int, *, name: str) -> int:
    if isinstance(value, (bool, np.bool_)) or not isinstance(value, (int, np.integer)):
        raise TypeError(f"{name} must be an integer")
    integer = int(value)
    if integer <= 0:
        raise ValueError(f"{name} must be positive")
    return integer


def _lag1_acf(array: np.ndarray) -> float:
    """Compute lag-one ACF using the full-series mean and variance denominator."""

    if array.size < 2:
        return float("nan")
    centered = array - np.mean(array)
    denominator = float(np.dot(centered, centered))
    if denominator == 0.0:
        return float("nan")
    numerator = float(np.dot(centered[:-1], centered[1:]))
    return float(np.clip(numerator / denominator, -1.0, 1.0))


def lag1_autocorrelation(
    values: Sequence[float] | np.ndarray | pd.Series,
    *,
    nan_policy: NanPolicy = "raise",
) -> float:
    """Return the conventional sample lag-one autocorrelation.

    The global sample mean is removed, and the numerator at lag one is divided
    by the lag-zero sum of squares.  A constant or one-point series has an
    undefined autocorrelation and returns ``nan``.
    """

    return _lag1_acf(_as_1d_float(values, name="values", nan_policy=nan_policy))


def effective_sample_size_from_lag1(n: int, lag1: float) -> float:
    """Approximate effective sample size under an AR(1) correlation model.

    The approximation is ``n * (1 - rho1) / (1 + rho1)`` and is clipped to
    ``[1, n]``.  Clipping prevents a negative lag-one correlation from claiming
    more independent information than the observed sample contains.
    """

    sample_size = _validate_positive_integer(n, name="n")
    rho = float(lag1)
    if not np.isfinite(rho):
        return float("nan")
    if rho < -1.0 or rho > 1.0:
        raise ValueError("lag1 must lie in [-1, 1]")
    if rho <= -1.0:
        return float(sample_size)
    if rho >= 1.0:
        return 1.0
    estimate = sample_size * (1.0 - rho) / (1.0 + rho)
    return float(np.clip(estimate, 1.0, float(sample_size)))


def effective_sample_size_initial_positive_sequence(
    values: Sequence[float] | np.ndarray | pd.Series,
    *,
    nan_policy: NanPolicy = "raise",
) -> float:
    """Estimate effective sample size with Geyer's initial positive sequence.

    Autocorrelations are grouped as ``rho[0] + rho[1]``,
    ``rho[2] + rho[3]``, and so on.  Pair sums are accumulated only through the
    first non-positive pair, and ``ESS = n / (-1 + 2 * sum(pair_sums))``.  The
    estimate is clipped to ``[1, n]``.  This implements the paired-
    autocorrelation rule used by the rebuild configuration without an external
    time-series package.
    """

    array = _as_1d_float(values, name="values", nan_policy=nan_policy)
    n = int(array.size)
    if n < 2:
        return float("nan")
    centered = array - np.mean(array)
    denominator = float(np.dot(centered, centered))
    if denominator == 0.0:
        return float("nan")

    pair_sum_total = 0.0
    for even_lag in range(0, n - 1, 2):
        odd_lag = even_lag + 1
        if even_lag == 0:
            even_rho = 1.0
        else:
            even_rho = float(
                np.dot(centered[:-even_lag], centered[even_lag:]) / denominator
            )
        odd_rho = float(
            np.dot(centered[:-odd_lag], centered[odd_lag:]) / denominator
        )
        pair_sum = even_rho + odd_rho
        if pair_sum <= 0.0:
            break
        pair_sum_total += pair_sum

    integrated_autocorrelation_time = -1.0 + 2.0 * pair_sum_total
    if integrated_autocorrelation_time <= 0.0:
        return float(n)
    estimate = n / integrated_autocorrelation_time
    return float(np.clip(estimate, 1.0, float(n)))


def effective_sample_size(
    values: Sequence[float] | np.ndarray | pd.Series,
    *,
    method: EffectiveSampleSizeMethod = "lag1_ar1",
    nan_policy: NanPolicy = "raise",
) -> float:
    """Return an effective sample-size estimate using an explicit method.

    ``"lag1_ar1"`` applies the lag-one AR(1) approximation.  The
    ``"initial_positive_sequence"`` option accumulates paired
    autocorrelations until their first non-positive sum.
    """

    array = _as_1d_float(values, name="values", nan_policy=nan_policy)
    if method == "lag1_ar1":
        return effective_sample_size_from_lag1(array.size, _lag1_acf(array))
    if method == "initial_positive_sequence":
        return effective_sample_size_initial_positive_sequence(array)
    raise ValueError(
        "method must be 'lag1_ar1' or 'initial_positive_sequence'"
    )


def sample_statistics(
    values: Sequence[float] | np.ndarray | pd.Series,
    *,
    effective_sample_size_method: EffectiveSampleSizeMethod = "lag1_ar1",
    nan_policy: NanPolicy = "raise",
) -> dict[str, int | float]:
    """Compute deterministic univariate sample statistics.

    Variance and standard deviation always use Bessel's correction
    (``ddof=1``).  They return ``nan`` when fewer than two observations remain.
    The returned keys are ``n``, ``mean``, ``variance``, ``std``, ``lag1_acf``,
    and ``effective_sample_size``.  Set ``effective_sample_size_method`` to
    ``"initial_positive_sequence"`` when following the rebuild configuration's
    paired-autocorrelation rule.
    """

    array = _as_1d_float(values, name="values", nan_policy=nan_policy)
    n = int(array.size)
    variance = float(np.var(array, ddof=1)) if n >= 2 else float("nan")
    rho = _lag1_acf(array)
    if effective_sample_size_method == "lag1_ar1":
        n_effective = effective_sample_size_from_lag1(n, rho)
    elif effective_sample_size_method == "initial_positive_sequence":
        n_effective = effective_sample_size_initial_positive_sequence(array)
    else:
        raise ValueError(
            "effective_sample_size_method must be 'lag1_ar1' or "
            "'initial_positive_sequence'"
        )
    return {
        "n": n,
        "mean": float(np.mean(array)),
        "variance": variance,
        "std": float(np.sqrt(variance)) if np.isfinite(variance) else float("nan"),
        "lag1_acf": rho,
        "effective_sample_size": n_effective,
    }


def percentile_interval(
    bootstrap_values: Sequence[float] | np.ndarray | pd.Series,
    *,
    confidence_level: float = 0.95,
    method: str = "linear",
) -> tuple[float, float]:
    """Return a two-sided percentile confidence interval.

    ``method`` is passed explicitly to :func:`numpy.quantile`; callers should
    record it alongside reported intervals because different quantile
    conventions can differ for finite bootstrap samples.
    """

    array = _as_1d_float(bootstrap_values, name="bootstrap_values", nan_policy="raise")
    level = float(confidence_level)
    if not 0.0 < level < 1.0:
        raise ValueError("confidence_level must lie strictly between 0 and 1")
    if not isinstance(method, str) or not method:
        raise ValueError("method must be a non-empty NumPy quantile method name")
    alpha = (1.0 - level) / 2.0
    try:
        limits = np.quantile(array, [alpha, 1.0 - alpha], method=method)
    except (TypeError, ValueError) as exc:
        raise ValueError(f"unsupported NumPy quantile method: {method!r}") from exc
    return float(limits[0]), float(limits[1])


def moving_block_bootstrap_paired(
    first: Sequence[float] | np.ndarray | pd.Series,
    second: Sequence[float] | np.ndarray | pd.Series,
    *,
    block_length: int,
    seed: int,
    n_resamples: int = 10_000,
    confidence_level: float = 0.95,
    quantile_method: str = "linear",
    nan_policy: NanPolicy = "raise",
) -> dict[str, object]:
    """Moving-block bootstrap paired mean difference and scale ratios.

    Overlapping, non-circular blocks of length ``block_length`` are sampled
    uniformly with replacement.  The same concatenated indices are applied to
    both series, preserving pairing; excess observations in the final block are
    discarded.  The difference orientation is ``first - second`` and both
    sample variances use ``ddof=1``.

    A bootstrap replicate with zero variance in ``second`` has undefined scale
    ratios.  Such replicates are stored as ``nan`` and excluded only from the
    two scale-ratio percentile intervals; their count is reported explicitly.
    The original ``second`` sample must have positive variance.
    """

    first_array, second_array = _as_paired_1d_float(
        first, second, nan_policy=nan_policy
    )
    n = int(first_array.size)
    if n < 2:
        raise ValueError("at least two complete paired observations are required")
    length = _validate_positive_integer(block_length, name="block_length")
    if length > n:
        raise ValueError("block_length must not exceed the paired sample size")
    resamples = _validate_positive_integer(n_resamples, name="n_resamples")
    seed_value = _validate_seed(seed)

    second_variance = float(np.var(second_array, ddof=1))
    if second_variance <= 0.0:
        raise ValueError("second must have positive sample variance for a scale ratio")
    first_variance = float(np.var(first_array, ddof=1))

    blocks_per_replicate = int(np.ceil(n / length))
    possible_starts = n - length + 1
    offsets = np.arange(length, dtype=np.int64)
    rng = np.random.default_rng(seed_value)

    mean_differences = np.empty(resamples, dtype=float)
    variance_ratios = np.empty(resamples, dtype=float)
    for replicate in range(resamples):
        starts = rng.integers(0, possible_starts, size=blocks_per_replicate)
        indices = (starts[:, None] + offsets[None, :]).reshape(-1)[:n]
        first_boot = first_array[indices]
        second_boot = second_array[indices]
        mean_differences[replicate] = np.mean(first_boot - second_boot)
        denominator = float(np.var(second_boot, ddof=1))
        if denominator == 0.0:
            variance_ratios[replicate] = np.nan
        else:
            variance_ratios[replicate] = float(np.var(first_boot, ddof=1)) / denominator

    valid_ratio_mask = np.isfinite(variance_ratios)
    valid_ratio_count = int(np.count_nonzero(valid_ratio_mask))
    if valid_ratio_count == 0:
        raise ValueError(
            "all bootstrap scale ratios are undefined; use a longer block or more variable data"
        )
    standard_deviation_ratios = np.sqrt(variance_ratios)

    mean_ci = percentile_interval(
        mean_differences,
        confidence_level=confidence_level,
        method=quantile_method,
    )
    variance_ratio_ci = percentile_interval(
        variance_ratios[valid_ratio_mask],
        confidence_level=confidence_level,
        method=quantile_method,
    )
    std_ratio_ci = percentile_interval(
        standard_deviation_ratios[valid_ratio_mask],
        confidence_level=confidence_level,
        method=quantile_method,
    )

    mean_estimate = float(np.mean(first_array - second_array))
    variance_ratio_estimate = first_variance / second_variance
    std_ratio_estimate = float(np.sqrt(variance_ratio_estimate))
    distribution = pd.DataFrame(
        {
            "mean_difference": mean_differences,
            "variance_ratio": variance_ratios,
            "std_ratio": standard_deviation_ratios,
        }
    )
    return {
        "n_observations": n,
        "block_length": length,
        "n_resamples": resamples,
        "seed": seed_value,
        "confidence_level": float(confidence_level),
        "quantile_method": quantile_method,
        "estimate": {
            "mean_difference": mean_estimate,
            "variance_ratio": variance_ratio_estimate,
            "std_ratio": std_ratio_estimate,
        },
        "confidence_interval": {
            "mean_difference": mean_ci,
            "variance_ratio": variance_ratio_ci,
            "std_ratio": std_ratio_ci,
        },
        "mean_difference": mean_estimate,
        "variance_ratio": variance_ratio_estimate,
        "std_ratio": std_ratio_estimate,
        "mean_difference_ci": mean_ci,
        "variance_ratio_ci": variance_ratio_ci,
        "std_ratio_ci": std_ratio_ci,
        "valid_ratio_resamples": valid_ratio_count,
        "invalid_ratio_resamples": resamples - valid_ratio_count,
        "bootstrap_distribution": distribution,
    }


def paired_block_sign_permutation_test(
    first: Sequence[float] | np.ndarray | pd.Series,
    second: Sequence[float] | np.ndarray | pd.Series,
    *,
    block_length: int,
    seed: int,
    n_permutations: int = 4_999,
    alternative: Alternative = "two-sided",
    null_difference: float = 0.0,
    nan_policy: NanPolicy = "raise",
) -> dict[str, object]:
    """Monte Carlo paired block sign-permutation test for a mean difference.

    Consecutive non-overlapping blocks of the centered paired differences are
    independently multiplied by ``-1`` or ``+1``.  This preserves dependence
    within each block.  The Monte Carlo p-value uses the finite-sample correction
    ``(extreme_count + 1) / (n_permutations + 1)``.
    """

    first_array, second_array = _as_paired_1d_float(
        first, second, nan_policy=nan_policy
    )
    n = int(first_array.size)
    length = _validate_positive_integer(block_length, name="block_length")
    if length > n:
        raise ValueError("block_length must not exceed the paired sample size")
    permutations = _validate_positive_integer(n_permutations, name="n_permutations")
    seed_value = _validate_seed(seed)
    if alternative not in {"two-sided", "greater", "less"}:
        raise ValueError("alternative must be 'two-sided', 'greater', or 'less'")
    null_value = float(null_difference)
    if not np.isfinite(null_value):
        raise ValueError("null_difference must be finite")

    centered_differences = first_array - second_array - null_value
    block_starts = np.arange(0, n, length, dtype=np.int64)
    block_sums = np.add.reduceat(centered_differences, block_starts)
    n_blocks = int(block_sums.size)
    # Use the same block aggregation as the random statistics so that an
    # identity sign draw is classified consistently at the rejection boundary.
    observed = float(np.sum(block_sums, dtype=float) / n)

    rng = np.random.default_rng(seed_value)
    permutation_statistics = np.empty(permutations, dtype=float)
    chunk_size = 512
    for start in range(0, permutations, chunk_size):
        stop = min(start + chunk_size, permutations)
        signs = rng.integers(0, 2, size=(stop - start, n_blocks), dtype=np.int8)
        signs = signs * 2 - 1
        permutation_statistics[start:stop] = signs @ block_sums / n

    if alternative == "two-sided":
        extreme = np.abs(permutation_statistics) >= abs(observed)
    elif alternative == "greater":
        extreme = permutation_statistics >= observed
    else:
        extreme = permutation_statistics <= observed
    extreme_count = int(np.count_nonzero(extreme))
    p_value = (extreme_count + 1.0) / (permutations + 1.0)

    return {
        "n_observations": n,
        "block_length": length,
        "n_blocks": n_blocks,
        "n_permutations": permutations,
        "seed": seed_value,
        "alternative": alternative,
        "null_difference": null_value,
        "observed_statistic": observed,
        "extreme_count": extreme_count,
        "p_value": float(p_value),
        "permutation_distribution": permutation_statistics,
    }


def holm_adjust(p_values: Sequence[float] | np.ndarray | pd.Series) -> np.ndarray:
    """Return Holm step-down adjusted p-values in their original order."""

    try:
        values = np.asarray(p_values, dtype=float)
    except (TypeError, ValueError) as exc:
        raise ValueError("p_values must be numeric") from exc
    if values.ndim != 1:
        raise ValueError("p_values must be one-dimensional")
    if values.size == 0:
        return np.empty(0, dtype=float)
    if not np.isfinite(values).all() or np.any((values < 0.0) | (values > 1.0)):
        raise ValueError("p_values must be finite and lie in [0, 1]")

    count = int(values.size)
    order = np.argsort(values, kind="mergesort")
    ordered = values[order]
    raw_adjusted = (count - np.arange(count)) * ordered
    ordered_adjusted = np.minimum(1.0, np.maximum.accumulate(raw_adjusted))
    adjusted = np.empty(count, dtype=float)
    adjusted[order] = ordered_adjusted
    return adjusted


def holm_reject(
    p_values: Sequence[float] | np.ndarray | pd.Series,
    *,
    alpha: float = 0.05,
) -> np.ndarray:
    """Return rejection decisions based on Holm-adjusted p-values."""

    familywise_alpha = float(alpha)
    if not 0.0 < familywise_alpha < 1.0:
        raise ValueError("alpha must lie strictly between 0 and 1")
    return holm_adjust(p_values) <= familywise_alpha


def enu_direction_cosine(
    enu_vector: Sequence[float] | np.ndarray,
    *,
    zero_tolerance: float = 0.0,
) -> np.ndarray:
    """Normalize an ``[east, north, up]`` vector to its direction cosines."""

    try:
        vector = np.asarray(enu_vector, dtype=float)
    except (TypeError, ValueError) as exc:
        raise ValueError("enu_vector must contain three numeric values") from exc
    if vector.shape != (3,):
        raise ValueError("enu_vector must have shape (3,) ordered as [E, N, U]")
    if not np.isfinite(vector).all():
        raise ValueError("enu_vector must contain only finite values")
    tolerance = float(zero_tolerance)
    if not np.isfinite(tolerance) or tolerance < 0.0:
        raise ValueError("zero_tolerance must be a finite non-negative number")
    norm = float(np.linalg.norm(vector))
    if norm <= tolerance:
        raise ValueError("direction cosines are undefined for a zero-length ENU vector")
    return vector / norm


def _validate_ci(
    interval: Sequence[float] | np.ndarray,
    *,
    name: str,
    require_positive: bool,
) -> tuple[float, float]:
    try:
        values = np.asarray(interval, dtype=float)
    except (TypeError, ValueError) as exc:
        raise ValueError(f"{name} must contain two numeric limits") from exc
    if values.shape != (2,) or not np.isfinite(values).all():
        raise ValueError(f"{name} must contain exactly two finite limits")
    lower, upper = float(values[0]), float(values[1])
    if lower > upper:
        raise ValueError(f"{name} lower limit must not exceed its upper limit")
    if require_positive and lower <= 0.0:
        raise ValueError(f"{name} limits must be positive")
    return lower, upper


def equivalence_decisions(
    mean_difference_ci: Sequence[float] | np.ndarray,
    ratio_ci: Sequence[float] | np.ndarray,
    *,
    mean_margins: float | Sequence[float] | np.ndarray,
    ratio_margins: Sequence[float] | Sequence[Sequence[float]] | np.ndarray,
) -> pd.DataFrame:
    """Evaluate CI-based equivalence over supplied engineering margins.

    Mean equivalence requires the complete mean-difference CI to lie inside
    ``[-mean_margin, +mean_margin]``.  Ratio equivalence requires the complete
    ratio CI to lie inside an explicitly supplied ``[lower, upper]`` margin.
    The function returns the Cartesian product of all mean and ratio margins so
    sensitivity to either engineering choice is visible.  Boundary inclusion is
    intentional: a CI endpoint exactly on a margin is equivalent.
    """

    mean_lower, mean_upper = _validate_ci(
        mean_difference_ci, name="mean_difference_ci", require_positive=False
    )
    ratio_lower, ratio_upper = _validate_ci(
        ratio_ci, name="ratio_ci", require_positive=True
    )

    try:
        mean_values = np.asarray(mean_margins, dtype=float)
    except (TypeError, ValueError) as exc:
        raise ValueError("mean_margins must be numeric") from exc
    if mean_values.ndim == 0:
        mean_values = mean_values.reshape(1)
    if mean_values.ndim != 1 or mean_values.size == 0:
        raise ValueError("mean_margins must be a non-empty scalar or 1-D sequence")
    if not np.isfinite(mean_values).all() or np.any(mean_values < 0.0):
        raise ValueError("mean_margins must be finite and non-negative")

    try:
        ratio_values = np.asarray(ratio_margins, dtype=float)
    except (TypeError, ValueError) as exc:
        raise ValueError("ratio_margins must be numeric lower/upper pairs") from exc
    if ratio_values.ndim == 1 and ratio_values.shape == (2,):
        ratio_values = ratio_values.reshape(1, 2)
    if ratio_values.ndim != 2 or ratio_values.shape[1] != 2 or ratio_values.shape[0] == 0:
        raise ValueError("ratio_margins must be one pair or a non-empty sequence of pairs")
    if not np.isfinite(ratio_values).all():
        raise ValueError("ratio_margins must be finite")
    if np.any(ratio_values[:, 0] <= 0.0):
        raise ValueError("ratio margin lower limits must be positive")
    if np.any(ratio_values[:, 0] > 1.0) or np.any(ratio_values[:, 1] < 1.0):
        raise ValueError("each ratio margin must contain the null ratio 1")
    if np.any(ratio_values[:, 0] > ratio_values[:, 1]):
        raise ValueError("ratio margin lower limits must not exceed upper limits")

    records: list[dict[str, float | bool]] = []
    for mean_margin in mean_values:
        mean_equivalent = mean_lower >= -mean_margin and mean_upper <= mean_margin
        for ratio_margin_lower, ratio_margin_upper in ratio_values:
            ratio_equivalent = (
                ratio_lower >= ratio_margin_lower and ratio_upper <= ratio_margin_upper
            )
            records.append(
                {
                    "mean_ci_lower": mean_lower,
                    "mean_ci_upper": mean_upper,
                    "mean_margin": float(mean_margin),
                    "ratio_ci_lower": ratio_lower,
                    "ratio_ci_upper": ratio_upper,
                    "ratio_margin_lower": float(ratio_margin_lower),
                    "ratio_margin_upper": float(ratio_margin_upper),
                    "mean_equivalent": bool(mean_equivalent),
                    "ratio_equivalent": bool(ratio_equivalent),
                    "jointly_equivalent": bool(mean_equivalent and ratio_equivalent),
                }
            )
    return pd.DataFrame.from_records(records)


def equivalence_decision(
    mean_difference_ci: Sequence[float] | np.ndarray,
    ratio_ci: Sequence[float] | np.ndarray,
    *,
    mean_margin: float,
    ratio_margin: Sequence[float] | np.ndarray,
) -> dict[str, float | bool]:
    """Evaluate one pair of mean and ratio engineering margins."""

    row = equivalence_decisions(
        mean_difference_ci,
        ratio_ci,
        mean_margins=mean_margin,
        ratio_margins=ratio_margin,
    ).iloc[0]
    result = row.to_dict()
    return {
        key: bool(value) if key.endswith("equivalent") else float(value)
        for key, value in result.items()
    }


# Descriptive aliases retained for callers that prefer longer names.
percentile_confidence_interval = percentile_interval
paired_moving_block_bootstrap = moving_block_bootstrap_paired
paired_block_permutation_test = paired_block_sign_permutation_test
holm_adjusted_pvalues = holm_adjust
enu_direction_cosines = enu_direction_cosine


__all__ = [
    "effective_sample_size",
    "effective_sample_size_from_lag1",
    "effective_sample_size_initial_positive_sequence",
    "enu_direction_cosine",
    "enu_direction_cosines",
    "equivalence_decision",
    "equivalence_decisions",
    "holm_adjust",
    "holm_adjusted_pvalues",
    "holm_reject",
    "lag1_autocorrelation",
    "moving_block_bootstrap_paired",
    "paired_block_permutation_test",
    "paired_block_sign_permutation_test",
    "paired_moving_block_bootstrap",
    "percentile_confidence_interval",
    "percentile_interval",
    "sample_statistics",
]

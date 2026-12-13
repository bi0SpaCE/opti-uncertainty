# Testing and independent validation

This directory separates software and numerical tests from validation of a physical surrogate.

| File/directory | Purpose |
| --- | --- |
| `run_tests.m` | Analytic checks and optional synthetic GP end-to-end test |
| [../validate_surrogate.m](../validate_surrogate.m) | Prediction errors and interval coverage on a supplied held-out CSV |
| [../../optimization/compare_with_legacy.m](../../optimization/compare_with_legacy.m) | Compare a saved schema-v1 result with a schema-v2 result |
| `config/` | Non-default synthetic configurations |
| `data/` | Synthetic fixtures and their provenance |
| `reports/` | Static verification records |
| `results/` | Locally generated test/validation outputs; ignored by Git |

```matlab
paths = setup_optuncert;
report = run_tests(true);   % includes fitting synthetic GPs in a temporary directory
% report = run_tests(false); % numerical tests without GP fitting; toolbox still needed
```

Tests cover configuration validation, grids/budget guards, multiple decisions and uncertain inputs, separate event directions, Pareto duplicates, MC intervals, joint input dependence and normalization. They use analytic or synthetic responses and do not establish physical validity of paperboard predictions. The GP smoke test uses an isolated temporary artifact directory.

For independent predictive validation, obtain new original-model evaluations with the configured input/output/month columns. They must not reuse the same month/input combinations as the stored training table:

```matlab
metrics = validate_surrogate(paths.config,'path/to/held_out.csv', ...
    fullfile(paths.root,'evaluation','tests','results','validation.csv'));
```

This reports per-response, per-scenario RMSE, mean error, maximum absolute error and empirical interval coverage. It rejects overlapping training coordinates and requires the saved training table. Validation samples near quality thresholds are particularly relevant to reliability assessment.

To compare the existing paperboard optimization, use the same data, trained models and numerical settings:

```matlab
R = optimize_surrogate(paths.config);
comparison = compare_with_legacy(paths.config,'path/to/v1/optimization_results.mat',R);
```

Synthetic configurations are selected explicitly. No synthetic data or extra variables are activated by the default paperboard commands.

The variance recovery regression test injects a response-minus-noise failure
and checks the recovered value against analytic GP conditional variances for
all supported kernels. The GP smoke test also compares recovered variances
with native MATLAB predictions where the native subtraction is nonnegative.
Tests use temporary synthetic models and do not overwrite the paperboard MAT.

The GP workflow test invokes `run_training`, `run_evaluation` and `run_optimization` with a temporary synthetic configuration, exercising the same entry points as the three-stage example. It also checks that the default paperboard selectors target July.

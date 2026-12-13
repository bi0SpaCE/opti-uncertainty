# Stage 2: evaluation

This stage loads a trained model and returns responses without refitting or searching for decisions. The default operation assesses the July design from the report while integrating over uncertain plastic fraction.

| File/directory | Purpose |
| --- | --- |
| `run_evaluation.m` | Entry point for fixed-design assessment, conditional prediction and plots |
| `evaluate_surrogate.m` | Reusable conditional GP evaluator |
| `assess_design.m` | Propagation of uncertain inputs at supplied decisions |
| `plot_kriging_uncertainty.m` | Conditional slices with pointwise GP bands |
| `validate_surrogate.m` | Independent prediction checks using a held-out CSV |
| `validate_configuration.m` | Semantic configuration validation |
| `display_input.m` | Human-readable labels, units and display scaling |
| `record_environment.m` | MATLAB release/toolbox execution record |
| [results](results/README.md) | Generated assessment tables, predictions and figures |
| [+ouinternal](+ouinternal/README.md) | Single shared implementation of numerical helpers used by all stages |
| [tests](tests/README.md) | Workflow tests, synthetic extension examples and verification records |

## Assess a fixed design under physical uncertainty

```matlab
paths = setup_optuncert;
A = run_evaluation;
```

The root JSON's `assessment` block specifies July and the design [0.864, 0.60] in decision order. Plastic fraction is integrated over its configured uniform distribution; it is not fixed at 0.065 in this operation. Outputs include expected production and environmental responses, the two separate failure probabilities, normalized gaps, feasibility and numerical diagnostics. This does not search for another design.

`A.pareto`, `A.best_index` and selection status describe only the designs supplied to this assessment. With a single feasible design they cannot establish optimality over the search domain. In adaptive integration, NaN probability confidence bounds mean Monte Carlo confidence intervals were not calculated.

A reusable in-memory call can assess any supported design matrix:

```matlab
cfg = validate_configuration(paths.config);
A = assess_design(cfg,cfg.assessment.group,cfg.assessment.decisions);
```

## Evaluate a complete conditional input

```matlab
P = run_evaluation('conditional');
```

`prediction.query.points` supplies complete input rows in `inputs` order. For the default July query, alpha = 0.864, water reuse = 0.60 and plastic fraction = 0.065. Fixing plastic fraction here defines a diagnostic conditional query; it does not change its uncertain role in assessment or optimization.

The result returns `central`, `mean`, `sd`, `lower`, `upper`, units, transformations and the selected uncertainty definition. On log-transformed responses, `central` is the conditional median and `mean` includes the lognormal correction. The evaluator returns distributions rather than random draws and supplies no cross-response or cross-query covariance.

Use `evaluate_surrogate(cfg,group,X,surrogate,responseNames)` for framework integration with a cached model. The low-level functions return values without writing results. The `run_evaluation` wrapper displays and saves its requested evaluation.

## Plot GP uncertainty

```matlab
plotManifest = run_evaluation('plots');
```

The default plots use July and vary the two design variables separately. The selected responses include production, moisture, impurity and GWP. Configure response names, varying inputs, anchors, resolution and formats in `kriging_plots`. Descriptive labels and units come from `display.inputs` and `outputs`.

The shaded intervals describe conditional GP uncertainty, with every other input fixed. They are not the distribution obtained by propagating random plastic fraction. An anchor can lie between training rows; the plot shows training observations only when they lie on the same slice.

## Files and tests

The model path, `files.evaluation_results` and plot output directory are read from [../config.json](../config.json). Evaluation creates a unique result directory containing the MAT result and configuration snapshot; assessment also exports its table. Plot files are saved in the configured plot directory.

```matlab
testReport = run_tests(true);
```

The tests include the latent-variance recovery correction and configurable-dimensional synthetic workflows. See [../VERIFICATION.md](../VERIFICATION.md) for scope and independent predictive validation.

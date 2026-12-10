# Verification methods and records

## Included verification records

The files in [evaluation/tests/reports](evaluation/tests/reports/README.md) document static checks of the repository:

- MATLAB syntax and code analysis with MISS_HIT 0.9.44 in MATLAB R2021a language mode.
- Configuration references, input roles, dataset dimensions and resource paths.
- Internal MATLAB package references and documentation links.
- Dataset checksums and preservation of numerical settings.

These records cover source checks. They do not include MATLAB runtime execution, independent paperboard validation or verification of an operating optimum.

## MATLAB test suite

Run from the repository root:

```matlab
paths = setup_optuncert;
report = run_tests(true);
record_environment(fullfile(paths.artifacts,'matlab_environment.json'));
```

The suite checks configuration contracts, candidate generation, budget limits, mixed numeric decision types, Pareto filtering, duplicate candidates, strict-threshold integration, probability intervals, objective normalization, independent and empirical joint inputs, and invalid configurations. A synthetic end-to-end test exercises GP training, model persistence, prediction, assessment, optimization and held-out validation.

The GP test uses an isolated temporary model folder. `run_tests(false)` runs the numerical checks without GP fitting; probability calculations still require Statistics and Machine Learning Toolbox.

## Independent surrogate validation

Use original-model evaluations that are independent of the training coordinates:

```matlab
metrics = validate_surrogate(paths.config,'path/to/held_out.csv', ...
    fullfile(paths.root,'evaluation','tests','results','validation.csv'));
```

The validator reports RMSE, mean error, maximum absolute error and predictive-interval coverage by response and scenario. It rejects observations that duplicate a stored training input/scenario combination. Validation near reliability thresholds and selected decisions addresses the regions most relevant to optimization.

## Reproducibility and numerical assessment

`compare_with_legacy` compares an optimization result with a saved schema-v1 reference result. A meaningful regression comparison uses the same evaluated data, compatible fitted models, preference levels and numerical settings.

For Monte Carlo assessment of a selected design, `verify_selected_design` uses a separate sample and reports integration-confidence bounds. Those bounds quantify sampling error for the surrogate assessment; they do not include physical-model error or establish independent predictive accuracy.

Search resolution, integration tolerances, input distributions and GP fitting settings affect results. Refinement comparisons and original-model evaluations distinguish numerical convergence from surrogate accuracy. Grid and Latin-hypercube searches identify the best evaluated candidates, without certifying a continuous global optimum.

## Latent-variance recovery

The conditional evaluator normally obtains latent GP variance by subtracting
the fitted residual variance from MATLAB's response predictive variance.
If this produces a negative value beyond the configured numerical tolerance,
`ouinternal.ou_latent_variance` recomputes the affected query variances from
the fitted exact GP covariance with a Cholesky solve. It uses the same kernel,
training predictors and residual noise, without refitting or adding jitter.
This follows the conditional variance equation in MathWorks' [Exact GPR
Method](https://www.mathworks.com/help/stats/exact-gpr-method.html).

Only small negative roundoff residues are clipped: the subtraction tolerance
is relative to max(1, response variance); the direct-covariance tolerance is
relative to max(1, kernel signal variance). An unfactorable covariance or a
materially negative recomputed variance raises an explicit error. Evaluation
returns per-response `variance_diagnostics` with direct recomputation and
roundoff clipping counts. Central predictions and the default central-mode
optimization calculations are unchanged by this recovery path.

The MATLAB suite includes analytic one-observation covariance tests for all
four supported kernels, injected subtraction failures, roundoff clipping,
invalid covariance rejection, and comparison with native prediction in the
GP smoke test. These tests must be executed with `run_tests(true)` in MATLAB;
static parser checks do not certify runtime behavior. 

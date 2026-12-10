# Mathematical formulation and uncertainty treatment

Use `paths = setup_optuncert;` from the repository root before the MATLAB examples. See the root README for the three-stage layout.

## Mathematical operations

Let `d` be the decisions, `Z` the physical uncertain inputs, and `b` any fixed inputs. The model takes the full input `x = (d,Z,b)` in the configured order. Scenarios are evaluated separately; they are not automatically a random mixture.

For each response, the GP returns a conditional distribution at fixed `x`. For an identity transformation it is normal; for a natural-log transformation the original response is lognormal. `central` is the transformed-back GP location: it is the conditional median for a log response. `mean` includes the lognormal mean correction. `latent` intervals remove the fitted residual variance from response-prediction variance; `response` intervals retain it. These are pointwise intervals conditional on fitted hyperparameters, not full physical-output distributions or simultaneous GP paths.

For objective quantity `j`, the implemented statistic is an input-averaged response:

`f_j(d) = E_Z[ central_j(d,Z,b) ]`

or, when that objective selects `prediction: posterior_mean`,

`f_j(d) = E_Z[ predictive_mean_j(d,Z,b) ]`.

The normalized gap is `h_j = (f_j - ideal_j)/(aspiration_j - ideal_j)`. It is zero at the ideal and one at the aspiration. For minimization, aspiration must exceed ideal; for maximization, aspiration must be below ideal. Lower gaps are always preferred. Gaps are not clipped to [0,1].

Each reliability constraint defines its own strict event and bound, for example `P_Z[central_moisture(d,Z) > 7.2] <= 0.05`. Multiple constraints may reference the same response with different directions or thresholds. All individual constraints must hold. This does not impose the same probability bound on their union. In `posterior_predictive` mode, the integrand is the conditional marginal GP tail probability instead of a deterministic indicator. This integrates marginal predictive uncertainty; it is not an upper posterior credible bound on the physical failure probability.

The Pareto comparison uses the configured `pareto_axes`. An identity axis is one normalized objective; a `max_gap` axis is the maximum of its members' gaps **after** each response has been averaged over physical uncertainty. All axes are minimized. The paperboard definition is equivalent to minimizing `[-average production, max(environmental gaps)]`. To retain a full 19-objective Pareto comparison, define 19 identity axes instead. That is a different comparison with potentially different nondominated candidates.

The optional compromise minimizes the maximum normalized gap across `compromise_members`, among feasible candidates. Exact score ties are resolved by the sum of those gaps and then candidate order. Controller ties use the configured tolerance. An indicator controls a maximum because it attains that maximum; merely crossing aspiration level 1 is not the definition of a controller. Objective aspirations are preferences, not additional hard constraints.

## Integration and search choices

### One uniform uncertain input

`integration.method: adaptive_uniform_1d` integrates over one uniformly distributed input. It supports any number of decision variables, mean objectives and separate upper/lower-tail constraints. Objective means use adaptive trapezoidal integration. In central reliability mode, probability integration locates strict-threshold crossings on piecewise-linear response segments, including multiple crossings. Successive differences and boundary proximity are numerical diagnostics; they are not rigorous integration-error bounds. Probability confidence bounds are therefore returned as NaN in this mode.

This method rejects multiple or nonuniform uncertain inputs explicitly. It never silently drops an input or substitutes a different distribution.

### Multiple uncertain inputs

`integration.method: monte_carlo` uses a fixed number of IID input realizations and a local seeded RNG. The **same realizations** are reused for all candidate decisions, reducing comparison noise. The sampled matrix is saved with each assessment. Independent distributions supported are uniform, triangular, beta on a bounded interval, explicitly truncated normal and finite numeric discrete distributions. `empirical_joint` instead resamples complete rows of a supplied joint sample CSV, preserving its empirical dependence. Those rows must represent the desired joint input distribution; a training design grid is not automatically such a sample.

Unbounded normals are deliberately not silently clipped to the GP domain. Use an explicitly truncated normal with a defensible support, or extend the mathematical implementation and training domain. Continuous copulas, categorical labels and decision-dependent probability laws are not implemented; the current joint law is the same for all decisions and scenarios in a configuration. Use separate configurations when scenario-specific distributions are required.

For central reliability, probability intervals are exact Clopper–Pearson binomial intervals. Zero observed failures still give a positive upper confidence bound. Posterior-predictive reliability uses a Hoeffding interval for bounded IID tail-probability integrands. Objective error estimates are approximate normal/CLT half widths. These quantify integration sampling error only; they do not include surrogate bias, GP hyperparameter uncertainty or uncertainty in an empirical input distribution.

`feasibility_rule: estimate` compares point estimates with probability limits. `upper_confidence` compares upper integration-confidence bounds with those limits. Confidence levels are **marginal per constraint at a fixed design**, not simultaneous assurance over all constraints and candidates. Do not interpret search-selected bounds as independent validation. Use fresh samples at the final design and verify important predictions with the original process model.

```matlab
% Choose a seed different from the integration seed used during search.
V = verify_selected_design(paths.config,results,1,900123,50000);
disp(V.table);
```

This function switches only the verification assessment to Monte Carlo with upper-confidence feasibility and records its configuration. It does not rerun the design search or certify the original process model.

### Candidate generation

`search.method: grid` supports N-dimensional Cartesian grids, with an explicit candidate-budget guard. Numeric integer and discrete decisions are also supported. `search.method: lhs` uses a randomized Latin hypercube for continuous coordinates and maps integer/discrete coordinates to admissible values. Duplicate mixed-discrete candidates are removed; the actual number may therefore be below the budget. It is a budgeted space-filling search, not an evolutionary optimizer or adaptive local solver.

Neither method certifies a continuous global optimum. Increase/refine the candidate set and independently verify promising designs. General Pareto filtering is quadratic in candidate count for more than two axes; exact GP training also becomes expensive as data grow. Configurable dimensionality does not remove these computational limits.

## Outputs, reproducibility and framework integration

Training saves the fitted model, training table, input/output definitions, transformations, settings and training-fit diagnostics. Every optimization run creates a new output folder and saves the configuration, MATLAB version, model creation timestamp, full numeric results, uncertainty samples where applicable, and per-scenario candidate/Pareto/selected CSVs.

`assessment` and `results.groups{k}` expose `designs`, `objective_values`, `gaps`, `probability`, `probability_lower`, `probability_upper`, `constraint_feasible`, `feasible`, `pareto_values`, `pareto`, `compromise_score`, controller labels, `best_index`, `selected_table`, `pareto_table` and numerical diagnostics. `objective_error` is a relative successive-refinement change in adaptive mode and an absolute CLT half width in MC mode; consult `error_definition` rather than mixing these meanings.

An empty feasible set produces `no_feasible_candidate`, an empty selected table and no claimed optimum. A selected candidate can carry `selected_candidate_requires_numerical_review`. Feasibility flags describe the configured numerical rule, not verified physical safety. Infeasibility on the evaluated candidates does not prove infeasibility throughout a continuous design domain.

For software integration, validate a configuration, submit training as one job, cache the model for conditional/decision assessments, and submit candidate searches as separate jobs. Keep data, configuration, model artifact and software version together. Retain model files rather than assuming that refitting on another MATLAB release yields identical parameters.

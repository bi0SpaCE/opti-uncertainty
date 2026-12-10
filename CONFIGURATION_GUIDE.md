# Configuration contract — schema version 2

Use `config.json` as the starting point. Examples in this guide are individual entries to append or replace, not standalone configurations. Names are case-sensitive stable identifiers. Numeric IDs/names should start with a letter and contain letters, digits or underscores; the validator restricts identifiers to valid MATLAB variable names of at most 45 characters. Display labels and units may contain spaces.

## Blocks

| Block | Required interpretation |
| --- | --- |
| `data` | CSV path relative to this JSON, scenario/row-ID column names, text-column names, optional expected row counts |
| `inputs[]` | Every fitted numeric predictor: `name`, `unit`, finite training `lower`, `upper` |
| `outputs[]` | Every fitted response: `name`, `label`, `unit`, `transform` (`identity` or `natural_log`) |
| `groups` | Numeric scenario `values` and matching text `labels` |
| `training` | ARD kernel/trend, initialization, residual treatment, optimizer, seed, fitting methods |
| `prediction` | GP coverage/type, query batching, tolerances, full conditional query |
| `assessment` | Scenario and design-only rows for fixed-design propagation |
| `optimization.decisions[]` | Input name, decision type and admissible domain |
| `optimization.uncertain_inputs[]` | Input name and physical distribution |
| `optimization.fixed_inputs[]` | Input name and fixed `value` for assessments/search |
| `optimization.dependence` | `independent` or `empirical_joint`, plus the latter's joint sample path |
| `optimization.objectives[]` | Identifier, response, statistic, prediction mode, direction, ideal and aspiration |
| `optimization.pareto_axes[]` | Identifier, objective-member IDs and aggregation rule |
| `optimization.constraints[]` | Identifier, response, strict failure-event direction, threshold and probability bound |
| `optimization.search` | Candidate method, budget and seed |
| `optimization.integration` | Integration method; MC sample count, seed, confidence and classification/accuracy settings |
| `optimization.probability_integration` | Adaptive 1D probability nodes, refinements and tolerances |
| `optimization.objective_integration` | Adaptive 1D mean nodes, refinements and tolerances |
| `optimization.compromise_members` | Objective IDs used in optional minimax selection |
| `files`, `plots`, `kriging_plots` | Model/results locations and separate plotting settings |

Every `inputs` entry must appear **exactly once** in decisions, uncertain inputs or fixed inputs. There must be at least one decision and one objective. Zero uncertain inputs and zero reliability constraints are allowed using `monte_carlo`; with zero uncertainties it reduces to one conditional evaluation. Arrays should remain JSON arrays even with one element.

## Add a decision variable

1. Add the input to `inputs`, including its training-domain limits.
2. Append a decision definition below.
3. Add its column to the evaluated CSV and obtain training evaluations varying it jointly with other inputs.
4. Extend full query/plot-anchor rows in `inputs` order and assessment rows in `decisions` order.
5. Update expected data counts (or set them to zero), review search budget, retrain, and validate.

```json
{"name":"temperature","unit":"degC","lower":10,"upper":30}
```

```json
{"input":"temperature","type":"continuous","lower":12,"upper":28,"points":9,"values":[]}
```

The search domain can be narrower than the training domain. For `integer`, lower/upper must be integers; grid values are rounded and duplicates removed. Thus a coarse grid may omit intermediate integer values. For all allowed integer values, use sufficient points or a discrete list. For numeric `discrete`, use:

```json
{"input":"operating_setting","type":"discrete","values":[1,2,4]}
```

Numeric discrete settings are treated as ordered numeric GP predictors, not nominal categories. Encoding unrelated categories as 1, 2 and 4 does not make a numeric-distance GP an appropriate categorical model.

The default automatic ARD kernel initialization expands to the actual number of inputs. If you provide an explicit `initial_kernel_parameters` vector instead, it must have `number_of_inputs + 1` positive entries: one length scale per input, then signal standard deviation. `initial_length_scale` may be a positive scalar or one value per input.

## Add an uncertain input

Add its predictor/data column and full-query coordinate as above. Append an uncertain-input definition, and use `integration.method: monte_carlo` whenever there is more than one uncertain input or the distribution is not uniform. Examples:

```json
{"input":"feed_fraction","distribution":"uniform","lower":0.02,"upper":0.08}
```

```json
{"input":"ambient_temperature","distribution":"truncated_normal",
 "mean":20,"std":3,"lower":10,"upper":30}
```

```json
{"input":"feed_quality","distribution":"beta",
 "shape1":2,"shape2":5,"lower":0,"upper":1}
```

```json
{"input":"feed_quality","distribution":"triangular",
 "lower":0,"mode":0.4,"upper":1}
```

```json
{"input":"supply_setting","distribution":"discrete",
 "values":[0.2,0.5,0.8],"probabilities":[0.25,0.5,0.25]}
```

These numbers are illustrative only. Every support must lie inside that predictor's fitted domain. Discrete probabilities must be nonnegative and sum to one. No distribution is inferred from training-grid spacing. The truncated-normal `mean` and `std` are the parameters of the underlying untruncated normal, not the mean and standard deviation after truncation.

For dependence, set:

```json
{"type":"empirical_joint","joint_sample_file":"data/joint_inputs.csv"}
```

and declare each uncertain input with `distribution: empirical_joint`. The CSV must have named columns for all uncertain inputs; each row is one joint realization with equal empirical weight. Complete rows are resampled together. Additional CSV columns are ignored. Distribution uncertainty due to limited historical data is not quantified by the MC integration intervals. See the complete `config_synthetic_joint.json` example.

## Add an objective quantity

If the response is already modeled, add only the objective entry. Otherwise also add an output definition, its evaluated training column, and refit.

```json
{"id":"energy","response":"energy_kwh_t","direction":"minimize",
 "statistic":"mean","prediction":"central","ideal":50,"aspiration":70}
```

Both `minimize` and `maximize` directions are supported. `statistic` currently supports `mean` only; extending to quantiles, CVaR or other statistics requires an implemented operator, not merely a new string in JSON. `prediction: posterior_mean` averages the conditional GP distribution mean. `central` averages the central prediction, which is a conditional median for a log response.

Adding an objective definition makes its value and gap available, but **does not automatically add it to every comparison**. Include its ID in the desired `pareto_axes` member list and/or `compromise_members`. This is deliberate: the configuration controls which trade-offs remain visible.

```json
{"id":"energy_axis","members":["energy"],"reduction":"identity"}
```

```json
{"id":"environment","members":["GWP","energy","water"],"reduction":"max_gap"}
```

Member names refer to objective IDs, not necessarily response names. `identity` accepts exactly one member. `max_gap` accepts one or more. All coordinates are normalized and minimized. The case's environmental score uses 18 members; there is no hard-coded number 18 in the computation.

## Add a reliability constraint

```json
{"id":"energy_limit","response":"energy_kwh_t",
 "failure_event":"greater_than","threshold":90,"maximum_probability":0.05}
```

```json
{"id":"minimum_production","response":"production_kg_h",
 "failure_event":"less_than","threshold":23000,"maximum_probability":0.05}
```

Each unique ID produces separate probability, uncertainty/accuracy and feasibility outputs. Use multiple entries to impose two-sided requirements, each with its own allowed failure probability. This does not constrain their union to either individual bound. Supported events are strict `greater_than` and `less_than`; equality is nonfailure. Joint logical events, arbitrary expressions, equality constraints and algebraic functions combining several responses are not implemented. An additional derived response can be computed upstream into the training dataset and fitted, or a new explicit operator can be developed.

Setting `maximum_probability` to zero requires zero under the selected numerical rule. Finite MC samples with upper-confidence feasibility cannot establish zero event probability from zero observed failures.

## Choose methods and budgets

For one uniformly distributed uncertain input, use `adaptive_uniform_1d`. `initial_nodes`, `maximum_nodes`, `minimum_refinements` and tolerances control refinement. The maximum-node budget must permit the requested minimum refinements. `designs_per_batch` controls batching, not the mathematical result.

For multiple inputs:

```json
{"method":"monte_carlo","samples":8192,"seed":61210,
 "confidence_level":0.95,"feasibility_rule":"upper_confidence",
 "probability_tolerance":0.005,"objective_relative_tolerance":0.001,
 "objective_denominator_floor":1e-12}
```

These tolerances flag numerical review; this MC method does not automatically increase the fixed sample budget. `objective_denominator_floor` prevents an unstable relative-error ratio near zero. `probability_tolerance` compares the MC confidence half width. A numerical-review flag indicates when the sample budget does not meet the configured tolerance.

```json
{"method":"lhs","candidate_budget":2000,"seed":61209}
```

This searches a fixed, reproducible candidate set. In grid mode, exceeding the budget fails before allocation. In LHS mode, `points` is not used for continuous coordinates. Search and integration seeds have separate roles. Changing either can change the selected candidate.

## Model, units and training settings

Supported ARD kernels are `ardmatern52`, `ardmatern32`, `ardsquaredexponential` and `ardexponential`; trends are `linear`, `constant` or `none`. Training uses exact fitting/prediction and domain scaling. The configured residual standard deviation can be fitted or fixed. These settings describe approximation uncertainty; a fitted residual is not automatically a measured physical noise process.

Output units are descriptive metadata; the code does not perform unit conversion. Thresholds and reference levels must use the same units and assessment basis as the corresponding response column. Log transforms require strictly positive observations. A constant response uses a point-mass approximation; that convention does not establish that the physical response is known without uncertainty.

Unknown implemented-method names, invalid supports, duplicate roles, missing response references and incorrect preference ordering fail explicitly. The validator is a semantic MATLAB validator, not an external JSON Schema validator. Introducing an unsupported mathematical capability requires software development and appropriate tests.

## Display labels, independent of model definitions

Keep machine identifiers in `inputs`, `outputs` and the CSV. Add optional `display.inputs` entries with `input`, `label`, `unit`, and a positive `scale`. Displayed input coordinates are `raw_value * scale`; model queries remain unchanged. This block is outside the training definition and can be edited without invalidating a fitted model. Example: `{"input":"reuse_fraction","label":"Water reuse","unit":"%","scale":100}`.

For the paperboard report, `report_plots.vary_inputs` lists the two decision inputs in row order and `include_uncertain_slice` enables the separate plastic-fraction supplement. This does not alter integration or search settings.

## Shared configuration and stage outputs

The root `config.json` is shared by all three stages. Relative resource paths
are resolved from the JSON file location, independently of MATLAB's Current
Folder. `files.model` is the trained MAT, `files.results` is the optimization
output parent, and optional `files.evaluation_results` is the evaluation
output parent. `kriging_plots.output_directory` controls the slice plots.

The default training `groups` describes all 12 months in the CSV. Evaluation
uses `assessment.group` or `prediction.query.group`; optimization uses
`optimization.groups`; conditional plots use `kriging_plots.groups`. These
example selectors all default to July. To change a downstream month, edit
the applicable selector; keep training group definitions consistent with
the dataset and saved artifact.

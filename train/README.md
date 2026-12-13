# Stage 1: training

This stage fits the surrogate models from an already evaluated dataset. It does not execute Aspen, environmental-assessment software or optimization.

| File/directory | Purpose |
| --- | --- |
| `run_training.m` | Repository-aware training entry point |
| `train_surrogate.m` | General GP training implementation |
| [data](data/README.md) | Original evaluated process and environmental-response data |
| [artifacts](artifacts/README.md) | Generated trained model and fit diagnostics |

Run from the repository root:

```matlab
paths = setup_optuncert;
[surrogate, trainingReport] = run_training;
```

All settings come from [../config.json](../config.json). The default CSV contains 900 evaluated conditions across 12 monthly scenarios. The stage fits separate models for the 21 responses in each month: production, moisture, impurity and 18 environmental indicators. July is selected downstream for evaluation and optimization.

Inputs are scaled using configured domains; responses use their configured transformations and scaling. The MAT artifact contains fitted models, transformations, input order, domains, training definitions, provenance and the training table. It is written to `train/artifacts/paperboard/surrogate.mat`, with `training_diagnostics.csv` alongside it. A persistence check compares predictions before and after saving before publishing the new artifact. Successful training replaces an artifact at the same configured path.

A compatible existing MAT can be reused by placing it at the configured path and skipping training. For comparison with the July report, retain the model used to generate that report. Recreating a model on another MATLAB release is not guaranteed to reproduce every fitted parameter exactly.

Training residuals measure fit to the training observations. Independent validation uses [../evaluation/validate_surrogate.m](../evaluation/validate_surrogate.m) with held-out evaluations.

For another case, supply its JSON to `run_training(configFile)`. Additional fitted inputs and responses require corresponding CSV columns, adequate joint input coverage and retraining. Supported kernels, variable roles and validation checks are described in [../CONFIGURATION_GUIDE.md](../CONFIGURATION_GUIDE.md).

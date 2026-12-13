# Synthetic test configurations

`config_synthetic.json` demonstrates 3 decisions, 2 independent uniform uncertain inputs, 1 fixed input, 4 fitted responses, 3 objectives and 3 separate reliability constraints. `config_synthetic_joint.json` uses the same fitted response definitions but resamples dependent joint input rows.

Both configuration files read `../data/synthetic/synthetic_evaluations.csv`; the joint variant additionally reads `../data/synthetic/synthetic_joint_samples.csv`. The model artifact is separate from the paperboard model. Relative paths are interpreted from this directory.

```matlab
paths = setup_optuncert;
[s,report] = run_training(paths.syntheticConfig);
A = assess_design(paths.syntheticConfig);
R = optimize_surrogate(paths.syntheticConfig,s);
Rjoint = optimize_surrogate(paths.jointConfig,s);
```

The production default remains `config.json`.

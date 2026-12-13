# Locally trained model artifacts

The paperboard configuration writes `paperboard/surrogate.mat`; the synthetic configs write `synthetic/surrogate.mat`. Training also writes diagnostics alongside the artifact. Run `run_training` to create the model from the configured dataset.

Each artifact records preprocessing, fitted models, training definitions, source rows and MATLAB version. The report generator requires the saved training table. A model is not interchangeable with one trained on a different CSV or fitting definition.

Generated contents are excluded from Git, while this README remains tracked. Use an approved artifact store or an intentional release attachment if a model needs to be distributed; retain data provenance and configuration with the artifact.

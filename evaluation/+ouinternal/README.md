# Internal MATLAB package

The `ouinternal` namespace contains configuration validation, candidate generation, uncertain-input sampling, quadrature/MC integration, event probabilities, normalization, Pareto comparison and path helpers.

These functions operate on validated structures passed by public entry points. They are implementation details, not a separate dataset or service. This package organization allows training, evaluation and optimization functions in different directories to share exactly one numerical implementation.

`ou_latent_variance` handles conditional GP variance extraction and exact-covariance recovery. It does not change model fitting, central predictions or physical uncertain-input distributions.

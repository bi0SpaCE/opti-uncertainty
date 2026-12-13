# Locally generated assessment and optimization results

The default optimization creates timestamped directories under `paperboard/`, with a MAT snapshot, configuration used, candidate/Pareto/selected CSVs and optional figures. The report generator adds PNG/PDF figure sets, CSV source values, diagnostics and a compact LaTeX result table under `paperboard/case_study_report/`.

The main report's `02_kriging_slices` figure varies water reuse and alpha in separate rows. `07_plastic_slice` is a supplementary conditional diagnostic. Other sets show data coverage, training fit, reliability maps, production/environment trade-offs and controlling gaps.

Generated contents are excluded from Git. Preserve chosen results with their model, dataset/configuration and actual MATLAB version when producing a report. Near-boundary/numerical-review flags and empty feasible sets must retain their stated meaning.

# Generated evaluation results

`run_evaluation` saves each assessment or conditional prediction in a unique timestamped directory under the configured `files.evaluation_results` location. For the paperboard example this is `evaluation/results/paperboard`.

Each run includes a MAT result and the JSON configuration used. Fixed-design assessments also include `assessment.csv`. Conditional predictions include response distributions and full query inputs in the MAT result.

Kriging slices are written to the separate configured `kriging_plots.output_directory`, by default `paperboard/kriging_plots`, with selected image formats and CSV curve data. Repeating plots with the same settings can replace files with the same names.

Generated files are excluded from Git. Retain the model and configuration used when archiving results for a report.

# Process training datasets

`paperboard/` contains the archived process/environmental-assessment table used by the default configuration. Dataset-specific provenance and column definitions are documented there. New pilots should have their own dataset directory and configuration with explicit names, units, scenario labels and domains.

These are inputs to surrogate training, not generated predictions. Synthetic test data are kept separately under `evaluation/tests/data/synthetic/`.

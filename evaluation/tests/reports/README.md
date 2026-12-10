# Static verification reports

| File | Scope |
| --- | --- |
| `matlab_parser.txt` | MATLAB syntax checks with MISS_HIT |
| `matlab_lint.txt` | Static MATLAB code analysis with MISS_HIT |
| `covariance_reference_checks.json` | Independent covariance-algebra checks in Python/SciPy; not MATLAB execution |
| `repository_checks.json` | Structure, paths, references, documentation links, data integrity and configuration consistency |

These reports cover static source checks; MATLAB runtime execution and independent predictive validation are not included in their scope. Runtime tests are invoked with `run_tests(true)`, and `record_environment` records the installation used.

See [Verification methods and records](../../../VERIFICATION.md) for the numerical test suite, held-out validation and reproducibility procedures.

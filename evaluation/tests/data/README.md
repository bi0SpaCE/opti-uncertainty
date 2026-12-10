# Software-test data

`synthetic/` contains analytic fixtures for software and numerical tests.

Independent paperboard validation uses a separate CSV with original-model evaluations. Record its simulator version, sampling design, scenario labels and units. The `validate_surrogate` function verifies that its input/scenario combinations do not overlap the model's stored training table.

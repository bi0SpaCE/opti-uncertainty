# Synthetic fixtures — not Aspen data

`synthetic_evaluations.csv` contains 240 analytically generated rows in one synthetic scenario, with six numeric inputs in [0,1]. The default synthetic role assignment is d1/d2/d3 as decisions, u1/u2 as uncertain and ambient as fixed at assessment time. Ambient varies in training so its effect is identifiable.

The four responses are:

- benefit = 10 + 2*d1 + d2 - d3 + u1 + 0.1*ambient;
- quality1 = d1 + u1 + u2;
- quality2 = d2 + 2*u1 - u2;
- resource = d3^2 + u2.

Values are in synthetic units and have no paperboard interpretation. The fixture was generated using NumPy's default_rng seed 61209; the committed CSV is the exact fixture used by tests and avoids a Python runtime dependency.

`synthetic_joint_samples.csv` has 500 equal-weight joint realizations with u1 = u2. It tests preservation of dependence by whole-row resampling. It is not used to train a separate model and is not a list of independent marginal observations.

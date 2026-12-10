# Paperboard evaluated dataset

`aspen_evaluations.csv` contains evaluated conditions for the Paperboard producer paperboard case. It contains **900 rows and 35 columns**, with 75 evaluated input combinations for each of 12 monthly scenarios. Within each month the training design has 3 alpha values, 5 water-reuse values and 5 plastic-fraction values.

The rows originate from the paperboard process-simulation and environmental-assessment workflow. They are evaluated design conditions, not independent random observations from the physical plastic distribution. The uniform plastic law is specified separately in JSON.

| Fitted inputs | Role in the default assessment | Units |
| --- | --- | --- |
| `alpha` | Decision | Dimensionless |
| `reuse_fraction` | Decision | Fraction |
| `plastic_fraction` | Uncertain input | Fraction |

There are 21 fitted responses: production [kg/h], moisture [percent], impurity [kg/h], and 18 environmental indicators. [columns.csv](columns.csv) lists every column and its role/unit. Other columns are preserved source metadata. The row ID and month identify records and scenarios. Original metadata annotations are not automatic deletion rules.

[The dataset manifest](data_manifest.json) records the SHA-256 hash of this dataset version. A change to the training data requires a new model artifact and an updated provenance record. Keep each fitted artifact associated with the dataset and configuration used to train it.

Environmental response labels, units and assessment annotations are retained from the dataset. Different impact-assessment methods and category sets require their own response definitions and reference levels. Simulator and assessment-software versions are part of the upstream evaluation record.

The process and assessment data retain their applicable terms independently of the source-code license.

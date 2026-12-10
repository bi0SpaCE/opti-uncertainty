# July report exports

These CSVs are the exported July results used for the paperboard report. They are retained unchanged for comparison; training, evaluation and optimization do not read them as model inputs or prescribe the selected decision from them.

| File | Content |
| --- | --- |
| `group_7_pareto.csv` | Three feasible nondominated July candidates, their objective values, failure probabilities and controllers |
| `group_7_selected_indicators.csv` | Individual indicator values, preference levels, normalized gaps, units and controller flags at the reported selection |

The exported selected design is alpha = 0.864 and water reuse = 0.60. Its input-averaged production is approximately 23,663.129 kg/h, environmental/compromise score 2.428668, moisture-failure estimate 0.03230586 and impurity-failure estimate zero. Land use (LOP) controls the environmental and overall scores in this exported result.

These are existing report outputs, not evidence that a fresh run of this repository has reproduced them. Exact numerical comparison requires the corresponding saved GP model and matching configuration; refitting can vary by MATLAB release. Keep newly generated results under `optimization/results` and retain their run metadata separately.

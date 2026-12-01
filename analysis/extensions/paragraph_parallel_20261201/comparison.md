# Paragraph Model 4: descriptive parallel comparison

Baseline: `public_repository/analysis/runs/p20261201`.
Candidate: `public_repository/analysis/runs/p4par_20261201`.

Both fits met the recorded numerical acceptance criterion and completed 1,000 GOF simulations.

Compared 22 finite terms. Sign changes: 0. Nominal p<0.05 classification changes: 0.
Signed boundary coefficients exactly preserved: True. OPP singleton omission preserved: True.

| Criterion | Baseline | Candidate | Candidate − baseline |
|---|---:|---:|---:|
| logLik | -602.501998 | -601.858606 | 0.643392426 |
| AIC | 1249.004 | 1247.71721 | -1.28678485 |
| BIC | 1399.10157 | 1397.81478 | -1.28678485 |

Pointwise 95% GOF discrepancies: baseline 6, candidate 6.
Bins outside the full simulated range: baseline 2, candidate 2.

Differences are descriptive numerical variation, potentially arising from parallel random-number streams; this comparison does not isolate their cause.
Difference divided by baseline standard error is a scale reference, not a test statistic, Monte Carlo error estimate, or equivalence test.
Sign and strict unadjusted p<0.05 classifications are reported without selecting a preferred run or treating stability as proof of equivalence.
AIC/BIC comparisons concern the same paragraph network and scientific model; their likelihood sample-size and finite-parameter metadata are shown explicitly.
Pointwise GOF discrepancies and finite-simulation ranges are descriptive; numerical convergence does not establish structural adequacy.

See the CSV for every finite coefficient, standard error, nominal p-value, and descriptive difference in baseline-SE units. The JSON preserves signed-boundary details, individual changed GOF bins, metadata, fit/GOF statuses and source hashes.

# Report model: separate 240-minute extension

This directory records the terminal outcome of `report_240m_20261201`, a separately authorised report-scale Model 4 execution with a 240-minute fitting ceiling. It does not replace the archived paper, its original 45-minute outcome, or `analysis/expected`.

**Outcome:** `STOPPED_RESOURCE_LIMIT`. No accepted report full-model estimate is available from this attempt. No coefficients, information criteria, ESS or GOF comparison are published here. reached elapsed time limit

The data, scientific specification, seed 123, stage-3-plus-zero-GWESP initialization, 60-iteration maximum, 99% stopping criterion and original numerical controls are unchanged. The fitting budget is the extension. Iteration-start checkpoints were enabled; they and the fitted R objects remain private and are not included here. The fitting ceiling excludes separately logged post-fit GOF.

Read `fit_status.json` for stopping evidence and `diagnostic_summary.json` for structural diagnostics. Numerical convergence, MCMC behavior and model adequacy are distinct. Any pointwise GOF envelope discrepancies are descriptive diagnostics, not multiplicity-adjusted omnibus tests. Boundary parameters have signed infinite estimates and no finite Wald inference. Finite coefficients describe conditional associations, not causal effects.

`verification_receipt.json` binds the original private evidence, the public copies and the unchanged protected inputs. JSON is parsed and reserialized as UTF-8 with indentation. Known local roots are remapped to `private-run`, `analysis` or `repository`; any remaining absolute-machine-path-bearing string is redacted in full. Every such field is listed in the receipt. No scientific numeric field is changed. Accepted CSVs, when present, are copied byte for byte. Hashes of private RDS files are provenance identifiers only; those objects are not published.

Data manifest SHA-256: `6dc5854cbfacc0df28c2820cd365004b5c716157226707500101b244c3498fec`. Runner SHA-256: `a0307419b4e6671337ff4cf74de14161be629677fe14fe5ce3b0cc227d3b5071`.

This compact export does not independently validate source annotation or prove substantive model fit. It is produced only after the saved-object verifier passes. No Git operation is performed by the finalizer.

# Paragraph Model 4: four-worker parallel execution

This is the separate `p4par_20261201` attempt: four PSOCK workers, seed 123, independent L'Ecuyer-CMRG streams and a 45-minute fitting ceiling. The data, scientific formula, extended-MLE boundaries, paragraph Model 3 plus zero-GWESP initializer, original nonparallel numerical controls and numerical criterion are unchanged. Original MCMLE-specific defaults still apply; `numerical_control.json` records both requested and resolved settings. Post-fit GOF is separate from the fitting ceiling.

**Recorded outcome:** `CONVERGED_WITH_BOUNDARY_PARAMETERS`. Numerical stopping criterion met; structural diagnostics require their own reading.

Parallel chains follow different random-number streams from the serial run, so numerical differences are expected. The requested sample is divided across workers; it is not silently multiplied by four. Numerical success, chain behavior and structural goodness of fit are distinct. Pointwise GOF envelopes are descriptive rather than simultaneous or omnibus tests. Boundary parameters have no finite Wald inference. Finite coefficients describe conditional associations, not causal effects.

If present, `parallel_chain_audit.json` reports the four-chain checks and any qualifications; its computational verification does not imply good mixing or model adequacy. Optional comparison files describe differences from the serial run without selecting a preferred fit or imposing an equivalence threshold. Differences in baseline-standard-error units are scale references, not tests of differences.

The archived paper, expected results, original runner and 53 protected originals remain unchanged. `verification_receipt.json` binds the private evidence and public products. Model objects, checkpoints, raw chain samples and logs remain private. JSON is reserialized as UTF-8; private absolute paths are remapped or redacted, with affected fields listed in the receipt. No numeric scientific value is changed. Accepted result CSVs are copied byte for byte.

Data manifest SHA-256: `6dc5854cbfacc0df28c2820cd365004b5c716157226707500101b244c3498fec`. Parallel runner SHA-256: `9bc16d8024eb1b1d2f9b03a3dc8e93be653ad842c682ca1120d29e5b7b626539`. This export performs no estimation or Git operation.

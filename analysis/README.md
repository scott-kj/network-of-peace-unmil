# Reproduce the Revision 1.4 analysis

This package starts from the **accepted annotated data and final analytical role assignments** used in the paper. It reconstructs all three co-occurrence networks, calculates centralities, and estimates the original four-stage ERGM sequence. It does not repeat language-model extraction or human adjudication.

Revision 1.4 retained Revision 1.3's analysis. The paper, its data, and its archived results remain the baseline. New runs are separate experiments, including the longer report-level attempt.

## Inputs and expected results

- [data/README.md](data/README.md) describes the public derived data and their provenance.
- [data/input_manifest.json](data/input_manifest.json) binds the exact input bytes.
- [expected/](expected/) contains the archived numerical results, not outputs from a newly executed run.
- [environment/](environment/) records R, package versions, and adaptation provenance.
- [validation/paper_consistency.json](validation/paper_consistency.json) compares both main-paper tables and selected numerical prose with the archived results.

There are 117 actors, 578 occurrences, 41 reports, 3,075 paragraphs and 12,198 sentences. The sentence, paragraph and report projections have 128, 196 and 887 distinct edges; their summed weights are 173, 248 and 1,148. Every scale retains all actors, including isolates. The final 14 CAMEO categories use GOV as the main-effect reference.

Source-report texts and PDFs are not redistributed. Context identifiers and offsets permit reconstruction of the analysis, but cannot independently establish that an extracted name or assigned identity is correct without consulting its original passage. See [rights and provenance](data/RIGHTS_AND_PROVENANCE.json) and the official report links in the data. Final author choices are inputs; reproducing them is not a new human validation.

## Environment

The recorded analysis used **R 4.6.1** and **ergm 4.12.0**. Use the versions and setup instructions in [environment/](environment/). Python 3 is used for input reconstruction and paper checks. No command below installs dependencies automatically.

On Windows, clone to a short path such as C:/research/network-of-peace-unmil. Long OneDrive paths can exceed native R's path-length limits. Use a UTF-8 locale. The environment variable NETWORK_OF_PEACE_R_LIBRARY optionally points to an existing compatible R library; no private library path is embedded in the public code.

Run the following commands from the repository root. Put the appropriate Rscript/Python executables on PATH, or substitute their full paths.

## 1. Rebuild and verify the networks

~~~sh
python analysis/build_networks.py --run-id networkcheck
Rscript --vanilla analysis/run_analysis.R --prepare --run-id descriptives
Rscript --vanilla analysis/independent_verify.R
python analysis/verify_paper.py
~~~

The first command reconstructs binary context incidence and weighted actor projections from accepted occurrences, validates context nesting and counts, checks every projected matrix cell, and checks that sentence edges are contained in paragraph edges and paragraph edges in report edges. It writes to analysis/runs/networkcheck/, leaving frozen inputs unchanged. Use a new run ID for a fresh reconstruction.

The R preparation command recomputes unweighted degree, raw unnormalised betweenness and unweighted eigenvector centrality, along with network summaries, role mixing and model preflight checks. The paper check reads archived results by default; a pass establishes correspondence with the paper, not successful new estimation.

The independent verifier calculates centralities and fits Models 1–3 through a separate dyad-level binomial implementation, checking finite coefficients, standard errors, likelihoods and fixed support boundaries against the archive. It does not validate Model 4 or structural goodness of fit.

## 2. Re-estimate the models

~~~sh
Rscript --vanilla analysis/run_analysis.R --run-id reproduction --time-limit-minutes=45 --checkpoint
~~~

With no scale specified, the runner estimates paragraph, sentence and report models in sequence. Each scale uses:

1. Edges only.
2. Edges and CAMEO main effects, with GOV as reference.
3. Model 2 plus differential within-role matching.
4. Model 3 plus GWESP with fixed decay 0.3.

The seed is 123. Full models start from the newly estimated Model 3 coefficients plus a zero GWESP coefficient. Initial burn-in, interval, sample size, effective-sample-size target, 60-iteration maximum and 99% convergence criterion match the paper. Adaptive sampling can change effective sampling controls.

The OPP singleton has no possible within-category dyad, so its matching term is explicitly omitted while its actor and main effect remain. Known support boundaries retain signed-infinite coefficients: the sole REB pair is fixed present, and lower-boundary pairs are fixed absent on the limiting support. No finite standard error or Wald p-value is substituted for a boundary or non-estimable term.

Successful full fits receive MCMC diagnostics and 1,000 GOF simulations. Model objects, logs, controls, checkpoints and simulation objects remain in ignored analysis/runs/. The process exit code alone does not establish convergence; inspect each fit_status.json and gof_status.json. Failure, timeout, boundary estimates, numerical convergence and structural fit are distinct outcomes.

Existing accepted or terminal attempts are preserved. To start another attempt, choose a fresh run ID. Reusing a run ID requires its bound inputs and runtime allowance to match. Checkpoints are saved for diagnosis/recovery; their presence does not by itself mean a later invocation resumes that chain.

## 3. Retry paragraph Model 4 with four parallel workers

~~~sh
Rscript --vanilla analysis/run_paragraph_parallel.R --cluster-check-only --run-id pprobe --workers 4
Rscript --vanilla analysis/run_paragraph_parallel.R --run-id pparallel --workers 4 --time-limit-minutes 45 --checkpoint
Rscript --vanilla analysis/summarize_diagnostics.R --run-id=pparallel
Rscript --vanilla analysis/verify_analysis.R --run-id=pparallel --scales=paragraph
~~~

This separate runner permits only the paragraph specification. It recomputes paragraph Models 1–3 to retain the original Model 3 initializer, then estimates Model 4 using four PSOCK workers. The formula, role assignments, boundaries, seed 123 and original nonparallel control arguments are retained. Each worker receives a separate L'Ecuyer-CMRG random-number stream. The requested total MCMC sample is divided across workers; the effective-sample-size calculation combines the chains. The resolved MCMLE-specific controls are recorded because package defaults can supersede the generic MCMC controls. The same 1,000-network GOF assessment also uses four workers.

Use distinct run IDs for the startup probe and estimation. Worker versions, random-state hashes and process IDs are recorded locally; owned clusters are closed after each phase. The R elapsed-time ceiling relies on interrupt checks, so long-running external execution should also monitor its worker processes. No dependencies are installed. Parallel draws follow a different trajectory from the serial run, so exact coefficient equality is not expected. See the [official parallel-processing documentation](https://statnet.r-universe.dev/ergm/doc/manual.html#ergm-parallel).

**Recorded outcome, 1 December 2026:** the [paragraph-only parallel attempt](extensions/paragraph_parallel_20261201/) met its numerical stopping criterion after 15 iterations and 331.68 seconds of fitting; all 1,000 GOF simulations completed. All 22 finite coefficients retained their signs and unadjusted nominal p<0.05 classifications relative to the serial fit. All six signed boundary estimates and the OPP matching omission were preserved. Six observed diagnostic bins remained outside their pointwise 95% simulation envelopes, including two outside the entire simulated range. This was one computational retry, with no selection among additional attempts and no replacement of the paper's estimates. The observed runtime comparison is not a controlled speed benchmark.

## 4. Extend the report-model computation

~~~sh
Rscript --vanilla analysis/run_analysis.R --scale=report --run-id report240 --time-limit-minutes=240 --checkpoint
~~~

This permits four hours of full-model fitting, with the original statistical specification and numerical controls. It recomputes Models 1–3 and starts a new full-model chain; the historical timed-out run did not leave an accepted full-model object to resume. Post-fit diagnostics and GOF are separately logged.

The paper's report-level Model 4 stopped at its original 45-minute limit. The extension is a computational sensitivity analysis, not an exact reproduction of that stopping event. More time may allow completion, but cannot guarantee convergence or fix model inadequacy. A successful new report fit does not automatically revise the paper or resolve the paragraph/sentence GOF discrepancies.

**Recorded outcome, 1 December 2026:** the separate [240-minute report attempt](extensions/report_240m_20261201/) stopped at its elapsed-time limit after 14,401.67 seconds without an accepted full-model fit. No full-model coefficients or GOF results are available from that attempt. This resource-limited outcome does not establish that convergence is impossible. The terminal status, diagnostic summary and hash-bound verification receipt are published separately; the paper and archived results remain unchanged.

The completed reproduction matched all three networks and their centralities, all nine Models 1–3, the sentence and paragraph full-model numerical outputs and 1,000-simulation GOF summaries, both main-paper tables, and Figure 1. See the [verification record](validation/reproduction_checks.json). The same recorded R library was used; a clean dependency installation was not tested. Numerical reproduction does not remove the paper's structural-fit qualifications.

## 5. Compare results and reproduce the figure

The archived CSVs provide full precision. For a new run, compare its outputs with them and retain any differences. Deterministic network construction and centralities should agree exactly up to documented floating-point tolerance. Stochastic estimation and simulation can vary with numerical libraries and software versions, even with the same seed.

~~~sh
Rscript --vanilla analysis/summarize_diagnostics.R --run-id=reproduction
Rscript --vanilla analysis/verify_analysis.R --run-id=reproduction
python analysis/compare_results.py --run-id reproduction
python analysis/verify_paper.py --results analysis/runs/reproduction/analysis
python analysis/export_tables.py --results analysis/runs/reproduction/analysis
Rscript --vanilla analysis/render_figure.R
~~~

This compares the paper's tables and selected numerical prose with available generated CSVs. It reports discrepancies rather than modifying the manuscript. A stochastic difference is a review item, not permission to select a favourable run.

For a single-scale run, add the corresponding option to the saved-model verifier, for example --scales=report. The diagnostic summary and CSV comparison read whichever completed scales are available. The main-paper check requires paragraph results because both main tables concern that scale. The model verifier also checks saved object/source hashes, sufficient statistics and the boundary restrictions in all 1,000 GOF draws.

Figure 1 uses the frozen paragraph-derived coordinates at every scale, common degree sizing and the final role colours. Its presentation omits the removed Ban Ki-moon pointer while retaining his node. The provided figure renderer regenerates from those scientific inputs; raster bytes can vary across graphics devices or fonts.

The table exporter writes standalone LaTeX table fragments to analysis/runs/paper_rebuild/tables by default. With no --results option it uses the archived results; supplying a new run explicitly exports that run instead. Its verification receipt states whether the displayed cells match the paper. The source manuscript is never changed by this exporter.

The repository's existing manuscript build instructions remain separate. Analysis commands never overwrite manuscript/main.tex or the verified PDF in paper/.

## Interpretation

A co-mention is shared reporting context. The roles are pooled author-approved analytical classifications, and allegation-related codes do not establish guilt. Projection itself produces triangles. Reproducing numbers does not validate political causation, independently validate annotation, or establish adequate ERGM fit.

See the [Statnet tutorial](https://statnet.org/workshop-ergm/ergm_tutorial.html) for model estimation and diagnostics. The paper records the scientific limitations and source references.

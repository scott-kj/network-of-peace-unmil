# Published baseline checks

These are the frozen numerical outputs underlying Revision 1.4. They are expected comparison values, not outputs from a new run. `coefficients.csv` and `model_fit.csv` cover all accepted baseline models; the report-scale full model was stopped at 45 minutes and has no accepted coefficient row. `model_status.json` preserves this outcome. `diagnostic_summary.json` and the sentence/paragraph GOF comparison files retain the reported structural-fit limitations.

Deterministic graph outputs should agree exactly apart from documented floating-point tolerance. Finite estimates from new stochastic ERGM fits can differ with runtime/platform/sampling; evaluate convergence and diagnostics rather than forcing identical coefficients. Extended-time runs belong in a separate output directory and do not overwrite these baseline expectations.

`figure_1_actor_network.png` is the final paper image without the B callout. The actor and its isolate remain in the analytical data and saved geometry.

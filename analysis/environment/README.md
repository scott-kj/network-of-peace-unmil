# Recorded analysis environment

The analysis ran under **R 4.6.1**, Windows 11 x64/UCRT, with LAPACK 3.12.1. `original_sessionInfo.txt` records the loaded packages. `package_versions.csv` and `renv.lock` capture the 41 installed non-base packages reached recursively through the analysis packages' `Depends`, `Imports` and `LinkingTo` declarations. This capture uses the installed package DESCRIPTION records; it is not a copied lockfile from another workflow.

The eight direct packages are igraph 2.3.3, network 1.20.0, ergm 4.12.0, jsonlite 2.0.0, digest 0.6.39, coda 0.19-4.1, Rglpk 0.6-5.1 and slam 0.1-56. R treats hyphens and dots in version components equivalently; validation compares normalized package versions.

No package installation was performed when preparing this public reproduction. Restoration into a clean library has **not** been tested. Exact availability of archived source packages or platform-specific binaries is an external dependency. Some installed packages report that their binaries were built under R 4.6.2; the recorded executions used R 4.6.1 and retain those startup warnings. Package versions are checked before fitting.

## Inspect or explicitly restore

Use a short checkout path, especially on Windows, for example `C:/research/network-of-peace`. Long synchronized paths can exceed native file-operation limits when run IDs and checkpoint filenames are appended.

From the repository root, with R 4.6.1 available:

```sh
Rscript --vanilla analysis/environment/restore_environment.R
```

The default command checks versions and does not install anything. To create a local library, first install `renv` explicitly in your R environment if it is absent:

```sh
Rscript --vanilla -e 'install.packages("renv", repos="https://cloud.r-project.org")'
Rscript --vanilla analysis/environment/restore_environment.R --restore
```

The explicit restore command requests the locked versions from CRAN and writes `analysis/library` by default. It can download and compile packages. A source build of Rglpk requires the GLPK library and development headers; compiled dependencies require a compatible compiler toolchain (Rtools on Windows). These system dependencies are not bundled or installed by the scripts. Platform-dependent graphics also require Cairo support and suitable fonts.

Point the analysis at the restored library through `NETWORK_OF_PEACE_R_LIBRARY`. In PowerShell:

```powershell
$env:NETWORK_OF_PEACE_R_LIBRARY = (Resolve-Path analysis/library).Path
$env:LANG = 'English_United States.utf8'
$env:LC_ALL = 'English_United States.utf8'
Rscript --vanilla analysis/run_analysis.R --prepare --run-id=check
```

On POSIX systems, set `NETWORK_OF_PEACE_R_LIBRARY` to the absolute library path and use an installed UTF-8 locale, preferably `en_US.UTF-8`. The Windows reference used English/UTF-8 collation. A different platform may affect tied-name ordering, floating-point last digits, graphics and stochastic optimization; compare the generated outputs against `analysis/expected` rather than assuming byte identity. No clean cross-platform restoration has been claimed.

## Python and graphics

The public input reconstruction, comparisons and main-table export use Python's standard library. The independent numerical verifier uses base R, jsonlite and digest. Optional PNG pixel inspection uses Pillow; manuscript PDF checks use pypdf. Those optional Python packages are separate from the analysis R lockfile. The numerical re-estimation does not require Python, TeX or the educational HTML guide.

The figure renderer reads the released coordinates rather than recomputing a layout. Its scientific mapping is fixed: the same actors, edges, roles, positions, labels 1–5 and degree-size formula. Exact PNG bytes also depend on the original R/igraph/Cairo/font platform. The renderer records pixel-file identity separately from graph and viewport checks. It never overwrites the published figure.

## Bounded executions

The default full-model fitting ceiling is 45 minutes per scale. `--time-limit-minutes=240` changes only that ceiling. `--checkpoint` records an iteration-start checkpoint using the installed ergm implementation; it does not change the scientific formula, seed, initialization or numerical criteria. Checkpoints and all fitted objects stay under ignored `analysis/runs/`. Automatic checkpoint resumption is not implemented; a checkpoint is not an accepted fitted model.

R's elapsed-time limit is checked when control returns to interruptible code; a long native sampler call can delay it. Monitor the run externally when a strict wall-clock ceiling is required. Preserve a stopped attempt and its logs, distinguish an external resource stop from software-declared failure, and never substitute an unfinished checkpoint for finite coefficient inference.

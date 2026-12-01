# Network of Peace

**Investigating the Co-occurrence Network of Peacekeeping Operations in Liberia**

Krerkkaiwan Kajohnkunchonlathorn · Revision 1.4 · 1 December 2026

This is an **unpublished writing sample**. It studies how political actors appear together in reports on the United Nations Mission in Liberia (UNMIL).

- [Read the paper — 17-page PDF](paper/Network_of_Peace_Revision_1_4.pdf)
- [Explore the mathematics interactively](https://scott-kj.github.io/network-of-peace-unmil/)
- [Download the offline HTML guide](https://raw.githubusercontent.com/scott-kj/network-of-peace-unmil/main/docs/index.html) — save it as an HTML file and open it in a browser
- [Edit the LaTeX source](manuscript/main.tex)

## What the paper examines

The study uses 41 reports from 2004–2018, containing 578 named occurrences assigned to 117 actors. It constructs sentence-, paragraph- and report-level co-occurrence networks. Paragraphs are the primary unit; sentences and complete reports provide sensitivity comparisons.

Degree, betweenness and eigenvector centrality describe actors' network positions. Four successive exponential random graph models examine overall density, CAMEO role-associated sociality, within-role mixing and shared-partner structure. The author reviewed and approved the final analytical classifications of all 117 actors.

A co-occurrence is shared textual coverage. It does not establish interaction, influence, cooperation or conflict. The paper retains its model-fit qualifications: paragraph simulations miss aspects of the observed shared-partner structure, and report-level full-model estimation remains incomplete.

## Learn the mathematics

The guide starts with four fictional actors and familiar arithmetic. Change the textual unit or switch graph edges to see the matrices and centralities update. Explore model coefficients and conditional probabilities, then examine uncertainty and goodness of fit.

The guide is self-contained HTML/CSS/JavaScript/SVG and works offline. Its toy coefficients, networks and simulations are teaching examples, separate from the paper's fitted results. No input is uploaded and no analytics or external scripts are used.

## Repository contents

| Path | Purpose |
|---|---|
| `paper/` | Verified manuscript PDF |
| `manuscript/` | Matching author source, custom styles, figure, font profile and build helpers |
| `docs/index.html` | Interactive mathematical guide; GitHub Pages entry point |
| `analysis/` | Reproducible network construction, centralities, ERGMs and figure code |
| `analysis/data/` | Frozen derived analytical inputs, context identifiers and provenance |
| `analysis/expected/` | Archived numerical outputs underlying Revision 1.4, for comparison |
| `CITATION.cff` | Citation metadata |
| `release_manifest.json` | SHA-256 checksums of published files |
| `THIRD_PARTY_NOTICES.md` | External dependencies and rights information |

The analysis package starts from the completed, accepted occurrence ledger and the final author-approved CAMEO classifications. It reconstructs the networks and re-estimates the paper's models without requiring the original private workspace. See [reproduction instructions](analysis/README.md) for the environment, commands, checks and recorded limitations. The HTML remains a separate teaching tool.

The public data include stable actor and text-context identifiers, report metadata and occurrence assignments. Original report texts, model inference infrastructure and private annotation-history records are not bundled. Source links and provenance identify the upstream material. Reproducing analysis from accepted annotations is distinct from independently repeating extraction, identity resolution or human role adjudication.

The archived results in `analysis/expected/` retain Revision 1.4's original stopping statuses. New runs write to separate ignored directories and never overwrite the manuscript, released PDF or archived comparisons. A longer report-level ERGM run is an explicitly separate computational extension: any new result does not retroactively change what the paper reports.

The [verified reproduction](analysis/validation/reproduction_checks.json) matched the networks, centralities, Models 1–3, sentence and paragraph full-model outputs, both main-paper tables and Figure 1. The separate [four-hour report-model attempt](analysis/extensions/report_240m_20261201/) also reached its time limit without an accepted full-model fit. Its outcome is recorded without replacing the paper or publishing provisional estimates.

A subsequent [paragraph-only parallel retry](analysis/extensions/paragraph_parallel_20261201/) used four workers and converged after 15 iterations, taking 331.68 seconds of fitting. All 1,000 GOF simulations completed. Finite coefficient signs and nominal significance classifications were unchanged, while the structural GOF discrepancies remained. The [paragraph-only runner and instructions](analysis/README.md#3-retry-paragraph-model-4-with-four-parallel-workers) reproduce this separate execution; the manuscript and its archived estimates remain unchanged.

## Build the manuscript

The supplied PDF can be read without installing anything. To build the source, use an existing Python environment with `pypdf`, XeLaTeX and a complete TeX installation. Obtain the complete Springer Nature `sn-jnl` template distribution and preserve its upstream notices. Supply the licensed fonts listed in `manuscript/font-profile.json`, either in `manuscript/fonts/`, through `JCSS_FONT_DIR`, or from an existing Windows font installation.

```sh
python manuscript/build_paper.py --template-dir /path/to/complete/sn-template --check-only
python manuscript/build_paper.py --template-dir /path/to/complete/sn-template
```

If the template is installed in the TeX search path, omit `--template-dir`. The build writes `manuscript/build/Network_of_Peace.pdf`; it does not overwrite the verified PDF in `paper/`. Nothing is installed or downloaded automatically. The recorded appearance uses 155 × 235 mm pages, Times New Roman and a documented Segoe UI heading approximation. Font and external-template versions can affect rendering.

The custom appearance is not the publisher's production layout or a claim of submission readiness. See [external dependencies and rights](THIRD_PARTY_NOTICES.md).

## Cite and interpret responsibly

Kajohnkunchonlathorn, K. (2026). *Network of Peace: Investigating the Co-occurrence Network of Peacekeeping Operations in Liberia* (Revision 1.4). Unpublished writing sample.

The manuscript discloses AI assistance in extraction and identity work, proposals for role annotation, selected analysis tasks, mathematical formulation, and manuscript editing and organisation. Human approval of roles is distinct from independent validation of every extracted occurrence or identity. The paper does not establish inter-coder reliability.

The text-source attribution and source-specific references are in the paper. The mathematical guide also links to the primary software documentation used for its explanations.

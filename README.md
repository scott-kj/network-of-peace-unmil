# Network of Peace

**Investigating the Co-occurrence Network of Peacekeeping Operations in Liberia**

Krerkkaiwan Kajohnkunchonlathorn · Working Paper · Revision 1.6.1 · 4 December 2026

[ORCID: 0000-0003-1278-0684](https://orcid.org/0000-0003-1278-0684) · [krerkkaiwan.k@cib.go.th](mailto:krerkkaiwan.k@cib.go.th)

This is an **unpublished working paper** about how political actors appear together in reports on the United Nations Mission in Liberia (UNMIL).

- [Read the current working paper — 18-page PDF](paper/Network_of_Peace_Revision_1_6_1.pdf)
- [View or download the paper's network visualization](figures/figure_1_actor_network.png)
- [Read the preserved Revision 1.4 paper](paper/Network_of_Peace_Revision_1_4.pdf)

Revision 1.6.1 updates the Working Paper heading, author ORCID/email and references. Its scientific text, models, tables and network figure are unchanged from Revision 1.6. This repository update publishes the new PDF and figure only; the matching manuscript source, analytical appendix and reproducibility archive are not distributed here.

## Network visualization

![Figure 1: sentence, paragraph and report actor co-mention networks](figures/figure_1_actor_network.png)

This is the exact Figure 1 embedded in the current paper. The sentence, paragraph and report panels use the same 117 actors, common coordinates and a shared degree-size scale. Colors identify the ten CAMEO roles. The networks contain 128, 196 and 887 edges, with 35, 21 and 1 isolates, respectively. Labels 1–5 identify the first five actors in the paper's Table 1. Coordinates support comparison across panels; they do not estimate political distance.

## Study and interpretation

The study uses 41 reports from 2004–2018 containing 578 named occurrences assigned to 117 actors. It constructs sentence-, paragraph- and report-level co-occurrence networks, with paragraphs as the primary unit. Centrality measures describe reported prominence; exponential random graph models examine role-associated sociality, within-role mixing and shared-partner structure.

A co-occurrence indicates shared textual coverage. It does not establish interaction, influence, cooperation or conflict. The working paper retains the qualifications on annotation validity and structural model fit, including the unavailable report-scale full-model estimates.

## Historical source and analysis

The existing [`manuscript/`](manuscript/main.tex) and [`analysis/`](analysis/README.md) directories remain the **Revision 1.4 source and analytical workflow**. They reproduce the earlier paper, not the current Revision 1.6.1 results. Their archived outputs and separately recorded computational extensions are preserved unchanged.

For the historical workflow, use its [analysis instructions](analysis/README.md) and [verification record](analysis/validation/reproduction_checks.json). Existing TeX, Python, R and licensed-font dependencies remain external. The current PDF and figure can be viewed without installing anything.

## Repository contents

| Path | Purpose |
|---|---|
| `paper/Network_of_Peace_Revision_1_6_1.pdf` | Current unpublished working paper |
| `figures/figure_1_actor_network.png` | Exact network visualization from the current paper |
| `paper/Network_of_Peace_Revision_1_4.pdf` | Preserved earlier paper |
| `manuscript/` and `analysis/` | Historical Revision 1.4 source, code, data and recorded extensions |
| `CITATION.cff` | Current citation and author metadata |
| `release_manifest.json` | SHA-256 checksums and version boundaries |
| `THIRD_PARTY_NOTICES.md` | External dependencies and rights information |

## Citation

Kajohnkunchonlathorn, K. (2026). *Network of Peace: Investigating the Co-occurrence Network of Peacekeeping Operations in Liberia* (Revision 1.6.1). Unpublished working paper.

The paper contains the source references, AI-use disclosure and interpretive limitations. It is not a publisher-produced proof or evidence of journal acceptance.

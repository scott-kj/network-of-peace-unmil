"""Regenerate the two main-paper tables from released CSVs or a completed run.

Only Python's standard library is used. Outputs never replace the manuscript.
Default: released expected CSVs -> runs/paper_rebuild/tables.
"""
from pathlib import Path
import argparse
import csv
import hashlib
import json
import math
import re

ROOT = Path(__file__).resolve().parent


def rows(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def tex(value):
    substitutions = {"\\": r"\textbackslash{}", "&": r"\&", "%": r"\%",
                     "$": r"\$", "#": r"\#", "_": r"\_", "{": r"\{",
                     "}": r"\}", "~": r"\textasciitilde{}", "^": r"\textasciicircum{}"}
    return "".join(substitutions.get(ch, ch) for ch in str(value))


def number(value, places=3):
    if value is None or str(value) in {"", "NA", "NaN", "nan"}:
        return "--"
    value = float(value)
    if not math.isfinite(value):
        return r"$-\infty$" if value < 0 else r"$\infty$"
    if abs(value) < 0.5 * 10 ** (-places):
        value = 0.0
    return f"{value:.{places}f}"


def accepted(value):
    return value is True or str(value).lower() == "true"


def table(caption, label, headers, data, spec, note, compact=False):
    start = r"\begin{table}[htbp]\centering"
    if compact:
        start += r"\setlength{\tabcolsep}{3pt}"
    return (start + "\n" + r"\caption{" + caption + r"}\label{" + label + "}\n"
            + r"\begin{tabular}{" + spec + "}\n" + r"\toprule" + "\n"
            + " & ".join(headers) + r" \\" + "\n" + r"\midrule" + "\n"
            + "\n".join(" & ".join(row) + r" \\" for row in data) + "\n"
            + r"\bottomrule\end{tabular}" + "\n"
            + r"\par\vspace{3pt}\begin{minipage}{\linewidth}\footnotesize "
            + note + r"\end{minipage}" + "\n" + r"\end{table}" + "\n")


def parsed_table_cells(text):
    result = []
    for match in re.finditer(r"\\begin\{tabular\}.*?\n(.*?)\\bottomrule\\end\{tabular\}", text, re.S):
        parsed = []
        for line in re.split(r"\\\\\s*", re.sub(r"\\(?:toprule|midrule)\b", "", match[1])):
            if not line.strip():
                continue
            cells = []
            for cell in line.split("&"):
                cell = re.sub(r"\\(?:textbf|mbox|num)\{([^{}]*)\}", r"\1", cell)
                cell = cell.replace("$", "").replace(r"\infty", "∞").replace(r"\,", "")
                cells.append(re.sub(r"\s+", " ", cell).strip())
            parsed.append(cells)
        result.append(parsed)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--results", type=Path, default=ROOT / "expected",
                        help="Directory with collected centrality/coefficients/model_fit/model_status files")
    parser.add_argument("--output", type=Path, default=ROOT / "runs/paper_rebuild/tables")
    parser.add_argument("--compare-manuscript", type=Path, default=ROOT.parent / "manuscript/main.tex")
    args = parser.parse_args()
    source = args.results.resolve()
    destination = args.output.resolve()
    if destination == source or destination == ROOT / "data" or destination == ROOT / "expected":
        raise ValueError("Choose a separate generated-output directory.")
    required = [source / name for name in ("centrality.csv", "coefficients.csv", "model_fit.csv", "model_status.json")]
    centrality = [r for r in rows(required[0]) if r["scale"] == "paragraph"]
    assert len(centrality) == 117 and len({r["actor_id"] for r in centrality}) == 117
    # Preserve the analysis's recorded degree / betweenness / locale-aware name ordering.
    centrality.sort(key=lambda r: int(r["degree_rank"]))
    assert [int(r["degree_rank"]) for r in centrality] == list(range(1, 118))
    coefficients = {(int(r["model"]), r["term"]): r for r in rows(required[1]) if r["scale"] == "paragraph"}
    fits = {int(r["model"]): r for r in rows(required[2]) if r["scale"] == "paragraph"}
    statuses = json.loads(required[3].read_text(encoding="utf-8"))["models"]
    assert set(fits) == {1, 2, 3, 4}, "All four paragraph stages are required for the main ERGM table."
    roles = sorted({r["main_role_cameo"] for r in centrality})
    terms = (["edges"] + [f"nodefactor.main_role_cameo.{role}" for role in roles if role != "GOV"]
             + [f"nodematch.main_role_cameo.{role}" for role in roles] + ["gwesp.fixed.0.3"])

    def label(term):
        if term == "edges":
            return "Edges"
        if term.startswith("nodefactor."):
            return tex(term.rsplit(".", 1)[1]) + " main effect"
        if term.startswith("nodematch."):
            return tex(term.rsplit(".", 1)[1]) + " matching"
        return "GWESP (0.3)"

    def cell(model, term):
        row = coefficients.get((model, term))
        if row is None:
            return "--"
        status = row["parameter_status"]
        if status.startswith("unidentifiable"):
            return "NE"
        if status.startswith("boundary"):
            return number(row["estimate"])
        if status != "finite" or not accepted(statuses[f"paragraph_{model}"].get("numerical_criterion_met")):
            return "--"
        return number(row["estimate"], 2) + (" (" + number(row["std_error"], 2) + ")" if row["std_error"] else "")

    central_rows = [[str(i), tex(r["name"]), r["Mentions"], r["Degree"], number(r["Betweenness"], 2), number(r["Eigenvector"], 3)]
                   for i, r in enumerate(centrality[:20], 1)]
    central_tex = table("Paragraph-network centrality, ranked by degree", "tab:centrality",
                        ["Key", "Actor", "Mentions", "Degree", "Betw.", "Eigen."], central_rows,
                        r"rp{0.40\textwidth}rrrr",
                        r"Keys 1--5 identify the labelled nodes in Fig.~\ref{fig:actor-network}. Betw.: unnormalised betweenness; Eigen.: eigenvector centrality. All measures use binary topology. Ties in degree are ordered by betweenness and name.")
    comparison = [[label(term)] + [cell(model, term) for model in range(1, 5)] for term in terms]
    for criterion in ["AIC", "BIC"]:
        comparison.append([criterion] + [number(fits[m].get(criterion), 1) if accepted(statuses[f"paragraph_{m}"].get("numerical_criterion_met")) else "--" for m in range(1, 5)])
    nobs = ", ".join(number(fits[m].get("BIC_nobs"), 0) for m in range(1, 5))
    model_tex = table("Paragraph-network ERGM sequence", "tab:ergm", ["Term", "Model 1", "Model 2", "Model 3", "Model 4"], comparison,
                      r"p{0.31\textwidth}*{4}{>{\raggedleft\arraybackslash}p{0.145\textwidth}}",
                      r"Finite estimates and standard errors (in parentheses) are rounded to two decimals. GOV is the main-effect reference. NE: singleton matching is non-estimable and omitted; its actor and main effect remain. Infinite boundary estimates have no finite Wald test; -- denotes an absent or unavailable term. AIC/BIC use finite parameter counts. Package BIC observation counts for Models 1--4 are "
                      + nobs + r". Boundary-model criteria describe the limiting likelihood without establishing ordinary regularity or structural fit. Compare within this network only.", compact=True)
    destination.mkdir(parents=True, exist_ok=True)
    products = {"table_1_centrality.tex": central_tex, "table_2_ergm_model_comparison.tex": model_tex}
    for name, text in products.items():
        (destination / name).write_text(text, encoding="utf-8", newline="\n")
    comparison_result = None
    if args.compare_manuscript.exists():
        generated = parsed_table_cells(central_tex + model_tex)
        published = parsed_table_cells(args.compare_manuscript.read_text(encoding="utf-8"))
        comparison_result = {"same_table_cells": generated == published,
                             "cell_count": sum(len(row) for tab in generated for row in tab),
                             "manuscript_sha256": sha(args.compare_manuscript)}
    receipt = {"status": "GENERATED", "source_kind": "released_expected_results" if source == ROOT / "expected" else "new_execution",
               "inputs": {p.name: sha(p) for p in required}, "outputs": {name: sha(destination / name) for name in products},
               "manuscript_comparison": comparison_result,
               "interpretation": "Saved-result table regeneration is distinct from statistical re-estimation. New stochastic fits can differ and do not overwrite the published paper."}
    (destination / "table_verification.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(receipt, indent=2))
    if source == ROOT / "expected" and comparison_result and not comparison_result["same_table_cells"]:
        raise AssertionError("Released expected CSVs do not reproduce all published table cells.")


if __name__ == "__main__":
    main()

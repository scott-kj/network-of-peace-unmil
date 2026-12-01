#!/usr/bin/env python3
"""Compare the immutable paper's displayed tables with archived or regenerated CSVs.
This checks numerical correspondence, not substantive validity. It never edits
the manuscript. New stochastic differences are reported rather than hidden.
"""
import argparse
import csv
import hashlib
import json
import math
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def rows(path):
    with path.open(encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def name(s):
    return s.replace("“", '"').replace("”", '"').replace(r"\&", "&").strip()

def number(s):
    return float(s) if s not in ("", "NA", "NaN") else float("nan")

def display(x, places):
    # The paper suppresses a minus sign when rounding produces zero.
    rounded = round(float(x), places)
    return f"{(0.0 if rounded == 0 else rounded):.{places}f}"

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--results", type=Path, default=ROOT/"analysis/expected")
    ap.add_argument("--paper", type=Path, default=ROOT/"manuscript/main.tex")
    ap.add_argument("--output", type=Path)
    args = ap.parse_args()
    text = args.paper.read_text(encoding="utf-8")
    source = args.results.resolve()
    checks = []
    differences = []

    def record(label, actual, expected, matched=None):
        ok = actual == expected if matched is None else matched
        item = {"check": label, "paper": expected, "analysis": actual, "matches": bool(ok)}
        checks.append(item)
        if not ok:
            differences.append(item)

    def body(label):
        tail = text.split(r"\label{" + label + "}", 1)[1]
        return tail.split(r"\midrule", 1)[1].split(r"\bottomrule", 1)[0]

    central = [r for r in rows(source/"centrality.csv") if r["scale"] == "paragraph"]
    central.sort(key=lambda r: int(r["degree_rank"]))
    table1 = [r.strip() for r in body("tab:centrality").split(r"\\") if r.strip()]
    record("Table 1 row count", len(table1), 20)
    for row in table1:
        cells = [s.strip() for s in row.split("&")]
        rank = int(cells[0])
        saved = central[rank-1]
        record(f"Table 1 rank {rank} actor", name(saved["name"]), name(cells[1]))
        for field, cell, precision in (("Mentions",2,0),("Degree",3,0),("Betweenness",4,2),("Eigenvector",5,3)):
            record(f"Table 1 rank {rank} {field}", display(saved[field],precision), cells[cell])

    coeff = {(r["scale"],int(r["model"]),r["term"]):r for r in rows(source/"coefficients.csv")}
    fits = {(r["scale"],int(r["model"])):r for r in rows(source/"model_fit.csv")}
    table2 = [r.strip() for r in body("tab:ergm").split(r"\\") if r.strip()]
    for row in table2:
        cells = [s.strip() for s in row.split("&")]
        label = cells[0]
        if label in ("AIC","BIC"):
            for stage,cell in enumerate(cells[1:],1):
                saved=fits.get(("paragraph",stage))
                actual=display(saved[label],1) if saved else "unavailable"
                record(f"Table 2 model {stage} {label}",actual,cell)
            continue
        if label == "Edges": term="edges"
        elif label.startswith("GWESP"): term="gwesp.fixed.0.3"
        elif label.endswith(" main effect"): term="nodefactor.main_role_cameo."+label[:3]
        elif label.endswith(" matching"): term="nodematch.main_role_cameo."+label[:3]
        else: raise ValueError(f"Unknown Table 2 label: {label}")
        for stage,cell in enumerate(cells[1:],1):
            saved=coeff.get(("paragraph",stage,term))
            if saved is None:
                actual="--"
            elif saved["parameter_status"]=="unidentifiable_singleton_omitted":
                actual="NE"
                record(f"Table 2 model {stage} {term} unavailable test",
                       (saved["std_error"],saved["p_value"]),("",""))
            elif saved["parameter_status"] in ("boundary_lower","boundary_upper"):
                actual=r"$-\infty$" if saved["parameter_status"]=="boundary_lower" else r"$\infty$"
                record(f"Table 2 model {stage} {term} unavailable test",
                       (saved["std_error"],saved["p_value"]),("",""))
            else:
                actual=display(saved["estimate"],2)+" ("+display(saved["std_error"],2)+")"
            record(f"Table 2 model {stage} {term}",actual,cell)

    # Compare additional reported precision, not only rounded Table 2 cells.
    claims = [
        ("nodefactor.main_role_cameo.IGO","estimate",-0.629,3),
        ("nodefactor.main_role_cameo.IGO","std_error",0.214,3),
        ("nodefactor.main_role_cameo.IGO","p_value",0.003,3),
        ("nodematch.main_role_cameo.CRM","estimate",1.907,3),
        ("nodematch.main_role_cameo.IGO","estimate",1.869,3),
        ("nodematch.main_role_cameo.INS","estimate",1.625,3),
        ("nodematch.main_role_cameo.LEG","estimate",1.148,3),
        ("nodematch.main_role_cameo.MED","estimate",3.997,3),
        ("gwesp.fixed.0.3","estimate",2.670,3),
        ("gwesp.fixed.0.3","std_error",0.192,3),
    ]
    for term,field,reported,precision in claims:
        saved=coeff.get(("paragraph",4,term))
        actual=display(saved[field],precision) if saved else "unavailable"
        expected=display(reported,precision)
        if expected not in text:
            raise ValueError(f"Recorded prose anchor no longer in manuscript: {expected}")
        record(f"Paragraph model 4 prose {term} {field}",actual,expected)
    for field,reported in (("AIC",1249.004),("BIC",1399.102)):
        saved=fits.get(("paragraph",4))
        record(f"Paragraph model 4 prose {field}",display(saved[field],3) if saved else "unavailable",display(reported,3))
    if ("paragraph",4,"gwesp.fixed.0.3") in coeff:
        record("GWESP prose p < .001",number(coeff[("paragraph",4,"gwesp.fixed.0.3")]["p_value"])<.001,True)

    gof_file=source/"gof_comparison.csv"
    gof_available=False
    if gof_file.exists():
        gof=[r for r in rows(gof_file) if r["scale"]=="paragraph"]
        if gof:
            gof_available=True
            record("Paragraph GOF bins outside pointwise 95%",sum(r["outside_pointwise_95"].upper()=="TRUE" for r in gof),6)
            g={(r["statistic"],r["bin"]):r for r in gof}
            for statistic,bin_,field,reported in [
                ("espart","6","observed",20),("espart","6","simulated_max",18),
                ("espart","11","observed",2),("espart","11","simulated_max",1),
                ("deg","0","observed",21),("deg","0","simulated_min",15),("deg","0","simulated_max",88)]:
                if (statistic,bin_) in g:
                    record(f"Paragraph GOF {statistic} {bin_} {field}",number(g[statistic,bin_][field]),reported)
                else:
                    record(f"Paragraph GOF {statistic} {bin_} availability",False,True)
            record("Paragraph GOF mean isolates",display(g["deg","0"]["simulated_mean"],1),"41.6")
    record("Paragraph GOF prose evidence available",gof_available,True)
    receipt={
        "status":"MATCHES_REPORTED_PRECISION" if not differences else "DIFFERENCES_REQUIRE_REVIEW",
        "checks":len(checks),"differences":differences,
        "paper_sha256":sha(args.paper),
        "input_sha256":{p.name:sha(p) for p in sorted(source.glob("*.csv"))},
        "scope":"Both main-paper tables and selected coefficient/GOF prose; no claim of complete prose or scientific validation.",
        "interpretation":"Archived comparisons should match. New stochastic fits may differ; do not replace the paper automatically.",
        "details":checks
    }
    if args.output:
        args.output.parent.mkdir(parents=True,exist_ok=True)
        args.output.write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    print(json.dumps({k:receipt[k] for k in ("status","checks","differences")},ensure_ascii=False))
    return 0 if not differences else 1

if __name__=="__main__":
    raise SystemExit(main())

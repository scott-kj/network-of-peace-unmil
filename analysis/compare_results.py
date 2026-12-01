#!/usr/bin/env python3
"""Compare newly generated CSVs to the archived paper analysis, without selection."""
import argparse,csv,json,math
from pathlib import Path
ROOT=Path(__file__).resolve().parent
KEYS={
"centrality.csv":("scale","actor_id"),
"network_summary.csv":("scale",),
"centralization.csv":("scale","measure"),
"role_mixing.csv":("scale","role_a","role_b"),
"boundary_preflight.csv":("scale","role"),
"coefficients.csv":("scale","model","term"),
"model_fit.csv":("scale","model"),
"gof_comparison.csv":("scale","statistic","bin"),
}
def read(path):
    with path.open(encoding="utf-8-sig",newline="") as f:
        return list(csv.DictReader(f))
def equal(a,b):
    if a==b:return True
    try:
        x,y=float(a),float(b)
        return (math.isnan(x) and math.isnan(y)) or x==y or math.isclose(x,y,rel_tol=1e-10,abs_tol=1e-10)
    except ValueError:return False
def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--run-id",default="reproduction")
    ap.add_argument("--results",type=Path)
    ap.add_argument("--output",type=Path)
    a=ap.parse_args()
    source=a.results or ROOT/"runs"/a.run_id/"analysis"
    differences=[];extensions=[];counts={};skipped=[]
    for filename,keys in KEYS.items():
        new,old=source/filename,ROOT/"expected"/filename
        if not new.exists() or not old.exists():
            skipped.append(filename);continue
        current=read(new);baseline=read(old)
        lookup={tuple(row[k] for k in keys):row for row in baseline}
        assert len(lookup)==len(baseline),filename
        active_scales={r["scale"] for r in current}
        seen=set();checked=0
        for row in current:
            key=tuple(row[k] for k in keys)
            assert key not in seen,(filename,key)
            seen.add(key)
            if key not in lookup:
                extensions.append({"file":filename,"key":key,"reason":"No archived comparison; a new result."});continue
            expected=lookup[key]
            for col,value in expected.items():
                checked+=1
                actual=row.get(col)
                if actual is None or not equal(actual,value):
                    differences.append({"file":filename,"key":key,"column":col,"archived":value,"new":actual})
        for key,row in lookup.items():
            if row["scale"] in active_scales and key not in seen:
                differences.append({"file":filename,"key":key,"reason":"Archived row missing from new run."})
        counts[filename]={"rows":len(current),"cells_checked":checked}
    if not counts:raise SystemExit("No comparable files; run the analysis and diagnostic summary first.")
    result={
        "status":"MATCHES_ARCHIVED_NUMERICS" if not differences else "NUMERICAL_DIFFERENCES_RECORDED",
        "tolerance":{"relative":1e-10,"absolute":1e-10},
        "files":counts,"differences":differences,"new_results_without_baseline":extensions,
        "not_compared":skipped,
        "interpretation":"A match is numerical fidelity, not validation of annotation or fit. New stochastic differences require review. New report Model4 results have no accepted baseline to match.",
    }
    target=a.output or source/"comparison_with_paper_results.json"
    target.parent.mkdir(parents=True,exist_ok=True)
    target.write_text(json.dumps(result,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    print(json.dumps({"status":result["status"],"files":len(counts),"differences":len(differences),"new_rows":len(extensions)}))
    return int(bool(differences))
if __name__=="__main__":raise SystemExit(main())

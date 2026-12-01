#!/usr/bin/env python3
"""Rebuild the paper's networks from frozen accepted occurrence metadata.

Python standard library only. No annotation inference or source text is needed.
Outputs always go to a new analysis/runs/<run-id>/data directory; the frozen
analysis/data directory is read-only to this program.
"""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import csv
from datetime import date, datetime, timezone
import hashlib
from itertools import combinations
import json
from pathlib import Path, PurePosixPath
import re
import sys


ROOT = Path(__file__).resolve().parent
DATA = ROOT / "data"
MANIFEST_SHA256 = "6dc5854cbfacc0df28c2820cd365004b5c716157226707500101b244c3498fec"
SCALES = ("sentence", "paragraph", "report")
YEARS = tuple(range(2004, 2019))


class ValidationError(ValueError):
    """A governed input or reconstructed product failed its contract."""


def require(condition, message):
    if not condition:
        raise ValidationError(message)


def sha256(path):
    with Path(path).open("rb") as stream:
        digest = hashlib.sha256()
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.DictReader(stream)
        fields = reader.fieldnames
        require(fields and len(fields) == len(set(fields)), f"Invalid CSV header: {path.name}")
        rows = list(reader)
    require(all(None not in row and None not in row.values() for row in rows),
            f"Irregular CSV row: {path.name}")
    return fields, rows


def indexed(rows, key, label):
    result = {row[key]: row for row in rows}
    require(len(result) == len(rows) and all(result), f"Missing/duplicate {label} identifier")
    return result


def whole_number(value, label):
    require(re.fullmatch(r"\d+", str(value)) is not None, f"Invalid nonnegative integer: {label}")
    return int(value)


def verify_manifest(directory=DATA):
    manifest_path = directory / "input_manifest.json"
    require(sha256(manifest_path) == MANIFEST_SHA256, "Frozen input manifest hash mismatch")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    require(manifest["schema_version"] == 1 and manifest["reference"] == "GOV"
            and manifest["status"] == "FROZEN_PUBLIC_ANALYTICAL_INPUTS", "Unexpected input policy")
    seen = set()
    for record in manifest["files"]:
        name = record["path"]
        relative = PurePosixPath(name)
        require(not relative.is_absolute() and ".." not in relative.parts and "\\" not in name
                and ":" not in name and name not in seen, "Unsafe or duplicate manifest path")
        seen.add(name)
        target = (directory / name).resolve()
        require(target.is_relative_to(directory.resolve()) and target.is_file(),
                f"Missing or escaped input: {name}")
        require(target.stat().st_size == record["bytes"] and sha256(target) == record["sha256"],
                f"Frozen input hash/size mismatch: {name}")
    required = {"nodes.csv", "main_role_cameo.csv", "occurrences.csv", "reports.csv",
                "canonical_units.json", "source_manifest.csv"}
    required.update(f"adjacency_{scale}.csv" for scale in SCALES)
    require(required <= seen, "Required analysis input missing from manifest")
    return manifest


def project(unit_members, actor_ids):
    """One unit votes once per unordered pair; repeated mentions never multiply it."""
    position = {actor: i for i, actor in enumerate(actor_ids)}
    edges = Counter()
    for members in unit_members.values():
        unique = set(members)
        require(unique <= position.keys(), "Incidence contains an unknown actor")
        edges.update(combinations(sorted(unique, key=position.get), 2))
    matrix = [[0] * len(actor_ids) for _ in actor_ids]
    for (left, right), weight in edges.items():
        i, j = position[left], position[right]
        matrix[i][j] = matrix[j][i] = weight
    return matrix, edges


def load_and_reconstruct():
    manifest = verify_manifest()
    _, nodes = read_csv(DATA / "nodes.csv")
    actors = indexed(nodes, "actor_id", "actor")
    actor_ids = list(actors)
    require(len(actors) == manifest["actors"] == 117, "Actor roster mismatch")
    _, roles = read_csv(DATA / "main_role_cameo.csv")
    role_index = indexed(roles, "actor_id", "role audit")
    require(set(role_index) == set(actors), "Role audit roster mismatch")
    require(all(role_index[a]["main_role_cameo"] == actors[a]["main_role_cameo"]
                and role_index[a]["name"] == actors[a]["name"] for a in actors), "Final role/name mismatch")
    require(dict(Counter(r["main_role_cameo"] for r in nodes)) == manifest["role_counts"],
            "Final role counts mismatch")

    _, report_rows = read_csv(DATA / "reports.csv")
    reports = indexed(report_rows, "report_id", "report")
    require(len(reports) == manifest["reports"] == 41, "Report roster mismatch")
    for report in reports.values():
        parsed = date.fromisoformat(report["report_date"])
        require(parsed.isoformat() == report["report_date"] and parsed.year in YEARS
                and parsed.year == whole_number(report["year"], "report year"), "Invalid report date/year")
    _, sources = read_csv(DATA / "source_manifest.csv")
    included = indexed([r for r in sources if r["status"] == "included"], "report_id", "included source")
    require(set(included) == set(reports), "Included source/report roster mismatch")
    require(all(included[r]["publication_date"] == reports[r]["report_date"] for r in reports),
            "Source/report publication date mismatch")

    units = json.loads((DATA / "canonical_units.json").read_text(encoding="utf-8"))
    paragraphs = indexed(units["paragraphs"], "paragraph_id", "paragraph")
    sentences = indexed(units["sentences"], "sentence_id", "sentence")
    require(len(paragraphs) == manifest["paragraphs"] == 3075, "Paragraph count mismatch")
    require(len(sentences) == manifest["sentences"] == 12198, "Sentence count mismatch")
    sentence_groups = defaultdict(list)
    for paragraph in paragraphs.values():
        report = reports.get(paragraph["report_id"])
        require(report is not None and paragraph["publication_date"] == report["report_date"],
                "Paragraph report/date mismatch")
        require(re.fullmatch(r"[0-9a-f]{64}", paragraph["text_sha256"]) is not None,
                "Invalid paragraph text hash")
    for sentence in sentences.values():
        paragraph = paragraphs.get(sentence["paragraph_id"])
        require(paragraph is not None and sentence["report_id"] == paragraph["report_id"],
                "Sentence nesting mismatch")
        start = whole_number(sentence["start"], "sentence start")
        end = whole_number(sentence["end"], "sentence end")
        require(start < end, "Empty/reversed sentence interval")
        sentence_groups[sentence["paragraph_id"]].append(sentence)
    require(set(sentence_groups) == set(paragraphs), "Paragraph missing its sentence partition")
    for group in sentence_groups.values():
        ordered = sorted(group, key=lambda r: r["start"])
        require(ordered[0]["start"] == 0 and all(a["end"] == b["start"]
                for a, b in zip(ordered, ordered[1:])), "Sentence partition gap/overlap")
    paragraph_counts = Counter(r["report_id"] for r in paragraphs.values())
    require(all(paragraph_counts[r] == whole_number(reports[r]["paragraphs"], "report paragraph count")
                for r in reports), "Report/paragraph counts disagree")

    _, occurrence_rows = read_csv(DATA / "occurrences.csv")
    occurrences = indexed(occurrence_rows, "occurrence_id", "occurrence")
    require(len(occurrences) == manifest["mentions"] == 578, "Occurrence count mismatch")
    metadata = {"sentence": sentences, "paragraph": paragraphs, "report": reports}
    incidence = {scale: {unit: set() for unit in metadata[scale]} for scale in SCALES}
    annual = defaultdict(list)
    for occurrence in occurrences.values():
        actor = occurrence["actor_id"]
        report = reports.get(occurrence["report_id"])
        paragraph = paragraphs.get(occurrence["paragraph_id"])
        sentence = sentences.get(occurrence["sentence_id"])
        require(actor in actors and report is not None and paragraph is not None and sentence is not None,
                "Occurrence references an unknown actor/context")
        require(occurrence["workflow"] == "A" and occurrence["grounding_status"] == "grounded",
                "Occurrence is outside the frozen accepted assisted ledger")
        require(occurrence["report_date"] == report["report_date"]
                and paragraph["report_id"] == sentence["report_id"] == occurrence["report_id"]
                and sentence["paragraph_id"] == occurrence["paragraph_id"], "Occurrence nesting/date mismatch")
        start = whole_number(occurrence["start"], "occurrence start")
        end = whole_number(occurrence["end"], "occurrence end")
        require(sentence["start"] <= start < end <= sentence["end"], "Occurrence outside its sentence")
        require(bool(occurrence["surface"]), "Empty accepted occurrence surface")
        for scale in SCALES:
            incidence[scale][occurrence[f"{scale}_id"]].add(actor)
        annual[actor, int(report["year"])].append(occurrence)
    mentions = Counter(r["actor_id"] for r in occurrences.values())
    require(all(whole_number(actors[a]["Mentions"], "actor mentions") == mentions[a] for a in actors),
            "Actor mention counts disagree with occurrences")

    matrices, edges, summary = {}, {}, {}
    for scale in SCALES:
        matrices[scale], edges[scale] = project(incidence[scale], actor_ids)
        fields, rows = read_csv(DATA / f"adjacency_{scale}.csv")
        require(fields == ["actor_id"] + actor_ids and [r["actor_id"] for r in rows] == actor_ids,
                f"Frozen matrix order mismatch: {scale}")
        for i, row in enumerate(rows):
            for j, actor in enumerate(actor_ids):
                require(whole_number(row[actor], f"{scale} matrix weight") == matrices[scale][i][j],
                        f"Projection mismatch: {scale}, {actor_ids[i]}, {actor}")
        degrees = [sum(weight > 0 for weight in row) for row in matrices[scale]]
        summary[scale] = {"actors": len(actors), "edges": len(edges[scale]), "isolates": degrees.count(0),
                          "occupied_units": sum(bool(m) for m in incidence[scale].values()),
                          "total_units": len(incidence[scale]), "sum_pair_weights": sum(edges[scale].values())}
        require(summary[scale] == manifest["network_summary"][scale], f"Network summary mismatch: {scale}")
    require(edges["sentence"].keys() <= edges["paragraph"].keys() <= edges["report"].keys(),
            "Co-occurrence edge sets are not nested")

    available = Counter(int(r["year"]) for r in reports.values())
    annual_rows = []
    for actor in actor_ids:
        for year in YEARS:
            observed = annual[actor, year]
            report_count = len({r["report_id"] for r in observed})
            annual_rows.append({"actor_id": actor, "name": actors[actor]["name"], "year": year,
                "mentions": len(observed), "sentence_units": len({r["sentence_id"] for r in observed}),
                "paragraph_units": len({r["paragraph_id"] for r in observed}), "reports": report_count,
                "available_reports": available[year],
                "report_proportion": report_count / available[year] if available[year] else None})
    require(len(annual_rows) == 1755 and sum(r["mentions"] for r in annual_rows) == 578,
            "Actor-year count reconstruction failed")
    return manifest, actor_ids, metadata, incidence, matrices, edges, summary, annual_rows


def write_csv(path, fields, rows):
    with path.open("w", encoding="utf-8", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(fields)
        writer.writerows(rows)


def self_test():
    ids = ["A", "B", "C", "D"]
    matrix, edges = project({"first": ["A", "A", "B"], "second": ["A", "B"], "empty": []}, ids)
    require(edges == {("A", "B"): 2} and matrix[0][1] == 2
            and all(matrix[i][i] == 0 for i in range(4)) and matrix[3] == [0] * 4,
            "Duplicate occurrence/isolate projection fixture failed")
    zero, no_edges = project({"empty": []}, ids)
    require(zero == [[0] * 4 for _ in ids] and not no_edges, "Empty-unit fixture failed")
    try:
        project({"invalid": ["X"]}, ids)
    except ValidationError:
        pass
    else:
        raise ValidationError("Unknown-actor fixture failed")
    return {"status": "PASS", "fixtures": ["within-unit deduplication", "between-unit weights",
            "zero diagonal", "retained isolates", "empty units", "unknown-actor rejection"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--run-id", help="New run folder name (letters, digits, underscore, hyphen)")
    mode.add_argument("--check-only", action="store_true", help="Validate/reconstruct without writing files")
    mode.add_argument("--self-test", action="store_true", help="Run small independent projection fixtures")
    args = parser.parse_args()
    if args.self_test:
        print(json.dumps(self_test(), indent=2))
        return
    run_id = args.run_id or datetime.now(timezone.utc).strftime("network_rebuild_%Y%m%dT%H%M%S_%fZ")
    require(re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]{0,79}", run_id) is not None, "Invalid run ID")
    destination = (ROOT / "runs" / run_id / "data").resolve()
    require(destination.is_relative_to((ROOT / "runs").resolve()) and not destination.is_relative_to(DATA.resolve()),
            "Output escaped the runs directory")
    require(args.check_only or not destination.exists(), "Output directory already exists; choose a new run ID")
    manifest, actor_ids, metadata, incidence, matrices, edges, summary, annual = load_and_reconstruct()
    receipt = {"schema_version": 1, "status": "PASS", "input_manifest_sha256": MANIFEST_SHA256,
        "script_sha256": sha256(Path(__file__)), "python_version": sys.version.split()[0],
        "checked_at_utc": datetime.now(timezone.utc).isoformat(), "network_summary": summary,
        "matrix_cells_compared": 3 * 117 * 117, "all_weights_exact": True, "edge_sets_nested": True,
        "within_unit_presence": "Binary; duplicate occurrences do not multiply pair weight.",
        "weight_nesting_notice": "Only edge inclusion is nested; weights need not increase with broader units.",
        "actor_year_rows": len(annual), "actor_year_mention_total": sum(r["mentions"] for r in annual),
        "annual_scope": "Observed occurrence/unit/report counts only; no annual office or role inference.",
        "no_report_year_semantics": "Counts zero and report_proportion blank when available_reports is zero.",
        "source_validation_limit": "Saved acceptance/grounding labels are inherited. Identifier, date and offset nesting are checked, but no source paragraph text is present to revalidate extraction or the semantic correctness of annotations.",
        "products": [], "mode": "check-only" if args.check_only else "rebuild"}
    if not args.check_only:
        destination.mkdir(parents=True, exist_ok=False)
        for scale in SCALES:
            write_csv(destination / f"adjacency_{scale}.csv", ["actor_id"] + actor_ids,
                      ([actor] + row for actor, row in zip(actor_ids, matrices[scale])))
            write_csv(destination / f"binary_adjacency_{scale}.csv", ["actor_id"] + actor_ids,
                      ([actor] + [int(v > 0) for v in row] for actor, row in zip(actor_ids, matrices[scale])))
            write_csv(destination / f"incidence_{scale}.csv", ["unit_id"] + actor_ids,
                      ([unit] + [int(actor in members) for actor in actor_ids]
                       for unit, members in incidence[scale].items()))
            write_csv(destination / f"edges_{scale}.csv", ["actor_id_1", "actor_id_2", "weight"],
                      ([left, right, weight] for (left, right), weight in sorted(edges[scale].items())))
            write_csv(destination / f"units_{scale}.csv", ["unit_id", "report_id", "paragraph_id"],
                      ([unit, row.get("report_id", unit), row.get("paragraph_id", "")]
                       for unit, row in metadata[scale].items()))
        write_csv(destination / "network_summary.csv", ["scale"] + list(summary["sentence"]),
                  ([scale] + list(summary[scale].values()) for scale in SCALES))
        write_csv(destination / "actor_year_counts.csv", list(annual[0]), (list(row.values()) for row in annual))
        for path in sorted(destination.iterdir()):
            receipt["products"].append({"path": path.name, "bytes": path.stat().st_size, "sha256": sha256(path)})
        # Recheck every governed input after reconstruction/output, before certifying the run.
        verify_manifest()
        receipt_path = destination / "network_rebuild_receipt.json"
        receipt_path.write_text(json.dumps(receipt, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(json.dumps({"status": "PASS", "receipt": receipt_path.relative_to(ROOT).as_posix(),
                          "receipt_sha256": sha256(receipt_path), "network_summary": summary}, indent=2))
    else:
        verify_manifest()
        print(json.dumps(receipt, indent=2))


if __name__ == "__main__":
    try:
        main()
    except (ValidationError, OSError, KeyError, ValueError, TypeError) as error:
        print(f"Network rebuild failed: {error}", file=sys.stderr)
        sys.exit(1)

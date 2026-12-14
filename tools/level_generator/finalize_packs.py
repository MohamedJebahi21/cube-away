#!/usr/bin/env python3
"""Merge exported chunks into the shipped campaign and daily packs.

Development tool only. Run after curate_campaign.py and export_pack.gd --balance:
  python3 tools/level_generator/finalize_packs.py campaign out/campaign_*.json
  python3 tools/level_generator/finalize_packs.py daily out/daily_*.json

Balancing heads changes a level's blocked share and waves slightly, so each
level is re-scored against the original 1,000-candidate pool (same formula:
mean of the arrows, blocked-share and waves percentiles) and campaign levels
are re-sorted (4x4 tutorials 1-5 first, then levels 6-100 by score, cut into
worlds of 20).
Daily order stays as curate_campaign.py chose it.
"""
import csv, json, os, sys

ROOT = os.path.dirname(__file__)
OUT = {"campaign": "data/campaign/campaign_levels.json", "daily": "data/daily/daily_levels.json"}
# Tutorials stay first; the other 95 are sorted together so worlds stay in
# score order after re-scoring.
GROUPS = [(0, 5), (5, 100)]


def main(kind, paths):
    pool = [r for r in csv.DictReader(open(os.path.join(ROOT, "analysis/partition_metrics.csv"))) if not r["rejected"]]
    cols = {k: sorted(float(r[c]) for r in pool) for k, c in (("arrows", "arrow_count"), ("blocked", "blocked_share"), ("waves", "wave_count"))}
    pct = lambda k, v: 100.0 * sum(1 for x in cols[k] if x < v) / max(1, len(cols[k]) - 1)
    order = json.load(open(os.path.join(ROOT, "analysis/curation.json")))[kind]
    by_candidate = {}
    for path in paths:
        for level in json.load(open(path))["levels"]:
            by_candidate[level["candidate"]] = level
    missing = [c for c in order if c not in by_candidate]
    if missing:
        raise SystemExit("missing candidates: %s" % missing[:10])
    levels = [by_candidate[c] for c in order]
    for level in levels:
        level["score"] = round((pct("arrows", level["arrow_count"]) + pct("blocked", level["blocked_share"]) + pct("waves", level["waves"])) / 3.0, 2)
        level["blocked_share"] = round(level["blocked_share"], 4)
    if kind == "campaign":
        sorted_levels = []
        for a, b in GROUPS:
            sorted_levels += sorted(levels[a:b], key=lambda l: (l["score"], l["candidate"]))
        levels = sorted_levels
    for index, level in enumerate(levels):
        if kind == "campaign":
            level["world"] = index // 20 + 1
            level["id"] = "w%d-%02d" % (level["world"], index % 20 + 1)
        else:
            level.pop("world", None)
            level["id"] = "d-%03d" % (index + 1)
    sys.path.insert(0, ROOT)
    from curate_campaign import face_key
    seen = {}
    other = "daily" if kind == "campaign" else "campaign"
    other_path = os.path.join(ROOT, "..", "..", OUT[other])
    other_levels = json.load(open(other_path))["levels"] if os.path.exists(other_path) else []
    for level in other_levels + levels:
        by_region = {}
        for region, cells in level["arrows"]:
            by_region.setdefault(region, []).append(cells)
        for region, lines in by_region.items():
            key = face_key(lines)
            if key in seen and seen[key] != (level.get("candidate"), region):
                raise SystemExit("face repeats: candidate %s face %s and %s" % (level.get("candidate"), region, seen[key]))
            seen[key] = (level.get("candidate"), region)
    target = os.path.join(ROOT, "..", "..", OUT[kind])
    os.makedirs(os.path.dirname(target), exist_ok=True)
    with open(target, "w") as f:
        json.dump({"format": 1, "kind": kind, "source": "partition_generator candidates, curated by curate_campaign.py, heads balanced by export_pack.gd --balance", "levels": levels}, f, separators=(",", ":"))
        f.write("\n")
    drops = sum(1 for i in range(1, len(levels)) if levels[i]["score"] < levels[i - 1]["score"] - 5)
    print("%s: %d levels -> %s (%d KB); score drops >5 between neighbours: %d" % (kind, len(levels), OUT[kind], os.path.getsize(target) // 1024, drops))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:])

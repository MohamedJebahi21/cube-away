#!/usr/bin/env python3
"""Offline analysis of candidate JSONL files. Development tool only.

usage: analyze_candidates.py out/partition_*.jsonl [--csv analysis/partition_metrics.csv]

Reports: distinct faces per size after rotation/mirror normalisation, how many
same-size candidate pairs share a face, metric spread per size, correlations,
and the proposed equal-weight score with its five quintile ranges.
"""
import json, sys, csv, itertools, statistics as st
from collections import defaultdict, Counter

args = [a for a in sys.argv[1:] if not a.startswith("--")]
csv_out = None
if "--csv" in sys.argv:
    csv_out = sys.argv[sys.argv.index("--csv") + 1]
    args = [a for a in args if a != csv_out]
rows = []
for path in args:
    for line in open(path):
        line = line.strip()
        if line:
            rows.append(json.loads(line))
print(f"candidates: {len(rows)}  rejected: {sum(1 for r in rows if r['rejections'])}")

SYMS = [lambda x, y, n: (x, y), lambda x, y, n: (n-1-y, x), lambda x, y, n: (n-1-x, n-1-y), lambda x, y, n: (y, n-1-x),
        lambda x, y, n: (n-1-x, y), lambda x, y, n: (x, n-1-y), lambda x, y, n: (y, x), lambda x, y, n: (n-1-y, n-1-x)]

def faces(r):
    n = r["cube_size"]
    by = defaultdict(list)
    for a in r["arrows"]:
        by[a["region"]].append(a["cells"])
    out = []
    for paths in by.values():
        mx = min(c[0] for p in paths for c in p); my = min(c[1] for p in paths for c in p)
        best = None
        for s in SYMS:
            key = tuple(sorted(tuple(s(c[0]-mx, c[1]-my, n) for c in p) for p in paths))
            if best is None or key < best:
                best = key
        out.append(hash(best))
    return out

by_size = defaultdict(list)
for r in rows:
    r["_faces"] = faces(r)
    by_size[r["cube_size"]].append(r)
print("\nsize  candidates  faces  distinct  most-reused  pairs-sharing-a-face")
for n in sorted(by_size):
    rs = by_size[n]
    cnt = Counter(f for r in rs for f in r["_faces"])
    sets = [set(r["_faces"]) for r in rs]
    pairs = list(itertools.combinations(range(len(sets)), 2))
    share = sum(1 for a, b in pairs if sets[a] & sets[b])
    print(f"{n:>4}  {len(rs):>10}  {sum(cnt.values()):>5}  {len(cnt):>8}  {max(cnt.values()):>11}  {share}/{len(pairs)}")

keys = ["arrow_count", "blocked_share", "wave_count", "chain_depth", "avg_choices", "random_blocked_rate", "random_progress_at_fail", "avg_length", "generate_ms"]
print("\nper size: median (min-max)")
for n in sorted(by_size):
    rs = by_size[n]
    parts = []
    for k in ["arrow_count", "blocked_share", "wave_count", "chain_depth"]:
        v = [r[k] for r in rs]
        parts.append(f"{k} {st.median(v):.2f} ({min(v):.2f}-{max(v):.2f})")
    distinct = len({(r["arrow_count"], round(r["blocked_share"], 3), r["wave_count"]) for r in rs})
    print(f"  {n}: " + "; ".join(parts) + f"; distinct metric triples {distinct}")

def corr(a, b):
    ma, mb = st.mean(a), st.mean(b)
    sa = sum((x-ma)**2 for x in a) ** .5; sb = sum((y-mb)**2 for y in b) ** .5
    return sum((x-ma)*(y-mb) for x, y in zip(a, b)) / (sa*sb) if sa and sb else 0
print("\ncorrelations |r|>=0.8:")
for a, b in itertools.combinations(keys[:-1], 2):
    c = corr([r[a] for r in rows], [r[b] for r in rows])
    if abs(c) >= 0.8:
        print(f"  {a} ~ {b}: {c:.2f}")

def pct(values):
    s = sorted(values)
    return [100.0 * sum(1 for x in s if x < v) / max(1, len(s) - 1) for v in values]
ok = [r for r in rows if not r["rejections"]]
pa, pb, pw = pct([r["arrow_count"] for r in ok]), pct([r["blocked_share"] for r in ok]), pct([r["wave_count"] for r in ok])
for r, a, b, w in zip(ok, pa, pb, pw):
    r["score"] = (a + b + w) / 3
ok.sort(key=lambda r: r["score"])
print("\nscore quintiles (world: score, arrows, cube sizes, waves)")
q = len(ok) // 5
for w in range(5):
    part = ok[w*q:(w+1)*q] if w < 4 else ok[4*q:]
    print(f"  {w+1}: {part[0]['score']:.0f}-{part[-1]['score']:.0f}, arrows {min(r['arrow_count'] for r in part)}-{max(r['arrow_count'] for r in part)}, "
          f"cubes {sorted({r['cube_size'] for r in part})}, waves {min(r['wave_count'] for r in part)}-{max(r['wave_count'] for r in part)}")
print(f"distinct scores: {len({round(r['score'], 2) for r in ok})} of {len(ok)}")
gm = [r["generate_ms"] for r in rows]
print(f"build ms: median {st.median(gm):.0f}, max {max(gm)}")
if csv_out:
    cols = ["candidate", "slot", "seed", "cube_size", "score"] + keys[:-1] + ["generate_ms", "mean_length", "depth_bias", "rejected"]
    with open(csv_out, "w", newline="") as f:
        w = csv.writer(f); w.writerow(cols)
        for r in sorted(rows, key=lambda r: r["candidate"]):
            w.writerow([r.get("candidate"), r.get("slot"), r.get("seed"), r["cube_size"], round(r.get("score", -1), 2)] + [round(r[k], 4) if isinstance(r[k], float) else r[k] for k in keys[:-1]]
                       + [r["generate_ms"], r.get("params", {}).get("mean_length"), r.get("params", {}).get("depth_bias"), ";".join(r["rejections"])])
    print("wrote", csv_out)

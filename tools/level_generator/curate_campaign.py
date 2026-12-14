#!/usr/bin/env python3
"""Pick the 100 campaign levels and 366 daily puzzles from the scored pool.

Development tool only. Inputs (from bake_levels.gd --generator partition and
analyze_candidates.py):
  tools/level_generator/out/p_*.jsonl            candidate layouts + metrics
  tools/level_generator/analysis/partition_metrics.csv   scores
Output: tools/level_generator/analysis/curation.json (candidate lists for
export_pack.gd) and a printed summary.

Rules (docs/LEVEL_DIFFICULTY_MODEL.md, section 5, approved 2026-12-14):
- score = mean(percentile(arrows), percentile(blocked share), percentile(waves))
- worlds are the score ranges 0-22, 22-42, 42-58, 58-72, 72+; 20 levels each,
  spread evenly over the world's range, sorted by score
- levels 1-5 are 4x4 tutorials
- no two campaign levels share a face (rotations and mirrors count as equal)
- among candidates close to a target score, the smaller cube wins (bigger taps)
Dailies: 366 unused candidates of 5x5 and up, scores 15-65, every face unused
by the campaign and the other dailies, ordered so two days in a row never use
the same cube size.
"""
import csv, glob, json, os, random, sys

ROOT = os.path.join(os.path.dirname(__file__))
WORLD_UPPER = [22.0, 42.0, 58.0, 72.0, 1000.0]
WORLD_LOWER = [0.0] + WORLD_UPPER[:4]
PER_WORLD = 20
TUTORIALS = 5
DAILY_COUNT = 366
DAILY_SCORE = (15.0, 65.0)
NEAR = 2.0  # score points: candidates this close to a target compete on cube size


def face_key(lines):
    best = None
    for t in range(8):
        mapped = []
        for cells in lines:
            pts = []
            for x, y in cells:
                if t >= 4:
                    x = -x
                for _ in range(t % 4):
                    x, y = -y, x
                pts.append((x, y))
            mapped.append(pts)
        ox = min(p[0] for m in mapped for p in m); oy = min(p[1] for m in mapped for p in m)
        key = "|".join(sorted(";".join("%d,%d" % (x - ox, y - oy) for x, y in m) for m in mapped))
        if best is None or key < best:
            best = key
    return best


def world_of(score):
    w = 1
    while w < 5 and score >= WORLD_UPPER[w - 1]:
        w += 1
    return w


def load():
    scores = {int(r["candidate"]): float(r["score"]) for r in csv.DictReader(open(os.path.join(ROOT, "analysis/partition_metrics.csv")))}
    pool = {}
    for path in glob.glob(os.path.join(ROOT, "out/p_*.jsonl")):
        for line in open(path):
            r = json.loads(line)
            if r["rejections"] or not r["solvable"]:
                continue
            by_region = {}
            for a in r["arrows"]:
                by_region.setdefault(a["region"], []).append(a["cells"])
            keys = [face_key(v) for v in by_region.values()]
            if len(set(keys)) < len(keys):  # two faces of this cube are the same
                continue
            r["faces"] = set(keys)
            r["score"] = scores[r["candidate"]]
            pool[r["candidate"]] = r
    return pool


def pick_spread(cands, count, lo, hi, used_faces):
    """Pick `count` candidates spread evenly over [lo, hi), no shared faces."""
    chosen = []
    taken = set()
    for i in range(count):
        target = lo + (hi - lo) * (i + 0.5) / count
        ok = [c for c in cands if c["candidate"] not in taken and not (c["faces"] & used_faces)]
        if not ok:
            raise SystemExit("ran out of candidates near score %.1f" % target)
        nearest = min(abs(c["score"] - target) for c in ok)
        close = [c for c in ok if abs(c["score"] - target) <= nearest + NEAR]
        best = min(close, key=lambda c: (c["cube_size"], abs(c["score"] - target), c["candidate"]))
        chosen.append(best); taken.add(best["candidate"]); used_faces |= best["faces"]
    return sorted(chosen, key=lambda c: (c["score"], c["candidate"]))


def main():
    pool = load()
    used = set()
    campaign = []
    w1 = [c for c in pool.values() if world_of(c["score"]) == 1]
    tiny = [c for c in w1 if c["cube_size"] == 4]
    tutorials = pick_spread(tiny, TUTORIALS, min(c["score"] for c in tiny), max(c["score"] for c in tiny), used)
    campaign += tutorials
    floor = tutorials[-1]["score"]
    rest1 = [c for c in w1 if c["cube_size"] > 4 and c["score"] >= floor]
    campaign += pick_spread(rest1, PER_WORLD - TUTORIALS, floor, WORLD_UPPER[0], used)
    for w in range(2, 6):
        cands = [c for c in pool.values() if world_of(c["score"]) == w]
        hi = min(WORLD_UPPER[w - 1], max(c["score"] for c in cands) + 0.01)
        campaign += pick_spread(cands, PER_WORLD, WORLD_LOWER[w - 1], hi, used)
    in_campaign = {c["candidate"] for c in campaign}

    daily_pool = [c for c in pool.values() if c["candidate"] not in in_campaign and c["cube_size"] >= 5
                  and DAILY_SCORE[0] <= c["score"] < DAILY_SCORE[1] and not (c["faces"] & used)]
    if len(daily_pool) < DAILY_COUNT:
        raise SystemExit("only %d daily candidates" % len(daily_pool))
    # Spread over the score band, then shuffle so days vary.
    daily_pool.sort(key=lambda c: (c["score"], c["candidate"]))
    step = len(daily_pool) / DAILY_COUNT
    dailies = [daily_pool[int(i * step)] for i in range(DAILY_COUNT)]
    rng = random.Random(20261214)
    rng.shuffle(dailies)
    for i in range(1, len(dailies)):  # no same cube size on consecutive days
        if dailies[i]["cube_size"] == dailies[i - 1]["cube_size"]:
            for j in range(i + 1, len(dailies)):
                if dailies[j]["cube_size"] != dailies[i - 1]["cube_size"] and (i + 1 >= len(dailies) or j == i + 1 or dailies[i]["cube_size"] != dailies[j - 1]["cube_size"]):
                    dailies[i], dailies[j] = dailies[j], dailies[i]
                    break
    faces_all = [f for c in campaign + dailies for f in c["faces"]]
    assert len(faces_all) == len(set(faces_all)), "shared face"
    assert all(campaign[i]["score"] <= campaign[i + 1]["score"] for i in range(len(campaign) - 1))
    same_size_runs = sum(dailies[i]["cube_size"] == dailies[i - 1]["cube_size"] for i in range(1, len(dailies)))

    out = {"campaign": [c["candidate"] for c in campaign], "daily": [c["candidate"] for c in dailies]}
    json.dump(out, open(os.path.join(ROOT, "analysis/curation.json"), "w"), indent=1)
    print("level world cand size arrows waves score")
    for i, c in enumerate(campaign):
        print("%3d %d %4d %2d %3d %2d %5.1f" % (i + 1, i // PER_WORLD + 1, c["candidate"], c["cube_size"], c["arrow_count"], c["wave_count"], c["score"]))
    sizes = {}
    for c in dailies: sizes[c["cube_size"]] = sizes.get(c["cube_size"], 0) + 1
    print("dailies: %d, sizes %s, scores %.1f-%.1f, same-size neighbours %d" % (len(dailies), dict(sorted(sizes.items())), min(c["score"] for c in dailies), max(c["score"] for c in dailies), same_size_runs))


if __name__ == "__main__":
    main()

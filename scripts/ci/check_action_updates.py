#!/usr/bin/env python3
"""List GitHub Actions in .github/workflows that have a newer major version.

Replaces Dependabot so update pull requests never add a bot as a contributor.
Prints a Markdown report and exits 0; writes `outdated=true|false` to
$GITHUB_OUTPUT when it is set. Needs GITHUB_TOKEN for the API (optional locally).
"""
import json, os, re, sys, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
USES = re.compile(r"uses:\s*([\w.-]+/[\w.-]+)@v(\d+)")


def latest_major(repo: str) -> int | None:
    req = urllib.request.Request(f"https://api.github.com/repos/{repo}/releases/latest",
                                 headers={"Accept": "application/vnd.github+json"})
    token = os.environ.get("GITHUB_TOKEN")
    if token:
        req.add_header("Authorization", f"Bearer {token}")
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            tag = json.load(r).get("tag_name", "")
    except Exception as exc:  # network or missing releases: report, don't fail
        print(f"warning: could not check {repo}: {exc}", file=sys.stderr)
        return None
    m = re.match(r"v?(\d+)", tag)
    return int(m.group(1)) if m else None


def main() -> None:
    used: dict[str, dict[int, list[str]]] = {}
    for wf in sorted((ROOT / ".github" / "workflows").glob("*.y*ml")):
        for repo, major in USES.findall(wf.read_text(encoding="utf-8")):
            used.setdefault(repo, {}).setdefault(int(major), []).append(wf.name)
    rows = []
    for repo, majors in sorted(used.items()):
        newest = latest_major(repo)
        for major, files in sorted(majors.items()):
            if newest is not None and newest > major:
                rows.append(f"| `{repo}` | v{major} | v{newest} | {', '.join(sorted(set(files)))} |")
    if rows:
        print("These GitHub Actions have a newer major version:\n")
        print("| Action | Used | Latest | Workflows |\n| --- | --- | --- | --- |")
        print("\n".join(rows))
        print("\nRead each action's release notes, update the `@v` number on a branch, and merge it through a pull request.")
    else:
        print("All GitHub Actions are on their latest major version.")
    out = os.environ.get("GITHUB_OUTPUT")
    if out:
        with open(out, "a", encoding="utf-8") as fh:
            fh.write(f"outdated={'true' if rows else 'false'}\n")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Check Markdown links and referenced file paths in the repository.

Checks every tracked Markdown file for:
  * relative links and images ``[text](path)`` / ``![alt](path)`` / reference
    definitions ``[id]: path`` that point to files or folders that don't exist;
  * ``#anchor`` fragments that don't match a heading in the target Markdown file;
  * repository paths written in inline code, e.g. ``docs/README.md`` or
    ``res://scripts/ui/hud.gd``, that don't exist.

External http(s)/mailto links are not fetched, so the check stays fast and
does not fail on someone else's outage.

Inline-code paths are not checked under ``.agents/`` (generic third-party
skill guides that describe other projects). To allow one intentional
reference to a file that doesn't exist yet, add ``<!-- path-check: ignore -->``
to that line.

Usage: python3 scripts/ci/check_markdown_links.py [--root DIR] [FILES...]
Exits 1 and prints file:line for each problem found.
"""
from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
import unicodedata
from pathlib import Path
from urllib.parse import unquote

# Inline-code paths in these locations are produced at build/run time or live
# outside the repository, so they are not expected to exist in a checkout.
IGNORED_PREFIXES = (
    "build/", ".godot/", "user://", "android/build/", "export/", "/tmp/",
    "~/", "$", "%",
)
# File extensions that make an inline-code token look like a repository path.
PATH_EXTENSIONS = {
    "gd", "gdshader", "tscn", "tres", "cfg", "godot", "md", "py", "json",
    "yml", "yaml", "png", "svg", "jpg", "jpeg", "webp", "ttf", "otf", "txt",
    "csv", "sh", "ps1", "import", "res", "ogg", "wav",
}
# Markdown trees whose inline-code paths describe other projects.
CODE_PATH_EXEMPT_DIRS = (".agents/",)
IGNORE_MARKER = "<!-- path-check: ignore -->"
LINK_RE = re.compile(r"!?\[(?:[^\[\]]|\[[^\]]*\])*\]\(\s*<?([^)\s>]+)>?(?:\s+\"[^\"]*\")?\s*\)")
REF_DEF_RE = re.compile(r"^\s{0,3}\[[^\]]+\]:\s*<?(\S+?)>?(?:\s+.*)?$")
HTML_LINK_RE = re.compile(r"""<(?:a|img)\s[^>]*?(?:href|src)=["']([^"']+)["']""", re.I)
INLINE_CODE_RE = re.compile(r"(?<!`)`([^`\n]+)`(?!`)")
HEADING_RE = re.compile(r"^\s{0,3}(#{1,6})\s+(.*?)\s*#*\s*$")
EXPLICIT_ANCHOR_RE = re.compile(r"""<a\s+(?:name|id)=["']([^"']+)["']""", re.I)
SCHEME_RE = re.compile(r"^[a-zA-Z][a-zA-Z0-9+.-]*:")
FENCE_RE = re.compile(r"^\s{0,3}(```|~~~)")


def tracked_markdown(root: Path) -> list[Path]:
    try:
        out = subprocess.run(
            ["git", "ls-files", "-z", "--", "*.md"], cwd=root, check=True,
            capture_output=True,
        ).stdout.decode()
        return [root / p for p in out.split("\0") if p]
    except (OSError, subprocess.CalledProcessError):
        return sorted(p for p in root.rglob("*.md") if ".git" not in p.parts)


def strip_fences(text: str) -> list[tuple[int, str]]:
    """Return (line_number, line) pairs outside fenced code blocks."""
    lines, in_fence, marker = [], False, ""
    for number, line in enumerate(text.splitlines(), 1):
        m = FENCE_RE.match(line)
        if m:
            if not in_fence:
                in_fence, marker = True, m.group(1)
            elif m.group(1) == marker:
                in_fence = False
            continue
        if not in_fence:
            lines.append((number, line))
    return lines


def github_slug(heading: str) -> str:
    text = re.sub(r"<[^>]+>", "", heading)
    text = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", text)  # keep link text
    text = text.replace("`", "")
    text = unicodedata.normalize("NFKC", text).lower()
    text = re.sub(r"[^\w\- ]", "", text)
    return text.replace(" ", "-")


_anchor_cache: dict[Path, set[str]] = {}


def anchors_for(path: Path) -> set[str]:
    if path not in _anchor_cache:
        seen: dict[str, int] = {}
        anchors: set[str] = set()
        text = path.read_text(encoding="utf-8", errors="replace")
        for _, line in strip_fences(text):
            for explicit in EXPLICIT_ANCHOR_RE.findall(line):
                anchors.add(explicit.lower())
            m = HEADING_RE.match(line)
            if not m:
                continue
            slug = github_slug(m.group(2))
            count = seen.get(slug, 0)
            seen[slug] = count + 1
            anchors.add(slug if count == 0 else f"{slug}-{count}")
        _anchor_cache[path] = anchors
    return _anchor_cache[path]


def check_link(root: Path, md: Path, target: str) -> str | None:
    if not target or SCHEME_RE.match(target) or target.startswith("//"):
        return None  # external, mailto:, res://, etc. handled elsewhere
    path_part, _, fragment = target.partition("#")
    path_part = unquote(path_part.split("?", 1)[0])
    if path_part:
        base = root if path_part.startswith("/") else md.parent
        dest = (base / path_part.lstrip("/")).resolve()
        try:
            dest.relative_to(root)
        except ValueError:
            return f"link points outside the repository: {target}"
        if not dest.exists():
            return f"broken link: {target}"
    else:
        dest = md
    if fragment and dest.is_file() and dest.suffix.lower() == ".md":
        if unquote(fragment).lower() not in anchors_for(dest):
            return f"missing anchor: {target}"
    return None


def looks_like_repo_path(token: str) -> bool:
    if any(ch in token for ch in " *?<>{}|=,;()[]\"'") or "..." in token:
        return False
    if token.startswith(IGNORED_PREFIXES):
        return False
    name = token.rstrip("/").rsplit("/", 1)[-1]
    ext = name.rsplit(".", 1)[-1].lower() if "." in name else ""
    if token.startswith("res://"):
        return True
    # Need a folder separator plus a known extension to avoid matching
    # things like `main.gd` mentioned by bare filename or `v1.2`.
    return "/" in token and ext in PATH_EXTENSIONS


def check_code_path(root: Path, md: Path, token: str) -> str | None:
    token = token.strip()
    if not looks_like_repo_path(token):
        return None
    rel = token[len("res://"):] if token.startswith("res://") else token
    rel = rel.split(":", 1)[0] if re.search(r":\d+$", rel) else rel  # file:line
    if rel.startswith("./"):
        rel = rel[2:]
    if (root / rel).exists() or (md.parent / rel).exists():
        return None
    return f"referenced path not found: {token}"


def check_file(root: Path, md: Path) -> list[str]:
    problems = []
    text = md.read_text(encoding="utf-8", errors="replace")
    rel_md = md.relative_to(root).as_posix()
    for number, line in strip_fences(text):
        targets = LINK_RE.findall(line) + HTML_LINK_RE.findall(line)
        ref = REF_DEF_RE.match(line)
        if ref:
            targets.append(ref.group(1))
        for target in targets:
            problem = check_link(root, md, target)
            if problem:
                problems.append(f"{rel_md}:{number}: {problem}")
        if IGNORE_MARKER in line or rel_md.startswith(CODE_PATH_EXEMPT_DIRS):
            continue
        code_line = LINK_RE.sub("", line)
        for token in INLINE_CODE_RE.findall(code_line):
            problem = check_code_path(root, md, token)
            if problem:
                problems.append(f"{rel_md}:{number}: {problem}")
    return problems


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--root", default=".", help="repository root")
    parser.add_argument("files", nargs="*", help="Markdown files (default: all tracked)")
    args = parser.parse_args()
    root = Path(args.root).resolve()
    files = [Path(f).resolve() for f in args.files] or tracked_markdown(root)
    problems: list[str] = []
    for md in files:
        problems.extend(check_file(root, md))
    for problem in problems:
        print(problem)
        if "GITHUB_ACTIONS" in os.environ:
            loc, _, msg = problem.partition(": ")
            file, _, line = loc.rpartition(":")
            print(f"::error file={file},line={line}::{msg}")
    print(f"Checked {len(files)} Markdown files: {len(problems)} problem(s).")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())

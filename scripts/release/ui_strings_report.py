#!/usr/bin/env python3
"""Inventory the user-facing English strings that still need translating.

    python scripts/release/ui_strings_report.py

Writes build/ui_strings.csv (English source key plus empty locale columns) and
prints a summary. Godot's auto-translation uses the English text as the catalog
key, so generating the catalog does not require touching the scripts. The build
folder is Git-ignored; review the CSV before committing it as a translation
source.
"""

from __future__ import annotations

import csv
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = [
    ROOT / "scripts" / "ui" / "home_menu.gd",
    ROOT / "scripts" / "ui" / "hud.gd",
    ROOT / "scripts" / "ui" / "arrow_hunt_hud.gd",
]
OUTPUT = ROOT / "build" / "ui_strings.csv"

# Matches .text = "..." and "title": "..." literals in the UI scripts.
TEXT_PATTERN = re.compile(r'(?:\.text\s*=\s*|"(?:title|body)"\s*:\s*)"((?:[^"\\]|\\.)*)"')


def main() -> int:
    strings: list[str] = []
    counts: dict[str, int] = {}
    for source in SOURCES:
        if not source.is_file():
            print(f"missing UI source: {source}")
            continue
        text = source.read_text(encoding="utf-8")
        for match in TEXT_PATTERN.finditer(text):
            value = match.group(1)
            if not value.strip() or value.startswith("%") or value.startswith("res://"):
                continue
            counts[value] = counts.get(value, 0) + 1
            if value not in strings:
                strings.append(value)

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with OUTPUT.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.writer(handle)
        writer.writerow(["keys", "en", "fr", "es", "de", "pt_BR"])
        for value in strings:
            writer.writerow([value, value, "", "", "", ""])

    print(f"{len(strings)} unique UI strings across {len(SOURCES)} scripts")
    print(f"catalog written to {OUTPUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

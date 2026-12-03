#!/usr/bin/env python3
"""Check that committed export settings do not contain release credentials."""

import re
import sys
from pathlib import Path

PRESET_PATH = Path(__file__).resolve().parents[2] / "export_presets.cfg"


def main() -> int:
	if not PRESET_PATH.is_file():
		print("ERROR: export_presets.cfg was not found.", file=sys.stderr)
		return 1
	content = PRESET_PATH.read_text(encoding="utf-8")
	values = {}
	for key in ("keystore/release", "keystore/release_user", "keystore/release_password"):
		match = re.search(rf'(?m)^{re.escape(key)}="(.*?)"$', content)
		values[key] = match.group(1) if match else ""
	if any(values.values()):
		print("Release signing credentials are stored in export_presets.cfg. Remove them before committing.", file=sys.stderr)
		return 1
	print("No release secrets are stored in export_presets.cfg.")
	print("Use export_release.py to stage credentials in a temporary project and export the signed AAB.")
	return 0


if __name__ == "__main__":
	sys.exit(main())

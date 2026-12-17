#!/usr/bin/env python3
"""Export a signed Android AAB without writing signing secrets into the project."""

import getpass
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PRESET_NAME = "Android AAB (Release)"
COPY_DIRECTORIES = ("assets", "data", "scenes", "scripts", "shaders", "ui")
COPY_FILES = ("project.godot", "export_presets.cfg", "icon.svg", "icon.svg.import")


def godot_string(value: str) -> str:
	return json.dumps(value, ensure_ascii=False)


def find_godot_binary() -> str | None:
	candidates = [
		os.environ.get("GODOT_BIN"),
		shutil.which("godot"),
		shutil.which("godot4"),
		str(ROOT / "tools" / "godot-4.7.2" / "Godot_v4.7.2-stable_win64_console.exe"),
		str(ROOT / "tools" / "godot-4.7.2" / "Godot_v4.7.2-stable_win64.exe"),
	]
	for candidate in candidates:
		if candidate and Path(candidate).is_file():
			return candidate
		if candidate and shutil.which(candidate):
			return candidate
	return None


def stage_signed_preset(preset_path: Path, keystore_path: Path, alias: str, password: str) -> None:
	content = preset_path.read_text(encoding="utf-8")
	updates = {
		"keystore/release": keystore_path.as_posix(),
		"keystore/release_user": alias,
		"keystore/release_password": password,
	}
	for key, value in updates.items():
		old_line = f'{key}=""'
		new_line = f"{key}={godot_string(value)}"
		if old_line not in content:
			raise RuntimeError(f"Could not find blank release setting {key} in the staged export preset")
		content = content.replace(old_line, new_line, 1)
	preset_path.write_text(content, encoding="utf-8")


def strip_playtest(project_dir: Path) -> None:
	"""Store builds never carry the Playtest page or its level pack."""
	settings = project_dir / "project.godot"
	text = settings.read_text(encoding="utf-8")
	text = text.replace("config/playtest_enabled=true", "config/playtest_enabled=false")
	settings.write_text(text, encoding="utf-8")
	shutil.rmtree(project_dir / "data" / "playtest", ignore_errors=True)


def run_preflight() -> bool:
	result = subprocess.run([sys.executable, str(ROOT / "scripts" / "release" / "preflight.py")], check=False)
	return result.returncode == 0


def copy_project(destination: Path) -> None:
	for filename in COPY_FILES:
		source = ROOT / filename
		if source.is_file():
			shutil.copy2(source, destination / filename)
	for dirname in COPY_DIRECTORIES:
		source = ROOT / dirname
		if source.is_dir():
			shutil.copytree(source, destination / dirname)


def main() -> int:
	if not run_preflight():
		print("Fix the release blockers above before exporting.", file=sys.stderr)
		return 1
	keystore_raw = os.environ.get("ANDROID_RELEASE_KEYSTORE", "").strip()
	alias = os.environ.get("ANDROID_RELEASE_USER", "").strip()
	password = os.environ.get("ANDROID_RELEASE_PASSWORD", "")
	if not keystore_raw and sys.stdin.isatty():
		keystore_raw = input("Upload keystore path: ").strip()
	if not alias and sys.stdin.isatty():
		alias = input("Upload key alias: ").strip()
	if not password and sys.stdin.isatty():
		password = getpass.getpass("Upload key password (hidden): ")
	if not (keystore_raw and alias and password):
		print("Set ANDROID_RELEASE_KEYSTORE, ANDROID_RELEASE_USER, and ANDROID_RELEASE_PASSWORD, or run interactively.", file=sys.stderr)
		return 2

	keystore_path = Path(keystore_raw).expanduser().resolve()
	if not keystore_path.is_file():
		print("Upload keystore file was not found.", file=sys.stderr)
		return 2
	godot = find_godot_binary()
	if not godot:
		print("Godot was not found. Add it to PATH or set GODOT_BIN.", file=sys.stderr)
		return 2

	output_raw = sys.argv[1] if len(sys.argv) > 1 else "build/exit-vector-release.aab"
	output = (ROOT / output_raw).resolve() if not Path(output_raw).is_absolute() else Path(output_raw).resolve()
	output.parent.mkdir(parents=True, exist_ok=True)

	with tempfile.TemporaryDirectory(prefix="exitvector-release-") as temp_name:
		staged_project = Path(temp_name) / "project"
		staged_project.mkdir()
		copy_project(staged_project)
		strip_playtest(staged_project)
		stage_signed_preset(staged_project / "export_presets.cfg", keystore_path, alias, password)
		command = [godot, "--headless", "--path", str(staged_project), "--export-release", PRESET_NAME, str(output)]
		result = subprocess.run(command, check=False)
		if result.returncode != 0:
			return result.returncode
	if not output.is_file():
		print("Godot returned successfully but the AAB was not created.", file=sys.stderr)
		return 1
	print(f"Created signed release bundle: {output}")
	return 0


if __name__ == "__main__":
	sys.exit(main())

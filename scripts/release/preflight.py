#!/usr/bin/env python3
"""Check the release blockers that live in the repository.

    python scripts/release/preflight.py

Exit code 0 means every repository-side check passed. Signing material and the
public privacy policy are supplied by the publisher, so a missing policy URL is
reported as a blocker rather than invented here. Never prints secret values.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "project.godot"
PRESETS = ROOT / "export_presets.cfg"

failures: list[str] = []
notes: list[str] = []


def fail(message: str) -> None:
    failures.append(message)


def read(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8")
    except OSError as error:
        fail(f"cannot read {path.name}: {error}")
        return ""


def check_privacy_policy() -> None:
    text = read(PROJECT)
    match = re.search(r'^config/privacy_policy_url="(.*)"$', text, re.MULTILINE)
    url = match.group(1).strip() if match else ""
    if not url.startswith("https://"):
        fail(
            "application/config/privacy_policy_url is empty or not HTTPS; "
            "the in-app policy button stays disabled until it is set"
        )
        return
    notes.append(f"privacy policy URL: {url}")


def check_playtest_disabled() -> None:
    """Playtest stays on for debug builds and must never reach a store build.

    The setting may stay true in the tracked project so testers' debug APKs
    keep the page. Release builds are covered twice: the page is gated on
    OS.is_debug_build(), and the release exporter strips the setting and the
    playtest pack from its staged copy.
    """
    menu = read(ROOT / "scripts" / "ui" / "home_menu.gd")
    gate = re.search(r"static func _playtest_enabled\(\) -> bool:\s*return OS\.is_debug_build\(\)", menu)
    if not gate:
        fail("the Playtest page is not gated on OS.is_debug_build() in scripts/ui/home_menu.gd")
    exporter = read(ROOT / "scripts" / "release" / "export_release.py")
    if "strip_playtest(staged_project)" not in exporter:
        fail("scripts/release/export_release.py no longer strips Playtest from the release copy")
    if gate and "strip_playtest(staged_project)" in exporter:
        notes.append("playtest page: debug builds only, stripped from release exports")


def check_back_button() -> None:
    text = read(PROJECT)
    if not re.search(r"^config/quit_on_go_back=false$", text, re.MULTILINE):
        fail("application/config/quit_on_go_back is not false; Android Back would quit the app from every screen")
        return
    notes.append("Android Back handled by the game (quit_on_go_back=false)")


def preset_block(text: str, name: str) -> str:
    pattern = re.compile(r'\[preset\.\d+\]\s*name="' + re.escape(name) + r'".*?(?=\n\[preset\.\d+\]|\Z)', re.DOTALL)
    match = pattern.search(text)
    return match.group(0) if match else ""


def check_release_preset() -> None:
    text = read(PRESETS)
    block = preset_block(text, "Android AAB (Release)")
    if not block:
        fail("the Android AAB (Release) preset is missing")
        return
    if 'gradle_build/export_format=1' not in block:
        fail("the release preset is not configured to export an AAB")
    if "architectures/arm64-v8a=true" not in block:
        fail("the release preset does not ship arm64-v8a")
    if "architectures/x86_64=true" in block:
        fail("the release preset still ships the emulator-only x86_64 ABI")
    if "package/signed=true" not in block:
        fail("the release preset is not marked as signed")
    version_code = re.search(r"^version/code=(\d+)$", block, re.MULTILINE)
    version_name = re.search(r'^version/name="([^"]+)"$', block, re.MULTILINE)
    if not version_code or int(version_code.group(1)) < 1:
        fail("version/code must be a positive integer")
    else:
        notes.append(f"version {version_name.group(1) if version_name else '?'} (code {version_code.group(1)})")
    for field in ("keystore/release", "keystore/release_user", "keystore/release_password"):
        match = re.search(rf'^{re.escape(field)}="(.*)"$', block, re.MULTILINE)
        if match and match.group(1):
            fail(f"{field} is stored in the tracked preset; use scripts/release/export_release.py")

    apk_block = preset_block(text, "Android APK (Debug)")
    if not apk_block:
        fail("the Android APK (Debug) preset is missing")
        return
    apk_code = re.search(r"^version/code=(\d+)$", apk_block, re.MULTILINE)
    apk_name = re.search(r'^version/name="([^"]+)"$', apk_block, re.MULTILINE)
    if version_code and apk_code and version_code.group(1) != apk_code.group(1):
        fail("Android APK (Debug) version/code does not match Android AAB (Release)")
    if version_name and apk_name and version_name.group(1) != apk_name.group(1):
        fail("Android APK (Debug) version/name does not match Android AAB (Release)")


def check_level_packs() -> None:
    """The campaign and dailies ship as fixed packs; the phone never generates."""
    import json
    for rel, expected in (("data/campaign/campaign_levels.json", 100), ("data/daily/daily_levels.json", 366)):
        try:
            data = json.loads((ROOT / rel).read_text(encoding="utf-8"))
        except (OSError, ValueError) as error:
            fail(f"{rel} is missing or invalid: {error}")
            continue
        count = len(data.get("levels", []))
        if data.get("format") != 1 or count != expected:
            fail(f"{rel} should hold {expected} format-1 levels, found {count}")
        else:
            notes.append(f"{rel}: {count} levels")
    text = read(PRESETS)
    block = preset_block(text, "Android AAB (Release)")
    if block and 'include_filter="data/*.json"' not in block:
        fail("the release preset does not include data/*.json, so the level packs would be missing")


def check_assets() -> None:
    required = [
        "assets/android/launcher_192.png",
        "assets/android/adaptive_foreground_432.png",
        "assets/android/adaptive_background_432.png",
        "assets/store/play_icon_512.png",
        "assets/store/feature_graphic_1024x500.png",
    ]
    for relative in required:
        if not (ROOT / relative).is_file():
            fail(f"missing store asset: {relative}")


def main() -> int:
    check_privacy_policy()
    check_playtest_disabled()
    check_back_button()
    check_release_preset()
    check_level_packs()
    check_assets()
    for note in notes:
        print(f"ok   {note}")
    for failure in failures:
        print(f"FAIL {failure}")
    if failures:
        print(f"\n{len(failures)} release blocker(s) remain.")
        return 1
    print("\nAll repository-side release checks passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

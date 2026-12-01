#!/usr/bin/env python3
"""
Release signing configuration utility for Cube Away.
Safely configures, validates, or clears Android keystore credentials in export_presets.cfg.
Supports injection from environment variables (ideal for CI/CD) or CLI arguments.
"""

import argparse
import os
import re
import sys
from pathlib import Path

CONFIG_PATH = Path("export_presets.cfg")

def read_config(path: Path) -> str:
    if not path.exists():
        print(f"ERROR: {path} not found.", file=sys.stderr)
        sys.exit(1)
    return path.read_text(encoding="utf-8")

def write_config(path: Path, content: str) -> None:
    path.write_text(content, encoding="utf-8")

def get_preset_section(content: str, preset_name: str = "Android AAB (Release)") -> str:
    pattern = rf'(\[preset\.\d+\.options\][^\[]*?name="{re.escape(preset_name)}"[^\[]*)'
    # Actually preset name is in [preset.X], options are in [preset.X.options]
    return pattern

def set_keystore_values(content: str, keystore: str, user: str, password: str) -> str:
    # Update keystore values for preset.0 (Android AAB Release)
    # Match keystore/release fields
    content = re.sub(r'keystore/release=".*?"', f'keystore/release="{keystore}"', content)
    content = re.sub(r'keystore/release_user=".*?"', f'keystore/release_user="{user}"', content)
    content = re.sub(r'keystore/release_password=".*?"', f'keystore/release_password="{password}"', content)
    return content

def validate_config(content: str) -> bool:
    m_keystore = re.search(r'keystore/release="(.*?)"', content)
    m_user = re.search(r'keystore/release_user="(.*?)"', content)
    m_pass = re.search(r'keystore/release_password="(.*?)"', content)

    keystore = m_keystore.group(1) if m_keystore else ""
    user = m_user.group(1) if m_user else ""
    has_pass = bool(m_pass.group(1)) if m_pass else False

    print("=== Release Signing Status ===")
    print(f"  Keystore path:     {keystore if keystore else '[NOT SET]'}")
    print(f"  Release alias:     {user if user else '[NOT SET]'}")
    print(f"  Release password:  {'[SET - ' + str(len(m_pass.group(1))) + ' chars]' if has_pass else '[NOT SET]'}")

    if not keystore or not user or not has_pass:
        print("\nStatus: INCOMPLETE - Godot release export will fail until signing credentials are configured.")
        return False

    if not os.path.exists(keystore) and not keystore.startswith("res://"):
        print(f"\nWARNING: Keystore file does not exist on disk at path: {keystore}")
        return False

    print("\nStatus: READY - Keystore file found and credentials configured.")
    return True

def main():
    parser = argparse.ArgumentParser(description="Configure or validate Android release signing for Cube Away.")
    parser.add_argument("--keystore", help="Path to release .keystore or .jks file")
    parser.add_argument("--alias", help="Keystore alias/user")
    parser.add_argument("--password", help="Keystore password")
    parser.add_argument("--validate", action="store_true", help="Validate current signing configuration")
    parser.add_argument("--clear", action="store_true", help="Clear all credentials in export_presets.cfg")

    args = parser.parse_args()

    content = read_config(CONFIG_PATH)

    if args.clear:
        new_content = set_keystore_values(content, "", "", "")
        write_config(CONFIG_PATH, new_content)
        print("Cleared release keystore credentials from export_presets.cfg.")
        sys.exit(0)

    if args.validate:
        is_ready = validate_config(content)
        sys.exit(0 if is_ready else 1)

    # Check CLI or ENV
    keystore = args.keystore or os.environ.get("ANDROID_RELEASE_KEYSTORE", "")
    alias = args.alias or os.environ.get("ANDROID_RELEASE_USER", "")
    password = args.password or os.environ.get("ANDROID_RELEASE_PASSWORD", "")

    if not (keystore and alias and password):
        print("Usage error: Must supply --keystore, --alias, --password or set environment variables:")
        print("  ANDROID_RELEASE_KEYSTORE, ANDROID_RELEASE_USER, ANDROID_RELEASE_PASSWORD")
        print("Or use --validate to check current status, or --clear to wipe stored values.")
        sys.exit(1)

    new_content = set_keystore_values(content, keystore, alias, password)
    write_config(CONFIG_PATH, new_content)
    print("Successfully updated release signing credentials in export_presets.cfg.")

if __name__ == "__main__":
    main()

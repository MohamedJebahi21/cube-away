# Troubleshooting

## Godot not found

Install or restore the pinned Godot 4.7.2 executable, add its directory to PATH or set `GODOT_PATH`, then run `godot --version`. Do not use desktop test results as a substitute for this check.

## Python not found

Install a supported Python 3.9+ interpreter and ensure `py -3` or `python` resolves it. Then validate custom skills with `quick_validate.py` and rerun any project scripts that require Python.

## Android export fails

Confirm export templates match the Godot binary; confirm `ANDROID_HOME`/`ANDROID_SDK_ROOT`, platform-tools, the required platform and build-tools, and a compatible JDK. Run `adb devices` and inspect the first export error before changing presets. Keep release secrets external.

## MCP does not connect

Install the OREBRON Windows binary and project addon, enable the addon, launch the editor, and run `godot-mcp config --project <absolute-path>`. Use the generated configuration verbatim. Check the localhost bridge port and `.godot/godot_mcp/bridge.json`; do not hand-edit guessed properties.

## Skill discovery

Use repository-local `.agents/skills` for portable project context. If a managed global directory rejects writes, do not delete or alter existing skills; keep the project-local installation and configure a clientâ€™s native project skill path if needed.

## Phase 2 findings — 2026-12-12

### Godot profile and export templates

A disposable profile at `artifacts/godot-appdata` contains the matching `4.7.2.stable` templates and editor settings `export/android/android_sdk_path` and `export/android/java_sdk_path`. This avoided changing the normal user profile. The Godot editor loaded the project successfully.

### SDK binary access

The SDK directory inventory is visible, but direct access to `platform-tools\adb.exe` and `build-tools\37.0.0\apksigner.bat` is denied or reports the path unavailable in this execution context. Godot therefore fails the Android export preflight even though the SDK root and version directories exist. Resolve the Windows ACL/profile access issue, then rerun `adb version`, `adb devices`, and the debug export.

### OREBRON MCP

The official repository has no published GitHub release assets. Its source-build command requires Go, which is not installed. Do not download an unverified binary or claim MCP startup; install a future official Windows release or an approved Go toolchain, then copy the official addon and run the documented `godot-mcp config` command.

## Phase 3 findings — 2026-12-13

### Android SDK files exist but cannot execute

`dir` confirms `adb.exe`, `apksigner.bat`, and `sdkmanager.bat` at the requested paths. Direct PowerShell and correctly quoted `cmd.exe` invocation return `Access is denied`. This is a file-level access/execution restriction in the current environment, not a missing component or PATH problem. Do not recursively change permissions; resolve the specific Windows access policy or SDK installation ownership issue, then rerun the direct commands.

### OREBRON MCP is built and connected

The official GitHub repository has no release assets, so Go 1.27.4 was downloaded from `go.dev`, SHA-256 verified, and used to build `tools/godot-mcp.exe`. The official addon is enabled in `project.godot`. A real official-SDK `project_info` call succeeded against Exit Vector, including a connected visible editor check.

### Codex project configuration

Official Codex documentation supports project-scoped `.codex/config.toml`. Exit Vector now contains that configuration with the absolute OREBRON command and Godot path. The protected user-level config and unavailable CLI were intentionally not guessed or overwritten.

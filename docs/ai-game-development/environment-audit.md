# Environment audit

**Audit date:** 2026-12-12
**Project:** Exit Vector (`F:\My Own Games\cube away`)
**Audit scope:** local Windows desktop, repository configuration, Agent Skills, Godot/Android prerequisites.

## Results

| Area | Status | Evidence |
|---|---|---|
| Active project instructions | SUCCESS | Root `AGENTS.md`, `GEMINI.md`, and `.cursor/rules/cube-away.mdc` inspected. |
| Git | SUCCESS | `C:\Program Files\Git\cmd\git.exe`, Git 2.56.1.windows.1; working tree clean at audit start. |
| Node.js/npm | SUCCESS | Node v26.14.0; npm 11.21.3 reported by installer. |
| Python | BLOCKED | `python.exe` resolves to WindowsApps but no installed Python was available; `py -3` also reported “No installed Python found”. |
| Godot | BLOCKED | No `godot.exe`, `Godot.exe`, `godot4`, or `godot_console.exe` found on PATH/common install roots. Project declares Godot 4.7/Mobile and docs identify 4.7.2. |
| Android SDK | PARTIALLY COMPLETED | `C:\Users\DELL\AppData\Local\Android\Sdk` exists. Platform-tools/SDK component verification could not complete because the audit process timed out before listing all components. |
| ADB | BLOCKED | `adb.exe` was not found on PATH. |
| Java/JDK | PARTIALLY COMPLETED | Java and javac shims are present under `C:\Program Files\Common Files\Oracle\Java\javapath`; version output was not captured before the audit command timed out. |
| Android Studio | NOT COMPLETED | `C:\Program Files\Android` exists, but Android Studio was not found at the checked standard path. |
| Godot export templates | BLOCKED | No Godot executable was available to query or export with; templates were not verified. |
| Agent Skills | SUCCESS | 20 relevant upstream skills installed into repository-local `.agents/skills`; global installation was rejected by managed-directory permissions. |
| MCP integration | PARTIALLY COMPLETED | OREBRON/godot-mcp selected after comparing official repositories; binary/plugin/client connection not verified because Godot is unavailable. |

## Existing agent conventions

The project already supports root `AGENTS.md`, a short `GEMINI.md` pointer, and a Cursor always-on rule. The upstream Agent Skills standard is plain `SKILL.md` directories; repository-local `.agents/skills` is portable and does not overwrite the existing user-managed skill directory.

## Safety notes

No credentials, user data, production project files, or existing configuration files were overwritten. The requested upstream global install attempted only to create missing skill directories and failed with EPERM; the successful installation was redirected to this repository.

## Phase 2 verification addendum � 2026-12-12

| Area | Status | Current evidence |
|---|---|---|
| Godot 4.7.2 | SUCCESS | `F:\My Own Games\cube away\tools\godot-4.7.2\Godot_v4.7.2-stable_win64.exe`; reported `4.7.2.stable.official.ed1daf0bf`. The downloaded archive SHA-256 is `731980F9608D61333E5BAF54A2EF17210ACC7A538446C0CB9969F002ACA1E953`. |
| Godot editor/project load | SUCCESS | `Godot_v4.7.2-stable_win64_console.exe --headless --editor --path "F:\My Own Games\cube away" --quit` exited 0. |
| JDK | SUCCESS | `C:\Program Files\Java\jdk-21.0.12`; direct `java`/`javac` probes reported 21.0.12 LTS. Oracle `javapath` shims were not used. |
| Android SDK inventory | PARTIALLY COMPLETED | Root exists at `C:\Users\DELL\AppData\Local\Android\Sdk`; directories include platform-tools, build-tools 34/35/36/37, platforms android-34/android-35/android-35-2/android-36/android-36.1, cmdline-tools/latest, and licenses. Binary access from this execution context was denied or returned not found. |
| ADB/device | BLOCKED | `adb.exe` could not be executed or read from the SDK path; no device result is claimed. |
| Export templates | SUCCESS | `F:\My Own Games\cube away\tools\godot-4.7.2\Godot_v4.7.2-stable_export_templates.tpz`, SHA-256 `F298490B8D44D934BE425A5A65A51BF15F422428B229A06A6E11D9FFEA248011`; installed in the disposable profile as version `4.7.2.stable` with 35 files. |
| Full automated tests | SUCCESS | Exact command and redirected `APPDATA` are recorded in the workflow addendum; exit code 0 and all listed suites passed. |
| APK export | BLOCKED | Godot reached the export preset but reported missing `adb` and `apksigner`; no APK was created. |
| MCP | BLOCKED | OREBRON repository setup was inspected. Its GitHub Releases page has no published releases; the documented source-build route requires Go, which is not installed. No local MCP registration server is exposed in this session. |
| Physical device/TalkBack/performance | NOT COMPLETED | No APK/device was available; no mobile claims are made. |

The local Godot runtime cache is ignored by `.gitignore`; no gameplay source was changed.

## Phase 3 outcome � 2026-12-13

Desktop Godot, matching templates, JDK, all 25 project-local skills, the official OREBRON source build, addon, project-scoped Codex configuration, and real MCP project inspection are verified. Android export and ADB remain blocked because the exact SDK executables exist but return `Access is denied` when accessed/executed by this environment. No physical-device claim is made.

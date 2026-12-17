# Android toolchain

## Current project settings

`export_presets.cfg` contains:

- `Android APK (Debug)` â€” `build/exit-vector-debug.apk`, arm64-v8a and x86_64, unsigned debug preset.
- `Android AAB (Release)` â€” `build/exit-vector-release.aab`, Gradle build, arm64-v8a, min SDK 24, target SDK 36, version 0.2.0/code 2, signing fields intentionally blank.
- Package ID: `com.mohamedjebahi.exitvector`.

## Detected machine state

The Android SDK root exists at `C:\Users\DELL\AppData\Local\Android\Sdk`, but `adb.exe` was not on PATH and all component/version checks were not completed. Java launcher/compiler shims were present, but their versions were not captured. No Godot executable or export templates were detected.

Therefore Android export, installation, log collection, and device verification are **BLOCKED**, not passed.

## Reusable workflow once prerequisites exist

```powershell
godot --version
adb version
adb devices
godot --headless --path . --export-debug "Android APK (Debug)" build/exit-vector-debug.apk
adb install -r build/exit-vector-debug.apk
adb logcat -c
adb logcat
```

Use the exact preset name shown in the installed Godot export dialog if it differs. For release distribution, use `python scripts/release/export_release.py` with an external keystore and local secret staging; never put passwords in presets, command arguments, source, or chat. Then export the signed AAB and verify the file with the release preflight/checklist.

## Phase 2 verification addendum — 2026-12-12

Godot 4.7.2 is installed locally at `F:\My Own Games\cube away\tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe` and reports `4.7.2.stable.official.ed1daf0bf`. The official archive SHA-256 is `731980F9608D61333E5BAF54A2EF17210ACC7A538446C0CB9969F002ACA1E953`. JDK 21.0.12 is at `C:\Program Files\Java\jdk-21.0.12`. The SDK root is `C:\Users\DELL\AppData\Local\Android\Sdk`; directory inventory showed platform-tools, build-tools 34.0.0/35.0.0/36.0.0/37.0.0, platforms android-34/android-35/android-35-2/android-36/android-36.1, cmdline-tools/latest, and licenses.

The matching templates archive is `F:\My Own Games\cube away\tools\godot-4.7.2\Godot_v4.7.2-stable_export_templates.tpz`, SHA-256 `F298490B8D44D934BE425A5A65A51BF15F422428B229A06A6E11D9FFEA248011`; it was installed to the disposable `APPDATA` profile at version `4.7.2.stable` with 35 files.

The exact full test command was:

```powershell
$env:APPDATA='F:\My Own Games\cube away\artifacts\godot-appdata'
$env:JAVA_HOME='C:\Program Files\Java\jdk-21.0.12'
$env:ANDROID_HOME='C:\Users\DELL\AppData\Local\Android\Sdk'
$env:ANDROID_SDK_ROOT=$env:ANDROID_HOME
& 'F:\My Own Games\cube away\tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe' --headless --path 'F:\My Own Games\cube away' --script res://tests/run_tests.gd
```

It exited 0; all puzzle, campaign, Arrow Hunt, combo, mastery-rating, player-record, and faceted-shapes tests passed. Redirected `APPDATA` was necessary because the default profile caused persistence access failures in this execution context.

The attempted debug export was:

```powershell
Godot_v4.7.2-stable_win64_console.exe --headless --path 'F:\My Own Games\cube away' --export-debug 'Android APK (Debug)' 'F:\My Own Games\cube away\build\exit-vector-debug.apk'
```

Using the disposable profile, it exited 1 with `Unable to find the 'apksigner' tool` and missing `platform-tools' adb`/`build-tools' apksigner` configuration errors. No APK was created. Direct access to those SDK binaries was denied/not found from the current execution context, so ADB/device installation and runtime logs are **BLOCKED**. Release signing was not attempted.

## Phase 3 outcome — 2026-12-13

The exact SDK files exist: `platform-tools\adb.exe` (8,273,560 bytes), `build-tools\36.0.0\apksigner.bat` (3,233 bytes), and `cmdline-tools\latest\bin\sdkmanager.bat` (2,781 bytes). Directory enumeration succeeds, but direct access/execution returns `Access is denied` for all three. No recursive permissions were changed and no component was reinstalled.

Godot reached the existing `Android APK (Debug)` preset but exited 1 because it could not resolve `adb` or `apksigner`; `build/exit-vector-debug.apk` was not created. ADB/device installation, logcat, package inspection, architecture inspection, and physical-device testing remain blocked.

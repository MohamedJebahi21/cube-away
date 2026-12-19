# Exit Vector Android Release Signing Guide

This guide walks through generating a secure Android release keystore, configuring Godot's export preset, and building a production-ready signed Android App Bundle (`.aab`) for the Google Play Store.

---

## 1. Keystore Security Rules

- **Never commit your `.keystore` or `.jks` file into version control.** The project `.gitignore` is already configured to ignore `*.keystore` and `*.jks`.
- **Never commit passwords or private aliases into git.** Keep them in a password manager or CI secret storage.
- **Keep the `.keystore` outside the repository** and keep a secure offline backup of it and its passwords. If you lose this key before enrolling in Google Play App Signing, you will not be able to update your app on Google Play.

---

## 2. Generating a Release Keystore

Run Java's `keytool` (included with Android Studio and OpenJDK) in your terminal or PowerShell.

### Windows (PowerShell)
```powershell
keytool -v -genkeypair `
  -keystore release.keystore `
  -alias exitvector `
  -keyalg RSA `
  -keysize 2048 `
  -validity 10000 `
  -storetype JKS
```

### macOS / Linux (Bash)
```bash
keytool -v -genkeypair \
  -keystore release.keystore \
  -alias exitvector \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -storetype JKS
```

When prompted:
1. Enter a strong keystore password (at least 12 characters).
2. Enter your name, organization, city, and 2-letter country code.
3. Confirm with `yes`.
4. Store the resulting `release.keystore` outside the project and back it up securely.

---

## 3. Exporting without storing credentials in the repository

The tracked `export_presets.cfg` intentionally keeps the three release signing fields blank. Do not pass a password as a command-line argument or save it in the tracked preset. `scripts/release/export_release.py` copies the runtime project to a temporary directory, fills the preset only in that copy, and removes the temporary project after export.

Run interactively; the password prompt is hidden:

```powershell
python scripts/release/export_release.py
```

The script first runs `scripts/release/preflight.py` and stops if any blocker is found. It then asks for the upload keystore path, key alias, and password, and removes the Playtest page and its level pack from the staged copy, so the store build never contains them. It requires Godot on `PATH` (or `GODOT_BIN`), the Android export template, Android SDK, and a keystore kept outside version control. An optional output path can be supplied as the first argument.

For CI, set `ANDROID_RELEASE_KEYSTORE`, `ANDROID_RELEASE_USER`, and `ANDROID_RELEASE_PASSWORD` in the CI secret store, then run the same script. Never echo those variables in logs. `scripts/release/configure_signing.py` only checks that the tracked preset contains no credentials.

---

## 4. Exporting the Signed Release AAB

Run the temporary-project exporter. It prompts for the upload key password without echoing it and writes the credentials only into the temporary staged preset:

```powershell
python scripts/release/export_release.py
```

An optional first argument changes the output path. Godot, the Android export template, and Android SDK still need to be installed and configured.

---

## 5. Verification & Testing

Before uploading to Google Play Console:

1. **Verify signature using `bundletool` or `jarsigner`:**
   ```bash
   jarsigner -verify -verbose -certs build/exit-vector-release.aab
   ```
2. **Test on a physical device using `bundletool`:**
   Generate universal test APK from the bundle and install:
   ```bash
   bundletool build-apks --bundle=build/exit-vector-release.aab --output=build/exit-vector.apks --mode=universal
   bundletool install-apks --apks=build/exit-vector.apks
   ```
3. **Google Play Console Release Checklist:**
   - Enrol in **Google Play App Signing** (recommended: let Google manage the app signing key, use your keystore as upload key).
   - Set up an **Internal Testing** track first to verify installation on physical Android devices.
   - Verify minimum Android version support (Android 7.0 / API 24) and target API 36 for new mobile apps at the time this guide was updated; check Play's current requirement before submission.

---

## Stable signing for GitHub test APKs

The **Release Android APK** workflow signs test APKs with a debug key. Without a saved key it makes a new one on every run. Android then refuses to install a new release over the old one (*App not installed* / *package conflicts*), and testers must uninstall, which loses their progress.

To keep one test key for every release, save it once as a repository secret. This key is only for GitHub test builds. Never use it for Google Play; that uses the upload key above.

1. Create the key (PowerShell, from any folder outside the repository):
   ```powershell
   keytool -genkeypair -v -keystore tester.keystore -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Exit Vector Test,O=MohamedJebahi,C=TN"
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\tester.keystore")) | Set-Clipboard
   ```
2. On GitHub open **Settings → Secrets and variables → Actions → New repository secret**. Name it `TESTER_KEYSTORE_BASE64` and paste the clipboard as the value.
3. Keep `tester.keystore` in a safe place outside the repository.

The next release uses this key, and later releases install over it. Phones that already have a build signed with a different key need one last uninstall.

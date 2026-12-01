# Android Release Signing Guide for Cube Away

This guide walks through generating a secure Android release keystore, configuring Godot's export preset, and building a production-ready signed Android App Bundle (`.aab`) for the Google Play Store.

---

## 1. Keystore Security Rules

- **Never commit your `.keystore` or `.jks` file into version control.** The project `.gitignore` is already configured to ignore `*.keystore` and `*.jks`.
- **Never commit passwords or private aliases into git.** Keep them in a password manager or CI secret storage.
- **Keep a secure offline backup** of your `.keystore` and its passwords. If you lose this key before enrolling in Google Play App Signing, you will not be able to update your app on Google Play.

---

## 2. Generating a Release Keystore

Run Java's `keytool` (included with Android Studio and OpenJDK) in your terminal or PowerShell.

### Windows (PowerShell)
```powershell
keytool -v -genkeypair `
  -keystore release.keystore `
  -alias cubeaway `
  -keyalg RSA `
  -keysize 2048 `
  -validity 10000 `
  -storetype JKS
```

### macOS / Linux (Bash)
```bash
keytool -v -genkeypair \
  -keystore release.keystore \
  -alias cubeaway \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -storetype JKS
```

When prompted:
1. Enter a strong keystore password (at least 12 characters).
2. Enter your name, organization, city, and 2-letter country code.
3. Confirm with `yes`.
4. Store the resulting `release.keystore` file securely. You can keep it in the project root folder (it will be ignored by git).

---

## 3. Configuring the Export Preset

There are two ways to configure the signing credentials:

### Method A: Automated via CLI or CI/CD (Recommended)
You can use the helper script `scripts/release/configure_signing.py`:

```bash
# Using CLI arguments:
python3 scripts/release/configure_signing.py \
  --keystore "F:/My Own Games/cube away/release.keystore" \
  --alias "cubeaway" \
  --password "YourStrongPasswordHere"

# Or using environment variables (best for CI/CD):
export ANDROID_RELEASE_KEYSTORE="/path/to/release.keystore"
export ANDROID_RELEASE_USER="cubeaway"
export ANDROID_RELEASE_PASSWORD="YourStrongPasswordHere"
python3 scripts/release/configure_signing.py

# Check signing readiness:
python3 scripts/release/configure_signing.py --validate

# Wipe credentials before committing changes to export_presets.cfg:
python3 scripts/release/configure_signing.py --clear
```

### Method B: Godot Editor UI
1. Open Godot 4.3 and load the `cube-away` project.
2. In the top menu, go to **Project -> Export...**
3. Select the **Android AAB (Release)** preset on the left.
4. On the right, scroll down to the **Keystore** section:
   - **Release:** Browse and select your `release.keystore` file.
   - **Release User:** Enter `cubeaway` (or the alias you chose).
   - **Release Password:** Enter your keystore password.
5. Ensure **Package -> Signed** is set to `On`.

---

## 4. Exporting the Signed Release AAB

### From Godot Editor
1. In the **Project -> Export...** window, click **Export Project...** at the bottom.
2. Ensure **Export With Debug** is **unchecked**.
3. Save to `build/cube-away-release.aab`.

### From Command Line
```bash
godot --headless --export-release "Android AAB (Release)" build/cube-away-release.aab
```

---

## 5. Verification & Testing

Before uploading to Google Play Console:

1. **Verify signature using `bundletool` or `jarsigner`:**
   ```bash
   jarsigner -verify -verbose -certs build/cube-away-release.aab
   ```
2. **Test on a physical device using `bundletool`:**
   Generate universal test APK from the bundle and install:
   ```bash
   bundletool build-apks --bundle=build/cube-away-release.aab --output=build/cube-away.apks --mode=universal
   bundletool install-apks --apks=build/cube-away.apks
   ```
3. **Google Play Console Release Checklist:**
   - Enrol in **Google Play App Signing** (recommended: let Google manage the app signing key, use your keystore as upload key).
   - Set up an **Internal Testing** track first to verify installation on physical Android devices.
   - Verify minimum Android version support (Android 7.0 / API 24) and target version (Android 14+ / API 34+).

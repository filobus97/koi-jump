# Building and exporting Koi Jump

This guide explains how to turn the project into a game you can install or
upload, on every platform. It is written for people who have never exported a
Godot project before.

## Prerequisites

1. **Godot 4.7 or newer, standard build** (not the .NET/C# build). Download it
   from <https://godotengine.org/download>.
2. **Export templates** matching your editor version. In the editor open
   *Editor → Manage Export Templates…* and press *Download and Install*.
   (Or download `Godot_v4.7.2-stable_export_templates.tpz` and use *Install from
   File*.) Templates are about 1 GB because they contain every platform.
3. The presets in [`export_presets.cfg`](../export_presets.cfg). They are
   already in the repository, so *Project → Export…* lists them right away.

Credentials such as keystores and passwords are never stored in
`export_presets.cfg`. Godot keeps them in `.godot/export_credentials.cfg`,
which is git-ignored.

## The presets

| Preset | Platform | CPU architectures | Output | Notes |
|---|---|---|---|---|
| `Linux` | Linux | x86_64 | `build/linux/koi-jump.x86_64` | Single file (PCK embedded) |
| `Linux ARM64` | Linux | arm64 | `build/linux-arm64/koi-jump.arm64` | Raspberry Pi 4/5, ARM laptops |
| `Windows Desktop` | Windows | x86_64 | `build/windows/koi-jump.exe` | Single file, no rcedit/Wine needed |
| `Windows ARM64` | Windows | arm64 | `build/windows-arm64/koi-jump.exe` | Windows on ARM |
| `macOS` | macOS | universal (arm64 + x86_64) | `build/macos/koi-jump.zip` | Apple Silicon and Intel in one app; ad-hoc signed |
| `Web` | Web | WebAssembly (architecture independent) | `build/web/index.html` | No threads, so any static host works |
| `Android` | Android | arm64-v8a, armeabi-v7a (phones), x86_64 (emulators, Chromebooks) | `build/android/koi-jump.apk` | x86 (32-bit) is off |
| `iOS` | iOS | arm64 | `build/ios/koi-jump.ipa` | Exports an Xcode project; needs a Mac |

The ARM versus x86 story in one sentence: pick the preset that matches the CPU
of the device that will run the game. Phones, tablets, Apple Silicon Macs,
Raspberry Pis and Windows-on-ARM laptops are ARM; most PCs are x86_64. macOS,
Android and Web cover several CPUs in a single download.

## Command line basics

```bash
godot --headless --path . --import                       # once, creates .godot/
godot --headless --path . --export-release "<preset>" <output path>
godot --headless --path . --export-debug   "<preset>" <output path>   # debug build
```

Create the output directory first (`mkdir -p build/linux`). Godot may exit with
code 0 even if an export failed, so check that the output file exists.

## Linux

Editor: *Project → Export…*, choose **Linux** (or **Linux ARM64**), press
*Export Project…*, untick *Export With Debug* for a release build, save.

```bash
mkdir -p build/linux
godot --headless --path . --export-release "Linux" build/linux/koi-jump.x86_64
chmod +x build/linux/koi-jump.x86_64
./build/linux/koi-jump.x86_64
```

ARM64: same, with the `Linux ARM64` preset and `build/linux-arm64/koi-jump.arm64`.

## Windows

```bash
mkdir -p build/windows
godot --headless --path . --export-release "Windows Desktop" build/windows/koi-jump.exe
```

Use `Windows ARM64` for ARM laptops. The preset sets `application/modify_resources=false`,
so the exe keeps the default Godot icon and metadata but you do not need
`rcedit` or Wine. To embed the game icon, install rcedit, set its path in
*Editor Settings → Export → Windows* and enable *Modify Resources* in the preset.
Windows SmartScreen may warn about an unsigned exe ("More info → Run anyway");
code signing needs a certificate and is optional.

## macOS

```bash
mkdir -p build/macos
godot --headless --path . --export-release "macOS" build/macos/koi-jump.zip
```

The result is a zip with `Koi Jump.app`, a universal binary (Apple Silicon
arm64 and Intel x86_64). The preset uses Godot's built-in ad-hoc signing
(`codesign/codesign=1`) and no notarization.

**Running an unsigned app.** Gatekeeper blocks apps downloaded from the
internet that are not notarized. Either right-click the app and choose
*Open* (then *Open* again), or remove the quarantine flag:

```bash
xattr -dr com.apple.quarantine "Koi Jump.app"
```

**Proper distribution** needs an Apple Developer ID certificate (paid program).
In the preset set *Codesign* to your identity and enable *Notarization* with
your Apple ID, app-specific password and team ID, or sign and notarize
afterwards with `codesign` and `xcrun notarytool` on a Mac. The bundle
identifier is `org.koijump.game`; change it if you publish your own fork.

## Web

```bash
mkdir -p build/web
godot --headless --path . --export-release "Web" build/web/index.html
cd build/web && python3 -m http.server 8060
# open http://localhost:8060
```

The page must be served over HTTP(S); opening `index.html` from disk does not
work because browsers block loading the `.wasm` and `.pck` files. The preset
disables thread support, so no `Cross-Origin-Opener-Policy` /
`Cross-Origin-Embedder-Policy` headers are required and any static host works.

- **itch.io:** zip the *contents* of `build/web` (with `index.html` at the top
  level), upload it as an HTML project and tick "This file will be played in the
  browser". Pick a portrait-friendly embed size such as 720x1280, or use the
  fullscreen button.
- **GitHub Pages:** publish the contents of `build/web`. The release workflow
  contains a commented-out `deploy-pages` job for this.
- Tilt (accelerometer) is not available in the browser build. Keyboard and
  touch-drag / mouse-drag work.

## Android

### Test build for your phone (no tools needed)

The release workflow builds an APK you can install directly. On the phone:

1. Open the repository's **Releases** page in the browser and download `koi-jump-android-<version>.apk`
   from the newest release or pre-release.
2. Open the downloaded file. When Android asks, allow *Install unknown apps*
   for the browser (or file manager) you opened it with, then install. Play
   Protect may warn about an unknown app.
3. If an older test build is installed and Android refuses to install over it,
   it was signed with another key (all builds before the permanent key were):
   uninstall it once. That also erases its records. In a fork, set up your own
   key: see [Permanent signing key](#permanent-signing-key).

This is a test build only, not suitable for Google Play.

**Maintainers:** a release needs a tag that fits `config/version` in
`project.godot` (raise it there and in `export_presets.cfg` first). A tag with a
hyphen, such as `v0.1.0-test.1`, publishes a pre-release. Any of these starts it:

- a push to `main` with a new version in `.github/release-version`;
- *Actions* tab → *Release builds* → *Run workflow*, branch `main`, and the version;
- pushing the tag by hand.

Nothing is published if a test or a build fails, or if the version exists already.

### Permanent signing key

Android installs an update only if it is signed with the same key as the
installed app. You create that key once, on your own computer, and give a copy
to GitHub as two repository secrets. **Never commit the key or its password,
and never send them to anyone** (no issue, chat or email).

1. **Get `keytool`.** It comes with Java (JDK 17). Install it, for example from
   <https://adoptium.net>, and open a new terminal. Without a computer to
   install it on, open the repository on GitHub, choose *Code → Codespaces →
   Create codespace* and use the terminal there (follow the Linux commands;
   download `koijump.keystore` from the file list, then delete the codespace).
2. **Create the key.** Run this as one line. It asks for a password (at least 6
   characters; use a long one and save it in a password manager).

   ```bash
   keytool -genkeypair -alias koijump -keyalg RSA -keysize 2048 -validity 10000 -storetype pkcs12 -keystore koijump.keystore -dname "CN=Koi Jump"
   ```

   The alias must be `koijump`.
3. **Back it up.** Keep `koijump.keystore` and the password somewhere safe
   outside the project folder, for example a password manager and a USB stick.
   If you lose them, you cannot update installed copies any more.
4. **Turn the file into text** (base64), in the folder that holds it:

   - Windows (PowerShell), copies it to the clipboard:

     ```powershell
     [Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\koijump.keystore")) | Set-Clipboard
     ```

   - macOS, copies it to the clipboard:

     ```bash
     base64 -i koijump.keystore | pbcopy
     ```

   - Linux, prints it so you can copy it:

     ```bash
     base64 -w 0 koijump.keystore
     ```

5. **Add the secrets.** In the repository on GitHub: *Settings → Secrets and
   variables → Actions → New repository secret*. Add both:

   | Name | Value |
   |---|---|
   | `ANDROID_KEYSTORE_BASE64` | the base64 text from step 4 |
   | `ANDROID_KEYSTORE_PASSWORD` | the password from step 2 |

6. **Uninstall one last time.** Uninstall the old test build on the phone, then
   install the next one the release workflow builds. Later builds update over
   it and keep your records.

The build fails if the APK is signed with any other key than the one whose
public fingerprint is in `ANDROID_CERT_SHA256` in `release.yml`. In a fork, put
the fingerprint of your own key there (`keytool -list -keystore koijump.keystore`
shows it; write it in lower case without colons).

**Progress and updates.** Records, scales, fish and settings live in the app's
private storage, not in the APK, so an update keeps them; uninstalling erases
them. On Linux they are in `~/.local/share/godot/app_userdata/Koi Jump`, which
any later build uses too. Devices do not share progress. To keep it that way,
never change `package/unique_name` in `export_presets.cfg` or `config/name` in
`project.godot`.

The workflow also uses the run number as the Android version code, so a newer
build counts as an update. A tagged release fails without the key, so players
never get a version they cannot update. With only one of the two secrets set, the Android
build fails on purpose. Pull requests from Dependabot cannot read the secrets
and use a throwaway key.

### Building it yourself

1. **Install the tools.** JDK 17 and the Android SDK. The easiest way is
   Android Studio (it installs the SDK; *SDK Manager* → install *Android SDK
   Platform-Tools*, *Build-Tools 36*, *Platform 36* and *Command-line Tools*;
   check the current Godot "Exporting for
   Android" page if versions have moved on).
2. **Editor settings.** *Editor → Editor Settings → Export → Android*: set
   *Java SDK Path* (JDK 17) and *Android SDK Path*. Godot creates a debug
   keystore automatically. If you prefer to make one yourself:

   ```bash
   keytool -keyalg RSA -genkeypair -alias androiddebugkey -keypass android \
     -keystore debug.keystore -storepass android \
     -dname "CN=Android Debug,O=Android,C=US" -validity 9999 -deststoretype pkcs12
   ```

   and set it under *Editor Settings → Export → Android → Debug Keystore*
   (user `androiddebugkey`, password `android`).
3. **Check the preset.** *Project → Export…* → **Android**. Architectures:
   `arm64-v8a` (modern phones), `armeabi-v7a` (older 32-bit phones) and
   `x86_64` (emulators and Chromebooks) are ticked; `x86` is off. Package
   `org.koijump.game`, immersive mode on, *Use Gradle Build* off (a plain APK).
4. **One-click deploy over USB.** Enable *Developer options → USB debugging* on
   the phone, connect it, accept the prompt. A robot icon appears in the
   editor's top-right toolbar; press it to build, install and start the game.
   (`adb devices` should list your phone.)
5. **Release APK.**

   ```bash
   mkdir -p build/android
   godot --headless --path . --export-release "Android" build/android/koi-jump.apk
   ```

   For a release build you need a **release keystore**:

   ```bash
   keytool -genkeypair -v -keystore release.keystore -alias koijump \
     -keyalg RSA -keysize 2048 -validity 10000
   ```

   Keep it private and backed up (you need the same key for every Play Store
   update). Enter its path, user and password in the preset's *Keystore →
   Release* fields, or export them as environment variables
   `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`
   and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`.
6. **Google Play (AAB).** Play takes an Android App Bundle, not an APK. The
   release workflow builds it with the preset **Android Play** and the same key:
   download the artifact `android-play` of a release run in the *Actions* tab within
   two days. By hand:

   ```bash
   mkdir -p build/android-play
   godot --headless --path . --install-android-build-template \
     --export-release "Android Play" build/android-play/koi-jump.aab
   ```

   When creating the app in the Play Console, give Play App Signing **this same
   key**: otherwise players with the APK from GitHub cannot update from Play. Texts,
   pictures and forms: [google-play/README.md](google-play/README.md).

## iOS

iOS export only works on a **Mac with Xcode** installed.

1. In *Project → Export…* select **iOS** and set *Application → App Store Team
   ID* to your 10-character Apple team ID (from your Apple Developer account;
   a free Apple ID works for running on your own device). The bundle identifier
   is `org.koijump.game`; it must be unique, so change it for your own builds.
2. Export:

   ```bash
   mkdir -p build/ios
   godot --headless --path . --export-release "iOS" build/ios/koi-jump.ipa
   ```

   Godot produces an **Xcode project** (`build/ios/koi-jump.xcodeproj`); the
   `.ipa` itself is created by Xcode.
3. Open the project in Xcode, choose your device, set signing (*Signing &
   Capabilities → Team*), and press *Run*.
4. TestFlight and the App Store require the paid Apple Developer Program: use
   *Product → Archive* and *Distribute App*.
5. The accelerometer (tilt) works on a real device only, not in the simulator.
   The iOS preset needs app icons; Godot uses the project icon where it can, but
   App Store submission needs the full icon set.

## Mobile testing tips

- **Tilt sensitivity** is a constant at the top of `scripts/player.gd`
  (look for the tilt/accelerometer constant). Adjust it if the koi feels too
  twitchy or too sluggish on a device.
- **Portrait orientation** is set in *Project Settings → Display → Window →
  Handheld → Orientation* (`window/handheld/orientation`). The Android and iOS
  exports take it from there.
- **Safe area** (notches, rounded corners, home indicator): the HUD is meant to keep clear of them;
  check this on a device with a notch.
- See [TESTING.md](TESTING.md) for a full device checklist.

## Release checklist

1. Update `config/version` in `project.godot`.
2. Update the version fields in `export_presets.cfg`: macOS and iOS
   `application/short_version` and `application/version`, Android `version/name`
   and increment `version/code`, Windows `application/file_version` and
   `application/product_version`.
3. Commit, then tag and push:

   ```bash
   git tag v0.1.0
   git push origin v0.1.0
   ```

4. The **Release builds** workflow exports Linux, Windows and Web as
   `koi-jump-<platform>-<tag>.zip`, builds a test APK
   (`koi-jump-android-<tag>.apk`, signed with the
   [permanent key](#permanent-signing-key), which a release requires; its
   version code is the workflow run number) and takes
   `screenshot-*.png` pictures. It attaches all of them to a GitHub Release with
   generated notes, marked as a pre-release if the tag contains a hyphen. iOS,
   macOS and the ARM desktop presets are not built automatically; the workflow
   file contains commented notes for them.
5. Export the remaining platforms locally and attach them to the release by hand.

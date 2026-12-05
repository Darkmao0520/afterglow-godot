# Afterglow

Afterglow is a portrait arrow puzzle built with Godot 4. Follow 100 puzzles from 2×2 practice boards to 32×32 nightmare boards to restore light to a fading world.

**[Download Afterglow for Android (APK)](https://github.com/Darkmao0520/afterglow-godot/releases/download/v1.0.0-android/afterglow-android-v1.0.0.apk)**

## Run locally

1. Install Godot 4.
2. In the Project Manager, import `project.godot`.
3. Press F6 if opening the main scene directly, or F5 to run the project.

Tap or click an arrow to send it in the direction of its tip. If another path blocks its exit, you lose a life. Each arrow that escapes releases light. Clear the board within three lives to bring back the glow. A hint highlights an arrow you can safely remove. The game saves level completion locally and marks cleared levels with a check. In later puzzles, clear an arrow with a crystal marker to remove its obstacle. Use the zoom button and drag to inspect larger boards.

## Source

- `main.tscn` is the entry scene.
- `main.gd` builds the home, rules, settings, and puzzle screens and manages progression.
- `board.gd` defines the first puzzle and handles input, collision checks, and arrow animation.

## Android release

Download the APK from the [Android release](https://github.com/Darkmao0520/afterglow-godot/releases/tag/v1.0.0-android)
and open it on an Android device to install. The APK supports ARM64 devices and x86-64 emulators.

To export locally, install Godot 4.6.1 and the matching export templates, configure the Android SDK and Java paths in Godot's Editor Settings, then export the **Android** preset as a debug APK. Android requires a matching signing key for in-place updates.

### Signing Android releases

GitHub Actions signs releases with one persistent PKCS#12 keystore. Keep the keystore and its password backed up securely. Generate them once outside the checkout, with the alias `afterglow`:

```sh
keytool -genkeypair -storetype PKCS12 -keystore /secure/path/afterglow-signing.p12 \
  -alias afterglow -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Afterglow"
```

From the repository, a maintainer with Actions secret write access can upload the key and enter its password at the hidden prompt:

```sh
base64 < /secure/path/afterglow-signing.p12 | tr -d '\n' | gh secret set AFTERGLOW_KEYSTORE_BASE64
gh secret set AFTERGLOW_KEYSTORE_PASSWORD
```

Reuse those secrets for future releases and increase the Android version code for each release. A device switching from an older preview signed with a different key must uninstall that preview once, which removes local progress.

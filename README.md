# Afterglow

Afterglow is an arrow puzzle built with Godot 4. Clear the arrows to restore light to a fading world.

**[Download Afterglow for Android (APK)](https://github.com/Darkmao0520/afterglow-godot/releases/download/v1.0.68-android/afterglow-android-v1.0.68.apk)**

## Run locally

1. Install Godot 4.
2. In the Project Manager, import `project.godot`.
3. Press F6 if opening the main scene directly, or F5 to run the project.

Tap or click an arrow to send it in the direction of its tip. If another path blocks its exit, you lose a life. Each arrow that escapes releases light. Clear the board within three lives to bring back the glow. A hint highlights an arrow you can safely remove. The game saves level completion locally and marks cleared levels with a check.

## Campaign

The campaign includes 100 puzzles in `levels.json`. Level 1 is fixed and untimed, with two L-shaped arrows and one straight arrow. Release them down, right, then up. Z-shaped arrows first appear in Level 9. Restarting restores all three hearts.

The guided tutorial opens on first launch. **Skip tutorial** returns control to the player without marking Level 1 complete. Replay the guide from **Settings → Help · Replay tutorial**. Clearing Level 1 unlocks Level 2. The grid button beside the theme control shows or hides the dashed cell boundaries and saves your preference.

For new levels, use `scripts/puzzles/arrow_patterns.gd` to build and validate orthogonal paths, then verify full solutions with the board's collision rules before adding level records. Preserve the numbering of shipped levels because completion is stored by level number.

Run the pattern tests with `godot --headless --path . --script res://tests/arrow_patterns_test.gd`.

## Logos

The home screen uses `assets/images/logo/main_logo.png`. Godot uses the 256 × 256 project icon and generates Android launcher densities from the 192 × 192 export icon. The other uploaded sizes are available in the same folder.

## Arrow appearance

Use the sun/moon button in a puzzle to switch backgrounds without restarting. Settings also lets you choose the theme-based or universal palette and turn off the arrow glow and blocked-arrow movement.

Edit the palette arrays, outline colors and width, glow opacity, and interaction timing constants in `scripts/managers/arrow_theme_manager.gd`. When editing the theme palettes, keep corresponding color identities at the same index in both arrays.

Level 1 has white arrowheads. Levels 2–10 use saved cosmetic palette indices for a subset of arrows. Adjust `COLORED_FRACTION` and `ACCENT_BLEND` in the arrow theme manager to tune the share of colored arrows and the transition into their accent color.

## Source

- `loading.tscn` shows startup progress while Godot loads the game scene and its dependencies. It prepares the menu tabs before revealing `main.tscn`.
- `main.gd` builds the home, level picker, settings, and puzzle screens and manages progression.
- `board.gd` handles input, collision checks, and arrow animation.

## Android release

Download the APK from the [Android release](https://github.com/Darkmao0520/afterglow-godot/releases/tag/v1.0.68-android)
and open it on an Android device to install. The APK supports ARM64 devices and x86-64 emulators.

To export locally, install Godot 4.6.1 and the matching export templates, configure the Android SDK and Java paths in Godot's Editor Settings, then export the **Android** preset as a debug APK. Android requires a matching signing key for in-place updates.

### AdMob development handoff

Open the extracted `project.godot` in Godot and press F5 to run the game. The Android release workflow uses Godot 4.6.1. Check plugin compatibility with that version before choosing a Godot 4 Android AdMob plugin.

The Android preset currently uses the stock export template. If the plugin requires Gradle, install the Android build template from the Godot editor, enable **Use Gradle Build** in a test preset, and update the CI export workflow before releasing a plugin-enabled APK.

Start with Google's test ad IDs and a locally signed debug APK. For a rewarded continue, see `choose_path()` in `main.gd` for the life-loss flow. Grant the extra life once, when the SDK reports that the reward was earned, and keep retry available when an ad is unavailable or dismissed early.

A local debug APK uses its own signing key. Use a separate test package ID to install it alongside the published game. The repository maintainer can build the eventual update with the existing release signing setup.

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

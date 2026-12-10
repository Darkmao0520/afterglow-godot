# Afterglow

Afterglow is a portrait arrow puzzle built with Godot 4. Follow 100 puzzles from a 7×7 starter board to 44×58 nightmare boards to restore light to a fading world.

**[Download Afterglow for Android (APK)](https://github.com/Darkmao0520/afterglow-godot/releases/download/v1.0.24-android/afterglow-android-v1.0.24.apk)**

## Run locally

1. Install Godot 4.
2. In the Project Manager, import `project.godot`.
3. Press F6 if opening the main scene directly, or F5 to run the project.

Tap or click an arrow to send it in the direction of its tip. If another path blocks its exit, you lose a life. Each arrow that escapes releases light. Clear the board within three lives to bring back the glow. A hint highlights an arrow you can safely remove. The game saves level completion locally and marks cleared levels with a check. In later puzzles, clear an arrow with a crystal marker to remove its obstacle. Use the zoom button and drag to inspect larger boards.

## Campaign

Level 1 starts with 10 bent arrows, three clear exits, and three hearts, with no countdown. Level 2 uses a 10×10 board with 12 arrows, two starting exits, and a 3:45 clock. Levels 3–5 use fully covered square boards with winding arrow paths. Level 5 gives two randomly selected arrows distinct colors each attempt. A clock runs until the board clears, time expires, or you leave the puzzle. Restarting restores the full time and all three hearts.

From Level 2 onward, every third level is square unless it is a multiple of ten. Every tenth level is a larger rectangular board, from 35×49 at Level 10 to 44×58 at Level 100. Arrow counts and time limits vary within each band to match the board.

| Levels | Width × height | Arrows | Free at start | Clock |
| --- | --- | ---: | ---: | --- |
| 1 | 7×7 | 10 | 3 | None |
| 2 | 10×10 | 12 | 2 | 3:45 |
| 3 | 12×12 | 18 | 5 | 4:38 |
| 4 | 18×18 | 24 | 4 | 5:31 |
| 5 | 20×20 | 30 | 4 | 6:24 |
| 6–10 | 20–25 × 23–45, plus 35×49 at Level 10 | 109–162 | 5–9 | 7:18–10:50 |
| 11–25 | 25–36 × 25–50 | 68–171 | 3–10 | 4:35–11:25 |
| 26–50 | 27–39 × 27–53 | 87–196 | 2–11 | 5:50–13:05 |
| 51–75 | 31–41 × 31–55 | 97–212 | 4–12 | 6:30–14:10 |
| 76–100 | 35–44 × 35–58 | 116–241 | 2–14 | 7:45–16:05 |

You can tap other arrows while a move animates. An arrow frees its lane as soon as a successful tap starts its exit animation.
From Level 6, each blocking line clears when the arrow with the matching tail marker escapes.

## Source

- `main.tscn` is the entry scene.
- `main.gd` builds the home, rules, settings, and puzzle screens and manages progression.
- `board.gd` defines the first puzzle and handles input, collision checks, and arrow animation.

## Android release

Download the APK from the [Android release](https://github.com/Darkmao0520/afterglow-godot/releases/tag/v1.0.24-android)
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

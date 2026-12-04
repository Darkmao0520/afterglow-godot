# Afterglow

Afterglow is a portrait arrow puzzle built with Godot 4. Level 1, First Light, starts with ten paths on a seven-by-seven grid.

**[Download Afterglow for Android (APK)](https://github.com/Darkmao0520/afterglow-godot/releases/download/v0.1.3-android/afterglow-android-v0.1.3.apk)**

## Run locally

1. Install Godot 4.
2. In the Project Manager, import `project.godot`.
3. Press F6 if opening the main scene directly, or F5 to run the project.

Tap or click an arrow to send it in the direction of its tip. If another path blocks its exit, you lose a life. Clear the board within three lives. A hint highlights an arrow you can safely remove. The game saves Level 1 completion locally.

## Source

- `main.tscn` is the entry scene.
- `main.gd` builds the home, rules, settings, and puzzle screens and manages progression.
- `board.gd` defines the first puzzle and handles input, collision checks, and arrow animation.

## Android preview

Download the APK from the [Android prerelease](https://github.com/Darkmao0520/afterglow-godot/releases/tag/v0.1.3-android)
and open it on an Android device to install. The preview supports ARM64 devices and x86-64 emulators.

To export locally, install Godot 4.6.1 and the matching export templates, configure the Android SDK and Java paths in Godot's Editor Settings, then export the **Android** preset as a debug APK. The preview build uses a debug signing key. Android requires a matching signing key for in-place updates.

# A Star's Journey — Battle Demo

Open `res://demo/battle_demo.tscn` in Godot and run it with F6. Select Battle opens any of the three stages. The demo saves audio settings and Stardust in `user://battle-demo.cfg`.

Tap an arrow to attack, or select Charged or Divine Gamble before tapping. A blocked tap costs energy and resets your combo. Guiding Light highlights a valid escape. After defeating the enemy, collect remaining arrows for bonus Stardust or select Finish Level.

## Android debug APK

Use the repository's Godot Android export setup with matching export templates and Android SDK build tools. Select the **Android Battle Demo** preset, or run from the repository root:

```sh
mkdir -p builds
godot --headless --path . --export-debug "Android Battle Demo" builds/AStarsJourney_Demo_v0.1.1.apk
```

The demo package is `com.astarsjourney.demo` and can be installed alongside Afterglow.

## Battle artwork

Open `demo/battle_demo.tscn` and select the BattleDemo root. Set **Battle Backdrop** to a wide texture for the enemy header. Populate **Enemy Art** in battle order: Shadow Slime, Shadow Guardian, Eclipse Dragon. Transparent textures work best for enemies. Empty slots use the built-in artwork.

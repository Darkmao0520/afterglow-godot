# Afterglow

Afterglow is a portrait arrow puzzle built with Godot 4. Level 1, First Light, starts with ten paths on a seven-by-seven grid.

## Run locally

1. Install Godot 4.
2. In the Project Manager, import `project.godot`.
3. Press F6 if opening the main scene directly, or F5 to run the project.

Tap or click an arrow to send it in the direction of its tip. If another path blocks its exit, you lose a life. Clear the board within three lives. A hint highlights an arrow you can safely remove. The game saves Level 1 completion locally.

## Source

- `main.tscn` is the entry scene.
- `main.gd` builds the home, rules, settings, and puzzle screens and manages progression.
- `board.gd` defines the first puzzle and handles input, collision checks, and arrow animation.

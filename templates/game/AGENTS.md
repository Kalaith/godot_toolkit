# __GAME_NAME__ project guidance

This repository holds __GAME_NAME__, a Godot game. It holds `project.godot`, `scenes/`, `scripts/`, `data/`, `assets/`, `tools/`, the export presets and the documents. The shared standards at the end of this file apply as well as everything here.

Read before working:

- `docs/GAME_DESIGN.md`: what the game is, its pillars and what is decided.

`docs/` carries a `.gdignore`: Godot does not import it and the export excludes it.

## Product invariants

- (What must always stay true of this game: its pillars, what it never does.)

## Project layout

Started from the toolkit's game skeleton (`../godot_toolkit/tools/New-Game.ps1`):

- `scripts/rules/`: the game's rules and state, no scene tree (`run.gd` is the state a save carries).
- `scripts/core/`: text (`text.gd`, over `data/text*.json`) and the save (`save_game.gd`, the toolkit's JsonSave).
- `scripts/presentation/`: `main.gd` (settings, save, screens, analytics), `game_settings.gd`, the screens and `ui/style.gd` (the palette).
- `tools/`: `sim_checks.gd` and `checks/`, `parse_all.gd`, `capture.gd` (screens tour) and `capture_title.gd`.
- Use `../godot_toolkit` through the ignored `addons/hatchery` junction. Recreate it with `../godot_toolkit/tools/Link-Toolkit.ps1 -ProjectDir .`.

## Project checks

```powershell
$godot = 'C:\Program Files\Godot\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --script res://tools/parse_all.gd
& $godot --headless --path . --script res://tools/sim_checks.gd
.\tools\Capture.ps1
```

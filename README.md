# Godot Toolkit

Shared GDScript and publishing tooling for WebHatchery's Godot 4.7.x games
(`bound_god`, `small_following`, `spiritwright` and the games after them). It
collects what those games each wrote for themselves: key and gamepad
rebinding, preferences, crash-safe saves, balance and text catalogs, data
validation, seeded randomness, a tick clock, a deferred effects buffer and a
data-file registry for simulations, placeholder audio and drawing, a code-built
UI kit with a ready-made settings page, the headless check and parse runners,
and the export and deploy scripts.

This folder is a library with its own small Godot project for checks. It is
not a game. It has no export, no `publish.ps1` of its own, and no web page.

## Start a new game

```powershell
.\tools\New-Game.ps1 -Name "Lantern Keeper"     # creates ..\lantern_keeper
```

It copies `templates/game/`, a skeleton that already plays: a title (Continue,
New game asking before it replaces a save, Settings, Credits, Quit), the
settings page with volume, full screen, the play stats
opt-out and key and gamepad rebinding, a versioned save with backups and
migrations, screen swapping with Back on Esc and B, gamepad A pressing focused
buttons, the Hatchery Signals client (on once `data/analytics.json` exists),
headless checks, a parse check and a capture tour played by gamepad. It then
runs `Sync-Project.ps1`, lets Godot import the project once and makes the first
commit. Every game made from it has one layout, 1920x1080, scaled to the
window with bars where the shape differs. The placeholder parts to replace are `scripts/rules/run.gd` (the
state a save carries) and `scripts/presentation/play_screen.gd`.

New games use the WebHatchery dragon hatchling in `addons/hatchery/branding/`.
When a game gets its own icon, change `config/icon` in the `[application]`
section of `project.godot` and replace or clear `config/windows_native_icon`
so Windows picks up the new artwork too.

## Use in a game

The code lives in `addons/hatchery/` and must appear in a game as
`res://addons/hatchery/` (scripts preload each other by that path).

```powershell
# One shared copy, live in every linked game (a directory junction):
.\tools\Link-Toolkit.ps1 -ProjectDir ..\my_game
# Or a vendored snapshot, re-run to update:
.\tools\Link-Toolkit.ps1 -ProjectDir ..\my_game -Mode Copy
```

Then preload what you need. Nothing registers a global `class_name`, so
toolkit scripts never collide with a game's own names:

```gdscript
const Balance = preload("res://addons/hatchery/core/balance.gd")
const KeyBindings = preload("res://addons/hatchery/input/key_bindings.gd")
const SettingsStore = preload("res://addons/hatchery/settings/settings_store.gd")
```

For publishing, copy `templates/publish.ps1` and `templates/publish-itch.ps1`
beside the game's `project.godot`. They dot-source
`../godot_toolkit/publishing/Publisher.ps1` (override with `-ToolkitDir`), and
read the game's existing `publish.json`. `publish.ps1` builds and deploys the
web export only; add `-Windows` to build and deploy the Windows ZIP as well.

## Standard project layout

Every game has the same shape, so scripts, agents and people can move between
them. `tools/Sync-Project.ps1 -ProjectDir ..\my_game` (add `-DryRun` to preview)
brings a game's boilerplate in line; it never touches code, scenes, data or art.

```
<game>/
  AGENTS.md  README.md            the only markdown at the root
  project.godot  export_presets.cfg
  publish.json                    slug, display name, itch target, channels
  publish.ps1  publish-itch.ps1  Run.ps1   copies of templates/ (Sync-Project overwrites)
  .editorconfig  .gitattributes  .gitignore
  addons/hatchery/                junction to this toolkit (ignored by Git)
  assets/  data/  scenes/  scripts/
  tools/                          headless checks, capture tours, reports (kept out of exports)
  tools/Capture.ps1               copy of templates/ (Sync-Project overwrites): off-screen captures
  docs/                           .gdignore'd: GAME_DESIGN.md, PROGRESS.md/TODO.md/plans, reference/, art/
  docs/verification/              .gdignore'd: the one folder for verification images
  builds/  exports/               generated, ignored (publish output, promo captures)
```

Verification images go in `docs/verification/`, flat, as stable `<label>.png`
(see `testing/capture_paths.gd`; `testing/capture_runner.gd` writes there by
default). Recapturing a screen overwrites its file; there are no subfolders,
timestamps or size suffixes.

## Documentation

- [Module guide](GODOT_TOOLKIT.md): every module, what it replaces in the
  existing games, and integration examples.
- [Godot promo capture](tools/promo/README.md): shared capture driver and notes
  for making any Godot game easy to stage in Promoter.
- [Steam regional publishing and localization](publishing/steam-regional-publishing.md):
  local store copy, pricing, creator permissions, and release checks.
- [Agent instructions](AGENTS.md): rules for changing the toolkit.

## Validation

From this folder, with the standard Godot 4.7 console editor:

```powershell
$godot = 'C:\Program Files\Godot\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --script res://tools/parse_all.gd     # every script loads
& $godot --headless --path . --script res://tools/self_checks.gd   # behaviour checks
```

The self-checks cover data rules, catalogs, saves and recovery, bindings,
settings, synthesis, ambience beds, screen shake and the settings page's
wiring. They run headless, so they
do not establish how anything looks, sounds, or behaves with real touch,
gamepads or browsers: verify those in a consuming game.

The publisher can be checked without writing anything:

```powershell
.\templates\publish.ps1 -ProjectDir ..\spiritwright -ToolkitDir . -DryRun
.\templates\publish-itch.ps1 -ProjectDir ..\spiritwright -ToolkitDir . -DryRun
```

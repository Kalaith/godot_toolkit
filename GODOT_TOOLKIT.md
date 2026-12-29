# Godot Toolkit module guide

All paths below are under `res://addons/hatchery/`. Each script is preloaded
by path; none declares a `class_name`.

## What each game duplicated, and where it now lives

| Toolkit module | bound_god | small_following | spiritwright |
| --- | --- | --- | --- |
| `input/key_bindings.gd` | `scripts/core/key_bindings.gd` | `scripts/key_bindings.gd` | — |
| `input/pad_bindings.gd` | `scripts/core/pad_bindings.gd` | `scripts/pad_bindings.gd` | — |
| `settings/settings_store.gd` | `scripts/core/settings_store.gd` | `scripts/settings_store.gd` | — |
| `ui/settings_panel.gd` | `presentation/ui/settings_screen.gd` | `scripts/settings_screen.gd` | — |
| `storage/json_save.gd` | settings file | `progression.gd` save code, settings file | `core/save_file.gd` |
| `storage/slot_store.gd` | `scripts/core/save_store.gd` | — | — |
| `core/balance.gd`, `core/dot_table.gd` | `scripts/core/balance.gd` | `scripts/balance.gd` | `catalog.num()` |
| `core/text_catalog.gd` | `core/data.gd` labels, `core/text.gd` | — | — |
| `core/json_io.gd`, `core/data_rules.gd` | `validation*.gd` `_number`, `_schema` | `progression.gd` `_finite_number`, `_integer_between` | `catalog.gd` `_read` |
| `core/det.gd` | sim rng picks, stable `sort_custom` | — | `battle_sim.gd` rng |
| `core/achievements.gd` | — | — | `core/achievements.gd` catalog (also personal_best and one_more_upgrade, switched over; moonlit_burrow) |
| `audio/synth.gd`, `audio/voice_pool.gd` | `audio_director.gd`, `music_director.gd` | `game_audio.gd` cooldowns | — |
| `audio/levels.gd` | bus volumes in `settings_store.gd` | `game_audio.gd` `_level` | — |
| `audio/ambience.gd` | — (new) | — | ambience beds |
| `fx/shake.gd` | — (new) | — | battle screen shake |
| `ui/palette.gd`, `ui/ui_kit.gd` | `presentation/ui/style.gd` | `ritual_style.gd`, settings styling | `scripts/ui/style.gd` |
| `ui/screen_switcher.gd`, `ui/focus.gd` | `screens_controller.gd` focus/back | settings `focus_first` | `main.gd` `_swap`/`_back` |
| `input/pointer_tap.gd` | — | `scripts/village_input.gd` | — |
| `draw/shapes.gd` | — | `scripts/draw_shapes.gd` | map/golem drawing |
| `draw/model_kit.gd`, `draw/ink.gdshader`, `draw/tube_mesh.gd` | — | — | — (familiar_disaster's `world/` kit and tube, and dreamspire's ink; switched over) |
| `draw/limb_mesh.gd` | — | — | — (dreamspire `tower/figure.gd`, and dawn_kingdom `character_engine/mesh_kit.gd`, switched over) |
| `draw/baked_model.gd`, `draw/sculpt.gd`, `draw/rounded_box.gd`, steel shaders | — | — | — (starforge and scrapyard_planet `presentation/kit/`, switched over) |
| `draw/warm_up.gd` | `presentation/warmup.gd` (built on it) | — | — (also symbiosis) |
| `settings/display.gd` | fullscreen toggle, UI scale | fullscreen, web exit | — |
| `settings/screen_fit.gd` | — | — | `scripts/ui/screen_fit.gd` (switched over) |
| `settings/engine_settings.gd` | — | — | `game_settings.gd` (also personal_best, auto_resolved, dreamspire, the_last_hearth) |
| `ui/settings_host.gd` | — | — | `main.gd` `open_settings`/`close_settings` (also personal_best) |
| `ui/pause_menu.gd` | `presentation/ui/pause_menu.gd` | — | — |
| `testing/check_runner.gd`, `testing/expect.gd` | `tools/sim_checks.gd` | — (no tests by policy) | `tools/sim_checks.gd` |
| `testing/capture_runner.gd`, `testing/capture_paths.gd` | `presentation/capture*.gd` | — | `tools/capture.gd` |
| `telemetry/` (Hatchery Signals) | — | — | — (one_more_upgrade's `analytics_client.gd`, switched over) |
| `publishing/Publisher.ps1` | `tools/publishing/Publisher.ps1` | `tools/publishing/Publisher.ps1` | `tools/publishing/Publisher.ps1` |

bound_god uses publishing, balance, the text catalog, JSON and data-rule
helpers, bindings and the settings store, the slot store, synth and voice
pool, the check runner, the capture runner, the palette and kit (its
`style.gd` builds on them) and the settings panel; it keeps its own simulation
randomness. small_following's settings page is the toolkit's panel;
spiritwright, moonlit_burrow and dreamspire build their `style.gd` on the
palette and kit. Nothing here requires adopting everything: a game takes the
modules it needs.

## Ownership rules

- The toolkit owns mechanisms (file safety, binding rules, check running,
  export and deploy). Games own policy and content: their actions, defaults,
  schemas, validation rules, palettes, text and art.
- Simulation helpers (`core/det.gd`, `core/data_rules.gd`, `core/dot_table.gd`)
  never touch the scene tree, `Time`, `OS` or the global `randi()`/`randf()`.
- Player-facing English in the toolkit is a fallback only; every widget takes
  a text callable or error codes so a game can serve its own catalog.

## core

**`json_io.gd`** reads JSON without console noise and tells "absent" (null)
from "empty". `read_object(path, errors, schema_version)` returns `{}` and
records a message for a missing, non-object or wrong-schema file.

`whole_numbers(value)` turns JSON's whole floats back into ints through nested
dictionaries and arrays, for data read back from disk that must be sent or
compared as integers.

**`data_rules.gd`** has predicates (`finite`, `whole`, `integer_in`,
`fraction`, `nonempty`, `is_vec2`) and an error collector for catalog
validators:

```gdscript
var errors: Array[String] = []
var rules := DataRules.new(errors, "blocks")
rules.schema_version(data, 1)
for entry in data.blocks:
    var block := rules.at("blocks[%s]" % entry.get("name", "?"))
    block.integer_between(entry, "id", 0, 255)
    block.boolean(entry, "solid")
    block.one_of(entry, "shape", data.shapes)
    block.optional(entry, "yield", "number")
```

**`dot_table.gd`** reads `"section.key"` paths with caching and fails fast on
a missing path. **`balance.gd`** is the static `Balance.number("a.b")` facade
both games already call; set `Balance.path` first if balance lives elsewhere.

**`text_catalog.gd`** merges label catalogs split by responsibility, reports
keys defined twice, overlays `data/locale/<code>/*.json` (known keys only),
and offers the pseudo-language for layout testing:

```gdscript
static var text := TextCatalog.new(["res://data/text.json", "res://data/text_ui.json"])
text.format("prayer_heard", {"name": person.name})
text.pseudo = settings.values.pseudo_language
errors.append_array(text.problems())
```

**`det.gd`** gives seeded `pick`, `weighted_index`, `weighted_key`,
`shuffle`, `chance`, `fork(seed, stream)` (independent per-system streams),
and `sort_by(items, score, id)`, a sort that tie-breaks on a stable id
because `sort_custom` is not stable. `save_state(rng)` / `load_state(rng, data)`
turn a generator's position into JSON-safe text and back (a 64-bit state loses
digits as a JSON number), so a loaded run carries on with the same draws.

**`sim_clock.gd`** is a whole-number tick clock: days from 1, an hour clock on
a 24-hour face whatever the length of a day in ticks, and named periods
("morning", "night") derived from the hour, wrapping past midnight. `advance`
returns how many day boundaries were crossed, so a daily tick is one `if`.

```gdscript
var clock := SimClock.new(720, SimClock.tick_at(720, 1, 7.0))
clock.set_periods([{"id": "morning", "from": 5.0}, {"id": "night", "from": 21.0}])
if clock.advance() > 0: daily_tick()
label.text = "Day %d  %s  (%s)" % [clock.day(), clock.text(), clock.period()]
```

**`effect_buffer.gd`** is the deferred-effects pattern for simulations: actors
read one snapshot, `push(order, effect)` what they want, and `apply(handler)`
runs the batch once in a canonical order (the pusher's order, then push order),
so the order actors were visited in cannot bias the result. Effects pushed
while applying wait for the next batch.

**`data_files.gd`** is a registry of a game's JSON catalogs: each file read
once and checked for its `schema_version`, problems collected (never
defaulted away) in `errors`, and `find`/`has_id`/`ids` lookups by `"id"`.
A catalog kept in several files registers a list of paths: lists under the
same key are joined in path order, other keys come from the first file that
has them. Whole-number ids (JSON's 3.0) are indexed and found as ints.
Shape rules stay with the game, written with `DataRules`.

**`tick_pump.gd`**: frame time into whole ticks. `run(scaled_seconds, step)`
calls `step` per full `tick_seconds` in the carry; `step` returning false
stops early. `max_steps` caps a call, `max_carry` drops a long hitch before
stepping, `max_backlog` keeps a short backlog after; `alpha()` blends views.

**`grid_paths.gd`**: routes on a tile grid over AStarGrid2D (deterministic).
`GridPaths.new(region, diagonals)`; `set_blocked`/`block_rect` from the
game's obstacles; `route(from, to)` (tiles, start left out), `reachable`,
`length` (diagonal ~1.41), `nearest_walkable`, `walkable`/`blocked`.

**`achievements.gd`**: an achievement catalog and the bookkeeping four games
wrote around theirs. `load_entries(entries, errors, context, text_keys)` checks
unique ids, the game's text fields and an optional `hidden`. The earned list
stays the game's own Array, in whatever save it already lives in, and is
changed in place. `earn(earned, met)` keeps it in catalog order and returns
only the new ids, so a toast, Steam call or milestone fires once; unknown ids
are rule typos and go to `push_error`. `earn_where(earned, rule)` asks a
catalog-driven rule about each unearned entry. Saves read back
tolerantly with `clean(values)` (removed achievements dropped) or strictly with
`save_problems(values, context)`. `count`, `is_secret` and
`next_unseen`/`mark_seen` (a game-owned `seen` list) cover the grid and the
"you earned this" queue. Rules, text, rewards and store sync stay the game's.

```gdscript
static var list := Achievements.new()
list.load_entries(data.achievements, errors, "achievements.json", ["name", "line"])
for id in list.earn(meta.achievements, Rules.after_fight(battle)):
    toast(list.entry(id).name)
```

## storage

**`atomic_file.gd`**: the primitives (stage and verify a `.tmp`, rotate to
`.bak`/`.corrupt`, promote, preserve without overwriting).

**`json_save.gd`**: one versioned JSON document with every guarantee the
games implemented separately: validation before and after writing, `.bak`
rotation, recovery from backup, damaged files preserved as `.corrupt` (an
existing `.corrupt` is never replaced), newer-version files block writes,
optional `migrate` for older schemas, `keep_previous()` before a new game,
`enabled = false` for checks.

```gdscript
var save := JsonSave.new("user://progression.json", SAVE_VERSION, _valid)
save.schema_key = "schema_version"
save.migrate = SaveSchema.migrate
var data := save.load_data()
if data.is_empty(): new_game()
if not save.save_data(snapshot()): notice(save.last_error)
```

`block_on_damage = true` is the preferences policy: unreadable settings with
no good backup turn saving off for the session instead of starting fresh.

**`slot_store.gd`**: multi-file saves in one folder per slot (bound_god's
world saves), staged so a failure leaves the previous save whole. Files added
after older saves were written go in `optional`: absent ones are skipped,
damaged ones still fail the read.

**`migrations.gd`**: the step runner for old saves. `Migrations.run(data,
steps, current, key, valid)` calls `steps[schema]` from the save's schema up
to `current`; a step returns the upgraded save (the schema moves on unless
the step set it further), `{}` to fail it, or null to stop where it got.
`valid` then accepts or rejects the result. Pass it as `JsonSave.migrate`.

## input

**`key_bindings.gd`** and **`pad_bindings.gd`** are the two games' binding
scripts as instances: pass the action-to-label dictionary, read defaults from
project.godot, validate saved mappings, `apply` without disturbing other
event types. Missing newer actions take their default or a spare key or button. Errors
are codes (`bind_key_taken|E|interact`) worded by the game or by `describe`.

Text that names a key writes `{key:<action>}` instead of the letter, and the
game passes its labels through `KeyBindings.fill_hints(text)`, which puts in
the key bound now (`hint(action)`), so a lesson or prompt never names a key
the player has rebound. Wrap the game's `Text.label`/`format` once:

```gdscript
static func label(key: String) -> String:
    return KeyBindings.fill_hints(catalog.label(key))
```

**`pointer_tap.gd`** is small_following's tap-to-walk gesture: one `tapped`
signal for a short press on open ground, by mouse or touch; drags, second
fingers and focus loss cancel it.

## settings

**`settings_store.gd`** holds values (bools, 0..1 numbers, ranged numbers,
string choices) plus optional bindings, tolerates files missing newer keys,
and saves through `JsonSave`. **`display.gd`** answers headless/web/can-quit
questions and handles fullscreen and UI scale.

**`screen_fit.gd`** gives a real 1920x1080 layout, the one size games are
designed and checked at: `ScreenFit.watch(get_tree().root)` sets
`content_scale_size` on every resize, one unit per screen point up to
1920x1080, scaled up past that, shrunk below the `SMALLEST` floor. It divides by the
OS display scale, takes the full and smallest sizes as arguments (a 16:10
game can floor at 1280x800), and leaves `content_scale_factor` to the
Interface size. Pair it with a 1920x1080 `canvas_items`/`expand` viewport;
layout code reads `ScreenFit.layout_size(node)` or `is_wide(node)` and
follows `resized`.

```gdscript
var settings := SettingsStore.new({"master": 1.0, "music": 1.0, "muted": false, "fullscreen": false})
settings.keys = KeyBindings.new(KEY_ACTIONS)
settings.pad = PadBindings.new(PAD_ACTIONS, [JOY_BUTTON_START, JOY_BUTTON_B])
settings.load_settings()
settings.apply_bindings()
Levels.apply_buses(settings.values, {"Master": "master", "Music": "music"})
Display.set_fullscreen(settings.values.fullscreen)
```

**`engine_settings.gd`** replaces that last pair of lines and the `apply(key)`
match each game wrote: list the buses, and `apply`, `apply_all`, `ui_scale` and
`slider_text` (the interface size read out as a scale) do the rest. Settings only
the game understands go in its `extra` callable.

```gdscript
var engine := EngineSettings.new(settings, get_tree(), {"Master": "master", "Music": "music"})
engine.scale_min = 0.75
engine.apply_all()
page.applied.connect(engine.apply)
page.slider_text = engine.slider_text
```

**`settings_bundle.gd`**: the glue around all of the above, which five games
had each written. Extend it (or hold one), pass defaults, buses and an
optional path, set `sections`, `words` and `panel_size`, then
`load_and_apply()` at start and `make_page(ui)` for the page (hand it to
`ui/settings_host.gd`). `after_apply` and the `changed(key)` signal carry
the game's own reactions; `text` and `slider_text` override the defaults;
`release()` breaks the store's callables on exit.

Prefer `start()` to `load_and_apply()`: when the SceneTree is a script (a
check runner or capture tour, `is_scripted(tree)`) it applies defaults with
saving off (`store.use_defaults()`), so a run never reads, applies or
overwrites the player's file; played, it is `load_and_apply()`.

**`launch_args.gd`**: the game's own options after `--`. `value(name,
fallback)` for `--name=text`, `int_value(name, fallback)` for whole numbers,
`has(name)` for a bare `--name`. Each takes an optional list for checks.
Presentation only; simulation code is handed what it returns.

## audio

**`synth.gd`**: bound_god's generated sounds (tones with partials and noise,
plucks, wind, rain, drones), seeded from a caller's rng. **`voice_pool.gd`**:
a round-robin player pool with per-cue cooldowns that drop excess cues
instead of queueing them, and a headless-safe mode. **`levels.gd`**: linear
volume to dB, gain chains, bus creation and setting. **`ambience.gd`**:
background beds of looping layers (wind over a drone, rain over a hum),
crossfaded when the bed changes; asking for the bed already on does nothing,
so screens can request theirs every time they show.

```gdscript
Levels.ensure_bus("Ambience")
var ambience := Ambience.new()
ambience.bus = &"Ambience"
add_child(ambience)
var rng := RandomNumberGenerator.new()
ambience.play_bed("ruins", [{"stream": Synth.wind_loop(rng, 9.0), "db": -16.0},
    {"stream": Synth.drone_loop(55.0, [1.0, 1.5], 8.0), "db": -24.0, "offset": 0.4}])
```

**`cue_bank.gd`**: a voice pool that knows its cues by name. `add(name,
stream, db, cooldown)` once where the sounds are made, then `cue(name,
pitch, db_offset)` wherever the moment happens; a cooldown above 0 keeps a
cue from stacking. `play`/`play_limited` still work for one-offs.

**`cue_gate.gd`**: keeps sound cues from piling up when the simulation
reports a burst: `admit(cue)` allows `per_cue` starts per `cue_window` (or a
cue's own entry in `caps`) and `total` starts of anything per
`total_window`, dropping extras; `once(event_id)` plays a re-reported event
only the first time. No nodes: the owner advances `clock` or passes `now`.

**`music_player.gd`**: one song at a time on the Music bus, crossfaded on
change (`play(name, stream, db, fade)`; the same song again does nothing).
`add_layer(stream, db)` starts a synced layer that fades out with its song,
`fade_to(player, db, seconds)` raises or drops it. Fades move linear gain;
headless and Dummy-driver runs track the song without playing it.

## fx

**`shake.gd`**: trauma-based screen shake. Hits `add` trauma, it drains each
`step(delta)`, and the offset grows with trauma squared; `enabled = false`
(a "screen shake" setting) keeps the view still. Seeded, never the global rng.

**`float_text.gd`**: numbers and words that rise from a spot and fade,
drawn by the owner in its `_draw` (so they shake with it). `add(at, text,
color, key)`, `step(delta)`, `draw(canvas)`; `life`, `fade`, `rise`,
`font`, `font_size`, `outline_size`, `outline_color`; `recent(key, within)`
to stack new ones above a busy spot; `to_screen` maps world spots each draw.

## ui

**`palette.gd`** + **`ui_kit.gd`**: one palette per game, builders for labels,
headings, wrapped text, touch-sized buttons and toggles, sliders, panels,
meters, modal shade, the radial backdrop, and a project `Theme`. Accessibility
(colour-safe, high contrast) swaps the palette in place.

```gdscript
static var ui := UiKit.new(_palette())
static func _palette() -> Palette:
    var p := Palette.new()
    p.accent = Color("e2bf7c")
    p.display_font = preload("res://assets/fonts/Title.ttf")
    return p
```

**`contrast.gd`**: the WCAG contrast ratio (1 to 21), measured instead of
judged on the author's monitor. `ratio(fg, bg)` composites a translucent
foreground first, `passes(fg, bg, font_size)` asks 4.5:1 below 24 px and
3:1 from there, `darken_until(fill, fg, font_size)` darkens a fill only as
far as its label needs, and `problems(pairs)` words the failures.
`Palette.contrast_problems()` runs it over every text/fill pair UiKit draws;
the skeleton's `checks_standards.gd` calls it in standard and accessible modes.

**`settings_panel.gd`**: the settings page both rebinding games built by hand:
sections of sliders and toggles, key and pad capture with Esc to cancel, clear
and reset, PageUp/PageDown and bumpers to change tab, B or `close_action` to
close, optional Title and Exit (disabled on the web). Each word goes through
`text: Callable(key, english)`. Each slider reads out its value (a
percentage, or `slider_text: Callable(key, value)`), and keys listed in
`commit_on_release` (a UI scale) apply when the drag ends rather than
resizing the page under the pointer. A section's `choices` are drop-downs over
`store.choices[key]` (a graphics tier), and its `notes` are help lines.
Key buttons widen to fit their longest words ("Unassigned", "Press a key...")
in the game's font, never narrower than `key_button_width` (150).

**`screen_switcher.gd`**: whole-screen swaps with a Back target per screen
(spiritwright's `_swap`). **`focus.gd`**: focus the first control on show and
find the topmost open overlay for gamepad play.

**`settings_host.gd`** opens a settings page over a host node and gives focus back
to the control that had it when the page closes (`open(make_page)` returns the
page, or null when one is already open).

**`pause_menu.gd`**: what Esc / B opens in play, so Back never drops the
player on the title. Resume, Settings (`on_settings`), Save and quit to title
(`on_leave`, returning "" when it left or the reason it could not, shown on
the menu) and Quit to desktop (not on the web; sends the window-close
notification first so close-time saves run). It pauses the tree while open;
the host runs `PROCESS_MODE_ALWAYS` and the play screen `PROCESS_MODE_PAUSABLE`.
Wire it as the play screen's Back target: `screens.show(play, pause.open)`.
Every game should use this rather than its own pause menu.

**`title_backdrop.gd`**: `mount(host, image, menu_on_right)` lays the game's
title art over the whole screen, cover-scaled and click-through, with a dark
gradient only on the menu side. Seven games carried the same copy.

**`model_stage.gd`**: a 3D model on a page, in a world of its own on a clear
ground. `ambient` and `lamp` light it, `show_model` swaps it, `turn_rate` turns
it, and `frame()` moves the camera until all of it fits (or `aim` by hand).

**`confirm.gd`**: asking first before something is lost. As a box,
`setup(prompt, yes, keep)` takes controls the game has styled, `ask(opener)`
shows it with the safe choice focused and in view, and keeping (or Esc / B)
hides it and hands focus back to the opener; `confirmed` and `kept` report the
choice. `Confirm.press_twice(button, armed_text, on_confirm)` is the
press-again form: the first press changes the words, focus leaving puts them
back.

**`toasts.gd`**: short messages that hold and fade. The game styles each
message and calls `push(control, life)`; the box keeps `max_shown` (1 for a
notice line, more for a stack), drops the oldest first, fades each over its
last `fade_seconds`, can ease them in (`enter_seconds`, `enter_offset`), and
frees them when done. Time runs in `_process`; `step(delta)` drives it in checks.

**`credits_page.gd`**: a ready credits and licences page for games without
their own: `CreditsPage.open(host, ui, lines, words)` shows the game's name
and version, its lines, any `notices` ([title, text]), then Godot's licence
and third-party notice in a scrolling view; Back or Esc closes it and gives
focus back.

**`engine_notices.gd`**: the licence text a shipped build owes, read from
`Engine` so it matches the build: `licence()`, `third_party()` (components,
files, holders, then each licence's text), per-component `component_summary`
and `component_licence_ids` + `licence_text` for a browsable page,
`escape_bbcode`, and `write_files(dir)` for the plain-text copies that ship
beside an executable. The page itself stays the game's.

## draw

**`shapes.gd`**: ovals, ground shadows, rings, dashed rings, polygons and
stars, outlines, rounded rectangles, idle bob.

### Building a 3D game

Everything is made in code, so a new game starts from these. Pick by the look:

| To make | Use | Games using it |
| --- | --- | --- |
| Rounded, plainly coloured rooms, props and characters | `model_kit.gd`, then `mesh_weld.gd` | familiar_disaster (dreamspire: its ink) |
| Arms, legs, trunks, posts, cloth: smooth and still | `limb_mesh.gd` | dreamspire, dawn_kingdom |
| Tails, legs, necks that bend every frame | `tube_mesh.gd` | familiar_disaster |
| Machines and cabinets seen close up | `sculpt.gd` with `robot_steel.gdshader` | starforge, scrapyard_planet |
| Simpler machines in one draw | `baked_model.gd` | starforge, scrapyard_planet |
| Creatures with one seamless skin | `skin_mesher.gd`, `skin_shapes.gd`, `hard_mesh.gd` | kaiju_bloodlines, symbiosis |
| Fields of grass, kerbs, crates | `instances.gd` | starforge, kaiju_bloodlines, symbiosis, dawn_kingdom, dreamspire, familiar_disaster, scrapyard_planet |
| A model on a page: shop, bestiary, portrait | `ui/model_stage.gd` | dreamspire, scrapyard_planet, symbiosis, dawn_kingdom |
| No stall in browsers when play begins | `warm_up.gd` | bound_god, symbiosis |

Slow building (a sculpted body, a large level) goes in `core/background_job.gd`.
Under the Compatibility renderer the number of draws is what costs, so weld,
bake or instance anything made of many parts. Camera rigs, terrain, skies and
walk cycles stay in the games: each was tuned to its own play.

**`model_kit.gd`**: `box`, `cylinder`, `sphere`, `torus`, `prism` and `lamp`
under a root in one line each, with materials shared by colour, `glowing` ones
and the ink line (`ink_material(width, sink, colour)`, drawn by
`ink.gdshader`, which sinks where a figure's own shapes meet so only the
silhouette is inked). Pass `is_shared` to `MeshWeld.weld` as its `bake`. Ask for
a `unique` material when its colour or glow will change.

**`limb_mesh.gd`**: `tube(points, sizes, side, cap_depth, square)`, a smooth
closed tube through joints with a half-width and half-depth at each; the same
shape is built once. `clothe` grows the sizes for a garment over it.
`flat_tube(points, sizes, side, spans, segments)` is the cheap one for crowds and
small parts: fewer sides, flat ends, and the caller keeps the mesh.
**`tube_mesh.gd`**: `build(points, radii, first_normal, ..., into)` sweeps a tube
into the same mesh again, for parts that move.

**`baked_model.gd`**: collects `box`, `strut`, `cyl`, `ring` and `bolt` pieces
into one vertex-coloured mesh; `install(parent, name, finish)` adds it.
**`sculpt.gd`** extends it with bevelled `plate`s and `link`s cut from an outline,
`drum`s, `lathe`d profiles and `hose`s, wear on the bevels in UV.x, and a `frame`
that places what follows. **`rounded_box.gd`** is the box both use; its
`unit_mesh(size)` suits a node scaled to that size.

**`robot_steel.gdshader`** is painted plating for a Sculpt model read from
centimetres away (`grain`, `live`); **`weathered_steel.gdshader`** is rusting
structure in world space, coloured by COLOR (`wear` 0 is new);
**`sign_paint.gdshader`** is a stencil on such steel (`ink`, `wear`, `glow`).

**`instances.gd`**: `build(mesh, places, colours, custom)` puts a copy of a mesh at
every Transform3D in one draw. For copies placed once; a few may be moved later
through `node.multimesh`. Copies whose number changes, or that are all placed again
every frame (birds, steam, thawing ice, building ghosts), fill a MultiMesh of their own.

**`warm_up.gd`**: a hidden view that draws one material at a time behind the
title. Extend it, light it as the game is lit, and give it steps with `later`.

**`mesh_weld.gd`**: welds a 3D model built from many primitive meshes into a
few: `MeshWeld.weld(root, keep, bake)` poses every plain MeshInstance3D under
`root` into one surface per material (one MeshInstance3D per shadow
setting) and frees the parts. `keep` lists subtrees that move, hide or are
freed on their own; `bake` (material -> bool) names shared plain
StandardMaterial3Ds whose albedo may move into vertex colours, so parts that
differ only in colour draw in one call. Under the Compatibility renderer
every MeshInstance3D is a draw call (again per shadow split and next_pass),
so a primitive-built room drops from thousands of draws to hundreds.
Familiar Disaster welds its furniture, room, mess and things with it.
`MeshWeld.merged(root, parts)` only builds the one vertex-coloured mesh and leaves
the parts alone, for a weld to be undone: Dawn Kingdom sets its figures' parts
aside behind it and brings them back to change their clothes.

**`skin_mesher.gd`, `skin_shapes.gd`**: one continuous, bone-weighted skin over
a list of blended shapes, sculpted at run time, so a body made of many parts
has no visible joins. `SkinShapes` holds tapered capsules, each melting into
those before it by its own `blend` (near 0 leaves a hard crease); extend it
for other shapes. `SkinMesher.new(shapes, bones, cell, mirror)` makes the mesh
arrays: with `mirror` only one half is described and computed, without it the
two sides may differ. Extend it and override `_paint` for vertex colours.
About 200 ms for a body at a 0.06 cell, so run it as a background job.
Kaiju Bloodlines and Symbiosis sculpt their creatures with it.

**`hard_mesh.gd`**: horns, tubes, plates, crystals, balls and lids gathered
into one skinned surface, to sit on such a body. **`outline.gdshader`**: the ink
outline, as the `next_pass` of the skin's material (`width`, `ink`).

## testing

**`check_runner.gd`**: the headless scenario runner (bound_god's design):
modules of `check_*` methods returning `""` or a message, `--only=`,
`--module=`, `--long`, exit code for CI. Modules run on the first frame, so a
check can reach the scene tree through `Engine.get_main_loop()`.

```gdscript
extends "res://addons/hatchery/testing/check_runner.gd"
func modules() -> Array[String]:
    return ["res://tools/checks/checks_data.gd", "res://tools/checks/checks_battle.gd"]
```

**`expect.gd`**: `all`, `truthy`, `equal`, `near`, `contains`,
`deterministic(run, seed)`, `scratch_path(name)`. **`capture_runner.gd`**:
scripted screenshot tours (`open_scene`, `frames`, `seconds`, `shot`), writing
flat `<name>.png` files to `docs/verification/` (exit 1 when a shot fails). **`capture_paths.gd`**:
`CapturePaths.file(label)` is that folder's one path rule, for captures made
outside the runner. Run every tour through the game's `tools/Capture.ps1`
(a copy of `templates/Capture.ps1`, kept by `Sync-Project.ps1`), never by
launching Godot directly: it places the window off-screen with no audio, so
captures never take the user's screen, mouse or focus. `-Tour
res://tools/capture_<topic>.gd` picks a focused tour; the game's one size and
fixed arguments sit in project.godot (`[hatchery]` `capture/size="1600x900"`,
`capture/args="--seed=12"`), else its viewport size. A game with a quick
screens tour names it (`capture/screens_tour`) and `-Screens lab,shop` runs it
with `--screens=lab,shop`; `-GameArgs` passes anything else. **`parse_runner.gd`**: loads every script under the folders
a game lists (`folders()`), so a parse error fails even where nothing runs the
script yet; a game's `tools/parse_all.gd` is four lines.

**`input_feed.gd`**: input as a player gives it, for tours and checks:
builders (`pad_button`, `pad_axis`, `key`, `action`, `mouse_button`,
`mouse_motion`, `touch`, `touch_drag`), `send(event)`, and awaited helpers that
take the SceneTree: `press_pad`, `press_key`, `press_action`, `click`, `tap`,
`tap_control` (`hold` frames down, `after` frames once released, one each by
default), `hold_pad`/`hold_key`/`hold_action` and `stick` for seconds. A
capture tour has the same helpers as methods (`await press_pad(JOY_BUTTON_A)`).
Sent events wait in the input buffer until the next frame; a check that reads
`Input` straight after `send` calls `Input.flush_buffered_events()`.

**`title_capture.gd`**: the focused startup-screen capture eight games kept
as `tools/capture_title.gd`. Extend it and override `window_size()`,
`label()` and, for `-- --details`, `details()` (use `main`, `seconds()` and
`shot(name)`). Exits 1 when a shot fails to save.

**`check_module.gd`**: a base for check modules: `_check(name, ok, detail)`
gathers failures and `return verdict()` ends a scenario with "" or what
failed. A game's own base extends it with what its scenarios share.

**`size_limits.gd`**: the shared size rule as a check. `problems(root)` lists
every `.gd`, `.tscn`, `.json` and `.md` over 800 lines and every function over
400, counting every physical line. It skips hidden folders, `addons`,
`builds`, `exports` and plain folder entries of the root's `.gitignore`. A
missing root fails. The skeleton's `checks_standards.gd` runs it on `res://`.

## telemetry

Anonymous play statistics for Hatchery Signals (`apps/game_analytics` in the
WebHatchery repo; its `docs/EVENT_CONTRACT.md` is the contract). Every game
reports to the live portal, `https://webhatchery.au/game_analytics`, from
local, preview and production builds alike; each batch says where it came
from (`dev`, `preview`, `itch`, `webhatchery`, `steam`, `desktop`). The only id
sent is a random one made fresh each launch: never add one that lasts longer.

**`signals_client.gd`**: the Node a game adds once per launch. `start(config_path,
allowed, on, steam)`, then `set_enabled(on)` from the opt-out setting (key
`SETTING_KEY`, English label `SETTING_LABEL`), `milestone(name)`,
`milestone_once(name)` (once per installation, from a list kept on the device), `run_started(report)` /
`run_ended(report)` / `run_seconds()`, `demo_completed()`,
`full_game_clicked()` and `game_completed()`. Sessions, minute heartbeats of
active play (real time, window focused, playing or input in the last 45 s) and
the session end are automatic. Reports failing `report_rules.gd` are dropped
with `push_error`. Set `ids_path`, `queue_path` or `endpoint_override` before
`start()` in checks; `queued` and `batch_sent` signals report what happened.

**`signals_config.gd`**: reads and checks the game's `data/analytics.json`
(`schema_version`, https `endpoint`, `game` slug, `write_key`, the key the portal's
Games page gave when the game was registered); `allowed()` is false
headless and with `--no-save` or `--no-analytics`; `platform()`, `version()`,
`source(steam)`.

**`signals_queue.gd`**: batches of 25, one in flight, retry after 15 s doubling
to 10 min, 4xx (not 429) dropped, run reports, milestones and the session end
kept in user:// until delivered. No network or scene tree of its own: the
client passes a `send` Callable, so checks drive it offline.

**`report_rules.gd`**: `problems(data)`, the portal's rules for an event's
`data` (snake_case keys, ints, floats, bools or id-like strings, one level of
nesting, 8 KB). Keep it in step with the portal's `EventDataValidator.php`.

What stays in a game: what its reports hold (built from its own state, ids
only), where it calls the client, its milestone names and where the toggle
sits in its settings.

## publishing

`publishing/Publisher.ps1` merges the three games' publishers. `publish.json`
gains two optional fields: `targets` (`["web", "windows"]` or `["windows"]`,
inferred from `itch_channels` when absent) and `executable` (inferred from
`display_name` when absent). `publish.ps1` exports web only unless `-Windows` is
passed; the build's manifest records its targets, and `-SkipBuild` and
`publish-itch.ps1` follow it (a web-only build skips the itch windows channel).
Web games deploy the export with `web.htaccess`, plus the Windows ZIP if built;
Windows-only games deploy their ZIP and a page from `download.html`. A game's
own `tools/publishing/web.htaccess` or `download.html` overrides the shared
one. A `licences/` folder ships beside the executable. The standard Godot
editor is found from `-GodotExe`, `GODOT_EXE`, or the installed copy in
`C:\Program Files\Godot`.

**Versions** (`publishing/PublisherVersion.ps1`): `config/version` in
`project.godot` is the only place a game's version lives. `publish.ps1` with
`-BuildOnly`, `-Production` or `-FTP` raises it (`-Bump patch|minor|major|none`,
default patch) before exporting and commits it as "Version 1.2.3 (release)"; a
failed build puts it back. Previews keep the number. `publish-itch.ps1` pushes
under the build's version and refuses a preview build. To ship one build to both
places, build once: `publish.ps1 -FTP -Windows`, then `publish-itch.ps1`.

## templates/game (new games)

`tools/New-Game.ps1 -Name "<Display Name>"` starts a game from the skeleton
(see README.md). Every part of it is a toolkit module wired the usual way, so
a game grown from it looks like the others: `main.gd` holds the
`settings_bundle` subclass (`game_settings.gd`), a `SettingsHost`, a
`ScreenSwitcher`, the `PauseMenu` (Back in play) and the `SignalsClient`; `save_game.gd` is a `JsonSave` with
a `Migrations` step table; `run.gd` keeps its randomness in its own generator
and saves it with `Det.save_state`; the layout is a fixed 1920x1080
(`canvas_items`, aspect `keep`, no `ScreenFit` and no Interface size); the title uses `Confirm.press_twice` and
`CreditsPage`; `tools/` has the check runner, the parse runner, a capture tour
using `input_feed.gd` and a title capture. Placeholders in the skeleton are
`__GAME_NAME__`, `__GAME_SLUG__`, `__EXE_NAME__`, `__ITCH_NAME__` and `__YEAR__`.
When a toolkit module changes how games wire it, change the skeleton with it.

## Suggested adoption order

1. **Publishing**: lowest risk, identical behaviour, removes three copies.
2. **Bindings and settings store**: the two copies are already near-identical.
3. **Balance, JsonIO, DataRules**: drop-in for small helpers.
4. **JsonSave**: replace hand-written save code, keeping each game's schema
   and migration.
5. **Settings panel, UiKit, check runner**: larger, per-game styling work.

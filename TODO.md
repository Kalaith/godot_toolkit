# Godot Toolkit TODO: what could be taken from the games

Surveyed 2026-11-16 across all 14 game folders (`auto_resolved`, `bound_god`,
`dawn_kingdom`, `dead_end_town`, `definitely_not_a_mimic`, `dreamspire`,
`moonlit_burrow`, `one_more_upgrade`, `personal_best`, `small_following`,
`spiritwright`, `the_enchanters_ledger`, `the_last_hearth`, `tiny_gods`).

Method: script names, header comments, function names and toolkit imports
were compared; apart from the hashed files, the bodies were not read line by
line. Each item needs its copies read side by side before it is lifted. The
rule from AGENTS.md applies: two or more games, mechanism only; rules,
content, art and text stay in the games.

## Potential options (found in two or more games)

Ordered roughly by how many games carry a copy and how alike the copies are.

### UI

- [x] **Screen fit** → `settings/screen_fit.gd`. Added and lifted
  2026-11-18 from spiritwright's `scripts/ui/screen_fit.gd` (commit
  `4a335a1`); each game's `TODO.md` has a "Screen fit" section pointing
  here. `watch(window, full, smallest)` sets `content_scale_size` on each
  resize: one unit per screen point between 1280x720 and 1920x1080, scaled
  up past 1920x1080, shrunk below 1280x720; `content_scale_factor` stays the
  Interface size's. Beyond spiritwright's copy: the sizes are arguments
  (personal_best and small_following may want a 1280x800 floor), it divides
  by `DisplayServer.screen_get_scale()` as moonlit_burrow does, it refits on
  `dpi_changed`, a second `watch` replaces the first, and `layout_size` /
  `is_wide` replace hardcoded 1280x720 reads. No game uses it yet:
  spiritwright still carries its own copy until it is switched over.
- [x] **Title backdrop** → `ui/title_backdrop.gd`. A byte-identical 36-line
  `title_backdrop.gd` (same hash) sits in 7 games: auto_resolved, bound_god,
  dreamspire, personal_best, small_following, spiritwright, the_last_hearth.
  The safest lift on this list. Done: all seven now mount the toolkit's.
- [x] **Ask-first confirmation** → `ui/confirm.gd`. Done: an inline box
  (`setup` / `ask`) used by personal_best, spiritwright (title, New Game+) and
  small_following; `press_twice` used by one_more_upgrade (Lab refund) and
  the_enchanters_ledger. Not moved: dreamspire's fusion panel rebuilds its
  button each refresh, moonlit_burrow refills one box for four questions,
  and one_more_upgrade's reset is a full modal; each could take the box later.
- [x] **Toasts and notices** → `ui/toasts.gd`. Done: auto_resolved
  (`hud.toast`), the_last_hearth (`hud.notice`) and tiny_gods (journal
  stack) push their own styled messages into it. Not moved: bound_god's
  notices are text that stays put, not toasts; dawn_kingdom's
  `town_notice.gd` is already one tidy component whose slide-in its
  `ui_offset_checks` inspect, so switching it means rewriting those checks.
- [x] **Credits and licences page** → `ui/engine_notices.gd`. The pages
  differ (a BBCode list, a component browser, a scrolling view), so only the
  engine text was lifted: bound_god (`credits_text.gd`, `write_licences.gd`),
  dawn_kingdom (`title_credits_panel.gd`) and one_more_upgrade
  (`credits_view.gd`) now read it from there. The other 11 games had no
  licence notice; on request (2026-11-17) each now opens `ui/credits_page.gd`
  from a Credits button on its title (dead_end_town: the pause menu's Help).
  Each page shows the engine notices only: no game bundles its own fonts or
  licence files, and no author lines were invented; add them per game.
- [x] **Settings wiring** → `settings/settings_bundle.gd`. spiritwright,
  moonlit_burrow and personal_best extend it; auto_resolved and
  one_more_upgrade hold one inside their `settings_flow.gd` (which still own
  the CanvasLayer the page opens on; one_more_upgrade builds its own page
  through `page_script`). Each keeps only defaults, buses, sections, words
  and its extras.
### Feedback

- [x] **Floating text** → `fx/float_text.gd`. spiritwright (`battle_view`),
  the_last_hearth (`battle_stage`) and tiny_gods (`island_view`) now use it.
  Checked and left: one_more_upgrade's numbers are one kind in a mixed
  effect list (sparks, rings, goo) sharing life and velocity; dreamspire's
  tower is 3D and draws no floating strings.

### Audio

- [x] **Cue bank** → `audio/cue_bank.gd`. auto_resolved,
  definitely_not_a_mimic, the_last_hearth and dreamspire name their cues
  once with level and cooldown. Left, each for a reason found on reading:
  tiny_gods plays the same sounds at different levels from two paths, so a
  table would change its mix; one_more_upgrade has a data-driven bank with
  its own gate (next item); bound_god's cues are mostly unlimited with a
  level set by the moment (thunder by distance) and captions; small_following
  plays its own audio files through dedicated per-channel players;
  moonlit_burrow has no git repo yet.
- [x] **Event-to-cue gate** → `audio/cue_gate.gd`. dawn_kingdom
  (`audio_cue_gate.gd`, in milliseconds) and one_more_upgrade
  (`sound_gate.gd`, which keeps its event table and pitch) limit through it;
  one_more_upgrade's audio check gives identical starts and drops.
- [x] **Music player** → `audio/music_player.gd`. one_more_upgrade (menu
  and fight loops, fatigue layer) and dreamspire (composed songs, still
  written on its worker thread) crossfade through it. bound_god's
  `music_director.gd` is a generative score (notes over a drone chosen by
  mood), not a song player, so it stays.

### Simulation

- [x] **Tick driver** → `core/tick_pump.gd` (frame time to whole ticks,
  with caps). the_last_hearth (`sim_driver.gd`), auto_resolved,
  one_more_upgrade, dawn_kingdom and dead_end_town now run their loops
  through it, each keeping its own stop rule. bound_god's `sim_driver.gd`
  stays: its pump is a few lines inside resting, meditation, region
  following and a wall-clock frame budget checked before each step.
- [x] **Grid pathfinding** → `core/grid_paths.gd`. the_last_hearth
  (`pathing.gd`) and tiny_gods (`nav.gd`, whose sim check output is
  byte-identical) route through it. Left: dead_end_town's `routes.gd` keeps
  two grids in world pixels plus line-of-sight and safe-route rules around
  them, and small_following's `nav_grid.gd` hands a bare AStarGrid2D to
  `helper.gd` and `abbey_procession.gd`; either could take `block_rect` and
  `route` when next reworked. The `AStar3D` users (bound_god, dawn_kingdom)
  stay as they are.
- [x] **Launch options** → `settings/launch_args.gd` (`value`, `int_value`,
  `has`). definitely_not_a_mimic, tiny_gods and one_more_upgrade (`--seed=`,
  `--no-save`), dead_end_town (`--no-save`), dreamspire (`session.user_arg`)
  and bound_god (`--smoke`, `--promo-background`) read through it. Left:
  bound_god's `capture.request` (fills only the keys given) and the many
  `tools/` and `tools/scratch/` probes. The "what the title hands the main
  scene" half of this item is each game's own `session.gd` state, not a
  mechanism.

### Storage

- [x] **Migration chain** → `storage/migrations.gd`. spiritwright
  (`save_schema.gd`, seven steps) and dead_end_town (`save_migrations.gd`,
  43 schemas, steps no longer call each other) run through it; probes
  migrating old saves gave identical JSON before and after (86 cases in
  dead_end_town, both accepted and rejected). bound_god's
  `save_migration.gd` is not a chain (each section fills its own fields by
  comparing versions) and stays.

### Testing

- [x] **Title capture** → `testing/title_capture.gd`. auto_resolved,
  bound_god, dawn_kingdom, dreamspire, personal_best, small_following,
  spiritwright and the_last_hearth keep only size, label and their
  `--details` step; small_following's and spiritwright's recaptures matched
  the committed images (spiritwright's new-game shot now shows the focused
  Keep it). one_more_upgrade's already runs on `CaptureRunner`.
- [x] **Check module base** → `testing/check_module.gd` (`_check`,
  `verdict`). spiritwright's and moonlit_burrow's `tools/checks/check_module.gd`
  extend it and keep their catalog and builders (moonlit_burrow's change is
  uncommitted: that folder has no git repository yet).

## In two or more games, but probably not generic

Listed so they are not rediscovered; lift only if a shared core appears.

- **Figures and portraits**: bound_god (turned 3D meshes, pose table),
  dreamspire (spline tubes on a skeleton), personal_best (2D side-on),
  auto_resolved (shape people). Four techniques, one idea; at most a shared
  pose-easing helper.
- **Cameras**: bound_god (orbiting spring arm), dreamspire (tilted, 90°
  steps), auto_resolved (2D follow and overview). No common shape.
- **Weather**: bound_god (spells by season), dreamspire (by day number);
  falling-particle views in bound_god and spiritwright. `Det.weighted_key`
  already covers the shared roll.
- **Title menu shell**: read side by side on 2026-11-16. The ten
  `title_screen.gd` files share intent (Continue / New / Settings / Quit)
  but not shape: seed rows (bound_god, the_last_hearth), a naming flow
  (dreamspire), a slot picker (moonlit_burrow), a level list
  (small_following), a help page (the_enchanters_ledger), and four style
  systems. The common pieces are already one-liners (`Display.can_quit()`,
  the version from `ProjectSettings`) or are their own items (ask-first
  confirmation, credits page). bound_god and dreamspire now hide Quit on the
  web like the rest. The broken-data list in bound_god, dreamspire and
  the_last_hearth is a dozen lines of each game's own style; lift it only
  if the games move to `UiKit`.
- **Pause menu**: bound_god and one_more_upgrade, read side by side on
  2026-11-16. Two style systems and opposite rules (bound_god's world keeps
  running behind it; one_more_upgrade stops its clock and banks goo on
  abandon). What they share, a dimmed list of buttons with focus on the
  first and Esc to resume, is already `UiKit`, `ui/focus.gd` and
  `ui/confirm.gd`.
- **First-run tips**: read 2026-11-16. Only one_more_upgrade keeps a
  "seen once" record (`tips_seen` in its meta save); dead_end_town's tips
  are simulation rules ("the first tip whose moment has come"), and the
  how-to-play pages are content. One game, so not eligible yet.
- **Save slot picker**: read 2026-11-16. The shared core is ~15 lines and
  the two games disagree on it: dead_end_town keeps slot 1 under the old
  file name, moonlit_burrow copies the old file into `_1`. The pickers
  differ (a cycling button; a screen of rows). Moving either game's files
  would risk saves for little gain. Game note: dead_end_town's
  `save_slots.summary` reads raw JSON, so a torn main file shows
  "unreadable" even when its `.bak` would load.
- **Chronicle**: bound_god and the_last_hearth, read side by side on
  2026-11-17. Same idea, different shape: bound_god's entries are {kind,
  place, args, cause, agents, known} with no cap or validation;
  the_last_hearth's are {key, args} with a cap, validation and whole-number
  restore. Sharing one would change bound_god's save format (a migration)
  to save about 20 lines.
- **Seed sweeps and play bots**: read 2026-11-17. The shared idea is one
  comparison (play a seed twice, compare); the rest is each game's scripted
  players and report (one_more_upgrade's worker-thread jobs, tiny_gods'
  milestones, definitely_not_a_mimic's strategy table). A helper would save
  nothing; `testing/check_runner.gd` already runs the verdicts.
- **Build smoke test**: only bound_god has one (`--smoke` in the release
  build: boot, raise a world, save, reload, compare, quit). dreamspire's
  `tools/scratch/smoke.gd` is a one-off scenario probe and dawn_kingdom's
  "smoke" is chimney smoke. One game: not eligible yet.
- **Unused names without repeats**: moonlit_burrow, tiny_gods, bound_god.
  A few lines each.
- **Easing helpers**: bound_god, dawn_kingdom, dead_end_town, dreamspire,
  personal_best matched by keyword; unconfirmed.

## Already in the toolkit, still duplicated in games

Adoption, not extraction; each needs an explicit request for that game.

- **`core/data_files.gd`**: only the_last_hearth uses it. Nine games carry a
  `catalog.gd` loader (auto_resolved, dead_end_town, definitely_not_a_mimic,
  moonlit_burrow, one_more_upgrade, personal_best, spiritwright,
  the_enchanters_ledger, tiny_gods) and bound_god and dreamspire a
  `data.gd`. If the registry does not fit them, that is a toolkit gap worth
  noting here.
- **`ui/palette.gd`, `ui/ui_kit.gd`**: hand-written `style.gd` in bound_god,
  dreamspire, moonlit_burrow and spiritwright (the last two share a
  lineage).
- **`ui/settings_panel.gd`**: hand-built settings screens in bound_god (293
  lines) and small_following (470).
- **`testing/check_runner.gd`**: stand-alone `sim_check.gd` in
  definitely_not_a_mimic, one_more_upgrade and tiny_gods; separate
  `check_*.gd` scripts in dead_end_town.
- **`testing/capture_runner.gd`**: bound_god, dawn_kingdom and dreamspire
  capture without it.

## One game only (not yet eligible)

- Data-driven synth recipes (`data/audio.json` → streams): one_more_upgrade.
- Song composer rendered on a worker thread: dreamspire.
- Thousands separators for big numbers: one_more_upgrade.
- Steam integration: one_more_upgrade.

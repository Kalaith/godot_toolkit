# Godot Toolkit TODO

Outstanding agent tasks only. Finished lifts and settled "leave it" calls are
in git history (this file before 2026-11-25). The rule from AGENTS.md
applies: two or more games, mechanism only; rules, content, art and text stay
in the games.

## To check

- [ ] **Easing helpers**: bound_god, dawn_kingdom, dead_end_town, dreamspire
  and personal_best matched by keyword only. Read the copies side by side;
  lift if a shared mechanism is there, otherwise drop this item.
- [ ] **`core/data_files.gd` fit**: only the_last_hearth uses it. Nine games
  carry a `catalog.gd` loader (auto_resolved, dead_end_town,
  definitely_not_a_mimic, moonlit_burrow, one_more_upgrade, personal_best,
  spiritwright, the_enchanters_ledger, tiny_gods) and bound_god and
  dreamspire a `data.gd`. Read them against the registry; note any gap here
  as a toolkit task.

## Adoption (each needs an explicit request for that game)

The toolkit already has these; the games still carry their own.

- [ ] **`ui/palette.gd`, `ui/ui_kit.gd`**: hand-written `style.gd` in
  bound_god, dreamspire, moonlit_burrow and spiritwright.
- [ ] **`ui/settings_panel.gd`**: hand-built settings screens in bound_god
  (293 lines) and small_following (470).
- [ ] **`testing/check_runner.gd`**: stand-alone `sim_check.gd` in
  definitely_not_a_mimic, one_more_upgrade and tiny_gods; separate
  `check_*.gd` scripts in dead_end_town.
- [ ] **`testing/capture_runner.gd`**: bound_god, dawn_kingdom and dreamspire
  capture without it.

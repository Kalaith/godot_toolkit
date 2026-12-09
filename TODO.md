# Godot Toolkit TODO

Outstanding agent tasks only. Finished lifts and settled "leave it" calls are
in git history. The rule from AGENTS.md applies: two or more games, mechanism
only; rules, content, art and text stay in the games.

## To check

- [ ] **Pad A does not press focused buttons in four games.** Godot 4.7's
  default `ui_accept` is Enter, keypad Enter and Space only, so a pad can move
  focus but never press a button unless the project adds joypad button 0 to
  `ui_accept` (dreamspire, moonlit_burrow, spiritwright, the_enchanters_ledger
  and tiny_gods did on 26 November, none of them with A on a game action;
  auto_resolved, dead_end_town, one_more_upgrade and personal_best already had
  it). Still without, each with A on a game action: bound_god (`jump`),
  dawn_kingdom (`interact`, Speak), definitely_not_a_mimic (`revert`,
  `attract`, `chomp`), small_following (`next_round`). the_last_hearth took it on 26 November too (A is also
  `interact`; its talk guard keeps one press from doing both). Where A is also a game action, check a focused button and the
  action do not both fire on one press before adding it; a toolkit helper
  (input/) that adds it at startup would keep project files out of it.

## Adoption

The toolkit already has these; the games still carry their own.

- [ ] **Hidden-desktop `Capture.ps1`** (9 December 2026): only manyfolk has it.
  Every other game's `tools/Capture.ps1` still opens an off-screen window; run
  `Sync-Project.ps1` on each and commit it there. The off-screen window also
  broke manyfolk's pad tour (D-pad focus), which passes on the hidden desktop.

- [ ] **`core/data_files.gd`**: bound_god's and dreamspire's `data.gd` (a
  static cache of named files with lookups by id) now fit the registry:
  catalogs in several files register a list of paths, and numeric ids are
  found as ints. The nine `catalog.gd` loaders read each file once inside a
  `load_all` and build their own tables, so the registry would add little
  there.

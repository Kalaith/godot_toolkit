# Godot Toolkit TODO

Outstanding agent tasks only. Finished lifts and settled "leave it" calls are
in git history. The rule from AGENTS.md applies: two or more games, mechanism
only; rules, content, art and text stay in the games.

## To check

- [ ] **Interface size above 100 % overflows the smallest window.**
  `settings/screen_fit.gd` sets `content_scale_size` from the window alone and
  leaves `content_scale_factor` to the Interface size, so at a 1280x720 window
  (layout already at `SMALLEST`) a 125 % scale lays out only 1024x576 of room
  and cuts off the right column and bottom row (seen in the_enchanters_ledger,
  26 November; every game with a 125 % slider shares it). Either cap the
  effective scale so the layout never drops below `SMALLEST`, or let the fit
  divide by the factor. Check one game at 1280x720 and 125 % after.

## Adoption (each needs an explicit request for that game)

The toolkit already has these; the games still carry their own.

- [ ] **`core/data_files.gd`**: bound_god's and dreamspire's `data.gd` (a
  static cache of named files with lookups by id) now fit the registry:
  catalogs in several files register a list of paths, and numeric ids are
  found as ints. The nine `catalog.gd` loaders read each file once inside a
  `load_all` and build their own tables, so the registry would add little
  there.

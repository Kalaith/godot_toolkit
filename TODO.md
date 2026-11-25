# Godot Toolkit TODO

Outstanding agent tasks only. Finished lifts and settled "leave it" calls are
in git history. The rule from AGENTS.md applies: two or more games, mechanism
only; rules, content, art and text stay in the games.

## To check

Nothing open.

## Adoption (each needs an explicit request for that game)

The toolkit already has these; the games still carry their own.

- [ ] **`core/data_files.gd`**: bound_god's and dreamspire's `data.gd` (a
  static cache of named files with lookups by id) now fit the registry:
  catalogs in several files register a list of paths, and numeric ids are
  found as ints. The nine `catalog.gd` loaders read each file once inside a
  `load_all` and build their own tables, so the registry would add little
  there.

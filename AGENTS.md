# Godot Toolkit

The shared library for WebHatchery's Godot games, not a game. Read `README.md` and `GODOT_TOOLKIT.md` before changing anything; for Steam store, pricing, demo or language work, read `publishing/steam-regional-publishing.md`.

- A change here reaches every linked game. Keep public functions and signals backwards compatible, or say which games break and how.
- Move something in only when two or more games need it. Game rules, content, art and text stay in the games.
- When a module lands or improves, move the games with their own copy over to it in the same piece of work, committing in each game's repository.
- Never declare `class_name`. Configuration comes from the caller; no game names or paths in the library.
- Code must work under both the Compatibility and Forward+ renderers, at 1920x1080.
- Checks: `tools/parse_all.gd` and `tools/self_checks.gd`. Try the publisher with `-DryRun` only; never deploy from here.
- Commit messages say what changed for the games that use the toolkit.

## Shared WebHatchery Godot standards

The same in every WebHatchery Godot project; change all together.

- **Size limits:** files stay under 800 lines, functions under 400. Split by responsibility; never squeeze lines together or strip comments to fit.
- **Commits:** commit each feature or fix when it works, and finish with a clean tree. Don't push or publish unless asked.
- **Commit messages:** one present-tense line, under ~100 characters, no trailing period, saying what changed as the player feels it, then a lowercase tag for what it technically is:

  ```
  A prayer at the tree now feeds the god's Favour (shrine favour)
  Builders no longer wall themselves into the cottage they are raising (site reservation fix)
  No script over 800 lines: split main and the ritual screen (refactor)
  ```

- **Code:** Godot 4.7.2, statically typed GDScript. Rules code stays out of the scene tree; balance and content live in `data/`.
- **Visual changes:** 1920x1080 is the only target resolution: design, capture (`--size=1920x1080`) and check at that size, and don't write other sizes into code, docs or TODOs. Capture the screen and look at it before saying it works. Captures go in `docs/verification/`, overwriting the old one.
- **Headless runs:** use `"C:\Program Files\Godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/<script>.gd`. Never `powershell -File Run.ps1 -GameArgs ...`: it drops `--headless` and opens a game window.
- **Toolkit link:** `addons/hatchery` is a junction to `../godot_toolkit`. Before deleting or copying a project, remove it with `cmd /c rmdir addons\hatchery`; a recursive delete goes through it and destroys the toolkit.

extends RefCounted
## The game's own command-line options, the ones after `--`:
##
##     godot --path . -- --seed=42 --no-save --capture=title
##
## `value("seed")` is "42", `int_value("seed", -1)` is 42, `has("no-save")` is
## true. Each call takes the list to read as an optional last argument (for
## checks); without it the process's user arguments are read. Presentation
## only: simulation code is handed what these return.


static func _list(args: Variant) -> PackedStringArray:
	return OS.get_cmdline_user_args() if args == null else PackedStringArray(args)


## The text after `--name=`, or `fallback` when the option is not given.
static func value(name: String, fallback: String = "", args: Variant = null) -> String:
	var prefix: String = "--%s=" % name
	for argument in _list(args):
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return fallback


## `--name=<whole number>` as an int, or `fallback` when it is missing or not
## a whole number.
static func int_value(name: String, fallback: int = 0, args: Variant = null) -> int:
	var text: String = value(name, "", args)
	return int(text) if text.is_valid_int() else fallback


## Whether the bare flag `--name` was given.
static func has(name: String, args: Variant = null) -> bool:
	return _list(args).has("--" + name)

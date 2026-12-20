extends SceneTree
## Drives the real game and saves screenshots, for checking visuals by looking
## at them. Needs a rendering window (not --headless). A game's
## tools/capture.gd extends it and scripts the tour:
##
##     extends "res://addons/hatchery/testing/capture_runner.gd"
##     func tour() -> void:
##         var main: Node = await open_scene("res://scenes/main.tscn")
##         await shot("01_title")
##         main.start_game()
##         await seconds(1.5)
##         await shot("02_map")
##
## Run: godot --path . --script res://tools/capture.gd -- [--size=1920x1080]
##
## Input as a player gives it goes through the helpers below (input_feed.gd):
## `await press_pad(JOY_BUTTON_A)`, `press_key`, `press_action`, `click`,
## `tap`, `tap_control`, `hold_pad`, `hold_key`, `hold_action`, `stick`.
##
## Shots are written flat to the game's docs/verification/ (see capture_paths.gd)
## as stable `<name>.png`, overwriting the previous capture of the same screen.
## A game does not pass an output directory; one is accepted only for checks of
## this runner itself. Exits 1 when any shot could not be saved.

const CapturePaths = preload("res://addons/hatchery/testing/capture_paths.gd")
const InputFeed = preload("res://addons/hatchery/testing/input_feed.gd")

var out_dir: String = CapturePaths.directory()
var shots: Array[String] = []
## Set when a shot could not be saved; the run then exits 1.
var failed: bool = false
## The window asked for with --size; zero keeps the project's own size.
var requested_size := Vector2i.ZERO


func _init() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--size="):
			var parts: PackedStringArray = argument.trim_prefix("--size=").split("x")
			if parts.size() == 2:
				requested_size = Vector2i(int(parts[0]), int(parts[1]))
		elif not argument.begins_with("--"):
			out_dir = argument
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


## The scripted tour. Override in the game's capture script.
func tour() -> void:
	pass


func _run() -> void:
	# Shots need exact sizes: a game that starts maximized or full screen
	# would otherwise keep the screen's size, or fall back to its restore size
	# on the first resize.
	root.mode = Window.MODE_WINDOWED
	# Set once the window exists: a size set in _init is overwritten when the
	# project's window is created.
	if requested_size.x > 0 and requested_size.y > 0:
		root.size = requested_size
	await frames(2)
	await tour()
	print("Saved %d capture(s) to %s" % [shots.size(), ProjectSettings.globalize_path(out_dir)])
	quit(1 if failed else 0)


## Instantiates `path` under the root and waits for it to settle.
func open_scene(path: String, settle_frames: int = 10) -> Node:
	var node: Node = load(path).instantiate()
	root.add_child(node)
	await frames(settle_frames)
	return node


func frames(count: int) -> void:
	for i in range(count):
		await process_frame


func seconds(duration: float) -> void:
	await create_timer(duration).timeout


## Saves the current frame as `<out_dir>/<name>.png`.
func shot(name: String) -> String:
	await RenderingServer.frame_post_draw
	var path: String = out_dir.path_join(name + ".png")
	var error: Error = root.get_texture().get_image().save_png(path)
	if error != OK:
		push_error("Could not save capture " + path)
		failed = true
		return ""
	shots.append(path)
	return path


## Input a player would give; see input_feed.gd. `hold` is frames between the
## press and the release, `after` frames once released.
func press_pad(button: JoyButton, hold: int = 1, after: int = 1) -> void:
	await InputFeed.press_pad(self, button, hold, after)


func press_key(code: Key, hold: int = 1, after: int = 1) -> void:
	await InputFeed.press_key(self, code, hold, after)


func press_action(action: StringName, hold: int = 1, after: int = 1) -> void:
	await InputFeed.press_action(self, action, hold, after)


func click(at: Vector2, hold: int = 1, after: int = 1, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await InputFeed.click(self, at, hold, after, button)


func tap(at: Vector2, hold: int = 1, after: int = 1) -> void:
	await InputFeed.tap(self, at, hold, after)


func tap_control(control: Control, hold: int = 1, after: int = 1) -> bool:
	return await InputFeed.tap_control(self, control, hold, after)


func hold_pad(button: JoyButton, duration: float) -> void:
	await InputFeed.hold_pad(self, button, duration)


func hold_key(code: Key, duration: float) -> void:
	await InputFeed.hold_key(self, code, duration)


func hold_action(action: StringName, duration: float) -> void:
	await InputFeed.hold_action(self, action, duration)


func stick(axis: JoyAxis, value: float, duration: float) -> void:
	await InputFeed.stick(self, axis, value, duration)

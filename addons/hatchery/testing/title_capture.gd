extends SceneTree
## A focused, silent capture of the real startup screen: the main scene opens
## at the game's window size, settles, and is saved flat to
## docs/verification/<label>.png. With `-- --details`, `details()` runs next
## to capture what the title opens (a new-game question, a naming step).
## A game's tools/capture_title.gd extends it:
##
##     extends "res://addons/hatchery/testing/title_capture.gd"
##     func window_size() -> Vector2i: return Vector2i(1920, 1080)
##     func label() -> String: return "01_title"
##     func details() -> void:
##         main.screen.has_save = true
##         main.screen._on_new_game()
##         await seconds(0.3)
##         await shot("title_new_game")
##
## Run: godot --path . --audio-driver Dummy --script res://tools/capture_title.gd [-- --details]
## Exits 1 when any shot could not be saved.

const CapturePaths = preload("res://addons/hatchery/testing/capture_paths.gd")
const LaunchArgs = preload("res://addons/hatchery/settings/launch_args.gd")

## The game's main scene, once it is up.
var main: Node
var _failed: bool = false


## The game's one capture size.
func window_size() -> Vector2i:
	return Vector2i(1920, 1080)


## The startup shot's name.
func label() -> String:
	return "title"


## How long the title settles before the shot.
func settle_seconds() -> float:
	return 1.5


## Extra shots taken with --details; nothing by default.
func details() -> void:
	pass


func _initialize() -> void:
	root.size = window_size()
	_capture.call_deferred()


func _capture() -> void:
	# A game that starts maximized or full screen keeps the screen's size
	# until it is windowed; the shot needs the game's capture size.
	root.mode = Window.MODE_WINDOWED
	root.size = window_size()
	await process_frame
	await process_frame
	var scene: PackedScene = load(str(ProjectSettings.get_setting("application/run/main_scene")))
	main = scene.instantiate()
	root.add_child(main)
	current_scene = main
	await seconds(settle_seconds())
	await shot(label())
	if LaunchArgs.has("details"):
		await details()
	main.queue_free()
	await process_frame
	quit(1 if _failed else 0)


func seconds(duration: float) -> void:
	await create_timer(duration).timeout


## Saves the window as docs/verification/<name>.png once the frame is drawn.
func shot(name: String) -> Error:
	await RenderingServer.frame_post_draw
	CapturePaths.directory()
	var error: Error = root.get_texture().get_image().save_png(CapturePaths.file(name))
	print("CAPTURE %s: %s" % [name, error_string(error)])
	if error != OK:
		_failed = true
	return error

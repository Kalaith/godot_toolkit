extends "res://addons/hatchery/testing/title_capture.gd"
## The startup screen alone, at the game's capture size.
## Run: godot --path . --audio-driver Dummy --script res://tools/capture_title.gd


func window_size() -> Vector2i:
	return Vector2i(1920, 1080)


func label() -> String:
	return "title"

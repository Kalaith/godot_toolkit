extends "res://addons/hatchery/testing/capture_runner.gd"
## Screens tour, played with real input (gamepad here): the title, a new game
## after one step, the settings page over it, and back to the title with a
## save to continue. Saving is off for the run (main turns it off under a
## script), so the player's save is never touched.
## Run: .\tools\Capture.ps1


func tour() -> void:
	var main: Node = await open_scene("res://scenes/main.tscn")
	await shot("title")
	# No save yet, so focus starts on New game: A presses it.
	await press_pad(JOY_BUTTON_A, 1, 4)
	await press_action("interact", 1, 4)
	await shot("play")
	await press_pad(JOY_BUTTON_START, 1, 6)
	await shot("settings")
	await press_pad(JOY_BUTTON_START, 1, 4)
	# B pauses rather than leaving; the menu's third button saves and leaves.
	await press_pad(JOY_BUTTON_B, 1, 6)
	if not main.pause.is_open():
		push_error("B did not open the pause menu")
		failed = true
	await shot("pause")
	await press_pad(JOY_BUTTON_DPAD_DOWN, 1, 2)
	await press_pad(JOY_BUTTON_DPAD_DOWN, 1, 2)
	await press_pad(JOY_BUTTON_A, 1, 6)
	if main.run != null:
		push_error("Save and quit did not leave the play screen")
		failed = true
	await shot("title_after_play")

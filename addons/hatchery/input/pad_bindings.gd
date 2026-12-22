extends RefCounted
## One rebindable gamepad button per listed action; sticks, triggers and every
## keyboard event stay intact. Every listed action needs a default button in
## project.godot.
##
## A mapping is {action: button_index}. Errors are codes, worded by the game or
## by `describe`: "bind_unknown", "bind_button_fixed",
## "bind_button_taken|<button name>|<other action>"

const NAMES: Array[String] = [
	"A / Cross", "B / Circle", "X / Square", "Y / Triangle", "Back / Select", "Guide",
	"Start", "Left stick press", "Right stick press", "Left bumper", "Right bumper",
	"D-pad up", "D-pad down", "D-pad left", "D-pad right", "Misc button",
	"Paddle 1", "Paddle 2", "Paddle 3", "Paddle 4", "Touchpad",
]

## action -> player-facing label, in display order.
var actions: Dictionary
## Buttons the game keeps for itself (e.g. Start for settings, B for back).
var reserved: Array[int] = []
## When an action is newer than a saved mapping and its default button is taken,
## it gets the first free button from this list.
var spares: Array[int] = [
	JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER,
	JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_BACK, JOY_BUTTON_A,
	JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT,
]


func _init(action_labels: Dictionary, fixed_buttons: Array[int] = []) -> void:
	actions = action_labels
	reserved = fixed_buttons


func defaults() -> Dictionary:
	var result: Dictionary = {}
	for action in actions:
		var setting: String = "input/" + action
		if not ProjectSettings.has_setting(setting):
			push_error("No input action in project.godot for " + action)
			continue
		for event in ProjectSettings.get_setting(setting).events:
			if event is InputEventJoypadButton:
				result[action] = int(event.button_index)
				break
		if not result.has(action):
			push_error("No default gamepad button in project.godot for " + action)
	return result


func allowed(button: int) -> bool:
	return button >= 0 and button < NAMES.size() and not button in reserved


## Saved mappings may omit actions added since they were written: `normalized`
## gives those a button.
func valid(mapping: Variant) -> bool:
	if not mapping is Dictionary:
		return false
	for action in mapping:
		if not actions.has(action):
			return false
	var used: Array[int] = []
	for action in mapping:
		var button: Variant = mapping[action]
		if not (button is int or button is float) or not is_finite(float(button)) or float(button) != floorf(float(button)):
			return false
		if not allowed(int(button)) or used.has(int(button)):
			return false
		used.append(int(button))
	return true


func change_error(mapping: Dictionary, action: String, button: int) -> String:
	if not actions.has(action):
		return "bind_unknown"
	if not allowed(button):
		return "bind_button_fixed"
	for other in actions:
		if other != action and int(mapping[other]) == button:
			return "bind_button_taken|%s|%s" % [button_name(button), other]
	return ""


## A validated mapping with integral buttons (JSON numbers arrive as floats);
## actions missing from it take their default button, or a spare when the
## player already uses that button elsewhere.
func normalized(mapping: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	var used: Array[int] = []
	for action in mapping:
		used.append(int(mapping[action]))
	var fresh: Dictionary = defaults()
	for action in actions:
		if mapping.has(action):
			result[action] = int(mapping[action])
			continue
		var button: int = int(fresh[action])
		for spare in [button] + spares:
			if allowed(spare) and not used.has(spare):
				button = spare
				break
		result[action] = button
		used.append(button)
	return result


func apply(mapping: Dictionary) -> void:
	for action in actions:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		Input.action_release(action)
		var other_events: Array[InputEvent] = []
		for event in InputMap.action_get_events(action):
			if not event is InputEventJoypadButton:
				other_events.append(event)
		InputMap.action_erase_events(action)
		for event in other_events:
			InputMap.action_add_event(action, event)
		if mapping.has(action):
			var pad := InputEventJoypadButton.new()
			pad.button_index = int(mapping[action])
			InputMap.action_add_event(action, pad)


func describe(error: String) -> String:
	var parts: PackedStringArray = error.split("|")
	match parts[0]:
		"":
			return ""
		"bind_button_fixed":
			return "That button cannot be assigned."
		"bind_button_taken":
			return "%s is already assigned to %s. Choose another button." % [parts[1], actions.get(parts[2], parts[2])]
	return "Unknown binding."


static func button_name(button: int) -> String:
	return NAMES[button] if button >= 0 and button < NAMES.size() else "Button %d" % button

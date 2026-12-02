extends RefCounted
## Real input events for checks and capture tours: a gamepad press, a key, an
## action, a click or a finger, sent through `Input` so the game sees them the
## way it sees a player (the input map, focus, GUI and `_unhandled_input`).
## Every helper is static and takes the running SceneTree for its waits, so a
## check module or a helper object can use it as well as a tour:
##
##     const InputFeed = preload("res://addons/hatchery/testing/input_feed.gd")
##     await InputFeed.press_pad(tree, JOY_BUTTON_A)
##     await InputFeed.stick(tree, JOY_AXIS_LEFT_X, 1.0, 0.5)
##     InputFeed.send(InputFeed.key(KEY_E, true))    # no waits: down only
##
## `hold` counts frames between the press and the release, `after` frames once
## released. Games differ in how long a press must last (some read a button
## only on a later frame), so both are arguments; the defaults are one frame.
## A capture tour has the same helpers as methods (capture_runner.gd).


## Sends one event as if from the device.
static func send(event: InputEvent) -> void:
	Input.parse_input_event(event)


static func pad_button(button: JoyButton, pressed: bool, device: int = 0) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = pressed
	event.pressure = 1.0 if pressed else 0.0
	return event


static func pad_axis(axis: JoyAxis, value: float, device: int = 0) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	return event


## A key with both its logical and physical code, so bindings stored either
## way match it.
static func key(code: Key, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	return event


static func action(name: StringName, pressed: bool) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = pressed
	event.strength = 1.0 if pressed else 0.0
	return event


static func mouse_button(at: Vector2, pressed: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = at
	event.global_position = at
	event.pressed = pressed
	if pressed:
		event.button_mask = mouse_mask(button)
	return event


static func mouse_motion(at: Vector2, relative: Vector2 = Vector2.ZERO, held: MouseButton = MOUSE_BUTTON_NONE) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = relative
	if held != MOUSE_BUTTON_NONE:
		event.button_mask = mouse_mask(held)
	return event


## The held-buttons mask for one mouse button (left 1, right 2, middle 4, ...).
static func mouse_mask(button: MouseButton) -> int:
	return 1 << (int(button) - 1)


static func touch(at: Vector2, pressed: bool, index: int = 0) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	return event


static func touch_drag(at: Vector2, relative: Vector2, index: int = 0) -> InputEventScreenDrag:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	event.relative = relative
	return event


static func frames(tree: SceneTree, count: int) -> void:
	for i in range(count):
		await tree.process_frame


static func seconds(tree: SceneTree, duration: float) -> void:
	await tree.create_timer(duration).timeout


## Sends `down`, waits `hold` frames, sends `up`, waits `after` frames.
static func press(tree: SceneTree, down: InputEvent, up: InputEvent, hold: int = 1, after: int = 1) -> void:
	send(down)
	await frames(tree, hold)
	send(up)
	await frames(tree, after)


static func press_pad(tree: SceneTree, button: JoyButton, hold: int = 1, after: int = 1) -> void:
	await press(tree, pad_button(button, true), pad_button(button, false), hold, after)


static func press_key(tree: SceneTree, code: Key, hold: int = 1, after: int = 1) -> void:
	await press(tree, key(code, true), key(code, false), hold, after)


static func press_action(tree: SceneTree, name: StringName, hold: int = 1, after: int = 1) -> void:
	await press(tree, action(name, true), action(name, false), hold, after)


## Points the mouse at `at` (one frame, for hover), then presses and releases.
static func click(tree: SceneTree, at: Vector2, hold: int = 1, after: int = 1, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	send(mouse_motion(at))
	await tree.process_frame
	await press(tree, mouse_button(at, true, button), mouse_button(at, false, button), hold, after)


static func tap(tree: SceneTree, at: Vector2, hold: int = 1, after: int = 1, index: int = 0) -> void:
	await press(tree, touch(at, true, index), touch(at, false, index), hold, after)


## A tap on the middle of `control`; false (and an error) when it is gone or
## hidden, so a tour notices a missing button instead of tapping empty space.
static func tap_control(tree: SceneTree, control: Control, hold: int = 1, after: int = 1) -> bool:
	if not is_instance_valid(control) or not control.is_visible_in_tree():
		push_error("InputFeed: nothing to tap at %s" % [control])
		return false
	await tap(tree, control.get_global_rect().get_center(), hold, after)
	return true


## Holds a button down for `duration` seconds (walking while a direction is
## held), then releases it and waits one frame.
static func hold_pad(tree: SceneTree, button: JoyButton, duration: float) -> void:
	await _held(tree, pad_button(button, true), pad_button(button, false), duration)


static func hold_key(tree: SceneTree, code: Key, duration: float) -> void:
	await _held(tree, key(code, true), key(code, false), duration)


static func hold_action(tree: SceneTree, name: StringName, duration: float) -> void:
	await _held(tree, action(name, true), action(name, false), duration)


## Pushes a stick axis to `value` for `duration` seconds, then back to rest.
static func stick(tree: SceneTree, axis: JoyAxis, value: float, duration: float) -> void:
	await _held(tree, pad_axis(axis, value), pad_axis(axis, 0.0), duration)


static func _held(tree: SceneTree, down: InputEvent, up: InputEvent, duration: float) -> void:
	send(down)
	await seconds(tree, duration)
	send(up)
	await tree.process_frame

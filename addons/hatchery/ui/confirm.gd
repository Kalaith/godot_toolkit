extends BoxContainer
## Ask first before something is lost ("a new game would replace this save").
## Two shapes, both built from controls the game has already styled:
##
## An inline box: a prompt, a button that goes ahead and a button that keeps
## things as they are. `ask(opener)` shows it, focuses the safe choice and
## scrolls it into view; keeping (or `cancel_action`, Esc / B) hides it and
## gives focus back to the opener.
##
##     var confirm := Confirm.new()
##     confirm.setup(ui.wrapped("Start over?"), ui.button("Start over"), ui.button("Keep it"))
##     confirm.confirmed.connect(func() -> void: new_requested.emit())
##     column.add_child(confirm)
##     ...
##     confirm.ask(new_button)
##
## Press twice: `Confirm.press_twice(button, "Press again to erase", erase)`.
## The first press only changes the words; the second goes ahead. Moving the
## focus away puts the words back.

signal confirmed
signal kept

const ARMED_META: StringName = &"hatchery_confirm_text"

## Pressing this while the box is open keeps things as they are; empty turns
## it off.
var cancel_action: StringName = &"ui_cancel"
var prompt: Control
var yes_button: Button
var keep_button: Button
var _opener: Control


func _init() -> void:
	vertical = true
	visible = false


## Adds the prompt and both buttons, in that order. Their pressed signals are
## wired here; the game only styles them. A control that already has a parent
## (say a row of the two buttons the game put inside this box) stays there.
func setup(prompt_control: Control, yes: Button, keep: Button) -> void:
	prompt = prompt_control
	yes_button = yes
	keep_button = keep
	for control: Control in [prompt, yes_button, keep_button]:
		if control != null and control.get_parent() == null:
			add_child(control)
	yes_button.pressed.connect(_go_ahead)
	keep_button.pressed.connect(keep_as_is)


## Shows the box with the safe choice focused. `opener` gets the focus back
## when the player keeps things as they are.
func ask(opener: Control = null) -> void:
	_opener = opener
	show()
	if is_inside_tree():
		keep_button.grab_focus.call_deferred()
		_scroll_into_view.call_deferred()


func is_asking() -> bool:
	return visible


## Hides the box without going ahead.
func keep_as_is() -> void:
	if not visible:
		return
	hide()
	if is_instance_valid(_opener) and _opener.is_visible_in_tree():
		_opener.grab_focus()
	_opener = null
	kept.emit()


func _go_ahead() -> void:
	hide()
	_opener = null
	confirmed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or cancel_action.is_empty() or not InputMap.has_action(cancel_action):
		return
	if event.is_action_pressed(cancel_action):
		keep_as_is()
		get_viewport().set_input_as_handled()


func _scroll_into_view() -> void:
	var node: Node = get_parent()
	while node != null:
		if node is ScrollContainer:
			(node as ScrollContainer).ensure_control_visible(self)
			return
		node = node.get_parent()


## The first press changes the button's words to `armed_text`; the second
## calls `on_confirm`. Losing focus disarms it.
static func press_twice(button: Button, armed_text: String, on_confirm: Callable) -> void:
	button.pressed.connect(func() -> void:
		if is_armed(button):
			disarm(button)
			on_confirm.call()
			return
		button.set_meta(ARMED_META, button.text)
		button.text = armed_text)
	button.focus_exited.connect(func() -> void: disarm(button))


static func is_armed(button: Button) -> bool:
	return button.has_meta(ARMED_META)


## Puts the button's own words back, if it was armed.
static func disarm(button: Button) -> void:
	if is_armed(button):
		button.text = str(button.get_meta(ARMED_META))
		button.remove_meta(ARMED_META)

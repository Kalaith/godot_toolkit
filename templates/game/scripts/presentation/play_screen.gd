extends Control
## The placeholder play screen: it shows the run and takes a step on
## Interact or the button, saving after each one. Replace it with the game.
## Back (Esc, B) is handled by main: it opens the toolkit's pause menu.
const Text = preload("res://scripts/core/text.gd")
const Style = preload("res://scripts/presentation/ui/style.gd")

var main: Node
var _status: Label
var _notice: Label


func _init(owner_main: Node) -> void:
	main = owner_main
	name = "PlayScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	var column: VBoxContainer = Style.ui.vbox(24)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	_status = Style.ui.heading("")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_status)
	var step: Button = Style.ui.button(Text.label("play_step"), _step, true)
	step.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(step)
	var hint: Label = Style.ui.utility(Text.label("play_hint"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)
	_notice = Style.ui.label("", -1, Style.palette.bad)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_notice)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_step()


func _step() -> void:
	main.run.step()
	_notice.text = "" if main.save() else Text.format("play_save_failed", {"reason": main.save_error()})
	_refresh()


func _refresh() -> void:
	var run: RefCounted = main.run
	_status.text = Text.format("play_status", {"day": run.day, "steps": run.steps, "roll": run.roll})

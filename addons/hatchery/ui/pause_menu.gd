extends Control
## The menu Back (Esc or gamepad B) opens over play, so Esc never drops the
## player on the title: Resume, Settings, Save and quit to title, and Quit to
## desktop (left out where a build cannot quit, such as the web). While it is
## open the tree is paused; the menu itself keeps running. Back again, or
## Resume, carries on and gives focus back to whatever had it.
##
##     pause = PauseMenu.new()
##     pause.ui = Style.ui
##     pause.text = settings.text               # Callable(key, english), optional
##     pause.on_settings = open_settings        # no button when left empty
##     pause.on_leave = leave_to_title          # Callable() -> String, see below
##     add_child(pause)                          # hidden until opened
##     screens.show(play_screen, pause.open)    # Back in play opens the menu
##
## The host must keep hearing input while the tree is paused, and anything it
## opens over the menu (the settings page) must keep running: set the host's
## `process_mode` to PROCESS_MODE_ALWAYS and the play screen's to
## PROCESS_MODE_PAUSABLE.
##
## `on_leave` returns "" when it left (the menu closes) or the reason it could
## not (a save that failed), which the menu shows. Quit to desktop sends the
## window-close notification first, so a game that saves on close saves here.
##
## Words go through `text: Callable(key, english)`; keys used: pause_title,
## pause_resume, pause_settings, pause_leave, pause_quit.

const UiKit = preload("res://addons/hatchery/ui/ui_kit.gd")
const Display = preload("res://addons/hatchery/settings/display.gd")

const ENGLISH: Dictionary = {
	"pause_title": "Paused",
	"pause_resume": "Resume",
	"pause_settings": "Settings",
	"pause_leave": "Save and quit to title",
	"pause_quit": "Quit to desktop",
}

signal opened
signal closed

var ui: UiKit
var text: Callable = Callable()
var on_settings: Callable = Callable()
var on_leave: Callable = Callable()
## Called by Quit to desktop instead of the default (close notification, then quit).
var on_quit: Callable = Callable()
var show_quit: bool = true
## Pause the tree while open. Turn off for games whose world keeps going.
var pause_tree: bool = true
var close_action: String = "ui_cancel"
var button_width: float = 380.0
var resume_button: Button
var note: Label
var _focus_before: Control = null
var _mouse_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE


func _init() -> void:
	name = "PauseMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	if ui == null:
		ui = UiKit.new()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(ui.shade(0.55))
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel: PanelContainer = ui.panel(0.94, 24)
	centre.add_child(panel)
	var column: VBoxContainer = ui.vbox(14)
	panel.add_child(column)
	var title: Label = ui.heading(_t("pause_title"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	resume_button = _button(column, "pause_resume", close, true)
	if on_settings.is_valid():
		_button(column, "pause_settings", on_settings)
	if on_leave.is_valid():
		_button(column, "pause_leave", _leave)
	if show_quit and Display.can_quit():
		_button(column, "pause_quit", _quit)
	note = ui.wrapped("", -1, ui.palette.bad)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.custom_minimum_size.x = button_width
	note.visible = false
	column.add_child(note)


func is_open() -> bool:
	return visible


## Shows the menu and stills the game. Does nothing when already open.
func open() -> void:
	if visible:
		return
	_focus_before = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	say("")
	visible = true
	if pause_tree and is_inside_tree():
		get_tree().paused = true
	if resume_button != null:
		resume_button.grab_focus.call_deferred()
	opened.emit()


## Hides the menu and lets the game carry on.
func close() -> void:
	if not visible:
		return
	visible = false
	if pause_tree and is_inside_tree():
		get_tree().paused = false
	Input.mouse_mode = _mouse_before
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus.call_deferred()
	_focus_before = null
	closed.emit()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


## Shows why something did not happen (a save that failed); "" hides it.
func say(words: String) -> void:
	if note == null:
		return
	note.text = words
	note.visible = not words.is_empty()


func _leave() -> void:
	var reason: String = str(on_leave.call())
	if reason.is_empty():
		_focus_before = null
		close()
	else:
		say(reason)


func _quit() -> void:
	if on_quit.is_valid():
		on_quit.call()
		return
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	get_tree().quit()


func _button(column: VBoxContainer, key: String, action: Callable, primary: bool = false) -> Button:
	var button: Button = ui.button(_t(key), action, primary)
	button.custom_minimum_size.x = button_width
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(button)
	return button


func _unhandled_input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed(close_action) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		close()


func _t(key: String) -> String:
	var fallback: String = ENGLISH.get(key, key)
	return str(text.call(key, fallback)) if text.is_valid() else fallback


## A menu freed while open must not leave the game paused.
func _exit_tree() -> void:
	if visible and pause_tree:
		get_tree().paused = false
		Input.mouse_mode = _mouse_before

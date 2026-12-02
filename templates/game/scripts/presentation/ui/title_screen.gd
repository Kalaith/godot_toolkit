extends Control
## The title: Continue (when there is a save), New game (pressed twice when it
## would replace a save), Settings, Credits and Quit (not on the web). Broken
## game data is listed here and keeps play shut. The screen only asks; `main`
## does the work.
const Confirm = preload("res://addons/hatchery/ui/confirm.gd")
const CreditsPage = preload("res://addons/hatchery/ui/credits_page.gd")
const Display = preload("res://addons/hatchery/settings/display.gd")
const Text = preload("res://scripts/core/text.gd")
const Style = preload("res://scripts/presentation/ui/style.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")

## Lines for the credits page, before Godot's licence.
const CREDITS: Array[String] = ["__GAME_NAME__", "Made with the Godot Engine."]

var main: Node
var errors: Array[String] = []


func _init(owner_main: Node, data_errors: Array[String]) -> void:
	main = owner_main
	errors = data_errors
	name = "TitleScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	Style.ui.backdrop(self)
	var column: VBoxContainer = Style.ui.vbox(18)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	var title: Label = Style.ui.heading(Text.label("game_title"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var tagline: Label = Style.ui.label(Text.label("game_tagline"))
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(tagline)
	var gap := Control.new()
	gap.custom_minimum_size.y = 48.0
	column.add_child(gap)
	var playable: bool = errors.is_empty()
	if not playable:
		var report: Label = Style.ui.wrapped(Text.label("title_data_errors") + "\n" + "\n".join(errors.slice(0, 12)), -1, Style.palette.bad)
		report.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(report)
	var can_continue: bool = playable and SaveGame.exists()
	var continue_button: Button = _button(column, "title_continue", main.continue_game)
	continue_button.disabled = not can_continue
	var new_button: Button = _button(column, "title_new_game", Callable())
	new_button.disabled = not playable
	if can_continue:
		Confirm.press_twice(new_button, Text.label("title_new_confirm"), main.new_game)
	else:
		new_button.pressed.connect(main.new_game)
	_button(column, "title_settings", main.open_settings)
	_button(column, "title_credits", func() -> void: CreditsPage.open(self, Style.ui, CREDITS))
	if Display.can_quit():
		_button(column, "title_quit", func() -> void: get_tree().quit())
	var version: Label = Style.ui.utility(Text.format("title_version", {"version": str(ProjectSettings.get_setting("application/config/version"))}))
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(version)
	(continue_button if can_continue else new_button).grab_focus.call_deferred()


func _button(column: VBoxContainer, key: String, action: Callable) -> Button:
	var button: Button = Style.ui.button(Text.label(key), action)
	button.custom_minimum_size.x = 380.0
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(button)
	return button

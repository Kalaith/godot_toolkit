extends Control
## The credits and licences page every shipped build owes: the game's name and
## version, the game's own lines, then Godot's licence and the copyright and
## licence of every part the engine is built from (read from the engine, so
## they always match the build). Opened over a screen; Back or Esc closes it
## and gives focus back to whatever had it.
##
##     CreditsPage.open(self, ui, ["Design and code: ..."])
##
## Words go through `text: Callable(key, english)` like the settings page.

const UiKit = preload("res://addons/hatchery/ui/ui_kit.gd")
const EngineNotices = preload("res://addons/hatchery/ui/engine_notices.gd")

signal closed

var ui: UiKit
## The game's own credit lines, shown above the licences.
var lines: Array[String] = []
## Further notices shown before Godot's, as [title, text] (a font, a library).
var notices: Array = []
var text: Callable = Callable()
## The panel's share of the screen.
var panel_share := Vector2(0.74, 0.84)
var close_action: String = "ui_cancel"
var back_button: Button
var licence_view: RichTextLabel
var _panel: PanelContainer
var _focus_before: Control = null


## Builds a page over `host` and shows it. Returns the page.
static func open(host: Control, kit: UiKit = null, game_lines: Array[String] = [], words: Callable = Callable()) -> Control:
	var page: Control = load("res://addons/hatchery/ui/credits_page.gd").new()
	page.ui = kit if kit != null else UiKit.new()
	page.lines = game_lines
	page.text = words
	page._focus_before = host.get_viewport().gui_get_focus_owner() if host.is_inside_tree() else null
	host.add_child(page)
	return page


func _ready() -> void:
	if ui == null:
		ui = UiKit.new()
	theme = ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(ui.shade(0.9))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: PanelContainer = ui.panel(0.98, 24)
	_panel = panel
	_fit_panel()
	# Follows the window: full screen or a drag-resize keeps the panel's share.
	resized.connect(_fit_panel)
	center.add_child(panel)
	var column: VBoxContainer = ui.vbox(10)
	panel.add_child(column)
	var top: HBoxContainer = ui.hbox(16)
	column.add_child(top)
	top.add_child(ui.heading(_t("credits_title", "Credits")))
	top.add_child(ui.spacer())
	back_button = ui.button(_t("credits_back", "Back"), close)
	top.add_child(back_button)
	var game: String = str(ProjectSettings.get_setting("application/config/name", ""))
	var version: String = str(ProjectSettings.get_setting("application/config/version", ""))
	column.add_child(ui.label(game + ("  v" + version if not version.is_empty() else ""), ui.palette.body_size + 4, ui.palette.accent))
	for line in lines:
		column.add_child(ui.wrapped(line, ui.palette.body_size, ui.palette.text))
	column.add_child(ui.wrapped(_t("credits_engine", "Made with the Godot Engine. Its licence, and those of the parts it is built from, follow."), ui.palette.body_size - 1, ui.palette.muted))
	licence_view = RichTextLabel.new()
	licence_view.bbcode_enabled = false
	licence_view.focus_mode = Control.FOCUS_ALL
	licence_view.selection_enabled = true
	licence_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	licence_view.custom_minimum_size.y = 240.0
	licence_view.add_theme_font_size_override("normal_font_size", maxi(ui.palette.body_size - 3, 12))
	licence_view.add_theme_color_override("default_color", ui.palette.muted)
	licence_view.text = licence_text()
	column.add_child(licence_view)
	if is_inside_tree():
		back_button.grab_focus.call_deferred()


## Sizes the panel to its share of the page (the screen before the page has a size).
func _fit_panel() -> void:
	if _panel == null:
		return
	var screen: Vector2 = size
	if screen.x <= 0.0 or screen.y <= 0.0:
		screen = get_viewport_rect().size if is_inside_tree() else Vector2(1920, 1080)
	_panel.custom_minimum_size = (screen * panel_share).floor()


## Every notice the page shows, as plain text (also what a build can ship).
func licence_text() -> String:
	var parts: PackedStringArray = []
	for notice in notices:
		parts.append("%s\n\n%s\n" % [str(notice[0]).to_upper(), str(notice[1])])
	parts.append("GODOT ENGINE\n\n" + EngineNotices.licence())
	parts.append("\nTHIRD-PARTY COMPONENTS\n")
	parts.append(EngineNotices.third_party())
	return "\n".join(parts)


func close() -> void:
	if is_queued_for_deletion():
		return
	closed.emit()
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if visible and not close_action.is_empty() and event.is_action_pressed(close_action):
		get_viewport().set_input_as_handled()
		close()


func _t(key: String, english: String) -> String:
	return str(text.call(key, english)) if text.is_valid() else english

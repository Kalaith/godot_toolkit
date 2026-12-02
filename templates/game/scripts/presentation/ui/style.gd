extends RefCounted
## The game's look: one toolkit Palette and the UiKit's builders over it.
## Change the colours, sizes and fonts here; screens build their controls
## with `Style.ui` and never set colours of their own. `apply` makes the
## kit's theme the default for every control and fits the 2D layout to the
## window (one unit per screen point between 1280x720 and 1920x1080).
const Palette = preload("res://addons/hatchery/ui/palette.gd")
const UiKit = preload("res://addons/hatchery/ui/ui_kit.gd")
const ScreenFit = preload("res://addons/hatchery/settings/screen_fit.gd")

static var palette: Palette = _palette()
static var ui: UiKit = UiKit.new(palette)
static var _applied: bool = false


static func _palette() -> Palette:
	var result := Palette.new()
	result.accent = Color("e8c170")
	result.body_size = 24
	result.heading_size = 64
	result.control_height = 56
	# result.display_font = preload("res://assets/fonts/Title.ttf")
	return result


## Once per launch, from the first screen.
static func apply(node: Node) -> void:
	if _applied:
		return
	_applied = true
	ThemeDB.get_default_theme().merge_with(ui.theme())
	if node != null and node.is_inside_tree():
		ScreenFit.watch(node.get_tree().root)

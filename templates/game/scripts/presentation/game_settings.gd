extends "res://addons/hatchery/settings/settings_bundle.gd"
## The player's preferences in user://settings.json, apart from the save,
## through the toolkit's settings bundle: volume, mute, full screen,
## interface size, the anonymous play stats opt-out, and key and gamepad
## bindings. `start` reads the file (defaults with saving off under a check
## or capture) and pushes it to the engine; `make_page(Style.ui)` builds the
## page. Every word comes from data/text_ui.json.
const KeyBindings = preload("res://addons/hatchery/input/key_bindings.gd")
const PadBindings = preload("res://addons/hatchery/input/pad_bindings.gd")
const SignalsClient = preload("res://addons/hatchery/telemetry/signals_client.gd")
const Text = preload("res://scripts/core/text.gd")

const DEFAULTS: Dictionary = {
	"master": 0.8, "muted": false, "fullscreen": false, "ui_scale": 0.5,
	SignalsClient.SETTING_KEY: true,
}
const BUSES: Dictionary = {"Master": "master"}
const SECTIONS: Array = [
	{"title": "settings_sound", "sliders": ["master"], "toggles": ["muted"]},
	{"title": "settings_display", "sliders": ["ui_scale"], "toggles": ["fullscreen"]},
	{"title": "settings_privacy", "toggles": [SignalsClient.SETTING_KEY]},
]
## Rebindable keyboard actions in page order; each has default keys in
## project.godot. Labels are fallbacks: the page reads action_<id> first.
const KEY_ACTIONS: Dictionary = {
	"move_up": "Move up", "move_down": "Move down", "move_left": "Move left", "move_right": "Move right",
	"interact": "Interact",
}
## Rebindable gamepad buttons. Start (settings) and B (back) stay fixed.
const PAD_ACTIONS: Dictionary = {"interact": "Interact"}


func _init(scene_tree: SceneTree, path: String = "user://settings.json") -> void:
	super(DEFAULTS, scene_tree, BUSES, path)
	store.keys = KeyBindings.new(KEY_ACTIONS)
	store.pad = PadBindings.new(PAD_ACTIONS, [JOY_BUTTON_START, JOY_BUTTON_B])
	engine.scale_min = 0.75
	engine.scale_max = 1.25
	sections = SECTIONS
	panel_size = Vector2(900, 820)
	text = _word


## Whether the player lets anonymous play stats go out.
func sharing() -> bool:
	return bool(store.values.get(SignalsClient.SETTING_KEY, true))


func _word(key: String, english: String) -> String:
	if Text.has(key):
		return Text.label(key)
	if Text.has("setting_" + key):
		return Text.label("setting_" + key)
	return english

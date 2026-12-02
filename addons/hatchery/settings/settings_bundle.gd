extends RefCounted
## The glue every game wrote around the settings pieces: one store, the
## engine settings that push it to buses, window and UI scale, and a settings
## page wired to both. The game passes its defaults, buses, sections and
## words; everything else is the same everywhere.
##
##     extends "res://addons/hatchery/settings/settings_bundle.gd"
##     const DEFAULTS := {"master": 0.8, "muted": false, "fullscreen": false, "ui_scale": 0.5}
##     func _init(scene_tree: SceneTree) -> void:
##         super(DEFAULTS, scene_tree, {"Master": "master"})
##         sections = [{"title": "Sound", "sliders": ["master"], "toggles": ["muted"]}]
##
## Then `load_and_apply()` at start, and `settings_host.open(make_page)`.

const SettingsStore = preload("res://addons/hatchery/settings/settings_store.gd")
const EngineSettings = preload("res://addons/hatchery/settings/engine_settings.gd")
const SettingsPanel = preload("res://addons/hatchery/ui/settings_panel.gd")
const Display = preload("res://addons/hatchery/settings/display.gd")
const UiKit = preload("res://addons/hatchery/ui/ui_kit.gd")

## A value was pushed to the engine (after the page or `apply` changed it).
signal changed(key: String)

var store: SettingsStore
var engine: EngineSettings
## SettingsPanel sections: [{title, sliders: [...], toggles: [...]}].
var sections: Array = []
## word key -> the game's text; `text` falls back to the panel's English.
var words: Dictionary = {}
var panel_size := Vector2(680, 560)
## Sliders that apply when the drag ends (a UI scale resizes the page).
var commit_on_release: Array = ["ui_scale"]
## Callable(key, english) -> String. Empty reads `words`.
var text: Callable = Callable()
## Callable(key, value) -> String. Empty uses the engine's readouts.
var slider_text: Callable = Callable()
## Called after every apply, for the game's own reactions.
var after_apply: Callable = Callable()
## The page to build: SettingsPanel or a game's script extending it.
var page_script: Script = SettingsPanel


func _init(defaults: Dictionary, scene_tree: SceneTree, buses: Dictionary = {}, path: String = "user://settings.json") -> void:
	store = SettingsStore.new(defaults, path)
	engine = EngineSettings.new(store, scene_tree, buses)


## Reads the file (or keeps the defaults), applies saved bindings when the
## store has any, and pushes everything to the engine.
func load_and_apply() -> void:
	store.load_settings()
	store.apply_bindings()
	apply_all()


## `load_and_apply` for a game that is played, defaults with saving off for a
## check or capture script: those never read, apply or overwrite the player's
## file (a saved full screen or rebinding would spoil a capture). Call this
## at start in place of `load_and_apply`.
func start() -> void:
	if is_scripted(engine.tree):
		store.save_enabled = false
		store.use_defaults()
		store.apply_bindings()
		apply_all()
	else:
		load_and_apply()


## True when the running SceneTree is a script (a check runner, a capture
## tour), not the game as played.
static func is_scripted(scene_tree: SceneTree) -> bool:
	return scene_tree != null and scene_tree.get_script() != null


func apply_all() -> void:
	engine.apply_all()
	if after_apply.is_valid():
		after_apply.call()
	changed.emit("")


## Pushes one changed value to the engine ("" applies everything).
func apply(key: String) -> void:
	engine.apply(key)
	if after_apply.is_valid():
		after_apply.call()
	changed.emit(key)


func value(key: String) -> Variant:
	return store.values[key]


func ui_scale() -> float:
	return engine.ui_scale()


## The settings page, ready to add over the current screen (pass it to a
## SettingsHost, or add it yourself). A browser can leave full screen on its
## own (Esc), so the toggle starts from the window.
func make_page(ui: UiKit = null) -> SettingsPanel:
	if not Display.is_headless() and store.values.has(engine.fullscreen_key):
		store.values[engine.fullscreen_key] = Display.is_fullscreen()
	var page: SettingsPanel = page_script.new()
	page.store = store
	page.ui = ui if ui != null else UiKit.new()
	page.sections = sections
	page.panel_size = panel_size
	page.commit_on_release = commit_on_release
	page.text = text if text.is_valid() else _word
	page.slider_text = slider_text if slider_text.is_valid() else engine.slider_text
	page.applied.connect(apply)
	return page


## The store and its file point at each other through callables; call this
## when the game exits so neither outlives it.
func release() -> void:
	if store != null and store.file != null:
		store.file.validate = Callable()
		store.file.migrate = Callable()


func _word(key: String, english: String) -> String:
	return str(words.get(key, english))

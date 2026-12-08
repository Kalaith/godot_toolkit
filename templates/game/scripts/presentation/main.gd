extends Control
## The one scene: it owns the settings, the save, the run being played, the
## screens (title and play, swapped by the toolkit's ScreenSwitcher) and the
## Hatchery Signals client. Screens ask main to act; main does it.
##
## Start (or F1) opens and closes the settings over any screen; Esc or B in
## play opens the toolkit's pause menu (resume, settings, save and quit to the
## title), never the title itself. Closing the window saves first.
const ScreenSwitcher = preload("res://addons/hatchery/ui/screen_switcher.gd")
const SettingsHost = preload("res://addons/hatchery/ui/settings_host.gd")
const PauseMenu = preload("res://addons/hatchery/ui/pause_menu.gd")
const SignalsClient = preload("res://addons/hatchery/telemetry/signals_client.gd")
const SignalsConfig = preload("res://addons/hatchery/telemetry/signals_config.gd")
const Text = preload("res://scripts/core/text.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const Run = preload("res://scripts/rules/run.gd")
const GameSettings = preload("res://scripts/presentation/game_settings.gd")
const Style = preload("res://scripts/presentation/ui/style.gd")
const TitleScreen = preload("res://scripts/presentation/ui/title_screen.gd")
const PlayScreen = preload("res://scripts/presentation/play_screen.gd")

## Register the game on the Hatchery Signals portal's Games page and save
## its config here (see the toolkit's telemetry/signals_config.gd); until
## then nothing is reported.
const ANALYTICS_CONFIG: String = "res://data/analytics.json"

var settings: GameSettings
var settings_host: SettingsHost
var screens: ScreenSwitcher
var pause: PauseMenu
var analytics: SignalsClient
## The game being played, or null on the title.
var run: RefCounted = null
## Problems in the game's data; play stays shut while there are any.
var data_errors: Array[String] = []


func _ready() -> void:
	Style.apply(self)
	settings = GameSettings.new(get_tree())
	settings.start()
	# Checks and capture tours never read or write the player's save.
	if GameSettings.is_scripted(get_tree()):
		SaveGame.enabled = false
	# Main keeps hearing Back and the settings key while play is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	settings_host = SettingsHost.new(self)
	screens = ScreenSwitcher.new(self)
	pause = PauseMenu.new()
	pause.ui = Style.ui
	pause.text = settings.text
	pause.on_settings = open_settings
	pause.on_leave = _leave_from_pause
	add_child(pause)
	data_errors = validate_data()
	_start_analytics()
	show_title()


## Every problem in the game's data files. Add each catalog's validator here.
static func validate_data() -> Array[String]:
	var errors: Array[String] = []
	errors.append_array(Text.problems())
	return errors


func show_title() -> void:
	run = null
	screens.show(TitleScreen.new(self, data_errors))


func continue_game() -> void:
	var loaded: RefCounted = SaveGame.load_run()
	if loaded == null:
		push_warning(SaveGame.last_error())
		show_title()
		return
	_play(loaded)


func new_game() -> void:
	if SaveGame.exists() and not SaveGame.start_over():
		push_error(SaveGame.last_error())
		return
	_play(Run.new_game(randi()))
	save()


func _play(next: RefCounted) -> void:
	run = next
	var play: Control = PlayScreen.new(self)
	play.process_mode = Node.PROCESS_MODE_PAUSABLE
	screens.show(play, pause.open)
	# The menu sits above the new screen.
	move_child(pause, -1)
	if analytics != null:
		analytics.milestone_once("first_game_started")


## Saves, then shows the title. A failed save stays on the play screen.
func leave_to_title() -> void:
	if save():
		show_title()


## Leaves play from the pause menu: "" when it left, else why it could not.
func _leave_from_pause() -> String:
	if not save():
		return Text.format("play_save_failed", {"reason": save_error()})
	show_title()
	return ""


## True when the run was written (or there is none); see `save_error`.
func save() -> bool:
	return run == null or SaveGame.save_run(run)


func save_error() -> String:
	return SaveGame.last_error()


func open_settings() -> void:
	if settings_host.is_open():
		settings_host.close()
	else:
		settings_host.open(settings.make_page.bind(Style.ui))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_settings"):
		get_viewport().set_input_as_handled()
		open_settings()
		return
	if not settings_host.is_open():
		screens.handle_back(event)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


## Anonymous play stats for the whole launch. Active time counts while a run
## is on screen with nothing over it; the settings toggle follows the opt-out.
func _start_analytics() -> void:
	if not FileAccess.file_exists(ANALYTICS_CONFIG):
		return
	analytics = SignalsClient.new()
	add_child(analytics)
	analytics.is_playing = func() -> bool:
		return run != null and not settings_host.is_open() and not pause.is_open()
	# A tools/ script driving the game (a custom SceneTree) never reports.
	var allowed: bool = SignalsConfig.allowed() and not GameSettings.is_scripted(get_tree())
	analytics.start(ANALYTICS_CONFIG, allowed, settings.sharing(), false)
	settings.changed.connect(func(key: String) -> void:
		if key == SignalsClient.SETTING_KEY or key.is_empty():
			analytics.set_enabled(settings.sharing()))


## The settings store and its file point at each other; let both go.
func _exit_tree() -> void:
	if settings != null:
		settings.release()

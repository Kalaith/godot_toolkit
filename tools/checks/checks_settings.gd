extends RefCounted
## The engine-settings applier and the settings-page host.
const EngineSettings = preload("res://addons/hatchery/settings/engine_settings.gd")
const SettingsHost = preload("res://addons/hatchery/ui/settings_host.gd")
const SettingsPanel = preload("res://addons/hatchery/ui/settings_panel.gd")
const SettingsStore = preload("res://addons/hatchery/settings/settings_store.gd")
const Expect = preload("res://addons/hatchery/testing/expect.gd")
const SettingsBundle = preload("res://addons/hatchery/settings/settings_bundle.gd")
const LaunchArgs = preload("res://addons/hatchery/settings/launch_args.gd")
const ScreenFit = preload("res://addons/hatchery/settings/screen_fit.gd")


func check_engine_settings_reach_buses_and_report_sizes():
	var store := SettingsStore.new({"master": 0.5, "tone": 0.25, "muted": false, "fullscreen": false, "ui_scale": 0.5, "shake": true}, Expect.scratch_path("engine_settings.json"))
	var engine := EngineSettings.new(store, null, {"Master": "master", "ToolkitTone": "tone"})
	engine.scale_min = 0.75
	engine.scale_max = 1.25
	var seen: Array[String] = []
	engine.extra = func(key: String) -> void: seen.append(key)
	engine.apply_all()
	var tone: int = AudioServer.get_bus_index("ToolkitTone")
	var level: float = AudioServer.get_bus_volume_db(tone)
	store.values.muted = true
	engine.apply("muted")
	var master_muted: bool = AudioServer.is_bus_mute(0)
	store.values.muted = false
	engine.apply("muted")
	return Expect.all([
		Expect.truthy(tone > 0, "a listed bus the project lacks is created"),
		Expect.near(level, linear_to_db(0.25), 0.01, "a volume setting sets its bus"),
		Expect.truthy(master_muted and not AudioServer.is_bus_mute(0), "the muted setting silences Master and lifts"),
		Expect.equal(seen.size(), store.defaults.size() + 2, "every key reaches the game's own handler"),
		Expect.near(engine.ui_scale(), 1.0, 0.0001, "the middle of the range is the middle size"),
		Expect.equal(engine.slider_text("ui_scale", 1.0), "125%", "the size readout shows the scale"),
		Expect.equal(engine.slider_text("master", 0.5), "50%", "other readouts show a percentage"),
	])


func check_settings_host_opens_once_and_closes():
	var host := Control.new()
	var settings_host := SettingsHost.new(host)
	var store := SettingsStore.new({"master": 0.5}, Expect.scratch_path("settings_host.json"))
	var make := func() -> Control:
		var page := SettingsPanel.new()
		page.store = store
		page.close_button = Button.new()
		return page
	var first: Control = settings_host.open(make)
	var again: Control = settings_host.open(make)
	var children_open: int = host.get_child_count()
	var opened: bool = first != null
	var refused: bool = again == null
	first.close_requested.emit()
	var closed: bool = not settings_host.is_open()
	first.free()
	host.free()
	return Expect.all([
		Expect.truthy(opened, "the first open returns the page"),
		Expect.truthy(refused, "a second open is refused while one is showing"),
		Expect.equal(children_open, 1, "the page is added to the host"),
		Expect.truthy(closed, "the page's close request closes it"),
	])


func check_settings_bundle_wires_store_engine_and_page():
	var bundle := SettingsBundle.new({"master": 0.5, "muted": false, "fullscreen": false, "ui_scale": 0.5}, null, {"Master": "master"}, Expect.scratch_path("bundle.json"))
	bundle.sections = [{"title": "Sound", "sliders": ["master"], "toggles": ["muted"]}]
	bundle.words = {"settings_back": "Done"}
	var reactions: Array[int] = [0]
	bundle.after_apply = func() -> void: reactions[0] += 1
	var heard: Array[String] = []
	bundle.changed.connect(func(key: String) -> void: heard.append(key))
	bundle.load_and_apply()
	var page: SettingsPanel = bundle.make_page()
	page.applied.emit("master")
	var result: String = Expect.all([
		Expect.equal(bundle.value("master"), 0.5, "defaults stand without a file"),
		Expect.truthy(page.store == bundle.store and page.sections == bundle.sections, "the page edits the bundle's store"),
		Expect.equal(page.text.call("settings_back", "Back"), "Done", "words come from the game"),
		Expect.equal(page.text.call("other", "Other"), "Other", "missing words fall back to English"),
		Expect.equal(page.commit_on_release, ["ui_scale"], "UI scale commits on release"),
		Expect.equal(heard, ["", "master"] as Array[String], "loading and each page change are reported"),
		Expect.equal(reactions[0], 2, "the game's reaction runs after each apply"),
	])
	page.free()
	bundle.release()
	return result


func check_launch_args_read_options_and_flags():
	var args: Array[String] = ["--seed=42", "--no-save", "--capture=title", "--bad=x1"]
	return Expect.all([
		Expect.equal(LaunchArgs.value("capture", "", args), "title", "an option gives its text"),
		Expect.equal(LaunchArgs.value("out", "default", args), "default", "a missing option gives the fallback"),
		Expect.equal(LaunchArgs.int_value("seed", -1, args), 42, "a whole number is read"),
		Expect.equal(LaunchArgs.int_value("bad", -1, args), -1, "a malformed number gives the fallback"),
		Expect.truthy(LaunchArgs.has("no-save", args) and not LaunchArgs.has("seed", args), "a bare flag is found, an option is not a flag"),
	])


func check_screen_fit_keeps_text_size_and_shows_more_room():
	var deck := Vector2(1280, 800)
	return Expect.all([
		Expect.equal(ScreenFit.layout_for(Vector2(1920, 1080)), Vector2i(1920, 1080), "a 1080p screen is the full layout"),
		Expect.equal(ScreenFit.layout_for(Vector2(3840, 2160)), Vector2i(1920, 1080), "4K doubles the full layout"),
		Expect.equal(ScreenFit.layout_for(Vector2(2560, 1440)), Vector2i(1920, 1080), "1440p scales the full layout up"),
		Expect.equal(ScreenFit.layout_for(Vector2(1600, 900)), Vector2i(1600, 900), "a mid window is one unit per pixel"),
		Expect.equal(ScreenFit.layout_for(Vector2(1280, 800)), Vector2i(1280, 800), "the Deck keeps its own shape"),
		Expect.equal(ScreenFit.layout_for(Vector2(960, 540)), Vector2i(1280, 720), "a small window shrinks to the smallest layout"),
		Expect.equal(ScreenFit.layout_for(Vector2(2560, 1080)), Vector2i(2560, 1080), "an ultrawide shows more room, not bigger text"),
		Expect.equal(ScreenFit.layout_for(Vector2(2880, 1800), ScreenFit.FULL, ScreenFit.SMALLEST, 2.0), Vector2i(1440, 900), "a Retina laptop lays out in points"),
		Expect.equal(ScreenFit.layout_for(Vector2(1920, 1080), ScreenFit.FULL, ScreenFit.SMALLEST, 1.5), Vector2i(1280, 720), "a 150% browser tab keeps its text readable"),
		Expect.equal(ScreenFit.layout_for(Vector2(1024, 640), ScreenFit.FULL, deck), Vector2i(1280, 800), "a game can set a 16:10 floor"),
		Expect.equal(ScreenFit.layout_for(Vector2(0, 0)), Vector2i.ZERO, "a minimised window changes nothing"),
		Expect.equal(ScreenFit.scale_size_for(Vector2(1600, 900), 1.0), Vector2i(1600, 900), "at 100% the size is the layout"),
		Expect.equal(ScreenFit.scale_size_for(Vector2(1920, 1080), 1.25), Vector2i(1920, 1080), "125% at 1080p shows 1536x864 of room"),
		Expect.equal(ScreenFit.scale_size_for(Vector2(1280, 720), 1.25), Vector2i(1600, 900), "125% at the smallest window still shows 1280x720"),
		Expect.equal(ScreenFit.scale_size_for(Vector2(1280, 720), 0.85), Vector2i(1280, 720), "85% shows more room"),
	])


func check_screen_fit_watches_a_window_once():
	var window := Window.new()
	window.size = Vector2i(1600, 900)
	ScreenFit.watch(window)
	var first: Vector2i = window.content_scale_size
	ScreenFit.watch(window)
	var watchers: int = window.size_changed.get_connections().size()
	window.size = Vector2i(3840, 2160)
	window.size_changed.emit()
	var grown: Vector2i = window.content_scale_size
	ScreenFit.unwatch(window)
	window.size = Vector2i(1366, 768)
	window.size_changed.emit()
	var after_stop: Vector2i = window.content_scale_size
	window.free()
	return Expect.all([
		Expect.equal(first, Vector2i(1600, 900), "watching fits the window at once"),
		Expect.equal(watchers, 1, "watching twice keeps one watcher"),
		Expect.equal(grown, Vector2i(1920, 1080), "a resize refits"),
		Expect.equal(after_stop, Vector2i(1920, 1080), "unwatch leaves the last layout alone"),
	])

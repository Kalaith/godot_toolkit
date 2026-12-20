extends RefCounted
## Audio synthesis and levels, shapes, the UI kit and the settings panel
## (built headless, not looked at: verify visuals in a consuming game).
const Synth = preload("res://addons/hatchery/audio/synth.gd")
const Levels = preload("res://addons/hatchery/audio/levels.gd")
const CueBank = preload("res://addons/hatchery/audio/cue_bank.gd")
const CueGate = preload("res://addons/hatchery/audio/cue_gate.gd")
const CheckModule = preload("res://addons/hatchery/testing/check_module.gd")
const CreditsPage = preload("res://addons/hatchery/ui/credits_page.gd")
const Shapes = preload("res://addons/hatchery/draw/shapes.gd")
const UiKit = preload("res://addons/hatchery/ui/ui_kit.gd")
const Palette = preload("res://addons/hatchery/ui/palette.gd")
const SettingsPanel = preload("res://addons/hatchery/ui/settings_panel.gd")
const SettingsStore = preload("res://addons/hatchery/settings/settings_store.gd")
const KeyBindings = preload("res://addons/hatchery/input/key_bindings.gd")
const Focus = preload("res://addons/hatchery/ui/focus.gd")
const Expect = preload("res://addons/hatchery/testing/expect.gd")
const CapturePaths = preload("res://addons/hatchery/testing/capture_paths.gd")
const TitleBackdrop = preload("res://addons/hatchery/ui/title_backdrop.gd")
const Confirm = preload("res://addons/hatchery/ui/confirm.gd")
const Toasts = preload("res://addons/hatchery/ui/toasts.gd")
const EngineNotices = preload("res://addons/hatchery/ui/engine_notices.gd")
const PauseMenu = preload("res://addons/hatchery/ui/pause_menu.gd")
const Display = preload("res://addons/hatchery/settings/display.gd")


func check_synth_is_seeded_and_loops():
	var make := func(seed_value: int) -> PackedByteArray:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		return Synth.tone(rng, [[440.0, 1.0]], 0.2, 0.3, 4.0).data
	var rng := RandomNumberGenerator.new()
	var wind: AudioStreamWAV = Synth.wind_loop(rng, 1.0)
	var drone: AudioStreamWAV = Synth.drone_loop(110.0, [1.0, 1.5], 1.0)
	return Expect.all([
		Expect.truthy(make.call(3) == make.call(3) and make.call(3) != make.call(4), "the same seed gives the same sound"),
		Expect.equal(make.call(3).size(), int(0.2 * Synth.RATE) * 2, "16-bit mono length"),
		Expect.truthy(wind.loop_mode == AudioStreamWAV.LOOP_FORWARD and wind.loop_end == Synth.RATE, "loops cover the whole buffer"),
		Expect.equal(drone.data.size(), Synth.RATE * 2, "drone length"),
		Expect.near(Synth.pitch(220.0, 12.0), 440.0, 0.001, "an octave doubles"),
	])


func check_levels():
	return Expect.all([
		Expect.equal(Levels.db(-10.0, 0.0), Levels.SILENT_DB, "zero gain is silent"),
		Expect.equal(Levels.db(-10.0, 1.0), -10.0, "unity gain keeps the mix level"),
		Expect.near(Levels.gain([0.5, 0.5, 2.0]), 0.25, 0.0001, "gains multiply and clamp"),
		Expect.truthy(Levels.ensure_bus("Effects") == AudioServer.get_bus_index("Effects"), "a missing bus is created"),
	])


func check_shapes():
	var star: PackedVector2Array = Shapes.polygon_points(Vector2.ZERO, 10.0, 5, 0.5)
	var rounded: PackedVector2Array = Shapes.rounded_rect_points(Rect2(0, 0, 40, 20), 6.0, 4)
	return Expect.all([
		Expect.equal(star.size(), 10, "a five-point star has ten points"),
		Expect.truthy(star[0].distance_to(Vector2(0, -10)) < 0.001, "it starts straight up"),
		Expect.equal(rounded.size(), 20, "four corners of five points"),
	])


func check_ui_kit_and_settings_panel_build():
	var palette := Palette.new()
	var ui := UiKit.new(palette)
	var good_before: Color = palette.good
	palette.set_accessibility(true, true)
	var swapped: bool = palette.good != good_before and palette.high_contrast
	palette.set_accessibility(false, false)
	var store := SettingsStore.new({"master": 0.5, "muted": true, "size": 0.5, "quality": "high"})
	store.choices = {"quality": ["low", "high"]}
	store.ranges["size"] = Vector2(0.5, 1.5)
	store.save_enabled = false
	store.keys = KeyBindings.new({"jump": "Jump"})
	store.load_settings()
	var page := SettingsPanel.new()
	page.store = store
	page.ui = ui
	page.sections = [{"title": "Sound", "sliders": ["master", "size"], "choices": ["quality"], "notes": ["quality_help"], "toggles": ["muted"]}]
	page.commit_on_release = ["size"]
	page.slider_text = func(key: String, value: float) -> String: return "x%.1f" % (value * 2.0) if key == "size" else "%d%%" % roundi(value * 100.0)
	page.text = func(key: String, english: String) -> String: return english.to_upper() if key == "settings_back" else english
	var host := Control.new()
	host.size = Vector2(1920, 1080)
	host.add_child(page)
	page._ready()
	page.refresh()
	# Range only emits value_changed inside the tree; emit as a drag would.
	page.sliders.master.value_changed.emit(80.0)
	var master_readout: String = page.readouts.master.text
	page.sliders.size.drag_started.emit()
	var size_span := Vector2(page.sliders.size.min_value, page.sliders.size.max_value)
	page.sliders.size.value = 90.0
	page.sliders.size.value_changed.emit(90.0)
	var size_mid_drag: float = store.values.size
	var size_readout: String = page.readouts.size.text
	page.sliders.size.drag_ended.emit(true)
	var shown_choice: String = page.choices.quality.get_item_text(page.choices.quality.selected)
	page.choices.quality.item_selected.emit(0)
	var result: String = Expect.all([
		Expect.truthy(swapped, "accessibility swaps the palette"),
		Expect.equal(palette.good, good_before, "and swaps back"),
		Expect.truthy(ui.theme() is Theme and ui.button("x").custom_minimum_size.y >= 48, "touch-sized buttons"),
		Expect.equal(page.close_button.text, "BACK", "words go through the text callable"),
		Expect.truthy(page.toggles.muted.button_pressed, "toggles show stored values"),
		Expect.equal(store.values.master, 0.8, "a slider edits the store"),
		Expect.equal(master_readout, "80%", "a slider reads out its value"),
		Expect.truthy(size_mid_drag == 0.5 and size_readout == "x1.8", "a release-committed slider only reads out while dragged"),
		Expect.equal(store.values.size, 0.9, "and commits when the drag ends"),
		Expect.equal(size_span, Vector2(50, 150), "a slider spans its setting's range"),
		Expect.equal(page.key_buttons.jump[0].text, "Space", "key buttons name their keys"),
		Expect.equal(shown_choice, "High", "a choice shows the stored value"),
		Expect.equal(store.values.quality, "low", "and picking one edits the store"),
		Expect.truthy(Focus.first_focusable(page) != null, "the page has something to focus"),
	])
	host.free()
	return result


func check_capture_paths_are_flat():
	var path: String = CapturePaths.file("01_title")
	return Expect.truthy(path.ends_with("/docs/verification/01_title.png"), "captures land flat in docs/verification")


func check_title_backdrop_layers():
	var host := Control.new()
	var image := GradientTexture2D.new()
	var layer: Control = TitleBackdrop.mount(host, image, true)
	var art: TextureRect = layer.get_child(0)
	var shade: GradientTexture2D = (layer.get_child(1) as TextureRect).texture
	var result: String = Expect.all([
		Expect.truthy(layer.get_parent() == host and layer.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the layer sits under the host and lets clicks through"),
		Expect.truthy(art.texture == image, "the game's art is shown"),
		Expect.truthy(shade.fill_from == Vector2(1, 0) and shade.gradient.colors[0].a > shade.gradient.colors[3].a, "a right-side menu shades from the right"),
	])
	host.free()
	return result


func check_confirm_asks_then_keeps_or_goes_ahead():
	var box := Confirm.new()
	var opener := Button.new()
	box.setup(Label.new(), Button.new(), Button.new())
	var events: Array[String] = []
	box.confirmed.connect(func() -> void: events.append("yes"))
	box.kept.connect(func() -> void: events.append("kept"))
	var hidden_at_start: bool = not box.is_asking()
	box.ask(opener)
	var asking: bool = box.is_asking()
	box.keep_button.pressed.emit()
	var kept_hides: bool = not box.is_asking()
	box.ask(opener)
	box.yes_button.pressed.emit()
	var armed := Button.new()
	armed.text = "Refund"
	var refunds: Array[int] = [0]
	Confirm.press_twice(armed, "Sure?", func() -> void: refunds[0] += 1)
	armed.pressed.emit()
	var first: String = armed.text
	armed.focus_exited.emit()
	var after_leaving: String = armed.text
	armed.pressed.emit()
	armed.pressed.emit()
	var result: String = Expect.all([
		Expect.truthy(hidden_at_start and asking and kept_hides, "the box hides until asked and hides again when kept"),
		Expect.equal(box.get_child_count(), 3, "prompt and both buttons"),
		Expect.equal(events, ["kept", "yes"] as Array[String], "keeping and going ahead each report once"),
		Expect.truthy(first == "Sure?" and after_leaving == "Refund", "the first press asks; leaving disarms"),
		Expect.truthy(refunds[0] == 1 and armed.text == "Refund", "the second press goes ahead once and the words return"),
	])
	box.free()
	opener.free()
	armed.free()
	return result


func check_toasts_hold_fade_and_drop_the_oldest():
	var toasts := Toasts.new()
	toasts.seconds = 2.0
	toasts.fade_seconds = 1.0
	toasts.max_shown = 2
	var first: Control = toasts.push(Label.new())
	toasts.step(0.5)
	var held: float = first.modulate.a
	toasts.step(1.0)
	var fading: float = first.modulate.a
	toasts.push(Label.new())
	var third: Control = toasts.push(Label.new(), 5.0)
	var capped: int = toasts.shown().size()
	var oldest_gone: bool = not toasts.shown().has(first)
	toasts.step(2.5)
	var left: Array[Control] = toasts.shown()
	var long_one_left: bool = left.size() == 1 and left[0] == third
	var easing := Toasts.new()
	easing.enter_seconds = 0.5
	var arriving: Control = easing.push(Label.new())
	var starts_hidden: bool = arriving.modulate.a == 0.0 and arriving.offset_transform_position == easing.enter_offset
	easing.step(0.5)
	var arrived: bool = is_equal_approx(arriving.modulate.a, 1.0) and arriving.offset_transform_position.is_zero_approx()
	var result: String = Expect.all([
		Expect.truthy(held == 1.0 and is_equal_approx(fading, 0.5), "a message holds, then fades over its last second"),
		Expect.truthy(capped == 2 and oldest_gone, "past the cap the oldest goes first"),
		Expect.truthy(long_one_left, "each message keeps its own life"),
		Expect.truthy(starts_hidden and arrived, "a message can ease in"),
	])
	toasts.free()
	easing.free()
	return result


func check_engine_notices_cover_the_build():
	var parts: Array[Dictionary] = EngineNotices.components()
	var first: Dictionary = parts[0] if not parts.is_empty() else {}
	var notice: String = EngineNotices.third_party()
	var ids: PackedStringArray = EngineNotices.component_licence_ids(first)
	return Expect.all([
		Expect.truthy(EngineNotices.licence().contains("Godot"), "the engine licence names Godot"),
		Expect.truthy(not parts.is_empty() and notice.contains(str(first.get("name", "?"))), "the notice lists the components"),
		Expect.truthy(not ids.is_empty() and not EngineNotices.licence_text(ids[0]).is_empty(), "a component's licences have their text"),
		Expect.truthy(EngineNotices.component_summary(first).begins_with("Copyright: "), "a component reads as copyright and licence"),
		Expect.equal(EngineNotices.escape_bbcode("[b]"), "[lb]b]", "brackets are escaped for BBCode"),
	])


func check_cue_bank_plays_named_cues_at_their_levels():
	var bank := CueBank.new()
	bank.voices = 2
	bank._ready()
	var rng := RandomNumberGenerator.new()
	var beep: AudioStreamWAV = Synth.tone(rng, [[440.0, 1.0]], 0.05, 0.0, 10.0)
	bank.add("beep", beep, -6.0, 0.5)
	bank.add("tap", beep, -3.0)
	var first: bool = bank.cue("beep")
	var too_soon: bool = bank.cue("beep")
	var level: float = bank._players[0].volume_db
	bank.cue("tap", 1.5, -2.0)
	var tap_level: float = bank._players[1].volume_db
	var tap_pitch: float = bank._players[1].pitch_scale
	var taps_overlap: bool = bank.cue("tap") and bank.cue("tap")
	var result: String = Expect.all([
		Expect.truthy(first and not too_soon, "a cue waits out its cooldown"),
		Expect.equal(level, -6.0, "a cue plays at its own level"),
		Expect.truthy(is_equal_approx(tap_level, -5.0) and is_equal_approx(tap_pitch, 1.5), "an offset and pitch apply this once"),
		Expect.truthy(taps_overlap and int(bank.played.tap) == 3, "a cue without cooldown overlaps and is counted"),
		Expect.truthy(not bank.cue("missing"), "an unknown cue is refused"),
	])
	bank.free()
	return result


func check_cue_gate_limits_bursts_and_repeats():
	var gate := CueGate.new()
	gate.per_cue = 2
	gate.cue_window = 1.0
	gate.total = 3
	gate.total_window = 0.5
	gate.caps = {"boom": 1}
	var hits: Array[bool] = [gate.admit("hit"), gate.admit("hit"), gate.admit("hit")]
	var boom_first: bool = gate.admit("boom")
	gate.advance(0.6)
	var boom_again: bool = gate.admit("boom")
	var hit_after_total: bool = gate.admit("hit")
	gate.advance(0.5)
	var hit_later: bool = gate.admit("hit")
	return Expect.all([
		Expect.equal(hits, [true, true, false] as Array[bool], "a cue starts at most per_cue times a window"),
		Expect.truthy(boom_first and not boom_again, "a cue's own cap overrides per_cue"),
		Expect.truthy(not hit_after_total and hit_later, "the per-cue window still holds after the total frees up"),
		Expect.equal(gate.started.hit, 3, "starts are counted"),
		Expect.truthy(gate.once("e1") and not gate.once("e1") and not gate.once(""), "an event plays once"),
		Expect.truthy(gate.admit("boom", 10.0) and not gate.admit("boom", 10.5) and gate.admit("boom", 11.0), "an owner's own clock can drive it"),
	])


func check_check_module_gathers_one_verdict():
	var module := CheckModule.new()
	module._check("holds", true)
	module._check("first", false)
	module._check("second", false, "got 3")
	var failed: String = module.verdict()
	module._check("later", true)
	return Expect.all([
		Expect.equal(failed, "first; second  (got 3)", "failures are gathered with their detail"),
		Expect.equal(module.verdict(), "", "a verdict starts the next scenario clean"),
	])


func check_credits_page_carries_the_engine_notices():
	var host := Control.new()
	var page: Control = CreditsPage.open(host, null, ["Design: someone"] as Array[String], func(key: String, english: String) -> String: return "Done" if key == "credits_back" else english)
	page.notices = [["A font", "Its licence."]]
	page._ready()
	var shown: String = page.licence_view.text
	var closed: Array[bool] = [false]
	page.closed.connect(func() -> void: closed[0] = true)
	page.close()
	var result: String = Expect.all([
		Expect.truthy(page.get_parent() == host, "the page opens over its host"),
		Expect.equal(page.back_button.text, "Done", "words go through the text callable"),
		Expect.truthy(shown.contains("A FONT") and shown.contains("GODOT ENGINE") and shown.contains("THIRD-PARTY COMPONENTS"), "the game's notices come first, then the engine's"),
		Expect.truthy(closed[0] and page.is_queued_for_deletion(), "closing reports and frees the page"),
	])
	host.free()
	return result


func check_credits_panel_follows_the_page_size():
	var host := Control.new()
	var page: Control = CreditsPage.open(host, null)
	page._ready()
	# Outside a tree the full-rect anchors would fight a set size.
	page.set_anchors_preset(Control.PRESET_TOP_LEFT)
	page.size = Vector2(1000, 500)
	page._fit_panel()
	var wide: Vector2 = page._panel.custom_minimum_size
	page.size = Vector2(600, 400)
	page._fit_panel()
	var narrow: Vector2 = page._panel.custom_minimum_size
	var result: String = Expect.all([
		Expect.equal(wide, (Vector2(1000, 500) * page.panel_share).floor(), "the panel takes its share of the page"),
		Expect.equal(narrow, (Vector2(600, 400) * page.panel_share).floor(), "a smaller window shrinks it again"),
		Expect.truthy(page.resized.is_connected(page._fit_panel), "the page refits on every resize"),
	])
	host.free()
	return result


func check_pause_menu_opens_resumes_and_leaves():
	var menu := PauseMenu.new()
	var settings_opened: Array[bool] = [false]
	var reason: Array[String] = ["The disk is full"]
	menu.text = func(key: String, english: String) -> String: return "Carry on" if key == "pause_resume" else english
	menu.on_settings = func() -> void: settings_opened[0] = true
	menu.on_leave = func() -> String: return reason[0]
	menu._ready()
	var hidden_at_start: bool = not menu.is_open()
	menu.open()
	var opened: bool = menu.is_open()
	for node: Node in menu.find_children("*", "Button", true, false):
		if (node as Button).text == "Settings":
			(node as Button).pressed.emit()
	menu.close()
	var resumed: bool = not menu.is_open()
	menu.open()
	menu._leave()
	var stayed: bool = menu.is_open() and menu.note.visible and menu.note.text == "The disk is full"
	reason[0] = ""
	menu._leave()
	var left: bool = not menu.is_open()
	var bare := PauseMenu.new()
	bare._ready()
	var bare_buttons: int = 0
	for node: Node in bare.find_children("*", "Button", true, false):
		bare_buttons += 1
	var result: String = Expect.all([
		Expect.truthy(hidden_at_start, "the menu waits hidden until Back opens it"),
		Expect.truthy(opened and resumed, "open shows it and close resumes"),
		Expect.truthy(settings_opened[0], "Settings calls the game's opener"),
		Expect.equal(menu.resume_button.text, "Carry on", "words go through the text callable"),
		Expect.truthy(stayed, "a leave that fails stays open and says why"),
		Expect.truthy(left, "a leave that succeeds closes the menu"),
		Expect.equal(menu.process_mode, Node.PROCESS_MODE_ALWAYS, "the menu runs while the tree is paused"),
		Expect.equal(bare_buttons, 2 if Display.can_quit() else 1, "without callables only Resume (and Quit) show"),
	])
	menu.free()
	bare.free()
	return result

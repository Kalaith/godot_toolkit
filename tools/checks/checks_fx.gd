extends RefCounted
## Ambience beds and screen shake (headless: nothing is heard or seen here).
const Ambience = preload("res://addons/hatchery/audio/ambience.gd")
const Shake = preload("res://addons/hatchery/fx/shake.gd")
const Synth = preload("res://addons/hatchery/audio/synth.gd")
const Expect = preload("res://addons/hatchery/testing/expect.gd")
const FloatText = preload("res://addons/hatchery/fx/float_text.gd")
const MusicPlayer = preload("res://addons/hatchery/audio/music_player.gd")


func check_noise_loops_have_no_seam():
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var seam_fits := func(wav: AudioStreamWAV) -> bool:
		var count: int = wav.data.size() / 2
		var largest_step: int = 0
		for i in range(1, count):
			largest_step = maxi(largest_step, absi(wav.data.decode_s16(i * 2) - wav.data.decode_s16(i * 2 - 2)))
		return absi(wav.data.decode_s16(0) - wav.data.decode_s16(count * 2 - 2)) <= largest_step
	return Expect.all([
		Expect.truthy(seam_fits.call(Synth.wind_loop(rng, 1.0, 0.01)), "wind wraps no harder than it moves"),
		Expect.truthy(seam_fits.call(Synth.hiss_loop(rng, 1.0)), "hiss wraps no harder than it moves"),
	])


func check_ambience_switches_beds_once():
	var rng := RandomNumberGenerator.new()
	var wind: AudioStreamWAV = Synth.wind_loop(rng, 0.5)
	var hum: AudioStreamWAV = Synth.drone_loop(80.0, [1.0, 1.5], 0.5)
	var ambience := Ambience.new()
	ambience.fade_seconds = 0.0
	var first: bool = ambience.play_bed("ruins", [{"stream": wind, "db": -12.0}, {"stream": hum, "db": -20.0}])
	var again: bool = ambience.play_bed("ruins", [{"stream": wind, "db": -12.0}])
	var ruins_layers: int = ambience.players().size()
	var ruins_db: float = ambience.players()[0].volume_db
	ambience.play_bed("fen", [{"stream": hum, "db": -9.0}, {}])
	var fen_layers: int = ambience.players().size()
	ambience.stop()
	var result: String = Expect.all([
		Expect.truthy(first and not again, "the bed already on is not restarted"),
		Expect.equal(ruins_layers, 2, "every layer gets a player"),
		Expect.equal(ruins_db, -12.0, "layers settle at their level"),
		Expect.equal(fen_layers, 1, "a layer without a stream is skipped"),
		Expect.truthy(ambience.current == "" and ambience.players().is_empty(), "stop leaves silence"),
	])
	ambience.free()
	return result


func check_shake_grows_drains_and_turns_off():
	var trace := func(seed_value: int) -> Array:
		var shake := Shake.new(seed_value)
		shake.add(0.8)
		var offsets: Array = []
		for i in range(10):
			offsets.append(shake.step(1.0 / 60.0))
		return offsets
	var shake := Shake.new()
	shake.add(0.3)
	shake.add(0.9)
	var capped: float = shake.trauma
	var moved: bool = false
	for i in range(6):
		moved = moved or shake.step(1.0 / 60.0).length() > 0.0
	for i in range(120):
		shake.step(1.0 / 60.0)
	var settled: Vector2 = shake.offset
	var off := Shake.new()
	off.enabled = false
	off.add(1.0)
	return Expect.all([
		Expect.equal(capped, 1.0, "trauma caps at one"),
		Expect.truthy(moved, "trauma moves the view"),
		Expect.truthy(shake.trauma == 0.0 and settled == Vector2.ZERO, "it drains back to centre"),
		Expect.truthy(off.trauma == 0.0 and off.step(0.1) == Vector2.ZERO, "disabled shake never moves"),
		Expect.truthy(trace.call(5) == trace.call(5), "the same seed shakes the same way"),
	])


func check_float_text_rises_fades_and_goes():
	var floats := FloatText.new()
	floats.life = 1.0
	floats.fade = 0.5
	floats.add(Vector2(10, 10), "-3", Color.RED, "a")
	floats.step(0.25)
	floats.add(Vector2(10, 10), "-4", Color.RED, "a")
	var held: float = floats.alpha(0.25)
	var halfway: float = floats.alpha(0.75)
	var stacked: int = floats.recent("a", 0.5)
	floats.step(0.8)
	var one_left: int = floats.items.size()
	floats.step(0.3)
	var result: String = Expect.all([
		Expect.truthy(held == 1.0 and is_equal_approx(halfway, 0.5), "a text holds, then fades over its last half second"),
		Expect.equal(stacked, 2, "recent texts on the same key can be stacked"),
		Expect.truthy(one_left == 1 and floats.is_empty(), "each text goes when its life is up"),
	])
	return result


func check_music_player_swaps_songs_and_layers():
	var music := MusicPlayer.new()
	var loop: AudioStreamWAV = Synth.drone_loop(110.0, [1.0], 0.5)
	var menu: AudioStreamPlayer = music.play("menu", loop, -8.0)
	var again: AudioStreamPlayer = music.play("menu", loop, -8.0)
	var menu_level: float = menu.volume_db
	var layer: AudioStreamPlayer = music.add_layer(loop)
	var layer_silent: bool = layer.volume_db == MusicPlayer.SILENT_DB
	music.fade_to(layer, -6.0, 0.0)
	var layer_up: float = layer.volume_db
	var fight: AudioStreamPlayer = music.play("fight", loop, -4.0)
	var swapped: bool = music.current == "fight" and fight != menu and menu.is_queued_for_deletion()
	music.stop()
	var result: String = Expect.all([
		Expect.truthy(menu == again and is_equal_approx(menu_level, -8.0), "the same song keeps playing at its level"),
		Expect.truthy(layer_silent and is_equal_approx(layer_up, -6.0), "a layer starts silent and can be raised"),
		Expect.truthy(swapped and layer.is_queued_for_deletion(), "a new song lets go of the old one and its layers"),
		Expect.truthy(music.current.is_empty() and music.player == null, "stop forgets the song"),
	])
	music.free()
	return result

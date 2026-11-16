extends Node
## One song at a time on the Music bus, crossfaded when it changes. A song
## can carry extra layers, started with it in sync and silent (or at a level),
## which the game raises and lowers with `fade_to` (a layer that swells in as
## a fight wears on); they fade out with their song. The game owns its songs
## and decides when each plays.
##
##     var music := MusicPlayer.new()
##     add_child(music)
##     music.play("menu", menu_loop, -8.0)
##     var drums: AudioStreamPlayer = music.add_layer(drum_loop)
##     music.fade_to(drums, -8.0, 2.0)
##
## Fades move linear gain, not decibels, so a fade-in is not rushed at the
## start. Headless runs and the silent Dummy driver (capture tours) track the
## song without playing it: neither consumes a looping playback, which would
## otherwise outlive the game.

const SILENT_DB: float = -80.0

var bus: StringName = &"Music"
var fade_seconds: float = 1.0
var output_enabled: bool = DisplayServer.get_name() != "headless" and AudioServer.get_driver_name() != "Dummy"
## The song on now ("" when silent), and its player.
var current: String = ""
var player: AudioStreamPlayer = null
var _layers: Array[AudioStreamPlayer] = []


## Crossfades to `stream` as song `song_name` at `volume_db`; asking for the
## song already on does nothing. `fade` below 0 uses `fade_seconds`. Returns
## the song's player.
func play(song_name: String, stream: AudioStream, volume_db: float = 0.0, fade: float = -1.0) -> AudioStreamPlayer:
	if song_name == current and player != null:
		return player
	var seconds: float = fade_seconds if fade < 0.0 else fade
	_fade_out_all(seconds)
	current = song_name
	player = _start(stream)
	fade_to(player, volume_db, seconds)
	return player


## Starts `stream` alongside the current song, at `volume_db` (silent by
## default). It fades out with the song.
func add_layer(stream: AudioStream, volume_db: float = SILENT_DB) -> AudioStreamPlayer:
	var layer: AudioStreamPlayer = _start(stream)
	layer.volume_db = volume_db
	_layers.append(layer)
	return layer


## Fades to silence and forgets the song.
func stop(fade: float = -1.0) -> void:
	_fade_out_all(fade_seconds if fade < 0.0 else fade)
	current = ""


## Moves `target` to `to_db` over `seconds`, replacing a fade still running on
## it; `then_free` stops and frees it at the end.
func fade_to(target: AudioStreamPlayer, to_db: float, seconds: float, then_free: bool = false) -> void:
	if target == null:
		return
	if target.has_meta("fade"):
		var running: Tween = target.get_meta("fade")
		if running != null and running.is_valid():
			running.kill()
	if seconds <= 0.0 or not is_inside_tree():
		target.volume_db = to_db
		if then_free:
			_release(target)
		return
	var tween: Tween = target.create_tween()
	target.set_meta("fade", tween)
	tween.tween_method(func(gain: float) -> void: target.volume_db = linear_to_db(maxf(gain, 0.0001)),
		db_to_linear(target.volume_db), db_to_linear(to_db), seconds)
	if then_free:
		tween.tween_callback(_release.bind(target))


func _fade_out_all(seconds: float) -> void:
	if player != null:
		fade_to(player, SILENT_DB, seconds, true)
	for layer in _layers:
		fade_to(layer, SILENT_DB, seconds, true)
	player = null
	_layers.clear()


func _start(stream: AudioStream) -> AudioStreamPlayer:
	var started := AudioStreamPlayer.new()
	started.bus = bus
	started.stream = stream
	started.volume_db = SILENT_DB
	add_child(started)
	if output_enabled:
		started.play()
	return started


## Stops a faded-out player and lets go of its stream before freeing it, so
## the audio server keeps no playback of it.
func _release(target: AudioStreamPlayer) -> void:
	if not is_instance_valid(target):
		return
	target.stop()
	target.stream = null
	target.queue_free()


func _exit_tree() -> void:
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null

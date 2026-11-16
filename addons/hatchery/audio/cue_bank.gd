extends "res://addons/hatchery/audio/voice_pool.gd"
## A voice pool that knows its cues by name: each cue's stream, level and
## cooldown are set once where the sounds are made, and the rest of the game
## just names the moment. Which cues exist, and what they sound like, stay
## the game's.
##
##     var cues := CueBank.new()
##     cues.bus = &"Effects"
##     add_child(cues)
##     cues.add("ticket", Synth.tone(rng, [[660.0, 0.5]], 0.2, 0.0, 14.0), -10.0, 0.4)
##     cues.cue("ticket")                  # at its own level, at most every 0.4 s
##     cues.cue("ticket", 1.2, -4.0)       # higher and quieter this once
##
## `play` and `play_limited` still work for one-off sounds.

## name -> {stream, db, cooldown}
var cues: Dictionary = {}


## Registers (or replaces) a cue. A cooldown of 0 lets it overlap itself.
func add(cue_name: String, stream: AudioStream, volume_db: float = 0.0, cooldown: float = 0.0) -> void:
	cues[cue_name] = {"stream": stream, "db": volume_db, "cooldown": cooldown}


func has_cue(cue_name: String) -> bool:
	return cues.has(cue_name)


## Plays a registered cue at `pitch`, `db_offset` from its own level. False
## when the cue is unknown or still cooling down.
func cue(cue_name: String, pitch: float = 1.0, db_offset: float = 0.0) -> bool:
	if not cues.has(cue_name):
		return false
	var entry: Dictionary = cues[cue_name]
	var level: float = float(entry.db) + db_offset
	if float(entry.cooldown) > 0.0:
		return play_limited(cue_name, entry.stream, float(entry.cooldown), level, pitch)
	played[cue_name] = int(played.get(cue_name, 0)) + 1
	play(entry.stream, level, pitch)
	return true

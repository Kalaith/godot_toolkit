extends RefCounted
## Keeps sound cues from piling up when the simulation reports many events at
## once (a burst of hits, a fight at x3, a town settling ten things in one
## tick). At most `per_cue` starts of one cue within `cue_window` seconds (or
## that cue's own cap in `caps`), and at most `total` starts of any cue within
## `total_window`; extras are dropped, never queued. `once(event_id)` lets an
## event that is reported again (a reloaded report, a replayed tick) play
## only the first time. Which events become which cues stays the game's.
##
## No nodes and no engine clock: the owner advances `clock` (or passes `now`),
## so headless checks can drive it. Any unit works if windows and clock agree.
##
##     var gate := CueGate.new()
##     gate.per_cue = 2
##     gate.total = 6
##     func _process(delta): gate.advance(delta)
##     if gate.admit("hit"): cues.cue("hit")

var cue_window: float = 1.0
var per_cue: int = 1
var total_window: float = 1.0
## A very large default: only the per-cue limit applies.
var total: int = 1 << 30
## cue id -> its own count per `cue_window`, instead of `per_cue`.
var caps: Dictionary = {}
## Seconds since the gate was made; advanced by the owner.
var clock: float = 0.0
## Starts and drops per cue (for checks and captions).
var started: Dictionary = {}
var dropped: Dictionary = {}

var _recent: Dictionary = {}
var _recent_all: Array[float] = []
var _seen: Dictionary = {}


func advance(seconds: float) -> void:
	clock += seconds


## True (and counted) when `cue_id` may start now; false drops it. `now`
## overrides the gate's own clock (seconds) for owners that keep their own.
func admit(cue_id: String, now: float = -1.0) -> bool:
	var at: float = clock if now < 0.0 else now
	_prune(_recent_all, at, total_window)
	var times: Array = _recent.get(cue_id, [])
	_prune(times, at, cue_window)
	var cap: int = int(caps.get(cue_id, per_cue))
	if times.size() >= cap or _recent_all.size() >= total:
		dropped[cue_id] = int(dropped.get(cue_id, 0)) + 1
		return false
	times.append(at)
	_recent[cue_id] = times
	_recent_all.append(at)
	started[cue_id] = int(started.get(cue_id, 0)) + 1
	return true


## True the first time `event_id` is seen, false after (and for "").
func once(event_id: String) -> bool:
	if event_id.is_empty() or _seen.has(event_id):
		return false
	_seen[event_id] = true
	return true


## A start exactly one window ago no longer counts. The comparison is exact:
## a game that keeps time in whole milliseconds can pass them as the clock
## and set the windows in milliseconds too.
func _prune(times: Array, at: float, window: float) -> void:
	while not times.is_empty() and at - float(times[0]) >= window:
		times.pop_front()

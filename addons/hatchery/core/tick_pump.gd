extends RefCounted
## Turns frame time into whole simulation ticks: time is added to a carry and
## a tick runs for each full `tick_seconds` in it. The game scales the time it
## passes (speed, pause at 0) and decides what a tick does; this only counts.
## No engine clock, so the same frame times give the same ticks.
##
##     var pump := TickPump.new()
##     pump.tick_seconds = 0.1
##     pump.max_steps = 8
##     func _process(delta):
##         pump.run(delta * speed, func() -> bool:
##             world.step()
##             return not world.finished)
##         view.blend = pump.alpha()

## Simulated seconds one tick covers (any unit, if `run` is given the same).
var tick_seconds: float = 1.0
## Ticks run in one call at most; 0 is no limit.
var max_steps: int = 0
## Before stepping, the carry is cut to this many ticks, so a long hitch is
## dropped rather than replayed. Below 0 keeps it all.
var max_carry: float = -1.0
## After stepping, the carry left over is cut to this many ticks (a short
## backlog for the next frame). Below 0 keeps it all.
var max_backlog: float = -1.0
## Simulated time not yet turned into a tick.
var carry: float = 0.0


## Adds `seconds` and calls `step` once per whole tick. `step` may return
## false to stop early (the tick it just ran still counts). Returns the
## number of ticks run.
func run(seconds: float, step: Callable) -> int:
	if tick_seconds <= 0.0:
		return 0
	carry += maxf(seconds, 0.0)
	if max_carry >= 0.0:
		carry = minf(carry, max_carry * tick_seconds)
	var done: int = 0
	while carry >= tick_seconds and (max_steps <= 0 or done < max_steps):
		# Taken before the step, so a step that calls `reset` leaves it at 0.
		carry -= tick_seconds
		done += 1
		var keep_going: Variant = step.call()
		if keep_going is bool and not keep_going:
			break
	if max_backlog >= 0.0:
		carry = minf(carry, max_backlog * tick_seconds)
	return done


## How far the carry is toward the next tick, 0..1 (to blend views).
func alpha() -> float:
	return clampf(carry / tick_seconds, 0.0, 1.0) if tick_seconds > 0.0 else 0.0


func reset() -> void:
	carry = 0.0

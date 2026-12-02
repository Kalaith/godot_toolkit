extends RefCounted
## The game being played: everything a save must carry, and nothing about the
## screen. Rules code: no scene tree, no Time, no OS, no global randi(); the
## randomness is this run's own generator, so the same seed and the same
## choices give the same game. Replace the example fields (day, steps, roll)
## with the game's own, and keep `snapshot`, `from_snapshot` and `problems`
## in step with them.
const Det = preload("res://addons/hatchery/core/det.gd")
const DataRules = preload("res://addons/hatchery/core/data_rules.gd")

const MAX_COUNT: int = 100000000

var day: int = 1
var steps: int = 0
var roll: int = 0
var rng := RandomNumberGenerator.new()


static func new_game(seed_value: int) -> RefCounted:
	var run: RefCounted = load("res://scripts/rules/run.gd").new()
	run.rng.seed = seed_value
	return run


## One step of play: the example rule. A new day every ten steps.
func step() -> void:
	steps += 1
	roll = rng.randi_range(1, 6)
	if steps % 10 == 0:
		day += 1


## JSON-safe state. The save adds its own schema_version.
func snapshot() -> Dictionary:
	return {"day": day, "steps": steps, "roll": roll, "rng": Det.save_state(rng)}


## A run from a snapshot that `problems` accepted.
static func from_snapshot(data: Dictionary) -> RefCounted:
	var run: RefCounted = load("res://scripts/rules/run.gd").new()
	run.day = int(data.day)
	run.steps = int(data.steps)
	run.roll = int(data.roll)
	Det.load_state(run.rng, data.rng)
	return run


## Every shape problem in a snapshot; empty when it can be loaded.
static func problems(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var rules := DataRules.new(errors, "save")
	rules.integer_between(data, "day", 1, MAX_COUNT)
	rules.integer_between(data, "steps", 0, MAX_COUNT)
	rules.integer_between(data, "roll", 0, 6)
	if not data.get("rng") is Dictionary or not Det.load_state(RandomNumberGenerator.new(), data.rng):
		rules.fail("rng must be a saved generator state")
	return errors

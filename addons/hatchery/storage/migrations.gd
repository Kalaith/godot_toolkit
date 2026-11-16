extends RefCounted
## Brings an older save up to the current schema one step at a time: each
## step upgrades from one schema to the next and feeds the one after, then
## the result is validated. The steps (what changed at each schema) are the
## game's; this is the runner every game rewrote. Hand it to JsonSave:
##
##     const STEPS := {1: _from_1, 2: _from_2}
##     store.migrate = func(data: Dictionary) -> Variant:
##         return Migrations.run(data, STEPS, CURRENT, "schema_version", valid)
##
## A step gets the save (already a deep copy when it came through JsonSave)
## and returns:
## - the upgraded Dictionary: the schema becomes the next one, unless the step
##   set it further itself (one step can cover several old schemas);
## - an empty Dictionary: the save cannot be upgraded, and `run` returns {};
## - null: this step does not apply to this save, so `run` stops and returns
##   the save as far as it got (`valid` then decides whether it loads).

const DataRules = preload("res://addons/hatchery/core/data_rules.gd")


## Runs the steps from `data`'s schema (under `key`) up to `current`. Stops
## early when a schema has no step or a step returns null. With `valid`, a
## result that fails it is returned as {}.
static func run(data: Dictionary, steps: Dictionary, current: int, key: String = "schema_version", valid: Callable = Callable()) -> Dictionary:
	var result: Dictionary = data
	var version: int = int(result.get(key, 0)) if DataRules.whole(result.get(key, 0)) else 0
	while version < current and steps.has(version):
		var step: Callable = steps[version]
		var upgraded: Variant = step.call(result)
		if upgraded == null:
			break
		if not upgraded is Dictionary or (upgraded as Dictionary).is_empty():
			return {}
		result = upgraded
		var reached: Variant = result.get(key, version)
		if not DataRules.whole(reached) or int(reached) <= version:
			result[key] = version + 1
		version = int(result[key])
	if valid.is_valid() and not bool(valid.call(result)):
		return {}
	return result

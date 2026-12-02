extends "res://addons/hatchery/testing/check_module.gd"
## The run is deterministic and survives the save: the same seed plays the
## same game, a saved run loads back as it was and carries on with the same
## draws, and a damaged save is refused rather than loaded.
const Expect = preload("res://addons/hatchery/testing/expect.gd")
const AtomicFile = preload("res://addons/hatchery/storage/atomic_file.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const Run = preload("res://scripts/rules/run.gd")


func check_same_seed_same_game():
	return Expect.deterministic(func(seed_value: int) -> Variant:
		var run: RefCounted = Run.new_game(seed_value)
		for i in range(25):
			run.step()
		return run.snapshot(), 7, "25 steps from seed 7")


func check_save_round_trip():
	var path: String = Expect.scratch_path("save_round_trip.json")
	AtomicFile.remove_all(path)
	SaveGame.use_path(path)
	var run: RefCounted = Run.new_game(11)
	for i in range(12):
		run.step()
	_check("the run saves", SaveGame.save_run(run), SaveGame.last_error())
	var loaded: RefCounted = SaveGame.load_run()
	_check("the run loads", loaded != null, SaveGame.last_error())
	if loaded != null:
		_check("it loads as it was saved", loaded.snapshot() == run.snapshot())
		run.step()
		loaded.step()
		_check("it carries on with the same draws", loaded.roll == run.roll)
	SaveGame.use_path()
	AtomicFile.remove_all(path)
	return verdict()


func check_damaged_save_refused():
	var data: Dictionary = Run.new_game(3).snapshot()
	data["steps"] = -4
	data[SaveGame.KEY] = SaveGame.VERSION
	_check("a negative step count is refused", not SaveGame.valid(data))
	data["steps"] = 0
	data.erase("rng")
	_check("a save without its generator is refused", not SaveGame.valid(data))
	return verdict()

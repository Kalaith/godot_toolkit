extends RefCounted
## The one save file, through the toolkit's JsonSave: validated before and
## after writing, staged, the previous file kept as .bak, a damaged file
## preserved as .corrupt, a file from a newer version never overwritten. A
## failed save never loses progress.
##
## When the snapshot changes shape: raise VERSION and add a step to STEPS
## that turns the old shape into the next one (see the toolkit's
## storage/migrations.gd), so older saves keep loading.
const JsonSave = preload("res://addons/hatchery/storage/json_save.gd")
const JsonIO = preload("res://addons/hatchery/core/json_io.gd")
const Migrations = preload("res://addons/hatchery/storage/migrations.gd")
const Run = preload("res://scripts/rules/run.gd")

const PATH: String = "user://save.json"
const VERSION: int = 1
const KEY: String = "schema_version"
## schema -> Callable(data: Dictionary) -> Variant, upgrading it to schema + 1.
const STEPS: Dictionary = {}

## Checks and captures set this false: nothing is read or written.
static var enabled: bool = true
static var _store: JsonSave = null
static var _path: String = PATH


## Points the store at another file (checks use a scratch file). Without an
## argument it goes back to the real one.
static func use_path(path: String = PATH) -> void:
	_path = path
	_store = null


static func store() -> JsonSave:
	if _store == null:
		_store = JsonSave.new(_path, VERSION, valid)
		_store.schema_key = KEY
		_store.migrate = _migrate
		_store.noun = "the saved game"
	_store.enabled = enabled
	return _store


static func exists() -> bool:
	return enabled and store().exists()


## The saved run, or null when there is none or it cannot be used (then
## `last_error` says why, if anything went wrong).
static func load_run() -> RefCounted:
	var data: Dictionary = store().load_data()
	if data.is_empty():
		return null
	return Run.from_snapshot(JsonIO.whole_numbers(data))


## True when the run was written; otherwise `last_error` says why.
static func save_run(run: RefCounted) -> bool:
	var data: Dictionary = run.snapshot()
	data[KEY] = VERSION
	return store().save_data(data)


static func last_error() -> String:
	return store().last_error


## Before a new game replaces the save, the old one is kept as .previous.
static func start_over() -> bool:
	return store().keep_previous()


static func valid(data: Dictionary) -> bool:
	return Run.problems(JsonIO.whole_numbers(data)).is_empty()


static func _migrate(data: Dictionary) -> Dictionary:
	return Migrations.run(data, STEPS, VERSION, KEY)

extends RefCounted
## A registry of a game's hand-edited JSON catalogs: each file read once,
## cached, checked for its `schema_version`, and indexed by id for lookups.
## Problems are collected, never defaulted away, so a game can show them at
## startup and refuse to run on broken data.
##
##     static var data := DataFiles.new({
##         "zones": "res://data/zones.json",
##         "traits": "res://data/traits.json",
##     }, 1)
##     if not data.load_all(): show(data.errors)
##     var zone: Dictionary = data.find("zones", "zones", "home_clearing")
##
## A catalog kept in several files registers a list of paths: their lists
## under the same key are joined in path order, and any other key comes from
## the first file that has it.
##
##     "monsters": ["res://data/monsters.json", "res://data/monsters_high.json"],
##
## Ids may be text or whole numbers; JSON reads 3 as 3.0, so numeric ids are
## indexed and looked up as ints either way.
##
## Catalog shape (the fields of each entry) is the game's own business: write
## it with DataRules. This only guarantees the file is an object of the
## expected schema and that ids can be looked up.

const JsonIO = preload("res://addons/hatchery/core/json_io.gd")

## name -> res:// path, or an Array of paths for a catalog in several files.
var files: Dictionary
var schema_version: int
## Every problem found while reading, each once.
var errors: Array[String] = []
var _cache: Dictionary = {}
var _index: Dictionary = {}


func _init(paths: Dictionary, expected_schema: int = 1) -> void:
	files = paths
	schema_version = expected_schema


## Reads every registered file. True when all of them are usable.
func load_all() -> bool:
	for name in files:
		file(name)
	return errors.is_empty()


## The parsed object of the named file; {} (and an error) when it is not
## registered, missing, not an object, or of another schema_version.
func file(name: String) -> Dictionary:
	if not _cache.has(name):
		if not files.has(name):
			errors.append("Data file is not registered: " + name)
			_cache[name] = {}
		else:
			_cache[name] = _read(files[name])
	return _cache[name]


## The list under `list_key` in the named file, or [] when it is not a list.
func entries(name: String, list_key: String) -> Array:
	var list: Variant = file(name).get(list_key)
	return list if list is Array else []


## The entry of `list_key` whose "id" is `id`, or {}. The first one wins when
## ids repeat (validation reports repeats).
func find(name: String, list_key: String, id: Variant) -> Dictionary:
	return _ids(name, list_key).get(JsonIO.whole_numbers(id), {})


func has_id(name: String, list_key: String, id: Variant) -> bool:
	return _ids(name, list_key).has(JsonIO.whole_numbers(id))


## Ids in file order.
func ids(name: String, list_key: String) -> Array:
	return _ids(name, list_key).keys()


## Forgets everything read, so the next lookup reads the files again.
func reload() -> void:
	_cache.clear()
	_index.clear()
	errors.clear()


## One path read as is; a list of paths merged. Any unusable part makes the
## whole catalog {} so a half-read catalog is never used.
func _read(source: Variant) -> Dictionary:
	if not source is Array:
		return JsonIO.read_object(String(source), errors, schema_version)
	var merged: Dictionary = {}
	var usable: bool = not (source as Array).is_empty()
	if not usable:
		errors.append("Data file has no paths registered")
	for path: Variant in source:
		var part: Dictionary = JsonIO.read_object(String(path), errors, schema_version)
		if part.is_empty():
			usable = false
			continue
		for key: Variant in part:
			if not merged.has(key):
				merged[key] = part[key].duplicate() if part[key] is Array else part[key]
			elif merged[key] is Array and part[key] is Array:
				merged[key].append_array(part[key])
	return merged if usable else {}


func _ids(name: String, list_key: String) -> Dictionary:
	var key: String = name + "/" + list_key
	if not _index.has(key):
		var table: Dictionary = {}
		for entry in entries(name, list_key):
			if not entry is Dictionary or not entry.has("id"):
				continue
			var id: Variant = JsonIO.whole_numbers(entry.id)
			if not table.has(id):
				table[id] = entry
		_index[key] = table
	return _index[key]

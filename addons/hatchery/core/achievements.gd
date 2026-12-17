extends RefCounted
## An achievement catalog and the bookkeeping every game wrote around it:
## entries in authored order, checked once at startup; earning that keeps the
## player's list in catalog order and reports only what is new; tolerant or
## strict reading of a saved list; secret entries; and a queue of unlocks
## not yet shown. Ported in spirit from macroquad-toolkit's `achievements`.
##
## The game owns the rules (what earns each id), the text, where the earned
## list is saved and what an unlock does (a toast, Steam, a milestone). The
## earned list is the game's own Array of ids, passed in and changed in
## place, so a save keeps whatever shape it already has.
##
##     static var list := Achievements.new()
##     list.load_entries(data.achievements, errors, "achievements.json", ["name", "line"])
##     for id in list.earn(meta.achievements, Rules.after_fight(battle)):
##         toast(list.entry(id).name)
##     meta.achievements = list.clean(saved.get("achievements"))

const DataRules = preload("res://addons/hatchery/core/data_rules.gd")

## Ids in catalog order.
var ids: Array[String] = []
var _entries: Dictionary = {}


## Builds the catalog from `entries` without checking them; use
## `load_entries` where the data has not been checked elsewhere.
func _init(entries: Array = []) -> void:
	for entry: Variant in entries:
		if entry is Dictionary and DataRules.nonempty(entry.get("id")) and not _entries.has(String(entry.id)):
			ids.append(String(entry.id))
			_entries[String(entry.id)] = entry


## Replaces the catalog with `entries`, reporting into `errors`: each entry an
## object with a unique, non-empty text `id`, every key of `text_keys` as
## non-empty text, and `hidden`, when present, true or false. Broken entries
## are left out. Game-specific fields (goals, thresholds) stay the game's to
## check. Returns true when nothing was wrong.
func load_entries(entries: Variant, errors: Array[String], context: String = "achievements", text_keys: Array = ["name"]) -> bool:
	ids.clear()
	_entries.clear()
	var before: int = errors.size()
	var rules := DataRules.new(errors, context)
	if not entries is Array or entries.is_empty():
		rules.fail("needs a list of achievements")
		return false
	for entry: Variant in entries:
		if not entry is Dictionary:
			rules.fail("every achievement must be an object")
			continue
		var id: String = str(entry.get("id", "?"))
		var check: DataRules = rules.at("%s[%s]" % [context, id]) as DataRules
		var ok: bool = check.text(entry, "id")
		for key: String in text_keys:
			ok = check.text(entry, key) and ok
		ok = check.optional(entry, "hidden", "boolean") and ok
		if ok and _entries.has(id):
			ok = check.fail("duplicate id")
		if ok:
			ids.append(id)
			_entries[id] = entry
	return errors.size() == before


func has(id: String) -> bool:
	return _entries.has(id)


## The entry for `id`, or {} when there is none.
func entry(id: String) -> Dictionary:
	return _entries.get(id, {})


func size() -> int:
	return ids.size()


## Adds the known ids of `met` to `earned` (the game's list, changed in place
## and kept in catalog order) and returns the newly earned ones in catalog
## order: empty when nothing is new, so a toast or Steam call fires once. An
## id the catalog lacks is a rule's typo and is reported with push_error.
func earn(earned: Array, met: Array) -> Array[String]:
	var fresh: Array[String] = []
	for id: Variant in met:
		if not _entries.has(str(id)):
			push_error("Achievements: no achievement '%s' in the catalog" % str(id))
		elif not earned.has(str(id)) and not fresh.has(str(id)):
			fresh.append(str(id))
	if fresh.is_empty():
		return fresh
	var all: Array = earned + fresh
	earned.assign(ordered(all))
	return ordered(fresh)


## `earn` for catalog-driven rules: `met` (Callable(entry) -> bool) is asked
## about every entry not yet earned, in catalog order.
func earn_where(earned: Array, met: Callable) -> Array[String]:
	var found: Array = []
	for id: String in ids:
		if not earned.has(id) and bool(met.call(_entries[id])):
			found.append(id)
	return earn(earned, found)


## The known ids of `values`, each once, in catalog order.
func ordered(values: Array) -> Array[String]:
	var result: Array[String] = []
	for id: String in ids:
		if values.has(id):
			result.append(id)
	return result


## A saved list read tolerantly: the known ids, once each, in catalog order.
## Ids of achievements since removed are dropped; anything not a list is [].
func clean(values: Variant) -> Array[String]:
	return ordered(values) if values is Array else ([] as Array[String])


## A saved list read strictly, for a save validator: one line per problem
## (not a list, an unknown id, an id twice), each starting with `context`.
func save_problems(values: Variant, context: String = "achievements") -> Array[String]:
	var found: Array[String] = []
	if not values is Array:
		found.append("%s must be a list" % context)
		return found
	var seen: Array = []
	for id: Variant in values:
		if not id is String or not _entries.has(id):
			found.append("%s: unknown achievement %s" % [context, str(id)])
		elif seen.has(id):
			found.append("%s: achievement listed twice %s" % [context, id])
		seen.append(id)
	return found


## How many of `earned` are in the catalog (a stale id never inflates it).
func count(earned: Array) -> int:
	return ordered(earned).size()


## True for an entry marked `hidden` that is not yet earned: show it as a
## secret, without its name or how to earn it.
func is_secret(id: String, earned: Array) -> bool:
	return bool(entry(id).get("hidden", false)) and not earned.has(id)


## The first earned id, in catalog order, not in `seen`, or "" when the
## player has been shown everything they earned.
func next_unseen(earned: Array, seen: Array) -> String:
	for id: String in ordered(earned):
		if not seen.has(id):
			return id
	return ""


## Records that `id` was shown. False, changing nothing, when it is not
## earned or was shown already.
func mark_seen(earned: Array, seen: Array, id: String) -> bool:
	if not earned.has(id) or seen.has(id):
		return false
	seen.append(id)
	return true

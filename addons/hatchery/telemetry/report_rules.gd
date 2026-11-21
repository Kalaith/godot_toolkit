extends RefCounted
## The shape Hatchery Signals accepts for an event's `data` object (run
## reports), repeated from the portal's EventDataValidator
## (apps/game_analytics/backend/src/Services/EventDataValidator.php; keep the
## two in step). A report that breaks a rule is refused with HTTP 422, which
## also loses every other event in its batch, so signals_client.gd checks
## each report here before queueing it. Games' own checks can call it too.
##
## Rules: an object of at most MAX_KEYS snake_case keys and MAX_BYTES of JSON;
## values are ints, finite floats, bools or id-like strings (letters, digits,
## dot, underscore, hyphen; at most MAX_STRING long); one level of nesting: a
## value may be a map of the same or a list of up to MAX_LIST scalars.

const MAX_BYTES := 8192
const MAX_KEYS := 160
const MAX_LIST := 64
const MAX_STRING := 100

static var _key := RegEx.create_from_string("^[a-z0-9_]{1,64}$")
static var _value := RegEx.create_from_string("^[a-zA-Z0-9._-]*$")


## What is wrong with `data`, one line per problem; empty when the portal
## would accept it.
static func problems(data: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var size: int = JSON.stringify(data).to_utf8_buffer().size()
	if size > MAX_BYTES:
		result.append("report is %d bytes (limit %d)" % [size, MAX_BYTES])
	_object(data, "", 0, result)
	return result


static func _object(data: Dictionary, where: String, depth: int, result: Array[String]) -> void:
	if data.size() > MAX_KEYS:
		result.append("%shas %d keys (limit %d)" % [where, data.size(), MAX_KEYS])
	for key: Variant in data:
		var name: String = where + str(key)
		if not key is String or _key.search(str(key)) == null:
			result.append("key '%s' is not snake_case" % name)
		var item: Variant = data[key]
		if item is Dictionary:
			if depth >= 1:
				result.append("'%s' is nested too deeply" % name)
			else:
				_object(item, name + ".", depth + 1, result)
		elif item is Array:
			if depth >= 1:
				result.append("'%s' is nested too deeply" % name)
			else:
				_list(item, name, result)
		elif not scalar(item):
			result.append("'%s' = '%s' is not an id, number or flag" % [name, item])


static func _list(items: Array, where: String, result: Array[String]) -> void:
	if items.size() > MAX_LIST:
		result.append("list '%s' has %d items (limit %d)" % [where, items.size(), MAX_LIST])
	for item: Variant in items:
		if item is Array or item is Dictionary:
			result.append("'%s' is nested too deeply" % where)
		elif not scalar(item):
			result.append("'%s[]' = '%s' is not an id, number or flag" % [where, item])


## True for a value the portal takes as is: int, finite float, bool or id-like string.
static func scalar(value: Variant) -> bool:
	if value is bool or value is int:
		return true
	if value is float:
		return is_finite(value)
	if value is String or value is StringName:
		var text: String = str(value)
		return text.length() <= MAX_STRING and _value.search(text) != null
	return false

extends RefCounted
## Player-facing text from data/text*.json through the toolkit's TextCatalog.
## An unknown key shows itself on screen and the data check reports it.
## `{key:<action>}` in a label shows the key bound to that action now, so a
## rebinding never leaves a hint naming the wrong key.
const TextCatalog = preload("res://addons/hatchery/core/text_catalog.gd")
const KeyBindings = preload("res://addons/hatchery/input/key_bindings.gd")

const FILES: Array[String] = ["res://data/text_ui.json"]

static var catalog: TextCatalog = TextCatalog.new(FILES)


static func has(key: String) -> bool:
	return catalog.has(key)


static func label(key: String) -> String:
	return KeyBindings.fill_hints(catalog.label(key))


static func format(key: String, args: Dictionary) -> String:
	return KeyBindings.fill_hints(catalog.format(key, args))


## Missing or malformed catalog files and keys defined twice.
static func problems() -> Array[String]:
	return catalog.problems()

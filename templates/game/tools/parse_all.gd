extends "res://addons/hatchery/testing/parse_runner.gd"
## Loads every script so a parse error fails even where nothing runs it yet.
## Run: godot --headless --path . --script res://tools/parse_all.gd


func folders() -> Array[String]:
	return ["res://scripts", "res://tools"]

extends "res://addons/hatchery/testing/check_runner.gd"
## Headless scenario checks for the data and rules code (kept out of the export).
## Run: godot --headless --path . --script res://tools/sim_checks.gd [-- --only=<text>]
## Check methods stay untyped: a runtime error then returns null and fails.


func modules() -> Array[String]:
	return [
		"res://tools/checks/checks_data.gd",
		"res://tools/checks/checks_save.gd",
		"res://tools/checks/checks_standards.gd",
	]

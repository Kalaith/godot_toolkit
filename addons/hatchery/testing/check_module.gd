extends RefCounted
## A base for check modules run by testing/check_runner.gd: each `check_*`
## method makes its assertions with `_check` and ends with `return verdict()`,
## "" when every assertion held, else the names of those that failed (with
## their detail). A game's own base extends this and adds what its scenarios
## share (a catalog loaded once, builders).
##
##     extends "res://addons/hatchery/testing/check_module.gd"
##     func check_hp_never_negative():
##         _check("hp stays at or above 0", unit.hp >= 0, str(unit.hp))
##         return verdict()

var _failed: Array[String] = []


## Records `name` as failed unless `ok`; `detail` explains a failure.
func _check(name: String, ok: bool, detail: String = "") -> void:
	if not ok:
		_failed.append(name + ("  (" + detail + ")" if not detail.is_empty() else ""))


## "" when every _check since the last verdict held, else what failed.
func verdict() -> String:
	var result: String = "; ".join(_failed)
	_failed.clear()
	return result

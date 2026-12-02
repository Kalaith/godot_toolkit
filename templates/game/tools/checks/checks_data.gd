extends "res://addons/hatchery/testing/check_module.gd"
## The game's data loads clean: the same validation the title runs before it
## lets anyone play.
const Main = preload("res://scripts/presentation/main.gd")


func check_data_validates():
	var errors: Array[String] = Main.validate_data()
	_check("no data errors", errors.is_empty(), "\n".join(errors))
	return verdict()

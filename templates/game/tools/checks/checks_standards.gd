extends "res://addons/hatchery/testing/check_module.gd"
## The shared standards as checks: every file and function within the size
## limits, and the palette's text readable in standard and accessible modes.
const SizeLimits = preload("res://addons/hatchery/testing/size_limits.gd")
const Style = preload("res://scripts/presentation/ui/style.gd")


func check_files_stay_within_size_limits():
	var found: Array[String] = SizeLimits.problems("res://")
	_check("files and functions within limits", found.is_empty(), "\n".join(found))
	return verdict()


func check_palette_text_reads():
	var palette: RefCounted = Style._palette()
	var standard: Array[String] = palette.contrast_problems()
	palette.set_accessibility(true, true)
	var accessible: Array[String] = palette.contrast_problems()
	_check("standard palette", standard.is_empty(), "\n".join(standard))
	_check("accessible palette", accessible.is_empty(), "\n".join(accessible))
	return verdict()

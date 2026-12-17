extends RefCounted
## Contrast measurement and the size gate.
const Contrast = preload("res://addons/hatchery/ui/contrast.gd")
const Palette = preload("res://addons/hatchery/ui/palette.gd")
const SizeLimits = preload("res://addons/hatchery/testing/size_limits.gd")
const Expect = preload("res://addons/hatchery/testing/expect.gd")


func check_contrast_matches_wcag():
	var dim: Color = Color(0.4, 0.4, 0.4)
	var dark := Color("12111a")
	var fixed: Color = Contrast.darken_until(Color("8a8a8a"), Color.WHITE, 16)
	# A transparent label is its background whatever the fill: it can never pass.
	var never: Color = Contrast.darken_until(Color.WHITE, Color(1, 1, 1, 0), 16)
	return Expect.all([
		Expect.near(Contrast.ratio(Color.BLACK, Color.WHITE), 21.0, 0.01, "black on white"),
		Expect.near(Contrast.ratio(Color.WHITE, Color.WHITE), 1.0, 0.001, "a colour on itself"),
		Expect.truthy(Contrast.ratio(Color(1, 1, 1, 0.3), dark) < Contrast.ratio(Color.WHITE, dark), "alpha is composited first"),
		Expect.truthy(not Contrast.passes(dim, dark, 16) and Contrast.passes(dim, dark, 24), "large text needs less"),
		Expect.truthy(Contrast.passes(Color.WHITE, fixed, 16), "darken_until makes the pair readable"),
		Expect.equal(Contrast.darken_until(dark, Color.WHITE, 16), dark, "a readable fill is left alone"),
		Expect.equal(never, Color(0, 0, 0, 1), "an impossible pair stops at black"),
	])


func check_default_palette_reads_in_every_mode():
	var palette := Palette.new()
	var standard: Array[String] = palette.contrast_problems()
	palette.set_accessibility(true, true)
	var accessible: Array[String] = palette.contrast_problems()
	palette.muted = palette.panel.lightened(0.1)
	var dimmed: Array[String] = palette.contrast_problems()
	return Expect.all([
		Expect.empty(standard, "default palette"),
		Expect.empty(accessible, "colour-safe, high-contrast palette"),
		Expect.truthy(dimmed.size() == 1 and dimmed[0].begins_with("muted on panel"), "a dim colour is named: " + str(dimmed)),
	])


func check_size_limits_count_files_and_functions():
	var lines: PackedStringArray = PackedStringArray([
		"extends RefCounted",
		"## a doc comment",
		"func short() -> void:",
		"\tpass",
		"",
		"",
		"## introduces the next one",
		"static func longer(a: int) -> int:",
		"\tvar b := a",
		"# a column-0 comment inside",
		"\treturn b",
		"",
		"var after := 1",
	])
	var lengths: Array = SizeLimits.function_lengths(lines)
	var path: String = Expect.scratch_path("size_limits.gd")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()
	var tight: Array[String] = SizeLimits.file_problems(path, 10, 3)
	return Expect.all([
		Expect.equal(lengths, [["short", 2], ["longer", 4]], "function lengths"),
		Expect.equal(tight.size(), 2, "file and function over tight limits: " + str(tight)),
		Expect.truthy(tight[0].ends_with("13 lines (limit 10)"), "the final newline is not a line"),
		Expect.truthy(tight[1].contains("func longer() is 4 lines"), "the long function is named"),
		Expect.empty(SizeLimits.file_problems(path), "shared limits pass"),
		Expect.truthy(SizeLimits.problems("res://no_such_folder").size() == 1, "a missing folder fails"),
	])


func check_size_limits_skip_git_ignored_folders():
	var root: String = "user://checks/size_root"
	DirAccess.make_dir_recursive_absolute(root + "/notes")
	DirAccess.make_dir_recursive_absolute(root + "/scripts")
	var ignore := FileAccess.open(root + "/.gitignore", FileAccess.WRITE)
	ignore.store_string("# comment\n/notes/\n*.tmp\nbuild/out/\n")
	ignore.close()
	for path: String in [root + "/notes/long.md", root + "/scripts/long.md"]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string("line\n".repeat(5))
		file.close()
	var found: Array[String] = SizeLimits.problems(root, 3)
	return Expect.all([
		Expect.equal(SizeLimits.ignored_folders(root), ["notes"], "only plain folder entries"),
		Expect.truthy(found.size() == 1 and found[0].contains("scripts/long.md"), "ignored folder skipped: " + str(found)),
	])


func check_toolkit_stays_within_size_limits():
	var found: Array[String] = SizeLimits.problems("res://addons/hatchery", SizeLimits.FILE_LIMIT, SizeLimits.FUNCTION_LIMIT, SizeLimits.EXTENSIONS, [])
	found.append_array(SizeLimits.problems("res://tools"))
	return Expect.empty(found, "toolkit sizes")

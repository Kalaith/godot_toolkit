extends RefCounted
## The shared size rule as a check instead of a shell line someone has to
## remember: files at most `file_limit` lines (scripts, scenes, data, docs),
## GDScript functions at most `function_limit` lines. Ported from
## macroquad-toolkit's `source_gate`, which every Rust game runs as a test.
##
## Every physical line counts, blank and comment lines included: the rule is
## met by moving content into its own file, never by squeezing it.
##
##     func check_files_stay_within_size_limits():
##         return Expect.empty(SizeLimits.problems("res://"), "size limits")
##
## Hidden folders (.godot, .git) are always skipped, and so are the names in
## `skip` wherever they sit (`addons` by default, because the toolkit there
## is linked in and checks itself) and plain folder entries of the root's
## `.gitignore`.

const FILE_LIMIT: int = 800
const FUNCTION_LIMIT: int = 400
const EXTENSIONS: Array[String] = ["gd", "tscn", "json", "md"]
const SKIP: Array[String] = ["addons", "builds", "exports"]


## One line per file or function over its limit under `root`, e.g.
## "res://scripts/world.gd: 912 lines (limit 800)" or
## "res://scripts/world.gd: func build() is 431 lines (limit 400)".
## A missing `root` is itself a problem, so a mistyped path cannot pass.
static func problems(root: String = "res://", file_limit: int = FILE_LIMIT, function_limit: int = FUNCTION_LIMIT, extensions: Array[String] = EXTENSIONS, skip: Array[String] = SKIP) -> Array[String]:
	var found: Array[String] = []
	if not DirAccess.dir_exists_absolute(root):
		found.append("%s: folder not found" % root)
		return found
	var skipped: Array[String] = skip.duplicate()
	skipped.append_array(ignored_folders(root))
	var files: Array[String] = []
	_collect(root, extensions, skipped, files)
	files.sort()
	for path: String in files:
		found.append_array(file_problems(path, file_limit, function_limit))
	return found


## Folder names `root/.gitignore` ignores outright (`/reference/`,
## `builds/`), so untracked material such as research notes is not counted.
## Patterns with wildcards or more than one path segment are left alone.
static func ignored_folders(root: String) -> Array[String]:
	var names: Array[String] = []
	var path: String = root.trim_suffix("/") + "/.gitignore"
	if not FileAccess.file_exists(path):
		return names
	for raw: String in FileAccess.get_file_as_string(path).split("\n"):
		var entry: String = raw.strip_edges()
		if not entry.ends_with("/") or entry.begins_with("#") or entry.begins_with("!"):
			continue
		var name: String = entry.trim_prefix("/").trim_suffix("/")
		if name.is_empty() or name.contains("/") or name.contains("*") or name.contains("?") or name.contains("["):
			continue
		names.append(name)
	return names


## The problems of one file (its length, then each long function in a .gd).
static func file_problems(path: String, file_limit: int = FILE_LIMIT, function_limit: int = FUNCTION_LIMIT) -> Array[String]:
	var found: Array[String] = []
	var text: String = FileAccess.get_file_as_string(path)
	var lines: PackedStringArray = text.split("\n")
	if text.ends_with("\n"):
		lines.resize(lines.size() - 1)
	if lines.size() > file_limit:
		found.append("%s: %d lines (limit %d)" % [path, lines.size(), file_limit])
	if path.get_extension() == "gd":
		for entry: Array in function_lengths(lines):
			if int(entry[1]) > function_limit:
				found.append("%s: func %s() is %d lines (limit %d)" % [path, entry[0], entry[1], function_limit])
	return found


## [name, lines] for each top-level function: from its `func` line to its
## last indented, non-blank line (trailing blanks and the comments that
## introduce the next declaration are not counted).
static func function_lengths(lines: PackedStringArray) -> Array:
	var result: Array = []
	var name: String = ""
	var start: int = -1
	var last: int = -1
	for i in range(lines.size()):
		var line: String = lines[i]
		var header: String = _function_name(line)
		if not header.is_empty():
			if start >= 0:
				result.append([name, last - start + 1])
			name = header
			start = i
			last = i
		elif start >= 0 and not line.strip_edges().is_empty():
			if line.begins_with("\t") or line.begins_with(" "):
				last = i
			elif not line.begins_with("#") and not line.begins_with("@"):
				result.append([name, last - start + 1])
				start = -1
	if start >= 0:
		result.append([name, last - start + 1])
	return result


static func _function_name(line: String) -> String:
	var rest: String = line
	if rest.begins_with("static "):
		rest = rest.substr(7)
	if not rest.begins_with("func "):
		return ""
	return rest.substr(5).get_slice("(", 0).strip_edges()


static func _collect(folder: String, extensions: Array[String], skip: Array[String], into: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(folder)
	if dir == null:
		return
	dir.include_hidden = false
	var base: String = folder if folder.ends_with("/") else folder + "/"
	for sub: String in dir.get_directories():
		if not sub.begins_with(".") and not skip.has(sub):
			_collect(base + sub, extensions, skip, into)
	for file: String in dir.get_files():
		if extensions.has(file.get_extension()):
			into.append(base + file)

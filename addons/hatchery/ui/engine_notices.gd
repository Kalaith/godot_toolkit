extends RefCounted
## The licence notices every shipped Godot build owes: the engine's own
## licence and the copyright and licence of each third-party part it is built
## from. All of it is read from `Engine`, so it always matches the build. The
## game's credits page lays it out however it likes; this only supplies text.

const ENGINE_FILE: String = "LICENSE-Godot.txt"
const THIRD_PARTY_FILE: String = "THIRD-PARTY-NOTICES-Godot.txt"


## Godot's own MIT licence.
static func licence() -> String:
	return Engine.get_license_text()


## Each third-party component: {name, parts: [{files, copyright, license}]}.
static func components() -> Array[Dictionary]:
	return Engine.get_copyright_info()


## The full text of one licence by its id ("Expat", "Zlib", ...), or "".
static func licence_text(id: String) -> String:
	return str(Engine.get_license_info().get(id, ""))


## The ids of the licences a component's parts are under, each once and in
## the order met, keeping only ones the engine has the text of.
static func component_licence_ids(component: Dictionary) -> PackedStringArray:
	var known: Dictionary = Engine.get_license_info()
	var ids: PackedStringArray = []
	for part: Dictionary in component.get("parts", []):
		var id: String = str(part.get("license", ""))
		if known.has(id) and not ids.has(id):
			ids.append(id)
	return ids


## One component's copyright holders and licence, a paragraph per part.
static func component_summary(component: Dictionary, copyright_word: String = "Copyright", licence_word: String = "Licence") -> String:
	var paragraphs: PackedStringArray = []
	for part: Dictionary in component.get("parts", []):
		var holders: PackedStringArray = []
		for holder in part.get("copyright", []):
			holders.append(str(holder))
		paragraphs.append("%s: %s\n%s: %s" % [copyright_word, ", ".join(holders), licence_word, str(part.get("license", ""))])
	return "\n\n".join(paragraphs)


## Every component with its files, licence and copyright holders, then the
## text of each licence named (sorted): the engine's third-party notice.
static func third_party() -> String:
	var lines: PackedStringArray = []
	for component in components():
		lines.append(str(component.get("name", "")))
		for part: Dictionary in component.get("parts", []):
			lines.append("  %s: %s" % [", ".join(part.get("files", [])), str(part.get("license", ""))])
			for holder in part.get("copyright", []):
				lines.append("  © %s" % str(holder))
	var licences: Dictionary = Engine.get_license_info()
	var names: Array = licences.keys()
	names.sort()
	for name in names:
		lines.append("")
		lines.append("----- %s -----" % str(name))
		lines.append(str(licences[name]))
	return "\n".join(lines)


## `text` made safe to show in a RichTextLabel with BBCode on.
static func escape_bbcode(text: String) -> String:
	return text.replace("[", "[lb]")


## Writes the engine licence and third-party notice as plain text files into
## `directory` (an absolute or res:// path), for shipping beside the build.
## Returns the first error met, or OK.
static func write_files(directory: String) -> Error:
	var path: String = ProjectSettings.globalize_path(directory)
	var made: Error = DirAccess.make_dir_recursive_absolute(path)
	if made != OK:
		return made
	for entry: Array in [[ENGINE_FILE, licence()], [THIRD_PARTY_FILE, third_party()]]:
		var file := FileAccess.open(path.path_join(str(entry[0])), FileAccess.WRITE)
		if file == null:
			return FileAccess.get_open_error()
		file.store_string(str(entry[1]).replace("\r\n", "\n"))
		file.close()
	return OK

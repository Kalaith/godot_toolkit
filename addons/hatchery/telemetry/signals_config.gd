extends RefCounted
## Where and whether a game reports to Hatchery Signals: its config file, the
## launch conditions that keep reporting off, and the platform and source
## each batch is tagged with. Used by signals_client.gd.
##
## The config file (each game's `data/analytics.json`, path chosen by the game):
##
##     {
##         "schema_version": 1,
##         "endpoint": "https://webhatchery.au/game_analytics/api/v1/events",
##         "game": "<the game's slug in the portal>",
##         "write_key": "<the key from the portal's Games page (<portal>/games)>"
##     }
##
## The key ships in the build; it identifies the game, it is not a secret.

const JsonIo = preload("res://addons/hatchery/core/json_io.gd")
const LaunchArgs = preload("res://addons/hatchery/settings/launch_args.gd")

const SCHEMA_VERSION := 1
const SLUG := "^[a-zA-Z0-9._-]{1,80}$"


## The config at `path`, or {} with what is wrong appended to `errors`.
static func read(path: String, errors: Array[String]) -> Dictionary:
	var config: Dictionary = JsonIo.read_object(path, errors, SCHEMA_VERSION)
	if config.is_empty():
		return {}
	var start: int = errors.size()
	var slug := RegEx.create_from_string(SLUG)
	for key in ["game", "write_key"]:
		if not config.get(key) is String or slug.search(str(config[key])) == null:
			errors.append("%s: '%s' must be a slug of letters, digits, '.', '_' or '-'" % [path, key])
	if not config.get("endpoint") is String or not str(config["endpoint"]).begins_with("https://"):
		errors.append("%s: 'endpoint' must be an https URL" % path)
	return config if errors.size() == start else {}


## False for launches that must not report: headless runs (checks, servers)
## and the `--no-save` (capture tours) and `--no-analytics` options.
static func allowed(args: Variant = null) -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	return not LaunchArgs.has("no-save", args) and not LaunchArgs.has("no-analytics", args)


## "web", "windows", "linux", "macos", ...
static func platform() -> String:
	return "web" if OS.has_feature("web") else OS.get_name().to_lower().replace(" ", "_")


## application/config/version from project.godot.
static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


## Where this build is being played: "dev" from the editor; on the web "itch"
## (itch.io's CDN), "webhatchery" (webhatchery.au) or "preview" (anything
## else, such as the local web root); on desktop "steam" when `steam` (the
## game's Steam bridge started) else "desktop".
static func source(steam: bool) -> String:
	if OS.has_feature("editor"):
		return "dev"
	if OS.has_feature("web"):
		return web_source(str(JavaScriptBridge.eval("window.location.hostname", true)))
	return "steam" if steam else "desktop"


## The web source for a page host name.
static func web_source(host: String) -> String:
	if host.ends_with("itch.zone") or host.ends_with("itch.io") or host.ends_with("hwcdn.net"):
		return "itch"
	return "webhatchery" if host.ends_with("webhatchery.au") else "preview"

extends Node
## Anonymous play statistics for Hatchery Signals (apps/game_analytics in the
## WebHatchery repo; its docs/EVENT_CONTRACT.md is the contract): session
## start, a heartbeat per minute of active play, session end, milestones
## (once per installation), run reports, and the demo, full-game-link and
## game-completed events. One per game launch, added to the tree:
##
##     var signals := SignalsClient.new()
##     add_child(signals)
##     signals.is_playing = func() -> bool: return phase in PLAYING
##     signals.start("res://data/analytics.json", SignalsConfig.allowed(),
##             bool(settings.value(SignalsClient.SETTING_KEY)), steam.active)
##     ...
##     signals.run_ended(MyRunReport.ended(run))
##
## It never blocks or slows the game: events queue in memory and go out in
## batches on one HTTPRequest (signals_queue.gd). Run reports and the session
## end are also kept on disk, so a report the player quit before sending goes
## out next launch. The only id is a random one made fresh each launch and
## never stored for reuse, so nothing links one launch to another. The
## milestones already sent live in their own user:// file, on this device only.
## Reports must pass report_rules.gd; one that does not is reported with
## push_error and dropped, so it cannot sink its batch.
##
## Active time counts real seconds (slow motion and hit freezes do not slow
## it) while the window has focus and either `is_playing` is true or the
## player gave input in the last IDLE_GRACE seconds.

const SignalsConfig = preload("res://addons/hatchery/telemetry/signals_config.gd")
const SignalsQueue = preload("res://addons/hatchery/telemetry/signals_queue.gd")
const ReportRules = preload("res://addons/hatchery/telemetry/report_rules.gd")
const JsonIo = preload("res://addons/hatchery/core/json_io.gd")
const AtomicFile = preload("res://addons/hatchery/storage/atomic_file.gd")

## The settings key and English label every game uses for the opt-out toggle.
const SETTING_KEY := "share_play_data"
const SETTING_LABEL := "Share anonymous play stats"
const IDS_PATH := "user://analytics.json"
const QUEUE_PATH := "user://analytics_queue.json"
const FLUSH_SECONDS := 20.0
const HEARTBEAT_SECONDS := 60.0
const IDLE_GRACE := 45.0
const REQUEST_TIMEOUT := 20.0
## Events kept on disk until delivered.
const KEPT: Array[String] = ["run_started", "run_ended", "session_ended", "milestone", "demo_completed", "full_game_clicked", "game_completed"]

## An event joined the queue (checks read it).
signal queued(event: Dictionary)
## A batch was answered: the HTTP status (0 when none came) and its size.
signal batch_sent(code: int, count: int)

## () -> bool: true while the player is in gameplay (a fight, a turn, a run).
var is_playing: Callable = func() -> bool: return false
## Why reporting is off ("" when on), for logs and checks.
var status: String = "not started"
## Replaces the configured endpoint (a game check's local server; never the live portal).
var endpoint_override: String = ""
## Where the sent milestones and the unsent events are kept (checks use their own files).
var ids_path: String = IDS_PATH
var queue_path: String = QUEUE_PATH

var _allowed: bool = false
var _enabled: bool = false
var _config: Dictionary = {}
var _envelope: Dictionary = {}
var _session_id: String = ""
var _milestones: Array[String] = []
var _queue: SignalsQueue
var _http: HTTPRequest
var _last_tick: int = 0
var _active: float = 0.0
var _elapsed: float = 0.0
var _run_active: float = 0.0
var _idle: float = 0.0
var _until_flush: float = FLUSH_SECONDS
var _until_heartbeat: float = HEARTBEAT_SECONDS
var _ended: bool = false


## `config_path`: the game's analytics.json (signals_config.gd); `allowed`:
## false for launches that must not report (SignalsConfig.allowed(), and
## anything else the game knows); `on`: the player's setting; `steam`: the
## game's Steam bridge started. A bad config is reported with push_error and
## leaves reporting off; the game carries on.
func start(config_path: String, allowed: bool, on: bool, steam: bool) -> void:
	_allowed = allowed
	if not _allowed:
		status = "off for this launch"
		return
	var errors: Array[String] = []
	_config = SignalsConfig.read(config_path, errors)
	if not errors.is_empty():
		for error in errors:
			push_error(error)
		_allowed = false
		status = "bad " + config_path
		return
	_envelope = {
		"schema_version": 1, "game": _config["game"], "version": SignalsConfig.version(),
		"platform": SignalsConfig.platform(), "source": SignalsConfig.source(steam),
	}
	_queue = SignalsQueue.new(queue_path, KEPT)
	_queue.send = _send
	_load_milestones()
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	set_enabled(on)


## The player's opt-out setting. Switching it off drops everything not yet sent.
func set_enabled(on: bool) -> void:
	if not _allowed or on == _enabled:
		return
	_enabled = on
	if not on:
		status = "switched off by the player"
		_queue.clear()
		return
	status = ""
	_queue.load_kept()
	_session_id = _random_id()
	_last_tick = Time.get_ticks_msec()
	_track("session_started")
	_queue.flush()


func is_enabled() -> bool:
	return _enabled


## A named progression moment (stable snake_case), sent every time.
func milestone(name: String) -> void:
	_track("milestone", name)


## A milestone sent at most once per installation, such as "floor_3_reached".
func milestone_once(name: String) -> void:
	if not _enabled or _milestones.has(name):
		return
	_milestones.append(name)
	_save_milestones()
	_track("milestone", name)


## Starts the run clock and sends `report` (report_rules.gd); pass {} when a
## saved run is continued, to restart the clock without a report.
func run_started(report: Dictionary) -> void:
	_run_active = 0.0
	if not report.is_empty() and _report_ok(report, "run_started"):
		_track("run_started", "", report)
		milestone_once("first_run_started")


## Active seconds since the run started or was continued this launch.
func run_seconds() -> int:
	return roundi(_run_active)


## Sends the report of a run that was lost, won or abandoned, straight away.
func run_ended(report: Dictionary) -> void:
	if _report_ok(report, "run_ended"):
		_track("run_ended", "", report)
		milestone_once("first_run_finished")
	_flush()


## The player reached the designed end of a demo.
func demo_completed() -> void:
	_track("demo_completed")
	_flush()


## Call just before opening a store or full-game link.
func full_game_clicked() -> void:
	_track("full_game_clicked")
	_flush()


## The full game's completion condition was met.
func game_completed() -> void:
	_track("game_completed")
	_flush()


func _process(_delta: float) -> void:
	if not _enabled:
		return
	var now: int = Time.get_ticks_msec()
	var step: float = clampf(float(now - _last_tick) / 1000.0, 0.0, 1.0)
	_last_tick = now
	_elapsed += step
	_idle += step
	if DisplayServer.window_is_focused() and (_idle < IDLE_GRACE or bool(is_playing.call())):
		_active += step
		_run_active += step
		_until_heartbeat -= step
		if _until_heartbeat <= 0.0:
			_until_heartbeat += HEARTBEAT_SECONDS
			_track("session_heartbeat")
	_queue.tick(step)
	_until_flush -= step
	if _until_flush <= 0.0:
		_until_flush = FLUSH_SECONDS
		_flush()


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventScreenTouch:
		_idle = 0.0


## The window's close button and get_tree().quit() both end here; the session
## end goes out with the next launch's first batch.
func _notification(what: int) -> void:
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE) and _enabled and not _ended:
		_ended = true
		_track("session_ended")
		_queue.save()


func _report_ok(report: Dictionary, kind: String) -> bool:
	var problems: Array[String] = ReportRules.problems(report)
	for problem in problems:
		push_error("Hatchery Signals %s report dropped: %s" % [kind, problem])
	return problems.is_empty()


func _track(event_name: String, value: String = "", data: Dictionary = {}) -> void:
	if not _enabled:
		return
	var event: Dictionary = {
		"event_id": _random_id(), "session_id": _session_id,
		"event": event_name, "active_seconds": roundi(_active), "session_elapsed_seconds": roundi(_elapsed),
	}
	if not value.is_empty():
		event["value"] = value
	if not data.is_empty():
		event["data"] = data
	_queue.add(event)
	queued.emit(event)


func _flush() -> void:
	if _enabled:
		_queue.flush()


## The queue's sender: one POST of `batch` with the game's envelope and key.
func _send(batch: Array[Dictionary]) -> bool:
	if not _http.is_inside_tree():
		return false
	var body: Dictionary = _envelope.duplicate()
	body["events"] = batch
	var headers := PackedStringArray(["Content-Type: application/json", "X-WebHatchery-Analytics-Key: " + str(_config["write_key"])])
	var endpoint: String = endpoint_override if not endpoint_override.is_empty() else str(_config["endpoint"])
	return _http.request(endpoint, headers, HTTPClient.METHOD_POST, JSON.stringify(body)) == OK


func _on_request_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var answer: int = code if result == HTTPRequest.RESULT_SUCCESS else 0
	var count: int = _queue.sending.size()
	_queue.answered(answer)
	batch_sent.emit(answer, count)


func _random_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


func _load_milestones() -> void:
	var saved: Variant = JsonIo.from_bytes(AtomicFile.read_bytes(ids_path))
	_milestones.clear()
	if not saved is Dictionary:
		return
	if saved.get("milestones") is Array:
		for name: Variant in saved["milestones"]:
			_milestones.append(str(name))
	if saved.has("installation_id"):
		# Older builds kept a permanent id here: erase it, from the backup too.
		_save_milestones()
		AtomicFile.remove_all(ids_path + AtomicFile.BAK)


func _save_milestones() -> void:
	var error: String = AtomicFile.write(ids_path, JsonIo.bytes({"schema_version": 1, "milestones": _milestones}))
	if not error.is_empty():
		push_warning("Hatchery Signals milestones not saved: " + error)

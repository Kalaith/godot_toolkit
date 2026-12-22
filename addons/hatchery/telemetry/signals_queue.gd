extends RefCounted
## The event queue behind signals_client.gd: holds events until a batch is
## answered, sends at most BATCH at a time, waits longer after each failure,
## and keeps the event kinds worth surviving a quit in a file under user://.
## It never touches the network or the scene tree itself: the client gives it
## a `send` Callable and reports each answer with `answered()`, so checks can
## drive it with no network.
##
## Answers: a 2xx is delivered; a 4xx other than 429 is refused and dropped,
## since it would be refused forever; anything else (no answer, 429, 5xx) puts
## the batch back and waits RETRY_FIRST, then twice as long each time up to
## RETRY_MAX.

const JsonIo = preload("res://addons/hatchery/core/json_io.gd")
const AtomicFile = preload("res://addons/hatchery/storage/atomic_file.gd")

const BATCH := 25
const MAX_EVENTS := 200
const RETRY_FIRST := 15.0
const RETRY_MAX := 600.0

## (batch: Array[Dictionary]) -> bool: starts sending `batch`, false when it
## could not start (it is then retried later).
var send: Callable = Callable()
## Events not yet delivered, oldest first (including the batch being sent).
var events: Array[Dictionary] = []
## The batch waiting for an answer, or empty.
var sending: Array[Dictionary] = []
## Seconds before the next batch may go after a failure.
var retry_wait: float = 0.0

var _path: String
var _kept: Array[String] = []
var _backoff: float = 0.0


## `path`: the user:// file for unsent events; `kept`: the event names saved
## there (others, such as heartbeats, are lost on quit).
func _init(path: String, kept: Array[String]) -> void:
	_path = path
	_kept = kept.duplicate()


func add(event: Dictionary) -> void:
	events.append(event)
	while events.size() > MAX_EVENTS:
		events.pop_front()
	if _kept.has(str(event.get("event", ""))):
		save()


func tick(seconds: float) -> void:
	retry_wait = maxf(retry_wait - seconds, 0.0)


## Sends the next batch unless one is waiting, a retry is pending or there is nothing to send.
func flush() -> void:
	if events.is_empty() or not sending.is_empty() or retry_wait > 0.0 or not send.is_valid():
		return
	sending = events.slice(0, BATCH)
	if not bool(send.call(sending)):
		sending = []
		_wait()


## The answer to the batch being sent: the HTTP status, 0 when none came.
func answered(code: int) -> void:
	var batch: Array[Dictionary] = sending
	sending = []
	if not delivered(code) and not refused(code):
		_wait()
		return
	if refused(code):
		push_warning("Hatchery Signals refused a batch of %d events (HTTP %d); dropped." % [batch.size(), code])
	for event in batch:
		events.erase(event)
	_backoff = 0.0
	save()
	flush()


static func delivered(code: int) -> bool:
	return code >= 200 and code < 300


static func refused(code: int) -> bool:
	return code >= 400 and code < 500 and code != 429


## Forgets every unsent event, on disk too.
func clear() -> void:
	events.clear()
	sending = []
	retry_wait = 0.0
	_backoff = 0.0
	AtomicFile.remove_all(_path)


## Adds the events a previous launch kept, before any new ones.
func load_kept() -> void:
	var saved: Variant = JsonIo.from_bytes(AtomicFile.read_bytes(_path))
	if not saved is Dictionary or not saved.get("events") is Array:
		return
	var restored: Array[Dictionary] = []
	for event: Variant in saved["events"]:
		if event is Dictionary and str(event.get("event_id", "")).length() == 32:
			var kept: Dictionary = JsonIo.whole_numbers(event)
			kept.erase("installation_id")  # The permanent id older builds sent.
			restored.append(kept)
	restored.append_array(events)
	events = restored


func save() -> void:
	var kept: Array[Dictionary] = []
	for event in events:
		if _kept.has(str(event.get("event", ""))):
			kept.append(event)
	if kept.is_empty():
		AtomicFile.remove_all(_path)
		return
	var error: String = AtomicFile.write(_path, JsonIo.bytes({"schema_version": 1, "events": kept}))
	if not error.is_empty():
		push_warning("Hatchery Signals queue not saved: " + error)


func _wait() -> void:
	_backoff = clampf(_backoff * 2.0, RETRY_FIRST, RETRY_MAX)
	retry_wait = _backoff

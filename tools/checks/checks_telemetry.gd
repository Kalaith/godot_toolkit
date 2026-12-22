extends RefCounted
## Hatchery Signals reporting, offline: the report rules match the portal's
## validator, the queue batches, retries, drops refused batches and keeps the
## right events across a quit with their numbers still integers, and the
## config and launch gating behave. No network: the queue's sender is faked.
const SignalsClient = preload("res://addons/hatchery/telemetry/signals_client.gd")
const SignalsQueue = preload("res://addons/hatchery/telemetry/signals_queue.gd")
const SignalsConfig = preload("res://addons/hatchery/telemetry/signals_config.gd")
const ReportRules = preload("res://addons/hatchery/telemetry/report_rules.gd")
const JsonIo = preload("res://addons/hatchery/core/json_io.gd")
const AtomicFile = preload("res://addons/hatchery/storage/atomic_file.gd")
const Expect = preload("res://addons/hatchery/testing/expect.gd")

const KEPT: Array[String] = ["run_ended", "milestone"]


func _event(name: String, index: int) -> Dictionary:
	return {"event_id": "%032d" % index, "event": name, "active_seconds": index, "data": {"wave": index, "player": {"claw": 2}}}


## A queue on a fresh scratch file (the path is passed on: Expect.scratch_path
## clears the file each call) with a fake sender that records each batch.
func _queue(path: String, batches: Array) -> SignalsQueue:
	var queue := SignalsQueue.new(path, KEPT)
	queue.send = func(batch: Array[Dictionary]) -> bool:
		batches.append(batch.size())
		return true
	return queue


func check_report_rules_match_the_portal():
	var good: Dictionary = {
		"wave": 14, "floor": 2, "outcome": "died", "daily": false, "goo": 12.5,
		"player": {"thick_hide": 2}, "lab": {}, "sets": ["blight", "core"],
	}
	var big: Dictionary = {}
	for i in range(150):
		big["key_%d" % i] = "a".repeat(90)
	return Expect.all([
		Expect.empty(ReportRules.problems(good), "a run report is accepted"),
		Expect.falsy(ReportRules.problems({"killer": "Gary the Blob"}).is_empty(), "free text with spaces is refused"),
		Expect.falsy(ReportRules.problems({"player": {"arm": {"stacks": 2}}}).is_empty(), "a map inside a map is refused"),
		Expect.falsy(ReportRules.problems({"sets": [["a"]]}).is_empty(), "a list inside a list is refused"),
		Expect.falsy(ReportRules.problems({"Bad Key": 1}).is_empty(), "a key that is not snake_case is refused"),
		Expect.falsy(ReportRules.problems({"x": INF}).is_empty(), "an infinite number is refused"),
		Expect.falsy(ReportRules.problems(big).is_empty(), "a report over 8 KB is refused"),
	])


func check_queue_sends_batches_of_25_in_order():
	var batches: Array = []
	var queue: SignalsQueue = _queue(Expect.scratch_path("batches.json"), batches)
	for i in range(30):
		queue.add(_event("session_heartbeat", i))
	queue.flush()
	var first: String = str(queue.sending[0]["event_id"])
	queue.flush()
	var waits_for_answer: bool = batches.size() == 1
	queue.answered(202)
	queue.answered(202)
	return Expect.all([
		Expect.equal(first, "%032d" % 0, "the oldest event goes first"),
		Expect.truthy(waits_for_answer, "a second batch waits for the first answer"),
		Expect.equal(batches, [25, 5], "30 events go as 25 then 5"),
		Expect.empty(queue.events, "delivered events leave the queue"),
	])


func check_queue_backs_off_and_drops_refused_batches():
	var batches: Array = []
	var queue: SignalsQueue = _queue(Expect.scratch_path("backoff.json"), batches)
	queue.add(_event("run_ended", 1))
	queue.flush()
	queue.answered(0)
	var first_wait: float = queue.retry_wait
	queue.flush()
	var held: bool = batches.size() == 1
	queue.tick(first_wait)
	queue.flush()
	queue.answered(503)
	var second_wait: float = queue.retry_wait
	queue.tick(second_wait)
	queue.flush()
	queue.answered(429)
	var kept_after_429: int = queue.events.size()
	queue.tick(queue.retry_wait)
	queue.flush()
	queue.answered(422)
	return Expect.all([
		Expect.equal(first_wait, SignalsQueue.RETRY_FIRST, "the first failure waits RETRY_FIRST"),
		Expect.truthy(held, "nothing is sent while waiting"),
		Expect.equal(second_wait, SignalsQueue.RETRY_FIRST * 2.0, "each failure doubles the wait"),
		Expect.equal(kept_after_429, 1, "rate limiting keeps the batch"),
		Expect.empty(queue.events, "a 4xx refusal drops the batch"),
		Expect.equal(queue.retry_wait, 0.0, "a refusal resets the wait"),
	])


func check_queue_keeps_reports_across_a_quit():
	var batches: Array = []
	var path: String = Expect.scratch_path("kept.json")
	var queue: SignalsQueue = _queue(path, batches)
	queue.add(_event("session_heartbeat", 1))
	queue.add(_event("run_ended", 2))
	queue.add(_event("milestone", 3))
	var next := SignalsQueue.new(path, KEPT)
	next.add(_event("session_started", 4))
	next.load_kept()
	var restored: Dictionary = next.events[0]
	var names: Array = next.events.map(func(event: Dictionary) -> String: return str(event["event"]))
	next.clear()
	return Expect.all([
		Expect.equal(names, ["run_ended", "milestone", "session_started"], "kept events come back first, heartbeats do not"),
		Expect.truthy(restored["active_seconds"] is int, "seconds come back as an int"),
		Expect.truthy(restored["data"]["player"]["claw"] is int, "nested counts come back as ints"),
		Expect.falsy(FileAccess.file_exists(path), "clearing removes the file"),
	])


## Older builds saved a permanent id. The client must erase it (and the backup
## copy), keep the sent milestones, and send only a fresh id per launch.
func check_no_permanent_id_is_kept_or_sent():
	var ids: String = Expect.scratch_path("ids.json")
	var unsent: String = Expect.scratch_path("ids_queue.json")
	var config: String = Expect.scratch_path("ids_config.json")
	var old_id: String = "ab".repeat(16)
	AtomicFile.write(config, JsonIo.bytes({"schema_version": 1, "endpoint": "https://example.test/events", "game": "demo_game", "write_key": "k-1"}))
	var old_ids: PackedByteArray = JsonIo.bytes({"schema_version": 1, "installation_id": old_id, "milestones": ["first_win"]})
	AtomicFile.write(ids, old_ids)
	AtomicFile.write(ids, old_ids)
	var old_event: Dictionary = _event("run_ended", 1)
	old_event["installation_id"] = old_id
	AtomicFile.write(unsent, JsonIo.bytes({"schema_version": 1, "events": [old_event]}))
	var sessions: Array[String] = []
	var names: Array[String] = []
	var leaks: int = 0
	var off_erased: bool = false
	for launch in range(3):
		var client := SignalsClient.new()
		client.ids_path = ids
		client.queue_path = unsent
		client.endpoint_override = "http://127.0.0.1:1/events"
		client.queued.connect(func(event: Dictionary) -> void: names.append(str(event.get("value", event["event"]))))
		# The first launch has stats switched off: the old id must go anyway.
		client.start(config, true, false, false)
		if launch == 0:
			off_erased = not FileAccess.get_file_as_string(ids).contains(old_id) and not FileAccess.file_exists(ids + AtomicFile.BAK)
		else:
			client.set_enabled(true)
			client.milestone_once("first_win")
			client.milestone_once("second_win")
			sessions.append(client._session_id)
			for event: Dictionary in client._queue.events:
				leaks += 1 if event.has("installation_id") else 0
		client.free()
	AtomicFile.remove_all(unsent)
	return Expect.all([
		Expect.truthy(off_erased, "the old id is erased from the file and its backup, even with stats off"),
		Expect.equal(leaks, 0, "no event carries a permanent id, restored ones included"),
		Expect.truthy(sessions.size() == 2 and sessions[0] != sessions[1], "each launch has its own id"),
		Expect.falsy(names.has("first_win"), "a milestone sent by an older build is not sent again"),
		Expect.equal(names.count("second_win"), 1, "a new milestone is sent once across launches"),
	])


func check_whole_numbers_keeps_fractions_and_text():
	var back: Variant = JsonIo.whole_numbers(JsonIo.parse('{"a": 3, "b": 2.5, "c": ["x", 4], "d": {"e": 1e3}}'))
	return Expect.all([
		Expect.truthy(back["a"] is int and back["c"][1] is int and back["d"]["e"] is int, "whole numbers become ints at every depth"),
		Expect.equal(back["b"], 2.5, "fractions stay floats"),
		Expect.equal(back["c"][0], "x", "text is untouched"),
	])


func check_config_and_launch_gating():
	var good: String = Expect.scratch_path("analytics_good.json")
	var bad: String = Expect.scratch_path("analytics_bad.json")
	AtomicFile.write(good, JsonIo.bytes({"schema_version": 1, "endpoint": "https://example.test/events", "game": "demo_game", "write_key": "k-1"}))
	AtomicFile.write(bad, JsonIo.bytes({"schema_version": 1, "endpoint": "http://example.test/events", "game": "demo game", "write_key": "k-1"}))
	var good_errors: Array[String] = []
	var bad_errors: Array[String] = []
	var config: Dictionary = SignalsConfig.read(good, good_errors)
	var refused: Dictionary = SignalsConfig.read(bad, bad_errors)
	return Expect.all([
		Expect.equal(config.get("game"), "demo_game", "a good config loads"),
		Expect.empty(good_errors, "a good config has no errors"),
		Expect.truthy(refused.is_empty() and bad_errors.size() == 2, "plain http and a spaced slug are both reported"),
		Expect.falsy(SignalsConfig.allowed([]), "headless launches never report"),
		Expect.equal(SignalsConfig.web_source("html-classic.itch.zone"), "itch", "itch's CDN is itch"),
		Expect.equal(SignalsConfig.web_source("webhatchery.au"), "webhatchery", "the site is webhatchery"),
		Expect.equal(SignalsConfig.web_source("127.0.0.1"), "preview", "anything else is preview"),
	])

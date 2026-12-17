extends RefCounted
## The achievement catalog: checking entries, earning in catalog order,
## reading saved lists, secrets and the not-yet-shown queue.
const Achievements = preload("res://addons/hatchery/core/achievements.gd")
const Expect = preload("res://addons/hatchery/testing/expect.gd")

const ENTRIES: Array = [
	{"id": "first", "name": "First steps", "goal": 1},
	{"id": "tenth", "name": "Ten down", "goal": 10},
	{"id": "secret", "name": "Who knew", "hidden": true, "goal": 99},
]


func check_entries_are_checked_and_kept_in_order():
	var errors: Array[String] = []
	var list := Achievements.new()
	var ok: bool = list.load_entries(ENTRIES + [
		{"id": "first", "name": "Again"},
		{"id": "nameless"},
		{"id": "odd", "name": "Odd", "hidden": "yes"},
		"not an entry",
	], errors, "achievements.json")
	var empty_errors: Array[String] = []
	var empty := Achievements.new()
	return Expect.all([
		Expect.truthy(not ok, "problems are reported"),
		Expect.equal(list.ids, ["first", "tenth", "secret"], "good entries kept in order"),
		Expect.equal(errors.size(), 4, "one error per broken entry: " + str(errors)),
		Expect.truthy(errors[0].begins_with("achievements.json[first]: duplicate id"), "the duplicate is named"),
		Expect.truthy(not empty.load_entries([], empty_errors) and empty_errors.size() == 1, "an empty catalog fails"),
		Expect.equal(Achievements.new(ENTRIES).size(), 3, "unchecked construction"),
		Expect.equal(list.entry("missing"), {}, "an unknown entry is empty"),
	])


func check_earning_reports_only_what_is_new():
	var list := Achievements.new(ENTRIES)
	var earned: Array = []
	var first: Array[String] = list.earn(earned, ["secret", "first", "first"])
	var again: Array[String] = list.earn(earned, ["first"])
	var by_goal: Array[String] = list.earn_where(earned, func(entry: Dictionary) -> bool: return int(entry.goal) <= 10)
	return Expect.all([
		Expect.equal(first, ["first", "secret"], "new ones in catalog order, each once"),
		Expect.equal(again, [], "nothing new the second time"),
		Expect.equal(by_goal, ["tenth"], "rules asked per unearned entry"),
		Expect.equal(earned, ["first", "tenth", "secret"], "the game's list is kept in catalog order"),
		Expect.equal(list.count(earned + ["gone"]), 3, "stale ids never count"),
	])


func check_saved_lists_are_read_tolerantly_or_strictly():
	var list := Achievements.new(ENTRIES)
	var strict: Array[String] = list.save_problems(["tenth", "gone", "tenth", 4], "career")
	return Expect.all([
		Expect.equal(list.clean(["tenth", "gone", "first", "tenth"]), ["first", "tenth"], "tolerant: known, once, ordered"),
		Expect.equal(list.clean("junk"), [], "tolerant: not a list is empty"),
		Expect.equal(strict.size(), 3, "strict: unknown, twice, not text: " + str(strict)),
		Expect.truthy(strict[0].begins_with("career: unknown achievement gone"), "strict lines carry the context"),
		Expect.equal(list.save_problems({}), ["achievements must be a list"], "strict: not a list"),
		Expect.empty(list.save_problems(["first", "secret"]), "a good list passes"),
	])


func check_secrets_and_unseen_unlocks():
	var list := Achievements.new(ENTRIES)
	var earned: Array = ["first", "secret"]
	var seen: Array = []
	var next: String = list.next_unseen(earned, seen)
	var marked: bool = list.mark_seen(earned, seen, next)
	return Expect.all([
		Expect.truthy(list.is_secret("secret", []) and not list.is_secret("secret", earned), "secret until earned"),
		Expect.truthy(not list.is_secret("tenth", []), "plain entries are never secret"),
		Expect.equal(next, "first", "first unseen in catalog order"),
		Expect.truthy(marked and not list.mark_seen(earned, seen, "first"), "shown once"),
		Expect.truthy(not list.mark_seen(earned, seen, "tenth"), "an unearned entry cannot be shown"),
		Expect.equal(list.next_unseen(earned, seen), "secret", "then the next"),
	])

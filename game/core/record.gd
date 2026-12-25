class_name Record
extends RefCounted
## The record of a career: what happened, day by day, kept for good (1.28.0).
## Deaths and saves, codes and operations, the families told, the nights
## out and the nights short, every page found. The diary is written from it,
## the ward's nickname for the doctor is read from it, and the story reads it
## to remember.
##
## Most of a day's record is written in one go when the day is over
## (Record.close_day, from the diary): what the career's counters, the wall,
## the flags and the rank did since the morning, and what the evening was.
## The few things nothing else counts are noted as they happen (Record.note):
## a code's name and how it ended, an operation's name.
##
## An entry is a small dictionary: "d" the day, "k" the kind, and a few short
## fields (strings of at most MAX_TEXT letters, whole numbers). The record is
## part of the morning snapshot, so a day played over starts it again.

## The most entries a career keeps (the oldest go first). A day writes about
## ten, so this is a year and more.
const KEEP := 4000
const MAX_TEXT := 60
const MAX_FIELDS := 14
## Field names an entry may carry.
const FIELDS := ["n", "w", "x", "v", "s", "r", "t", "c", "b", "a", "p", "h", "m", "g", "q"]
## Counters a day's summary reads from the morning snapshot: summary field ->
## counter.
const DAY_COUNTS := {"s": "casualty_seen", "r": "casualty_right", "t": "casualty_tests", "c": "codes_saved",
	"q": "codes_run", "x": "deaths", "m": "spills", "g": "falls"}
## Flags the game keeps for itself (days played, badges, operations, the
## Chief's rounds): a day's record keeps only the story's answers.
const SKIP_FLAGS := ["played_", "ever_", "badge_", "ward_day", "op_", "cb_", "chief_", "rounds_", "trained",
	"event_", "jump", "report", "walkin", "crisis_", "board_", "moment_", "drill", "casualty_", "seen_", "day1_done", "env_p_", "walk_"]


## Notes something as it happens, on the career's current day.
static func note(profile: PlayerProfile, kind: String, fields: Dictionary = {}, day: int = -1) -> void:
	var entry := {"d": profile.day if day < 0 else day, "k": kind}
	for key: String in fields:
		if key in FIELDS:
			entry[key] = _clean_value(fields[key])
	profile.record.append(entry)
	while profile.record.size() > KEEP:
		profile.record.pop_front()


## Everything noted for a day, oldest first.
static func of_day(profile: PlayerProfile, day: int, kind: String = "") -> Array:
	return profile.record.filter(func(entry: Dictionary) -> bool:
		return int(entry.get("d", 0)) == day and (kind.is_empty() or str(entry.get("k", "")) == kind))


## Entries of a kind from a day to a day (both included).
static func between(profile: PlayerProfile, kind: String, from_day: int, to_day: int) -> Array:
	return profile.record.filter(func(entry: Dictionary) -> bool:
		var day := int(entry.get("d", 0))
		return str(entry.get("k", "")) == kind and day >= from_day and day <= to_day)


## The day summaries ("day" entries) of the last few days up to a day.
static func days_before(profile: PlayerProfile, day: int, count: int) -> Array:
	return between(profile, "day", day - count + 1, day)


## The most recent entry of a kind, or {}.
static func last(profile: PlayerProfile, kind: String) -> Dictionary:
	for index in range(profile.record.size() - 1, -1, -1):
		var entry: Dictionary = profile.record[index]
		if str(entry.get("k", "")) == kind:
			return entry
	return {}


## Whether a day has been closed (its summary written).
static func closed(profile: PlayerProfile, day: int) -> bool:
	return not of_day(profile, day, "day").is_empty()


## Closes a finished day: what happened since the morning (counters, the
## wall, flags, rank) and the evening, as a "day" summary plus a "death" for
## each name that went on the wall, a "rank" on a promotion and a "flag" for
## each story answer given. A day closed before (the same night again) is
## closed afresh. `evening`: {"did": [...], "chai": who, "party": id,
## "bed": minutes, "ate": bool, "call": "told" | "deflected" | ""}.
static func close_day(profile: PlayerProfile, day: int, evening: Dictionary = {}) -> Dictionary:
	_forget_close(profile, day)
	var morning: Dictionary = profile.morning if int(profile.morning.get("day", -1)) == day else {}
	var before: Dictionary = morning.get("counters", {}) if typeof(morning.get("counters")) == TYPE_DICTIONARY else {}
	var summary := {}
	for field: String in DAY_COUNTS:
		var counter: String = DAY_COUNTS[field]
		summary[field] = maxi(0, profile.count(counter) - int(before.get(counter, profile.count(counter) if morning.is_empty() else 0)))
	summary["b"] = int(evening.get("bed", -1))
	summary["a"] = 1 if bool(evening.get("ate", true)) else 0
	summary["p"] = str(evening.get("party", ""))
	summary["n"] = str(evening.get("chai", ""))
	summary["w"] = ",".join(PackedStringArray(evening.get("did", [])))
	summary["h"] = int(round(float(evening.get("hours", -1.0)) * 10.0))
	summary["v"] = profile.count(Life.GRIEF)
	note(profile, "day", summary, day)
	if not str(evening.get("call", "")).is_empty():
		note(profile, "call", {"x": str(evening["call"])}, day)
	# The names that went on the wall today.
	var known := {}
	if typeof(morning.get("wall")) == TYPE_ARRAY:
		for entry: Variant in morning["wall"]:
			if typeof(entry) == TYPE_DICTIONARY:
				known["%s|%d" % [str(entry.get("full", "")), int(entry.get("day", 0))]] = true
	for entry: Dictionary in profile.wall:
		if int(entry.get("day", 0)) != day or known.has("%s|%d" % [str(entry.get("full", "")), day]):
			continue
		note(profile, "death", {"n": str(entry.get("full", "")), "w": str(entry.get("what", "")),
			"x": str(entry.get("fault", "")), "a": int(entry.get("age", 0))}, day)
	if not morning.is_empty() and profile.rank_held > int(morning.get("rank", profile.rank_held)):
		note(profile, "rank", {"v": profile.rank_held}, day)
	if typeof(morning.get("flags")) == TYPE_DICTIONARY:
		var had: Dictionary = morning["flags"]
		for flag: String in profile.flags:
			if not had.has(flag) and story_flag(flag):
				note(profile, "flag", {"w": flag}, day)
	return summary


## True for a flag that records an answer in the story (not one the game
## keeps for itself).
static func story_flag(flag: String) -> bool:
	for prefix: String in SKIP_FLAGS:
		if flag.begins_with(prefix):
			return false
	return true


## Takes out what closing a day wrote, so closing it again doesn't count it
## twice. Things noted as they happened stay.
static func _forget_close(profile: PlayerProfile, day: int) -> void:
	profile.record = profile.record.filter(func(entry: Dictionary) -> bool:
		return int(entry.get("d", 0)) != day or str(entry.get("k", "")) not in ["day", "call", "death", "rank", "flag"])


## A saved record read safely: only small entries of the known shape.
static func clean(raw: Variant) -> Array:
	var kept := []
	if typeof(raw) != TYPE_ARRAY:
		return kept
	for item: Variant in raw:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var source: Dictionary = item
		if typeof(source.get("d")) not in [TYPE_INT, TYPE_FLOAT] or typeof(source.get("k")) != TYPE_STRING:
			continue
		var kind := str(source["k"])
		if kind.is_empty() or kind.length() > 16:
			continue
		var entry := {"d": clampi(int(source["d"]), 0, 100000), "k": kind}
		for key: Variant in source:
			if typeof(key) == TYPE_STRING and key in FIELDS and entry.size() < MAX_FIELDS + 2:
				var value: Variant = source[key]
				if typeof(value) in [TYPE_INT, TYPE_FLOAT, TYPE_STRING]:
					entry[key] = _clean_value(value)
		kept.append(entry)
	return kept.slice(maxi(0, kept.size() - KEEP))


static func _clean_value(value: Variant) -> Variant:
	match typeof(value):
		TYPE_INT, TYPE_FLOAT:
			return clampi(int(value), -1000000, 1000000)
		TYPE_BOOL:
			return 1 if value else 0
	var text := str(value)
	return text.substr(0, MAX_TEXT)

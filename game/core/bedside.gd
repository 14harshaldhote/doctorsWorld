class_name Bedside
extends RefCounted
## The Chief's walk-in operations, before and after (1.33.0,
## story/bedside.json):
##   consent     before theatre the lead asks for consent, and the doctor
##               gives the real risks or keeps it simple (flags
##               consent_<id>_honest / consent_<id>_short)
##   the lump    a sample that went to the lab (the "surprise" complication,
##               Procedures) is mentioned once the operation is over
##   the round   the morning after, Dr. Iyer and the doctor at bed four: how
##               the patient is depends on the operation and on what they
##               were told. A lump the lab calls bad (one in four, by the
##               career) or a rough operation lands far softer on a patient
##               who heard the risks.
## Each walk-in comes once a career, so every line here is said once.
##
## Dr. Iyer's rounds also carry a small mystery: a paper crane on the
## anaesthetic machine after each operation. Nobody says who folds it.

const BOOK := "bedside"
const ROUND := "bedside_round"
const KIND := "bedside"
## Rounds done this career, for the day's page.
const COUNT := "bedside_rounds"


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


## True on this walk-in's own day (their operation day).
static func _walkin_today(profile: PlayerProfile, id: String) -> bool:
	return ChiefDays.is_chief_day(profile.day) and ChiefDays.walkin_for(profile, profile.day) == id


## The walk-in operated on yesterday, or "".
static func yesterday(profile: PlayerProfile, day: int) -> String:
	var id := ChiefDays.walkin_for(profile, day - 1)
	if id.is_empty() or not profile.has_flag("op_%s_done" % id):
		return ""
	return id


## True when the doctor gave this patient the real risks.
static func honest(profile: PlayerProfile, id: String) -> bool:
	return profile.has_flag("consent_%s_honest" % id)


## True when the lab calls this patient's lump bad: one in four, the same
## all career.
static func lump_bad(profile: PlayerProfile, id: String) -> bool:
	return absi(("%s|lump|%s" % [profile.name, id]).hash()) % 4 == 0


## What the morning after is about: "lump_bad", "lump_clear", "failed" or
## "fine".
static func outcome(profile: PlayerProfile, id: String) -> String:
	if profile.has_flag("op_%s_surprise" % id):
		return "lump_bad" if lump_bad(profile, id) else "lump_clear"
	if profile.has_flag("op_%s_failed" % id):
		return "failed"
	return "fine"


# --- Before theatre and after ------------------------------------------------

## A talk with what this file adds: consent at the end of a walk-in's
## "ready" talk, and the lump after the operation.
static func wrap(profile: PlayerProfile, key: String, steps: Array) -> Array:
	if not key.begins_with("cb_"):
		return steps
	if key.ends_with("_ready"):
		var id := key.trim_prefix("cb_").trim_suffix("_ready")
		if _walkin_today(profile, id):
			return steps + consent_steps(profile, id)
	elif key.ends_with("_after_op"):
		var id := key.trim_prefix("cb_").trim_suffix("_after_op")
		if _walkin_today(profile, id) and profile.has_flag("op_%s_surprise" % id):
			var made := steps.duplicate(true)
			made.insert(mini(1, made.size()), {"one_of": _variants(data()["after_surprise"])})
			return made
	return steps


## The lead asks, the doctor answers, the patient replies, the lead says
## what they think of it.
static func consent_steps(_profile: PlayerProfile, id: String) -> Array:
	var book: Dictionary = data()["consent"]
	var lines: Dictionary = (book["patients"] as Dictionary).get(id, {})
	if lines.is_empty():
		return []
	var lead := str((ChiefDays.CASEBOOK[id]["team"] as Array)[0])
	var asks: Array = (book["ask"] as Dictionary).get(lead, book["ask"]["iyer"])
	var steps: Array = []
	if asks.size() > 1:
		steps.append({"one_of": _variants(asks), "else": [book["ask_again"]]})
	else:
		steps.append(asks[0])
		steps.append({"quiet": [book["ask_again"]]})
	var options := []
	for way: String in ["honest", "short"]:
		var reactions: Array = (book[way] as Dictionary).get(lead, book[way]["iyer"])
		var then: Array = [lines["reply_" + way]]
		then.append(reactions[0] if reactions.size() == 1 else {"one_of": _variants(reactions)})
		options.append({"tone": "The real risks" if way == "honest" else "Keep it simple", "text": str(lines[way]),
			"flag": "consent_%s_%s" % [id, way], "then": then})
	steps.append({"choose": options})
	return steps


## Each line as a one-line variant of a pool.
static func _variants(lines: Array) -> Array:
	var made := []
	for line: Dictionary in lines:
		made.append([line])
	return made


# --- The morning after --------------------------------------------------------

## As the day begins: the round is noted in the record once (for the diary).
static func begin_day(profile: PlayerProfile) -> void:
	var day := profile.day
	var id := yesterday(profile, day)
	if id.is_empty() or not Record.of_day(profile, day, KIND).is_empty():
		return
	var what := outcome(profile, id)
	Record.note(profile, KIND, {"w": "honest" if honest(profile, id) else "short", "x": what,
		"n": str(ChiefDays.CASEBOOK[id]["patient"])})
	profile.set_count(COUNT, profile.count(COUNT) + 1)
	if what == "lump_bad":
		profile.set_flag("lump_bad_" + id)


## Today's round, as a beat, or {}.
static func beat(profile: PlayerProfile, day: int) -> Dictionary:
	var id := yesterday(profile, day)
	if id.is_empty():
		return {}
	var book: Dictionary = data()["round"]
	var entry: Dictionary = ChiefDays.CASEBOOK[id]
	var pages: Array = book["pages"]
	var done := maxi(_rounds_before(profile, day), 0)
	return {"id": "bedside", "row": str(book["row"]).replace("{first}", str(entry["first"])), "go": "bed4",
		"talk": ROUND, "with": id, "at": int(book["at"]), "page": str(pages[done % pages.size()]),
		"put": [[id, str(entry["bed"])], ["iyer", "bed4:foot"]], "put_end": [[id, "off"], ["iyer", "desk:right"]]}


## Rounds before today's (begin_day has already counted today's).
static func _rounds_before(profile: PlayerProfile, day: int) -> int:
	return profile.count(COUNT) - (0 if Record.of_day(profile, day, KIND).is_empty() else 1)


static func is_talk(key: String) -> bool:
	return key == ROUND


## The round's lines, for yesterday's walk-in.
static func steps(profile: PlayerProfile) -> Array:
	var id := yesterday(profile, profile.day)
	var book: Dictionary = data()["round"]
	var lines: Dictionary = (book["patients"] as Dictionary).get(id, {})
	if lines.is_empty():
		return []
	var steps: Array = [{"one_of": _variants(book["open"]), "else": [book["open_again"]]}]
	var crane := _crane(profile, id)
	if not crane.is_empty():
		steps.append(crane)
	var what := outcome(profile, id)
	var told := honest(profile, id)
	if what == "fine":
		steps.append(lines["fine"])
		steps.append({"trust": {id: 1}})
		return steps
	steps.append(lines["calm" if told else "upset"])
	var pool := str({"lump_bad": "lab_bad", "lump_clear": "lab_clear"}.get(what, "healed"))
	steps.append({"one_of": _variants(book[pool])})
	var public := 1 if told else -2
	if what == "lump_bad" and not told:
		public -= 1
	steps.append({"standing": {"public": public}, "trust": {id: 2 if told else -3}})
	return steps


## The crane on the anaesthetic machine: the next of its lines not heard
## yet. After the minor theatre (no machine there) Dr. Iyer notes there was
## none, once she has mentioned the first.
static func _crane(profile: PlayerProfile, id: String) -> Dictionary:
	var book: Dictionary = data()["round"]
	var lines: Array = book["crane"]
	var first: Dictionary = lines[0]
	var anaesthetist := str((ChiefDays.CASEBOOK[id]["team"] as Array)[2])
	if anaesthetist.is_empty():
		var minor: Dictionary = book["crane_minor"]
		if profile.said_before(str(first["say"]), str(first["text"])) \
				and not profile.said_before(str(minor["say"]), str(minor["text"])):
			return minor
		return {}
	for line: Dictionary in lines:
		if not profile.said_before(str(line["say"]), str(line["text"])):
			return line
	return {}


## The diary's line for a round today, or "".
static func diary_line(profile: PlayerProfile, day: int) -> String:
	for entry: Dictionary in Record.of_day(profile, day, KIND):
		var what := str(entry.get("x", "fine"))
		var pool := "bedside_fine"
		if what == "lump_bad":
			pool = "bedside_lump_bad"
		elif what != "fine":
			pool = "bedside_" + str(entry.get("w", "short"))
		return Diary.pick(profile, pool, {"patient": str(entry.get("n", ""))})
	return ""

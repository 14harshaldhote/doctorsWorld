class_name Review
extends RefCounted
## The monthly mortality meeting (1.29.0, story/review.json "review"). Once
## a month Dr. Iyer walks over, and the month's worst death goes up on the
## seminar room's screen: the doctor's own call first, then a patient who
## waited, a wrong lab result, a team mistake, and a death nobody could have
## stopped last. The doctor owns it, defends it, or blames the system, and
## what Iyer says back depends on whose fault it really was: owning a death
## that was nobody's is vanity, defending one that was yours is noticed.

const BOOK := "review"
## The conversation's key (the ward plays Review.steps for it).
const TALK := "mm_review"
## The day of the last meeting.
const LAST := "review_day"
## The answers, as flags while the meeting runs.
const ANSWERS := ["own", "defend", "system"]


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func rule(key: String, fallback: Variant = 0) -> Variant:
	return (data().get("rules", {}) as Dictionary).get(key, fallback)


static func lines() -> Dictionary:
	return data().get("review", {})


static func is_talk(key: String) -> bool:
	return key == TALK


## The day this month's meeting is due (the latest one on or before today).
static func due_day(day: int) -> int:
	var first := int(rule("first", 31))
	if day < first:
		return -1
	var every := int(rule("every", 30))
	return first + (day - first) / every * every


## True when the meeting is due today: within a few days of its day, not
## held yet, and a death this month to talk about.
static func due(profile: PlayerProfile) -> bool:
	var on := due_day(profile.day)
	if on < 0 or profile.day - on > int(rule("window", 3)) or profile.count(LAST) >= on:
		return false
	return not worst(profile).is_empty()


## The month's worst death from the wall: {"full", "age", "what", "fault", "day"}.
static func worst(profile: PlayerProfile) -> Dictionary:
	var on := due_day(profile.day)
	var since := on - int(rule("every", 30))
	var faults: Array = lines().get("faults", Fates.FAULTS)
	var found := {}
	for entry: Dictionary in profile.wall:
		var day := int(entry.get("day", 0))
		if day <= since or day > profile.day:
			continue
		if found.is_empty():
			found = entry
			continue
		var rank := faults.find(str(entry.get("fault", "nobody")))
		var best := faults.find(str(found.get("fault", "nobody")))
		if rank < best or (rank == best and day > int(found.get("day", 0))):
			found = entry
	return found


## The meeting for this career, today: the card with the case, Iyer's
## opening, the question, and what she says back.
static func steps(profile: PlayerProfile) -> Array:
	var case := worst(profile)
	if case.is_empty():
		return []
	var said: Dictionary = lines()
	var fault := str(case.get("fault", "nobody"))
	if fault not in Fates.FAULTS:
		fault = "nobody"
	var real := fault != "nobody"
	var card: Dictionary = said.get("card", {})
	var text := str(card.get("text", "")).format({"full": str(case.get("full", "")), "age": int(case.get("age", 0)),
		"what": str(case.get("what", "")), "day": int(case.get("day", 0))})
	var found: Array = [{"do": "card", "title": str(card.get("title", "")), "text": text, "time": 3.2}]
	found.append(_pool(said.get("openers", []), said.get("opener_else", {})))
	found.append(_pool((said.get("framing", {}) as Dictionary).get(fault, []), said.get("framing_else", {})))
	var options := []
	var answers: Dictionary = said.get("answers", {})
	for answer: String in ANSWERS:
		var kind := _kind(answer, fault)
		var option: Dictionary = (answers.get(answer, {}) as Dictionary).duplicate()
		option["flag"] = "mm_" + answer
		var trust := int((said.get("trust", {}) as Dictionary).get(kind, 0))
		if trust != 0:
			option["trust"] = {"iyer": trust}
		var responses: Dictionary = said.get("responses", {})
		var fallback: Variant = responses.get(kind + "_else", responses.get("system_else", {}))
		option["then"] = [_pool(responses.get(kind, []), fallback)]
		options.append(option)
	found.append({"choose": options})
	found.append(_pool(said.get("closing", []), said.get("closing_else", {})))
	return found


## Which of Iyer's answers: "own_real", "defend_nobody", "system_wait"...
static func _kind(answer: String, fault: String) -> String:
	match answer:
		"own":
			return "own_nobody" if fault == "nobody" else "own_real"
		"defend":
			return "defend_nobody" if fault == "nobody" else "defend_real"
	return "system_wait" if fault == "wait" else "system_other"


## One of these lines, the first this career hasn't heard, else the short one.
static func _pool(options: Array, fallback: Variant) -> Dictionary:
	var made := {"one_of": options.map(func(line: Dictionary) -> Array: return [line])}
	if fallback is Dictionary and not (fallback as Dictionary).is_empty():
		made["else"] = [fallback]
	return made


## The meeting is over: noted in the record with the answer, and the answer
## flags cleared for next month.
static func done(profile: PlayerProfile) -> void:
	var case := worst(profile)
	var answer := ""
	for each: String in ANSWERS:
		if profile.has_flag("mm_" + each):
			answer = each
			profile.set_flag("mm_" + each, false)
	profile.set_count(LAST, profile.day)
	Record.note(profile, "review", {"n": str(case.get("full", "")), "x": str(case.get("fault", "")), "w": answer})


## Every spoken line, for the checks: [{say, text}].
static func every_line() -> Array:
	var found := []
	_collect(lines(), found)
	return found


static func _collect(value: Variant, found: Array) -> void:
	if value is Dictionary:
		if (value as Dictionary).has("say") and (value as Dictionary).has("text"):
			found.append(value)
			return
		for key: Variant in value:
			_collect(value[key], found)
	elif value is Array:
		for item: Variant in value:
			_collect(item, found)

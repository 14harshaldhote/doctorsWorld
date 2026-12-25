class_name Corridor
extends RefCounted
## Corridor talk (1.29.0, story/corridor.json): the doctor walks past a
## colleague on the ward or in casualty and they say one short line about
## the doctor's day, read from the record. Two codes before lunch, no
## dinner last night, the party, the chai yesterday with them, a name on the
## wall. A colleague whose ask the doctor turned down a few days ago is short
## with them; one they helped says thanks. And a few days after the doctor
## answered something in the story, whoever heard it brings it up (the
## callbacks).
##
## Every line is said once a career, like every story line (the profile's
## said keys), so a reason with nothing left to say goes quiet. Nothing here
## is stored but what's said and the day's count of lines, which is a
## counter (in the morning snapshot, so a day played over talks again).

const BOOK := "corridor"
## Counters: the day of the last line and how many lines that day.
const DAY := "corridor_day"
const COUNT := "corridor_count"


static var _callbacks := {}


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func rule(key: String, fallback: Variant = null) -> Variant:
	return (data().get("rules", {}) as Dictionary).get(key, fallback)


static func lines(reason: String) -> Array:
	return (data().get("talk", {}) as Dictionary).get(reason, [])


static func callbacks() -> Dictionary:
	if _callbacks.is_empty():
		_callbacks = (data().get("callbacks", {}) as Dictionary).duplicate()
		# Whoever saw the doctor's face says so, some days later (Heart).
		_callbacks.merge(Heart.notices())
	return _callbacks


## Everyone with a corridor line, in a fixed order.
static func speakers() -> Array:
	var found: Array = []
	for line: Dictionary in every_line():
		var who := str(line.get("say", ""))
		if not who.is_empty() and who not in found:
			found.append(who)
	found.sort()
	return found


## Lines said today (the most a day has is rule "most").
static func said_today(profile: PlayerProfile) -> int:
	return profile.count(COUNT) if profile.count(DAY) == profile.day else 0


## True while today still has room for a line.
static func room(profile: PlayerProfile) -> bool:
	return profile.day >= int(rule("from_day", 4)) and said_today(profile) < int(rule("most", 2))


## The reasons that hold now, the most pressing first. `night`: on a night
## shift last night's evening didn't happen, so only today counts.
static func reasons(profile: PlayerProfile, night: bool = false) -> Array:
	var found: Array = []
	var day := profile.day
	# Today, as it happens.
	var codes := Record.of_day(profile, day, "code")
	var lost := codes.filter(func(entry: Dictionary) -> bool: return int(entry.get("s", 0)) == 0)
	if not lost.is_empty():
		found.append("code_lost")
	elif not codes.is_empty():
		found.append("code_saved")
	if codes.size() >= 2:
		found.append("codes_two")
	# Yesterday, from its summary and what was noted.
	var summaries := Record.days_before(profile, day - 1, 1)
	var before := Record.days_before(profile, day - 2, 1)
	if summaries.is_empty():
		found.append_array(_answers(profile))
		return found
	var summary: Dictionary = summaries[0]
	var deaths := int(summary.get("x", 0))
	if deaths >= 3:
		found.append("deaths_many")
	elif deaths >= 1:
		found.append("deaths_yesterday")
	for entry: Dictionary in Record.of_day(profile, day - 1, "op"):
		found.append("op_bad" if str(entry.get("w", "")) == "failed" else "op_good" if str(entry.get("w", "")) == "won" else "")
	for entry: Dictionary in Record.of_day(profile, day - 1, "told"):
		var telling := str(entry.get("w", ""))
		if telling == "plain" or telling == "jargon":
			found.append("told_" + telling)
	if not Record.of_day(profile, day - 1, "rank").is_empty():
		found.append("promoted")
	if profile.count(Life.GRIEF) >= int(rule("grief", 35)):
		found.append("grief")
	if int(summary.get("g", 0)) > 0:
		found.append("fell")
	if int(summary.get("m", 0)) > 0:
		found.append("spilled")
	var seen := int(summary.get("s", 0))
	var right := int(summary.get("r", 0))
	if seen >= 4 and float(right) / float(seen) <= 0.5:
		found.append("casualty_rough")
	elif seen >= 5 and float(right) / float(seen) >= 0.8:
		found.append("casualty_sharp")
	if seen >= 3 and float(summary.get("t", 0)) / float(seen) >= 4.0:
		found.append("tests_many")
	found.append_array(_answers(profile))
	var did := str(summary.get("w", "")).split(",", false)
	if not night and not did.is_empty():
		if int(summary.get("a", 1)) == 0:
			var hungry_before := not before.is_empty() and int((before[0] as Dictionary).get("a", 1)) == 0
			found.append("hungry_two" if hungry_before else "no_dinner")
		var hours := float(summary.get("h", -1)) / 10.0
		if hours > 0.0 and hours < float(rule("short_hours", 5.0)):
			found.append("short_sleep")
		if int(summary.get("b", -1)) >= Diary.LATE:
			found.append("late_bed")
		var party := str(summary.get("p", ""))
		if not party.is_empty():
			found.append("party" if "party" in did else "skipped_party")
		var chai := str(summary.get("n", ""))
		if not chai.is_empty():
			found.append("chai_" + chai)
		if "call" in did:
			found.append("called_home")
		elif _days_without_call(profile, day - 1) >= 3:
			found.append("no_call")
		for what: String in ["cricket", "study", "scroll"]:
			if what in did:
				found.append(what)
	return found.filter(func(reason: String) -> bool: return not reason.is_empty())


## A colleague's ask the doctor answered in the last few days (Lives): the
## reason for their line ("refused_priya", "helped_tom"), newest first.
static func _answers(profile: PlayerProfile) -> Array:
	var found: Array = []
	var answers: Dictionary = data().get("answers", {})
	var window := int(rule("window", 5))
	var flags := Record.between(profile, "flag", profile.day - window, profile.day)
	for index in range(flags.size() - 1, -1, -1):
		var reason := str(answers.get(str((flags[index] as Dictionary).get("w", "")), ""))
		if not reason.is_empty() and reason not in found:
			found.append(reason)
	return found


## Evenings in a row up to a day with no call home (only days with an
## evening count).
static func _days_without_call(profile: PlayerProfile, day: int) -> int:
	var count := 0
	for summary: Dictionary in Record.days_before(profile, day, 7):
		var did := str(summary.get("w", "")).split(",", false)
		if did.is_empty():
			continue
		count = 0 if "call" in did else count + 1
	return count


## A callback due today, said by someone here: [line, who] or []. A
## callback is due from its 'after' days to the last of them after the day
## its answer was given.
static func callback(profile: PlayerProfile, near: Array) -> Array:
	var due := callbacks()
	for entry: Dictionary in Record.between(profile, "flag", profile.day - 20, profile.day - 1):
		var flag := str(entry.get("w", ""))
		if not due.has(flag):
			continue
		var callback_entry: Dictionary = due[flag]
		var after: Array = callback_entry.get("after", [1, 3])
		var since := profile.day - int(entry.get("d", 0))
		if since < int(after[0]) or since > int(after[1]):
			continue
		var who := str(callback_entry.get("say", ""))
		var text := str(callback_entry.get("text", ""))
		if who in near and not profile.said_before(who, text) and not _said_today(profile, text):
			return [text, who]
	return []


## The line to say now to the doctor passing the colleagues in `near`
## (cast ids within reach): a callback first, then the most pressing reason
## that one of them still has a line for. [line, who] or [].
static func pick(profile: PlayerProfile, near: Array, night: bool = false) -> Array:
	if near.is_empty() or not room(profile):
		return []
	var due := callback(profile, near)
	if not due.is_empty():
		return due
	for reason: String in reasons(profile, night):
		for line: Dictionary in lines(reason):
			var who := str(line.get("say", ""))
			var text := str(line.get("text", ""))
			if who in near and not profile.said_before(who, text) and not _said_today(profile, text):
				return [text, who]
	return []


## Notes a line as said: once a career, and one more for today.
static func said(profile: PlayerProfile, line: Array) -> void:
	profile.note_said(str(line[1]), str(line[0]))
	if profile.count(DAY) != profile.day:
		profile.set_count(DAY, profile.day)
		profile.set_count(COUNT, 0)
	profile.add_count(COUNT, 1)


static func _said_today(profile: PlayerProfile, text: String) -> bool:
	var key := PlayerProfile.said_key("", text)
	return profile.said.has(key) and int(profile.said[key]) == profile.day


## Every line, for the voices and the checks: [{"say", "text"}].
static func every_line() -> Array:
	var found: Array = []
	for reason: String in data().get("talk", {}):
		found.append_array(lines(reason))
	for flag: String in callbacks():
		var entry: Dictionary = callbacks()[flag]
		found.append({"say": entry.get("say", ""), "text": entry.get("text", "")})
	return found

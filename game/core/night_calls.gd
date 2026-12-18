class_name NightCalls
extends RefCounted
## The 2 AM calls (1.31.0). From Day 14, when the doctor has an intern of
## their own, Zoya on nights rings on some nights, after the doctor has gone
## to bed: a patient going wrong, a fright, a death she doesn't want to know
## about alone. The doctor answers and talks her through it, goes in, or
## lets it ring. Each call comes once a career, in order. What the doctor
## did costs that much sleep, and comes back the next morning as a line.
##
## Two of the calls are the ward at night doing odd things (bed 6's bell,
## the service lift). Each has a real answer; the game never says it.
##
## A call taken is kept in the record ("ncall", w = the call, x = what the
## doctor did).

const BOOK := "night_calls"
const KIND := "ncall"
const WHO := "zoya"
## The first night Zoya can ring, and about how often.
const FROM_DAY := 14
const EVERY := 4
## How many calls have been taken.
const TAKEN := "nc_calls"


static func book() -> Dictionary:
	return StoryBook.chapter(BOOK) as Dictionary


static func calls() -> Array:
	return book().get("calls", [])


static func entry(id: String) -> Dictionary:
	for found: Dictionary in calls():
		if str(found.get("id", "")) == id:
			return found
	return {}


## The call that rings in the night after a day, or {}: from Day 14, about
## one evening in EVERY, each call once, in order. The evening decides whether
## the night is free for it (no party, nobody waiting).
static func tonight(profile: PlayerProfile, day: int) -> Dictionary:
	if day < FROM_DAY or not Life.has_evening(day):
		return {}
	if posmod(day - FROM_DAY, EVERY) != _roll(profile) % EVERY:
		return {}
	var had := profile.count(TAKEN)
	if had >= calls().size():
		return {}
	return calls()[had]


## The conversation of a call.
static func steps(id: String) -> Array:
	return ((book().get("talks", {}) as Dictionary).get(id, []) as Array).duplicate(true)


## The call is over: what the doctor did (from the answer's flag), noted in
## the record. Returns the minutes of sleep it cost.
static func finish(profile: PlayerProfile, id: String, day: int) -> int:
	var minutes: Dictionary = entry(id).get("minutes", {})
	var did := ""
	for suffix: String in minutes:
		if profile.has_flag("nc_%s_%s" % [id, suffix]):
			did = suffix
			break
	profile.add_count(TAKEN, 1)
	Record.note(profile, KIND, {"w": id, "x": did}, day)
	return int(minutes.get(did, 0))


## The morning after a call: how it turned out, or "".
static func morning(profile: PlayerProfile) -> String:
	for noted: Dictionary in Record.of_day(profile, profile.day - 1, KIND):
		var morning_lines: Dictionary = entry(str(noted.get("w", ""))).get("morning", {})
		return str(morning_lines.get(str(noted.get("x", "")), ""))
	return ""


static func _roll(profile: PlayerProfile) -> int:
	return absi(("night_calls|%s" % profile.name).hash())

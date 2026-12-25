class_name Heart
extends RefCounted
## The doctor's own feelings (1.47.0, story/heart.json). At a hard moment
## the doctor stands at a washroom mirror (MirrorMoment) and the player picks
## what their face shows: guilty, numb, angry or relieved. Nothing is right
## or wrong, and nothing is scored. The pick is kept in the record ("feel")
## and as a flag (feel_<moment>_<feeling>), and it comes back:
##
##   on the doctor   grief now, or for numb, three days later, with a line
##                   in the morning (Life)
##   from the ward   whoever saw it says one line some days later, walking
##                   past (Corridor)
##   in the career   what the doctor feels most often (leaning) is noticed
##                   too (Triggered), and the diary writes it down
##
## Which moments: a talk in the story ("talk"), the first family told, the
## first death that was the doctor's own call, the first code lost and won;
## and once the doctor is Chief, a hard day now and then ("late"). One
## mirror a day at most, each once a career.

const BOOK := "heart"
const DAY := "heart_day"
const LATE_NEXT := "heart_late_next"
## Grief that hasn't turned up yet, and the day it does.
const LATER := "heart_later"
const LATER_DAY := "heart_later_day"
const FLAG := "feel_"
const KIND := "feel"


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func rule(key: String, fallback: Variant = 0) -> Variant:
	return (data().get("rules", {}) as Dictionary).get(key, fallback)


static func moments() -> Dictionary:
	return data().get("moments", {})


static func moment(id: String) -> Dictionary:
	return moments().get(id, {})


## The feelings, in the order they're offered.
static func order() -> Array:
	return data().get("order", [])


static func feeling(id: String) -> Dictionary:
	return (data().get("feelings", {}) as Dictionary).get(id, {})


static func seen(profile: PlayerProfile, id: String) -> bool:
	return not picked(profile, id).is_empty()


## What the doctor felt at a moment ("" while it hasn't come).
static func picked(profile: PlayerProfile, id: String) -> String:
	for feel: String in order():
		if profile.has_flag(FLAG + id + "_" + feel):
			return feel
	return ""


## True when a moment can come now: once a career, one mirror a day.
static func can(profile: PlayerProfile, id: String) -> bool:
	var entry := moment(id)
	if entry.is_empty() or seen(profile, id) or profile.count(DAY) == profile.day:
		return false
	return Feelings.holds(profile.flags, str(entry.get("if", "")))


## The moment that follows a conversation, or "".
static func after_talk(profile: PlayerProfile, talk: String) -> String:
	for id: String in moments():
		if str(moment(id).get("talk", "")) == talk and can(profile, id):
			return id
	return ""


## The moment that follows telling a family: a death that was the doctor's
## own call first, then the first family of all.
static func after_family(profile: PlayerProfile, fault: String) -> String:
	if fault == "you" and can(profile, "fault"):
		return "fault"
	if can(profile, "told"):
		return "told"
	return late(profile)


## The moment that follows a code.
static func after_code(profile: PlayerProfile, survived: bool) -> String:
	var id := "code_won" if survived else "code_lost"
	return id if can(profile, id) else ""


## A hard day in the Chief's years: the next of the late moments, in order,
## some days after the last.
static func late(profile: PlayerProfile) -> String:
	if profile.day < int(rule("late_from", 31)) or profile.day < profile.count(LATE_NEXT):
		return ""
	if profile.count(Life.GRIEF) < int(rule("late_grief", 38)) and Triggered.today(profile, "deaths") < int(rule("late_deaths", 2)):
		return ""
	var best := ""
	for id: String in moments():
		var place := int(moment(id).get("late", 0))
		if place > 0 and can(profile, id) and (best.is_empty() or place < int(moment(best)["late"])):
			best = id
	return best


## The doctor feels this. Kept for good; what it does to them starts now.
static func feel(profile: PlayerProfile, id: String, which: String) -> void:
	if moment(id).is_empty() or feeling(which).is_empty() or seen(profile, id):
		return
	profile.set_flag(FLAG + id + "_" + which)
	profile.set_count(DAY, profile.day)
	profile.add_count(FLAG + which, 1)
	Record.note(profile, KIND, {"w": id, "x": which})
	if int(moment(id).get("late", 0)) > 0:
		profile.set_count(LATE_NEXT, profile.day + int(rule("late_gap", 6)))
	var effect: Dictionary = feeling(which).get("effect", {})
	if int(effect.get("grief", 0)) != 0:
		Life.grieve(profile, int(effect["grief"]))
	if int(effect.get("later", 0)) > 0:
		profile.set_count(LATER, int(effect["later"]))
		profile.set_count(LATER_DAY, profile.day + int(effect.get("days", 3)))


## The morning a feeling the doctor didn't have turns up after all: its
## line, or "".
static func morning(profile: PlayerProfile) -> String:
	var due := profile.count(LATER_DAY)
	if due <= 0 or profile.day < due:
		return ""
	profile.set_count(LATER_DAY, 0)
	Life.grieve(profile, profile.count(LATER))
	profile.set_count(LATER, 0)
	return profile.fresh_telling("heart_later", data().get("later_lines", []))


## What the doctor has felt most often, or "" while no feeling leads.
static func leaning(profile: PlayerProfile) -> String:
	var best := ""
	var most := 0
	var tied := false
	for which: String in order():
		var times := profile.count(FLAG + which)
		if times > most:
			best = which
			most = times
			tied = false
		elif times == most:
			tied = true
	return best if most >= 2 and not tied else ""


## What people say about it later, by flag, the way Corridor keeps its
## callbacks: {flag: {"say", "text", "after"}}.
static func notices() -> Dictionary:
	var found := {}
	for id: String in moments():
		var by_feeling: Dictionary = moment(id).get("feel", {})
		for which: String in by_feeling:
			found[FLAG + id + "_" + which] = (by_feeling[which] as Dictionary).get("notice", {})
	return found


## What the diary says about the face the doctor made that day, or "".
static func diary_line(profile: PlayerProfile, day: int) -> String:
	for entry: Dictionary in Record.of_day(profile, day, KIND):
		var pool: Array = (data().get("diary", {}) as Dictionary).get(str(entry.get("x", "")), [])
		if not pool.is_empty():
			return profile.fresh_telling("heart_diary", pool)
	return ""


## Every spoken line, for the voices and the checks: [{"say", "text"}].
static func every_line() -> Array:
	return notices().values().map(func(entry: Dictionary) -> Dictionary:
		return {"say": entry.get("say", ""), "text": entry.get("text", "")})

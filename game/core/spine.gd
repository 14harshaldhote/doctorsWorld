class_name Spine
extends RefCounted
## The career's own part in the big days (1.48.0, story/spine.json). The five
## meetings (Days 8, 13, 18, 23 and 27) and the last evening say the same main
## things to everybody. What goes in between belongs to this doctor alone:
## one thing the chair has noticed about how it has gone, what whoever trusts
## the doctor least sent instead of coming, and who walks in through the door
## without being asked. Or that nobody did.

const BOOK := "spine"
const ENDING := "ending"
## How often somebody has come in for the doctor, and what the chairs have
## already noticed.
const CAME := "spine_came_"
const SAID := "spine_"
## The way round the seminar table, from the door to the window.
const ASIDE := "seminar:side"


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func rule(key: String, fallback: int = 0) -> int:
	return int((data().get("rules", {}) as Dictionary).get(key, fallback))


static func is_talk(key: String) -> bool:
	return key == ENDING or (data().get("talks", {}) as Dictionary).has(key)


## The talk with this career's own part in it. `present`: who is standing on
## the ward already (they don't have to come in at the door).
static func wrap(profile: PlayerProfile, key: String, steps: Array, present: Callable = Callable()) -> Array:
	if steps.is_empty() or not is_talk(key):
		return steps
	var made := steps.duplicate(true)
	if key == ENDING:
		return _into(made, str(data()["ending"]["before"]), last_evening(profile))
	var talk: Dictionary = data()["talks"][key]
	# From the back, so the first place doesn't move the second.
	made = _into(made, str(talk["door_before"]), at_the_door(profile, talk, present))
	return _into(made, str(talk["year_before"]), the_year(profile, key, talk))


## Puts a part in before the step that holds the line starting like this.
static func _into(steps: Array, before: String, part: Array) -> Array:
	var index := place(steps, before)
	if index < 0 or part.is_empty():
		return steps
	return steps.slice(0, index) + part + steps.slice(index)


## Which step a line is in, or -1.
static func place(steps: Array, begins: String) -> int:
	for index in steps.size():
		if _holds_line(steps[index], begins):
			return index
	return -1


static func _holds_line(value: Variant, begins: String) -> bool:
	if value is Dictionary:
		if (value as Dictionary).has("say") and str(value.get("text", "")).begins_with(begins):
			return true
		return (value as Dictionary).values().any(func(part: Variant) -> bool: return _holds_line(part, begins))
	return value is Array and (value as Array).any(func(part: Variant) -> bool: return _holds_line(part, begins))


# --- How it has gone ---------------------------------------------------------------

## What the chair has noticed, and what the doctor did that is in the file.
static func the_year(profile: PlayerProfile, key: String, talk: Dictionary) -> Array:
	var part: Array = []
	var chair := str(talk["chair"])
	for entry: Array in data()["year"][chair]:
		var flag := "%s%s_%s" % [SAID, chair, entry[0]]
		if profile.has_flag(flag) or not noticed(profile, str(entry[0]), _last_meeting(profile.day)):
			continue
		profile.set_flag(flag)
		part.append(entry[1])
		break
	for entry: Dictionary in data()["did"]:
		if str(entry["talk"]) == key and WardStory.holds(profile, str(entry["if"])):
			part.append(entry["line"])
			break
	return part


## Whether something about the career since a day is worth saying.
static func noticed(profile: PlayerProfile, what: String, since: int) -> bool:
	match what:
		"home":
			return Life.days_without_home(profile, profile.day) >= rule("home_days", 5)
		"many", "clean":
			var names := profile.wall.filter(func(entry: Dictionary) -> bool: return int(entry.get("day", 0)) > since).size()
			return names >= rule("many", 3) if what == "many" else names == 0
		"codes":
			var won := 0
			var lost := 0
			for entry: Dictionary in Record.between(profile, "code", since + 1, profile.day):
				if int(entry.get("s", 0)) == 1:
					won += 1
				else:
					lost += 1
			return won >= rule("codes", 3) and won > lost
	return Heart.leaning(profile) == what


## The meeting before this one, or the first day.
static func _last_meeting(day: int) -> int:
	var last := 0
	for one: int in Ward.REVIEWS:
		if one < day and one > last:
			last = one
	return last


# --- The door -----------------------------------------------------------------------

## Who comes in for the doctor, and what the coldest of them sent instead.
static func at_the_door(profile: PlayerProfile, talk: Dictionary, present: Callable = Callable()) -> Array:
	var part: Array = []
	var chair := str(talk["chair"])
	var guest := who_comes(profile, talk["in_the_room"])
	var absent := who_wont(profile, talk["in_the_room"], chair)
	if not absent.is_empty():
		profile.set_flag("%scold_%s_%s" % [SAID, chair, absent])
		part.append(data()["cold"][chair][absent])
	var stage := str(talk["stage"])
	if guest.is_empty():
		return part + (data()["nobody"][stage] as Array)
	var visit := profile.count(CAME + guest)
	profile.add_count(CAME + guest, 1)
	var lines: Array = data()["guests"][guest][visit]
	var at := str(talk["place"])
	if bool(talk.get("ward", false)):
		if present.is_valid() and bool(present.call(guest)):
			return part + (data()["door"][stage] as Array).duplicate() + lines
		return part + (data()["door"][stage] as Array) + [{"do": "arrive", "who": guest, "at": at}] + lines \
				+ [{"do": "leave", "who": guest, "wait": false}]
	return part + [{"do": "put", "who": guest, "at": "seminar:door"}] + (data()["door"][stage] as Array) \
			+ [{"do": "walk", "who": guest, "to": at, "by": [ASIDE]}, {"do": "face", "who": guest, "at": "seminar:head"}] + lines \
			+ [{"do": "walk", "who": guest, "to": "seminar:door", "by": [ASIDE], "off": true, "wait": false}]


## Everybody the doctor has met who could come, warmest first.
static func _known(profile: PlayerProfile, among: Array, in_the_room: Array) -> Array:
	var found := []
	for entry: Dictionary in Team.met(profile):
		if entry["id"] in among and entry["id"] not in in_the_room:
			found.append([int(entry["trust"]), str(entry["id"])])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else str(a[1]) < str(b[1]))
	return found


## The colleague who comes in without being asked, or "": whoever trusts the
## doctor most, but somebody who hasn't come yet before somebody who has.
static func who_comes(profile: PlayerProfile, in_the_room: Array) -> String:
	var best := ""
	for visits in 2:
		for entry: Array in _known(profile, (data()["guests"] as Dictionary).keys(), in_the_room):
			if int(entry[0]) >= rule("warm", 56) and profile.count(CAME + str(entry[1])) == visits:
				best = str(entry[1])
				break
		if not best.is_empty():
			break
	return best


## The one who was asked and wouldn't, or "".
static func who_wont(profile: PlayerProfile, in_the_room: Array, chair: String) -> String:
	var known := _known(profile, (data()["cold"][chair] as Dictionary).keys(), in_the_room)
	known.reverse()
	for entry: Array in known:
		if int(entry[0]) <= rule("cold", 30) and not profile.has_flag("%scold_%s_%s" % [SAID, chair, entry[1]]):
			return str(entry[1])
	return ""


# --- The last evening ----------------------------------------------------------------

## Who left what on the desk, what came up from the gate, and what Dr. Iyer
## has seen all along.
static func last_evening(profile: PlayerProfile) -> Array:
	var ending: Dictionary = data()["ending"]
	var part: Array = []
	var close := closest(profile)
	if not close.is_empty():
		part.append(ending["close"][close])
	for entry: Dictionary in ending["back"]:
		if WardStory.holds(profile, str(entry["if"])):
			part.append(entry["line"])
	var lean := Heart.leaning(profile)
	if (ending["lean"] as Dictionary).has(lean):
		part.append(ending["lean"][lean])
	return part


## The colleague who trusts the doctor most, if anybody does.
static func closest(profile: PlayerProfile) -> String:
	var known := _known(profile, (data()["ending"]["close"] as Dictionary).keys(), [])
	return str(known[0][1]) if not known.is_empty() and int(known[0][0]) >= rule("warm", 56) else ""


## Every spoken line, for the checks: [{who, text}].
static func every_line() -> Array:
	var found := []
	_collect(data(), found)
	return found


static func _collect(value: Variant, found: Array) -> void:
	if value is Dictionary:
		if (value as Dictionary).has("say"):
			found.append({"who": str(value["say"]), "text": str(value["text"])})
			return
		for part: Variant in (value as Dictionary).values():
			_collect(part, found)
	elif value is Array:
		for part: Variant in value:
			_collect(part, found)

class_name Threads
extends RefCounted
## The long stories that run through a career beside the main one (1.39.0):
## an empty bed at three in the morning, a new theatre with crossed pipes, a
## ward that isn't on any map. Each is written from something that really
## happened in a hospital somewhere, with everybody changed.
##
## story/threads.json holds what happens when, story/thread_talks.json what
## is said. A story is a list of parts. A part is played
## - on the ward ("when": "ward"): its beats join the day's own, at most one
##   part a day, or
## - in the evening ("when": "evening"): a row in the canteen's menu. It
##   costs sleep and nobody has to go. What isn't gone to in its days is
##   over, unless the story can wait for the years as Chief ("late").
##
## A part has "days" (first and last day it can start), "if" (flags),
## "after" (the parts it follows, with "gap" days in between) and "note",
## the line the phone keeps about it (Files). "stage" puts people on the
## ward from the morning. People, words and gender are filled in as in the
## after-hours story (AfterHours.resolve).

const BOOK := "threads"
const TALKS := "thread_talks"
## Counter: the day a part was played on.
const PLAYED_ON := "thr_day_"
## Counters: today's part on the ward (its number, from 1), and which day
## that was, so a day carried on later has the same parts.
const PICK := "thr_pick"
const PICK_DAY := "thr_pick_day"
## From this day on a story that never got going can still begin.
const LATE_FROM := 30
## Days between two parts on the ward in the late years.
const LATE_GAP := 2
const LAST_LATE := "thr_last_late"
## Flags: the years as Chief have begun (some people say it differently
## then), and three of the stamps have been seen.
const LATE_FLAG := "thr_late"
const SUNS_FLAG := "suns_3"
const SUNS_NEEDED := 3


static func book() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func all() -> Array:
	return book().get("threads", [])


## Every part of every story, each with "thread" (its story's id) added.
static func parts() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for thread: Dictionary in all():
		for raw: Dictionary in thread.get("parts", []):
			var part := raw.duplicate()
			part["thread"] = thread["id"]
			found.append(part)
	return found


static func is_talk(id: String) -> bool:
	return StoryBook.chapter(TALKS).get(id) is Array


## A talk, ready to play for this career.
static func steps(talk: String, profile: PlayerProfile) -> Array:
	return AfterHours.resolve(StoryBook.conversation(TALKS, talk), AfterHours.side(profile))


static func played(profile: PlayerProfile, part_id: String) -> bool:
	return profile.has_flag(AfterHours.played_flag(part_id))


## True when a part can start on a day.
static func is_open(profile: PlayerProfile, part: Dictionary, day: int) -> bool:
	if played(profile, str(part["id"])):
		return false
	var window: Array = part.get("days", [4, 999])
	var in_time := day >= int(window[0]) and day <= int(window[1])
	if not in_time and not (bool(part.get("late", true)) and day >= LATE_FROM):
		return false
	if not WardStory.holds(profile, str(part.get("if", ""))) or _is_away(part, day):
		return false
	if not part.has("after"):
		return true
	var last := -1
	for id: Variant in part["after"]:
		if played(profile, str(id)):
			last = maxi(last, profile.count(PLAYED_ON + str(id)))
	var gap := int(part.get("gap", 1))
	return last >= 0 and day - last >= (int(part.get("late_gap", gap)) if day >= LATE_FROM else gap)


## True when somebody in a part isn't at Riverside that day ("away":
## Sister Grace has her operation, Tom is a patient himself).
static func _is_away(part: Dictionary, day: int) -> bool:
	for id: String in _names_in(part):
		if away(id, day):
			return true
	return false


## True on the days somebody isn't at work.
static func away(id: String, day: int) -> bool:
	var days: Dictionary = book().get("away", {})
	return days.has(id) and day >= int((days[id] as Array)[0]) and day <= int((days[id] as Array)[1])


## Everybody a part needs, by id.
static func _names_in(part: Dictionary) -> Array[String]:
	var found := people(part.get("beats", []))
	for entry: Variant in [part.get("with", "")] + (part.get("also", []) as Array):
		found.append(str(entry).get_slice(":", 0))
	return found


# --- The ward --------------------------------------------------------------------------

## The part that joins this day on the ward, or {}. The same all day.
static func today(profile: PlayerProfile, day: int) -> Dictionary:
	var every := parts()
	if profile.count(PICK_DAY) == day:
		var index := profile.count(PICK) - 1
		return every[index] if index >= 0 and index < every.size() else {}
	if day in (book().get("ward_free", []) as Array):
		return {}
	if day >= LATE_FROM and day - profile.count(LAST_LATE) < LATE_GAP:
		return {}
	for part in every:
		if str(part["when"]) == "ward" and is_open(profile, part, day):
			return part
	return {}


## Settles which part the day has, as the day begins.
static func settle(profile: PlayerProfile, day: int) -> void:
	note_day(profile, day)
	if profile.count(PICK_DAY) == day:
		return
	var part := today(profile, day)
	var index := 0
	var every := parts()
	for at in every.size():
		if not part.is_empty() and every[at]["id"] == part["id"]:
			index = at + 1
	profile.set_count(PICK, index)
	profile.set_count(PICK_DAY, day)
	if index > 0 and day >= LATE_FROM:
		profile.set_count(LAST_LATE, day)


## What the stories ask about the career itself: how far on it is, and how
## many of the little suns the doctor has seen.
static func note_day(profile: PlayerProfile, day: int) -> void:
	if day >= LATE_FROM:
		profile.set_flag(LATE_FLAG)
	if suns(profile).size() >= SUNS_NEEDED:
		profile.set_flag(SUNS_FLAG)


## Who a part puts on the ward from the morning on: [[who, where]].
static func staged(profile: PlayerProfile, day: int) -> Array:
	var found := []
	for entry: Array in today(profile, day).get("stage", []):
		if WardStory.holds(profile, str(entry[0])):
			found.append([entry[1], entry[2]])
	return found


## The day's beats with today's part put in its place: at the end (the
## board's report stays last), or before or after a beat of the day
## ("place": ["after", "handover"]).
static func with_beats(found: Array[Dictionary], profile: PlayerProfile, day: int) -> Array[Dictionary]:
	var part := today(profile, day)
	if part.is_empty():
		return found
	var at := found.size()
	if at > 0 and str(found[at - 1].get("id", "")) == "report":
		at -= 1
	var place: Array = part.get("place", [])
	if place.size() == 2:
		for index in found.size():
			if str(found[index].get("id", "")) == str(place[1]):
				at = index + int(str(place[0]) == "after")
				break
	var beats: Array = AfterHours.resolve(part.get("beats", []), AfterHours.side(profile))
	for index in beats.size():
		var beat: Dictionary = beats[index]
		beat["id"] = "%s_%d" % [part["id"], index]
		beat["thread"] = part["id"]
		if not beat.has("talk"):
			beat["talk"] = part["id"]
		found.insert(at + index, beat)
	return found


## Everybody a part brings onto the ward (nobody else is built).
static func people(beats: Array) -> Array[String]:
	var found: Array[String] = []
	for beat: Dictionary in beats:
		for key: String in ["put", "put_end", "put_talked"]:
			for spot: Variant in beat.get(key, []):
				if spot is Array and str(spot[0]) not in found:
					found.append(str(spot[0]))
	return found


# --- The evening -------------------------------------------------------------------------

## What the evening's menu offers tonight, for this career, or {}.
static func tonight(profile: PlayerProfile, day: int) -> Dictionary:
	note_day(profile, day)
	if day in (book().get("evening_free", []) as Array):
		return {}
	# Whatever can't wait goes first: the one whose days run out soonest.
	var chosen := {}
	var soonest := LATE_FROM * 1000
	for part in parts():
		if str(part["when"]) != "evening" or not is_open(profile, part, day):
			continue
		var last := int((part["days"] as Array)[1])
		if last < day:
			last += LATE_FROM * 100
		if last < soonest:
			chosen = part
			soonest = last
	if chosen.is_empty():
		return {}
	var found: Dictionary = AfterHours.resolve(chosen, AfterHours.side(profile))
	if not found.has("talk"):
		found["talk"] = chosen["id"]
	# The minister has been: the walls are painted and the lift goes.
	if str(found.get("place", "")) == "stairs" and played(profile, "lift_minister"):
		found["place"] = "lift"
	return found


## A part is over: it never comes again, and the next one can count its days.
static func mark_played(profile: PlayerProfile, part_id: String, day: int) -> void:
	profile.set_flag(AfterHours.played_flag(part_id))
	profile.set_count(PLAYED_ON + part_id, day)


# --- What the phone knows ---------------------------------------------------------------

## The stories this career has met: [{id, title, question, notes: [text],
## state: "open", "closed" or "lost", end}], the newest news first.
static func known(profile: PlayerProfile, day: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for thread: Dictionary in all():
		var notes := []
		var newest := -1
		var left := false
		var closed := false
		for part: Dictionary in thread.get("parts", []):
			if played(profile, str(part["id"])):
				newest = maxi(newest, profile.count(PLAYED_ON + str(part["id"])))
				notes.append(_first(profile, part.get("note", "")))
				closed = closed or bool(part.get("ends", false))
			elif day <= int((part.get("days", [4, 999]) as Array)[1]) or bool(part.get("late", true)):
				left = true
		if newest < 0:
			continue
		var entry := {"id": thread["id"], "title": str(thread["title"]), "question": str(thread["question"]),
			"notes": notes, "newest": newest, "state": "closed" if closed else ("open" if left else "lost"),
			"end": _first(profile, thread.get("end", "")) if closed else ""}
		found.append(AfterHours.resolve(entry, AfterHours.side(profile)))
	found.sort_custom(func(one: Dictionary, other: Dictionary) -> bool:
		if (one["state"] == "open") != (other["state"] == "open"):
			return one["state"] == "open"
		return int(one["newest"]) > int(other["newest"]))
	return found


## A line for the phone: a text, or a list of [flags, text] where the first
## that holds is used.
static func _first(profile: PlayerProfile, line: Variant) -> String:
	if line is Array:
		for option: Array in line:
			if WardStory.holds(profile, str(option[0])):
				return str(option[1])
		return ""
	return str(line)


## The little suns the doctor has seen: what each was stamped on.
static func suns(profile: PlayerProfile) -> Array[String]:
	return _seen(profile, book().get("suns", []))


## What is known about whoever has the stamp.
static func clues(profile: PlayerProfile) -> Array[String]:
	return _seen(profile, book().get("clues", []))


## The people it could be, with what the doctor has seen of each:
## [{id, facts: [text]}].
static func suspects(profile: PlayerProfile) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for person: Dictionary in book().get("people", []):
		if WardStory.holds(profile, str(person.get("if", ""))):
			found.append({"id": person["id"], "facts": _seen(profile, person["facts"])})
	return found


static func _seen(profile: PlayerProfile, lines: Array) -> Array[String]:
	var found: Array[String] = []
	for line: Array in lines:
		if WardStory.holds(profile, str(line[0])):
			found.append(str(line[1]))
	return found


## Every line said in these stories, on both sides: {who, text}.
static func every_line() -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	var seen := {}
	for side: String in PlayerProfile.GENDERS:
		for line: Dictionary in StoryBook.lines_in(AfterHours.resolve(StoryBook.chapter(TALKS), side)):
			var key := "%s|%s" % [line["who"], line["text"]]
			if not seen.has(key):
				seen[key] = true
				lines.append(line)
	return lines

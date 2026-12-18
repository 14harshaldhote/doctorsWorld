class_name Marks
extends RefCounted
## The marks a wrong call leaves (1.30.0): a crisis got wrong costs the days
## after it. A theatre shut after the power cut, a complaint with its own
## file, a corridor fight on the City Times website, the blood bank's notice,
## an insurer's no, an ICU bed lost to dialysis, a family's letter to the
## paper, the inspectors coming back; and a ward shut for a week when the
## money runs out. Each lasts a few days: the morning after says so, the
## diary keeps it, the paper prints it, and once the doctor runs the
## hospital each morning of it costs a little of the standing.
##
## A mark is kept in the counters ("mark_<id>" = the last day it lasts), so
## a day played over leaves the same marks.

const BOOK := "stakes"


static func data() -> Dictionary:
	return (StoryBook.chapter(BOOK) as Dictionary).get("marks", {})


static func mark(id: String) -> Dictionary:
	return data().get(id, {})


## The mark a crisis leaves when it goes wrong ("" for none).
static func for_crisis(crisis: String) -> String:
	return str(((StoryBook.chapter(BOOK) as Dictionary).get("crisis_marks", {}) as Dictionary).get(crisis, ""))


## Leaves a mark from tomorrow for its days.
static func leave(profile: PlayerProfile, id: String, from_day: int = -1) -> void:
	var entry := mark(id)
	if entry.is_empty():
		return
	var start := (profile.day + 1) if from_day < 0 else from_day
	profile.set_count("mark_" + id, start + int(entry.get("days", 1)) - 1)
	profile.set_count("mark_%s_from" % id, start)
	Record.note(profile, "mark", {"w": id})


## A crisis went wrong: its mark, from tomorrow.
static func crisis_wrong(profile: PlayerProfile, crisis: String) -> void:
	var id := for_crisis(crisis)
	if not id.is_empty():
		leave(profile, id)


static func active(profile: PlayerProfile, id: String, day: int) -> bool:
	return profile.count("mark_%s_from" % id, 1000000) <= day and day <= profile.count("mark_" + id, -1)


## The marks on a day, in the order of the book.
static func on(profile: PlayerProfile, day: int) -> Array[String]:
	var found: Array[String] = []
	for id: String in data():
		if active(profile, id, day):
			found.append(id)
	return found


## The marks that start on a day.
static func starting(profile: PlayerProfile, day: int) -> Array[String]:
	var found: Array[String] = []
	for id: String in data():
		if profile.count("mark_%s_from" % id, -1) == day:
			found.append(id)
	return found


## The morning's word on the marks that start today: one line each.
static func morning(profile: PlayerProfile, day: int) -> Array[String]:
	var said: Array[String] = []
	for id: String in starting(profile, day):
		var text := str(mark(id).get("start", ""))
		if not text.is_empty():
			said.append(text)
	return said


## What each mark on a day costs the hospital that morning (a Chief's).
static func cost(profile: PlayerProfile, day: int) -> void:
	if not Standing.started(profile):
		return
	for id: String in on(profile, day):
		var standing: Dictionary = mark(id).get("standing", {})
		if not standing.is_empty():
			Standing.change(profile, standing)


## The diary's line about a mark that started on a day, or "".
static func diary_line(profile: PlayerProfile, day: int) -> String:
	for id: String in starting(profile, day):
		var text := str(mark(id).get("diary", ""))
		if not text.is_empty():
			return text
	return ""


## Every line the marks can write (for the no-repeat and sense checks).
static func every_line() -> Array[String]:
	var found: Array[String] = []
	for id: String in data():
		for key: String in ["start", "diary"]:
			var text := str(mark(id).get(key, ""))
			if not text.is_empty():
				found.append(text)
	return found

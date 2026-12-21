class_name Echoes
extends RefCounted
## Stories grown from the record (1.33.0, story/echoes.json). In a Chief's
## years three short stories play out over a few scenes days apart, each
## started by something the career did:
##   lawsuit  the family notice after a death that was the doctor's call or
##            the waiting (Families) goes to a hearing: settle, fight or
##            meet the family; a fight is lost on a heavy record
##   dev      Dev Malhotra, the boy from the Chief's first week, comes back
##            wanting to be a doctor, and remembers the room he was given
##   junior   Dr. Saxena's first appendix, read against the doctor's own
##            first operation on Day 3
## One story at a time, in order, each from its own first day. A story's
## first day is kept in the counters (echo_<id>), so it stays put once
## begun; the lawsuit's patient is kept in the record ("echo", n).

const BOOK := "echoes"
const PREFIX := "echo_"
const KIND := "echo"
## A record this heavy loses the hearing: deaths that were the doctor's call.
const HEAVY := 4


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func arc(id: String) -> Dictionary:
	return (data().get("arcs", {}) as Dictionary).get(id, {})


static func ids() -> Array:
	return data().get("order", [])


## The day a story began, or 0.
static func started(profile: PlayerProfile, id: String) -> int:
	return profile.count(PREFIX + id)


## The last day of a story's scenes.
static func last_day(profile: PlayerProfile, id: String) -> int:
	var stages: Array = arc(id).get("stages", [])
	return started(profile, id) + int((stages[stages.size() - 1] as Dictionary).get("after", 0))


## True while a story's scenes are still to come (or come today).
static func running(profile: PlayerProfile, day: int) -> bool:
	for id: String in ids():
		if started(profile, id) > 0 and day <= last_day(profile, id):
			return true
	return false


## As a Chief's day begins: the next story starts, if its time has come and
## nothing else is running.
static func begin_day(profile: PlayerProfile) -> void:
	var day := profile.day
	if day <= ChiefDays.ROUNDS_FROM or Endings.career_over(profile) or running(profile, day):
		return
	for id: String in ids():
		if started(profile, id) > 0:
			continue
		if day < int(arc(id).get("from", 0)):
			return
		var patient := _patient(profile, id, day)
		if id == "lawsuit" and patient.is_empty():
			# No notice to answer in this career: the story is skipped.
			continue
		profile.set_count(PREFIX + id, day)
		Record.note(profile, KIND, {"w": id, "n": patient, "x": 0})
		return


## Who a story is about: the lawsuit's patient, from the first notice old
## enough to have grown a file.
static func _patient(profile: PlayerProfile, id: String, day: int) -> String:
	if id != "lawsuit":
		return ""
	var wait := int(arc(id).get("wait", 10))
	for entry: Dictionary in Record.between(profile, Families.KIND, 0, day - wait):
		if str(entry.get("w", "")) == "notice" and not str(entry.get("n", "")).is_empty():
			return str(entry["n"])
	return ""


## The patient a story was begun for ("" for the others).
static func patient(profile: PlayerProfile, id: String) -> String:
	for entry: Dictionary in profile.record:
		if str(entry.get("k", "")) == KIND and str(entry.get("w", "")) == id:
			return str(entry.get("n", ""))
	return ""


## Today's scenes, as beats.
static func beats(profile: PlayerProfile, day: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for id: String in ids():
		var from := started(profile, id)
		if from <= 0:
			continue
		var stages: Array = arc(id).get("stages", [])
		for index in stages.size():
			var stage: Dictionary = stages[index]
			if from + int(stage.get("after", 0)) != day:
				continue
			var who := str(stage["with"])
			var name := patient(profile, id)
			found.append({"id": "echo", "row": str(stage["row"]).replace("{patient}", name), "go": "desk",
				"talk": "%s%s_%d" % [PREFIX, id, index], "with": who, "at": int(stage.get("at", 12 * 60)),
				"page": str(stage["page"]).replace("{patient}", name), "put": [[who, "desk:left"]], "put_end": [[who, "off"]]})
	return found


## What the stories need to know as a day starts.
static func prepare(profile: PlayerProfile) -> void:
	profile.set_flag("echo_heavy", profile.count("deaths_you") >= HEAVY)


static func is_talk(key: String) -> bool:
	return key.begins_with(PREFIX) and not steps(key).is_empty()


## A scene's lines by its talk key ("echo_dev_1").
static func steps(key: String) -> Array:
	var rest := key.trim_prefix(PREFIX)
	var cut := rest.rfind("_")
	if cut < 0:
		return []
	var stages: Array = arc(rest.substr(0, cut)).get("stages", [])
	var index := int(rest.substr(cut + 1))
	if index < 0 or index >= stages.size() or not rest.substr(cut + 1).is_valid_int():
		return []
	return ((stages[index] as Dictionary)["lines"] as Array).duplicate(true)


## The diary's word the day a story ends: the line for how it went.
static func diary_line(profile: PlayerProfile, day: int) -> String:
	for id: String in ids():
		if started(profile, id) <= 0 or last_day(profile, id) != day:
			continue
		var lines: Dictionary = arc(id).get("diary", {})
		for flag: String in lines:
			if flag.is_empty() or profile.has_flag(flag):
				return str(lines[flag]).replace("{patient}", patient(profile, id))
	return ""

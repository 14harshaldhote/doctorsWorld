class_name AfterHours
extends RefCounted
## The hospital after hours, from Day 9 on: the anaesthetist who asks the
## doctor out (the other sex from the doctor), the night nurse who falls for
## them (the same sex), and the man who uses both (story/nights.json and
## story/after_hours.json).
##
## The talks are written once with "flirt" and "mate" for the person and
## {tokens} for the words that change with the doctor. resolve() turns them
## into this career's people and words before anything plays, so the story
## runner, the voices and the phone only ever see real cast ids and finished
## lines (each of the two versions is recorded as its own line). A step with
## "side" is kept on that side of the story only.
##
## From Day 30 on (nights.json "endless"), a scene comes every five to eight
## days: the first one in the list that hasn't played, whose flags hold and
## whose "after" scenes played long enough ago. Each plays once, so the
## story moves on and never repeats.

const FIRST_DAY := 9
const TALKS := "after_hours"
const RULES := "nights"
## Counters: the first day the next endless scene may play, and (with the
## talk's id after it) the day a talk played.
const NEXT := "ah_next"
const PLAYED_ON := "ah_day_"
## Keys whose value is a cast id (or a list of [id, mark] for "put").
const ID_KEYS := ["say", "about", "with", "who", "to", "from", "chat", "also"]
## Keys whose value is text that can hold tokens.
const TEXT_KEYS := ["text", "title", "sub", "page", "row", "reply", "card", "slide", "question", "notes", "end", "after", "diary",
	"kicker"]


static func rules() -> Dictionary:
	return StoryBook.chapter(RULES)


## "man" or "woman": the side of the story this career plays.
static func side(profile: PlayerProfile) -> String:
	return profile.gender if profile != null and profile.gender in PlayerProfile.GENDERS else "man"


## The cast id an alias stands for in this side of the story ("flirt" is
## "rhea" for a man), or the id itself.
static func cast_id(id: String, on_side: String) -> String:
	if ":" in id:
		# "amb:seat": somebody and the place they are in.
		return "%s:%s" % [cast_id(id.get_slice(":", 0), on_side), id.get_slice(":", 1)]
	var aliases: Dictionary = rules().get("aliases", {})
	if aliases.has(id):
		return str((aliases[id] as Dictionary).get(on_side, id))
	return id


## False for the people of the other side of the story (a man's career never
## meets Aditya or Tanya), true for everyone else.
static func in_this_career(id: String, profile: PlayerProfile) -> bool:
	var mine := side(profile)
	for alias: String in rules().get("aliases", {}):
		var by_side: Dictionary = rules()["aliases"][alias]
		if id in by_side.values() and str(by_side.get(mine, "")) != id:
			return false
	return true


## The words for {tokens} on a side of the story.
static func tokens(on_side: String) -> Dictionary:
	return (rules().get("tokens", {}) as Dictionary).get(on_side, {})


## A copy of anything from the after-hours files with the aliases and the
## tokens of one side filled in. {called}, {name} and the like stay for the
## story runner.
static func resolve(value: Variant, on_side: String) -> Variant:
	return _resolve(value, on_side, tokens(on_side), "")


static func _resolve(value: Variant, on_side: String, words: Dictionary, key: String) -> Variant:
	if value is Dictionary:
		var made := {}
		for inner: Variant in value:
			var name := str(inner)
			var item: Variant = value[inner]
			if name == "trust" and item is Dictionary:
				var trust := {}
				for id: Variant in item:
					trust[cast_id(str(id), on_side)] = item[id]
				made[name] = trust
			elif name in ["put", "put_end", "put_back", "put_talked"] and item is Array:
				var spots := []
				for spot: Variant in item:
					spots.append([cast_id(str(spot[0]), on_side), spot[1]] if spot is Array and (spot as Array).size() == 2
						else spot)
				made[name] = spots
			else:
				made[name] = _resolve(item, on_side, words, name)
		return made
	if value is Array:
		var list := []
		for item: Variant in value:
			if item is Dictionary and (item as Dictionary).has("side"):
				if str(item["side"]) != on_side:
					continue
				if (item as Dictionary).has("then") and (item as Dictionary).size() == 2:
					list.append_array(_resolve(item["then"], on_side, words, key))
					continue
				var kept: Dictionary = (item as Dictionary).duplicate()
				kept.erase("side")
				item = kept
			list.append(_resolve(item, on_side, words, key))
		return list
	if value is String:
		var text := value as String
		if key in ID_KEYS:
			return cast_id(text, on_side)
		if key in TEXT_KEYS and "{" in text:
			return text.format(words)
		return text
	return value


## A talk from after_hours.json, ready to play for this career.
static func steps(talk: String, profile: PlayerProfile) -> Array:
	var found: Variant = StoryBook.chapter(TALKS).get(talk)
	if typeof(found) != TYPE_ARRAY:
		return []
	return resolve(found, side(profile))


static func is_talk(id: String) -> bool:
	return StoryBook.chapter(TALKS).has(id)


# --- The ward -----------------------------------------------------------------------

## The day's beats with the after-hours ones put in their places (at the
## end, or after or before a beat of the day).
static func with_beats(found: Array[Dictionary], profile: PlayerProfile, day: int) -> Array[Dictionary]:
	var mine := side(profile)
	for raw: Dictionary in rules().get("ward", []):
		if int(raw.get("day", -1)) != day or not _holds(profile, str(raw.get("if", ""))):
			continue
		var beat: Dictionary = resolve(raw, mine)
		beat.erase("day")
		var place := found.size()
		if beat.has("after"):
			place = _index_of(found, str(beat["after"])) + 1
		elif beat.has("before"):
			place = _index_of(found, str(beat["before"]))
		if place <= 0 and (beat.has("after") or beat.has("before")):
			place = found.size()
		beat.erase("after")
		beat.erase("before")
		found.insert(clampi(place, 0, found.size()), beat)
	return found


static func _index_of(found: Array[Dictionary], id: String) -> int:
	for index in found.size():
		if str(found[index].get("id", "")) == id:
			return index
	return -1


# --- Evenings ------------------------------------------------------------------------

## What happens as tonight's evening starts: {talk, with, place, minutes,
## title, sub} filled in for this career, or {} on a night without one (or
## once it has played).
static func tonight(profile: PlayerProfile, day: int) -> Dictionary:
	for raw: Dictionary in rules().get("evenings", []):
		if int(raw.get("day", -1)) != day or not _holds(profile, str(raw.get("if", ""))):
			continue
		if profile.has_flag(played_flag(str(raw.get("talk", "")))):
			continue
		return resolve(raw, side(profile))
	return endless_tonight(profile, day)


## Tonight's scene of the endless days, or {}.
static func endless_tonight(profile: PlayerProfile, day: int) -> Dictionary:
	var endless: Dictionary = rules().get("endless", {})
	if endless.is_empty() or day < int(endless.get("first_day", 30)) or day < profile.count(NEXT):
		return {}
	# Of the scenes this career has earned, the one it's closest to: something
	# already under way before something new, and otherwise in an order of its
	# own, so no two careers meet the same people on the same nights.
	var chosen := {}
	var best := -1
	for raw: Dictionary in endless.get("episodes", []):
		if profile.has_flag(played_flag(str(raw.get("talk", "")))) or not _holds(profile, str(raw.get("if", ""))):
			continue
		if not _waited(profile, raw, day) or _away(raw, day):
			continue
		var pull := _pull(profile, raw)
		if pull > best:
			best = pull
			chosen = raw
	return resolve(chosen, side(profile)) if not chosen.is_empty() else {}


## How strongly a scene of the endless days draws this career: the same every
## time it's asked, so tonight's scene doesn't change while it's tonight.
static func _pull(profile: PlayerProfile, raw: Dictionary) -> int:
	var own := absi(("endless|%d|%s" % [ShiftDay.hospital_seed(profile), raw.get("talk", "")]).hash()) % 100
	return own + (60 if raw.has("after") else 0) + (25 if raw.has("if") else 0)


## True once one of the scenes a scene comes "after" has played, at least its
## "days" ago (true for a scene that comes after nothing).
static func _waited(profile: PlayerProfile, raw: Dictionary, day: int) -> bool:
	if not raw.has("after"):
		return true
	var last := -1
	for talk: Variant in raw["after"]:
		if profile.has_flag(played_flag(str(talk))):
			last = maxi(last, profile.count(PLAYED_ON + str(talk)))
	return last >= 0 and day - last >= int(raw.get("days", 0))


## True on a day someone in the scene is away (Grace's leave on the Chief's
## days).
static func _away(raw: Dictionary, day: int) -> bool:
	var people: Array = [str(raw.get("with", ""))]
	people.append_array(raw.get("also", []))
	return "grace" in people and ChiefDays.grace_away(day)


## A scene has played on a day: never again, and the next endless one waits
## five to eight days (the same for a career every time).
static func mark_played(profile: PlayerProfile, talk: String, day: int) -> void:
	profile.set_flag(played_flag(talk))
	profile.set_count(PLAYED_ON + talk, day)
	var endless: Dictionary = rules().get("endless", {})
	if day < int(endless.get("first_day", 30)):
		return
	var gap: Array = endless.get("gap", [5, 8])
	var seed_value := absi(("after_hours|%d|%d" % [ShiftDay.hospital_seed(profile), day]).hash())
	profile.set_count(NEXT, day + SeededRandom.new(seed_value).next_int_in(int(gap[0]), int(gap[1])))


## Every endless scene, in order (for the checks).
static func endless_episodes() -> Array:
	return (rules().get("endless", {}) as Dictionary).get("episodes", [])


## The flag that marks a talk as played, so nothing plays twice.
static func played_flag(talk: String) -> String:
	return "played_" + talk


static func _holds(profile: PlayerProfile, test: String) -> bool:
	if test.is_empty():
		return true
	if "|" in test:
		for part in test.split("|"):
			if _holds(profile, part):
				return true
		return false
	for part in test.split("&"):
		var wanted := not part.begins_with("!")
		if profile.has_flag(part.trim_prefix("!")) != wanted:
			return false
	return true


# --- The phone -----------------------------------------------------------------------

## The after-hours contacts (both sides: only one side ever writes).
static func contacts() -> Dictionary:
	return (rules().get("phone", {}) as Dictionary).get("contacts", {})


## The after-hours chats or feed posts ("chats", "feed") for this career,
## in phone.json's format.
static func phone(profile: PlayerProfile, kind: String) -> Array:
	var found: Array = (rules().get("phone", {}) as Dictionary).get(kind, [])
	if found.is_empty():
		return []
	# A message "after" a scene arrives "days_after" the day it played, and
	# not at all until it has.
	var made := []
	for entry: Dictionary in found:
		if entry.has("after"):
			var talk := str(entry["after"])
			if profile == null or not profile.has_flag(played_flag(talk)):
				continue
			entry = entry.duplicate()
			entry["day"] = profile.count(PLAYED_ON + talk) + int(entry.get("days_after", 0))
			entry.erase("after")
			entry.erase("days_after")
		made.append(entry)
	return resolve(made, side(profile))


# --- Every line, for the voices and the checks ---------------------------------------

## Every talk on both sides: {side: {talk id: steps}}.
static func every_talk() -> Dictionary:
	var made := {}
	for on_side: String in PlayerProfile.GENDERS:
		made[on_side] = resolve(StoryBook.chapter(TALKS), on_side)
	return made

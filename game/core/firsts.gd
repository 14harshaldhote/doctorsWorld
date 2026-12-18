class_name Firsts
extends RefCounted
## A first every day (1.29.0): things that have never happened in this
## career, from a pool that grows every release (story/firsts.json). A
## wedding band in casualty, a monkey with a stethoscope, the professor who
## failed you, the first round you lead. One a day at most, from Day
## rules.from_day, on a MomentCard (WardFeelings) while the doctor is free
## and the colleague in it is on the floor. The order is shuffled once per
## career by the hospital seed, so two careers meet them differently. Each
## comes once; its diary sentence goes on that day's page (Diary), and the
## casebook counts them.

const BOOK := "firsts"
## The day a first last came.
const DAY := "first_day"
## The record entry for a first that came: {"w": id, "c": choice}.
const KIND := "first"


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func rule(key: String, fallback: Variant = 0) -> Variant:
	return (data().get("rules", {}) as Dictionary).get(key, fallback)


static func all() -> Dictionary:
	return data().get("firsts", {})


static func is_first(id: String) -> bool:
	return all().has(id)


## A first ready for its card, or {}.
static func card(id: String) -> Dictionary:
	return all().get(id, {})


## Whether this first has come in this career.
static func seen(profile: PlayerProfile, id: String) -> bool:
	return profile.count("moment_" + id) > 0


## How many have come, of how many there are.
static func tally(profile: PlayerProfile) -> Array:
	var count := 0
	for id: String in all():
		if seen(profile, id):
			count += 1
	return [count, all().size()]


## This career's order: every first, shuffled once by the hospital seed.
static func order(profile: PlayerProfile) -> Array:
	var ids: Array = all().keys()
	ids.sort()
	var rng := SeededRandom.new(absi(("firsts|%d" % profile.count("hospital_seed")).hash()) % 1000003 + 11)
	for index in range(ids.size() - 1, 0, -1):
		var other := rng.next_int(index + 1)
		var kept: Variant = ids[index]
		ids[index] = ids[other]
		ids[other] = kept
	return ids


## The first due now, or "": the next in this career's order that hasn't
## come, fits the day (from_day, when, need) and the place, with its
## colleague on the floor (present(who) -> bool). where: {"place", "rain"}.
static func due(profile: PlayerProfile, present: Callable, where: Dictionary = {}) -> String:
	if profile.day < int(rule("from_day", 4)) or profile.count(DAY) == profile.day:
		return ""
	for id: String in order(profile):
		var entry: Dictionary = all()[id]
		if seen(profile, id) or profile.day < int(entry.get("from_day", 0)):
			continue
		if entry.has("place") and str(entry["place"]) != str(where.get("place", "")):
			continue
		if str(entry.get("need", "")) == "dry" and bool(where.get("rain", false)):
			continue
		if not PhoneBook.holds(profile, str(entry.get("when", ""))):
			continue
		if not present.call(str(entry.get("who", ""))):
			continue
		return id
	return ""


## The first is on its way to the card: no other first today.
static func queued(profile: PlayerProfile) -> void:
	profile.set_count(DAY, profile.day)


## What the doctor chose (Feelings.choose has moved trust): grief eases a
## little, and the record keeps it for the diary.
static func chosen(profile: PlayerProfile, id: String, choice_id: String) -> void:
	for choice: Dictionary in card(id).get("choices", []):
		if str(choice.get("id", "")) == choice_id and choice.has("ease"):
			Life.grieve(profile, -int(choice["ease"]))
	Record.note(profile, KIND, {"w": id, "c": choice_id})


## The diary's sentence for the first that came on a day, or "".
static func diary_line(profile: PlayerProfile, day: int) -> String:
	for entry: Dictionary in Record.of_day(profile, day, KIND):
		var line := str(card(str(entry.get("w", ""))).get("diary", ""))
		if not line.is_empty():
			return line
	return ""


## Every spoken line, for the voice checks: [{who, text}].
static func every_line() -> Array:
	var found := []
	for id: String in all():
		var entry: Dictionary = all()[id]
		found.append({"who": str(entry["line"]["say"]), "text": str(entry["line"]["text"])})
		for choice: Dictionary in entry.get("choices", []):
			found.append({"who": str(choice["line"]["say"]), "text": str(choice["line"]["text"])})
	return found

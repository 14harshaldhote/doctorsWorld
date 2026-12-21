class_name Donor
extends RefCounted
## The anonymous donor (1.33.0, story/donor.json). From Day 44, every twelve
## days, somebody gives the hospital something it needed (the money meter
## goes up) and a colleague texts about it. The clues gather one gift at a
## time: green ink, a cheque dated in Roman numerals, the boardroom's
## lavender, a gift for the room the Chief's first-week boy was given, and
## at last a note that says "Week one". Nobody ever says who it is.

const BOOK := "donor"
const KIND := "donor"
## Gifts so far.
const COUNT := "donations"


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func gifts() -> Array:
	return data().get("gifts", [])


## Gifts given so far this career.
static func given(profile: PlayerProfile) -> int:
	return profile.count(COUNT)


## The day the next gift comes.
static func next_day(profile: PlayerProfile) -> int:
	return int(data().get("from", 44)) + int(data().get("gap", 12)) * given(profile)


## As a Chief's day begins: today's gift, if one is due (once a day).
static func begin_day(profile: PlayerProfile) -> void:
	var day := profile.day
	var index := given(profile)
	if index >= gifts().size() or day < next_day(profile) or not Record.of_day(profile, day, KIND).is_empty():
		return
	Record.note(profile, KIND, {"x": index})
	profile.set_count(COUNT, index + 1)
	Standing.change(profile, {"money": int(data().get("money", 3))})


## A gift's text for this career (one reads which room the Chief gave Dev).
static func text(profile: PlayerProfile, index: int) -> String:
	var gift: Dictionary = gifts()[index]
	var by_flag: Dictionary = gift.get("by_flag", {})
	for flag: String in by_flag:
		if profile.has_flag(flag):
			return str(by_flag[flag])
	return str(gift.get("text", ""))


## The texts for the phone's last few days, as PhoneBook items.
static func items(profile: PlayerProfile) -> Array:
	var found: Array = []
	var clock := str(data().get("at", "11:20")).split(":")
	var at := int(clock[0]) * 60 + int(clock[1])
	for entry: Dictionary in Record.between(profile, KIND, maxi(1, profile.day - PhoneBook.WINDOW + 1), profile.day):
		var index := int(entry.get("x", -1))
		if index < 0 or index >= gifts().size():
			continue
		var who := str((gifts()[index] as Dictionary).get("from", "iyer"))
		var day := int(entry.get("d", 0))
		found.append(PhoneWriter.message("donor_%d" % day, who, who, text(profile, index), day, at))
	return found


## The diary's line on a gift's day, or "".
static func diary_line(profile: PlayerProfile, day: int) -> String:
	if Record.of_day(profile, day, KIND).is_empty():
		return ""
	return Diary.pick(profile, "donor", {})

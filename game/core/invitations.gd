class_name Invitations
extends RefCounted
## Evening invitations (1.31.0). On a ward day with an evening after it,
## somebody texts in the afternoon to ask the doctor along: to chai, from
## one of tonight's late shift who still has something to talk about, or to
## car-park cricket on a cricket night. The evening's list says who asked.
## Going earns a little trust; not going costs a little, and they text about
## it that night. Every text once a career: once a person's texts have all
## been sent, they stop asking.
##
## The invitation is kept in the record ("inv": w = chai or cricket, n = who
## asked, v = which text, t = minutes), and how it went ("inv_end": w = kept
## or missed, v = which text came back).

const BOOK := "invitations"
const KIND := "inv"
const END := "inv_end"
## The afternoon the text comes, and the night the "you didn't come" one does.
const ASK_FROM := 15 * 60 + 30
const MISSED_AT := 22 * 60 + 40


static func book() -> Dictionary:
	return StoryBook.chapter(BOOK) as Dictionary


## Writes the day's invitation into the record, once a day (the ward's
## morning, Life.morning).
static func write(profile: PlayerProfile, day: int) -> void:
	if not Record.of_day(profile, day, KIND).is_empty() or not Life.has_evening(day) \
			or not Life.party_on(profile, day).is_empty():
		return
	var roll := _roll(profile, "ask", day)
	var at := ASK_FROM + roll % 120
	if CricketNights.on(profile, day) and roll % 2 == 0:
		var bowler := CricketNights.bowler(profile, day)
		var index := _fresh(profile, "cricket", bowler, (book().get("cricket", {}) as Dictionary).get(bowler, []))
		if index >= 0:
			Record.note(profile, KIND, {"w": "cricket", "n": bowler, "v": index, "t": at}, day)
			return
	var texts: Dictionary = book().get("chai", {})
	for who: String in Life.staff_tonight(profile, day):
		if not texts.has(who) or Life.chai_talk(profile, who).is_empty() or not PhoneBook.contacts().has(who):
			continue
		var index := _fresh(profile, "chai", who, texts[who])
		if index >= 0:
			Record.note(profile, KIND, {"w": "chai", "n": who, "v": index, "t": at}, day)
			return


## Today's invitation: {kind, who, from}, or {}.
static func today(profile: PlayerProfile, day: int) -> Dictionary:
	for entry: Dictionary in Record.of_day(profile, day, KIND):
		var kind := str(entry.get("w", ""))
		var who := str(entry.get("n", ""))
		return {"kind": kind, "who": who, "from": sender(kind, who, int(entry.get("v", 0)))}
	return {}


## Who sends an invitation: the colleague, or for cricket whoever the text
## is from (Tom asks for Bablu, who has no phone on the ward's list).
static func sender(kind: String, who: String, index: int) -> String:
	if kind != "cricket":
		return who
	var list: Array = (book().get("cricket", {}) as Dictionary).get(who, [])
	return str(list[index][0]) if index >= 0 and index < list.size() else who


## The evening is over: did the doctor go? Trust either way, and the text
## that comes back if they didn't.
static func close(profile: PlayerProfile, day: int, went: bool) -> void:
	var asked := today(profile, day)
	if asked.is_empty() or not Record.of_day(profile, day, END).is_empty():
		return
	var kind := str(asked["kind"])
	var from := str(asked["from"])
	if went:
		profile.change_trust(from, 1, 50)
		Record.note(profile, END, {"w": "kept"}, day)
		return
	profile.change_trust(from, -1, 50)
	var pool: Array = ((book().get("missed", {}) as Dictionary).get(kind, {}) as Dictionary).get(from, [])
	Record.note(profile, END, {"w": "missed", "v": _fresh(profile, "missed_" + kind, from, pool)}, day)


## The invitations and the texts after a missed one, from a day to a day, as
## phone items.
static func items(profile: PlayerProfile, first: int, last: int) -> Array:
	var found: Array = []
	for entry: Dictionary in Record.between(profile, KIND, first, last):
		var day := int(entry.get("d", 0))
		var kind := str(entry.get("w", ""))
		var who := str(entry.get("n", ""))
		var index := int(entry.get("v", 0))
		var text := ""
		if kind == "cricket":
			var list: Array = (book().get("cricket", {}) as Dictionary).get(who, [])
			text = str(list[index][1]) if index >= 0 and index < list.size() else ""
		else:
			var list: Array = (book().get("chai", {}) as Dictionary).get(who, [])
			text = str(list[index]) if index >= 0 and index < list.size() else ""
		if text.is_empty():
			continue
		var from := sender(kind, who, index)
		found.append(PhoneWriter.message("inv_%d" % day, from, from, text, day, int(entry.get("t", ASK_FROM))))
		for ended: Dictionary in Record.of_day(profile, day, END):
			var back := int(ended.get("v", -1))
			var pool: Array = ((book().get("missed", {}) as Dictionary).get(kind, {}) as Dictionary).get(from, [])
			if str(ended.get("w", "")) == "missed" and back >= 0 and back < pool.size():
				found.append(PhoneWriter.message("inv_%d_missed" % day, from, from, str(pool[back]), day, MISSED_AT))
	return found


static func _roll(profile: PlayerProfile, what: String, day: int) -> int:
	return absi(("%s|invite|%s|%d" % [what, profile.name, day]).hash())


# The next text of a person's list not yet sent (marked sent), or -1.
static func _fresh(profile: PlayerProfile, kind: String, who: String, list: Array) -> int:
	var key := "inv_%s_%s" % [kind, who]
	var used := profile.count(key)
	for index in mini(list.size(), 30):
		if used & (1 << index) == 0:
			profile.set_count(key, used | (1 << index))
			return index
	return -1

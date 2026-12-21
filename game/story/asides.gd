class_name Asides
extends RefCounted
## Small replies inside long speeches (1.32.0). From the third line in a row
## by one person, the player may nod along, glance at the clock or raise an
## eyebrow without stopping them (ConversationUi.show_asides, offered by
## StoryPlayer). The player's doctor does it, the speaker's face answers,
## and now and then the speaker answers with a line of their own: each one
## said once in a career, then only the face. Trust moves a little, once a
## day for each person who has met the doctor. The record keeps it
## ("aside" entries) and the diary writes the day's most telling one.
##
## What each reply is and what people say back: story/asides.json.

const BOOK := "asides"
## The diary writes the clock before the eyebrow before the nod.
const DIARY_ORDER := ["clock", "brow", "nod"]


static func book() -> Dictionary:
	return StoryBook.chapter(BOOK)


## How many lines in a row before the replies are offered.
static func run() -> int:
	return int(book().get("run", 3))


static func kinds() -> Array:
	return book().get("order", [])


static func label(kind: String) -> String:
	return str((book().get("kinds", {}) as Dictionary).get(kind, {}).get("label", ""))


## The replies to offer, as [{id, text}] for ConversationUi.show_asides.
static func options() -> Array:
	var made: Array = []
	for kind: String in kinds():
		made.append({"id": kind, "text": label(kind)})
	return made


## What the speaker says back: the first of their lines for this reply that
## has never been said, noted as said; "" when there is none left (or
## nothing written for them).
static func answer(profile: PlayerProfile, who: String, kind: String) -> String:
	var mine: Dictionary = (book().get("lines", {}) as Dictionary).get(who, {})
	for step: Variant in mine.get(kind, []):
		if typeof(step) != TYPE_DICTIONARY:
			continue
		var text := str((step as Dictionary).get("text", ""))
		if text.is_empty() or profile.said.has(PlayerProfile.said_key(who, text)):
			continue
		profile.note_said(who, text)
		return text
	return ""


## Trust moves once a day for each person, and only for someone the doctor
## has already met. Returns the change made (0 for none).
static func touch_trust(profile: PlayerProfile, who: String, kind: String) -> int:
	var change := int((book().get("kinds", {}) as Dictionary).get(kind, {}).get("trust", 0))
	if change == 0 or not profile.relationships.has(who):
		return 0
	var key := "aside_day_" + who
	if profile.count(key, 0) == profile.day:
		return 0
	profile.set_count(key, profile.day)
	profile.change_trust(who, change)
	return change


## Notes a reply as it happens: the record (for the diary) and a count.
## full_name: how the story names the speaker ("Sister Grace Mathew").
static func note(profile: PlayerProfile, who: String, full_name: String, kind: String) -> void:
	Record.note(profile, "aside", {"w": who, "n": diary_name(who, full_name), "g": kind})
	profile.add_count("asides_" + kind, 1)


## How the doctor's diary calls someone: "Grace", "Dr. Iyer"; for anyone
## not listed, a title and surname ("Dr. Sethi") or the first name.
static func diary_name(who: String, full_name: String) -> String:
	var named := str((book().get("names", {}) as Dictionary).get(who, ""))
	if not named.is_empty():
		return named
	var words := full_name.split(" ", false)
	if words.is_empty():
		return ""
	if words.size() >= 2 and words[0] in ["Dr.", "Mr.", "Mrs.", "Ms."]:
		return "%s %s" % [words[0], words[words.size() - 1]]
	return words[0]


## The diary's sentence for a day: the most telling reply of the day.
static func diary_line(profile: PlayerProfile, day: int) -> String:
	var entries := Record.of_day(profile, day, "aside")
	for kind: String in DIARY_ORDER:
		for entry: Dictionary in entries:
			if str(entry.get("g", "")) == kind and not str(entry.get("n", "")).is_empty():
				return Diary.pick(profile, "aside_" + kind, {"who": str(entry["n"])})
	return ""

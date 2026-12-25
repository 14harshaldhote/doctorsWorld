class_name PlayerProfile
extends RefCounted
## The player's career: their name, how people address them, their look,
## and the experience they have earned.

const MAX_NAME_LENGTH := 24
const DEFAULT_NAME := "Asha Verma"

var name := DEFAULT_NAME:
	set(value):
		name = clean_name(value)
## "first" for Dr. Asha, "last" for Dr. Verma.
var address_form := "last"
## False only for a career from a save made before 1.22.0 whose name the
## player has not looked over since. Before 1.18.1 the name box started with
## the sample name filled in, so such a career can still carry part of it
## ("Neha Verma"); see needs_name_check. A new career types its own name.
var name_checked := true
## "man" or "woman": who the doctor is, which decides who asks them out
## from Day 9 on (AfterHours). A new career picks it on the name screen;
## "" for a career from before 1.23.0 that has not been asked yet
## (needs_gender).
var gender := "man"
var avatar := AvatarConfig.new()
var total_xp := 0
var day := 1
## True once the player has finished the creator, so Continue makes sense.
var created := false
## Minutes since midnight on the current day (07:00 when a day starts).
var minutes := DAY_START
## True once the opening story (graduation, letter, first morning) has played.
var opening_seen := false
var sound_on := true
## How much each character trusts the player, 0 to 100, by character id.
var relationships := {}
## Story facts the game remembers: what the player said and did.
var flags := {}
## Best training score per skill, 0 to 100, by training task id.
var skills := {}
## The rank the hospital has given the player (a Rank value). Experience
## makes a promotion possible; the review on the ward makes it happen.
var rank_held := Rank.INTERN
## Whole numbers the career keeps count of, by name: operations won in a
## row ("op_streak"), the best run ("op_streak_best"), and, for a Chief, the
## hospital's standing (see Standing).
var counters := {}
## How the career stood when today began: {"day", "total_xp", "minutes",
## "relationships", "flags", "skills", "rank", "counters", "patients", "wall", "record"}. A day that is
## started again from its first beat (the game was closed halfway) goes
## back to it, so nothing is earned, promoted or decided twice.
var morning := {}
## The local date the game was last opened ("2026-11-16"), for the XP on a
## new day (DailyReward); the days in a row are the counter "day_streak".
var last_played := ""
## The doctor's phone: what has been read, answered and picked up (see
## PhoneBook). Not part of a day's snapshot: a message read stays read.
var phone := {}
## People the player has treated lately, so some can walk back in (see
## ShiftDay.remember): a short list of plain records, newest last.
var patients: Array = []
## The names on the wall in the doctors' room: everyone who died on the
## player's watch (see Fates.wall_entry), newest last.
var wall: Array = []
## The record of the career, day by day (see Record): part of the morning
## snapshot, so a day played over starts its record again.
var record: Array = []
## The doctor's diary (see Diary): a page for every finished day,
## {"d": day, "t": text}, and the pages found in the locker, {"d", "t",
## "p": which page}. Not in the morning snapshot: a page written stays.
var diary: Array = []

## What this career has already heard, by kind ("songs": Antakshari's
## titles), oldest first, so the game can bring back the least recent last.
## Not part of a day's snapshot: a song heard stays heard.
var heard := {}

## The most a kind of heard things keeps (the oldest go first).
const HEARD_KEEP := 400

## Every story line this career has heard said aloud, by a short key, and
## the day it was first said (StoryRunner skips a line heard on an earlier
## day: nobody in the story says the same thing twice). Not in the morning
## snapshot: a day that starts over hears its own lines again anyway, since
## only lines from earlier days are skipped.
var said := {}
## The names casualty's strangers have had, by a short key, and the day each
## was last used, so nobody new walks in as somebody met before (ShiftSim).
## Not in the morning snapshot, like said: a day that starts over only minds
## the names of earlier days.
var names := {}
## The most names kept (the oldest go first): about nine months of strangers.
const NAMES_KEEP := 3000

## Where the doctor is in the middle of today (Bookmark), and the same packed
## for the save.
var here := {}
var here_packed := ""

const DAY_START := 7 * 60
## The words of the sample name, which old versions put in the name box.
const SAMPLE_WORDS := ["asha", "verma"]
const GENDERS := ["man", "woman"]
## What a day keeps in the morning snapshot.
const MORNING_KEYS := ["total_xp", "minutes", "relationships", "flags", "skills", "rank", "counters", "patients",
	"wall", "record"]


## Trims spaces, collapses runs of spaces and cuts overly long names.
## Letters from every language are kept.
static func clean_name(raw: String) -> String:
	var parts := raw.strip_edges().split(" ", false)
	var joined := " ".join(parts)
	return joined.substr(0, MAX_NAME_LENGTH).strip_edges()


func first_name() -> String:
	var parts := name.split(" ", false)
	return parts[0] if parts.size() > 0 else "Doctor"


func last_name() -> String:
	var parts := name.split(" ", false)
	return parts[parts.size() - 1] if parts.size() > 0 else "Doctor"


## Before 1.38.3, going back from the name screen and tapping Continue began
## a career nobody had named: played and saved, but never counted as one, so
## the first screen only offered a new one. It is a career like any other;
## the name screen asks what it missed.
func claim_unnamed() -> void:
	if created or not (opening_seen or day > 1):
		return
	created = true
	if name.is_empty():
		name_checked = false
		gender = ""


## True for a career without a name (claim_unnamed), or whose name still has
## a word of the sample name in it and that the player has not looked over
## since: the name box of an old version started as "Asha Verma", and typing
## over half of it left the other half in ("Dr. Neha Verma" on the badge,
## "Dr. Verma" in the wards).
func needs_name_check() -> bool:
	if created and name.is_empty():
		return true
	if name_checked or not created:
		return false
	for word in name.to_lower().split(" ", false):
		if word in SAMPLE_WORDS:
			return true
	return false


## True for a career under way that the story has not asked yet whether
## the doctor is a man or a woman (saves from before 1.23.0).
func needs_gender() -> bool:
	return created and gender not in GENDERS


## "Dr. Asha Verma", or "Dr. Doctor" never: an empty name reads "Doctor".
func full_title() -> String:
	return "Dr. " + name if not name.is_empty() else "Doctor"


## What patients and staff call the player: "Dr. Verma" or "Dr. Asha".
func called() -> String:
	if name.is_empty():
		return "Doctor"
	return "Dr. " + (first_name() if address_form == "first" else last_name())


## How much a character trusts the player. start is used until they meet.
func trust(id: String, start: int = 50) -> int:
	return int(relationships.get(id, start))


## Changes a character's trust, kept between 0 and 100. Returns the new value.
func change_trust(id: String, delta: int, start: int = 50) -> int:
	var value := clampi(trust(id, start) + delta, 0, 100)
	relationships[id] = value
	Moods.felt(self, id, delta)
	return value


func has_flag(flag: String) -> bool:
	return bool(flags.get(flag, false))


func set_flag(flag: String, value: bool = true) -> void:
	if value:
		flags[flag] = true
	else:
		flags.erase(flag)


## The time of day as "07:05".
func clock_text() -> String:
	return "%02d:%02d" % [(minutes / 60) % 24, minutes % 60]


func pass_minutes(amount: int) -> void:
	minutes += maxi(0, amount)


func best_score(skill: String) -> int:
	return int(skills.get(skill, -1))


## Records a training score. Returns true when it beats the best so far.
func record_score(skill: String, points: int) -> bool:
	var clean := clampi(points, 0, 100)
	if clean <= best_score(skill):
		return false
	skills[skill] = clean
	return true


## A number the career keeps count of, or start if it has never been set.
func count(id: String, start: int = 0) -> int:
	return int(counters.get(id, start))


func set_count(id: String, value: int) -> void:
	counters[id] = value


## Adds to a count, kept between low and high. Returns the new value.
func add_count(id: String, delta: int, start: int = 0, low: int = 0, high: int = 1000000) -> int:
	var value := clampi(count(id, start) + delta, low, high)
	counters[id] = value
	return value


func level() -> int:
	return LevelCurve.level_for_xp(total_xp)


## The rank the player holds now.
func rank() -> int:
	return rank_held


## The rank the player's experience is enough for.
func rank_earned() -> int:
	return Rank.for_level(level())


## Moves up to the next rank. Returns the new rank.
func promote() -> int:
	var next := Rank.next(rank_held)
	if next >= 0:
		rank_held = next
	return rank_held


func to_dict() -> Dictionary:
	return {
		"name": name,
		"address_form": address_form,
		"name_checked": name_checked,
		"gender": gender,
		"avatar": avatar.to_dict(),
		"total_xp": total_xp,
		"day": day,
		"created": created,
		"minutes": minutes,
		"opening_seen": opening_seen,
		"sound_on": sound_on,
		"relationships": relationships.duplicate(),
		"flags": flags.duplicate(),
		"skills": skills.duplicate(),
		"rank": rank_held,
		"counters": counters.duplicate(),
		"morning": morning.duplicate(true),
		"last_played": last_played,
		"phone": phone.duplicate(true),
		"patients": patients.duplicate(true),
		"wall": wall.duplicate(true),
		"record": record.duplicate(true),
		"diary": diary.duplicate(true),
		"heard": heard.duplicate(true),
		"said": said.duplicate(),
		"names": names.duplicate(),
		"here": Bookmark.pack(self),
	}


## What a day can change, as it is now.
func snapshot() -> Dictionary:
	return {
		"total_xp": total_xp, "minutes": minutes, "relationships": relationships.duplicate(), "flags": flags.duplicate(),
		"skills": skills.duplicate(), "rank": rank_held, "counters": counters.duplicate(),
		"patients": patients.duplicate(true), "wall": wall.duplicate(true), "record": record.duplicate(true),
	}


## The copies a day can go back to: this morning's, and the middle of the
## day's. What must never be lost by going back is written into both
## (keep_xp, keep_counts, keep_flag).
func snapshots() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if int(morning.get("day", -1)) == day:
		found.append(morning)
	var mark := Bookmark.today(self)
	if not mark.is_empty():
		found.append(mark["snap"])
		here_packed = ""
	return found


## Experience that isn't part of the day's work (the day's case, a new day):
## it stays when the day goes back.
func keep_xp(xp: int) -> void:
	total_xp += xp
	for copy in snapshots():
		copy["total_xp"] = int(copy.get("total_xp", total_xp - xp)) + xp


## Counters that stay as they are now when the day goes back.
func keep_counts(keys: Array) -> void:
	for copy in snapshots():
		var counts: Dictionary = copy.get("counters", {})
		for key: String in keys:
			if counters.has(key):
				counts[key] = count(key)
		copy["counters"] = counts


## A flag that stays set when the day goes back.
func keep_flag(flag: String) -> void:
	set_flag(flag)
	for copy in snapshots():
		if copy.get("flags") is Dictionary:
			(copy["flags"] as Dictionary)[flag] = true


static func from_dict(data: Variant) -> PlayerProfile:
	var profile := PlayerProfile.new()
	if typeof(data) != TYPE_DICTIONARY:
		return profile
	if typeof(data.get("name")) == TYPE_STRING:
		profile.name = data["name"]
	if data.get("address_form") in ["first", "last"]:
		profile.address_form = data["address_form"]
	# Saves from before 1.22.0 have no mark: their name is looked over once.
	profile.name_checked = typeof(data.get("name_checked")) == TYPE_BOOL and data["name_checked"]
	# Saves from before 1.23.0 never said: the story asks once (needs_gender).
	profile.gender = str(data["gender"]) if data.get("gender") in GENDERS else ""
	profile.avatar = AvatarConfig.from_dict(data.get("avatar"))
	var xp: Variant = data.get("total_xp")
	if typeof(xp) in [TYPE_INT, TYPE_FLOAT] and float(xp) >= 0.0:
		profile.total_xp = int(xp)
	var saved_day: Variant = data.get("day")
	if typeof(saved_day) in [TYPE_INT, TYPE_FLOAT] and float(saved_day) >= 1.0:
		profile.day = int(saved_day)
	if typeof(data.get("created")) == TYPE_BOOL:
		profile.created = data["created"]
	var saved_minutes: Variant = data.get("minutes")
	if typeof(saved_minutes) in [TYPE_INT, TYPE_FLOAT] and float(saved_minutes) >= 0.0:
		profile.minutes = mini(int(saved_minutes), 48 * 60)
	for toggle: String in ["opening_seen", "sound_on"]:
		if typeof(data.get(toggle)) == TYPE_BOOL:
			profile.set(toggle, data[toggle])
	var meters: Variant = data.get("relationships")
	if typeof(meters) == TYPE_DICTIONARY:
		for id: Variant in meters:
			var value: Variant = meters[id]
			if typeof(id) == TYPE_STRING and typeof(value) in [TYPE_INT, TYPE_FLOAT]:
				profile.relationships[id] = clampi(int(value), 0, 100)
	var facts: Variant = data.get("flags")
	if typeof(facts) == TYPE_DICTIONARY:
		for flag: Variant in facts:
			if typeof(flag) == TYPE_STRING and typeof(facts[flag]) == TYPE_BOOL and facts[flag]:
				profile.flags[flag] = true
	var held: Variant = data.get("rank")
	if typeof(held) in [TYPE_INT, TYPE_FLOAT]:
		profile.rank_held = clampi(int(held), Rank.INTERN, Rank.CHIEF)
	var counts: Variant = data.get("counters")
	if typeof(counts) == TYPE_DICTIONARY:
		for id: Variant in counts:
			var value: Variant = counts[id]
			if typeof(id) == TYPE_STRING and typeof(value) in [TYPE_INT, TYPE_FLOAT]:
				profile.counters[id] = clampi(int(value), -1000000, 1000000)
	var best: Variant = data.get("skills")
	if typeof(best) == TYPE_DICTIONARY:
		for skill: Variant in best:
			var points: Variant = best[skill]
			if typeof(skill) == TYPE_STRING and typeof(points) in [TYPE_INT, TYPE_FLOAT]:
				profile.skills[skill] = clampi(int(points), 0, 100)
	var dawn: Variant = data.get("morning")
	if typeof(dawn) == TYPE_DICTIONARY and typeof(dawn.get("day")) in [TYPE_INT, TYPE_FLOAT]:
		profile.morning = dawn
	var played: Variant = data.get("last_played")
	if typeof(played) == TYPE_STRING and played.length() == 10:
		profile.last_played = played
	if data.has("phone"):
		profile.phone = PhoneBook.clean(data["phone"])
	profile.patients = ShiftDay.clean_patients(data.get("patients"))
	profile.wall = Fates.clean_wall(data.get("wall"))
	profile.record = Record.clean(data.get("record"))
	profile.diary = Diary.clean(data.get("diary"))
	profile.heard = clean_heard(data.get("heard"))
	profile.said = clean_said(data.get("said"))
	profile.names = clean_names(data.get("names"))
	Bookmark.unpack(profile, data.get("here"))
	return profile


## A saved "said" read safely: short keys to the day each was first said.
static func clean_said(data: Variant) -> Dictionary:
	var clean := {}
	if typeof(data) != TYPE_DICTIONARY:
		return clean
	for key: Variant in data:
		var first: Variant = data[key]
		if typeof(key) == TYPE_STRING and (key as String).length() == SAID_KEY_SIZE \
				and typeof(first) in [TYPE_INT, TYPE_FLOAT] and float(first) >= -1.0:
			clean[key] = int(first)
	return clean


const SAID_KEY_SIZE := 12


## Saved names read safely: the newest NAMES_KEEP of them.
static func clean_names(data: Variant) -> Dictionary:
	var clean := clean_said(data)
	var keys := clean.keys()
	for index in maxi(keys.size() - NAMES_KEEP, 0):
		clean.erase(keys[index])
	return clean


## A line's key in said: its words only, so the same words from anyone
## (Grace on most mornings, Dr. Iyer when she's away) count as heard. Who
## is kept in the calls for the reader's sake.
static func said_key(_who: String, text: String) -> String:
	return text.md5_text().substr(0, SAID_KEY_SIZE)


## True for a line with no words in it ("...", a silent beat), which is
## never "heard" and so may come back as often as the story wants.
static func wordless(text: String) -> bool:
	for at in text.length():
		var code := text.unicode_at(at)
		if (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or (code >= 48 and code <= 57):
			return false
	return true


## True when this line (as written, before the name is filled in) was said
## on an earlier day of this career, by anyone.
func said_before(who: String, text: String) -> bool:
	if wordless(text):
		return false
	var key := said_key(who, text)
	return said.has(key) and int(said[key]) < day


## The first of a line's tellings not heard on an earlier day, noted as
## said today; "" once every one of them has been.
func fresh_telling(who: String, tellings: Array) -> String:
	for telling: Variant in tellings:
		if not said_before(who, str(telling)):
			note_said(who, str(telling))
			return str(telling)
	return ""


## Notes a line as said today (the first time only).
func note_said(who: String, text: String) -> void:
	if wordless(text):
		return
	var key := said_key(who, text)
	if not said.has(key):
		said[key] = day


## A saved "heard" read safely: kinds to lists of short strings, capped.
static func clean_heard(data: Variant) -> Dictionary:
	var clean := {}
	if typeof(data) != TYPE_DICTIONARY:
		return clean
	for kind: Variant in data:
		if typeof(kind) != TYPE_STRING or typeof(data[kind]) != TYPE_ARRAY:
			continue
		var items: Array = []
		for item: Variant in data[kind]:
			if typeof(item) == TYPE_STRING and item.length() <= 200 and item not in items:
				items.append(item)
		clean[kind] = items.slice(maxi(items.size() - HEARD_KEEP, 0))
	return clean


## What this career has heard of a kind, oldest first.
func heard_list(kind: String) -> Array:
	return (heard.get(kind, []) as Array).duplicate()


## Notes things as heard just now (moving any heard before to the end).
func note_heard(kind: String, items: Array) -> void:
	var list: Array = heard.get(kind, [])
	for item: Variant in items:
		var text := str(item)
		list.erase(text)
		list.append(text)
	heard[kind] = list.slice(maxi(list.size() - HEARD_KEEP, 0))


## Called as a day begins from its first beat. The first time, remembers how
## the career stands; if this day was begun before and is starting over (the
## game was closed halfway through), puts everything back to that morning.
## Returns true when it put things back.
func begin_day() -> bool:
	if int(morning.get("day", -1)) == day:
		go_back(morning)
		return true
	morning = snapshot()
	morning["day"] = day
	return false


## Puts back what a day can change, as a snapshot has it.
func go_back(copy: Dictionary) -> void:
	var whole := {}
	for key: String in MORNING_KEYS:
		if copy.has(key):
			whole[key] = copy[key]
	var now := snapshot()
	whole.merge(now)
	var back := PlayerProfile.from_dict(whole)
	total_xp = back.total_xp
	minutes = back.minutes
	relationships = back.relationships
	flags = back.flags
	skills = back.skills
	rank_held = back.rank_held
	counters = back.counters
	patients = back.patients
	wall = back.wall
	record = back.record

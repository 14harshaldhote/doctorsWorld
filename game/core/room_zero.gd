class_name RoomZero
extends RefCounted
## Room 0 (1.33.0, story/room_zero.json): the door with no number on the
## phone's map. Once the Chief has read the last locker page ("Room zero.
## Not yet. When you're somebody."), its keypad lights up on the map. Four
## buttons are worn: 0, 3, 6 and 8. The pages hold the order: Room zero,
## bed six, Day 38, the night Mr. Shetty died. Nobody ever says it.
##
## The night the lock opens, Grace is waiting inside with the night
## sisters' second copies (an evening scene, like the after-hours ones),
## and the Chief decides what to do with them: tell the Shettys, put the
## truth in the file, or lock it again. A text comes a few days later.

const BOOK := "room_zero"
const CODE := "0638"
## The lock is open (the code was entered).
const OPEN := "room0_open"
## The evening scene's talk, marked played like the after-hours ones.
const TALK := "room0_night"
## Wrong codes tried, for the keypad's replies; and the day the scene played.
const TRIES := "room0_tries"
const DAY := "room0_day"
const CHOICES := ["room0_family", "room0_record", "room0_wait"]


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func keypad() -> Dictionary:
	return data().get("keypad", {})


## True once the keypad answers: the Chief, with the last locker page read.
static func lit(profile: PlayerProfile) -> bool:
	if profile == null or profile.rank() < Rank.CHIEF:
		return false
	var pages := Diary.locker().size()
	return Diary.found(profile).size() >= pages and profile.count(Diary.READ) >= pages


static func is_open(profile: PlayerProfile) -> bool:
	return profile != null and profile.has_flag(OPEN)


## True once the night in Room 0 has happened.
static func visited(profile: PlayerProfile) -> bool:
	return profile != null and profile.has_flag(AfterHours.played_flag(TALK))


## Four digits on the keypad: true (and the lock opens) for the code. A wrong
## code is counted, and nothing else happens.
static func try_code(profile: PlayerProfile, digits: String) -> bool:
	if not lit(profile) or is_open(profile):
		return false
	if digits == CODE:
		profile.set_flag(OPEN)
		return true
	profile.set_count(TRIES, profile.count(TRIES) + 1)
	return false


## What the keypad says after a wrong code, in turn, the last again.
static func wrong_line(profile: PlayerProfile) -> String:
	var lines: Array = keypad().get("wrong", [])
	if lines.is_empty():
		return ""
	return str(lines[clampi(profile.count(TRIES) - 1, 0, lines.size() - 1)])


## What the map says about the door today.
static func words(profile: PlayerProfile) -> String:
	if visited(profile):
		return str(keypad().get("inside", ""))
	if is_open(profile):
		return str(keypad().get("waiting", ""))
	return str(keypad().get("door" if lit(profile) else "dark", ""))


## Tonight's scene, as a waiting after-hours scene with its own steps, or {}:
## the night after the lock opens (Grace isn't on leave).
static func tonight(profile: PlayerProfile, day: int) -> Dictionary:
	if not is_open(profile) or visited(profile) or ChiefDays.grace_away(day):
		return {}
	var evening: Dictionary = data().get("evening", {})
	var made := evening.duplicate(true)
	made.merge({"talk": TALK, "with": "grace", "place": "dark", "steps": steps()}, true)
	return made


static func steps() -> Array:
	return (data().get("night", []) as Array).duplicate(true)


## The night's answer, once it is given: room0_family, room0_record or
## room0_wait, or "".
static func choice(profile: PlayerProfile) -> String:
	for flag: String in CHOICES:
		if profile.has_flag(flag):
			return flag
	return ""


## The text a few days after the night, as PhoneBook items.
static func items(profile: PlayerProfile) -> Array:
	var picked := choice(profile)
	if picked.is_empty() or not visited(profile):
		return []
	var text: Dictionary = (data().get("texts", {}) as Dictionary).get(picked, {})
	var night := profile.count(AfterHours.PLAYED_ON + TALK)
	var day := night + int(text.get("after", 3))
	if text.is_empty() or profile.day < day or profile.day - day >= PhoneBook.WINDOW:
		return []
	var who := str(text.get("from", "grace"))
	var clock := str(text.get("at", "12:00")).split(":")
	return [PhoneWriter.message("room0_%d" % day, who, who, str(text["text"]), day, int(clock[0]) * 60 + int(clock[1]))]


## The diary's line on the night, or "".
static func diary_line(profile: PlayerProfile, day: int) -> String:
	if not visited(profile) or profile.count(AfterHours.PLAYED_ON + TALK) != day:
		return ""
	var picked := choice(profile)
	return Diary.pick(profile, picked if not picked.is_empty() else "room0_wait", {})

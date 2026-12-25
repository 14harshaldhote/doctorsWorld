class_name Triggered
extends RefCounted
## Triggered moments (1.29.0): moments that come because of something
## that just happened to this doctor (story/triggered.json). The first save,
## the first name on the wall, a third code in one shift, three nights
## without dinner, a month since a death, a week away from the game, a
## session at three in the morning. Each is read from the record, the day's
## counters or the real clock, comes once a career and at most one a day,
## and plays on a MomentCard (WardFeelings) while the doctor is free and the
## colleague in it is on the floor.

const BOOK := "triggered"
## The day a triggered moment last came.
const DAY := "triggered_day"
## The day the doctor came back after a week or more away (DailyReward).
const CAME_BACK := "came_back_day"

## For tests: the real hour (-1: the system's), and the minutes in this
## sitting (-1: counted from when the game started).
static var hour_override := -1
static var session_override := -1
## The patient each moment waiting to be shown remembers: {id: name}.
static var _names := {}


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func rule(key: String, fallback: Variant = 0) -> Variant:
	return (data().get("rules", {}) as Dictionary).get(key, fallback)


static func moments() -> Dictionary:
	return data().get("moments", {})


static func is_triggered(id: String) -> bool:
	return moments().has(id)


## A moment ready for its card: the words filled in with the patient it
## remembers. {} for an id that isn't one of these.
static func card(id: String) -> Dictionary:
	var raw: Dictionary = moments().get(id, {})
	if raw.is_empty():
		return {}
	var name := str(_names.get(id, "the patient"))
	return _filled(raw, name)


static func _filled(value: Variant, name: String) -> Variant:
	if value is Dictionary:
		var made := {}
		for key: Variant in value:
			made[key] = _filled(value[key], name)
		return made
	if value is Array:
		return (value as Array).map(func(item: Variant) -> Variant: return _filled(item, name))
	if value is String:
		return (value as String).replace("{name}", name)
	return value


## Whether a moment has come in this career.
static func seen(profile: PlayerProfile, id: String) -> bool:
	return profile.count("moment_" + id) > 0


## The moment due now, or "": the first in the book whose trigger holds,
## not seen before, with its colleague on the floor (present(who) -> bool),
## on a day without one yet.
static func due(profile: PlayerProfile, present: Callable) -> String:
	if profile.day < int(rule("from_day", 3)) or profile.count(DAY) == profile.day:
		return ""
	for id: String in moments():
		var entry: Dictionary = moments()[id]
		if seen(profile, id) or not present.call(str(entry.get("who", ""))):
			continue
		var found: Variant = holds(profile, entry.get("when", {}))
		if found is String:
			_names[id] = found if not (found as String).is_empty() else "the patient"
			return id
		if found == true:
			return id
	return ""


## The moment is on its way to the card: nothing else today.
static func queued(profile: PlayerProfile) -> void:
	profile.set_count(DAY, profile.day)


## What the doctor chose does a little more than trust (Feelings.choose
## does that): a call home counts, a talk eases grief.
static func chosen(profile: PlayerProfile, id: String, choice_id: String) -> void:
	for choice: Dictionary in (moments().get(id, {}) as Dictionary).get("choices", []):
		if str(choice.get("id", "")) != choice_id:
			continue
		if bool(choice.get("call_home", false)):
			Life.called_home(profile, profile.day)
		if choice.has("ease"):
			Life.grieve(profile, -int(choice["ease"]))
	_names.erase(id)


# --- Triggers ----------------------------------------------------------------------

## Whether a trigger holds: false, true, or the name of the patient it
## remembers.
static func holds(profile: PlayerProfile, when: Dictionary) -> Variant:
	var day := profile.day
	var n := int(when.get("n", 1))
	match str(when.get("t", "")):
		"first_save":
			var save := _first_save(profile)
			if save.is_empty() or int(save.get("d", 0)) != day:
				return false
			return str(save.get("n", ""))
		"first_death":
			var first := _first_death(profile)
			if first.is_empty() or int(first.get("day", 0)) != day:
				return false
			return str(first.get("full", ""))
		"today":
			return today(profile, str(when.get("c", ""))) >= n
		"streak":
			return _streak(profile, when, n)
		"anniversary":
			var first := _first_death(profile) if str(when.get("k", "")) == "death" else _first_save(profile)
			if first.is_empty() or int(first.get("day", first.get("d", 0))) + n != day:
				return false
			return str(first.get("full", first.get("n", "")))
		"first_op":
			var wanted := str(when.get("w", ""))
			for entry: Dictionary in profile.record:
				if str(entry.get("k", "")) == "op" and str(entry.get("w", "")) == wanted:
					return int(entry.get("d", 0)) == day
			return false
		"promoted":
			return not Record.between(profile, "rank", day - 1, day - 1).is_empty()
		"grief":
			return profile.count(Life.GRIEF) >= n
		"parties":
			var nights := Record.days_before(profile, day - 1, int(when.get("in", 5)))
			return nights.filter(func(entry: Dictionary) -> bool: return not str(entry.get("p", "")).is_empty()).size() >= n
		"told":
			var told := Record.between(profile, "told", day - int(rule("told_window", 14)), day)
			return told.filter(func(entry: Dictionary) -> bool:
				return str(entry.get("w", "")) == str(when.get("w", ""))).size() >= n
		"lost_codes":
			var codes := _codes(profile)
			if codes.size() < n or int(codes[-1]["d"]) != day:
				return false
			for entry: Dictionary in codes.slice(codes.size() - n):
				if int(entry.get("s", 0)) != 0:
					return false
			return true
		"quiet":
			if day < int(rule("quiet_from", 10)) + n or profile.wall.is_empty():
				return false
			var nights := Record.days_before(profile, day - 1, n)
			return nights.size() == n and nights.all(func(entry: Dictionary) -> bool: return int(entry.get("x", 0)) == 0)
		"feel":
			# The doctor's own feelings (Heart): the same one, over and over.
			return Heart.leaning(profile) == str(when.get("w", "")) and profile.count(Heart.FLAG + str(when.get("w", ""))) >= n
		"no_call":
			return Life.days_without_home(profile, day) >= n
		"day":
			return day == n
		"unread":
			var unread := 0
			for chat: Dictionary in PhoneBook.chats(profile):
				unread += int(chat.get("unread", 0))
			return unread >= n
		"late_real":
			var hour := hour_override if hour_override >= 0 else int(Time.get_time_dict_from_system().get("hour", 12))
			return hour >= int(rule("late_from", 2)) and hour < int(rule("late_until", 5))
		"came_back":
			return profile.count(CAME_BACK) == day
		"session":
			var minutes := session_override if session_override >= 0 else int(Time.get_ticks_msec() / 60000.0)
			return minutes >= n
	return false


## How much of a counter has gone up today (since the morning).
static func today(profile: PlayerProfile, counter: String) -> int:
	var morning: Dictionary = profile.morning if int(profile.morning.get("day", -1)) == profile.day else {}
	var before: Dictionary = morning.get("counters", {}) if typeof(morning.get("counters")) == TYPE_DICTIONARY else {}
	if morning.is_empty():
		return 0
	return maxi(0, profile.count(counter) - int(before.get(counter, 0)))


## The last n nights (day summaries before today) all match: a field that
## "is" a value, is "below" one (and was written), "has" an activity, or
## (f "sharp") a casualty day with enough seen and nearly all of it right.
static func _streak(profile: PlayerProfile, when: Dictionary, n: int) -> bool:
	var nights := Record.days_before(profile, profile.day - 1, n)
	if nights.size() < n:
		return false
	var field := str(when.get("f", ""))
	for night: Dictionary in nights:
		if field == "sharp":
			var seen_count := int(night.get("s", 0))
			if seen_count < int(rule("sharp_seen", 6)) or float(night.get("r", 0)) / seen_count < float(rule("sharp", 0.85)):
				return false
		elif when.has("is"):
			if int(night.get(field, -1)) != int(when["is"]):
				return false
		elif when.has("below"):
			var value := int(night.get(field, -1))
			if value < 0 or value >= int(when["below"]):
				return false
		elif when.has("has"):
			if not str(when["has"]) in str(night.get(field, "")).split(",", false):
				return false
	return true


## Every code the career has run, oldest first.
static func _codes(profile: PlayerProfile) -> Array:
	return profile.record.filter(func(entry: Dictionary) -> bool: return str(entry.get("k", "")) == "code")


static func _first_save(profile: PlayerProfile) -> Dictionary:
	for entry: Dictionary in _codes(profile):
		if int(entry.get("s", 0)) == 1:
			return entry
	return {}


## The first name on the wall: {"full", "day", ...} or {}.
static func _first_death(profile: PlayerProfile) -> Dictionary:
	var first := {}
	for entry: Dictionary in profile.wall:
		if first.is_empty() or int(entry.get("day", 0)) < int(first.get("day", 0)):
			first = entry
	return first


## Every spoken line, for the checks: [{who, text}].
static func every_line() -> Array:
	var found := []
	for id: String in moments():
		var entry: Dictionary = moments()[id]
		found.append({"who": str(entry["line"]["say"]), "text": str(entry["line"]["text"])})
		for choice: Dictionary in entry.get("choices", []):
			found.append({"who": str(choice["line"]["say"]), "text": str(choice["line"]["text"])})
	return found

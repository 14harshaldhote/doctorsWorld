class_name Web
extends RefCounted
## Stories set off by what the doctor did (1.48.0, story/web.json). Each
## thread starts from something in this career's own record (a heart that got
## going again, a family told in Latin, a cup of tea at the gate), and every
## piece grows out of what was chosen in the one before. They come on a
## MomentCard (WardFeelings) while the doctor is free, in the day's one place
## for a "first" (Firsts), before moods and firsts. The card says which day
## it all began.

const BOOK := "web"
## The record entry for a piece that came: {"w": id, "c": choice}.
const KIND := "web"
## The day a thread's cause was first noticed, and the last piece's day.
const FROM := "web_from_"
const LAST := "web_day"


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func rule(key: String, fallback: Variant = 0) -> Variant:
	return (data().get("rules", {}) as Dictionary).get(key, fallback)


static func threads() -> Dictionary:
	return data().get("threads", {})


static func pieces() -> Dictionary:
	return data().get("pieces", {})


static func is_piece(id: String) -> bool:
	return pieces().has(id)


static func card(id: String) -> Dictionary:
	return pieces().get(id, {})


static func seen(profile: PlayerProfile, id: String) -> bool:
	return day_of(profile, id) > 0


## The day a piece came, or 0.
static func day_of(profile: PlayerProfile, id: String) -> int:
	return profile.count("moment_" + id)


# --- What starts a thread ---------------------------------------------------------------

## Writes down the day each thread's cause turned up (once).
static func notice(profile: PlayerProfile) -> void:
	for thread: String in threads():
		if profile.count(FROM + thread) == 0 and started(profile, (threads()[thread] as Dictionary)["start"]):
			profile.set_count(FROM + thread, profile.day)


## Whether something in the record starts a thread: a flag condition, a
## saved code whose patient is still alive, a death, or something a family
## was told in a way they couldn't use.
static func started(profile: PlayerProfile, start: Dictionary) -> bool:
	if start.has("if"):
		return WardStory.holds(profile, str(start["if"]))
	if start.has("saved"):
		return profile.record.any(func(entry: Dictionary) -> bool:
			return str(entry.get("k", "")) == "code" and int(entry.get("s", 0)) == 1 \
				and not profile.wall.any(func(name: Dictionary) -> bool: return str(name.get("full", "")) == str(entry.get("n", ""))))
	if start.has("told"):
		return profile.record.any(func(entry: Dictionary) -> bool:
			return str(entry.get("k", "")) == "told" and str(entry.get("w", "")) == str(start["told"]))
	return start.has("died") and not profile.wall.is_empty()


# --- What comes next -----------------------------------------------------------------------

## The first day a piece can come, or 0 while it can't: its thread has
## started (or one of the pieces it grows from has come) and its condition
## holds.
static func ripe_from(profile: PlayerProfile, id: String) -> int:
	var entry := card(id)
	if entry.is_empty() or seen(profile, id) or not WardStory.holds(profile, str(entry.get("if", ""))):
		return 0
	var thread: Dictionary = threads()[entry["thread"]]
	if entry.has("needs"):
		var last := 0
		for before: String in entry["needs"]:
			last = maxi(last, day_of(profile, before))
		return last + int(entry.get("days", 3)) if last > 0 else 0
	var began := profile.count(FROM + str(entry["thread"]))
	return maxi(began + int(thread.get("wait", 3)), int(thread.get("from_day", 0))) if began > 0 else 0


## The piece due now, or "": whichever has been waiting longest, with its
## colleague on the floor. Not two days running.
static func due(profile: PlayerProfile, present: Callable) -> String:
	if profile.day < int(rule("from_day", 5)):
		return ""
	notice(profile)
	if profile.count(Firsts.DAY) == profile.day:
		return ""
	var last := profile.count(LAST)
	if last > 0 and profile.day - last < int(rule("gap_days", 2)):
		return ""
	var best := ""
	var since := 0
	for id: String in pieces():
		var from := ripe_from(profile, id)
		if from == 0 or from > profile.day or not present.call(str(card(id)["who"])):
			continue
		if best.is_empty() or from < since:
			best = id
			since = from
	return best


## The piece is on its way to the card: it takes the day's "first".
static func queued(profile: PlayerProfile) -> void:
	Firsts.queued(profile)
	profile.set_count(LAST, profile.day)


## What it all goes back to, for the top of the card: "Day 9: You sat down
## on the night bench".
static func because(profile: PlayerProfile, id: String) -> String:
	var entry := card(id)
	var day := profile.count(FROM + str(entry.get("thread", "")))
	if entry.has("needs"):
		day = 0
		for before: String in entry["needs"]:
			day = maxi(day, day_of(profile, before))
	var text := str(entry.get("because", ""))
	return "Day %d: %s" % [day, text[0].to_lower() + text.substr(1)] if day > 0 else text


## What the doctor chose (Feelings.choose has moved trust and flags): grief
## eases a little, and the record keeps it for the diary.
static func chosen(profile: PlayerProfile, id: String, choice_id: String) -> void:
	for choice: Dictionary in card(id).get("choices", []):
		if str(choice.get("id", "")) == choice_id and choice.has("ease"):
			Life.grieve(profile, -int(choice["ease"]))
	Record.note(profile, KIND, {"w": id, "c": choice_id})


## The diary's sentence for the piece that came on a day, or "".
static func diary_line(profile: PlayerProfile, day: int) -> String:
	for entry: Dictionary in Record.of_day(profile, day, KIND):
		var found := str(card(str(entry.get("w", ""))).get("diary", ""))
		if not found.is_empty():
			return found
	return ""


## Every spoken line, for the checks: [{who, text}].
static func every_line() -> Array:
	var found := []
	for id: String in pieces():
		var entry := card(id)
		found.append({"who": str(entry["line"]["say"]), "text": str(entry["line"]["text"])})
		for choice: Dictionary in entry.get("choices", []):
			found.append({"who": str(choice["line"]["say"]), "text": str(choice["line"]["text"])})
	return found

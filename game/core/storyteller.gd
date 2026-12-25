class_name Storyteller
extends RefCounted
## The storyteller (1.48.0, story/storyteller.json): it looks at how the
## last few days have gone, and leans the other way. When the doctor is
## losing, the hospital is kind: fewer ambulances out of nowhere, longer
## breathers, gentler puzzles, and somebody who turns up with a good stool.
## When the doctor is winning it pushes: more trouble, harder puzzles, and
## colleagues with a dare. The player is never told; they just get the week
## they needed. Director (the shift's pacing) and DayHooks (difficulty) ask
## it; its cards come on a MomentCard (WardFeelings), in the day's one place
## for a "first".

const BOOK := "storyteller"
## The record entry for a card that came: {"w": id, "c": choice}.
const KIND := "teller"
const LAST := "teller_day"
## The last day it went badly (for the card when it turns), and the day a
## dare was taken.
const LOW := "teller_low"
const DARED := "teller_dared"
const DARE_FLAG := "teller_dare_"


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func rule(key: String, fallback: Variant = 0) -> Variant:
	return (data().get("rules", {}) as Dictionary).get(key, fallback)


static func cards() -> Dictionary:
	return data().get("cards", {})


static func is_card(id: String) -> bool:
	return cards().has(id)


static func card(id: String) -> Dictionary:
	return cards().get(id, {})


# --- How it's going ---------------------------------------------------------------------

## How the last days have gone, from -100 (losing) to 100 (winning): the
## calls that were right in casualty, the deaths, the codes, and the grief
## still being carried. The day just gone counts most.
static func lean(profile: PlayerProfile) -> int:
	var days := Record.days_before(profile, profile.day - 1, int(rule("days", 3)))
	if days.is_empty():
		return 0
	var weights: Array = rule("weights", [1.0])
	var total := 0.0
	for entry: Dictionary in days:
		var ago := clampi(profile.day - 1 - int(entry.get("d", 0)), 0, weights.size() - 1)
		total += _day_score(profile, entry) * float(weights[ago])
	total += float(rule("grief", 0.0)) * profile.count(Life.GRIEF)
	return clampi(roundi(total), -100, 100)


static func _day_score(profile: PlayerProfile, day: Dictionary) -> float:
	var score := 0.0
	var seen := int(day.get("s", 0))
	if seen >= int(rule("min_seen", 4)):
		score += (float(day.get("r", 0)) / seen - float(rule("sharp", 0.7))) * float(rule("sharp_weight", 90))
	score += int(day.get("x", 0)) * float(rule("death", -16))
	for code: Dictionary in Record.of_day(profile, int(day.get("d", 0)), "code"):
		score += float(rule("saved", 10)) if int(code.get("s", 0)) == 1 else float(rule("lost", -10))
	return score


## "down", "up" or "" (neither).
static func side(profile: PlayerProfile) -> String:
	return side_of(lean(profile))


static func side_of(how: int) -> String:
	if how <= int(rule("down", -25)):
		return "down"
	return "up" if how >= int(rule("up", 25)) else ""


## What a side adds to one of the shift's pacing numbers (Director).
static func shift_for(which: String, key: String) -> int:
	return int(((data().get("director", {}) as Dictionary).get(which, {}) as Dictionary).get(key, 0))


## The day's difficulty weights, leaned (DayHooks.weights_for): what one
## level loses another gets, and none goes under nothing.
static func lean_levels(profile: PlayerProfile, weights: Dictionary) -> Dictionary:
	var moved: Dictionary = (data().get("levels", {}) as Dictionary).get(side(profile), {})
	if moved.is_empty():
		return weights
	var made := weights.duplicate()
	var pot := 0
	for level: String in moved:
		if int(moved[level]) < 0:
			var taken := mini(-int(moved[level]), int(made.get(level, 0)))
			made[level] = int(made.get(level, 0)) - taken
			pot += taken
	var gains := moved.keys().filter(func(level: String) -> bool: return int(moved[level]) > 0)
	for index in gains.size():
		var share := pot if index == gains.size() - 1 else pot / (gains.size() - index)
		made[gains[index]] = int(made.get(gains[index], 0)) + share
		pot -= share
	return made


# --- What it sends -----------------------------------------------------------------------

static func seen(profile: PlayerProfile, id: String) -> bool:
	return profile.count("moment_" + id) > 0


## The card due now, or "": kindness on a bad run, a dare on a good one,
## and one for the day it turned. Each comes once, a few days apart.
static func due(profile: PlayerProfile, present: Callable) -> String:
	if profile.day < int(rule("from_day", 7)):
		return ""
	var which := side(profile)
	if which == "down":
		profile.set_count(LOW, profile.day)
	if profile.count(Firsts.DAY) == profile.day:
		return ""
	var last := profile.count(LAST)
	if last > 0 and profile.day - last < int(rule("gap_days", 4)):
		return ""
	if which == "up" and profile.count(LOW) > 0:
		which = "turn" if not _pick(profile, "turn", present).is_empty() else "up"
	return _pick(profile, which, present) if not which.is_empty() else ""


static func _pick(profile: PlayerProfile, which: String, present: Callable) -> String:
	var best := ""
	var most := -1
	for id: String in cards():
		var entry := card(id)
		if str(entry["side"]) != which or seen(profile, id) or profile.day < int(entry.get("from_day", 0)) \
				or not WardStory.holds(profile, str(entry.get("if", ""))) or not present.call(str(entry["who"])):
			continue
		var roll := absi(("teller|%d|%s" % [profile.count("hospital_seed"), id]).hash()) % 1000
		if roll > most:
			best = id
			most = roll
	return best


static func queued(profile: PlayerProfile) -> void:
	Firsts.queued(profile)
	profile.set_count(LAST, profile.day)


## What the doctor chose (Feelings.choose has moved trust): grief eases, a
## dare begins, and the record keeps it for the diary.
static func chosen(profile: PlayerProfile, id: String, choice_id: String) -> void:
	for choice: Dictionary in card(id).get("choices", []):
		if str(choice.get("id", "")) != choice_id:
			continue
		if choice.has("ease"):
			Life.grieve(profile, -int(choice["ease"]))
		if bool(choice.get("dare", false)):
			profile.set_count(DARED, profile.day)
			profile.set_flag(DARE_FLAG + id)
	if str(card(id).get("side", "")) == "turn":
		profile.set_count(LOW, 0)
	Record.note(profile, KIND, {"w": id, "c": choice_id})


# --- Dares -------------------------------------------------------------------------------

## The dare still open, or "".
static func open_dare(profile: PlayerProfile) -> String:
	for id: String in cards():
		if profile.has_flag(DARE_FLAG + id):
			return id
	return ""


## The day after a dare: whoever made it writes to say how it went. Returns
## the message, or {} when there's nothing to settle.
static func settle(profile: PlayerProfile, minute: int) -> Dictionary:
	var id := open_dare(profile)
	var day := profile.count(DARED)
	if id.is_empty() or day <= 0 or profile.day <= day:
		return {}
	profile.set_flag(DARE_FLAG + id, false)
	var entry := card(id)
	var won := kept(profile, day, entry["check"])
	var who := str(entry["who"])
	profile.add_count("dares_won" if won else "dares_lost", 1)
	if won:
		profile.change_trust(who, 5)
	var item := {"id": "dare%d_%s" % [day, id], "chat": who, "from": who, "name": "",
		"text": str(entry["won" if won else "lost"]), "day": profile.day, "at": minute}
	PhoneBook.keep(profile, item)
	return item


## Whether a day kept to a dare: enough patients seen, a share of them
## right, in bed by a minute, nothing dropped, or home told the truth.
static func kept(profile: PlayerProfile, day: int, check: Dictionary) -> bool:
	var found := Record.of_day(profile, day, "day")
	if found.is_empty():
		return false
	var entry: Dictionary = found[-1]
	var patients := int(entry.get("s", 0))
	if patients < int(check.get("seen", 0)):
		return false
	if check.has("right") and float(entry.get("r", 0)) < float(check["right"]) * patients:
		return false
	if check.has("bed"):
		var bed := int(entry.get("b", -1))
		# Bed after midnight is written as past 24:00 or as an early hour.
		if bed < 12 * 60 or bed > int(check["bed"]):
			return false
	if check.has("clean") and int(entry.get("m", 0)) + int(entry.get("g", 0)) > 0:
		return false
	if check.has("call"):
		return Record.of_day(profile, day, "call").any(func(call: Dictionary) -> bool: return str(call.get("x", "")) == str(check["call"]))
	return true


## The diary's sentence for the card that came on a day, or "".
static func diary_line(profile: PlayerProfile, day: int) -> String:
	for entry: Dictionary in Record.of_day(profile, day, KIND):
		var found := str(card(str(entry.get("w", ""))).get("diary", ""))
		if not found.is_empty():
			return found
	return ""


## Every spoken line, for the checks: [{who, text}].
static func every_line() -> Array:
	var found := []
	for id: String in cards():
		var entry := card(id)
		found.append({"who": str(entry["line"]["say"]), "text": str(entry["line"]["text"])})
		for choice: Dictionary in entry.get("choices", []):
			found.append({"who": str(choice["line"]["say"]), "text": str(choice["line"]["text"])})
	return found

class_name Envelope
extends RefCounted
## Dr. Iyer's envelope (1.29.0, story/envelope.json). On Day 4 she walks
## over with a sealed envelope: what she thinks this doctor will become,
## written from the first three days. Four sentences: patients (Mr. Nair and
## Leela, Day 1), nurses (Grace, Day 1), hands (Rohit's appendix, Day 3) and
## the doctor's own life (bed times and calls home, Days 1-3). The first
## free day as Chief, from Day rules.open_from, she comes back to watch it
## opened: the letter on one card, what really happened (read from the
## career) on the next, and how many she got right. The game never says
## which: the player reads both and compares.

const BOOK := "envelope"
const GIVE := "iyer_envelope"
const OPEN := "iyer_envelope_open"
## The day it was given, the day it was opened, and how many she got right.
const GIVEN := "env_given"
const OPENED := "env_opened"
const RIGHT := "env_right"
## The prediction, kept as flags: env_p_<part>_<what> (Record skips them).
const PREDICTED := "env_p_"
const PARTS := ["patients", "nurses", "hands", "self"]
## The record entry for the day it was opened: {"v": how many right}.
const KIND := "env"
## Bed by this (minutes after midnight the day before) is sensible; later
## than LATE is too little sleep.
const SENSIBLE := 23 * 60
const LATE := 24 * 60 + 30


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func rule(key: String, fallback: Variant = 0) -> Variant:
	return (data().get("rules", {}) as Dictionary).get(key, fallback)


static func is_talk(key: String) -> bool:
	return key in [GIVE, OPEN]


## The talk due today, or "": the envelope given on Day 4 (or the first free
## day after it), opened the first free day as Chief.
static func due(profile: PlayerProfile) -> String:
	var day := profile.day
	if profile.count(GIVEN) <= 0:
		return GIVE if day >= int(rule("give_from", 4)) and day <= int(rule("give_until", 24)) else ""
	if profile.count(OPENED) <= 0 and day >= int(rule("open_from", 28)) and profile.rank_held >= Rank.CHIEF:
		return OPEN
	return ""


## The steps of either talk for this career.
static func steps(profile: PlayerProfile, key: String) -> Array:
	if key == GIVE:
		return (data().get("give", []) as Array).duplicate(true)
	if key != OPEN:
		return []
	var said: Dictionary = data().get("open", {})
	var right := score(profile)
	var found: Array = [said.get("start", {})]
	found.append({"do": "card", "title": str(said.get("letter_title", "")), "text": letter(profile), "time": 6.0})
	found.append({"do": "card", "title": str(said.get("real_title", "")), "text": reality(profile), "time": 6.0})
	var verdicts: Array = said.get("verdict", [])
	if right < verdicts.size():
		found.append(verdicts[right])
	found.append({"choose": (said.get("choose", []) as Array).duplicate(true)})
	return found


## The talk is over: given (with the prediction written down), or opened.
static func done(profile: PlayerProfile, key: String) -> void:
	if key == GIVE and profile.count(GIVEN) <= 0:
		predict(profile)
		profile.set_count(GIVEN, profile.day)
	elif key == OPEN and profile.count(OPENED) <= 0:
		var right := score(profile)
		profile.set_count(OPENED, profile.day)
		profile.set_count(RIGHT, right)
		Record.note(profile, KIND, {"v": right})


# --- The prediction -----------------------------------------------------------------

## Writes down what Dr. Iyer saw in the first three days.
static func predict(profile: PlayerProfile) -> void:
	var guess := {
		"patients": _patients_then(profile),
		"nurses": _nurses_then(profile),
		"hands": _hands_then(profile),
		"self": _self_then(profile),
	}
	for part: String in guess:
		profile.set_flag(PREDICTED + part + "_" + str(guess[part]))


## What she predicted for a part, or "" if nothing is written down.
static func predicted(profile: PlayerProfile, part: String) -> String:
	for what: String in (data().get("letter", {}) as Dictionary).get(part, {}):
		if profile.has_flag(PREDICTED + part + "_" + what):
			return what
	return ""


static func _patients_then(profile: PlayerProfile) -> String:
	var asked := int(profile.has_flag("asked_nair_wait")) + int(profile.has_flag("asked_leela_symptoms"))
	return ["hurry", "mixed", "listen"][asked]


static func _nurses_then(profile: PlayerProfile) -> String:
	var grace := profile.trust("grace")
	if grace >= 54:
		return "warm"
	return "cold" if grace < 50 else "fair"


static func _hands_then(profile: PlayerProfile) -> String:
	if profile.has_flag("op_rohit_won"):
		return "steady"
	return "shaky" if profile.has_flag("op_rohit_failed") else "learning"


static func _self_then(profile: PlayerProfile) -> String:
	return _self(_beds(profile, 1, 3), Record.between(profile, "call", 1, 3).size(), 1)


## Sensible bed times and a call home, late nights and none, or between.
static func _self(beds: Array, calls: int, enough: int) -> String:
	if beds.is_empty():
		return "sometimes"
	var average := _average(beds)
	if average <= SENSIBLE and calls >= enough:
		return "cares"
	if average > LATE or calls == 0:
		return "forgets"
	return "sometimes"


static func _beds(profile: PlayerProfile, from: int, to: int) -> Array:
	var found := []
	for entry: Dictionary in Record.between(profile, "day", from, to):
		var bed := int(entry.get("b", -1))
		if bed > 0:
			found.append(bed)
	return found


static func _average(values: Array) -> int:
	var total := 0
	for value: int in values:
		total += value
	return int(round(float(total) / maxf(1.0, float(values.size()))))


# --- What really happened -----------------------------------------------------------

## How the career really went, part by part, in the letter's words.
static func actual(profile: PlayerProfile) -> Dictionary:
	var seen := profile.count("casualty_seen")
	var share := float(profile.count("casualty_right")) / maxf(1.0, float(seen))
	var patients := "mixed"
	if seen >= 10:
		patients = "listen" if share >= 0.75 else ("hurry" if share < 0.5 else "mixed")
	var nurses_trust := (profile.trust("grace") + profile.trust("priya")) / 2
	var nurses := "warm" if nurses_trust >= 70 else ("cold" if nurses_trust < 50 else "fair")
	var ops := _ops(profile)
	var hands := "none"
	if ops[1] > 0:
		var won := float(ops[0]) / float(ops[1])
		hands = "steady" if won >= 0.7 else ("shaky" if won < 0.4 else "learning")
	var from := maxi(4, profile.day - 14)
	var own := _self(_beds(profile, from, profile.day), Record.between(profile, "call", from, profile.day).size(), 2)
	return {"patients": patients, "nurses": nurses, "hands": hands, "self": own}


## [won, all] for the operations since Day 3.
static func _ops(profile: PlayerProfile) -> Array:
	var all := Record.between(profile, "op", 4, profile.day)
	var won := all.filter(func(entry: Dictionary) -> bool: return str(entry.get("w", "")) == "won").size()
	return [won, all.size()]


## How many of the four came true (no operations counts as "still learning").
static func score(profile: PlayerProfile) -> int:
	var real := actual(profile)
	var right := 0
	for part: String in PARTS:
		var said := predicted(profile, part)
		var was := str(real[part])
		if was == "none":
			was = "learning"
		if not said.is_empty() and said == was:
			right += 1
	return right


## The letter as she wrote it.
static func letter(profile: PlayerProfile) -> String:
	var book: Dictionary = data().get("letter", {})
	var lines := PackedStringArray()
	for part: String in PARTS:
		var said := predicted(profile, part)
		if said.is_empty():
			said = {"patients": "mixed", "nurses": "fair", "hands": "learning", "self": "sometimes"}[part]
		lines.append(str((book.get(part, {}) as Dictionary).get(said, "")))
	lines.append(str(book.get("sign", "")))
	return " ".join(lines)


## What really happened, with the numbers.
static func reality(profile: PlayerProfile) -> String:
	var book: Dictionary = data().get("real", {})
	var real := actual(profile)
	var ops := _ops(profile)
	var from := maxi(4, profile.day - 14)
	var beds := _beds(profile, from, profile.day)
	var calls := Record.between(profile, "call", from, profile.day).size()
	var words := {
		"seen": profile.count("casualty_seen"), "right": profile.count("casualty_right"),
		"won": ops[0], "ops": ops[1],
		"bed": Life.clock(_average(beds)) if not beds.is_empty() else "who knows when",
		"calls": "once" if calls == 1 else ("never" if calls == 0 else "%d times" % calls),
	}
	var lines := PackedStringArray()
	for part: String in PARTS:
		lines.append(str((book.get(part, {}) as Dictionary).get(str(real[part]), "")).format(words))
	lines.append(str(book.get("score", "")).format({"right": ["none of them", "one", "two", "three", "all four"][score(profile)]}))
	return " ".join(lines)


## The diary's sentence for the day it was opened, or "".
static func diary_line(profile: PlayerProfile, day: int) -> String:
	for entry: Dictionary in Record.of_day(profile, day, KIND):
		var pool: Array = data().get("diary", [])
		var right := clampi(int(entry.get("v", 0)), 0, pool.size() - 1)
		return str(pool[right]) if not pool.is_empty() else ""
	return ""


## Every spoken line, for the voice checks: [{who, text}].
static func every_line() -> Array:
	var found := []
	var walk := func(item: Variant, again: Callable) -> void:
		if item is Dictionary:
			var line: Dictionary = item
			if line.has("say") and line.has("text"):
				found.append({"who": str(line["say"]), "text": str(line["text"])})
			for value: Variant in line.values():
				again.call(value, again)
		elif item is Array:
			for value: Variant in item:
				again.call(value, again)
	walk.call(data().get("give", []), walk)
	walk.call(data().get("open", {}), walk)
	return found

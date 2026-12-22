class_name Goals
extends RefCounted
## A goal the Chief picks each month (1.33.0, story/goals.json). A Chief's
## month is the rival race's stretch (Rival.stretch_start, ten days). From
## Day 38 Dr. Iyer's morning rounds on the month's first day end with the
## pick: three goals, offered by what the hospital needs most (money low:
## the cath lab; a death-heavy month: nobody lost; Varun's month: beat
## him). The goal is settled the next month's first morning: made or
## missed, its reward, a City Times front page (Headline), Dr. Iyer's word
## on it (once a career for each), and a line in the diary.
##
## Everything is kept in the career's counters, so a day played over starts
## from the morning's own numbers:
##   goal_from   the first day of the month the goal belongs to
##   goal_kind   the goal's place in "order", plus one (0: none picked)
##   goal_run / goal_best   days in a row without a death (nobody lost)
##   goal_low    the lowest staff at a day's end (keep the nurses)
##   goal_money  money at the last day's end (the cath lab)
##   goal_b_<counter>   a counter as it stood when the month began

const BOOK := "goals"
const TALK := "goal_morning"
## The talk whose end the pick is added to.
const MORNING := "rounds_morning"
const PICK := "goal_pick_"
const KIND := "goal"
const MADE := "goals_made"
const MISSED := "goals_missed"
## The counters a goal counts from the month's start.
const COUNTED := {"codes": "codes_saved", "home": Life.CALLS}


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func first_day() -> int:
	return int(data().get("from", 38))


static func ids() -> Array:
	return data().get("order", [])


static func goal(id: String) -> Dictionary:
	return (data().get("goals", {}) as Dictionary).get(id, {})


## True once the Chief's goals have begun.
static func running(profile: PlayerProfile, day: int) -> bool:
	return day >= first_day() and day > DayHooks.LAST_STORY_DAY and not Endings.career_over(profile)


static func month_start(day: int) -> int:
	return Rival.stretch_start(day)


static func month_end(day: int) -> int:
	return Rival.stretch_end(day)


## True on the morning the pick is offered: a month's first day.
static func picking_today(profile: PlayerProfile, day: int) -> bool:
	return running(profile, day) and month_start(day) == day and current(profile).is_empty()


## The goal being chased this month, or "". A pick made in the morning talk
## (a flag) is taken up here.
static func current(profile: PlayerProfile) -> String:
	if profile.count("goal_from") != month_start(profile.day):
		return ""
	var kind := profile.count("goal_kind")
	if kind <= 0:
		for id: String in ids():
			if profile.has_flag(PICK + id):
				_adopt(profile, id)
				return id
		return ""
	var order := ids()
	return str(order[kind - 1]) if kind - 1 < order.size() else ""


static func _adopt(profile: PlayerProfile, id: String) -> void:
	for other: String in ids():
		profile.set_flag(PICK + other, false)
	profile.set_count("goal_kind", ids().find(id) + 1)
	profile.set_count("goal_run", 0)
	profile.set_count("goal_best", 0)
	profile.set_count("goal_low", Standing.value(profile, "staff"))
	profile.set_count("goal_money", Standing.value(profile, "money"))
	for key: String in COUNTED:
		profile.set_count("goal_b_" + key, profile.count(str(COUNTED[key])))
	Record.note(profile, "goal_set", {"w": id})


# --- The morning ---------------------------------------------------------------------

## Before the Chief's morning moves the meters: what yesterday left, if
## yesterday was a day of the goal's month.
static func before_morning(profile: PlayerProfile) -> void:
	var day := profile.day
	var from := profile.count("goal_from")
	var id := _held(profile)
	if id.is_empty() or day - 1 < from or day - 1 > month_end(from):
		return
	profile.set_count("goal_low", mini(profile.count("goal_low"), Standing.value(profile, "staff")))
	profile.set_count("goal_money", Standing.value(profile, "money"))
	if id == "quiet_week":
		var lost := deaths_on(profile, day - 1)
		var run := 0 if lost > 0 else profile.count("goal_run") + 1
		profile.set_count("goal_run", run)
		profile.set_count("goal_best", maxi(run, profile.count("goal_best")))


## The deaths of a day that someone could have prevented.
static func deaths_on(profile: PlayerProfile, day: int) -> int:
	var count := 0
	for entry: Dictionary in Record.of_day(profile, day, "death"):
		if str(entry.get("x", "")) != "nobody":
			count += 1
	return count


## After the rival race has settled its month: last month's goal settled,
## and this month's begun (picked later, in the morning talk).
static func begin_day(profile: PlayerProfile) -> void:
	var day := profile.day
	if not running(profile, day):
		return
	var start := month_start(day)
	var from := profile.count("goal_from")
	if from == start:
		return
	var id := _held(profile)
	if not id.is_empty() and from < start:
		_settle(profile, id, from)
	profile.set_count("goal_from", start)
	profile.set_count("goal_kind", 0)


## The goal kept in the counters, whatever month it belongs to.
static func _held(profile: PlayerProfile) -> String:
	var kind := profile.count("goal_kind")
	var order := ids()
	return str(order[kind - 1]) if kind > 0 and kind - 1 < order.size() else ""


static func _settle(profile: PlayerProfile, id: String, from: int) -> void:
	var made := reached(profile, id, from)
	profile.add_count(MADE if made else MISSED, 1)
	Record.note(profile, KIND, {"w": id, "x": "made" if made else "missed", "b": from})
	if not made:
		return
	var reward: Dictionary = goal(id).get("reward", {})
	if reward.has("standing") and Standing.started(profile):
		Standing.change(profile, reward["standing"])
	if reward.has("xp"):
		profile.total_xp += int(reward["xp"])
	if reward.has("grief"):
		Life.grieve(profile, int(reward["grief"]))
	if reward.has("flag"):
		profile.set_flag(str(reward["flag"]))


## How far the goal has got, as a number to set against its need.
static func progress(profile: PlayerProfile, id: String) -> int:
	match id:
		"quiet_week":
			return profile.count("goal_best")
		"cath_lab":
			return profile.count("goal_money") if profile.day > profile.count("goal_from") else Standing.value(profile, "money")
		"careplus":
			return Rival.lead(profile, profile.day)
		"nurses":
			return mini(profile.count("goal_low"), Standing.value(profile, "staff"))
		"theatre":
			return _ops(profile, profile.count("goal_from"), "won")
		"codes", "home":
			return maxi(0, profile.count(str(COUNTED[id])) - profile.count("goal_b_" + id))
	return 0


## True when the month that began on from reached the goal (read on the
## next month's first morning).
static func reached(profile: PlayerProfile, id: String, from: int) -> bool:
	var need := int(goal(id).get("need", 1))
	match id:
		"careplus":
			for entry: Dictionary in Record.between(profile, "prize", profile.day, profile.day):
				if int(entry.get("b", -1)) == from:
					return str(entry.get("x", "")) == "you"
			return false
		"theatre":
			return _ops(profile, from, "won") >= need and _ops(profile, from, "failed") == 0
		"nurses":
			return profile.count("goal_low") >= need
		"cath_lab":
			return profile.count("goal_money") >= need
	return progress(profile, id) >= need


static func _ops(profile: PlayerProfile, from: int, outcome: String) -> int:
	return Record.between(profile, "op", from, month_end(from)).filter(func(entry: Dictionary) -> bool:
		return str(entry.get("w", "")) == outcome).size()


# --- The pick --------------------------------------------------------------------------

## The three goals offered this month: the hospital's needs first, then the
## career's own order; never the goal just chased.
static func offered(profile: PlayerProfile, day: int) -> Array:
	var last := ""
	var kept := Record.last(profile, KIND)
	if not kept.is_empty():
		last = str(kept.get("w", ""))
	var scored: Array = []
	var dice := SeededRandom.new(absi(hash("%s|goals|%d" % [profile.name, day])) % 1000003 + 1)
	for id: String in ids():
		if id == last:
			continue
		scored.append([_need(profile, id, day) + dice.next_float() * 0.5, id])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var found: Array = []
	for pair: Array in scored.slice(0, int(data().get("offer", 3))):
		found.append(str(pair[1]))
	return found


## How much the hospital needs a goal this month (higher: offered first).
static func _need(profile: PlayerProfile, id: String, day: int) -> float:
	var before := month_start(day) - 1
	var from := month_start(before)
	match id:
		"quiet_week":
			var lost := 0
			for entry: Dictionary in Record.between(profile, "death", from, before):
				if str(entry.get("x", "")) != "nobody":
					lost += 1
			return 1.0 + 0.3 * float(lost)
		"cath_lab":
			return 2.0 if Standing.value(profile, "money") < Standing.MIDDLE else 0.5
		"careplus":
			return 1.8 if profile.count("rival_lost") > profile.count("rival_won") else 0.8
		"nurses":
			return 2.0 if Standing.value(profile, "staff") < Standing.MIDDLE else 0.6
		"theatre":
			return 1.0 + 0.5 * float(_ops(profile, from, "failed"))
		"codes":
			return 0.9
		"home":
			return 1.6 if Life.days_without_home(profile, day) > 3 else 0.7
	return 0.0


static func is_talk(key: String) -> bool:
	return key == TALK


## The morning talk on a month's first day: the rounds, last month's goal
## in Dr. Iyer's words, then the pick.
static func steps(profile: PlayerProfile) -> Array:
	var made: Array = StoryBook.conversation("chief", MORNING).duplicate(true)
	var last := Record.last(profile, KIND)
	if not last.is_empty() and int(last.get("d", -1)) == profile.day:
		var said: Variant = goal(str(last.get("w", ""))).get("made" if str(last.get("x", "")) == "made" else "missed")
		if typeof(said) == TYPE_DICTIONARY:
			made.append((said as Dictionary).duplicate())
	var asks: Array = []
	for line: Dictionary in data().get("ask", []):
		asks.append([line.duplicate()])
	made.append({"one_of": asks, "else": [(data().get("ask_again", {}) as Dictionary).duplicate()]})
	var options: Array = []
	for id: String in offered(profile, profile.day):
		var entry := goal(id)
		options.append({"tone": str(entry["tone"]), "text": str(entry["text"]), "flag": PICK + id,
			"then": [(entry["picked"] as Dictionary).duplicate()]})
	made.append({"choose": options})
	return made


# --- What the day says ------------------------------------------------------------------

## The end-of-day card's word on the goal: "Goal: Nobody lost · 3 of 7 days".
static func line(profile: PlayerProfile) -> String:
	var id := current(profile)
	if id.is_empty():
		return ""
	var entry := goal(id)
	var need := int(entry.get("need", 1))
	var got := progress(profile, id)
	var left := month_end(profile.day) - profile.day
	var tail := " · last day" if left == 0 else (" · 1 day left" if left == 1 else " · %d days left" % left)
	match id:
		"quiet_week":
			return "Goal: nobody lost · best run %d of %d days%s" % [mini(got, need), need, tail]
		"cath_lab":
			return "Goal: the cath lab · money %d of %d%s" % [got, need, tail]
		"careplus":
			return "Goal: beat Varun · %s%s" % ["ahead by %d" % got if got > 0 else ("level" if got == 0 else "behind by %d" % -got), tail]
		"nurses":
			return "Goal: keep the nurses · lowest staff %d, need %d%s" % [got, need, tail]
		"theatre":
			var lost := _ops(profile, profile.count("goal_from"), "failed")
			return "Goal: clean theatre · %d of %d won%s%s" % [mini(got, need), need, " · one lost" if lost > 0 else "", tail]
		"codes":
			return "Goal: bring them back · %d of %d%s" % [mini(got, need), need, tail]
		"home":
			return "Goal: call home · %d of %d evenings%s" % [mini(got, need), need, tail]
	return ""


## The front page the morning a goal is settled: [pool] (made: the goal's
## own; missed: the paper's shrug).
static func headline(profile: PlayerProfile, day: int) -> Array:
	for entry: Dictionary in Record.of_day(profile, day, KIND):
		return ["goal_" + str(entry.get("w", ""))] if str(entry.get("x", "")) == "made" else ["goal_missed"]
	return []


## The diary's word on a goal settled this morning.
static func diary_line(profile: PlayerProfile, day: int) -> String:
	for entry: Dictionary in Record.of_day(profile, day, KIND):
		var made := str(entry.get("x", "")) == "made"
		return Diary.pick(profile, "goal_made" if made else "goal_missed",
			{"goal": str(goal(str(entry.get("w", ""))).get("diary", ""))})
	return ""

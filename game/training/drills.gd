class_name Drills
extends RefCounted
## Short practice drills between days. From the end of Day 3 to the start
## of Day 28, the doctor stops in the skills lab between one day and the
## next for one station: a true story from medicine, one go at the task,
## and free XP just for turning up (more for stars and for a new best).
## The six stations come round in turn, so each one is practised about
## every six days, and the XP grows with the doctor's rank. A drill can be
## skipped, and the day after it starts either way.
##
## The history station brings a new practice patient each time it comes
## round (HISTORY_CASES in story/cases.json), so Day 2's patient never
## repeats.

## The first drill comes before Day 4, the last before Day 28.
const FIRST_BEFORE := 4
const LAST_BEFORE := 28
## The stations, in the order they come round (Day 4 first).
const ORDER := ["monitor", "iv", "history", "stitch", "instruments", "scrub"]
## The history drill's practice patients, in the order they are met.
const HISTORY_CASES := ["drill_hernia", "drill_gallstones", "drill_hip", "drill_stone"]
## Set on the save while a drill waits before the day starts.
const FLAG := "drill_due"
## XP for turning up, for each star, and for beating your best.
const TURN_UP_XP := 25
const STAR_XP := 10
const BEST_XP := 15
## Each rank adds this much again (an Intern gets the plain amount, a Head
## of Department three times it).
const RANK_STEP := 0.5


## The station practised before a day, or "" when no drill comes before it.
static func before_day(day: int) -> String:
	if day < FIRST_BEFORE or day > LAST_BEFORE:
		return ""
	return str(ORDER[(day - FIRST_BEFORE) % ORDER.size()])


## True when a drill waits between the end of one day and the next.
static func due_before(day: int) -> bool:
	return not before_day(day).is_empty()


## How many times the station has come round by this drill (Day 2's own
## training counts as the first visit).
static func visit(day: int) -> int:
	return 1 + (day - FIRST_BEFORE) / ORDER.size()


## The true story told before the drill on a day.
static func fact_for(day: int) -> String:
	return TrainingFacts.fact(before_day(day), visit(day))


## The practice patient for the history drill before a day.
static func history_case(day: int) -> String:
	return str(HISTORY_CASES[(visit(day) - 1) % HISTORY_CASES.size()])


## The XP a drill gives: for turning up, for each star and for a new best,
## more for each rank.
static func xp(rank: int, stars: int, new_best: bool) -> int:
	var plain := TURN_UP_XP + STAR_XP * clampi(stars, 0, 3) + (BEST_XP if new_best else 0)
	return int(roundf(plain * (1.0 + RANK_STEP * maxi(0, rank))))


## The most a drill can give at a rank (three stars and a new best).
static func best_xp(rank: int) -> int:
	return xp(rank, 3, true)


## A seed for the drill's task, the same until the day is played again.
static func seed_for(profile: PlayerProfile, day: int) -> int:
	return absi(hash("%s|drill|%d|%s" % [profile.name, day, before_day(day)])) % 1000003 + 1


## Who runs a station's drill.
static func trainer_of(station: String) -> String:
	return str(TrainingTask.TRAINERS.get(station, "iyer"))


## What the trainer says as the drill's card opens before a day
## (story/facts.json). Each trainer has one opener for each drill they run,
## said in turn, so none is heard twice; "" if they run out.
static func opener(station: String, day: int) -> String:
	var openers: Variant = StoryBook.chapter("facts").get("openers", {})
	if typeof(openers) != TYPE_DICTIONARY:
		return ""
	var told: Variant = openers.get(trainer_of(station), [])
	var turn := trainer_turn(day)
	return str(told[turn]) if told is Array and turn < (told as Array).size() else ""


## How many drills the trainer of the drill before a day has already run.
static func trainer_turn(day: int) -> int:
	var trainer := trainer_of(before_day(day))
	var turn := 0
	for earlier in range(FIRST_BEFORE, day):
		turn += int(trainer_of(before_day(earlier)) == trainer)
	return turn


# --- Review and teaching drills (1.32) ------------------------------------------

## The week's worst case comes back as a review with Dr. Iyer before every
## seventh day from Day 8 (Days 8, 15, 22, 29 and on, for as long as the
## career lasts), when a plan that week was wrong.
const REVIEW_FROM := 8
const REVIEW_EVERY := 7
## How bad an outcome after a wrong plan was: the worst one comes back.
const WORST := {"died": 4, "harmed": 3, "back": 2, "worse": 1, "fine": 0}
## Zoya's lessons, one before every seventh day from Day 18, taught by the
## doctor on the plastic patient (story/teach.json).
const TEACH_FROM := 18
const TEACH_EVERY := 7


## What waits in the lab before a day: {"kind": "station", "station"},
## {"kind": "review", "station": "history", "trainer": "iyer", "case"},
## {"kind": "teach", "station": "monitor", "trainer": "zoya", "lesson"}, or
## {} when nothing does. A review or a lesson takes the place of that
## day's station.
static func planned(profile: PlayerProfile, day: int) -> Dictionary:
	var lesson := lesson_before(day)
	if not lesson.is_empty():
		return {"kind": "teach", "station": "monitor", "trainer": "zoya", "lesson": lesson}
	if profile != null and day >= REVIEW_FROM and (day - REVIEW_FROM) % REVIEW_EVERY == 0:
		var worst := worst_case(profile, day)
		if not worst.is_empty():
			return {"kind": "review", "station": "history", "trainer": "iyer", "case": worst}
	var station := before_day(day)
	if station.is_empty():
		return {}
	return {"kind": "station", "station": station}


## The lesson Zoya asks for before a day, or "".
static func lesson_before(day: int) -> String:
	if day < TEACH_FROM or (day - TEACH_FROM) % TEACH_EVERY != 0:
		return ""
	var order: Array = StoryBook.chapter("teach").get("order", [])
	var turn := (day - TEACH_FROM) / TEACH_EVERY
	return str(order[turn]) if turn < order.size() else ""


## The worst case of the seven days before a day whose plan was wrong (a
## death first, then harm, a return, a turn for the worse, and plain luck),
## or {}. The latest one wins a tie.
static func worst_case(profile: PlayerProfile, day: int) -> Dictionary:
	var worst := {}
	var worst_mark := -1
	for entry: Dictionary in profile.patients:
		var on := int(entry.get("day", 0))
		if on < day - REVIEW_EVERY or on >= day or not wrong_plan(entry):
			continue
		var mark := int(WORST.get(str(entry.get("outcome", "")), -1))
		if mark >= worst_mark:
			worst_mark = mark
			worst = entry
	return worst


## True when a remembered patient was given one of the wrong plans.
static func wrong_plan(entry: Dictionary) -> bool:
	var plan := int(entry.get("plan", -1))
	var plans: Array = Conditions.get_condition(str(entry.get("condition", ""))).get("plans", [])
	if plan < 0 or plan >= plans.size():
		return false
	return not bool((plans[plan] as Dictionary).get("right", false))

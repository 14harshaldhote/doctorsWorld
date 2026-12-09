class_name CricketNights
extends RefCounted
## When there's cricket in the car park after a shift, who bowls, who
## fields, and what gets said (physics part 2; the words are in
## story/physics.json under "cricket"). From Day 6, on an evening that isn't
## a party, about one evening in three; the first such evening always has
## it. It's on the canteen's list like chai: forty-five minutes, once a
## night.
##
## Counted in the profile: "cricket_played", "cricket_won", and
## "cricket_ms_car" (the last day the ball hit the Medical Superintendent's
## car, which he notices the next morning).

const FROM_DAY := 6
const EVERY := 3
const PLAYED := "cricket_played"
const WON := "cricket_won"
const MS_CAR := "cricket_ms_car"
const BOWLERS := ["tom", "bablu", "varun"]
## Who fields, in order; the bowler is never also fielding. Ganesh and Irfan
## are the ward boys and Bablu the porter: no cast looks of their own.
const CREW := ["tom", "bablu", "ganesh", "irfan", "priya"]
const NAMES := {"bablu": "Bablu", "ganesh": "Ganesh", "irfan": "Irfan", "varun": "Varun"}
## Who the story lines are noted as said by (for the no-repeat rule).
const SAYS := "cricket"


static func lines() -> Dictionary:
	return (StoryBook.chapter("physics").get("cricket", {}) as Dictionary)


static func _roll(profile: PlayerProfile, what: String) -> int:
	return absi(("%d|cricket|%s" % [ShiftDay.hospital_seed(profile), what]).hash())


## True when there's a game on in the car park the evening after a day.
static func on(profile: PlayerProfile, day: int) -> bool:
	if day < FROM_DAY or not Life.has_evening(day) or not Life.party_on(profile, day).is_empty():
		return false
	if profile.count(PLAYED) == 0:
		return true
	return _roll(profile, "on|%d" % day) % EVERY == 0


static func bowler(profile: PlayerProfile, day: int) -> String:
	return str(BOWLERS[_roll(profile, "bowler|%d" % day) % BOWLERS.size()])


static func fielders(bowling: String) -> Array:
	return CREW.filter(func(id: String) -> bool: return id != bowling).slice(0, 4)


static func seed_for(profile: PlayerProfile, day: int) -> int:
	return _roll(profile, "match|%d" % day) % 1000003 + 1


## Someone's name for the calls: "Tom", "Priya", "Bablu".
static func name_of(id: String) -> String:
	if NAMES.has(id):
		return str(NAMES[id])
	return Life.short_name(id)


## The line on the canteen's list.
static func row(bowling: String) -> Dictionary:
	var words := lines()
	return {"title": str(words.get("row_title", "Car-park cricket")),
		"sub": str((words.get("rows", {}) as Dictionary).get(bowling, ""))}


## Tonight's opening line: a fresh one for this bowler, else the plain one.
static func intro(profile: PlayerProfile, bowling: String, target: int) -> String:
	var words := lines()
	var told := profile.fresh_telling(SAYS, (words.get("intros", {}) as Dictionary).get(bowling, []))
	if told.is_empty():
		told = str(words.get("intro_again", "{bowler} to bowl. {target} to win off six."))
	return fill(told, bowling, "", target)


## The call for something that happened on a ball (these may come round
## again, like a scoreboard's), told in turn by how many balls there have
## been.
static func call_out(kind: String, turn: int, bowling: String, by: String = "") -> String:
	var calls: Array = (lines().get("calls", {}) as Dictionary).get(kind, [])
	if calls.is_empty():
		return ""
	return fill(str(calls[absi(turn) % calls.size()]), bowling, by, 0)


## How it ended: a fresh story line, else the short one.
static func ending(profile: PlayerProfile, won: bool, bowling: String) -> String:
	var words := lines()
	var told := profile.fresh_telling(SAYS, words.get("won" if won else "lost", []))
	if told.is_empty():
		told = str(words.get("won_again" if won else "lost_again", ""))
	return fill(told, bowling, "", 0)


static func fill(text: String, bowling: String, by: String, target: int) -> String:
	return text.replace("{bowler}", name_of(bowling)).replace("{by}", name_of(by) if not by.is_empty() else "Someone") \
		.replace("{target}", str(target))


## After the evening: what's counted, and whether the MS's car got it.
static func played(profile: PlayerProfile, day: int, innings: CricketMatch) -> void:
	profile.add_count(PLAYED, 1)
	if innings.result == "won":
		profile.add_count(WON, 1)
	if "ms_car" in innings.cars_hit:
		profile.set_count(MS_CAR, day)


## The morning after the ball hit the MS's car: what's being said (once
## each in a career; after that, the MS has given up asking).
static func morning(profile: PlayerProfile) -> String:
	if profile.count(MS_CAR) <= 0 or profile.count(MS_CAR) != profile.day - 1:
		return ""
	return profile.fresh_telling(SAYS, lines().get("ms_car_morning", []))

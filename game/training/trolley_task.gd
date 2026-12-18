class_name TrolleyTask
extends TrainingTask
## A trolley run (stage 30, physics): Bablu the porter is on his chai break
## and the patient can't wait, so the doctor pushes the trolley up the
## corridor to the lift, with Priya running alongside on the drip. Hold to
## push, slide sideways to steer, pull back or let go to dig your heels in.
##
## The trolley is heavy. It takes a moment to get going and a moment more to
## stop, and it drifts wide when you turn at speed (on a wet floor it drifts
## a lot). People step out of doors, relatives dawdle, a drip stand waits by
## the wall, and one wheel has a mind of its own, as every casualty
## trolley's does.
##
## The corridor runs along +y from casualty's doors (0) to the lift
## (LENGTH); x is across it, + to the doctor's right, the walls at +-HALF.
## Everything steps in fixed slices of time, so the same touches always give
## the same run, on every device and in tests. Metres and seconds.
##
## Priya's call-outs are fixed lines in LINES, each recorded whole; like an
## operation's steps they may come again on another run.
##
## The day shapes the run (1.32, day_shape): a power cut leaves the corridor
## lit by phone torches, a crowd or a TV crew fills it, a porters' strike
## empties it of everyone but the strikers, and a night shift has the
## watchman asleep on his feet. Priya's first words say which.

const STEP := 1.0 / 120.0
const LENGTH := 44.0
const HALF := 1.35
## The trolley: half its width and length, and the three circles along it
## that stand for it when it touches something (local y forward).
const TROLLEY_HALF := Vector2(0.38, 1.0)
const BODY := [0.62, 0.0, -0.62]
const BODY_R := 0.4
## Running pace: speeding up while pushed, top speed, how hard the heels
## stop it, and drag.
const PUSH := 2.7
const TOP := 5.0
const HEELS := 2.6
const DRAG := 0.05
## Turning: radians a second at full steer once rolling; how fast the way
## it moves swings round to the way it points (lower drifts more).
const TURN := 1.5
const GRIP := 3.4
const WET_GRIP := 0.55
const MOST_TURN := 1.1
## The wonky wheel: a slow pull to one side, then the other.
const WOBBLE := 0.14
## Bounce off things (0 dead, 1 rubber), and speed kept after hitting a
## person (soft, and you stop for them) or a thing.
const BOUNCE := 0.18
const KEPT_PERSON := 0.55
const KEPT_THING := 0.8
## A touch counts as a bump over this speed into it; a person is knocked
## off their feet over HARD.
const BUMP_FROM := 0.35
const HARD := 2.6
const WALL_FROM := 1.0
## Against a wall: speed lost a second while scraping along it, and how fast
## the wall turns the trolley straight (radians a second).
const SCRAPE := 1.6
const ALIGN := 0.9
const WALL_AGAIN := 0.8
## Stop with the trolley's front this close to the lift, slower than
## STOPPED; hitting the lift doors faster than RAMMED is noticed.
const STOP_ZONE := 3.2
const STOPPED := 0.6
const RAMMED := 1.6
## The doors along the way: swing doors that leave a gap of +-DOOR_HALF.
const DOORS := [13.0, 29.0]
const DOOR_HALF := 1.0
const POST_R := 0.2
## Nobody waits or parks this close to a pair of doors.
const CLEAR_OF_DOORS := 2.2
const SPACING := 3.2
const LAST_SPOT := LENGTH - 8.0
## Seconds a fair run takes (Bablu's time), and when a porter is sent anyway.
const PAR := 16.0
const GIVE_UP := 60.0
## Points off for each bump, by what was bumped (out of CARE), and more for
## knocking someone off their feet.
const COST := {"person": 15, "thing": 10, "wall": 5, "rammed": 12}
const DOWN_COST := 10
const CARE := 50
## How long a bumped person stands rubbing their arm.
const STUNNED := 1.6
## Standing still this long mid-run gets Priya's nudge.
const DAWDLE := 3.0
## People step aside for a trolley that comes at them slower than HEARD_UNDER
## from within HEAR metres (Priya is shouting), after REACT seconds, to
## ASIDE_X from the middle; bumped people do it too, once they've rubbed
## their arm.
const HEAR := 4.0
const HEARD_UNDER := 2.2
const REACT := 0.55
const ASIDE_X := 1.0
const ASIDE_SPEED := 1.1

const LINES := {
	"start": "Bablu's on his chai break. Again. You take the head end, I've got the drip. Go, go!",
	"crosser_left": "Left! Someone's coming out on the left!",
	"crosser_right": "Right! Coming out of that door, right side!",
	"dawdler": "Side, please! Side! Stretcher coming through!",
	"pair": "Sorry, emergency! Talk later, please!",
	"drip": "Mind the drip stand!",
	"wheelchair": "Wheelchair! Go round it!",
	"wet": "Wet floor! Easy, easy, it'll slide!",
	"doors": "Doors! Hit them straight!",
	"bump_person": "Sorry! So sorry! Doctor, people are not speed breakers.",
	"bump_down": "Uncle's down. He's fine. He's already filming us.",
	"bump_down_her": "Aunty's down. She's fine. She's already filming us.",
	"bump_thing": "That's coming out of someone's salary. Probably yours.",
	"wall": "The walls are not brakes, Doctor.",
	"wobble": "That wheel's been like that since 2009. Nobody fixes it.",
	"stopped": "Doctor, we have to move. Now!",
	"stuck": "We're stuck on it. Steer round, Doctor, round!",
	"lift": "Lift's coming up. Slow down, slow, slow!",
	"rammed": "That's one way to call a lift.",
	"quick": "Made it. Bablu is going to be personally offended.",
	"ok": "We're here. Not pretty, but here.",
	"slow": "Theatre's been waiting. They noticed. Everyone noticed.",
	"timeout": "Bablu's back from chai. He's taking over. Don't look at him.",
	"start_dark": "Power's out, so the lift's on the generator. If the generator holds. Phone torches up, Doctor. Go!",
	"start_crowd": "Half the town is in the corridor today, and one of them has a camera. Push, and smile for the news!",
	"start_strike": "No porters today. They're on strike, and honestly, fair. It's you and me, Doctor. Push!",
	"start_night": "Three in the morning and we're racing a trolley. My mother thinks I have a desk job. Go!",
	"start_rains": "Half the city walked the rain in on their chappals. The floor's a river. Go, but go careful!",
}
## The day's shapes, and who dawdles in the corridor on each.
const SHAPES := ["dark", "crowd", "strike", "night"]
const SHAPE_DAWDLERS := {
	"dark": [["An aunty with a phone torch", "f", 50], ["A ward boy with a phone torch", "m", 26]],
	"crowd": [["A cameraman, walking backwards", "m", 33], ["A reporter, doing her piece to camera", "f", 29]],
	"strike": [["A porter on strike, with a placard", "m", 45], ["A porter on strike, with his tiffin", "m", 52]],
	"night": [["The night watchman, half asleep", "m", 63], ["An uncle looking for the toilet", "m", 70]],
}
## Who steps out of a door, and who dawdles: [what Priya's notes call them,
## sex, age].
const CROSSERS := [["A ward boy with a file", "m", 24], ["A man with his X-ray", "m", 41],
	["A lady looking for the lab", "f", 46], ["A student, on her phone", "f", 21]]
const DAWDLERS := [["An uncle with a tiffin", "m", 58], ["An aunty on a video call", "f", 52]]
## Where the run ends, by where the patient is going.
const ENDS := {"theatre": "the lift to theatre", "icu": "the lift to intensive care", "cath": "the cath lab"}

## Where the trolley's middle is, which way it points (radians, 0 straight
## up the corridor, + to the right) and how it's moving.
var at := Vector2(0, 1.4)
var heading := 0.0
var velocity := Vector2.ZERO
var pushing := false
## -1 (left) to 1 (right).
var steering := 0.0
## What's in the corridor: {kind, at, r, state, v, trigger, side, hit,
## stun, phase, x0, label, feels}. kind: crosser, dawdler, pair, drip,
## wheelchair, sign, post. state: wait, walk, stunned, down, gone, still,
## knocked.
var obstacles: Array[Dictionary] = []
## Stretches of wet floor: Vector2(from y, to y).
var wet: Array[Vector2] = []
## Each bump: {kind ("person", "thing", "wall", "rammed"), what, at (seconds), speed}.
var bumps: Array[Dictionary] = []
var arrived := false
var timed_out := false
var rammed := false
## What the doctor knocked down this run (people off their feet).
var knocked_down := 0
## The last call-out's key.
var said := ""
## Where the patient is going ("theatre", "icu", "cath").
var going := "theatre"
## The patient is a woman (for the screen's words).
var her := false
## In the rains (Monsoon): one patch of the floor is always wet.
var rains := false
## What the day has done to the corridor: "dark" (a power cut), "crowd"
## (a crowd or a TV crew), "strike" (the porters' strike), "night" (a night
## shift), or "" for an ordinary day.
var shape := ""
## 0 to 100 at the end.
var final_score := 0
var _left := 0.0
var _rng: SeededRandom
var _wobble_phase := 0.0
var _last_wall := -10.0
var _still_for := 0.0
var _stuck_for := 0.0
var _told := {}
var _clock := 0.0


func _init(with_seed: int = 1, destination: String = "theatre", is_her: bool = false, hard: int = 1,
		in_the_rains: bool = false, day_shape: String = "") -> void:
	id = "run"
	going = destination if ENDS.has(destination) else "theatre"
	her = is_her
	rains = in_the_rains
	shape = day_shape if day_shape in SHAPES else ""
	_rng = SeededRandom.new(absi(with_seed) % 1000003 + 11)
	_wobble_phase = _rng.range_float(0.0, TAU)
	# A crowd fills the corridor; a strike empties it.
	var busy := 2 if shape == "crowd" else (0 if shape == "strike" else hard)
	_lay_out(clampi(busy, 0, 2))
	if not shape.is_empty():
		_call("start_" + shape)
	elif rains:
		_call("start_rains")
	else:
		_call("start")


## How the day shapes a run: a power cut, a crowd (or the TV crew the town
## sends), the porters' strike, a night shift, or "" for none.
static func day_shape(profile: PlayerProfile, day: int, night: bool) -> String:
	var crisis := Crises.for_day(profile, day)
	var price := Standing.price_today(profile, day)
	if crisis == "power_cut":
		return "dark"
	if price == "strike":
		return "strike"
	if crisis == "crowd" or price == "tv":
		return "crowd"
	return "night" if night else ""


static func all_lines() -> Array[String]:
	var lines: Array[String] = []
	for key: String in LINES:
		lines.append(str(LINES[key]))
	return lines


func title() -> String:
	return "Trolley run"


func instruction() -> String:
	if finished:
		return "There."
	if _front().y > LENGTH - STOP_ZONE - 4.0:
		return "Stop in the box at %s: pull back or let go to slow down." % str(ENDS[going])
	return "Hold to push, slide sideways to steer. Pull back or let go to slow down."


func progress() -> float:
	return 1.0 if finished else clampf(at.y / (LENGTH - TROLLEY_HALF.y), 0.0, 1.0)


# --- The doctor's hands ------------------------------------------------------------

func push(on: bool) -> void:
	pushing = on and not finished


func steer(amount: float) -> void:
	steering = clampf(amount, -1.0, 1.0)


# --- Time --------------------------------------------------------------------------

func tick(delta: float) -> void:
	if finished:
		return
	super(delta)
	_left += minf(delta, 0.25)
	while _left >= STEP and not finished:
		_left -= STEP
		_step()


func _step() -> void:
	_clock += STEP
	var speed := velocity.length()
	var forward := Vector2(sin(heading), cos(heading))
	# Steering only bites once it rolls: a heavy trolley at a standstill
	# barely turns. The wonky wheel pulls a little, slowly, side to side.
	var bite := clampf(speed / 1.6, 0.12, 1.0)
	var wobble := WOBBLE * sin(_clock * 0.7 + _wobble_phase) * clampf(speed / 2.0, 0.0, 1.0)
	heading = clampf(heading + (steering + wobble) * TURN * bite * STEP, -MOST_TURN, MOST_TURN)
	forward = Vector2(sin(heading), cos(heading))
	if pushing:
		velocity += forward * PUSH * STEP
	# The way it moves swings round to the way it points, slowly on a wet
	# floor: that's the drift.
	var grip := WET_GRIP if is_wet() else GRIP
	var along := forward * velocity.dot(forward)
	var side := velocity - along
	side *= maxf(0.0, 1.0 - grip * STEP)
	velocity = along + side
	var slowing := DRAG * speed + (0.0 if pushing else HEELS)
	velocity = velocity.move_toward(Vector2.ZERO, slowing * STEP)
	if velocity.length() > TOP:
		velocity = velocity.normalized() * TOP
	at += velocity * STEP
	_move_people()
	_touch_walls()
	_touch_things()
	_calls()
	_still_for = _still_for + STEP if velocity.length() < 0.2 and not pushing else 0.0
	_stuck_for = _stuck_for + STEP if velocity.length() < 0.15 and pushing else 0.0
	if _front().y >= LENGTH - STOP_ZONE and velocity.length() < STOPPED:
		_arrive()
	elif elapsed >= GIVE_UP:
		timed_out = true
		_arrive()


## The middle of the trolley's front end.
func _front() -> Vector2:
	return at + Vector2(sin(heading), cos(heading)) * TROLLEY_HALF.y


func front() -> Vector2:
	return _front()


func is_wet() -> bool:
	for stretch in wet:
		if at.y >= stretch.x and at.y <= stretch.y:
			return true
	return false


## The trolley's touching circles, in the corridor.
func body_points() -> Array[Vector2]:
	var points: Array[Vector2] = []
	var forward := Vector2(sin(heading), cos(heading))
	for along: float in BODY:
		points.append(at + forward * along)
	return points


# --- The corridor ------------------------------------------------------------------

## Puts the day's people and things along the corridor. hard: 0 (a quiet
## corridor), 1, 2 (visiting hours).
func _lay_out(hard: int) -> void:
	for door_y: float in DOORS:
		for side: int in [-1, 1]:
			obstacles.append(_thing("post", Vector2(side * (DOOR_HALF + POST_R), door_y), POST_R))
	var pool: Array = ["crosser", "crosser", "dawdler", "pair", "drip", "wheelchair", "wet"]
	if hard >= 2:
		pool.append_array(["crosser", "pair"])
	if not shape.is_empty():
		# The day's own people are always about.
		pool.append("dawdler")
	var count := 4 + hard
	var picked := _rng.shuffled(pool).slice(0, count)
	var spots: Array[float] = []
	var gap := (LENGTH - 15.0) / float(count)
	var last := -INF
	for index in count:
		var y := 6.5 + gap * (float(index) + _rng.range_float(0.2, 0.8))
		# Room between one thing and the next, so two of them never shut the
		# whole corridor at once.
		y = maxf(y, last + SPACING)
		# Nothing parked in a doorway: a door is narrow enough already.
		for door_y: float in DOORS:
			if absf(y - door_y) < CLEAR_OF_DOORS:
				var before := door_y - CLEAR_OF_DOORS
				y = before if y < door_y and before >= last + SPACING else door_y + CLEAR_OF_DOORS
		if y > LAST_SPOT:
			break
		spots.append(y)
		last = y
	count = spots.size()
	picked = picked.slice(0, count)
	# Keep a crosser in every run: someone always steps out.
	if not "crosser" in picked:
		picked[0] = "crosser"
	# On a shaped day the day's own people are in the corridor.
	if not shape.is_empty() and not "dawdler" in picked and count > 1:
		picked[1] = "dawdler"
	# In the rains (Monsoon) someone has always walked water in.
	if rains and not "wet" in picked and count > 1:
		picked[count - 1] = "wet"
	for index in count:
		var y: float = spots[index]
		var side := -1 if _rng.chance(0.5) else 1
		match str(picked[index]):
			"crosser":
				var person := _thing("crosser", Vector2(side * 1.22, y), 0.28)
				person["state"] = "wait"
				person["side"] = side
				# They step out while the trolley is still a few seconds off at a
				# run: watch the doors, and there's time.
				person["trigger"] = y - _rng.range_float(9.0, 11.5)
				person["v"] = Vector2(-side * _rng.range_float(0.95, 1.2), 0.0)
				_who(person, _rng.pick(CROSSERS))
				obstacles.append(person)
			"dawdler":
				var walker := _thing("dawdler", Vector2(_rng.range_float(-0.5, 0.5), y), 0.3)
				walker["state"] = "walk"
				walker["x0"] = walker["at"].x
				walker["phase"] = _rng.range_float(0.0, TAU)
				walker["v"] = Vector2(0.0, _rng.range_float(0.45, 0.65))
				_who(walker, _rng.pick(SHAPE_DAWDLERS[shape] if SHAPE_DAWDLERS.has(shape) else DAWDLERS))
				obstacles.append(walker)
			"pair":
				# Off to one side, leaving a trolley's width (just) on the other.
				var middle := side * _rng.range_float(0.3, 0.5)
				var first_sex := "f" if _rng.chance(0.5) else "m"
				for offset: float in [-0.32, 0.32]:
					var person := _thing("pair", Vector2(middle + offset, y), 0.27)
					_who(person, ["Two relatives deep in a discussion", first_sex, _rng.next_int_in(35, 65)])
					first_sex = "m" if first_sex == "f" or _rng.chance(0.5) else "f"
					obstacles.append(person)
			"drip":
				obstacles.append(_thing("drip", Vector2(side * 1.05, y), 0.2))
			"wheelchair":
				obstacles.append(_thing("wheelchair", Vector2(side * 0.88, y), 0.42))
			"wet":
				obstacles.append(_thing("sign", Vector2(side * 0.98, y), 0.18))
				wet.append(Vector2(y - 1.2, y + 3.0))


func _who(thing: Dictionary, entry: Array) -> void:
	thing["label"] = str(entry[0])
	thing["sex"] = str(entry[1])
	thing["age"] = int(entry[2])
	thing["look"] = _rng.next_int_in(1, 99999)


func _thing(kind: String, where: Vector2, radius: float) -> Dictionary:
	return {"kind": kind, "at": where, "r": radius, "state": "still", "v": Vector2.ZERO, "trigger": -1.0, "side": 0,
		"hit": false, "stun": 0.0, "phase": 0.0, "x0": where.x, "label": "", "fell": false, "moved": false,
		"sex": "m", "age": 40, "look": 1}


func _move_people() -> void:
	var front_y := _front().y
	var speed := velocity.length()
	for thing in obstacles:
		if thing["kind"] in ["dawdler", "pair"] and thing["state"] in ["walk", "still"] and not bool(thing["moved"]):
			var ahead := (thing["at"] as Vector2).y - front_y
			if ahead > -0.3 and ahead < HEAR and speed < HEARD_UNDER:
				_step_aside(thing, REACT)
	for thing in obstacles:
		match str(thing["state"]):
			"wait":
				if _front().y >= float(thing["trigger"]):
					thing["state"] = "walk"
			"walk":
				var where: Vector2 = thing["at"]
				if thing["kind"] == "dawdler":
					where.y += (thing["v"] as Vector2).y * STEP
					var weave := 0.06 if bool(thing["moved"]) else 0.28
					where.x = float(thing["x0"]) + weave * sin(_clock * 0.8 + float(thing["phase"]))
					if where.y > LENGTH - 9.0:
						thing["state"] = "gone"
				else:
					where += (thing["v"] as Vector2) * STEP
					if absf(where.x) > 1.3 and signf(where.x) != float(thing["side"]):
						thing["state"] = "gone"
				thing["at"] = where
			"stunned":
				thing["stun"] = float(thing["stun"]) - STEP
				if float(thing["stun"]) <= 0.0:
					if thing["kind"] == "crosser":
						thing["state"] = "walk"
					else:
						_step_aside(thing, 0.0)
			"heard":
				thing["stun"] = float(thing["stun"]) - STEP
				if thing["kind"] == "dawdler":
					var ambling: Vector2 = thing["at"]
					ambling.y += (thing["v"] as Vector2).y * STEP
					thing["at"] = ambling
				if float(thing["stun"]) <= 0.0:
					thing["state"] = "aside"
			"aside":
				var moving: Vector2 = thing["at"]
				var goal := float(thing["x0"])
				moving.x = move_toward(moving.x, goal, ASIDE_SPEED * STEP)
				if thing["kind"] == "dawdler":
					moving.y += (thing["v"] as Vector2).y * STEP
				thing["at"] = moving
				if is_equal_approx(moving.x, goal):
					thing["state"] = "walk" if thing["kind"] == "dawdler" else "still"
			"rolling":
				var rolled: Vector2 = thing["at"]
				var roll: Vector2 = thing["v"]
				rolled += roll * STEP
				rolled.x = clampf(rolled.x, -HALF + float(thing["r"]), HALF - float(thing["r"]))
				roll = roll.move_toward(Vector2.ZERO, 1.8 * STEP)
				thing["at"] = rolled
				thing["v"] = roll
				if roll.length() < 0.02:
					thing["state"] = "still"


## They move to a wall, after a moment to notice.
func _step_aside(thing: Dictionary, after: float) -> void:
	# Away from the trolley's line, as people do; the wall they're nearer if
	# it's coming straight at them.
	var x := (thing["at"] as Vector2).x
	var off := x - at.x
	var side := signf(off) if absf(off) > 0.12 else (signf(x) if absf(x) > 0.05 else 1.0)
	thing["x0"] = side * ASIDE_X
	thing["moved"] = true
	thing["stun"] = after
	thing["state"] = "heard" if after > 0.0 else "aside"


## Something takes part in a touch: posts and still things always; people
## while they're up; nobody who's gone through a door or is on the floor.
static func solid(thing: Dictionary) -> bool:
	return not str(thing["state"]) in ["wait", "gone", "down", "knocked"]


func _touch_walls() -> void:
	for along: float in BODY:
		var forward := Vector2(sin(heading), cos(heading))
		var point := at + forward * along
		var over := absf(point.x) + BODY_R - HALF
		if over > 0.0:
			var normal := Vector2(-signf(point.x), 0.0)
			at += normal * over
			# Scraping along it costs speed, and the wall turns the trolley
			# straight, the way a wall does.
			velocity *= 1.0 - SCRAPE * STEP
			heading = move_toward(heading, 0.0, ALIGN * STEP)
			var into := -velocity.dot(normal)
			if into > 0.0:
				velocity += normal * into * (1.0 + BOUNCE)
				if into >= WALL_FROM and _clock - _last_wall >= WALL_AGAIN:
					_last_wall = _clock
					_bump("wall", "the wall", into)
	# The lift doors at the end.
	var tip := _front().y + 0.05
	if tip > LENGTH:
		at.y -= tip - LENGTH
		var into := velocity.y
		if into > 0.0:
			velocity.y = -into * BOUNCE
			if into >= RAMMED and not rammed:
				rammed = true
				_bump("rammed", "the lift doors", into)
				_call("rammed", true)


func _touch_things() -> void:
	for thing in obstacles:
		var was_touching := bool(thing.get("touching", false))
		thing["touching"] = false
		if not solid(thing):
			continue
		var forward := Vector2(sin(heading), cos(heading))
		for along: float in BODY:
			var point := at + forward * along
			var away: Vector2 = point - (thing["at"] as Vector2)
			var reach := BODY_R + float(thing["r"])
			var distance := away.length()
			if distance >= reach or distance < 0.0001:
				continue
			var normal := away / distance
			at += normal * (reach - distance)
			thing["touching"] = true
			var into := -velocity.dot(normal)
			if into <= 0.0:
				continue
			velocity += normal * into * (1.0 + BOUNCE)
			var kind := str(thing["kind"])
			if kind == "post":
				velocity *= 1.0 - SCRAPE * STEP
				if into >= WALL_FROM and _clock - _last_wall >= WALL_AGAIN:
					_last_wall = _clock
					_bump("wall", "the door frame", into)
				continue
			var person := kind in ["crosser", "dawdler", "pair"]
			# The thump of meeting them costs speed once; leaning on them
			# after that slides round them.
			if not was_touching:
				velocity *= KEPT_PERSON if person else KEPT_THING
			else:
				velocity *= 1.0 - SCRAPE * STEP
			if into < BUMP_FROM or bool(thing["hit"]):
				continue
			thing["hit"] = true
			thing["feels"] = -normal
			if person:
				if into >= HARD:
					thing["state"] = "down"
					thing["fell"] = true
					knocked_down += 1
					_call("bump_down_her" if thing["sex"] == "f" else "bump_down", true)
				else:
					thing["state"] = "stunned"
					thing["stun"] = STUNNED
					_call("bump_person", true)
				_bump("person", str(thing["label"]), into)
			else:
				match kind:
					"wheelchair":
						thing["state"] = "rolling"
						thing["v"] = -normal * into * 0.9
					_:
						thing["state"] = "knocked"
				_call("bump_thing", true)
				_bump("thing", {"drip": "a drip stand", "wheelchair": "a parked wheelchair",
					"sign": "the wet floor sign"}.get(kind, "something"), into)
			break


func _bump(kind: String, what: String, speed: float) -> void:
	bumps.append({"kind": kind, "what": what, "at": elapsed, "speed": speed})
	changed.emit()
	if kind == "wall" and not _told.has("wall") and bumps.filter(func(b: Dictionary) -> bool:
			return b["kind"] == "wall").size() >= 2:
		_call("wall", true)


# --- Priya -------------------------------------------------------------------------

## What Priya shouts as things come up, each once a run.
func _calls() -> void:
	var front_y := _front().y
	for thing in obstacles:
		var kind := str(thing["kind"])
		var ahead := (thing["at"] as Vector2).y - front_y
		if kind == "crosser" and thing["state"] == "walk" and ahead > 0.0 and ahead < 7.0:
			_once("crosser_right" if int(thing["side"]) > 0 else "crosser_left")
		elif kind in ["dawdler", "pair", "drip", "wheelchair"] and solid(thing) and ahead > 2.0 and ahead < 6.5:
			_once(kind)
	for stretch in wet:
		if stretch.x - front_y > 0.0 and stretch.x - front_y < 5.0:
			_once("wet")
	for door_y: float in DOORS:
		if door_y - front_y > 1.5 and door_y - front_y < 5.0 and velocity.length() > 2.5:
			_once("doors")
	if front_y > LENGTH - STOP_ZONE - 6.0 and velocity.length() > 2.8:
		_once("lift")
	if _clock > 6.0 and velocity.length() > 2.0 and absf(sin(_clock * 0.7 + _wobble_phase)) > 0.98:
		_once("wobble")
	if _still_for >= DAWDLE and front_y < LENGTH - STOP_ZONE - 1.0:
		_once("stopped")
	if _stuck_for >= 2.0:
		_once("stuck")


func _once(key: String) -> void:
	if _told.has(key):
		return
	_call(key, key in ["stopped", "stuck"])


func _call(key: String, warns: bool = false) -> void:
	_told[key] = true
	said = key
	_say(str(LINES[key]), warns)


# --- The end -----------------------------------------------------------------------

func _arrive() -> void:
	arrived = not timed_out
	pushing = false
	velocity = Vector2.ZERO
	final_score = _score_now()
	if timed_out:
		_call("timeout", true)
	elif rammed:
		pass
	else:
		_call(outcome())
	_write_notes()
	_finish()


## "quick", "ok" or "slow" (a timed-out run is slow).
func outcome() -> String:
	if timed_out:
		return "slow"
	var points := final_score if finished else _score_now()
	if points >= 75 and knocked_down == 0:
		return "quick"
	if points >= 45:
		return "ok"
	return "slow"


func score() -> int:
	return final_score if finished else _score_now()


func _score_now() -> int:
	if timed_out:
		return 0
	var time_points := float(100 - CARE)
	if elapsed > PAR:
		time_points = maxf(0.0, time_points * (1.0 - (elapsed - PAR) / (PAR * 1.5)))
	var care := CARE - DOWN_COST * knocked_down
	for bump in bumps:
		care -= int(COST.get(str(bump["kind"]), 5))
	return clampi(int(round(time_points)) + maxi(-CARE, care), 0, 100)


func count(kind: String) -> int:
	return bumps.filter(func(bump: Dictionary) -> bool: return bump["kind"] == kind).size()


func _write_notes() -> void:
	if timed_out:
		_note(false, "Bablu came back from chai and took over. A trolley left standing doesn't get anyone to %s." %
			str(ENDS[going]))
		return
	var seconds := int(round(elapsed))
	if elapsed <= PAR:
		_note(true, "Up to %s in %d seconds. Bablu's best is %d, and he knows the corridor." % [str(ENDS[going]), seconds,
			int(PAR)])
	else:
		_note(false, "%d seconds to %s. Bablu does it in %d: push early, and keep it straight between the doors." %
			[seconds, str(ENDS[going]), int(PAR)])
	var people := bumps.filter(func(bump: Dictionary) -> bool: return bump["kind"] == "person")
	if people.is_empty():
		_note(true, "Nobody bumped. People stepped out, and you went round them.")
	else:
		var names: Array[String] = []
		for bump in people:
			names.append(str(bump["what"]).to_lower())
		_note(false, "You bumped %s. Slow down early when someone steps out; a trolley doesn't stop on a rupee coin." %
			_joined(names))
	if knocked_down > 0:
		_note(false, "Somebody ended up on the floor. Over %.1f metres a second, a loaded trolley knocks a grown man over." %
			HARD)
	var things := bumps.filter(func(bump: Dictionary) -> bool: return bump["kind"] == "thing")
	if not things.is_empty():
		var names: Array[String] = []
		for bump in things:
			names.append(str(bump["what"]))
		_note(false, "You hit %s. The patient felt every one through the mattress." % _joined(names))
	var walls := count("wall")
	if walls == 0:
		_note(true, "Off the walls the whole way.")
	elif walls >= 2:
		_note(false, "%d scrapes on the walls. Turn before you need to: it drifts wide at speed, worse on a wet floor." %
			walls)
	if rammed:
		_note(false, "You hit the lift doors at a run. Let go a few metres early; it takes a moment to stop.")


static func _joined(items: Array[String]) -> String:
	if items.size() <= 1:
		return "" if items.is_empty() else items[0]
	return "%s and %s" % [", ".join(items.slice(0, items.size() - 1)), items[-1]]

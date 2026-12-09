class_name CricketMatch
extends RefCounted
## Car-park cricket after a late shift (physics part 2), the game itself:
## the bowler's deliveries, your shot, the ball flying round the car park,
## the fielders chasing it, and the car park's rules. It is plain seeded
## code in fixed 1/240 s steps, so the same touches always play out the
## same way, on every phone and in the tests. CricketGame takes the touches
## and shows the score; CarPark draws it.
##
## The car park in metres: the dustbin that is the wicket at the origin,
## the bowler running in from -z, x to your right (your off side: you bat
## right-handed). The rules, as Tom tells them every single time:
##   the dustbin is the wicket; caught after one bounce is out too ("one
##   tip one hand"); on a wall without a bounce is six, after a bounce
##   four; over a wall is out, and you fetch it; Ward 4's windows are out;
##   a car is two, the Medical Superintendent's car four, "and we were
##   never here"; the ambulance is a dead ball; nothing behind you counts;
##   the first ball is a trial ball. You chase a total in one over (six
##   balls) with one wicket.

signal changed

const STEP := 1.0 / 240.0
const GRAVITY := 9.81
## Air drag: the ball slows by AIR * speed squared.
const AIR := 0.006
const BALL_R := 0.036
## Bouncing on tarmac: how much of the fall comes back up, and how much
## of the speed along the ground is kept.
const BOUNCE := 0.55
const SKID := 0.8
## Rolling: slowing in m/s every second.
const ROLL := 3.2
const BIN_R := 0.24
const BIN_TOP := 0.74
const RELEASE := Vector3(0.22, 2.05, -11.0)
const RUN_UP := 1.5
## After a ball is over, before the next run-up.
const BETWEEN := 1.8
## How long a ball may stay in play.
const BALL_TIME := 8.0
const BALLS := 6

## The walls: the compound wall on the left (x), the hospital's side wall
## on the right, the gate end down the car park (z) and the canteen's back
## wall behind you.
const LEFT_WALL := -13.0
const RIGHT_WALL := 12.0
const FAR_WALL := -36.0
const BACK_WALL := 4.5
const WALL_TOP := 2.4
## Ward 4's windows, on the hospital wall above this.
const WINDOWS_FROM := 3.0
## Past this behind you, a ball is gone and counts nothing.
const BEHIND := 1.2
## What's parked: {id: [corner, opposite corner, runs]}. The ambulance is a
## dead ball (runs -1).
const CARS := {
	"maruti": [Vector3(-12.7, 0.0, -11.8), Vector3(-10.9, 1.45, -8.2), 2],
	"ms_car": [Vector3(-12.8, 0.0, -21.8), Vector3(-10.7, 1.8, -16.8), 4],
	"van": [Vector3(-12.8, 0.0, -31.0), Vector3(-10.6, 2.1, -26.0), 2],
	"ambulance": [Vector3(9.4, 0.0, -31.5), Vector3(11.8, 2.6, -25.0), -1],
}

## Batting. The bat meets the ball SWING after the swing starts; the ball
## is best met HIT_Z in front of the dustbin. Up to WINDOW seconds early
## (or late, until the ball reaches the dustbin) still connects, worse the
## further off. Under EDGE the ball comes off the edge.
const SWING := 0.14
const HIT_Z := -1.3
const WINDOW := 0.17
const EDGE := 0.22
## Where the bat reaches: across (x) and up (y), at the moment it meets.
const REACH_X := Vector2(-0.6, 1.05)
const REACH_Y := Vector2(0.02, 1.55)
## A swing this hard or more goes up in the air; under it, along the
## ground (a pat under PAT).
const LOFT_FROM := 0.7
const PAT := 0.12
## Past the batter this far out (x at the dustbin), a ball is a wide.
const WIDE_FROM := Vector2(-0.65, 1.0)

## Fielding.
const REACT := 0.25
## Slower to read a ball in the air.
const REACT_UP := 0.45
const CATCH_REACH := 0.8
const CATCH_Y := Vector2(0.18, 2.35)
const STOP_REACH := 1.05
const STOP_Y := 0.6
const CHASERS := 3
const DROP_CHANCE := 0.18
const ONE_TIP_CHANCE := 0.45
const MISFIELD_CHANCE := 0.08
## Runs from how far it went before it was stopped.
const RUNS_AT := [9.0, 15.0, 22.0]

## The bowlers: pace in m/s, swing (sideways pull in the air, m/s²) and
## turn (sideways off the pitch, m/s).
const BOWLERS := {
	"tom": {"style": "fast", "pace": [17.0, 20.5], "swing": 0.0, "turn": 0.0, "run": 5.6},
	"varun": {"style": "swing", "pace": [14.5, 17.0], "swing": 1.1, "turn": 0.0, "run": 5.0},
	"bablu": {"style": "spin", "pace": [10.5, 12.8], "swing": 0.0, "turn": 1.9, "run": 4.2},
}
## The fielders' places; the bowler fields from where they finish.
const SPOTS := [Vector3(-6.0, 0, -5.0), Vector3(-3.5, 0, -11.5), Vector3(4.5, 0, -11.0), Vector3(6.5, 0, -3.5)]
const BOWLER_ENDS := Vector3(0.5, 0, -10.2)

var bowler := "tom"
var day := 3
var target := 10
var runs := 0
## Legal balls bowled (the trial ball and wides don't count).
var balls := 0
var out := false
## "runup", "coming", "hit", "past", "dead" or "over".
var state := "runup"
var trial := true
## The ball now: where it is, how it moves, its bounces since it was last
## hit or bowled.
var ball := Vector3.ZERO
var ball_v := Vector3.ZERO
var bounces := 0
## This ball's delivery: {pace, line, length, kind, swing, turn}.
var delivery := {}
## The delivery's path from release, one point a step, for the bat.
var path := PackedVector3Array()
## When the ball reaches HIT_Z, in seconds from release (-1 if it never
## does).
var ideal := -1.0
## The swing on this ball: when it started (seconds from release), its
## angle (0 straight back past the bowler, minus to your leg side, plus to
## your off side) and power (0 a pat, 1 everything).
var swung_at := -100.0
var swing_angle := 0.0
var swing_power := 0.0
## How the bat met it: timing (-1 early .. 1 late), quality 0..1, or {}.
var contact := {}
## The fielders: [{id, at, home, speed, chasing, fumbled}].
var fielders: Array[Dictionary] = []
## What happened on each ball, in order: {kind, runs, out}.
var history: Array[Dictionary] = []
## The last thing worth a call ("four", "edge", "dropped"...).
var last_call := ""
## The car the ball hit this match, if any ("ms_car" matters).
var cars_hit: Array[String] = []
var result := ""

var _rng: SeededRandom
var _seed := 1
var _clock := 0.0
var _left := 0.0
var _in_play := 0.0
var _path_at := 0
var _ball_rng: SeededRandom
var _went_up := false


func _init(with_seed: int = 1, who_bowls: String = "tom", on_day: int = 3, crew: Array = []) -> void:
	_seed = with_seed
	bowler = who_bowls if BOWLERS.has(who_bowls) else "tom"
	day = on_day
	_rng = SeededRandom.new(absi(with_seed) % 1000003 + 11)
	target = 6 + clampi(day / 4, 0, 7) + _rng.next_int_in(0, 2)
	for index in SPOTS.size():
		var id := str(crew[index]) if index < crew.size() else "fielder%d" % index
		fielders.append(_fielder(id, SPOTS[index], 5.5))
	fielders.append(_fielder(bowler, BOWLER_ENDS, float(BOWLERS[bowler]["run"])))
	_new_ball()


func _fielder(id: String, home: Vector3, speed: float) -> Dictionary:
	return {"id": id, "at": home, "home": home, "speed": speed, "chasing": false, "fumbled": false, "moving": 0.0}


# --- What the screen reads -----------------------------------------------------------

func needed() -> int:
	return maxi(0, target - runs)


func balls_left() -> int:
	return BALLS - balls


func is_over() -> bool:
	return state == "over"


## Seconds since this ball was let go (negative during the run-up).
func since_release() -> float:
	return _clock - RUN_UP


## How far into the run-up the bowler is, 0..1.
func run_up() -> float:
	return clampf(_clock / RUN_UP, 0.0, 1.0) if state == "runup" else 1.0


## True while a swing would still count for this ball.
func can_swing() -> bool:
	return state in ["runup", "coming"] and swung_at < -50.0


## The bat's swing, 0 (still) to 1 (through), for drawing.
func bat_swing() -> float:
	if swung_at < -50.0:
		return 0.0
	return clampf((since_release() - swung_at) / (SWING * 2.2), 0.0, 1.0)


## The last ball's line: "Need 7 off 4" and so on.
func score_line() -> String:
	if state == "over":
		return "%d off %d balls. Needed %d." % [runs, balls, target]
	if trial:
		return "Target %d off %d · trial ball" % [target, BALLS]
	var left := balls_left()
	return "Need %d off %d %s" % [needed(), left, "ball" if left == 1 else "balls"]


# --- Your touch -----------------------------------------------------------------------

## Starts a swing now, aimed (radians, see swing_angle) with power 0..1.
## A swing is once a ball; one in the run-up is far too early.
func swing(angle: float, power: float) -> void:
	if not can_swing():
		return
	swung_at = since_release()
	swing_angle = clampf(angle, -1.35, 1.35)
	swing_power = clampf(power, 0.0, 1.0)


## Changes the aim of a swing already started, until the bat meets the
## ball (the finger is still moving).
func aim(angle: float, power: float) -> void:
	if swung_at < -50.0 or not contact.is_empty() or state not in ["runup", "coming"]:
		return
	if since_release() > swung_at + SWING:
		return
	swing_angle = clampf(angle, -1.35, 1.35)
	swing_power = clampf(power, 0.0, 1.0)


# --- Time ------------------------------------------------------------------------------

func tick(delta: float) -> void:
	if state == "over":
		return
	_left += minf(delta, 0.25)
	while _left >= STEP and state != "over":
		_left -= STEP
		_step()


func _step() -> void:
	_clock += STEP
	match state:
		"runup":
			if _clock >= RUN_UP:
				state = "coming"
				_path_at = 0
				ball = path[0]
		"coming":
			_bowled_step()
		"hit":
			_in_play += STEP
			_fly(STEP)
			_field()
			if state == "hit":
				_rules()
		"past":
			_in_play += STEP
			_fly(STEP)
			if ball.z > BEHIND + 0.8 or _in_play > 1.5:
				_end_ball({"kind": "beaten" if swung_at > -50.0 else "left", "runs": 0, "out": false})
		"dead":
			_in_play += STEP
			_ease_fielders()
			if _in_play >= BETWEEN:
				_next()


## The delivery coming down: along its path, until the bat meets it, it
## hits the dustbin or it goes by.
func _bowled_step() -> void:
	var at := since_release()
	if swung_at > -50.0 and contact.is_empty() and at >= swung_at + SWING:
		if _try_contact(at):
			return
	_path_at += 1
	if _path_at >= path.size():
		_path_at = path.size() - 1
	var before := ball
	ball = path[_path_at]
	ball_v = (ball - before) / STEP
	if _in_bin(ball):
		_bin()
		return
	if ball.z >= 0.0 and before.z < 0.0:
		var x := lerpf(before.x, ball.x, inverse_lerp(before.z, ball.z, 0.0))
		if (x < WIDE_FROM.x or x > WIDE_FROM.y) and not contact.has("timing"):
			_end_ball({"kind": "wide", "runs": 1, "out": false, "extra": true})
			return
	if ball.z > 0.4:
		state = "past"
		_in_play = 0.0
		last_call = "beaten" if swung_at > -50.0 else ""


## The bat meets the ball now, at time at (from release), if it's there.
func _try_contact(at: float) -> bool:
	if ideal < 0.0:
		contact = {"missed": true}
		return false
	var timing := (at - ideal) / WINDOW
	if timing < -1.0 or timing > 1.0:
		contact = {"missed": true}
		return false
	var where := ball
	if where.x < REACH_X.x or where.x > REACH_X.y or where.y < REACH_Y.x or where.y > REACH_Y.y:
		contact = {"missed": true}
		return false
	var quality := clampf(1.0 - absf(timing), 0.0, 1.0)
	contact = {"timing": timing, "quality": quality}
	_hit(timing, quality)
	return true


func _hit(timing: float, quality: float) -> void:
	var rng := _ball_rng
	var direction := swing_angle + timing * 0.55 + rng.range_float(-0.06, 0.06)
	var speed := 0.0
	var launch := 0.0
	last_call = ""
	if swing_power < PAT:
		# A pat back down the pitch.
		speed = rng.range_float(3.0, 5.0)
		launch = deg_to_rad(4.0)
		direction = swing_angle * 0.5
	elif quality < EDGE:
		last_call = "edge"
		if rng.chance(0.5):
			direction = PI + rng.range_float(-0.6, 0.6)
			speed = rng.range_float(6.0, 10.0)
			launch = deg_to_rad(rng.range_float(10.0, 30.0))
		else:
			direction = swing_angle + rng.range_float(-0.5, 0.5)
			speed = rng.range_float(6.5, 9.5)
			launch = deg_to_rad(rng.range_float(55.0, 70.0))
	elif swing_power >= LOFT_FROM:
		var lift := inverse_lerp(LOFT_FROM, 1.0, swing_power)
		speed = (13.0 + 9.0 * lift) * (0.6 + 0.4 * quality)
		launch = deg_to_rad(22.0 + 12.0 * lift)
	else:
		var drive := inverse_lerp(PAT, LOFT_FROM, swing_power)
		speed = (6.0 + 14.0 * drive) * (0.55 + 0.45 * quality)
		launch = deg_to_rad(2.0 + 5.0 * (1.0 - quality))
	ball_v = Vector3(sin(direction) * cos(launch), sin(launch), -cos(direction) * cos(launch)) * speed
	_went_up = launch > deg_to_rad(15.0)
	bounces = 0
	state = "hit"
	_in_play = 0.0
	changed.emit()


func _in_bin(at: Vector3) -> bool:
	return Vector2(at.x, at.z).length() < BIN_R + BALL_R and at.y < BIN_TOP + BALL_R


func _bin() -> void:
	ball_v *= 0.2
	_end_ball({"kind": "bowled", "runs": 0, "out": true})


## The ball in the air or along the ground, for one step.
func _fly(step: float) -> void:
	var speed := ball_v.length()
	ball_v += Vector3(0, -GRAVITY, 0) * step - ball_v * AIR * speed * step
	ball += ball_v * step
	if ball.y <= BALL_R:
		ball.y = BALL_R
		if ball_v.y < -0.8:
			ball_v.y = -ball_v.y * BOUNCE
			ball_v.x *= SKID
			ball_v.z *= SKID
			bounces += 1
		else:
			ball_v.y = 0.0
			var flat := Vector2(ball_v.x, ball_v.z)
			flat = flat.move_toward(Vector2.ZERO, ROLL * step)
			ball_v.x = flat.x
			ball_v.z = flat.y


# --- The rules -----------------------------------------------------------------------

func _rules() -> void:
	if last_call == "edge" and _in_bin(ball) and bounces <= 1 and ball.z < 0.3:
		_end_ball({"kind": "dragged_on", "runs": 0, "out": true})
		return
	if ball.z > BEHIND:
		_end_ball({"kind": "behind", "runs": 0, "out": false})
		return
	if ball.x < LEFT_WALL + BALL_R or ball.z < FAR_WALL + BALL_R:
		if ball.y > WALL_TOP:
			_end_ball({"kind": "over_wall", "runs": 0, "out": true})
		elif bounces == 0:
			_end_ball({"kind": "six", "runs": 6, "out": false})
		else:
			_end_ball({"kind": "four", "runs": 4, "out": false})
		return
	if ball.x > RIGHT_WALL - BALL_R:
		if bounces == 0 and ball.y > WINDOWS_FROM:
			_end_ball({"kind": "window", "runs": 0, "out": true})
		elif bounces == 0:
			_end_ball({"kind": "six", "runs": 6, "out": false})
		else:
			_end_ball({"kind": "four", "runs": 4, "out": false})
		return
	for id: String in CARS:
		var car: Array = CARS[id]
		var low: Vector3 = car[0]
		var high: Vector3 = car[1]
		if ball.x > low.x - BALL_R and ball.x < high.x + BALL_R and ball.z > low.z - BALL_R and ball.z < high.z + BALL_R \
				and ball.y < high.y + BALL_R:
			cars_hit.append(id)
			var worth := int(car[2])
			ball_v = Vector3(-ball_v.x * 0.3, absf(ball_v.y) * 0.2, -ball_v.z * 0.3)
			if worth < 0:
				_end_ball({"kind": "ambulance", "runs": 0, "out": false})
			else:
				_end_ball({"kind": id if id == "ms_car" else "car", "runs": worth, "out": false})
			return
	var still := ball.y <= BALL_R + 0.001 and Vector2(ball_v.x, ball_v.z).length() < 0.25
	if still or _in_play > BALL_TIME:
		_end_ball(_ran())


## Runs for a ball stopped where it is now.
func _ran() -> Dictionary:
	var far := Vector2(ball.x, ball.z).length()
	var got := 0
	for mark: float in RUNS_AT:
		if far >= mark:
			got += 1
	return {"kind": "dot" if got == 0 else "runs%d" % got, "runs": got, "out": false}


## The fielders after the ball: the nearest two run for it, the rest walk
## back to their places. Catches and stops are checked here.
func _field() -> void:
	var landing := _landing() if ball.y > 0.3 else Vector3(ball.x, 0.0, ball.z) + Vector3(ball_v.x, 0.0, ball_v.z) * 0.35
	var order: Array = range(fielders.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		return _flat(fielders[a]["at"]).distance_to(_flat(landing)) < _flat(fielders[b]["at"]).distance_to(_flat(landing)))
	for rank in order.size():
		var fielder: Dictionary = fielders[order[rank]]
		fielder["chasing"] = rank < CHASERS and not bool(fielder["fumbled"])
		var goal: Vector3 = landing if bool(fielder["chasing"]) else fielder["home"]
		if _in_play < (REACT_UP if _went_up else REACT):
			goal = fielder["at"]
		_move_fielder(fielder, goal, STEP)
	for fielder in fielders:
		if bool(fielder["fumbled"]):
			continue
		var gap := _flat(fielder["at"]).distance_to(Vector2(ball.x, ball.z))
		if gap < CATCH_REACH and ball.y > CATCH_Y.x and ball.y < CATCH_Y.y and bounces <= 1:
			if bounces == 0:
				if _ball_rng.chance(DROP_CHANCE):
					fielder["fumbled"] = true
					ball_v = Vector3(ball_v.x * 0.2, 1.2, ball_v.z * 0.2)
					last_call = "dropped"
					changed.emit()
					continue
				_end_ball({"kind": "caught", "runs": 0, "out": true, "by": fielder["id"]})
				return
			if ball.y > 0.35 and _ball_rng.chance(ONE_TIP_CHANCE):
				_end_ball({"kind": "one_tip", "runs": 0, "out": true, "by": fielder["id"]})
				return
			fielder["fumbled"] = true
			continue
		if gap < STOP_REACH and ball.y <= STOP_Y:
			if _ball_rng.chance(MISFIELD_CHANCE):
				fielder["fumbled"] = true
				ball_v *= 0.7
				last_call = "misfield"
				changed.emit()
				continue
			var stopped := _ran()
			stopped["by"] = fielder["id"]
			_end_ball(stopped)
			return


## Where the ball will first touch the ground, roughly (no walls).
func _landing() -> Vector3:
	var p := ball
	var v := ball_v
	for index in 600:
		var speed := v.length()
		v += Vector3(0, -GRAVITY, 0) * (STEP * 2.0) - v * AIR * speed * (STEP * 2.0)
		p += v * (STEP * 2.0)
		if p.y <= BALL_R and v.y < 0.0:
			break
	return Vector3(p.x, 0.0, p.z)


func _move_fielder(fielder: Dictionary, goal: Vector3, step: float) -> void:
	var at: Vector3 = fielder["at"]
	var flat := Vector3(goal.x, 0.0, goal.z) - at
	var most := float(fielder["speed"]) * step
	var moved := minf(flat.length(), most)
	if flat.length() > 0.001:
		at += flat.normalized() * moved
	at.x = clampf(at.x, LEFT_WALL + 0.4, RIGHT_WALL - 0.4)
	at.z = clampf(at.z, FAR_WALL + 0.4, BACK_WALL - 0.4)
	fielder["at"] = at
	fielder["moving"] = moved / step


func _ease_fielders() -> void:
	for fielder in fielders:
		_move_fielder(fielder, fielder["home"], STEP * 0.5)


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


# --- Balls and the over -------------------------------------------------------------

func _end_ball(what: Dictionary) -> void:
	var counted := what.duplicate()
	if trial:
		counted["trial"] = true
	history.append(counted)
	last_call = "trial" if trial and str(what["kind"]) not in ["wide"] else str(what["kind"])
	if not trial:
		runs += int(what["runs"])
		if not bool(what.get("extra", false)):
			balls += 1
		if bool(what["out"]):
			out = true
	state = "dead"
	_in_play = 0.0
	changed.emit()


func _next() -> void:
	var was_wide := not history.is_empty() and bool(history[history.size() - 1].get("extra", false))
	if trial and not was_wide:
		trial = false
	if runs >= target:
		_finish("won")
		return
	if out or balls >= BALLS:
		_finish("lost")
		return
	_new_ball()


func _finish(how: String) -> void:
	result = how
	state = "over"
	changed.emit()


## Lines up the next delivery: its pace, line and length, and its path.
func _new_ball() -> void:
	var index := history.size()
	_ball_rng = SeededRandom.new(absi(_seed * 31 + index * 7919) % 1000003 + 5)
	var rng := _ball_rng
	var kind_of: Dictionary = BOWLERS[bowler]
	var pace_range: Array = kind_of["pace"]
	var push := clampf(float(day - 3) / 25.0, 0.0, 1.0)
	var pace := rng.range_float(float(pace_range[0]), float(pace_range[1])) + push * 1.8
	var line := rng.range_float(-0.3, 0.5)
	var length := rng.range_float(-6.5, -2.2)
	var kind := "good"
	var roll := rng.next_float()
	if roll < 0.06 + 0.03 * push:
		kind = "wide"
		line = rng.range_float(1.1, 1.3) if rng.chance(0.6) else rng.range_float(-0.95, -0.8)
	elif roll < 0.18:
		kind = "full_toss"
		length = rng.range_float(2.0, 3.0)
	elif roll < 0.3 + 0.08 * push:
		kind = "yorker"
		length = rng.range_float(-1.2, -0.8)
	var swing := float(kind_of["swing"]) * (1.0 if rng.chance(0.5) else -1.0)
	var turn := float(kind_of["turn"]) * rng.range_float(0.4, 1.0) * (1.0 if rng.chance(0.65) else -1.0)
	delivery = {"pace": pace, "line": line, "length": length, "kind": kind, "swing": swing, "turn": turn}
	# Aim, then correct the aim for the swing and turn, so it ends on its line.
	var aim_x := line
	for attempt in 3:
		path = _delivery_path(aim_x, length, pace, swing, turn)
		var missed := _x_at_bin(path) - line
		aim_x -= missed
	ideal = _time_at(path, HIT_Z)
	ball = RELEASE
	ball_v = Vector3.ZERO
	bounces = 0
	swung_at = -100.0
	swing_angle = 0.0
	swing_power = 0.0
	contact = {}
	last_call = ""
	state = "runup"
	_clock = 0.0
	_in_play = 0.0
	for fielder in fielders:
		fielder["fumbled"] = false
		fielder["chasing"] = false
	changed.emit()


func _delivery_path(aim_x: float, length: float, pace: float, swing: float, turn: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	var start := RELEASE
	var pitch := Vector3(lerpf(start.x, aim_x, inverse_lerp(start.z, 0.0, length)), BALL_R, length)
	var flat := Vector2(pitch.x - start.x, pitch.z - start.z)
	var time := flat.length() / pace
	var vy := (BALL_R - start.y + 0.5 * GRAVITY * time * time) / time
	var heading := flat.normalized() * pace
	var v := Vector3(heading.x, vy, heading.y)
	var p := start
	var bounced := false
	points.append(p)
	for index in int(3.0 / STEP):
		v.y -= GRAVITY * STEP
		if not bounced:
			v.x += swing * STEP
		p += v * STEP
		if p.y <= BALL_R and v.y < 0.0:
			p.y = BALL_R
			v.y = -v.y * BOUNCE * 1.05
			v.x = v.x * SKID * 1.08 + turn
			v.z *= SKID * 1.08
			bounced = true
		points.append(p)
		if p.z > BACK_WALL:
			break
	return points


static func _x_at_bin(points: PackedVector3Array) -> float:
	for index in range(1, points.size()):
		if points[index].z >= 0.0:
			var a := points[index - 1]
			var b := points[index]
			return lerpf(a.x, b.x, inverse_lerp(a.z, b.z, 0.0))
	return points[points.size() - 1].x


## When a path reaches a z, in seconds from release (-1 if never).
static func _time_at(points: PackedVector3Array, z: float) -> float:
	for index in range(1, points.size()):
		if points[index].z >= z:
			var a := points[index - 1]
			var b := points[index]
			return (float(index - 1) + inverse_lerp(a.z, b.z, z)) * STEP
	return -1.0


## Where the delivery is at a time from release (for the bot and tests).
func path_at(time: float) -> Vector3:
	var index := clampi(int(time / STEP), 0, path.size() - 1)
	return path[index]


## What the batter has to beat with a perfect swing on this ball: true if
## it can be hit at all (inside the bat's reach when it arrives).
func hittable() -> bool:
	if ideal < 0.0:
		return false
	var at := path_at(ideal)
	return at.x >= REACH_X.x and at.x <= REACH_X.y and at.y >= REACH_Y.x and at.y <= REACH_Y.y

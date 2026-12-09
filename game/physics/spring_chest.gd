class_name SpringChest
extends RefCounted
## A chest under CPR, as a damped spring (stage 29, physics). The hands
## push with a steady force while the finger is down; the ribs push back
## and the chest springs up when it lifts. How long you hold decides how
## deep you go, and letting go too soon or pressing again too early shows,
## the way it does on a real chest:
##
##   held about 0.2 to 0.3 s   5 to 6 cm, the depth CPR wants
##   a quick tap               too shallow: the blood barely moves
##   leaning on it             past 6 cm, and ribs crack
##
## It steps in fixed slices of time, so the same presses always give the
## same chest, on every device and in tests. Units are centimetres.

## Stiffness, damping and the hands' push (per unit of mass). The push
## alone would hold the chest at PUSH / STIFFNESS = 6.8 cm.
const STIFFNESS := 160.0
const DAMPING := 26.0
const PUSH := 1088.0
const STEP := 1.0 / 120.0
## A compression starts when the chest goes past this, and ends when it
## comes back above it.
const COUNTED := 1.0
## Fully recoiled: back up to within this of the top.
const RECOILED := 0.8
## The depth CPR wants, and where ribs start to give.
const GOOD_FROM := 5.0
const GOOD_TO := 6.0
const CRACKS_AT := 6.5

## How far the chest is pushed in now, and how fast it's moving.
var depth := 0.0
var speed := 0.0
## Whether the hands are pushing.
var held := false
## Every compression so far: {"peak": cm, "at": seconds it started,
## "leaned": pressed again before the chest came back up}.
var compressions: Array[Dictionary] = []
## Seconds of chest time so far.
var clock := 0.0
## Ribs that cracked (a compression past CRACKS_AT, once per compression).
var cracks := 0
var _left := 0.0
var _in := false
var _peak := 0.0
var _started := 0.0
var _recoiled := true
var _leaned := false


## The hands go down (true) or lift (false).
func press(down: bool) -> void:
	if down and not held and not _recoiled:
		_leaned = true
	held = down


## Moves time on by delta seconds, in fixed steps. Returns the compressions
## that finished during it.
func advance(delta: float) -> Array[Dictionary]:
	var done: Array[Dictionary] = []
	_left += delta
	while _left >= STEP:
		_left -= STEP
		var finished := _step()
		if not finished.is_empty():
			done.append(finished)
	return done


## Compressions a minute over the last few, 0 until there are two.
func rate(over: int = 5) -> float:
	var count := mini(over, compressions.size())
	if count < 2:
		return 0.0
	var first: float = compressions[compressions.size() - count]["at"]
	var last: float = compressions[compressions.size() - 1]["at"]
	if last <= first:
		return 0.0
	return 60.0 * (count - 1) / (last - first)


## The latest compression's peak depth (0 before the first).
func last_peak() -> float:
	return float(compressions[compressions.size() - 1]["peak"]) if not compressions.is_empty() else 0.0


static func is_good_depth(peak: float) -> bool:
	return peak >= GOOD_FROM and peak <= GOOD_TO


func _step() -> Dictionary:
	clock += STEP
	var force := (PUSH if held else 0.0) - STIFFNESS * depth - DAMPING * speed
	speed += force * STEP
	depth += speed * STEP
	if depth < 0.0:
		depth = 0.0
		speed = maxf(speed, 0.0)
	if depth < RECOILED:
		_recoiled = true
	if not _in and depth > COUNTED:
		_in = true
		_peak = depth
		_started = clock
		_recoiled = false
	elif _in:
		_peak = maxf(_peak, depth)
		if depth < COUNTED and not held:
			_in = false
			var made := {"peak": _peak, "at": _started, "leaned": _leaned}
			_leaned = false
			if _peak > CRACKS_AT:
				cracks += 1
			compressions.append(made)
			return made
	return {}

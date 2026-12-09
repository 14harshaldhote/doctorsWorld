class_name CrowdPush
extends RefCounted
## A crowd at the ward door (physics part 3): people as round bodies on the
## floor that shove each other, each pulled towards a spot that creeps
## towards the desk as the pressure rises. Calm words ease them back; a
## wrong move and the line breaks: they surge in, and whoever is in the way
## (the guard, a drip stand) goes over. Plain fixed-step code with a seeded
## random, so it plays out the same on every phone.

const STEP := 1.0 / 60.0
const RADIUS := 0.22
## How hard overlapping bodies push apart (per metre of overlap).
const STIFF := 70.0
## How hard each body is pulled to its spot, and how quickly it slows.
const PULL := 5.0
const DAMP := 3.6
const FASTEST := 2.4
## How far along the way to the desk the spots creep at full pressure, and
## when the line breaks.
const REACH := 0.32
const SURGE_REACH := 0.62
## Shoves from the back: how often, and how hard at full pressure.
const SHOVE_EVERY := 0.3
const SHOVE := 2.2
## A body hit this hard goes down for a moment.
const KNOCK_DOWN := 1.15
const DOWN_TIME := 1.6
## Leaving: one after another through the door.
const LEAVE_GAP := 0.7

var bodies: Array[Dictionary] = []
## 0 (calm) to 1 (about to break).
var pressure := 0.45
var surge := false
var leaving := false
## Where they all want to go (the desk) and where they leave by (the door).
var goal := Vector2.ZERO
var exit := Vector2.ZERO
var area: WalkArea
## Bodies knocked down so far (each counted once).
var falls := 0

var _rng: SeededRandom
var _left := 0.0
var _clock := 0.0
var _leave_clock := 0.0


func _init(towards: Vector2 = Vector2.ZERO, out_by: Vector2 = Vector2.ZERO, walk: WalkArea = null, with_seed: int = 1) -> void:
	goal = towards
	exit = out_by
	area = walk
	_rng = SeededRandom.new(with_seed)


## Adds a body standing at home. A heavy one shoves less and is shoved less;
## a fixed one (someone sitting, a bench) never moves.
func add(home: Vector2, mass: float = 1.0, fixed: bool = false, radius: float = RADIUS) -> int:
	bodies.append({"p": home, "v": Vector2.ZERO, "home": home, "mass": mass, "fixed": fixed, "r": radius, "gone": false,
		"down": 0.0, "fell": false, "shove_in": _rng.range_float(0.0, SHOVE_EVERY), "hit": 0.0})
	return bodies.size() - 1


## The line breaks: everyone surges towards the desk at once.
func break_line() -> void:
	surge = true
	pressure = 1.0


## Everyone goes, one after another, out of the door.
func leave() -> void:
	if leaving:
		return
	leaving = true
	surge = false
	_leave_clock = 0.0


## Where a body is being pulled to right now.
func spot_for(index: int) -> Vector2:
	var body := bodies[index]
	var home: Vector2 = body["home"]
	if leaving:
		return exit if _leave_clock >= index * LEAVE_GAP else home
	var reach := SURGE_REACH if surge else REACH * pressure
	return home + (goal - home) * reach


func tick(delta: float) -> void:
	_left += minf(delta, 0.25)
	while _left >= STEP:
		_left -= STEP
		_step()


func _step() -> void:
	_clock += STEP
	if leaving:
		_leave_clock += STEP
	var pushes: Array[Vector2] = []
	pushes.resize(bodies.size())
	for index in bodies.size():
		pushes[index] = Vector2.ZERO
	# Bodies in each other's way push apart; a hard meeting knocks one down.
	for first in bodies.size():
		var a := bodies[first]
		if a["gone"]:
			continue
		for second in range(first + 1, bodies.size()):
			var b := bodies[second]
			if b["gone"]:
				continue
			var gap: Vector2 = (b["p"] as Vector2) - (a["p"] as Vector2)
			var far := gap.length()
			var overlap := float(a["r"]) + float(b["r"]) - far
			if overlap <= 0.0:
				continue
			var normal := gap / far if far > 0.0001 else Vector2(1, 0)
			var push := normal * overlap * STIFF
			pushes[first] -= push / float(a["mass"])
			pushes[second] += push / float(b["mass"])
			var closing := ((a["v"] as Vector2) - (b["v"] as Vector2)).dot(normal)
			if closing > KNOCK_DOWN:
				# Whoever was hit (the slower one) goes down.
				var hit := b if (b["v"] as Vector2).length() < (a["v"] as Vector2).length() else a
				_knock(hit)
	for index in bodies.size():
		var body := bodies[index]
		if body["gone"] or body["fixed"]:
			continue
		var p: Vector2 = body["p"]
		var v: Vector2 = body["v"]
		var accel: Vector2 = pushes[index]
		if float(body["down"]) > 0.0:
			# On the floor: sliding to a stop, then getting up.
			body["down"] = float(body["down"]) - STEP
			accel += -v * DAMP * 2.0
		else:
			var want := spot_for(index)
			var drive := PULL * (0.6 + pressure) * (1.6 if surge else 1.0)
			accel += (want - p) * drive - v * DAMP
			# Shoves from the back, harder as the pressure rises (and none
			# once they are leaving).
			body["shove_in"] = float(body["shove_in"]) - STEP
			if float(body["shove_in"]) <= 0.0:
				body["shove_in"] = SHOVE_EVERY * _rng.range_float(0.6, 1.4)
				if not leaving:
					var toward := (goal - p).normalized()
					var kick := toward.rotated(_rng.range_float(-1.1, 1.1)) * SHOVE * pressure * _rng.range_float(0.3, 1.0)
					v += kick / float(body["mass"])
		v += accel * STEP
		if v.length() > FASTEST:
			v = v.normalized() * FASTEST
		var next := p + v * STEP
		if area != null and not area.is_walkable(next):
			# Against a wall or a bed: slide along it if possible.
			var along_x := Vector2(next.x, p.y)
			var along_z := Vector2(p.x, next.y)
			if area.is_walkable(along_x):
				next = along_x
				v.y = 0.0
			elif area.is_walkable(along_z):
				next = along_z
				v.x = 0.0
			else:
				next = p
				v = Vector2.ZERO
		body["p"] = next
		body["v"] = v
		if leaving and next.distance_to(exit) < 0.35:
			body["gone"] = true


func _knock(body: Dictionary) -> void:
	if body["fixed"] or float(body["down"]) > 0.0:
		return
	body["down"] = DOWN_TIME
	if not body["fell"]:
		body["fell"] = true
		falls += 1


## Is this body on the floor right now (0 standing, up to 1 flat)?
func down_share(index: int) -> float:
	var left := float(bodies[index]["down"])
	if left <= 0.0:
		return 0.0
	# Over in a quarter of a second, up again over the last half second.
	var gone := DOWN_TIME - left
	return clampf(minf(gone / 0.25, left / 0.5), 0.0, 1.0)


## Everyone still here has left.
func all_gone() -> bool:
	for body in bodies:
		if not body["gone"] and not body["fixed"]:
			return false
	return true


## The middle of the crowd (for the camera).
func middle() -> Vector2:
	var sum := Vector2.ZERO
	var count := 0
	for body in bodies:
		if not body["gone"] and not body["fixed"]:
			sum += body["p"]
			count += 1
	return sum / count if count > 0 else goal

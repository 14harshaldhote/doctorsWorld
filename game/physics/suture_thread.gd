class_name SutureThread
extends RefCounted
## The thread of a stitch being pulled tight (physics part 3): a chain of
## points held a fixed distance apart (Verlet), fixed at the stitch in the
## skin and at the needle holder in your hand. Slack, it sags onto the
## skin; pulled, it goes straight and the wound's edges draw together.
## Plain code; OperatingTable draws it as a thin tube.
##
## Positions are in metres in the station's space (it only draws).

const POINTS := 14
const STEP := 1.0 / 60.0
const GRAVITY := Vector3(0, -2.5, 0)
const DAMP := 0.92

## How long the free thread is (metres, drawn twice life size like the skin).
var length := 0.12
var points := PackedVector3Array()
var _last := PackedVector3Array()
var _left := 0.0
## The skin's height under the thread, so it lies on it instead of through it.
var floor_y := 0.0


func _init(from: Vector3 = Vector3.ZERO, to: Vector3 = Vector3(0.1, 0, 0), thread_length: float = 0.12) -> void:
	length = thread_length
	points.resize(POINTS)
	_last.resize(POINTS)
	for index in POINTS:
		var at := from.lerp(to, index / float(POINTS - 1))
		points[index] = at
		_last[index] = at


## Moves both ends (the stitch and the needle) and lets the rest follow.
func tick(delta: float, from: Vector3, to: Vector3) -> void:
	_left += minf(delta, 0.1)
	while _left >= STEP:
		_left -= STEP
		_step(from, to)


func _step(from: Vector3, to: Vector3) -> void:
	for index in range(1, POINTS - 1):
		var now := points[index]
		var moved := (now - _last[index]) * DAMP
		_last[index] = now
		points[index] = now + moved + GRAVITY * STEP * STEP
	points[0] = from
	points[POINTS - 1] = to
	var piece := length / (POINTS - 1)
	for round_ in 6:
		for index in range(POINTS - 1):
			var a := points[index]
			var b := points[index + 1]
			var gap := b - a
			var far := gap.length()
			if far < 0.00001:
				continue
			var fix := gap * ((far - piece) / far) * 0.5
			if index == 0:
				points[index + 1] = b - fix * 2.0
			elif index + 1 == POINTS - 1:
				points[index] = a + fix * 2.0
			else:
				points[index] = a + fix
				points[index + 1] = b - fix
		points[0] = from
		points[POINTS - 1] = to
		for index in range(1, POINTS - 1):
			if points[index].y < floor_y:
				points[index].y = floor_y


## How taut it is: 0 slack, 1 straight between its ends (or stretched).
func taut(from: Vector3, to: Vector3) -> float:
	return clampf(from.distance_to(to) / maxf(length, 0.0001), 0.0, 1.0)

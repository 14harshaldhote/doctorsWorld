class_name OperationFeel
extends RefCounted
## What the hands feel in an operation (1.38.1): the skin giving way under
## the blade, the thread tightening, a stitch going through, the suction
## gurgling, a bleed being held until it stops, and the small double knock of
## a wrong decision. It only watches the operation; see Feel.

## A cut faster than this many points a second is as hard as it gets.
const FAST := 40.0
## The finger has stopped when nothing was cut for this long (seconds).
const RESTS := 0.12
## The gurgle of the suction, times a second.
const GURGLE := 8.0
## What goes on for longer than this gets softer, down to EASED of it.
const TIRING := 1.5
const EASED := 0.5

var _points := 0
var _speed := 0.0
var _still := 0.0
var _stitches := 0
var _wrong := 0
var _working := false
var _long := 0.0


func tick(op: OperationTask, delta: float) -> void:
	if op == null:
		return
	if op.decisions_wrong > _wrong:
		Feel.play("stop")
	_wrong = op.decisions_wrong
	if op.stitches.size() > _stitches:
		Feel.play("snap")
	_stitches = op.stitches.size()
	var working := op.phase == "act"
	if _working and not working and not op.finished:
		Feel.play("done")
	_working = working
	var felt := _under_the_finger(op, delta) if working else Vector2.ZERO
	if felt.x > 0.0:
		_long += delta
		Feel.hold(felt.x, felt.y)
	else:
		_long = 0.0
		Feel.let_go()


## How hard and how crisp it is now, or nothing.
func _under_the_finger(op: OperationTask, delta: float) -> Vector2:
	if op.action == "trace":
		return _blade(op, delta)
	_points = 0
	_speed = 0.0
	if op.action == "stitch" and not op.pull.is_empty():
		var tight := clampf(float(op.pull["tension"]) / OperationTask.TEAR, 0.0, 1.0)
		return Vector2(lerpf(0.12, 0.7, tight), lerpf(0.4, 0.9, tight)) if tight > 0.05 else Vector2.ZERO
	if not op.holding:
		return Vector2.ZERO
	var share := clampf(op.hold_time / maxf(op.hold_needed(), 0.1), 0.0, 1.0)
	if op.action == "fill":
		return Vector2(lerpf(0.15, 0.4, clampf(op.fill_level, 0.0, 1.0)) * _easier(), 0.1)
	if op.in_hand == "suction":
		return Vector2((0.35 + 0.15 * sin(_long * TAU * GURGLE)) * _easier(), 0.15)
	# Pressing on something until it holds: firmer all the way.
	return Vector2(lerpf(0.3, 0.55, share), 0.2)


func _blade(op: OperationTask, delta: float) -> Vector2:
	var points := op.trace.size()
	if op.tracing and _points == 0 and points > 0:
		Feel.play("cut")
	var more := maxi(0, points - _points)
	_points = points
	_still = 0.0 if more > 0 else _still + delta
	_speed = lerpf(_speed, more / maxf(delta, 0.001), minf(1.0, delta * 12.0))
	if not op.tracing or points < 2 or _still > RESTS:
		return Vector2.ZERO
	return Vector2(lerpf(0.25, 0.45, clampf(_speed / FAST, 0.0, 1.0)), 0.35)


func _easier() -> float:
	return lerpf(1.0, EASED, clampf(_long / TIRING - 1.0, 0.0, 1.0))

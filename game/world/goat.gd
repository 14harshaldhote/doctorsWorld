class_name Goat
extends Node3D
## A goat that has wandered into casualty (stage 26, one of the director's
## silly moments): low-poly, in by the door, along the front of the benches
## where everybody sees it, bleating. It stops at somebody's knees, eats the
## token out of their lap, chews it looking straight at you, and leaves the
## way it came with the rest still in its mouth. It frees itself when it's gone.

signal gone
## It has the token.
signal bitten

const SPEED := 0.9
const COAT := Color("#EDE6D8")
const PATCH := Color("#8A6A4C")
const HORN := Color("#5C5040")
const HOOF := Color("#3A3430")
const PAPER := Color("#FBFAF3")
## How long it stops, and when in that time the token goes.
const PAUSE := 4.2
const BITE := 1.5

## Where it walks, in its parent's space, corner by corner.
var path: Array[Vector3] = []
## The corner it stops at (none: half way), and what it eats there, if
## anybody has something (a point in its parent's space).
var stop_at := -1
var token_at: Variant = null
## The token: in a lap at first, then in its mouth.
var token: MeshInstance3D
var _legs: Array[Node3D] = []
var _head: Node3D
var _walked := 0.0
var _length := 0.0
var _stop := 0.0
var _clock := 0.0
var _bleats := 0
var _pause_left := PAUSE
var _has_token := false


func _ready() -> void:
	name = "Goat"
	var body := LowPoly.box(Vector3(0.36, 0.3, 0.7), COAT, "Body")
	LowPoly.put(self, body, Vector3(0, 0.5, 0))
	LowPoly.put(self, LowPoly.box(Vector3(0.37, 0.16, 0.26), PATCH, "Patch"), Vector3(0, 0.58, -0.12))
	_head = LowPoly.joint(self, "Head", Vector3(0, 0.66, 0.38))
	LowPoly.put(_head, LowPoly.box(Vector3(0.2, 0.22, 0.32), COAT, "Face"), Vector3(0, 0.04, 0.12))
	LowPoly.put(_head, LowPoly.box(Vector3(0.21, 0.08, 0.1), PATCH, "Nose"), Vector3(0, -0.02, 0.27))
	for side in [-1.0, 1.0]:
		LowPoly.put(_head, LowPoly.box(Vector3(0.16, 0.05, 0.08), COAT, "Ear"), Vector3(side * 0.16, 0.08, 0.02),
			Vector3(0, 0, side * -0.5))
		LowPoly.put(_head, LowPoly.cylinder(0.0, 0.03, 0.18, 4, HORN, "Horn"), Vector3(side * 0.06, 0.2, -0.02),
			Vector3(-0.6, 0, 0))
		LowPoly.put(_head, LowPoly.box(Vector3(0.035, 0.035, 0.035), HOOF, "Eye"), Vector3(side * 0.1, 0.08, 0.18))
	LowPoly.put(_head, LowPoly.box(Vector3(0.06, 0.12, 0.05), COAT, "Beard"), Vector3(0, -0.13, 0.2))
	LowPoly.put(self, LowPoly.box(Vector3(0.07, 0.12, 0.05), COAT, "Tail"), Vector3(0, 0.66, -0.37), Vector3(0.5, 0, 0))
	for corner: Vector2 in [Vector2(-0.12, 0.26), Vector2(0.12, 0.26), Vector2(-0.12, -0.26), Vector2(0.12, -0.26)]:
		var hip := LowPoly.joint(self, "Leg%d" % (_legs.size() + 1), Vector3(corner.x, 0.38, corner.y))
		LowPoly.put(hip, LowPoly.box(Vector3(0.07, 0.34, 0.07), COAT, "Shin"), Vector3(0, -0.17, 0))
		LowPoly.put(hip, LowPoly.box(Vector3(0.08, 0.05, 0.08), HOOF, "Hoof"), Vector3(0, -0.355, 0))
		_legs.append(hip)
	add_child(LowPoly.shadow_blob(0.42, Vector2(0.8, 1.3)))
	if path.size() < 2:
		return
	position = path[0]
	rotation.y = _towards(path[0], path[1])
	for corner in range(1, path.size()):
		_length += path[corner - 1].distance_to(path[corner])
		if corner == stop_at:
			_stop = _length
	if stop_at <= 0:
		_stop = _length * 0.5
	if token_at != null:
		token = LowPoly.box(Vector3(0.13, 0.006, 0.18), PAPER, "Token")
		token.top_level = true
		add_child(token)
		token.global_position = (get_parent() as Node3D).to_global(token_at)


static func _towards(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)


## Where it is after so many metres, and which way it is walking.
func _along(walked: float) -> Array:
	var left := walked
	for corner in range(1, path.size()):
		var leg := path[corner - 1].distance_to(path[corner])
		if left <= leg or corner == path.size() - 1:
			return [path[corner - 1].lerp(path[corner], clampf(left / maxf(leg, 0.001), 0.0, 1.0)),
				_towards(path[corner - 1], path[corner])]
		left -= leg
	return [path[0], rotation.y]


## Moves the goat on (the ward ticks it, so tests can walk it out).
func tick(delta: float) -> void:
	if path.size() < 2 or _length <= 0.0:
		_leave()
		return
	_clock += delta
	# It stops to look round, and to eat: it is a goat, after all.
	var pausing := false
	if _walked < _stop or _pause_left <= 0.0:
		_walked = minf(_length if _pause_left <= 0.0 else _stop, _walked + SPEED * delta)
	else:
		pausing = true
		_pause_left -= delta
	var now := _along(_walked)
	var stride := _clock * 9.0 if not pausing else 0.0
	position = (now[0] as Vector3) + Vector3(0, absf(sin(stride)) * 0.03, 0)
	for index in _legs.size():
		_legs[index].rotation.x = sin(stride + (PI if index in [1, 2] else 0.0)) * 0.5
	var facing := float(now[1])
	if pausing and token_at != null:
		facing = _towards(position, token_at)
	rotation.y = lerp_angle(rotation.y, facing, minf(1.0, delta * 5.0))
	_nod(pausing, delta)
	if _bleats == 0 and _clock > 0.4 or _bleats == 1 and pausing and (token_at == null or _has_token):
		_bleats += 1
		Sfx.play(self, "bleat", -4.0)
	if _walked >= _length:
		_leave()


## How long it has stood at its stop (0 before it gets there).
func pausing_for() -> float:
	return PAUSE - _pause_left


## The head: down to the token and up again with it, chewing, or only a look
## round when there is nothing to eat.
func _nod(pausing: bool, delta: float) -> void:
	var at := PAUSE - _pause_left
	var turn := 0.0
	var dip := 0.0
	if pausing and token_at == null:
		turn = sin(_clock * 1.7) * 0.35
	elif pausing and at < BITE:
		dip = smoothstep(0.7, BITE - 0.15, at) * 0.55
	elif _has_token:
		dip = sin(_clock * 11.0) * 0.07 if pausing else 0.0
		# Straight at whoever is looking.
		turn = clampf(wrapf(-rotation.y, -PI, PI), -1.1, 1.1) if pausing else 0.0
	_head.rotation.y = lerpf(_head.rotation.y, turn, minf(1.0, delta * 5.0))
	_head.rotation.x = lerpf(_head.rotation.x, dip, minf(1.0, delta * 9.0))
	if token != null and not _has_token and pausing and at >= BITE:
		_has_token = true
		token.top_level = false
		token.reparent(_head, false)
		token.position = Vector3(0.05, -0.05, 0.33)
		token.rotation = Vector3(0.5, 0.2, 0.1)
		bitten.emit()


func _leave() -> void:
	if is_queued_for_deletion():
		return
	gone.emit()
	queue_free()

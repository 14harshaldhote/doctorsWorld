class_name BedRoll
extends RefCounted
## A bed on its wheels (1.40.0). In the player's own room nobody is suddenly
## lying where nobody lay: the empty bed is pushed out at one end, and the
## next one is wheeled in at the other with somebody in it, who stops a
## hand's breadth too late, as they do.

## How far off it comes from, in its own metres: out of the picture.
const AWAY := 2.9
## Seconds to roll out, and in, and how far it rolls on before it stands.
const GOES := 0.7
const COMES := 1.35
const TOO_FAR := 0.045
const SETTLES := 0.3

## "" while it stands, "out" or "in".
var way := ""

var _bed: Node3D
var _lying: AvatarRig
var _lies_at := Vector3.ZERO
var _along := Vector3.RIGHT
var _side := 1.0
var _time := 0.0
var _with: AvatarRig
var _with_at := Vector3.ZERO


## bed: the furniture. lying: who comes with it. along: the bed's own length,
## where lying's place is measured. side: the end it comes from (1 or -1).
## empty_first: an empty bed stands there and has to go. company: whoever
## walks beside it.
func start(bed: Node3D, lying: AvatarRig, along: Vector3, side: float, empty_first: bool, company: AvatarRig = null) -> void:
	stand()
	_bed = bed
	_lying = lying
	_lies_at = lying.position if lying != null else Vector3.ZERO
	_along = along
	_side = side
	_with = company
	_with_at = company.position if company != null else Vector3.ZERO
	_time = 0.0
	way = "out" if empty_first else "in"
	_place()


func rolling() -> bool:
	return not way.is_empty()


## Rolls on. Returns what has just happened: "in" when the next bed sets
## off, "there" when it hits the spot, "stands" when it is still.
func tick(delta: float) -> String:
	if not rolling():
		return ""
	if not is_instance_valid(_bed) or (_lying != null and not is_instance_valid(_lying)):
		way = ""
		return "stands"
	var before := _time
	_time += delta
	var happened := ""
	if way == "out" and _time >= GOES:
		way = "in"
		_time = 0.0
		happened = "in"
	elif way == "in" and before < COMES and _time >= COMES:
		happened = "there"
	elif way == "in" and _time >= COMES + SETTLES:
		stand()
		return "stands"
	_place()
	return happened


## Everything where it belongs, at once.
func stand() -> void:
	if not rolling():
		return
	way = ""
	if is_instance_valid(_bed):
		_bed.position.x = 0.0
	if _lying != null and is_instance_valid(_lying):
		_lying.position = _lies_at
		_lying.visible = true
	if _with != null and is_instance_valid(_with):
		_with.position = _with_at
		_with.moving = 0.0
	_lying = null
	_with = null


## How far off it is now, along its length.
func off() -> float:
	match way:
		"out":
			return -_side * AWAY * pow(clampf(_time / GOES, 0.0, 1.0), 2.0)
		"in":
			if _time < COMES:
				# A push, a long roll, and it hardly slows down in time.
				var left := 1.0 - _time / COMES
				return lerpf(-TOO_FAR, AWAY, pow(left, 1.6)) * _side
			return -TOO_FAR * _side * (1.0 - smoothstep(0.0, SETTLES, _time - COMES))
	return 0.0


func _place() -> void:
	_bed.position.x = off()
	# Whoever is on the next bed isn't there while the empty one leaves.
	var theirs := off() if way == "in" else _side * AWAY
	if _lying != null:
		_lying.position = _lies_at + _along * theirs
		_lying.visible = way == "in"
	if _with != null and is_instance_valid(_with):
		_with.position = _with_at + Vector3(theirs, 0, 0)
		_with.moving = 0.8 if way == "in" and _time < COMES * 0.92 else 0.0
		if _with.moving > 0.0:
			_with.rotation.y = -PI / 2.0 * _side

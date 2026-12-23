class_name RoomAnchor
extends RefCounted
## Where something stands in the player's real room (1.36.0): the operating
## theatre, a patient's bed or the model of Ward 4.
##
## A phone's first idea of where a floor is tends to be five or ten
## centimetres out, and it only finds out as somebody walks about. A bed kept
## at the first height would slide over the real floor with every step (by
## more than a foot's length on some of the real walks in docs/SAFETY.md), so
## the bed settles onto the floor as the phone learns where that is: along
## the line it is being looked at, so it never seems to jump.

## Metres a second the bed settles: slowly while the player stands still,
## faster while they walk, when nobody can tell.
const SETTLE := 0.03
const SETTLE_WALKING := 0.12
## Nearer than this is right. What has settled stays where it is, like a
## line in Apple's Measure, until the phone finds it further out than this.
const NEAR_ENOUGH := 0.004
const LEAVE_IT := 0.02
## Seconds the measured floor has to hold still, and by how much, before
## the first putting down; and how long to wait for that at most.
const SURE_FOR := 0.7
const SURE_WITHIN := 0.015
const SURE_BY := 5.0

## Where it stands and which way it faces (its front towards +z when 0).
var at := Vector3.ZERO
var facing := 0.0

var _held: Variant = null
var _turned := 0.0
var _eye: Variant = null
var _pace := 0.0
var _floor := 0.0
var _still := 0.0
var _watched := 0.0
var _settled := false


## Stands it where the phone points, its front to whoever holds the phone.
func aim(link: TableLink) -> void:
	at = link.spot
	var back := link.pose.origin - at
	facing = atan2(back.x, back.z)
	_held = null
	_eye = null


## Stands it somewhere else, where there is room for it.
func stand(where: Vector3, turned: float) -> void:
	at = where
	facing = turned
	_held = null
	_eye = null
	_settled = false


## The room is taken to be this many times what it was (TableLink.resize).
func resize(by: float) -> void:
	at *= by
	_held = (_held as Vector3) * by if _held != null else null
	_eye = (_eye as Vector3) * by if _eye != null else null
	_floor *= by


## While a floor is looked for: true once the phone is sure how high it is,
## or has had long enough.
func sure(link: TableLink, delta: float) -> bool:
	if link.spot == null or not link.steady:
		_still = 0.0
		return false
	_watched += delta
	var height := (link.spot as Vector3).y
	if not link.measured or absf(height - _floor) > SURE_WITHIN:
		_still = 0.0
		_floor = height
	else:
		_still += delta
	return _still >= SURE_FOR or _watched >= SURE_BY


## Starts looking for a floor afresh.
func forget() -> void:
	_held = null
	_eye = null
	_still = 0.0
	_watched = 0.0


## Every new picture: goes along with what the phone has learnt.
func follow(link: TableLink, delta: float) -> void:
	if not link.steady or delta <= 0.0:
		_eye = null
		return
	if link.held != null:
		var now := link.held as Vector3
		if _held != null and (now != _held or link.turned != _turned):
			# The phone has put its whole map right, and itself with it: the
			# bed goes along, and nothing is seen to move.
			var by := wrapf(link.turned - _turned, -PI, PI)
			at = now + Basis(Vector3.UP, by) * (at - (_held as Vector3))
			facing = wrapf(facing + by, -PI, PI)
		_held = now
		_turned = link.turned
	var eye := link.pose.origin
	var pace := 0.0 if _eye == null else (eye - (_eye as Vector3)).length() / delta
	_pace = lerpf(_pace, minf(pace, 1.5), clampf(delta * 6.0, 0.0, 1.0))
	_eye = eye
	if link.level != null:
		_settle(eye, float(link.level) - at.y, delta)


## Up or down by "off", along the line from the eye, so that the feet of the
## bed stay on the bit of floor they are seen on.
func _settle(eye: Vector3, off: float, delta: float) -> void:
	if absf(off) < (LEAVE_IT if _settled else NEAR_ENOUGH):
		_settled = true
		return
	_settled = false
	var most := lerpf(SETTLE, SETTLE_WALKING, clampf(_pace / 0.4, 0.0, 1.0)) * delta
	var by := clampf(off * minf(1.0, delta * 3.0), -most, most)
	var line := at - eye
	at += line * (by / line.y) if line.y < -0.4 else Vector3(0, by, 0)

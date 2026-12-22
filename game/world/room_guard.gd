class_name RoomGuard
extends RefCounted
## Looks after whoever is walking about their own room with the theatre
## round them (1.35.0). A phone held up hides what's behind it, so while the
## real camera is on this watches how the phone moves and says when to stop:
## walking fast or backwards, leaving the clear bit of floor, climbing on
## something, going down a step, a dark room, or a quarter of an hour on
## their feet. The theatre then gets out of the way (InsideTheatre) and the
## operation waits until they say they're ready.
##
## Only the phone's place and its light reading are used, and nothing about
## them is kept.

## Metres a second: an easy stroll is about 1.
const FAST := 1.5
const FAST_FOR := 0.3
## Backwards: how fast counts, how far gets a word, and how far a stop.
const BACK := 0.25
const BACK_SAY := 0.5
const BACK_STOP := 1.1
## Metres from the middle of the theatre: its trolley is 2 away.
const EDGE := 3.0
## Higher than a phone held by somebody standing on the floor.
const HIGH := 2.05
## Lower than it was when they started, while walking: a step down.
const DOWN := 0.45
const FOR := 0.4
## Lux, or near enough: an ordinary room is a few hundred.
const DARK := 60.0
const DARK_FOR := 3.0
## Seconds on their feet before a rest.
const REST := 900.0
## Faster than this between two pictures isn't walking: the phone has found
## its place again.
const JUMP := 6.0

## True once the player has said the floor is clear, until the game closes.
static var agreed := false
## Seconds in a real room since the last rest, whichever operation.
static var on_feet := 0.0

## Why the theatre has stopped, a key of "stops" in story/inside.json, or "".
var stopped := ""
## Something to mention without stopping, a key of "notes", or "".
var note := ""
## How fast the phone goes across the floor, metres a second.
var speed := 0.0

var _was: Variant = null
var _going := Vector2.ZERO
var _backwards := 0.0
var _times := {}


## The phone's place now, in the room's own metres. middle: the middle of
## the theatre on the floor, and tall: how high the phone was at the start.
func tick(pose: Transform3D, middle: Vector3, tall: float, lux: float, sure: bool, delta: float) -> void:
	note = ""
	if delta <= 0.0:
		return
	on_feet += delta
	if not sure or _was == null:
		_was = pose.origin if sure else null
		speed = move_toward(speed, 0.0, delta * 2.0)
		return
	var moved := pose.origin - (_was as Vector3)
	_was = pose.origin
	var step := Vector2(moved.x, moved.z) / delta
	if step.length() > JUMP:
		_going = Vector2.ZERO
		return
	_going = _going.lerp(step, clampf(delta * 8.0, 0.0, 1.0))
	speed = _going.length()
	var ahead := Vector2(-pose.basis.z.x, -pose.basis.z.z)
	var back := _going.dot(-ahead.normalized()) if ahead.length() > 0.3 else 0.0
	_backwards = _backwards + back * delta if back > BACK else maxf(0.0, _backwards - delta * 0.8)
	var height := pose.origin.y - middle.y
	if _long("fast", speed > FAST, FAST_FOR, delta):
		stopped = "fast"
	elif _backwards > BACK_STOP:
		stopped = "back"
	elif _long("far", Vector2(pose.origin.x - middle.x, pose.origin.z - middle.z).length() > EDGE, FOR, delta):
		stopped = "far"
	elif _long("high", height > maxf(HIGH, tall + 0.3), FOR, delta):
		stopped = "high"
	elif _long("low", height < tall - DOWN and speed > 0.3, FOR, delta):
		stopped = "low"
	elif on_feet > REST:
		stopped = "rest"
	if not stopped.is_empty():
		return
	if _backwards > BACK_SAY:
		note = "back"
	elif _long("dark", lux < DARK, DARK_FOR, delta):
		note = "dark"


## While stopped: only how fast they still go.
func watch(pose: Transform3D, sure: bool, delta: float) -> void:
	var reason := stopped
	var feet := on_feet
	tick(pose, pose.origin, 1000.0, 1000.0, sure, delta)
	on_feet = feet
	stopped = reason
	note = ""


func _long(what: String, true_now: bool, enough: float, delta: float) -> bool:
	_times[what] = float(_times.get(what, 0.0)) + delta if true_now else 0.0
	return float(_times[what]) >= enough


## True when whatever stopped them is over: standing still, and back where
## the floor is clear.
func calm(pose: Transform3D, middle: Vector3) -> bool:
	return speed < 0.3 and (stopped != "far"
		or Vector2(pose.origin.x - middle.x, pose.origin.z - middle.z).length() < EDGE - 0.2) \
		and (stopped != "high" or pose.origin.y - middle.y < HIGH)


func carry_on() -> void:
	if stopped == "rest":
		on_feet = 0.0
	stopped = ""
	_backwards = 0.0
	_times.clear()


## How much of the real room shows through the theatre: none standing
## still, more the faster they go, all of it when stopped.
func see_through() -> float:
	return 1.0 if not stopped.is_empty() else clampf((speed - 0.3) / 0.7, 0.0, 1.0) * 0.6

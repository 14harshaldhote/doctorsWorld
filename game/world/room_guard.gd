class_name RoomGuard
extends RefCounted
## Looks after whoever is walking about their own room with the theatre
## round them (1.35.0). A phone held up hides what's behind it, so while the
## real camera is on this watches how the phone moves and says when to stop:
## walking fast or backwards, walking up to a wall or a chair (RoomMap) or to
## where the ground drops away, leaving the clear bit of floor, climbing on
## something, going down a step, a dark room, or a quarter of an hour on
## their feet. The theatre then gets out of the way (InsideTheatre) and the
## operation waits until they say they're ready.
##
## Outdoors is the same with less patience: the phone can't tell where it is
## (its light reading is much the same under a lamp and under the sun), so
## the player is asked, and "outside" says what they answered.
##
## Only the phone's place and its light reading are used, and nothing about
## them is kept.

## How far in front of whoever holds it a phone is. They are what matters:
## somebody turning round on the spot swings the phone about but goes
## nowhere.
const ARMS := 0.4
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
## Outdoors there is the sun as well.
const REST_OUTSIDE := 600.0
## Faster than this between two pictures isn't walking: the phone has found
## its place again.
const JUMP := 6.0

## Metres between them and something real ahead, while walking: when it
## starts to show, gets a word, and stops them. The phone goes ARMS in front
## of them, so it gets there first, and the faster they go the more room
## they need: "SOON" seconds of it.
const SHOW := 1.3
const CLOSE_SAY := 0.75
const CLOSE_STOP := 0.45
const SOON := 0.4
const CLOSE_FOR := 0.1
## Slower than this somebody edging past a chair only gets a word, and the
## room showing through. Where the ground drops they stop sooner.
const CLOSE_FROM := 0.55
const EDGE_FROM := 0.35
## How far ahead it looks.
const LOOK_AHEAD := 2.0
## Walking as fast as this the room starts to show through, and as fast as
## this it shows as much as it ever does.
const SHOW_FROM := 0.6
const SHOW_ALL := 1.3
## A note is not said again for this long.
const SAID_FOR := 20.0
## Nobody has looked at the floor this far ahead of them.
const BLIND := 0.6

## True once the player has said the floor is clear, until the game closes.
static var agreed := false
## True when they said they are outdoors.
static var outside := false
## True when the player said they are in a chair and stay there.
static var sitting := false
## Seconds in a real room since the last rest, whichever operation.
static var on_feet := 0.0

## Why the theatre has stopped, a key of "stops" in story/inside.json, or "".
var stopped := ""
## True while they kneel by somebody on the floor: low is where they belong.
var kneeling := false
## Something to mention without stopping, a key of "notes", or "".
var note := ""
## How fast they go across the floor, metres a second.
var speed := 0.0
## Metres to something real in front of them, up to LOOK_AHEAD.
var ahead := LOOK_AHEAD

var _was: Variant = null
var _held_was := Vector2.ZERO
var _going := Vector2.ZERO
var _backwards := 0.0
var _times := {}
var _said := {}


## The phone's place now, in the room's own metres. middle: the middle of
## the theatre on the floor, and tall: how high the phone was at the start.
func tick(pose: Transform3D, middle: Vector3, tall: float, lux: float, sure: bool, delta: float, room: RoomMap = null) -> void:
	note = ""
	for what: String in _said:
		_said[what] = float(_said[what]) - delta
	if delta <= 0.0:
		return
	on_feet += delta
	var at := standing(pose)
	var held := Vector2(pose.origin.x, pose.origin.z)
	if not sure or _was == null:
		_was = at if sure else null
		_held_was = held
		speed = move_toward(speed, 0.0, delta * 2.0)
		return
	# Somebody who turns the phone in their hand, or turns round with it at
	# arm's length, hasn't gone anywhere: a step moves them and the phone.
	var step := at - (_was as Vector2)
	var moved := held - _held_was
	step = (step if step.length() < moved.length() else moved) / delta
	_was = at
	_held_was = held
	if step.length() > JUMP:
		_going = Vector2.ZERO
		return
	_going = _going.lerp(step, clampf(delta * 8.0, 0.0, 1.0))
	speed = _going.length()
	var back := -_going.dot(facing(pose))
	_backwards = _backwards + back * delta if back > BACK else maxf(0.0, _backwards - delta * 0.8)
	var height := pose.origin.y - middle.y
	ahead = LOOK_AHEAD
	if room != null and speed > 0.2:
		ahead = room.room_ahead(at, _going, LOOK_AHEAD)
	var needs := speed * SOON
	var hurry := EDGE_FROM if room != null and room.hit == RoomMap.DROP else CLOSE_FROM
	if _long("close", ahead < CLOSE_STOP + needs and speed > hurry, CLOSE_FOR, delta):
		stopped = "edge" if room.hit == RoomMap.DROP else "close"
	elif _long("fast", speed > FAST, FAST_FOR, delta):
		stopped = "fast"
	elif _backwards > BACK_STOP:
		stopped = "back"
	elif _long("far", at.distance_to(Vector2(middle.x, middle.z)) > EDGE, FOR, delta):
		stopped = "far"
	elif _long("high", height > maxf(HIGH, tall + 0.3), FOR, delta):
		stopped = "high"
	elif _long("low", not kneeling and height < tall - DOWN and speed > 0.3, FOR, delta):
		stopped = "low"
	elif on_feet > (REST_OUTSIDE if outside else REST):
		stopped = "rest"
	if not stopped.is_empty():
		return
	if _backwards > BACK_SAY:
		_mention("back")
	elif _long("close_say", ahead < CLOSE_SAY + needs, 0.2, delta):
		_mention("edge" if room.hit == RoomMap.DROP else "close")
	elif _long("dark", lux < DARK, DARK_FOR, delta):
		_mention("dark")
	elif room != null and at.distance_to(Vector2(middle.x, middle.z)) > 1.6 and _long("blind", speed > 0.3
			and room.what(at + _going.normalized() * BLIND) == RoomMap.UNSEEN
			and room.what(at + _going.normalized() * (BLIND + 0.3)) == RoomMap.UNSEEN, 0.5, delta):
		_mention("blind")


## Says something without stopping, unless it was said a moment ago.
func _mention(what: String) -> void:
	if float(_said.get(what, 0.0)) <= 0.0:
		_said[what] = SAID_FOR
		note = what


## Which way they face, on the floor (x, z). A phone looking straight down
## still has a top edge, and that points forwards.
static func facing(pose: Transform3D) -> Vector2:
	var ahead := -pose.basis.z + pose.basis.y * maxf(0.0, pose.basis.z.y)
	return Vector2(ahead.x, ahead.z).normalized()


## Where they stand, on the floor (x, z).
static func standing(pose: Transform3D) -> Vector2:
	return Vector2(pose.origin.x, pose.origin.z) - facing(pose) * ARMS


## While stopped: only how fast they still go.
func watch(pose: Transform3D, sure: bool, delta: float) -> void:
	var reason := stopped
	var feet := on_feet
	tick(pose, pose.origin, 1000.0, 1000.0, sure, delta)
	on_feet = feet
	stopped = reason
	note = ""


## Which way they go across the floor, and how fast.
func going() -> Vector2:
	return _going


func _long(what: String, true_now: bool, enough: float, delta: float) -> bool:
	_times[what] = float(_times.get(what, 0.0)) + delta if true_now else 0.0
	return float(_times[what]) >= enough


## True when whatever stopped them is over: standing still, and back where
## the floor is clear.
func calm(pose: Transform3D, middle: Vector3) -> bool:
	return speed < 0.3 and (stopped != "far"
		or standing(pose).distance_to(Vector2(middle.x, middle.z)) < EDGE - 0.2) \
		and (stopped != "high" or pose.origin.y - middle.y < HIGH)


func carry_on() -> void:
	if stopped == "rest":
		on_feet = 0.0
	stopped = ""
	_backwards = 0.0
	_times.clear()


## How much of the real room shows through the theatre: none for somebody
## strolling round the table, more the faster they go or the nearer they
## come to something real, all of it when stopped.
func see_through() -> float:
	if not stopped.is_empty():
		return 1.0
	return maxf(clampf(inverse_lerp(SHOW_FROM, SHOW_ALL, speed), 0.0, 1.0) * 0.6,
		clampf(inverse_lerp(SHOW, CLOSE_STOP, ahead), 0.0, 1.0) * 0.85)

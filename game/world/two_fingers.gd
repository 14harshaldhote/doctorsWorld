class_name TwoFingers
extends RefCounted
## Two fingers on whatever stands in the player's room (1.38.1): apart and
## together makes it larger and smaller, round each other turns it, and along
## moves it, as with a photo or a map. The bits of table under the fingers
## stay under them. One finger is never taken for it.

## One movement is never more than this much larger or smaller, and fingers
## nearer to each other than this say nothing (pixels).
const STEP := 1.3
const CLOSE := 12.0
## A quarter turn clicks once, not back and forth on the line (radians).
const PAST := 0.09

var _fingers := {}
var _turned := 0.0
var _quarter := 0
var _at_end := false


func clear() -> void:
	_fingers.clear()
	_turned = 0.0
	_quarter = 0


## What the hand feels of it: a click for every quarter turn, and one when it
## is as large or as small as it gets.
func click(turned: float, at_end: bool) -> void:
	_turned += turned
	if absf(_turned - _quarter * PI / 2.0) >= PI / 2.0 + PAST:
		_quarter += 1 if _turned > _quarter * PI / 2.0 else -1
		Feel.play("quarter")
	if at_end and not _at_end:
		Feel.play("limit")
	_at_end = at_end


func count() -> int:
	return _fingers.size()


## Reads a touch. handle is called with where both fingers were and where
## they are now. True while two of them are down.
func read(event: InputEvent, handle: Callable) -> bool:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var two := _fingers.size() >= 2
		if touch.pressed:
			_fingers[touch.index] = touch.position
		else:
			_fingers.erase(touch.index)
		return two or _fingers.size() >= 2
	var move := event as InputEventScreenDrag
	if move != null and _fingers.has(move.index):
		if _fingers.size() == 2:
			var from: Array[Vector2] = []
			var to: Array[Vector2] = []
			for index: int in _fingers:
				from.append(_fingers[index])
				to.append(move.position if index == move.index else _fingers[index])
			if from[0].distance_to(from[1]) > CLOSE and to[0].distance_to(to[1]) > CLOSE:
				handle.call(from, to)
		_fingers[move.index] = move.position
	return _fingers.size() >= 2


## How much larger a wheel or a trackpad wants it: 1 for anything else.
static func wheel(event: InputEvent) -> float:
	if event is InputEventMagnifyGesture:
		return (event as InputEventMagnifyGesture).factor
	if event is InputEventPanGesture:
		return exp(-(event as InputEventPanGesture).delta.y * 0.05)
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return 1.06 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.06
	return 1.0


static func apart(from: Array[Vector2], to: Array[Vector2]) -> float:
	return clampf(to[0].distance_to(to[1]) / maxf(from[0].distance_to(from[1]), 1.0), 1.0 / STEP, STEP)


## The way from where a finger points to the room: a line from the phone.
static func ray(link: TableLink, pose: Transform3D, screen: Vector2, at: Vector2) -> Vector3:
	var x := at.x / maxf(screen.x, 1.0) * 2.0 - 1.0
	var y := 1.0 - at.y / maxf(screen.y, 1.0) * 2.0
	return pose.basis.orthonormalized() * Vector3((x + float(link.lens[2])) / float(link.lens[0]),
		(y + float(link.lens[3])) / float(link.lens[1]), -1.0).normalized()


## What moves the places on the table that were under the fingers to where
## the fingers are now (x and z), or null for fingers that point past it.
static func on_the_table(link: TableLink, pose: Transform3D, height: float, screen: Vector2, from: Array[Vector2],
		to: Array[Vector2]) -> Variant:
	var spots: Array[Vector2] = []
	for at: Vector2 in from + to:
		var way := ray(link, pose, screen, at)
		if way.y > -0.12:
			return null
		var there := pose.origin + way * ((height - pose.origin.y) / way.y)
		spots.append(Vector2(there.x, there.z))
	var was := spots[1] - spots[0]
	var now := spots[3] - spots[2]
	if was.length() < 0.0001 or now.length() < 0.0001:
		return null
	var by := clampf(now.length() / was.length(), 1.0 / STEP, STEP)
	var lay := Transform2D(was.angle_to(now), Vector2.ZERO).scaled(Vector2.ONE * by)
	lay.origin = (spots[2] + spots[3]) / 2.0 - lay * ((spots[0] + spots[1]) / 2.0)
	return lay

class_name TwoFingers
extends RefCounted
## Two fingers on whatever stands in the player's room (1.38.1): apart and
## together makes it larger and smaller where it stands, round each other
## turns it, and along moves it, as with a photo or a map. One finger is
## never taken for it.
##
## It listens before any button, list or talk box does (1.38.2): on a real
## phone those kept both fingers for themselves, and at a ward bed there is
## always somebody talking. Whatever the first finger had begun to press is
## let go of, unpressed.

## One movement is never more than this much larger or smaller, and fingers
## nearer to each other than this say nothing (pixels).
const STEP := 1.3
const CLOSE := 12.0
## A quarter turn clicks once, not back and forth on the line (radians).
const PAST := 0.09
## A pinch is never quite straight. It turns and moves nothing until the
## fingers have gone this far round (radians) or along (share of the
## picture's height), and further along than most of what they went apart.
const ROUND := 0.2
const ALONG := 0.05
const SLOPPY := 0.75
## Somebody who has been pressing something hears that it no longer counts.
const PRESSED := &"pressed"
## Whoever can lie over all of it (a menu, a card, a chart) says so with
## covers(): then two fingers are theirs.
const COVERS := &"covers"
const NOWHERE := Vector2(100000, 100000)

## What they did since the last picture: so many times larger, turned so far,
## and their middle from one place on the glass to another.
var larger := 1.0
var turned := 0.0
var from := Vector2.ZERO
var to := Vector2.ZERO
var slides := false

## Where each finger is, the one that moved last at the end.
var _fingers := {}
## True from the second finger down until the last one is up.
var _taken := false
var _apart_by := 0.0
var _round_by := 0.0
var _along_by := Vector2.ZERO
var _turns := false
var _turned := 0.0
var _quarter := 0
var _at_end := false


func clear() -> void:
	_fingers.clear()
	_taken = false
	_begin()


func _begin() -> void:
	_apart_by = 0.0
	_round_by = 0.0
	_along_by = Vector2.ZERO
	_turns = false
	slides = false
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


## True while two of them are on the glass.
func holding() -> bool:
	return _fingers.size() >= 2


## What a view hears of everything on the glass, before anything else does.
## While ready is false they are somebody else's: a menu's, or a card's.
func listen(view: Node, event: InputEvent, ready: bool, handle: Callable) -> void:
	if not ready or _covered(view.get_tree()):
		if not _fingers.is_empty() or _taken:
			clear()
		return
	# A pinch on an iPad's trackpad.
	if event is InputEventMagnifyGesture:
		_begin()
		larger = (event as InputEventMagnifyGesture).factor
		turned = 0.0
		handle.call()
		view.get_viewport().set_input_as_handled()
		return
	_read(event, handle, view.get_viewport().get_visible_rect().size.y)
	if _fingers.size() >= 2 and not _taken:
		_taken = true
		_let_go(view)
	if not _taken:
		return
	# The first finger is a mouse as well.
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event.device == InputEvent.DEVICE_ID_EMULATION:
		view.get_viewport().set_input_as_handled()
	if _fingers.is_empty():
		_taken = false


static func _covered(tree: SceneTree) -> bool:
	for one in tree.get_nodes_in_group(COVERS):
		if one.call(&"covers"):
			return true
	return false


## No further from whoever holds the phone than so much, or than it was.
static func within(there: Vector2, was: Vector2, eye: Vector3, most: float) -> Vector2:
	var you := Vector2(eye.x, eye.z)
	return there if there.distance_to(you) <= maxf(most, was.distance_to(you)) else was


func _read(event: InputEvent, handle: Callable, high: float) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed and _fingers.has(touch.index):
			# The phone never said that this one had gone, so who knows about
			# the others.
			clear()
		_fingers.erase(touch.index)
		if touch.pressed:
			_fingers[touch.index] = touch.position
		_begin()
		return
	var move := event as InputEventScreenDrag
	if move == null or not _fingers.has(move.index):
		return
	var was: Vector2 = _fingers[move.index]
	_fingers.erase(move.index)
	if not _fingers.is_empty():
		var other: Vector2 = _fingers[_fingers.keys()[-1]]
		if was.distance_to(other) > CLOSE and move.position.distance_to(other) > CLOSE:
			_moved(other, was, move.position, high)
			handle.call()
	_fingers[move.index] = move.position


## One finger went from was to now, and the other one is where it was.
func _moved(other: Vector2, was: Vector2, now: Vector2, high: float) -> void:
	larger = clampf(now.distance_to(other) / was.distance_to(other), 1.0 / STEP, STEP)
	_apart_by += now.distance_to(other) - was.distance_to(other)
	var angle := (was - other).angle_to(now - other)
	_round_by += angle
	_turns = _turns or absf(_round_by) > ROUND
	turned = angle if _turns else 0.0
	from = (was + other) / 2.0
	to = (now + other) / 2.0
	_along_by += to - from
	slides = slides or _along_by.length() > high * ALONG + absf(_apart_by) * SLOPPY


## Whatever the first finger was pressing isn't pressed after all: the mouse
## it is as well goes a long way off and comes up there.
func _let_go(view: Node) -> void:
	view.get_tree().call_group(PRESSED, &"let_go")
	var off := InputEventMouseMotion.new()
	off.button_mask = MOUSE_BUTTON_MASK_LEFT
	off.position = NOWHERE
	off.global_position = NOWHERE
	view.get_viewport().push_input(off, true)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = NOWHERE
	up.global_position = NOWHERE
	view.get_viewport().push_input(up, true)


## How much larger a wheel, or two fingers along a trackpad, want it: 1 for
## anything else.
static func wheel(event: InputEvent) -> float:
	if event is InputEventPanGesture:
		return exp(-(event as InputEventPanGesture).delta.y * 0.05)
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return 1.06 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.06
	return 1.0


## The way from where a finger points to the room: a line from the phone.
static func ray(link: TableLink, pose: Transform3D, screen: Vector2, at: Vector2) -> Vector3:
	var x := at.x / maxf(screen.x, 1.0) * 2.0 - 1.0
	var y := 1.0 - at.y / maxf(screen.y, 1.0) * 2.0
	return pose.basis.orthonormalized() * Vector3((x + float(link.lens[2])) / float(link.lens[0]),
		(y + float(link.lens[3])) / float(link.lens[1]), -1.0).normalized()


## How far the table under their middle went (x and z), or null where they
## point past it.
func along(link: TableLink, pose: Transform3D, height: float, screen: Vector2) -> Variant:
	if not slides:
		return null
	var spots: Array[Vector2] = []
	for at: Vector2 in [from, to]:
		var way := ray(link, pose, screen, at)
		if way.y > -0.12:
			return null
		var there := pose.origin + way * ((height - pose.origin.y) / way.y)
		spots.append(Vector2(there.x, there.z))
	return spots[1] - spots[0]

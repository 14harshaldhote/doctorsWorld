class_name SwingDoor
extends RefCounted
## A door the doctor pushes open with a palm (physics for your doctor,
## step 4): the ward's glass door and casualty's. A push kicks it open on
## its hinge, it stays open while someone goes through, then swings shut on
## a spring, knocks against its frame and settles. Only moves the door while
## it's swinging, so anything else that holds the door (the crowd at the
## ward door) has it to itself the rest of the time.
##
## The door is a joint at the middle of its leaf: 1.5 m wide along its own
## z, the hinge at one end (HINGE), turning about y.

const HINGE := Vector3(0, 0, -0.75)
## How far it opens, how hard a push kicks it, the spring that swings it
## and the bounce off the frame.
const OPEN := 1.2
const KICK := 3.5
const STIFF := 26.0
const DAMP := 6.5
const BOUNCE := 0.3
## Seconds it stays open after a push before it swings shut.
const STAY := 0.9
## The push plate, on the face a doctor coming from -x sees: hand height,
## towards the free end.
const PLATE := Vector3(-0.06, 1.08, 0.42)

var door: Node3D
var angle := 0.0
var rate := 0.0
## Which way it opens: +1 away from the -x side (where the doctor pushes).
var way := 1.0
var _home := Transform3D.IDENTITY
var _open_left := 0.0
var _moving := false


func _init(for_door: Node3D = null, opens: float = 1.0) -> void:
	door = for_door
	way = opens
	if door != null:
		_home = door.transform


## A palm on the plate: open it goes.
func push() -> void:
	if door != null and is_instance_valid(door) and door.is_inside_tree():
		Sfx.play(door, "tap", -14.0)
	_open_left = STAY
	rate += KICK * way
	_moving = true


## As if someone just went through: open, and about to swing shut.
func just_through() -> void:
	angle = OPEN * way * 0.85
	rate = 0.0
	_open_left = 0.0
	_moving = true
	_apply()


## Shut at once (a new day).
func close() -> void:
	angle = 0.0
	rate = 0.0
	_open_left = 0.0
	if _moving:
		_moving = false
		_apply()


## Whether the door is swinging (it moves the door itself while it is).
func swinging() -> bool:
	return _moving


## How far open, 0 shut to 1 wide open.
func open_share() -> float:
	return clampf(angle * way / OPEN, 0.0, 1.0)


func tick(delta: float) -> void:
	if not _moving or door == null or not is_instance_valid(door):
		return
	_open_left = maxf(_open_left - delta, 0.0)
	var goal := OPEN * way if _open_left > 0.0 else 0.0
	rate += ((goal - angle) * STIFF - rate * DAMP) * delta
	angle += rate * delta
	if angle * way > OPEN:
		angle = OPEN * way
		rate = 0.0
	if angle * way < 0.0:
		# Into the frame: a knock, and back a little.
		if absf(rate) > 0.8 and door.is_inside_tree():
			Sfx.play(door, "knock", -20.0)
		angle = 0.0
		rate = -rate * BOUNCE
		if absf(rate) < 0.05:
			rate = 0.0
	if _open_left <= 0.0 and absf(angle) < 0.001 and absf(rate) < 0.01:
		angle = 0.0
		rate = 0.0
		_moving = false
	_apply()


## The push plate in the world (on the face towards -x, where the hinge
## would swing the door away from the doctor).
func plate() -> Vector3:
	if door == null or not door.is_inside_tree():
		return Vector3.ZERO
	return door.get_parent_node_3d().global_transform * _home * PLATE


func _apply() -> void:
	if door == null or not is_instance_valid(door):
		return
	var turn := Basis(Vector3.UP, angle)
	door.transform = Transform3D(_home.basis * turn,
		_home.origin + _home.basis * (HINGE + turn * -HINGE))


## An end wall (along z, at x, 0.2 thick) with a doorway cut in it for a
## door like this one at door_z, and a short dim corridor beyond, so a door
## that swings away from the room swings into somewhere (not into the wall).
## Returns the corridor's own walls: from high up they'd be a grey box
## standing outside the hospital, so RoomLid folds them down there.
static func doorway(parent: Node3D, x: float, z_from: float, z_to: float, door_z: float, wall: Color) -> Node3D:
	var gap := 0.78
	var height := 3.2
	var top := 2.44
	var below := door_z - gap - z_from
	if below > 0.01:
		LowPoly.put(parent, LowPoly.box(Vector3(0.2, height, below), wall), Vector3(x, height * 0.5, z_from + below * 0.5))
	var above := z_to - door_z - gap
	if above > 0.01:
		LowPoly.put(parent, LowPoly.box(Vector3(0.2, height, above), wall), Vector3(x, height * 0.5, z_to - above * 0.5))
	LowPoly.put(parent, LowPoly.box(Vector3(0.2, height - top, gap * 2.0), wall), Vector3(x, (height + top) * 0.5, door_z))
	# The corridor: a floor, two walls and an end, a shade darker.
	var dim := wall.darkened(0.25)
	var length := 2.4
	var far := x + 0.1 + length
	LowPoly.put(parent, LowPoly.box(Vector3(length, 0.1, gap * 2.0 + 0.6), Color("#B9C3C2")),
		Vector3(x + 0.1 + length * 0.5, -0.05, door_z))
	var beyond := Node3D.new()
	beyond.name = "Beyond"
	parent.add_child(beyond)
	for side: float in [-1.0, 1.0]:
		LowPoly.put(beyond, LowPoly.box(Vector3(length, height, 0.1), dim),
			Vector3(x + 0.1 + length * 0.5, height * 0.5, door_z + side * (gap + 0.35)))
	LowPoly.put(beyond, LowPoly.box(Vector3(0.1, height, gap * 2.0 + 0.8), dim.darkened(0.15)), Vector3(far, height * 0.5, door_z))
	return beyond

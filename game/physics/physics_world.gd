class_name PhysicsWorld
extends RefCounted
## The solid parts of a room for the physics (stage 29): floors, walls,
## benches, trolleys and desks as static boxes that bodies and loose
## things land on. Rooms are built in code, so each adds its own
## colliders here as it builds its furniture.
##
## Collision layers: the room is 1; limp bodies (Ragdoll) are 2 and only
## hit the room; loose things (LooseProp) are 3 and hit the room, bodies
## and each other; the doctor's own body (DoctorBody) is 4 and only hits
## the room: what it brushes past, it pushes on purpose.

const ROOM := 1
const BODIES := 2
const PROPS := 4
const DOCTOR := 8


## A solid box: centre and size in the parent's space.
static func box(parent: Node3D, centre: Vector3, size: Vector3, body_name: String = "Solid") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = ROOM
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var made := BoxShape3D.new()
	made.size = size
	shape.shape = made
	body.add_child(shape)
	body.position = centre
	parent.add_child(body)
	return body


## A floor: a slab whose top is at y, covering rect (x and z).
static func floor_slab(parent: Node3D, y: float, rect: Rect2, body_name: String = "Floor") -> StaticBody3D:
	var centre := Vector3(rect.position.x + rect.size.x / 2.0, y - 0.25, rect.position.y + rect.size.y / 2.0)
	return box(parent, centre, Vector3(rect.size.x, 0.5, rect.size.y), body_name)


## Four walls round rect, from y up to y + height.
static func walls(parent: Node3D, y: float, rect: Rect2, height: float = 3.0) -> void:
	var middle := Vector2(rect.position.x + rect.size.x / 2.0, rect.position.y + rect.size.y / 2.0)
	var thick := 0.3
	box(parent, Vector3(rect.position.x - thick / 2.0, y + height / 2.0, middle.y),
		Vector3(thick, height, rect.size.y + thick * 2.0), "WallLeft")
	box(parent, Vector3(rect.end.x + thick / 2.0, y + height / 2.0, middle.y),
		Vector3(thick, height, rect.size.y + thick * 2.0), "WallRight")
	box(parent, Vector3(middle.x, y + height / 2.0, rect.position.y - thick / 2.0),
		Vector3(rect.size.x + thick * 2.0, height, thick), "WallBack")
	box(parent, Vector3(middle.x, y + height / 2.0, rect.end.y + thick / 2.0),
		Vector3(rect.size.x + thick * 2.0, height, thick), "WallFront")


## Every blocker of a walk area as a solid box, as tall as it was said to
## be: the furniture the path finder walks round is the furniture the
## doctor's body (and anything knocked over) bumps into. from_index skips
## blockers already built as solids some other way; a blocker with no
## height is a loose thing's own space (a parked drip stand), not a solid.
static func from_walk_area(parent: Node3D, area: WalkArea, floor_y: float = 0.0, from_index: int = 0) -> void:
	for index in range(from_index, area.blockers.size()):
		var rect := area.blockers[index]
		var height := area.heights[index] if index < area.heights.size() else 1.0
		if height <= 0.0:
			continue
		box(parent, Vector3(rect.get_center().x, floor_y + height / 2.0, rect.get_center().y),
			Vector3(rect.size.x, height, rect.size.y), "Blocker%d" % index)

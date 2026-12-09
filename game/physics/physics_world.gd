class_name PhysicsWorld
extends RefCounted
## The solid parts of a room for the physics (stage 29): floors, walls,
## benches, trolleys and desks as static boxes that bodies and loose
## things land on. Rooms are built in code, so each adds its own
## colliders here as it builds its furniture.
##
## Collision layers: the room is 1; limp bodies (Ragdoll) are 2 and only
## hit the room; loose things (LooseProp) are 3 and hit the room, bodies
## and each other.

const ROOM := 1
const BODIES := 2
const PROPS := 4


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

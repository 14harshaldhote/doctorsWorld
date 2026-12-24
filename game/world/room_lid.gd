class_name RoomLid
extends Node3D
## The two sides every room leaves out so the camera can look in: the
## ceiling and the wall along the open front. From high up (the doctor
## walking about) neither is there. Once the camera is down among the
## people, as in every talk, the room is closed, and what stands over
## the walls is a ceiling with its lamps instead of an empty sky. An iPad
## shows far more of it than a phone.
##
## Both are one mesh each, painted by vertex, seen from inside only, and
## they come and go softly with the height of the camera (follow()).

## The camera is under the ceiling: from nothing just under it to all of
## it this much lower.
const FADE := 0.55
## A camera further off than this is in another room.
const NEAR := 7.0
const PAINT := Color("#CBD2CE")
const LAMP := Color("#FFFDF2")
const CORNICE := Color("#B4BDBA")
const BOARDS := [Color("#2C8C90"), Color("#E9B23B"), Color("#D9593D"), Color("#5B7FB5"), Color("#3E8E5A")]
const PAPER := Color("#E6E5DB")
## Lamps this far apart, across and deep.
const LAMPS := Vector2(3.4, 3.4)
## What StageLighting gives every room by day.
const DAY_LIGHT := Color("#DDE8F0")
const DAY_ENERGY := 0.42

## How much of the ceiling shows (0 to 1).
var shown := 0.0
## The walls of the corridor behind the room's door (SwingDoor.doorway).
var _beyond: Node3D
var _room := Rect2()
var _height := 3.2
var _top: MeshInstance3D
var _front: MeshInstance3D
## For each of the two: the paint it stands in, and the one it comes in.
var _paints := {}
var _points := PackedVector3Array()
var _colours := PackedColorArray()
var _lit := PackedVector2Array()


## Closes a room: rect is its floor in the parent's space, open along its
## largest z. how: "height", "wall" and "trim" (colours), "boards" (notices
## on the front wall), "lamps" (false where the room has its own), "door"
## (x of a glass door in the front wall), "beyond" (the walls of a corridor
## behind the room's door, only there while the camera is this low).
static func over(parent: Node3D, rect: Rect2, how: Dictionary = {}) -> RoomLid:
	var made := RoomLid.new()
	made.name = "RoomLid"
	made._room = rect
	made._height = float(how.get("height", 3.2))
	made._beyond = how.get("beyond")
	parent.add_child(made)
	made._build_top(bool(how.get("lamps", true)))
	made._build_front(how.get("wall", Color("#EEF2EC")), how.get("trim", Color("#1F8A8A")), int(how.get("boards", 0)), how.get("door"))
	made._show(0.0, 0.0)
	return made


## Every frame, once the camera stands where it will: closes the room when
## the camera is inside it. away: another view shows the room its own way.
func follow(camera: Camera3D, environment: Environment, away: bool = false) -> void:
	_fold_beyond(to_local(camera.global_position).y)
	if away or environment.background_mode != Environment.BG_COLOR:
		_show(0.0, 0.0)
		return
	var eye := to_local(camera.global_position)
	if eye.y < -0.5 or not _room.grow(NEAR).has_point(Vector2(eye.x, eye.z)):
		_show(0.0, 0.0)
		return
	var under := smoothstep(_height - 0.05, _height - 0.05 - FADE, eye.y)
	_show(under, under * smoothstep(_room.end.y, _room.end.y - 0.4, eye.z))
	if shown > 0.0:
		var light := environment.ambient_light_color
		var share := environment.ambient_light_energy / DAY_ENERGY
		var tint := Vector3(light.r / DAY_LIGHT.r, light.g / DAY_LIGHT.g, light.b / DAY_LIGHT.b) * minf(share, 1.0)
		for part: MeshInstance3D in _paints:
			for paint: ShaderMaterial in _paints[part]:
				paint.set_shader_parameter("tint", tint)


## The corridor's walls stand up as the camera comes down to the people, and
## lie flat while it looks on from above: only the floor is there to see.
func _fold_beyond(eye: float) -> void:
	if _beyond == null:
		return
	var up := smoothstep(_height + 0.6, _height - 0.2, eye) if eye > -0.5 else 0.0
	_beyond.visible = up > 0.01
	_beyond.scale.y = maxf(up, 0.01)


func _show(top: float, front: float) -> void:
	shown = top
	for one: Array in [[_top, top], [_front, front]]:
		var part: MeshInstance3D = one[0]
		var much: float = one[1]
		part.visible = much > 0.01
		if not part.visible:
			continue
		var paints: Array = _paints[part]
		part.material_override = paints[0] if much > 0.99 else paints[1]
		(paints[1] as ShaderMaterial).set_shader_parameter("shown", much)


# --- Building ----------------------------------------------------------------------

func _build_top(lamps: bool) -> void:
	var a := _room.position
	var b := _room.end
	var y := _height
	# Darker towards the walls, where the light gets less.
	var inner := _room.grow(-0.9)
	var dim := PAINT.darkened(0.16)
	var c := inner.position
	var d := inner.end
	var down := Vector3.DOWN
	_quad([Vector3(c.x, y, c.y), Vector3(d.x, y, c.y), Vector3(d.x, y, d.y), Vector3(c.x, y, d.y)], [PAINT, PAINT, PAINT, PAINT], down)
	_quad([Vector3(a.x, y, a.y), Vector3(b.x, y, a.y), Vector3(d.x, y, c.y), Vector3(c.x, y, c.y)], [dim, dim, PAINT, PAINT], down)
	_quad([Vector3(b.x, y, a.y), Vector3(b.x, y, b.y), Vector3(d.x, y, d.y), Vector3(d.x, y, c.y)], [dim, dim, PAINT, PAINT], down)
	_quad([Vector3(b.x, y, b.y), Vector3(a.x, y, b.y), Vector3(c.x, y, d.y), Vector3(d.x, y, d.y)], [dim, dim, PAINT, PAINT], down)
	_quad([Vector3(a.x, y, b.y), Vector3(a.x, y, a.y), Vector3(c.x, y, c.y), Vector3(c.x, y, d.y)], [dim, dim, PAINT, PAINT], down)
	# The cornice, and the joints between the boards.
	for z: float in [a.y + 0.02, b.y - 0.02]:
		_box(Vector3((a.x + b.x) / 2.0, y - 0.05, z), Vector3(_room.size.x, 0.1, 0.1), CORNICE)
	for x: float in [a.x + 0.02, b.x - 0.02]:
		_box(Vector3(x, y - 0.05, (a.y + b.y) / 2.0), Vector3(0.1, 0.1, _room.size.y), CORNICE)
	var across := maxi(1, roundi(_room.size.x / LAMPS.x))
	var deep := maxi(1, roundi(_room.size.y / LAMPS.y))
	for ix in range(1, across):
		_flat(Vector3(a.x + _room.size.x * ix / across, y - 0.004, (a.y + b.y) / 2.0), Vector2(0.025, _room.size.y), PAINT.darkened(0.14))
	for iz in range(1, deep):
		_flat(Vector3((a.x + b.x) / 2.0, y - 0.004, a.y + _room.size.y * iz / deep), Vector2(_room.size.x, 0.025), PAINT.darkened(0.14))
	if lamps:
		for ix in across:
			for iz in deep:
				var at := Vector3(a.x + _room.size.x * (ix + 0.5) / across, y, a.y + _room.size.y * (iz + 0.5) / deep)
				_flat(at - Vector3(0, 0.006, 0), Vector2(1.9, 1.3), PAINT.lightened(0.28))
				_box(at - Vector3(0, 0.02, 0), Vector3(1.34, 0.04, 0.56), CORNICE.lightened(0.2))
				_flat(at - Vector3(0, 0.044, 0), Vector2(1.22, 0.44), LAMP, 1.0)
	_top = _finish("Top")


func _build_front(wall: Color, trim: Color, boards: int, door: Variant) -> void:
	var z := _room.end.y
	var a := _room.position.x
	var b := _room.end.x
	var back := Vector3(0, 0, -1)
	# What the lit walls look like, since this one is painted, not lit.
	var paint := wall.darkened(0.17)
	var high := paint.darkened(0.1)
	_quad([Vector3(a, 0, z), Vector3(b, 0, z), Vector3(b, _height, z), Vector3(a, _height, z)], [paint, paint, high, high], back)
	var middle := (a + b) / 2.0
	_box(Vector3(middle, 0.08, z - 0.02), Vector3(b - a, 0.16, 0.05), trim.darkened(0.12))
	_box(Vector3(middle, 1.15, z - 0.02), Vector3(b - a, 0.05, 0.05), trim.lightened(0.35))
	for index in boards:
		var x := a + (b - a) * (index + 0.5) / boards
		if door != null and absf(x - float(door)) < 1.9:
			continue
		var at := Vector3(x, 1.85, z)
		_upright(at - Vector3(0, 0, 0.03), Vector2(0.94, 0.66), CORNICE.darkened(0.2))
		_upright(at - Vector3(0, 0, 0.04), Vector2(0.88, 0.6), PAPER)
		_upright(at + Vector3(0, 0.23, -0.05), Vector2(0.88, 0.14), (BOARDS[index % BOARDS.size()] as Color).darkened(0.1))
		for line in 4:
			_upright(at + Vector3(0.08 * (line % 2), 0.08 - line * 0.09, -0.05), Vector2(0.62 - 0.16 * (line % 2), 0.025), Color("#A9B4B4"))
	if door != null:
		var at := Vector3(float(door), 1.15, z)
		_upright(at - Vector3(0, 0, 0.05), Vector2(2.7, 2.36), trim.darkened(0.25))
		for side: float in [-0.65, 0.65]:
			_upright(at + Vector3(side, 0.0, -0.06), Vector2(1.2, 2.2), Color("#CFE6EA"))
			_upright(at + Vector3(side, -0.72, -0.065), Vector2(1.2, 0.5), Color("#B7D2D6"))
			_box(at + Vector3(side * 0.22, -0.05, -0.09), Vector3(0.04, 0.5, 0.05), Color("#8B9698"))
	_front = _finish("Front")


## A flat piece facing down.
func _flat(at: Vector3, size: Vector2, colour: Color, lamp: float = 0.0) -> void:
	var x := size.x / 2.0
	var z := size.y / 2.0
	_quad([at + Vector3(-x, 0, -z), at + Vector3(x, 0, -z), at + Vector3(x, 0, z), at + Vector3(-x, 0, z)],
		[colour, colour, colour, colour], Vector3.DOWN, lamp)


## A flat piece on the front wall, facing into the room.
func _upright(at: Vector3, size: Vector2, colour: Color) -> void:
	var x := size.x / 2.0
	var y := size.y / 2.0
	_quad([at + Vector3(-x, -y, 0), at + Vector3(x, -y, 0), at + Vector3(x, y, 0), at + Vector3(-x, y, 0)],
		[colour, colour, colour, colour], Vector3(0, 0, -1))


## A box without the sides nobody inside can see: its top stays off.
func _box(at: Vector3, size: Vector3, colour: Color) -> void:
	var h := size / 2.0
	for side: Vector3 in [Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var one := Vector3(side.y, side.z, side.x).abs()
		var two := Vector3(side.z, side.x, side.y).abs()
		var shade := colour.darkened(0.06 if side == Vector3.DOWN else (0.12 if side.x != 0.0 else 0.0))
		var out := at + side * h
		_quad([out - one * h - two * h, out + one * h - two * h, out + one * h + two * h, out - one * h + two * h],
			[shade, shade, shade, shade], side)


## Four corners going round, seen from the side "facing" points to.
func _quad(corners: Array, colours: Array, facing: Vector3, lamp: float = 0.0) -> void:
	var first: Vector3 = corners[0]
	var turn := (corners[1] as Vector3 - first).cross(corners[2] as Vector3 - first)
	# Godot's front faces go round clockwise.
	var order := PackedInt32Array([0, 1, 2, 0, 2, 3] if turn.dot(facing) < 0.0 else [0, 2, 1, 0, 3, 2])
	for index: int in order:
		_points.append(corners[index])
		_colours.append(colours[index])
		_lit.append(Vector2(lamp, 0))


func _finish(named: String) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _colours
	arrays[Mesh.ARRAY_TEX_UV] = _lit
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_points = PackedVector3Array()
	_colours = PackedColorArray()
	_lit = PackedVector2Array()
	var part := MeshInstance3D.new()
	part.name = named
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.layers = 1 << (TableView.SHELL - 1)
	var paints: Array[ShaderMaterial] = []
	for file: String in ["room_lid", "room_lid_coming"]:
		var paint := ShaderMaterial.new()
		paint.shader = load("res://game/world/%s.gdshader" % file)
		paints.append(paint)
	# While it comes it is see-through: behind everything else that is.
	paints[1].render_priority = -100
	_paints[part] = paints
	add_child(part)
	return part

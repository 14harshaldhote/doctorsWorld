class_name FakeTableLink
extends TableLink
## A pretend phone camera for the tests and the pictures of "Ward 4 on your
## table": a table 1.4 m wide in a plain room, seen from wherever the test
## holds the phone. It writes the same bytes as addons/dw_table, so the
## game reads it exactly as it would a real one, and the squares drawn on
## the table show whether the model stands still on it.

const WIDE := 480
const HIGH := 360
## The lens of an ordinary phone, for a picture this size.
const FOCAL := 362.0
const TABLE := Rect2(-0.7, -0.45, 1.4, 0.9)

var said := "looking"
## The flat thing in the room: a table, or a floor to stand a theatre on, or
## nothing yet (no size).
var flat := TABLE
var at := Transform3D.IDENTITY
var screen := Vector2(1334, 750)
var sees_table := true
var sure := true
## True when it has no idea at all where it is: a hand over the camera.
var blind := false
## How far the lens looks off the middle, as real ones do a little.
var shift := Vector2.ZERO
## How bright the pretend room is, in lux.
var bright := 1000.0
## The colour of its lamps, in kelvin.
var lamp := 6500.0
var asked := 0
## What the phone thinks it knows about the room, for the tests: how far its
## floor is out, and how far its idea of the whole room has moved and turned
## since the spot was put down.
var wrong_floor := 0.0
var moved := Vector3.ZERO
var spun := 0.0
var guessing := false
## True with a finger over the camera.
var finger := false
var put_at := Vector3.ZERO
## What else is in the pretend room: boxes standing on the floor, walls
## (from, to) and whoever the phone sees: [kind, how sure, where on the
## screen as shares of it].
var things: Array[AABB] = []
var walls: Array = []
var who: Array = []
## Real people and hands with their outline: [from, to, how thick], in the
## room. "held" ones ([..., true]) are measured from the phone, like the
## player's own arm.
var bodies: Array = []
## How fine that outline is (a real phone's is 256 by 192).
var outline := Vector2i(64, 48)
## True when the phone finds the boxes in front too (TableLink.fronts), as a
## real one does a few times a second, and how fine its idea of them is.
var finds_things := false
var fineness := Vector2i(130, 98)
var _front_from := 0
var _front := PackedByteArray()
## Other ground: [where (x, z), how much higher (metres)]. A kerb's road is
## lower, and one under the floor makes that the uneven kind.
var ground: Array = []
var charge := 0.8
var hot := 0
var wants_table := false
## How often the game has asked it to forget the room and start over.
var starts_afresh := 0
var _number := 0
var _held := PackedByteArray()
var _measured_there := false


func supported() -> bool:
	return said != "unsupported"


func state() -> String:
	return said


func start(for_screen: Vector2, scale: int = 1, finding: bool = true, where: Vector3 = Vector3.ZERO, afresh: bool = false) -> void:
	super.start(for_screen, scale, finding, where, afresh)
	starts_afresh += 1 if afresh else 0
	put_at = where / bigger
	screen = for_screen
	asked = scale
	wants_table = finding


## Holds the phone somewhere (metres; the table's middle is 0, 0, 0),
## looking at a point, and takes a picture.
func hold_at(eye: Vector3, look: Vector3, draw: bool = true) -> void:
	at = Transform3D(Basis.IDENTITY, eye).looking_at(look)
	take(draw)


## Skips the way in for a test that is about something else: the room is
## there at the next picture, and the bed waits to be put down by hand.
func straight_in(view: InsideView) -> void:
	view.not_before = 0.0
	view.by_itself = false
	view.blend = 1.0
	view.arrive_at_once()
	if flat.has_area() and at.origin.y > RoomMap.HELD_FROM:
		view.on_their_feet()


## Holds the phone as somebody in the operating theatre would: over the
## floor to put it down, then wherever the work is.
func follow(inside: InsideTheatre, op: OperationTask, draw: bool = true) -> void:
	if inside.view.looking():
		hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), draw)
		return
	var calls := op.phase == "call"
	var stand := inside.places["at"] as Vector3 if calls else InsideTheatre.YOU
	var look := inside.trolley.instrument_point(op.wanted) if calls else InsideTheatre.WOUND
	if inside.asking:
		look = (inside.places["lead"] as Vector3) + Vector3(0, 1.5, 0)
	hold_at(inside.view.in_room(stand + Vector3(0, 1.6, 0)), inside.view.in_room(look), draw)


func take(draw: bool = true) -> void:
	_number += 1
	_held = frame(draw)


func _env(name: String) -> String:
	return "%010d" % _number if name == FRAME and _number > 0 else ""


func _read_newest() -> bool:
	return read(_held)


## The file as the phone would write it (HEADER in table_ios.cpp).
func frame(draw: bool = true) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(HEADER)
	bytes.encode_u32(0, MAGIC)
	bytes.encode_u32(4, _number)
	bytes.encode_u32(8, WIDE)
	bytes.encode_u32(12, HIGH)
	bytes.encode_u32(16, WIDE / 2)
	bytes.encode_u32(20, HIGH / 2)
	bytes.encode_u32(24, 0 if blind else 2 if sure else 1)
	var ray := -at.basis.z
	var meets: Variant = at.origin + ray * ((at.origin.y - wrong_floor) / -ray.y) if ray.y < -0.01 else null
	var found := wants_table and sees_table and sure and not blind and meets != null and flat.has_point(Vector2((meets as Vector3).x, (meets as Vector3).z))
	bytes.encode_u32(28, 0 if not found else 1 if guessing else 2)
	_put(bytes, 32, at.affine_inverse())
	var aspect := screen.x / screen.y
	var wide_lens := 2.0 * FOCAL / WIDE
	bytes.encode_float(96, wide_lens)
	bytes.encode_float(96 + 20, wide_lens * aspect)
	bytes.encode_float(96 + 32, shift.x)
	bytes.encode_float(96 + 36, shift.y)
	bytes.encode_float(96 + 44, -1.0)
	# The screen shows the picture's whole width and the middle of its height.
	var shown := (float(WIDE) / HIGH) / aspect
	for entry: Array in [[160, 1.0], [164, 0.0], [168, 0.0], [172, 1.0 / shown], [176, 0.0], [180, 0.5 - 0.5 / shown]]:
		bytes.encode_float(entry[0], entry[1])
	var place := meets as Vector3 if found else Vector3.ZERO
	if not wants_table and _number > 0:
		place = Basis(Vector3.UP, spun) * put_at + moved
		bytes.encode_float(196, spun)
		bytes.encode_float(200, wrong_floor + moved.y)
		# The phone only looks so far up and down from where it was put.
		if sure and flat.has_point(Vector2(put_at.x, put_at.z)) and absf(put_at.y - wrong_floor) < 0.35:
			_measured_there = true
		bytes.encode_u32(204, 3 if sure and _measured_there else 1)
	else:
		_measured_there = false
	for part in 3:
		bytes.encode_float(184 + part * 4, place[part])
	bytes.encode_float(212, 0.02 if finger else 0.5)
	bytes.encode_float(216, 0.005 if finger else 0.2)
	bytes.encode_float(248, bright)
	bytes.encode_float(252, lamp)
	var near_bytes := _outline_bytes()
	if not bodies.is_empty():
		bytes.encode_u32(220, outline.x)
		bytes.encode_u32(224, outline.y)
		bytes.encode_u32(228, near_bytes.size())
	bytes.append_array(_room_bytes())
	bytes.append_array(_picture_bytes(draw))
	bytes.append_array(near_bytes)
	if finds_things:
		look_for_things()
	if not _front.is_empty():
		bytes.encode_u32(232, _front_from)
		bytes.encode_u32(236, 1)
		bytes.append_array(_front)
	return bytes


## Marks the boxes, the way dw_table::copy_front writes them.
func look_for_things() -> void:
	_front_from = _number
	_front.resize(FRONT + fineness.x * fineness.y * 2)
	_front.fill(0)
	var count := 0
	for y in fineness.y:
		for x in fineness.x:
			var far := _box_at(_ray((x + 0.5) / fineness.x, (y + 0.5) / fineness.y))
			var past := far
			for step: Vector2i in [Vector2i(-4, 0), Vector2i(4, 0), Vector2i(0, -4), Vector2i(0, 4)]:
				if far == INF:
					past = minf(past, _box_at(_ray((x + step.x + 0.5) / fineness.x, (y + step.y + 0.5) / fineness.y)))
			var at_point := FRONT + (y * fineness.x + x) * 2
			_front[at_point] = 255 if far < INF else 0
			_front[at_point + 1] = 0 if past == INF else clampi(roundi(1.0 + 254.0 * log(past / NEAREST) / log(FURTHEST / NEAREST)), 1, 255)
			count += 1 if far < INF else 0
	for entry: Array in [[0, _number], [4, fineness.x], [8, fineness.y], [12, count]]:
		_front.encode_u32(entry[0], entry[1])
	for entry: Array in [[16, FOCAL / WIDE * fineness.x], [20, FOCAL / HIGH * fineness.y], [24, 0.5 * fineness.x], [28, 0.5 * fineness.y]]:
		_front.encode_float(entry[0], entry[1])
	_put(_front, 32, at.affine_inverse())


## How far in front of the phone the nearest box is along that ray, or INF.
func _box_at(ray: Vector3) -> float:
	var nearest := INF
	for box in things:
		var hit: Variant = box.intersects_ray(at.origin, ray)
		if hit != null:
			nearest = minf(nearest, ((hit as Vector3) - at.origin).dot(-at.basis.z))
	return nearest


## Who is there and how far away, as the phone's own finder says it.
func _outline_bytes() -> PackedByteArray:
	var bytes := PackedByteArray()
	if bodies.is_empty():
		return bytes
	bytes.resize(outline.x * outline.y * 2)
	for y in outline.y:
		for x in outline.x:
			var far := _body_at(_ray((x + 0.5) / outline.x, (y + 0.5) / outline.y))
			var past := far
			# The distance goes on for one point past the outline.
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if past == INF:
					past = _body_at(_ray((x + step.x + 0.5) / outline.x, (y + step.y + 0.5) / outline.y))
			var at_point := (y * outline.x + x) * 2
			bytes[at_point] = 255 if far < INF else 0
			bytes[at_point + 1] = 0 if past == INF else clampi(roundi(1.0 + 254.0 * log(past / NEAREST) / log(FURTHEST / NEAREST)), 1, 255)
	return bytes


## Out through a point of the picture (shares of it), one metre deep.
func _ray(across: float, down: float) -> Vector3:
	return at.basis * Vector3((across - 0.5) * WIDE / FOCAL, -(down - 0.5) * HIGH / FOCAL, -1.0)


## How far in front of the phone somebody is along that ray, or INF.
func _body_at(ray: Vector3) -> float:
	var nearest := INF
	for body: Array in bodies:
		var from := body[0] as Vector3
		var to := body[1] as Vector3
		if body.size() > 3:
			from = at * from
			to = at * to
		var ends := Geometry3D.get_closest_points_between_segments(at.origin, at.origin + ray * 20.0, from, to)
		if ends[0].distance_to(ends[1]) < float(body[2]):
			nearest = minf(nearest, (ends[0] - at.origin).dot(-at.basis.z))
	return nearest


## The Room part of the file: the floor, the walls and the boxes' tops as
## outlines, loose points all over the boxes, and who is there.
func _room_bytes() -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(ROOM)
	var outlines := []
	if flat.has_area():
		outlines.append([1, [Vector3(flat.position.x, 0, flat.position.y), Vector3(flat.end.x, 0, flat.position.y),
			Vector3(flat.end.x, 0, flat.end.y), Vector3(flat.position.x, 0, flat.end.y)]])
	for patch: Array in ground:
		var where := patch[0] as Rect2
		var up := float(patch[1])
		outlines.append([1, [Vector3(where.position.x, up, where.position.y), Vector3(where.end.x, up, where.position.y),
			Vector3(where.end.x, up, where.end.y), Vector3(where.position.x, up, where.end.y)]])
	var loose := PackedVector3Array()
	for box in things:
		for step in 180:
			var turn := step % 36 / 36.0 * TAU
			var side := Vector3(clampf(cos(turn) * 0.75, -0.5, 0.5), step / 36 / 5.0 - 0.3, clampf(sin(turn) * 0.75, -0.5, 0.5))
			loose.append(box.get_center() + side * box.size)
	for wall: Array in walls:
		var from := wall[0] as Vector2
		var to := wall[1] as Vector2
		outlines.append([2, [Vector3(from.x, 0.2, from.y), Vector3(to.x, 0.2, to.y), Vector3(to.x, 1.8, to.y), Vector3(from.x, 1.8, from.y)]])
	bytes.encode_u32(0, _number)
	bytes.encode_u32(4, outlines.size())
	bytes.encode_u32(8, mini(loose.size(), POINTS))
	bytes.encode_u32(12, who.size())
	bytes.encode_u32(16, _number)
	bytes.encode_float(20, charge)
	bytes.encode_u32(24, hot)
	_put(bytes, 32, at.affine_inverse())
	for index in who.size():
		var from := 96 + index * 24
		var where := who[index][2] as Rect2
		bytes.encode_u32(from, ["person", "cat", "dog"].find(who[index][0]) + 1)
		for part in 5:
			bytes.encode_float(from + 4 + part * 4, [who[index][1], where.position.x, where.position.y, where.size.x, where.size.y][part])
	for index in outlines.size():
		var from := 288 + index * (8 + EDGE * 12)
		bytes.encode_u32(from, outlines[index][0])
		bytes.encode_u32(from + 4, (outlines[index][1] as Array).size())
		for corner in (outlines[index][1] as Array).size():
			_put_point(bytes, from + 8 + corner * 12, (outlines[index][1][corner] as Vector3) + Vector3(0, wrong_floor, 0))
	for index in mini(loose.size(), POINTS):
		_put_point(bytes, 3936 + index * 12, loose[index])
		bytes.encode_u32(8736 + index * 4, index + 1)
	return bytes


static func _put_point(bytes: PackedByteArray, from: int, point: Vector3) -> void:
	for part in 3:
		bytes.encode_float(from + part * 4, point[part])


static func _put(bytes: PackedByteArray, from: int, matrix: Transform3D) -> void:
	var columns := [matrix.basis.x, matrix.basis.y, matrix.basis.z, matrix.origin]
	for column in 4:
		var value := columns[column] as Vector3
		for row in 3:
			bytes.encode_float(from + column * 16 + row * 4, value[row])
		bytes.encode_float(from + column * 16 + 12, 1.0 if column == 3 else 0.0)


## The pretend room's walls and furniture, as the camera would see them.
func _standing_there(ray: Vector3, behind: Color) -> Color:
	var colour := behind
	var nearest := INF
	for wall: Array in walls:
		var from := wall[0] as Vector2
		var along := (wall[1] as Vector2) - from
		var way := along.orthogonal()
		var into := way.dot(Vector2(ray.x, ray.z))
		if absf(into) < 0.0001:
			continue
		var far := way.dot(from - Vector2(at.origin.x, at.origin.z)) / into
		var hit := at.origin + ray * far
		var share := (Vector2(hit.x, hit.z) - from).dot(along) / along.length_squared()
		if far > 0.0 and far < nearest and share >= 0.0 and share <= 1.0 and hit.y > 0.0 and hit.y < 2.6:
			nearest = far
			colour = Color("#7E8F86") if hit.y < 0.1 else Color("#C6D2C4")
	for box in things:
		var hit: Variant = box.intersects_ray(at.origin, ray)
		if hit != null and at.origin.distance_to(hit) < nearest * ray.length():
			nearest = at.origin.distance_to(hit) / ray.length()
			var up: float = hit.y
			colour = Color("#B0674F") if up > box.end.y - 0.01 else Color("#8F4F3D")
	if _body_at(ray) < nearest:
		colour = Color("#C98F6B")
	return colour


func _picture_bytes(draw: bool) -> PackedByteArray:
	var bright := PackedByteArray()
	var tint := PackedByteArray()
	bright.resize(WIDE * HIGH)
	tint.resize(WIDE * HIGH / 2)
	bright.fill(90)
	tint.fill(128)
	if not draw:
		bright.append_array(tint)
		return bright
	for y in HIGH:
		for x in WIDE:
			var ray := at.basis * Vector3((x + 0.5 - WIDE / 2.0) / FOCAL, -(y + 0.5 - HIGH / 2.0) / FOCAL, -1.0)
			var colour := Color("#C9CFCB").lerp(Color("#8E9A9B"), clampf(-ray.y, 0.0, 1.0))
			if ray.y < 0.0:
				var spot := at.origin + ray * (at.origin.y / -ray.y)
				if flat.has_point(Vector2(spot.x, spot.z)):
					var square := (int(floorf(spot.x * 10.0)) + int(floorf(spot.z * 10.0))) % 2 == 0
					colour = Color("#D9C3A0") if square else Color("#CDB48D")
				else:
					colour = Color("#6E5B4B")
			colour = _standing_there(ray, colour)
			var y_value := 0.299 * colour.r + 0.587 * colour.g + 0.114 * colour.b
			bright[y * WIDE + x] = clampi(roundi(y_value * 255.0), 0, 255)
			if x % 2 == 0 and y % 2 == 0:
				var place := (y / 2) * WIDE + x
				tint[place] = clampi(roundi((0.5 + (colour.b - y_value) / 1.772) * 255.0), 0, 255)
				tint[place + 1] = clampi(roundi((0.5 + (colour.r - y_value) / 1.402) * 255.0), 0, 255)
	bright.append_array(tint)
	return bright

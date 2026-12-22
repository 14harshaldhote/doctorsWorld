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
## The flat thing in the room: a table, or a floor to stand a theatre on.
var flat := TABLE
var at := Transform3D.IDENTITY
var screen := Vector2(1334, 750)
var sees_table := true
var sure := true
## How far the lens looks off the middle, as real ones do a little.
var shift := Vector2.ZERO
## How bright the pretend room is, in lux.
var bright := 1000.0
var asked := 0
var wants_table := false
var _number := 0
var _held := PackedByteArray()


func supported() -> bool:
	return said != "unsupported"


func state() -> String:
	return said


func start(for_screen: Vector2, scale: int = 1, finding: bool = true) -> void:
	super.start(for_screen, scale, finding)
	screen = for_screen
	asked = scale
	wants_table = finding


## Holds the phone somewhere (metres; the table's middle is 0, 0, 0),
## looking at a point, and takes a picture.
func hold_at(eye: Vector3, look: Vector3, draw: bool = true) -> void:
	at = Transform3D(Basis.IDENTITY, eye).looking_at(look)
	take(draw)


## Holds the phone as somebody in the operating theatre would: over the
## floor to put it down, then wherever the work is.
func follow(inside: InsideTheatre, op: OperationTask, draw: bool = true) -> void:
	if inside.view.looking():
		hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), draw)
		return
	var calls := op.phase == "call"
	var stand := InsideTheatre.AT_TROLLEY if calls else InsideTheatre.YOU
	var look := inside.trolley.instrument_point(op.wanted) if calls else InsideTheatre.WOUND
	if inside.asking:
		look = InsideTheatre.LEAD + Vector3(0, 1.5, 0)
	var turned := Basis(Vector3.UP, inside.view.facing)
	hold_at(inside.view.anchor + turned * (stand + Vector3(0, 1.6, 0)), inside.view.anchor + turned * look, draw)


func take(draw: bool = true) -> void:
	_number += 1
	_held = frame(draw)


func _env(name: String) -> String:
	return "%010d" % _number if name == FRAME and _number > 0 else ""


func _bytes() -> PackedByteArray:
	return _held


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
	bytes.encode_u32(24, 2 if sure else 1)
	var ray := -at.basis.z
	var meets: Variant = at.origin + ray * (at.origin.y / -ray.y) if ray.y < -0.01 else null
	var found := wants_table and sees_table and meets != null and flat.has_point(Vector2((meets as Vector3).x, (meets as Vector3).z))
	bytes.encode_u32(28, 1 if found else 0)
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
	_put(bytes, 184, Transform3D(Basis.IDENTITY, meets if found else Vector3.ZERO))
	bytes.encode_float(248, bright)
	bytes.encode_float(252, 6500.0)
	bytes.append_array(_picture_bytes(draw))
	return bytes


static func _put(bytes: PackedByteArray, from: int, matrix: Transform3D) -> void:
	var columns := [matrix.basis.x, matrix.basis.y, matrix.basis.z, matrix.origin]
	for column in 4:
		var value := columns[column] as Vector3
		for row in 3:
			bytes.encode_float(from + column * 16 + row * 4, value[row])
		bytes.encode_float(from + column * 16 + 12, 1.0 if column == 3 else 0.0)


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
			var y_value := 0.299 * colour.r + 0.587 * colour.g + 0.114 * colour.b
			bright[y * WIDE + x] = clampi(roundi(y_value * 255.0), 0, 255)
			if x % 2 == 0 and y % 2 == 0:
				var place := (y / 2) * WIDE + x
				tint[place] = clampi(roundi((0.5 + (colour.b - y_value) / 1.772) * 255.0), 0, 255)
				tint[place + 1] = clampi(roundi((0.5 + (colour.r - y_value) / 1.402) * 255.0), 0, 255)
	bright.append_array(tint)
	return bright

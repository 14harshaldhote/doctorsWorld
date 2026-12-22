class_name TableLink
extends RefCounted
## The phone's camera and its place in the room, for "Ward 4 on your table"
## (1.34.0). On an iPhone or iPad a small piece of native code
## (addons/dw_table, added to the Xcode project on export) runs the phone's
## own table finder (ARKit) and hands over, for every camera picture: the
## picture, where the phone was when it was taken, and the spot on the table
## the middle of the screen points at. It all stays on the device: the
## picture is read, drawn and written over by the next one.
##
## The two sides share three environment variables and one file in the
## game's own temporary folder, on the main thread, so no engine headers are
## needed. A picture and its place are always from the same moment, or the
## ward would slide about on the table.
##
## Elsewhere (a Mac, the tests) there is no camera to ask and the ward
## stands on a drawn desk instead. Tests swap in a fake (see TableView).

## Written by the game: "DW1 look WIDTH HEIGHT SCALE X Y Z FILE" while a
## table is wanted, "DW1 on WIDTH HEIGHT SCALE X Y Z FILE" once the model
## stands on one, or "DW1 off". SCALE is 1 for the whole picture, 2 for half
## of it each way; X, Y and Z are where it was put down, in millimetres.
const ORDER := "DW_TABLE"
## Written by the phone: "unsupported", "off", "asking", "denied", "looking"
## (no table yet) or "seeing" (the phone knows where it is).
const STATE := "DW_TABLE_STATE"
## Written by the phone: the number of the last picture, always ten digits.
const FRAME := "DW_TABLE_FRAME"
const FILE := "table.frame"

## The file's first bytes: see Header and Room in addons/dw_table/table_ios.cpp.
const MAGIC := 0x31545744
const HEADER := 256
const ROOM := 10336
const FLATS := 24
const EDGE := 12
const POINTS := 400
const SEEN := 8

## The last picture's brightness and colour, as two textures the table's
## shader puts together, and how the phone's screen crops it.
var luma: ImageTexture
var chroma: ImageTexture
var crop := Transform2D.IDENTITY
## Where the phone is and how its lens sees, in metres, from wherever it was
## when the camera started.
var pose := Transform3D.IDENTITY
## The lens: [x scale, y scale, x shift, y shift], as in a projection matrix.
var lens := [1.0, 1.0, 0.0, 0.0]
## True while the phone is sure where it is.
var steady := false
## The table under the middle of the screen, or null.
var spot: Variant = null
## True when the phone has measured that table, and isn't only guessing.
var measured := false
## Once something is put down: where that spot is now, and how far it has
## turned, as the phone puts its idea of the room right; or null.
var held: Variant = null
var turned := 0.0
## How high the table or floor there is by the phone's latest measurement,
## or null.
var level: Variant = null
## How bright the room is, 1.0 for an ordinary one.
var light := 1.0
## The same as the phone measures it, in lux or near enough.
var lux := 1000.0
## The colour of that light, in kelvin: a bulb is about 2,700, day 6,500.
var warmth := 6500.0

## What the phone knows about the room itself, for RoomMap: the outlines of
## the flat things it has measured (level ones, then upright ones) and the
## loose points it follows on everything else, with their numbers. "looks"
## goes up whenever they are new.
var level_flats: Array[PackedVector3Array] = []
var upright_flats: Array[PackedVector3Array] = []
var points := PackedVector3Array()
var point_numbers := PackedInt64Array()
var looks := 0
## Who is in the picture, for RoomPeople: [kind, how sure, where on the
## screen as shares of it], and where the phone was then. "finds" goes up
## whenever somebody was looked for.
var people: Array = []
var people_from := Transform3D.IDENTITY
var finds := 0
## The battery, 0 to 1 (below 0 when not known), and how hot the phone is,
## 0 fine to 3 far too hot.
var battery := -1.0
var heat := 0

var _last := ""
var _order := ""


func supported() -> bool:
	return OS.get_name() == "iOS" and _env(STATE) != "unsupported"


func state() -> String:
	var said := _env(STATE)
	return said if not said.is_empty() else "off"


func running() -> bool:
	return not _order.is_empty() and _order != "DW1 off"


## Starts the camera for a screen of this size (the phone asks the player
## the first time), or changes how much of the picture is handed over and
## whether it is looking for a table or holding on to the spot "at".
func start(screen: Vector2, scale: int = 1, finding: bool = true, at: Vector3 = Vector3.ZERO) -> void:
	var from := Vector3i((at * 1000.0).round())
	_send("DW1 %s %d %d %d %d %d %d %s" % ["look" if finding else "on", int(screen.x), int(screen.y), scale,
		from.x, from.y, from.z, path()])


func stop() -> void:
	if running():
		_send("DW1 off")
	_last = ""
	spot = null
	held = null
	level = null
	steady = false


## Reads the newest picture and place. True when there was a new one.
func poll() -> bool:
	if not running():
		return false
	var number := _env(FRAME)
	if number.is_empty() or number == _last:
		return false
	_last = number
	return read(_bytes())


static func path() -> String:
	return OS.get_cache_dir().path_join(FILE)


## Takes one picture and its place from the file's bytes.
func read(bytes: PackedByteArray) -> bool:
	if bytes.size() < HEADER + ROOM or bytes.decode_u32(0) != MAGIC:
		return false
	var wide := bytes.decode_u32(8)
	var high := bytes.decode_u32(12)
	var colour_wide := bytes.decode_u32(16)
	var colour_high := bytes.decode_u32(20)
	var bright := wide * high
	var coloured := colour_wide * colour_high * 2
	if wide == 0 or colour_wide == 0 or bytes.size() < HEADER + ROOM + bright + coloured:
		return false
	steady = bytes.decode_u32(24) == 2
	pose = _transform(bytes, 32).affine_inverse()
	lens = [bytes.decode_float(96), bytes.decode_float(96 + 20), bytes.decode_float(96 + 32), bytes.decode_float(96 + 36)]
	crop = Transform2D(Vector2(bytes.decode_float(160), bytes.decode_float(164)),
		Vector2(bytes.decode_float(168), bytes.decode_float(172)),
		Vector2(bytes.decode_float(176), bytes.decode_float(180)))
	var found := bytes.decode_u32(28)
	var known := bytes.decode_u32(204)
	var place := Vector3(bytes.decode_float(184), bytes.decode_float(188), bytes.decode_float(192))
	spot = place if found > 0 else null
	measured = found == 2
	held = place if known & 1 else null
	turned = bytes.decode_float(196)
	level = bytes.decode_float(200) if known & 2 else null
	lux = bytes.decode_float(248)
	light = clampf(lux / 1000.0, 0.2, 2.0)
	warmth = bytes.decode_float(252)
	_read_room(bytes)
	var picture := HEADER + ROOM
	luma = _picture(luma, bytes.slice(picture, picture + bright), wide, high, Image.FORMAT_L8)
	chroma = _picture(chroma, bytes.slice(picture + bright, picture + bright + coloured), colour_wide, colour_high,
		Image.FORMAT_RG8)
	return true


## The room, when there is something new about it.
func _read_room(bytes: PackedByteArray) -> void:
	battery = bytes.decode_float(HEADER + 20)
	heat = bytes.decode_u32(HEADER + 24)
	if bytes.decode_u32(HEADER) != looks:
		looks = bytes.decode_u32(HEADER)
		level_flats = []
		upright_flats = []
		for index in mini(bytes.decode_u32(HEADER + 4), FLATS):
			var from := HEADER + 288 + index * (8 + EDGE * 12)
			var edge := bytes.slice(from + 8, from + 8 + mini(bytes.decode_u32(from + 4), EDGE) * 12).to_float32_array()
			(upright_flats if bytes.decode_u32(from) == 2 else level_flats).append(_corners(edge))
		var count := mini(bytes.decode_u32(HEADER + 8), POINTS)
		points = _corners(bytes.slice(HEADER + 3936, HEADER + 3936 + count * 12).to_float32_array())
		point_numbers = PackedInt64Array(Array(bytes.slice(HEADER + 8736, HEADER + 8736 + count * 4).to_int32_array()))
	if bytes.decode_u32(HEADER + 16) != finds:
		finds = bytes.decode_u32(HEADER + 16)
		people = []
		people_from = _transform(bytes, HEADER + 32).affine_inverse()
		for index in mini(bytes.decode_u32(HEADER + 12), SEEN):
			var from := HEADER + 96 + index * 24
			people.append([["person", "cat", "dog"][clampi(bytes.decode_u32(from) - 1, 0, 2)], bytes.decode_float(from + 4),
				Rect2(bytes.decode_float(from + 8), bytes.decode_float(from + 12), bytes.decode_float(from + 16), bytes.decode_float(from + 20))])


static func _corners(numbers: PackedFloat32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(numbers.size() / 3)
	for index in out.size():
		out[index] = Vector3(numbers[index * 3], numbers[index * 3 + 1], numbers[index * 3 + 2])
	return out


## A 4 by 4 matrix written column by column, as a place and a turn.
static func _transform(bytes: PackedByteArray, from: int) -> Transform3D:
	var columns: Array[Vector3] = []
	for column in 4:
		var at := from + column * 16
		columns.append(Vector3(bytes.decode_float(at), bytes.decode_float(at + 4), bytes.decode_float(at + 8)))
	return Transform3D(columns[0], columns[1], columns[2], columns[3])


## The same texture with a new picture in it, or a new one when the size
## has changed.
static func _picture(old: ImageTexture, data: PackedByteArray, wide: int, high: int, format: Image.Format) -> ImageTexture:
	var image := Image.create_from_data(wide, high, false, format, data)
	if old == null or old.get_width() != wide or old.get_height() != high:
		return ImageTexture.create_from_image(image)
	old.update(image)
	return old


func _send(order: String) -> void:
	if order == _order:
		return
	_order = order
	if OS.get_name() == "iOS":
		OS.set_environment(ORDER, order)


func _env(name: String) -> String:
	return OS.get_environment(name)


func _bytes() -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path())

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

## Written by the game: "DW1 look WIDTH HEIGHT SCALE FILE" while a table is
## wanted, "DW1 on WIDTH HEIGHT SCALE FILE" once the model stands on one, or
## "DW1 off". SCALE is 1 for the whole picture, 2 for half of it each way.
const ORDER := "DW_TABLE"
## Written by the phone: "unsupported", "off", "asking", "denied", "looking"
## (no table yet) or "seeing" (the phone knows where it is).
const STATE := "DW_TABLE_STATE"
## Written by the phone: the number of the last picture, always ten digits.
const FRAME := "DW_TABLE_FRAME"
const FILE := "table.frame"

## The file's first bytes: see HEADER in addons/dw_table/table_ios.cpp.
const MAGIC := 0x31545744
const HEADER := 256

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
## How bright the room is, 1.0 for an ordinary one.
var light := 1.0
## The same as the phone measures it, in lux or near enough.
var lux := 1000.0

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
## whether it goes on looking for tables.
func start(screen: Vector2, scale: int = 1, finding: bool = true) -> void:
	_send("DW1 %s %d %d %d %s" % ["look" if finding else "on", int(screen.x), int(screen.y), scale, path()])


func stop() -> void:
	if running():
		_send("DW1 off")
	_last = ""
	spot = null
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
	if bytes.size() < HEADER or bytes.decode_u32(0) != MAGIC:
		return false
	var wide := bytes.decode_u32(8)
	var high := bytes.decode_u32(12)
	var colour_wide := bytes.decode_u32(16)
	var colour_high := bytes.decode_u32(20)
	var bright := wide * high
	var coloured := colour_wide * colour_high * 2
	if wide == 0 or colour_wide == 0 or bytes.size() < HEADER + bright + coloured:
		return false
	steady = bytes.decode_u32(24) == 2
	pose = _transform(bytes, 32).affine_inverse()
	lens = [bytes.decode_float(96), bytes.decode_float(96 + 20), bytes.decode_float(96 + 32), bytes.decode_float(96 + 36)]
	crop = Transform2D(Vector2(bytes.decode_float(160), bytes.decode_float(164)),
		Vector2(bytes.decode_float(168), bytes.decode_float(172)),
		Vector2(bytes.decode_float(176), bytes.decode_float(180)))
	spot = _transform(bytes, 184).origin if bytes.decode_u32(28) == 1 else null
	lux = bytes.decode_float(248)
	light = clampf(lux / 1000.0, 0.2, 2.0)
	luma = _picture(luma, bytes.slice(HEADER, HEADER + bright), wide, high, Image.FORMAT_L8)
	chroma = _picture(chroma, bytes.slice(HEADER + bright, HEADER + bright + coloured), colour_wide, colour_high,
		Image.FORMAT_RG8)
	return true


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

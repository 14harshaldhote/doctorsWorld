class_name TableLink
extends RefCounted
## The phone's camera and its place in the room, for "Ward 4 on your table"
## (1.34.0). A small piece of the phone's own code (addons/dw_table on an
## iPhone or iPad, Sight.java and Page.java in addons/dw_android on an
## Android phone) runs the phone's table finder (ARKit or ARCore) and hands
## over, for every camera picture: the picture, where the phone was when it
## was taken, and the spot on the table the middle of the screen points at.
## It all stays on the device: the picture is read, drawn and written over
## by the next one.
##
## The two sides share three words of PhoneSide's and one file in the
## game's own temporary folder, the same on both kinds of phone. A picture and
## its place are always from the same moment, or the ward would slide about on
## the table. The phone copies each picture on a thread of its own, into the
## half of the file the game isn't reading.
##
## Elsewhere (a Mac, the tests) there is no camera to ask and the ward
## stands on a drawn desk instead. Tests swap in a fake (see TableView).

## Written by the game: "DW1 look WIDTH HEIGHT SCALE X Y Z FILE" while a
## table is wanted, "DW1 on WIDTH HEIGHT SCALE X Y Z FILE" once the model
## stands on one, or "DW1 off". SCALE is how much of the picture is handed
## over (WHOLE, HALF or EASY); X, Y and Z are where it was put down, in
## millimetres.
const ORDER := "DW_TABLE"
## Written by the phone: "unsupported", "off", "asking", "denied", "looking"
## (no table yet) or "seeing" (the phone knows where it is).
const STATE := "DW_TABLE_STATE"
## Written by the phone: the number of the last picture, always ten digits.
const FRAME := "DW_TABLE_FRAME"
const FILE := "table.frame"

## The whole picture; half of it each way; and half of it 30 times a second,
## measuring nothing that can be left out, for a phone that is hot or old.
const WHOLE := 1
const HALF := 2
const EASY := 3

## The file's first bytes: see Header and Room in addons/dw_table/table_ios.cpp
## (Page.java writes the same).
const MAGIC := 0x31545744
const HEADER := 256
const ROOM := 10336
const FLATS := 24
const EDGE := 12
const POINTS := 400
const SEEN := 8
## Behind the two pictures: "Front" in table_ios.cpp, and then two bytes a
## point.
const FRONT := 96
## How far away somebody's outline can say they are, in metres.
const NEAREST := 0.15
const FURTHEST := 12.0

## The last picture's brightness and colour, as two textures the table's
## shader puts together, and how the phone's screen crops it.
var luma: ImageTexture
var chroma: ImageTexture
## The outline of the real people in it, the player's own hands too, for
## InFront: who is there, and how far away. Null when nobody is, or when the
## phone takes it easy.
var near: ImageTexture
var crop := Transform2D.IDENTITY
## What stands in the room in front of the scene, for RealThings: what is a
## thing, and how far away it is. The phone finds them a few times a second
## (1.44.0), so they come with where it was then and how that picture was
## taken: focal lengths and middle, as shares of its width and height.
## "fronts_looks" goes up with every look. Null when there are none.
var fronts: ImageTexture
var fronts_from := Transform3D.IDENTITY
var fronts_lens := Vector4(0.87, 1.15, 0.5, 0.5)
var fronts_looks := 0
## Where the phone is and how its lens sees, in metres, from wherever it was
## when the camera started.
var pose := Transform3D.IDENTITY
## The lens: [x scale, y scale, x shift, y shift], as in a projection matrix.
var lens := [1.0, 1.0, 0.0, 0.0]
## True while the phone is sure where it is.
var steady := false
## True while it at least has an idea. That is worth nearly as much: on real
## iPhones "unsure" lasts for the first seconds and in front of any plain
## wall, and the place is within a centimetre or two all the same.
var there := false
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

## How bright the picture is and how much there is to see in it, 0 to 1.
var sight := 0.5
var spread := 0.2

## What the phone knows about the room itself, for RoomMap: the outlines of
## the flat things it has measured (level ones, then upright ones) and the
## loose points it follows on everything else, with their numbers. "looks"
## goes up whenever they are new.
var level_flats: Array[PackedVector3Array] = []
var upright_flats: Array[PackedVector3Array] = []
var points := PackedVector3Array()
var point_numbers := PackedInt64Array()
var looks := 0
## What they say about flat things that nobody has measured yet.
var loose := LooseLevel.new()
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

## How many times bigger than it is the room is taken to be. With 7 the
## player's desk is as wide as a room, so an operation that stands on it in
## its own size is one that fits on a desk (InsideView.small). Everything
## read from the phone goes by it.
var bigger := 1.0

var _last := ""
var _order := ""
var _outline: ImageTexture
var _marks: ImageTexture


func supported() -> bool:
	return PhoneSide.here() and _env(STATE) != "unsupported"


func state() -> String:
	var said := _env(STATE)
	return said if not said.is_empty() else "off"


## True while a finger is over the camera, or the phone lies on its back in
## the dark: there is a picture, and nothing in it.
func covered() -> bool:
	return running() and (sight < 0.05 or sight < 0.35 and spread < 0.02)


## Takes the room to be another number of times bigger from now on, what is
## known of it so far included. Returns how many times what it was.
func resize(to: float) -> float:
	var by := to / bigger
	bigger = to
	pose.origin *= by
	fronts_from.origin *= by
	for index in level_flats.size():
		level_flats[index] = _grown(level_flats[index], by)
	for index in upright_flats.size():
		upright_flats[index] = _grown(upright_flats[index], by)
	points = _grown(points, by)
	spot = (spot as Vector3) * by if spot != null else null
	held = (held as Vector3) * by if held != null else null
	level = float(level) * by if level != null else null
	return by


static func _grown(corners: PackedVector3Array, by: float) -> PackedVector3Array:
	return Transform3D(Basis.from_scale(Vector3.ONE * by), Vector3.ZERO) * corners


func running() -> bool:
	return not _order.is_empty() and _order != "DW1 off"


## Starts the camera for a screen of this size (the phone asks the player
## the first time), or changes how much of the picture is handed over and
## whether it is looking for a table or holding on to the spot "at".
## afresh: forget the room first (the player has been away with the phone).
func start(screen: Vector2, scale: int = 1, finding: bool = true, at: Vector3 = Vector3.ZERO, afresh: bool = false) -> void:
	var from := Vector3i((at / bigger * 1000.0).round())
	_send("DW1 %s %d %d %d %d %d %d %s" % ["again" if afresh else "look" if finding else "on", int(screen.x), int(screen.y),
		scale, from.x, from.y, from.z, path()])


func stop() -> void:
	if running():
		_send("DW1 off")
	_last = ""
	spot = null
	held = null
	level = null
	near = null
	fronts = null
	steady = false
	there = false
	sight = 0.5
	spread = 0.2


## Reads the newest picture and place. True when there was a new one.
func poll() -> bool:
	if not running():
		return false
	var number := _env(FRAME)
	if number.is_empty() or number == _last:
		return false
	_last = number
	return _read_newest()


static func path() -> String:
	return OS.get_cache_dir().path_join(FILE)


## The file is only read as far as it has to be: what the phone knows, then
## the picture that is finished.
func _read_newest() -> bool:
	var file := FileAccess.open(path(), FileAccess.READ)
	return file != null and read(file.get_buffer(HEADER + ROOM), file)


## Takes one picture and its place from the file's bytes, or from its first
## bytes and the file itself.
func read(bytes: PackedByteArray, file: FileAccess = null) -> bool:
	if bytes.size() < HEADER + ROOM or bytes.decode_u32(0) != MAGIC:
		return false
	var wide := bytes.decode_u32(8)
	var high := bytes.decode_u32(12)
	var colour_wide := bytes.decode_u32(16)
	var colour_high := bytes.decode_u32(20)
	var bright := wide * high
	var coloured := colour_wide * colour_high * 2
	var kept := mini(bytes.decode_u32(228), 1 << 20)
	var picture := HEADER + ROOM + (bright + coloured + kept) * mini(bytes.decode_u32(208), 1)
	if wide == 0 or colour_wide == 0 or (bytes.size() if file == null else file.get_length()) < picture + bright + coloured:
		return false
	steady = bytes.decode_u32(24) == 2
	there = bytes.decode_u32(24) >= 1
	var seen_from := _transform(bytes, 32)
	if _makes_sense(seen_from):
		pose = _in_room(seen_from.affine_inverse())
	else:
		steady = false
		there = false
	var glass := [bytes.decode_float(96), bytes.decode_float(96 + 20), bytes.decode_float(96 + 32), bytes.decode_float(96 + 36)]
	# With a lens that can't be, nothing would be drawn at all: better the
	# last good one, or an ordinary phone's.
	if glass.all(func(part: float) -> bool: return is_finite(part)) and minf(glass[0], glass[1]) > 0.3 \
			and maxf(glass[0], glass[1]) < 20.0 and maxf(absf(glass[2]), absf(glass[3])) < 1.0:
		lens = glass
	crop = Transform2D(Vector2(bytes.decode_float(160), bytes.decode_float(164)),
		Vector2(bytes.decode_float(168), bytes.decode_float(172)),
		Vector2(bytes.decode_float(176), bytes.decode_float(180)))
	var found := bytes.decode_u32(28)
	var known := bytes.decode_u32(204)
	var place := Vector3(bytes.decode_float(184), bytes.decode_float(188), bytes.decode_float(192)) * bigger
	spot = place if found > 0 else null
	measured = found == 2
	held = place if known & 1 else null
	turned = bytes.decode_float(196)
	level = bytes.decode_float(200) * bigger if known & 2 else null
	lux = bytes.decode_float(248)
	light = clampf(lux / 1000.0, 0.2, 2.0)
	warmth = bytes.decode_float(252)
	sight = bytes.decode_float(212)
	spread = bytes.decode_float(216)
	_read_room(bytes)
	if file != null:
		file.seek(picture)
	luma = _picture(luma, file.get_buffer(bright) if file != null else bytes.slice(picture, picture + bright), wide, high,
		Image.FORMAT_L8)
	chroma = _picture(chroma, file.get_buffer(coloured) if file != null else bytes.slice(picture + bright, picture + bright + coloured),
		colour_wide, colour_high, Image.FORMAT_RG8)
	var near_wide := bytes.decode_u32(220)
	var near_high := bytes.decode_u32(224)
	var points := near_wide * near_high * 2
	near = null
	if points > 0 and points <= kept:
		var from := picture + bright + coloured
		var outline := file.get_buffer(points) if file != null else bytes.slice(from, from + points)
		if outline.size() == points:
			_outline = _picture(_outline, outline, near_wide, near_high, Image.FORMAT_RG8)
			near = _outline
	if bytes.decode_u32(232) != fronts_looks:
		_read_things(bytes, file, HEADER + ROOM + (bright + coloured + kept) * mini(bytes.decode_u32(236), 2))
	return true


## What stands in front, when the phone has looked again.
func _read_things(bytes: PackedByteArray, file: FileAccess, from: int) -> void:
	if file != null:
		file.seek(from)
	var front := file.get_buffer(FRONT) if file != null else bytes.slice(from, from + FRONT)
	if front.size() < FRONT:
		return
	fronts_looks = bytes.decode_u32(232)
	fronts = null
	var wide := front.decode_u32(4)
	var high := front.decode_u32(8)
	var seen_from := _transform(front, 32)
	if front.decode_u32(12) == 0 or wide < 8 or high < 8 or wide * high > 1 << 19 or not _makes_sense(seen_from):
		return
	var marks := file.get_buffer(wide * high * 2) if file != null else bytes.slice(from + FRONT, from + FRONT + wide * high * 2)
	if marks.size() < wide * high * 2:
		return
	fronts_from = _in_room(seen_from.affine_inverse())
	fronts_lens = Vector4(front.decode_float(16) / wide, front.decode_float(20) / high, front.decode_float(24) / wide, front.decode_float(28) / high)
	_marks = _picture(_marks, marks, wide, high, Image.FORMAT_RG8)
	fronts = _marks


## A place in the real room, in a room this much bigger.
func _in_room(place: Transform3D) -> Transform3D:
	return Transform3D(place.basis, place.origin * bigger)


## True for a place a phone can be in: a turn, and somewhere finite.
static func _makes_sense(place: Transform3D) -> bool:
	return place.is_finite() and absf(absf(place.basis.determinant()) - 1.0) < 0.05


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
			(upright_flats if bytes.decode_u32(from) == 2 else level_flats).append(_corners(edge, bigger))
		var count := mini(bytes.decode_u32(HEADER + 8), POINTS)
		points = _corners(bytes.slice(HEADER + 3936, HEADER + 3936 + count * 12).to_float32_array(), bigger)
		point_numbers = PackedInt64Array(Array(bytes.slice(HEADER + 8736, HEADER + 8736 + count * 4).to_int32_array()))
	if bytes.decode_u32(HEADER + 16) != finds:
		finds = bytes.decode_u32(HEADER + 16)
		people = []
		people_from = _in_room(_transform(bytes, HEADER + 32).affine_inverse())
		for index in mini(bytes.decode_u32(HEADER + 12), SEEN):
			var from := HEADER + 96 + index * 24
			people.append([["person", "cat", "dog"][clampi(bytes.decode_u32(from) - 1, 0, 2)], bytes.decode_float(from + 4),
				Rect2(bytes.decode_float(from + 8), bytes.decode_float(from + 12), bytes.decode_float(from + 16), bytes.decode_float(from + 20))])


static func _corners(numbers: PackedFloat32Array, scale: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(numbers.size() / 3)
	for index in out.size():
		out[index] = Vector3(numbers[index * 3], numbers[index * 3 + 1], numbers[index * 3 + 2]) * scale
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
	if PhoneSide.here():
		PhoneSide.tell(ORDER, order)


func _env(name: String) -> String:
	return PhoneSide.told(name)

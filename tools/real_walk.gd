class_name RealWalk
extends TableLink
## Plays back how a real iPhone moved and what it thought of the room, for
## tools/walk_check.gd: the walks round chairs and bikes in Google's
## Objectron set, which were filmed with the same table finder (ARKit) the
## game uses. It answers as addons/dw_table does: a floor under the middle,
## then the held spot and the latest height there. See docs/DEVELOPMENT.md
## for where the walks come from; they are not part of the game.

## How far the held spot looks up and down for its floor, as in table_ios.cpp.
const REACH := 0.35

var title := ""
## The thing they walked round, on the floor (x, z).
var middle := Vector2.ZERO
## The real floor's height, worked out from the film alone, or null.
var floor_really: Variant = null
var frame := -1

var _planes: Array = []
var _frames: Array = []
var _rooms := {}
var _finding := true
var _put := Vector3.ZERO
var _height: Variant = null


static func from_file(path_to: String) -> RealWalk:
	var said := JSON.parse_string(FileAccess.get_file_as_string(path_to)) as Dictionary
	var walk := RealWalk.new()
	walk.title = str(said["name"])
	walk.middle = Vector2(said["middle"][0], said["middle"][1])
	walk.floor_really = said["floor"]
	walk._frames = said["frames"]
	for plane: Array in said["planes"]:
		var edge := PackedVector2Array()
		for at in range(0, (plane[2] as Array).size(), 2):
			edge.append(Vector2(plane[2][at], plane[2][at + 1]))
		walk._planes.append([Vector3(plane[0][0], plane[0][1], plane[0][2]), Vector3(plane[1][0], plane[1][1], plane[1][2]), edge])
	var room := path_to.trim_suffix(".json") + ".room"
	if FileAccess.file_exists(room):
		for entry: Array in JSON.parse_string(FileAccess.get_file_as_string(room)):
			walk._rooms[int(entry[0])] = entry
	# What an iPhone's own lens and a 16:9 screen come to.
	walk.lens = [1.51, 2.68, 0.0, 0.0]
	walk.luma = ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_L8))
	walk.chroma = ImageTexture.create_from_image(Image.create_empty(2, 2, false, Image.FORMAT_RG8))
	return walk


func supported() -> bool:
	return true


func state() -> String:
	return "seeing"


func start(_screen: Vector2, _scale: int = 1, finding: bool = true, at: Vector3 = Vector3.ZERO, _afresh: bool = false) -> void:
	if not finding and _finding:
		_height = null
	_finding = finding
	_put = at


func stop() -> void:
	pass


## The next picture's moment. False when the walk is over.
func next() -> bool:
	frame += 1
	return frame < _frames.size()


func seconds() -> float:
	return float(_frames[frame][0])


func length() -> float:
	return float(_frames[-1][0])


func poll() -> bool:
	var now := _frames[frame] as Array
	var m := now[1] as Array
	pose = Transform3D(Vector3(m[0], m[1], m[2]), Vector3(m[3], m[4], m[5]), Vector3(m[6], m[7], m[8]), Vector3(m[9], m[10], m[11]))
	steady = int(now[2]) == 3
	there = int(now[2]) >= 2
	lux = float(now[3])
	if _rooms.has(frame):
		var room := _rooms[frame] as Array
		level_flats = []
		upright_flats = []
		for flat: Array in room[1]:
			(upright_flats if int(flat[0]) == 2 else level_flats).append(_corners(PackedFloat32Array(flat[1]), 1.0))
		point_numbers = PackedInt64Array(room[2])
		points = _corners(PackedFloat32Array(room[3]), 1.0)
		looks += 1
	spot = null
	held = null
	level = null
	if _finding:
		var best: Variant = _floor_at(middle, null)
		measured = best != null
		if best == null:
			best = _guess()
		if best != null:
			spot = Vector3(middle.x, best, middle.y)
	else:
		held = _put
		if frame % 10 == 0:
			var there: Variant = _floor_at(Vector2(_put.x, _put.z), _height if _height != null else _put.y)
			if there != null:
				_height = there
		level = _height
	return true


## The measured floor at a place: the one nearest to "about", or the top one
## that isn't a seat or a table (they would point beside it).
func _floor_at(at: Vector2, about: Variant) -> Variant:
	var best: Variant = null
	for index: float in _frames[frame][4]:
		var plane := _planes[int(index)] as Array
		var y := _height_at(plane, at)
		if not Geometry2D.is_point_in_polygon(at, plane[2]):
			continue
		if about == null:
			if not RoomMap.is_raised(self, Vector3(at.x, y, at.y)):
				best = y if best == null else maxf(best, y)
		elif absf(y - float(about)) < REACH and (best == null or absf(y - float(about)) < absf(float(best) - float(about))):
			best = y
	return best


## A measured floor nearby, carried on to the middle.
func _guess() -> Variant:
	var best: Variant = null
	for index: float in _frames[frame][4]:
		var y := _height_at(_planes[int(index)], middle)
		best = y if best == null else minf(best, y)
	return best


static func _height_at(plane: Array, at: Vector2) -> float:
	var from := plane[0] as Vector3
	var up := plane[1] as Vector3
	return from.y - ((at.x - from.x) * up.x + (at.y - from.z) * up.z) / up.y

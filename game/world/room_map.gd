class_name RoomMap
extends RefCounted
## The player's own room, as far as their phone has seen it (1.36.0): which
## bits of the floor are floor, and where something stands. It is made from
## what every iPhone with the camera on knows, so no LiDAR scanner is needed:
## the outlines of flat things (TableLink.level_flats and upright_flats) and
## the loose points the phone follows on everything else.
##
## A plain white wall can't be seen at all. So nothing is ever taken to be
## clear because nothing was seen there: only floor that was seen is floor,
## and a wall never is. That is what keeps a bed out of one.
##
## Places are the phone's own metres, seen from above (x, z). Nothing here
## is kept once the camera is off.

## The room is noted in squares this wide.
const CELL := 0.1
## Loose points this far over the floor are something to walk into: lower is
## a rug or the phone's own guesswork, higher is a lamp or a shelf.
const FROM := 0.12
const TO := 1.95
## Points in a square and the ones round it before it counts: a lone one is
## often a mistake.
const ENOUGH := 5
## A flat thing this far over the floor is furniture, not the same floor.
const RAISED := 0.2
## The edge of a measured floor is drawn a little too far by the phone.
const EDGE_OUT := 0.06
const MOST_POINTS := 6000
## How much is worked through with each picture.
const POINTS_AT_ONCE := 50
const FLATS_AT_ONCE := 3

enum {UNSEEN, FLOOR, THING}

var floor_at := 0.0

var _floor := {}
var _things := {}
var _count := {}
var _where := {}
var _order := PackedInt64Array()
var _looks := -1
var _trod := {}
var _trod_last := Vector2i(1 << 20, 0)
# What is still to be worked through.
var _points := PackedVector3Array()
var _numbers := PackedInt64Array()
var _from := 0
var _flats: Array = []
var _new_floor := {}
var _new_things := {}


static func cell(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.y / CELL))


## Takes in what the phone has newly learnt, a little with every picture so
## that no picture has to wait. height: how high the floor is.
func learn(link: TableLink, height: float) -> void:
	if absf(height - floor_at) > 0.03:
		floor_at = height
		_recount()
	if _flats.is_empty() and _points.is_empty():
		if link.looks == _looks:
			return
		_looks = link.looks
		_points = link.points
		_numbers = link.point_numbers
		_from = 0
		for edge in link.level_flats:
			_flats.append([edge, true])
		for edge in link.upright_flats:
			_flats.append([edge, false])
		_new_floor = {}
		_new_things = {}
	if not _points.is_empty():
		for index in range(_from, mini(_from + POINTS_AT_ONCE, _points.size())):
			_note_point(_numbers[index], _points[index])
		_from += POINTS_AT_ONCE
		if _from >= _points.size():
			_points = PackedVector3Array()
	for one in mini(FLATS_AT_ONCE, _flats.size()):
		var flat := _flats.pop_back() as Array
		if flat[1]:
			_lay(flat[0])
		else:
			_stand(flat[0])
		if _flats.is_empty():
			_floor = _new_floor
			_things = _new_things


## Somebody stands here, so it is floor, whatever the phone thinks.
func trod(at: Vector2) -> void:
	var here := cell(at)
	if here == _trod_last:
		return
	_trod_last = here
	for x in range(-2, 3):
		for y in range(-2, 3):
			if x * x + y * y <= 5:
				_trod[here + Vector2i(x, y)] = true


## True when a level thing the phone points at is a seat or a table top: a
## good piece of floor lies well under it.
static func is_raised(link: TableLink, at: Vector3) -> bool:
	for edge in link.level_flats:
		var middle := Vector3.ZERO
		var low := Vector2(INF, INF)
		var high := -low
		for corner in edge:
			middle += corner / edge.size()
			low = low.min(Vector2(corner.x, corner.z))
			high = high.max(Vector2(corner.x, corner.z))
		var under := at.y - middle.y
		if under > 0.25 and under < 1.2 and (high.x - low.x) * (high.y - low.y) > 0.9 \
				and Rect2(low, high - low).grow(0.6).has_point(Vector2(at.x, at.z)):
			return true
	return false


## What is known about a place: floor, something standing there, or nothing.
func what(at: Vector2) -> int:
	var here := cell(at)
	if _trod.has(here):
		return FLOOR
	if _things.has(here) or int(_count.get(here, 0)) >= ENOUGH:
		return THING
	return FLOOR if _floor.has(here) else UNSEEN


## How much of a turned rectangle, its edges too, on the floor has been seen as floor (0 to
## 1), and how much of it something stands in.
func share(place: Transform2D, rect: Rect2, step: float = CELL) -> Vector2:
	var seen := 0
	var taken := 0
	var across := maxi(2, ceili(rect.size.x / step) + 1)
	var down := maxi(2, ceili(rect.size.y / step) + 1)
	for x in across:
		for y in down:
			var here := what(place * (rect.position + Vector2(x / (across - 1.0), y / (down - 1.0)) * rect.size))
			seen += 1 if here == FLOOR else 0
			taken += 1 if here == THING else 0
	return Vector2(seen, taken) / float(across * down)


## How far somebody may go from a place along a direction before something
## stands in the way, up to "most" metres. Their shoulders count.
func room_ahead(from: Vector2, way: Vector2, most: float) -> float:
	if way.length() < 0.01:
		return most
	var ahead := way.normalized()
	var side := ahead.orthogonal() * 0.18
	var gone := 0.15
	while gone < most:
		var hits := 0
		for off: Vector2 in [Vector2.ZERO, side, -side]:
			hits += 1 if what(from + ahead * gone + off) == THING else 0
		if hits >= 2:
			return gone
		gone += CELL
	return most


## The nearest thing round a place, or null.
func nearest(from: Vector2, within: float) -> Variant:
	var best: Variant = null
	var reach := ceili(within / CELL)
	var middle := cell(from)
	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			var here := (Vector2(middle + Vector2i(x, y)) + Vector2(0.5, 0.5)) * CELL
			if here.distance_to(from) <= within and what(here) == THING \
					and (best == null or here.distance_to(from) < (best as Vector2).distance_to(from)):
				best = here
	return best


## Everything that stands round a place, as rows of squares, for the physics.
func rows_near(from: Vector2, within: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var reach := ceili(within / CELL)
	var middle := cell(from)
	for y in range(-reach, reach + 1):
		var start := 0
		var long := 0
		for x in range(-reach, reach + 2):
			var here := middle + Vector2i(x, y)
			if x <= reach and what((Vector2(here) + Vector2(0.5, 0.5)) * CELL) == THING:
				start = here.x if long == 0 else start
				long += 1
			elif long > 0:
				out.append(Rect2(Vector2(start, here.y) * CELL, Vector2(long, 1) * CELL))
				long = 0
	return out


# --- Noting it down ----------------------------------------------------------------

func _note_point(number: int, at: Vector3) -> void:
	if _where.has(number):
		var was := _where[number] as Vector3
		if was.distance_squared_to(at) < 0.0004:
			return
		_weigh(was, -1)
	else:
		_order.append(number)
	_where[number] = at
	_weigh(at, 1)
	if _order.size() > MOST_POINTS:
		for old in _order.slice(0, MOST_POINTS / 4):
			_weigh(_where[old], -1)
			_where.erase(old)
		_order = _order.slice(MOST_POINTS / 4)


## A point counts for its own square and the four beside it.
func _weigh(at: Vector3, by: int) -> void:
	if at.y < floor_at + FROM or at.y > floor_at + TO:
		return
	var here := cell(Vector2(at.x, at.z))
	for beside: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var now := int(_count.get(here + beside, 0)) + by
		if now <= 0:
			_count.erase(here + beside)
		else:
			_count[here + beside] = now


func _recount() -> void:
	_count.clear()
	for number: int in _where:
		_weigh(_where[number], 1)


## A level outline is floor, or the top of something.
func _lay(edge: PackedVector3Array) -> void:
	var middle := 0.0
	for corner in edge:
		middle += corner.y / edge.size()
	if absf(middle - floor_at) < RAISED * 0.75:
		_fill(edge, _new_floor, EDGE_OUT)
	elif middle > floor_at + RAISED and middle < floor_at + TO:
		_fill(edge, _new_things, 0.0)


## Marks every square whose middle is inside an outline, a little in from
## its edge: row by row, from where the outline is crossed to where it is
## crossed again.
func _fill(edge: PackedVector3Array, into: Dictionary, inwards: float) -> void:
	var low := INF
	var high := -INF
	for corner in edge:
		low = minf(low, corner.z)
		high = maxf(high, corner.z)
	for y in range(ceili((low + inwards) / CELL - 0.5), floori((high - inwards) / CELL - 0.5) + 1):
		var line := (y + 0.5) * CELL
		var crossed := PackedFloat32Array()
		var from := edge[edge.size() - 1]
		for to in edge:
			if (from.z > line) != (to.z > line):
				crossed.append(from.x + (to.x - from.x) * (line - from.z) / (to.z - from.z))
			from = to
		crossed.sort()
		for pair in range(0, crossed.size() - 1, 2):
			for x in range(ceili((crossed[pair] + inwards) / CELL - 0.5), floori((crossed[pair + 1] - inwards) / CELL - 0.5) + 1):
				into[Vector2i(x, y)] = true


## Marks the squares an upright flat thing stands on: a wall, a wardrobe.
func _stand(edge: PackedVector3Array) -> void:
	var low := INF
	var high := -INF
	for corner in edge:
		low = minf(low, corner.y)
		high = maxf(high, corner.y)
	if high < floor_at + 0.3 or low > floor_at + TO:
		return
	var ends := [Vector2(edge[0].x, edge[0].z), Vector2(edge[0].x, edge[0].z)]
	for one in edge:
		for other in edge:
			if Vector2(one.x, one.z).distance_to(Vector2(other.x, other.z)) > (ends[0] as Vector2).distance_to(ends[1]):
				ends = [Vector2(one.x, one.z), Vector2(other.x, other.z)]
	var steps := ceili((ends[0] as Vector2).distance_to(ends[1]) / (CELL * 0.5))
	for step in steps + 1:
		_new_things[cell((ends[0] as Vector2).lerp(ends[1], float(step) / maxf(steps, 1.0)))] = true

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
## One this far under it is a step, a kerb or the road, where there is no
## floor over it.
const LOWER := 0.13
const LOWEST := 4.0
## A shiny floor has a second one in it, upside down and lower: a lower thing
## with this much of it under the floor is that, and not a step.
const REFLECTED := 0.12
## Pictures from one look at the whole room to the next: a room doesn't
## change faster than that, and the phone has a theatre to draw.
const REST := 6
## Only what is this near the phone is noted, in squares.
const REACH := 50
## Two level things under the same place, this far apart and no further, are
## the phone's two ideas of one bit of ground: it isn't flat. They count
## when they are at least this large (square metres).
const UNEVEN := 0.12
const UNEVEN_MOST := 0.4
const UNEVEN_FROM := 1.0
## No table or bed is larger than this (square metres).
const FURNITURE := 5.0
## How far over the floor somebody standing holds a phone, children too.
const HELD_FROM := 0.85
const HELD_TO := 1.9
## A level thing smaller than this is not taken for the floor (square metres).
const FLOOR_FROM := 0.3
## An upright flat thing at least this wide that goes up this far is a wall,
## or as good as one to put a bed's head to (metres).
const WALL_WIDE := 0.9
const WALL_HIGH := 1.0
## A level thing this high over the floor and at least this large can be sat
## on: a sofa, a chair, the side of a bed.
const SEAT_FROM := 0.33
const SEAT_TO := 0.58
const SEAT_SIZE := 0.09
## The edge of a measured floor is drawn a little too far by the phone.
const EDGE_OUT := 0.06
const MOST_POINTS := 6000
## How much is worked through with each picture.
const POINTS_AT_ONCE := 50
const FLATS_AT_ONCE := 2

enum {UNSEEN, FLOOR, THING, DROP}

var floor_at := 0.0
## What stopped room_ahead: THING or DROP.
var hit := THING

var _floor := {}
var _things := {}
var _drops := {}
var _count := {}
var _where := {}
var _order := PackedInt64Array()
var _looks := -1
var _rest := 0
var _trod := {}
var _trod_last := Vector2i(1 << 20, 0)
# What is still to be worked through.
var _points := PackedVector3Array()
var _numbers := PackedInt64Array()
var _from := 0
var _flats: Array = []
var _new_floor := {}
var _new_things := {}
var _new_drops := {}
var _low: Array = []
var _around := Rect2i()


static func cell(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.y / CELL))


## Takes in what the phone has newly learnt, a little with every picture so
## that no picture has to wait. height: how high the floor is.
func learn(link: TableLink, height: float) -> void:
	if absf(height - floor_at) > 0.03:
		floor_at = height
		_recount()
	if _flats.is_empty() and _points.is_empty():
		_rest -= 1
		if link.looks == _looks or _rest > 0:
			return
		_looks = link.looks
		_rest = REST
		_points = link.points
		_numbers = link.point_numbers
		_from = 0
		for edge in link.level_flats:
			_flats.append([edge, true])
		for edge in link.upright_flats:
			_flats.append([edge, false])
		_new_floor = {}
		_new_things = {}
		_new_drops = {}
		_low = []
		_around = Rect2i(cell(Vector2(link.pose.origin.x, link.pose.origin.z)), Vector2i.ZERO).grow(REACH)
	if not _points.is_empty():
		for index in range(_from, mini(_from + POINTS_AT_ONCE, _points.size())):
			_note_point(_numbers[index], _points[index])
		_from += POINTS_AT_ONCE
		if _from >= _points.size():
			_points = PackedVector3Array()
	for one in mini(FLATS_AT_ONCE, _flats.size()):
		var flat := _flats.pop_back() as Array
		if flat[1] is int:
			_drop(flat[0])
		elif flat[1]:
			_lay(flat[0])
		else:
			_stand(flat[0])
		if _flats.is_empty() and not _low.is_empty():
			# What is lower than the floor waits until the floor is known.
			_flats = _low
			_low = []
		elif _flats.is_empty():
			_floor = _new_floor
			_things = _new_things
			_drops = _new_drops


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


## True when a level thing the phone points at is a seat or a table top: it
## is no larger than one, they don't stand on it, and a good piece of floor
## lies well under it.
static func is_raised(link: TableLink, at: Vector3) -> bool:
	var stands := RoomGuard.standing(link.pose)
	var lower := false
	for edge in link.level_flats:
		var flat := outline(edge)
		if absf(flat["height"] - at.y) < 0.06 and holds(flat, at) \
				and (flat["size"] > FURNITURE or Geometry2D.is_point_in_polygon(stands, flat["edge"])):
			return false
		var under: float = at.y - flat["height"]
		lower = lower or (under > 0.25 and under < 1.2 and (flat["box"] as Rect2).get_area() > 0.9 \
			and (flat["box"] as Rect2).grow(0.6).has_point(Vector2(at.x, at.z)))
	return lower


## Where the phone points at the floor. It sometimes has two of them, one
## over the other, and hands over the upper one; when nobody could be
## standing on that with a phone in their hand, it is the next one down.
static func settle(link: TableLink) -> Variant:
	if link.spot == null:
		return null
	var at := link.spot as Vector3
	var eye := link.pose.origin
	if eye.y - at.y >= HELD_FROM or is_raised(link, at):
		return at
	var best := -INF
	for edge in link.level_flats:
		var flat := outline(edge)
		if flat["size"] >= UNEVEN_FROM and eye.y - flat["height"] >= HELD_FROM and eye.y - flat["height"] < HELD_TO and holds(flat, at):
			best = maxf(best, flat["height"])
	return at if best == -INF else eye + (at - eye) * ((best - eye.y) / (at.y - eye.y))


## How high the floor is by everything the phone has measured, wherever it
## points now, or null: something level that somebody could have their feet
## on with a phone in their hands. Anything larger than furniture is floor,
## and the highest of those (a shiny floor has its reflection under it).
## Otherwise it is the lowest, as beds and tables stand on it.
static func floor_under(link: TableLink) -> Variant:
	var large: Variant = null
	var small: Variant = null
	for edge in link.level_flats:
		var flat := outline(edge)
		var height := float(flat["height"])
		var down := link.pose.origin.y - height
		if flat["size"] < FLOOR_FROM or down < HELD_FROM or down > HELD_TO:
			continue
		if flat["size"] > FURNITURE:
			large = height if large == null else maxf(large, height)
		else:
			small = height if small == null else minf(small, height)
	return large if large != null else small


## An outline as seen from above: its height, size (square metres), edge and
## the box round it.
static func outline(edge: PackedVector3Array) -> Dictionary:
	var height := 0.0
	var seen := PackedVector2Array()
	var size := 0.0
	for index in edge.size():
		var corner := Vector2(edge[index].x, edge[index].z)
		var next := edge[(index + 1) % edge.size()]
		height += edge[index].y / edge.size()
		size += corner.cross(Vector2(next.x, next.z)) / 2.0
		seen.append(corner)
	var box := Rect2(seen[0], Vector2.ZERO)
	for corner in seen:
		box = box.expand(corner)
	return {"height": height, "size": absf(size), "edge": seen, "box": box}


static func holds(flat: Dictionary, at: Vector3) -> bool:
	return Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), flat["edge"])


## True when this isn't one flat piece of ground: a slope, long grass, a heap
## of leaves. A table stood there slides about.
static func is_uneven(link: TableLink, at: Vector3) -> bool:
	return unevenness(link, at) > UNEVEN


## How far apart the phone's ideas of how high the ground is right here are
## (metres). A larger one further down is the floor's own reflection.
static func unevenness(link: TableLink, at: Vector3) -> float:
	var low := at.y
	var high := at.y
	var size := 0.0
	for edge in link.level_flats:
		var flat := outline(edge)
		if absf(flat["height"] - at.y) < 0.02 and holds(flat, at):
			size = maxf(size, flat["size"])
	for edge in link.level_flats:
		var flat := outline(edge)
		if absf(flat["height"] - at.y) > UNEVEN_MOST or flat["size"] < UNEVEN_FROM or not holds(flat, at):
			continue
		if flat["height"] < at.y and flat["size"] > size:
			continue
		low = minf(low, flat["height"])
		high = maxf(high, flat["height"])
	return high - low


## What is known about a place: floor, something standing there, ground that
## is lower than the floor, or nothing.
func what(at: Vector2) -> int:
	var here := cell(at)
	if _trod.has(here):
		return FLOOR
	if _things.has(here) or int(_count.get(here, 0)) >= ENOUGH:
		return THING
	if _floor.has(here):
		return FLOOR
	return DROP if _drops.has(here) else UNSEEN


## How much of a turned rectangle on the floor, its edges too, has been seen
## as floor (0 to 1), and how much of it something stands in or drops away.
func share(place: Transform2D, rect: Rect2, step: float = CELL) -> Vector2:
	var seen := 0
	var taken := 0
	var across := maxi(2, ceili(rect.size.x / step) + 1)
	var down := maxi(2, ceili(rect.size.y / step) + 1)
	for x in across:
		for y in down:
			var here := what(place * (rect.position + Vector2(x / (across - 1.0), y / (down - 1.0)) * rect.size))
			seen += 1 if here == FLOOR else 0
			taken += 1 if here >= THING else 0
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
		var drops := 0
		for off: Vector2 in [Vector2.ZERO, side, -side]:
			var here := what(from + ahead * gone + off)
			hits += 1 if here >= THING else 0
			drops += 1 if here == DROP else 0
		if hits >= 2:
			hit = DROP if drops >= 2 else THING
			return gone
		gone += CELL
	return most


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
	if middle < floor_at + RAISED and middle > floor_at - LOWER:
		_fill(edge, _new_floor, EDGE_OUT)
	elif middle >= floor_at + RAISED and middle < floor_at + TO:
		_fill(edge, _new_things, 0.0)
	elif middle < floor_at - LOWER and middle > floor_at - LOWEST:
		_low.append([edge, 0])


## Lower ground, unless it is the floor's own reflection.
func _drop(edge: PackedVector3Array) -> void:
	var here := {}
	_fill(edge, here, 0.0)
	var under := 0
	for square: Vector2i in here:
		under += 1 if _new_floor.has(square) else 0
	if under < here.size() * REFLECTED:
		_new_drops.merge(here)


## Marks every square whose middle is inside an outline, a little in from
## its edge: row by row, from where the outline is crossed to where it is
## crossed again.
func _fill(edge: PackedVector3Array, into: Dictionary, inwards: float) -> void:
	var low := INF
	var high := -INF
	for corner in edge:
		low = minf(low, corner.z)
		high = maxf(high, corner.z)
	for y in range(maxi(ceili((low + inwards) / CELL - 0.5), _around.position.y),
			mini(floori((high - inwards) / CELL - 0.5) + 1, _around.end.y)):
		var line := (y + 0.5) * CELL
		var crossed := PackedFloat32Array()
		var from := edge[edge.size() - 1]
		for to in edge:
			if (from.z > line) != (to.z > line):
				crossed.append(from.x + (to.x - from.x) * (line - from.z) / (to.z - from.z))
			from = to
		crossed.sort()
		for pair in range(0, crossed.size() - 1, 2):
			for x in range(maxi(ceili((crossed[pair] + inwards) / CELL - 0.5), _around.position.x),
					mini(floori((crossed[pair + 1] - inwards) / CELL - 0.5) + 1, _around.end.x)):
				into[Vector2i(x, y)] = true


## The two ends of an upright flat thing, seen from above.
static func _ends(edge: PackedVector3Array) -> Array:
	var ends := [Vector2(edge[0].x, edge[0].z), Vector2(edge[0].x, edge[0].z)]
	for one in edge:
		for other in edge:
			if Vector2(one.x, one.z).distance_to(Vector2(other.x, other.z)) > (ends[0] as Vector2).distance_to(ends[1]):
				ends = [Vector2(one.x, one.z), Vector2(other.x, other.z)]
	return ends


## The walls the phone knows: [one end, the other, the way into the room],
## all seen from above.
static func walls(link: TableLink, height: float) -> Array:
	var out := []
	for edge in link.upright_flats:
		var low := INF
		var high := -INF
		for corner in edge:
			low = minf(low, corner.y)
			high = maxf(high, corner.y)
		var ends := _ends(edge)
		var from := ends[0] as Vector2
		var to := ends[1] as Vector2
		if from.distance_to(to) < WALL_WIDE or high < height + WALL_HIGH or low > height + 1.2:
			continue
		var way := (to - from).orthogonal().normalized()
		if way.dot(Vector2(link.pose.origin.x, link.pose.origin.z) - from) < 0.0:
			way = -way
		out.append([from, to, way])
	return out


## Real things to sit on, seen from somewhere on the floor: [where (the
## height too), the way they would face], nearest first. Whoever sits there
## sits on the edge, towards that place.
static func seats(link: TableLink, height: float, from: Vector2, within: float) -> Array:
	var out := []
	for edge in link.level_flats:
		var flat := outline(edge)
		var over: float = flat["height"] - height
		if over < SEAT_FROM or over > SEAT_TO or flat["size"] < SEAT_SIZE or flat["size"] > FURNITURE:
			continue
		var outline := flat["edge"] as PackedVector2Array
		if Geometry2D.is_point_in_polygon(from, outline):
			continue
		var nearest := Vector2.INF
		for index in outline.size():
			var at := Geometry2D.get_closest_point_to_segment(from, outline[index], outline[(index + 1) % outline.size()])
			if at.distance_to(from) < nearest.distance_to(from):
				nearest = at
		if nearest.distance_to(from) > within:
			continue
		var way := (from - nearest).normalized()
		var at := nearest - way * 0.17
		if not Geometry2D.is_point_in_polygon(at, outline):
			continue
		out.append([Vector3(at.x, flat["height"], at.y), way])
	out.sort_custom(func(one: Array, other: Array) -> bool:
		return Vector2(one[0].x, one[0].z).distance_to(from) < Vector2(other[0].x, other[0].z).distance_to(from))
	return out


## Marks the squares an upright flat thing stands on: a wall, a wardrobe.
func _stand(edge: PackedVector3Array) -> void:
	var low := INF
	var high := -INF
	for corner in edge:
		low = minf(low, corner.y)
		high = maxf(high, corner.y)
	if high < floor_at + 0.3 or low > floor_at + TO:
		return
	var ends := _ends(edge)
	var steps := ceili((ends[0] as Vector2).distance_to(ends[1]) / (CELL * 0.5))
	for step in steps + 1:
		_new_things[cell((ends[0] as Vector2).lerp(ends[1], float(step) / maxf(steps, 1.0)))] = true

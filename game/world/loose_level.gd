class_name LooseLevel
extends RefCounted
## What a phone can tell about a desk, a bed or a floor before it has
## measured one (1.38.1). A flat thing has to be looked at for five to
## fifteen seconds until the phone calls it one, and its own first guess was
## a hand's breadth out on a real iPhone: the ward hung in the air between a
## bed and the floor and slid about with every step. But the phone follows
## hundreds of loose points from the first second on, and where many of them
## lie equally high there is something flat.
##
## Lengths here are real metres, however much bigger the room is taken to be.

## Points this much apart in height are on the same thing, and it takes so
## many of them, over so many squares ten centimetres wide.
const TALL := 0.02
const POINTS := 12
const SQUARES := 5
const SQUARE := 0.1
## How far under the phone and how far off a level is looked for.
const LEAST := 0.08
const MOST := 1.95
const NEAR := 2.5
## This many of its points have to lie round the spot that is looked at.
const ROUND := 0.45
const THERE := 8
## A chair has points at every height, a table nearly all at one: so many
## times more on the level than between these two over and under it. And they
## lie about on it, not along one edge: this wide the narrow way.
const PLAIN := 1.5
const BESIDE := [0.05, 0.16]
const WIDE := 0.07
## A level is worth something once it was found so many times in a row.
const TIMES := 3
const KEEPS := 0.03
const REMEMBERS := 1600
## A measured thing that hasn't grown for this many looks is that big.
const SETTLED := 4

var _points := {}
var _looks := -1
## height -> times in a row
var _levels := {}
var _sizes := {}


## Whatever is new since the last time.
func learn(link: TableLink) -> void:
	if link.looks == _looks:
		return
	if link.looks < _looks:
		_points.clear()
		_levels.clear()
		_sizes.clear()
	_looks = link.looks
	for index in mini(link.points.size(), link.point_numbers.size()):
		var number := link.point_numbers[index]
		_points.erase(number)
		_points[number] = link.points[index] / link.bigger
	while _points.size() > REMEMBERS:
		_points.erase(_points.keys()[0])
	_find_levels(link.pose.origin / link.bigger)
	_note_sizes(link)


## Every loose point known so far, in the link's own metres.
func points(link: TableLink) -> PackedVector3Array:
	var out := PackedVector3Array()
	for at: Vector3 in _points.values():
		out.append(at * link.bigger)
	return out


func _find_levels(eye: Vector3) -> void:
	var near: Array[Vector3] = []
	var bins := {}
	for at: Vector3 in _points.values():
		var down := eye.y - at.y
		if down < LEAST or down > MOST or Vector2(at.x - eye.x, at.z - eye.z).length() > NEAR:
			continue
		near.append(at)
		var bin := floori(at.y / TALL)
		bins[bin] = int(bins.get(bin, 0)) + 1
	var now := {}
	for bin: int in bins:
		var here := _count(bins, bin)
		if here < POINTS or here < maxi(maxi(_count(bins, bin - 1), _count(bins, bin + 1)), maxi(_count(bins, bin - 2), _count(bins, bin + 2))):
			continue
		var heights: Array[float] = []
		var squares := {}
		for at in near:
			if absf(at.y - (bin + 0.5) * TALL) <= TALL * 1.5:
				heights.append(at.y)
				squares[Vector2i(floori(at.x / SQUARE), floori(at.z / SQUARE))] = true
		if squares.size() < SQUARES:
			continue
		heights.sort()
		var height := heights[heights.size() / 2]
		var times := 1
		for was: float in _levels:
			if absf(was - height) < KEEPS:
				times = maxi(times, int(_levels[was]) + 1)
		now[height] = times
	_levels = now


static func _count(bins: Dictionary, at: int) -> int:
	return int(bins.get(at - 1, 0)) + int(bins.get(at, 0)) + int(bins.get(at + 1, 0))


## The level that is looked at: {"height", "edge" (nobody knows), "at"}, or
## nothing.
func under(link: TableLink, most: float) -> Dictionary:
	var eye := link.pose.origin / link.bigger
	var ahead := -link.pose.basis.z
	var best := {}
	var most_there := THERE - 1
	for height: float in _levels:
		var down := eye.y - height
		if int(_levels[height]) < TIMES or down < LEAST or down > most or ahead.y > -0.05:
			continue
		var at := eye + ahead * (down / -ahead.y)
		var there := on_it(at, height)
		if there > most_there:
			most_there = there
			best = {"height": height * link.bigger, "edge": PackedVector2Array(), "at": at * link.bigger}
	return best


## How high the thing is that stands under a place, or null: for what was
## put down before it was measured (the link's own metres).
func height_near(link: TableLink, at: Vector3, within: float) -> Variant:
	var best: Variant = null
	for height: float in _levels:
		if int(_levels[height]) >= TIMES and absf(height * link.bigger - at.y) < within * link.bigger \
				and on_it(at / link.bigger, height) >= THERE \
				and (best == null or absf(height * link.bigger - at.y) < absf(float(best) - at.y)):
			best = height * link.bigger
	return best


## How many points lie flat round a place, or 0 for something that isn't.
func on_it(at: Vector3, height: float) -> int:
	var on := PackedVector2Array()
	var beside := 0
	var middle := Vector2.ZERO
	for point: Vector3 in _points.values():
		var flat := Vector2(point.x - at.x, point.z - at.z)
		if flat.length_squared() > ROUND * ROUND:
			continue
		var off := absf(point.y - height)
		if off < TALL * 1.5:
			on.append(flat)
			middle += flat
		elif off > BESIDE[0] and off < BESIDE[1]:
			beside += 1
	if on.size() < THERE or on.size() < beside * PLAIN:
		return 0
	middle /= on.size()
	var xx := 0.0
	var yy := 0.0
	var xy := 0.0
	for flat in on:
		var off := flat - middle
		xx += off.x * off.x / on.size()
		yy += off.y * off.y / on.size()
		xy += off.x * off.y / on.size()
	var narrow := (xx + yy) / 2.0 - sqrt(pow((xx - yy) / 2.0, 2.0) + xy * xy)
	return on.size() if narrow > WIDE * WIDE else 0


## How large what the phone has measured is, and for how long it has been.
func _note_sizes(link: TableLink) -> void:
	var now := {}
	for flat in link.level_flats:
		if flat.is_empty():
			continue
		var one := RoomMap.outline(flat)
		var key := roundi(float(one["height"]) / link.bigger / 0.05)
		var size := float(one["size"]) / (link.bigger * link.bigger)
		var was := (_sizes.get(key, [0.0, 0])) as Array
		now[key] = [size, int(was[1]) + 1 if size < float(was[0]) * 1.1 else 0]
	_sizes = now


## True once the edge of a measured thing is its real edge, and not only how
## far the phone has got with it.
func settled(link: TableLink, height: float) -> bool:
	return int((_sizes.get(roundi(height / link.bigger / 0.05), [0.0, 0]) as Array)[1]) >= SETTLED

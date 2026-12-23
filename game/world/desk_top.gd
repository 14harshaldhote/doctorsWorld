class_name DeskTop
extends RefCounted
## Finds the desk, table, tray or bed a player who sits is leaning over, and
## a clear bit of it for a small operating theatre or bed to stand on
## (1.38.1). Everything comes from TableLink: the flat things the phone has
## measured and the loose points it follows on whatever stands on them.
##
## Lengths in the names here are real metres; places are the link's own,
## which may be "bigger" (TableLink.bigger).

## A surface this far under the phone can have a small bed on it: a desk, a
## bed they are lying in, or the floor by a low sofa.
const LEAST := 0.08
const MOST := 1.15
## The same for somebody on their feet, who may have only a bit of floor.
const MOST_STANDING := 1.95
## No smaller than this (square metres), and no further along than this.
const SMALLEST := 0.03
const REACH := 0.75
## Nearer than this across the desk it would be under the phone's chin.
const NEAREST := 0.12
## People hold a phone over a table looking down this much, from the least to
## the most: whatever stands there has its middle in between (radians).
const LOOKED_DOWN_AT := [0.52, 0.80]
## Points this far over the desk are something that stands on it.
const OVER := 0.018
const UNDER := 0.4
## What the model takes up, as it is looked for: this far round its middle.
const ROUND := 0.2
## Places tried round the one that was pointed at: this far off each time.
const STEPS := [0.0, 0.07, 0.14, 0.21]
## A point in the way is as bad as being this far off (metres), and only so
## many of them count.
const WORTH := 0.012
const COUNT := 25
## Points this far under it are on something else: there is no desk there.
const LOWER := 0.06
## A measured desk further than this from where they look is another one.
const ASIDE := 0.35
## How far round its middle a model is given room, at the least and at the
## most (metres), and how many points make something of theirs.
const TIGHTEST := 0.11
const GUESSED := 0.3
const WIDEST := 0.62
const SOMETHING := 3


## The desk the phone looks at: {"height", "edge" (from above), "at"}, or
## nothing. at: the place on it nearest to where the phone points.
static func under(link: TableLink, most: float = MOST) -> Dictionary:
	var eye := link.pose.origin
	var ahead := -link.pose.basis.z
	link.loose.learn(link)
	# A guess of the phone's is worth less than the points it goes by.
	var spot: Variant = link.spot if link.measured or link.looks == 0 else null
	if spot != null and link.there and _fits(link, eye.y - (spot as Vector3).y, most):
		var edge := PackedVector2Array()
		for flat in link.level_flats:
			var one := RoomMap.outline(flat)
			if absf(float(one["height"]) - (spot as Vector3).y) < 0.03 * link.bigger and RoomMap.holds(one, spot):
				edge = one["edge"]
		return {"height": (spot as Vector3).y, "edge": edge, "at": within_reach(link, spot)}
	var best := {}
	var least := INF
	for flat in link.level_flats:
		var one := RoomMap.outline(flat)
		var down := eye.y - float(one["height"])
		if float(one["size"]) < SMALLEST * link.bigger * link.bigger or not _fits(link, down, most):
			continue
		# Where the line of sight meets it, or the nearest it comes to that.
		var far := clampf(down / maxf(-ahead.y, 0.05), 0.0, REACH * 2.0 * link.bigger)
		var at := within_reach(link, Vector3(eye.x + ahead.x * far, one["height"], eye.z + ahead.z * far))
		var on := _onto(one["edge"], Vector2(at.x, at.z))
		var off := on.distance_to(Vector2(at.x, at.z)) / link.bigger + down / link.bigger * 0.2
		if off < least:
			least = off
			best = {"height": one["height"], "edge": one["edge"], "at": Vector3(on.x, one["height"], on.y)}
	# Something measured that isn't where they look says nothing about what is.
	if best.is_empty() or least > ASIDE:
		var guess := link.loose.under(link, most) if link.there else {}
		if not guess.is_empty():
			guess["at"] = within_reach(link, guess["at"])
			return guess
	return best


static func _fits(link: TableLink, down: float, most: float) -> bool:
	return down > LEAST * link.bigger and down < most * link.bigger


## How far round a place the surface is free: to its edge, and to whatever
## stands on it (real metres). What nobody has measured counts as free, up to
## what a desk usually has.
static func free_round(link: TableLink, desk: Dictionary, at: Vector3) -> float:
	var middle := Vector2(at.x, at.z)
	var edge := desk["edge"] as PackedVector2Array
	var free := GUESSED
	if edge.size() >= 3:
		free = middle.distance_to(_rim(edge, middle)) / link.bigger if Geometry2D.is_point_in_polygon(middle, edge) else 0.0
		if link.looks > 0 and not link.loose.settled(link, at.y):
			free = maxf(free, GUESSED)
	var near: Array[float] = []
	for point in link.loose.points(link) if link.looks > 0 else link.points:
		var over := (point.y - at.y) / link.bigger
		if over > OVER and over < UNDER or over < -LOWER and over > -MOST:
			near.append(Vector2(point.x, point.z).distance_to(middle) / link.bigger)
	if near.size() >= SOMETHING:
		near.sort()
		free = minf(free, near[SOMETHING - 1])
	return clampf(free, TIGHTEST, WIDEST)


static func _rim(edge: PackedVector2Array, at: Vector2) -> Vector2:
	var best := edge[0]
	for index in edge.size():
		var near := Geometry2D.get_closest_point_to_segment(at, edge[index], edge[(index + 1) % edge.size()])
		if near.distance_to(at) < best.distance_to(at):
			best = near
	return best


## The same place, brought near enough to lean in over, and between these two
## if they are given (the link's own metres).
static func within_reach(link: TableLink, at: Vector3, least: float = 0.0, most: float = INF) -> Vector3:
	var eye := link.pose.origin
	var way := Vector2(at.x - eye.x, at.z - eye.z)
	var far := way.length()
	if far < 0.001:
		way = RoomGuard.facing(link.pose)
		far = way.length()
	way = way / maxf(far, 0.001) * clampf(clampf(far, least, most), NEAREST * link.bigger, REACH * link.bigger)
	return Vector3(eye.x + way.x, at.y, eye.z + way.y)


static func _onto(edge: PackedVector2Array, at: Vector2) -> Vector2:
	if edge.size() < 3 or Geometry2D.is_point_in_polygon(at, edge):
		return at
	var best := at
	var least := INF
	for index in edge.size():
		var near := Geometry2D.get_closest_point_to_segment(at, edge[index], edge[(index + 1) % edge.size()])
		if near.distance_to(at) < least:
			least = near.distance_to(at)
			best = near
	return best


## The same place, but this far in from every edge, or in the middle of what
## is narrower than that. Somebody who looks at the far edge of their desk
## means the desk.
static func _in_from(edge: PackedVector2Array, at: Vector2, room: float) -> Vector2:
	for step in 8:
		var rim := _rim(edge, at)
		var inside := Geometry2D.is_point_in_polygon(at, edge)
		var far := rim.distance_to(at)
		if inside and far >= room:
			break
		var way := (at - rim if inside else rim - at).normalized() if far > 0.0001 else (_centre(edge) - rim).normalized()
		# Less every time, so that it settles between two edges close by.
		at = rim + way * room if step < 2 else at + way * (room - far) * 0.5
	return at


static func _centre(edge: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for corner in edge:
		sum += corner
	return sum / edge.size()


## The clearest place on the desk near "at", between the laptop and the
## bottles, and not hanging over its edge. middle: how high the middle of
## what goes there is (the link's own metres). It stands that much nearer,
## so that its middle is where they look, and not its feet.
static func clear_spot(link: TableLink, desk: Dictionary, middle_high: float) -> Vector3:
	var at := desk["at"] as Vector3
	var eye := link.pose.origin
	# "at" is within reach already; they may be looking further along.
	var way := (link.spot as Vector3 if link.spot != null and absf((link.spot as Vector3).y - at.y) < 0.001 else at) - eye
	if way.y < -0.01:
		at = eye + way * clampf((way.y + middle_high) / way.y, 0.4, 1.0)
		var down := maxf(0.0, -way.y - middle_high)
		at = within_reach(link, at, down / tan(LOOKED_DOWN_AT[1]), down / tan(LOOKED_DOWN_AT[0]))
		at.y = float(desk["height"])
	var height := float(desk["height"])
	var edge := desk["edge"] as PackedVector2Array
	var things := PackedVector2Array()
	var round_it := ROUND * link.bigger
	if edge.size() >= 3:
		var off_the_edge := _in_from(edge, Vector2(at.x, at.z), round_it)
		at = Vector3(off_the_edge.x, at.y, off_the_edge.y)
	for point in link.loose.points(link) if link.looks > 0 else link.points:
		var over := (point.y - height) / link.bigger
		if (over > OVER and over < UNDER or over < -LOWER and over > -MOST) and Vector2(point.x - at.x, point.z - at.z).length() < round_it * 3.0:
			things.append(Vector2(point.x, point.z))
	var middle := Vector2(at.x, at.z)
	var best := middle
	var least := INF
	for far: float in STEPS:
		for step in 1 if far == 0.0 else 8:
			var here := middle + Vector2.RIGHT.rotated(step * TAU / 8.0) * far * link.bigger
			var cost := far * 0.5
			var count := 0
			for thing in things:
				count += 1 if here.distance_to(thing) < round_it else 0
			cost += mini(count, COUNT) * WORTH
			if edge.size() >= 3:
				for side in 4:
					var corner := here + Vector2.RIGHT.rotated(side * PI / 2.0) * round_it * 0.8
					cost += 0.03 if not Geometry2D.is_point_in_polygon(corner, edge) else 0.0
			if cost < least - 0.001:
				least = cost
				best = here
	return Vector3(best.x, height, best.y)

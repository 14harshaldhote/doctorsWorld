class_name FloorFit
extends RefCounted
## Finds a clear bit of the player's own floor for a bed (1.36.0), near
## where they point the phone: it shifts and turns the bed until nothing of
## the room stands in it and the phone has really seen the floor under it.
##
## "needs" are the bits of floor that have to be clear, "wishes" the ways to
## arrange the rest (a trolley to the right, or behind), of which the best is
## taken. All are places of the bed's own, seen from above: its middle is
## the origin and whoever holds the phone stands at +y.

const SHIFTS := [0.0, 0.25, 0.5, 0.8]
const TURNS := [0.0, 0.26, -0.26, 0.52, -0.52, 0.79, -0.79, 1.05, -1.05]
## The floor is looked at in squares this wide while trying places out.
const COARSE := 0.2
## Places tried with every picture.
const AT_ONCE := 5
## A bed whose head belongs against a wall stands this far from it, and gives
## up this much of being where the phone points for the sake of it.
const TO_WALL := 0.15
const WALL_WORTH := 0.8
const WALL_WITHIN := 1.5
const ALONG := [0.0, 0.3, -0.3, 0.7, -0.7]
## Good enough: this much of it seen as floor, and no more than this taken.
const SEEN_ENOUGH := 0.98
const TAKEN_AT_MOST := 0.012

## How many times smaller than life the bed is (InsideView.life).
var smaller := 1.0
var needs: Array[Rect2] = []
var wishes: Array = []
## Where the bed's head is (its x), for one that belongs against a wall, and
## the walls the phone knows (RoomMap.walls).
var head := NAN
var walls: Array = []
## The best place so far: where (x, z), which way its front faces, and how
## good it is. "ready" once a round of trying has finished.
var ready := false
var at := Vector2.ZERO
var facing := 0.0
var seen := 0.0
var taken := 0.0
var wish := 0
## True when the bed there has its head to a wall.
var by_wall := false

var _aim := Vector2.INF
var _aim_facing := 0.0
var _tries: Array = []
# Places against a wall: [where, facing, cost].
var _against: Array = []
var _next := 0
var _best := {}


func _init(for_needs: Array[Rect2], for_wishes: Array = []) -> void:
	needs = for_needs
	wishes = for_wishes


## The bed's own floor plan laid on the room (x, z).
static func plan(where: Vector2, turned: float, times_smaller: float = 1.0) -> Transform2D:
	return Transform2D(-turned, Vector2.ONE / times_smaller, 0.0, where)


func good() -> bool:
	return ready and seen >= SEEN_ENOUGH and taken <= TAKEN_AT_MOST


## True when it isn't the phone's eyes but the room that is the trouble.
func crowded() -> bool:
	return ready and taken > TAKEN_AT_MOST


func forget() -> void:
	ready = false
	_aim = Vector2.INF
	_tries.clear()
	_against.clear()
	walls = []
	by_wall = false


## Tries a few more places round where the phone points now.
func think(room: RoomMap, pointed: Vector2, towards: float) -> void:
	if _tries.is_empty() or pointed.distance_to(_aim) > 0.3 or absf(angle_difference(towards, _aim_facing)) > 0.35:
		_begin(pointed, towards)
	for one in AT_ONCE:
		if not _against.is_empty():
			var place := _against.pop_back() as Array
			var stood := _judge(room, place[0], place[1], place[2])
			if _best.is_empty() or stood["cost"] < _best["cost"]:
				_best = stood
				_best["by_wall"] = true
			continue
		var try := _tries[_next] as Array
		if not _best.is_empty() and float(_best["cost"]) <= float(try[2]):
			# Nothing further off can be better.
			_publish()
			_begin(pointed, towards)
			return
		var tried := _judge(room, _aim + (try[0] as Vector2).rotated(-_aim_facing), _aim_facing + float(try[1]), float(try[2]))
		if _best.is_empty() or tried["cost"] < _best["cost"]:
			_best = tried
		_next += 1
		if _next >= _tries.size():
			_publish()
			_begin(pointed, towards)
			return


func _publish() -> void:
	ready = true
	at = _best["at"]
	facing = _best["facing"]
	seen = _best["seen"]
	taken = _best["taken"]
	wish = _best["wish"]
	by_wall = _best.get("by_wall", false)


func _begin(pointed: Vector2, towards: float) -> void:
	_aim = pointed
	_aim_facing = towards
	_next = 0
	_best = {}
	_stand_against()
	if not _tries.is_empty():
		return
	for far: float in SHIFTS:
		for step in 1 if far == 0.0 else 8:
			for turned: float in TURNS:
				_tries.append([Vector2.RIGHT.rotated(step * TAU / 8.0) * far, turned, far * 0.5 + absf(turned) * 0.22])
	_tries.sort_custom(func(one: Array, other: Array) -> bool: return float(one[2]) < float(other[2]))


## Every way to have the bed's head to a wall near where the phone points.
func _stand_against() -> void:
	_against.clear()
	if is_nan(head):
		return
	for wall: Array in walls:
		var from := wall[0] as Vector2
		var along := (wall[1] as Vector2) - from
		var long := along.length()
		var way := wall[2] as Vector2
		var out := way * (TO_WALL - head / smaller)
		along /= long
		var nearest := (_aim - from).dot(along)
		for step: float in ALONG:
			var place := from + along * clampf(nearest + step, 0.2, maxf(0.2, long - 0.2)) + out
			var far := place.distance_to(_aim)
			if far <= WALL_WITHIN:
				_against.append([place, atan2(-way.y, way.x), far * 0.5 - WALL_WORTH])


func _judge(room: RoomMap, where: Vector2, turned: float, moved: float) -> Dictionary:
	var lay := plan(where, turned, smaller)
	var most := Vector2.ZERO
	var size := 0.0
	for rect in needs:
		most += room.share(lay, rect, COARSE) * rect.get_area()
		size += rect.get_area()
	most /= maxf(size, 0.01)
	var cost_so_far := most.y * 25.0 + (1.0 - most.x) * 6.0 + moved
	var rest := 0.0
	var chosen := 0
	if not _best.is_empty() and cost_so_far >= float(_best["cost"]):
		return {"cost": INF}
	for index in wishes.size():
		var cost := index * 0.02
		for rect: Rect2 in wishes[index]:
			var got := room.share(lay, rect, COARSE)
			cost += got.y * 3.0 + (1.0 - got.x) * 0.5
		if index == 0 or cost < rest:
			rest = cost
			chosen = index
	return {"at": where, "facing": wrapf(turned, -PI, PI), "seen": most.x, "taken": most.y, "wish": chosen, "rest": rest,
		"cost": cost_so_far + rest}

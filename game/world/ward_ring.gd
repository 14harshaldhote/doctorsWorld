class_name WardRing
extends Node
## Ward 4 the way it stands on the player's own table (1.38.1). The ward is
## twenty metres of beds in a row: in one picture everybody in it is the
## size of a match. So on a table the beds that somebody lies in gather
## round the nurses' station, open towards whoever holds the phone, and
## everybody is more than twice as large.
##
## Nothing in the ward knows. The day, the walking and the talks go on in
## the usual row, and only what is drawn moves over: gather() just before a
## picture, scatter() right after it. Each place (a bed, the desk) has its
## spot in the ring, and whoever stands near it stands the same way there.
## Somebody on the way from one to another goes from spot to spot.

## The middles of two beds next to each other, and how far round the ring
## that may take them.
const APART := 1.9
const STEP_MOST := deg_to_rad(38.0)
const ALL_ROUND := deg_to_rad(172.0)
## The smallest ring that leaves room to walk round the desk, and how much
## flatter it is than round: pictures are wide.
const LEAST := 3.3
const FLATTER := 0.8
## The middle of the ring, from the desk.
const MIDDLE := Vector3(0, 0, 0.35)
## A place takes this much room round its middle, for the picture.
const BED_REACH := 1.25
const FRONT := 1.55
## How sharply whoever stands somewhere belongs to the nearest place.
const LOYAL := 4
const GLIDE := 3.0
## Where somebody can stand in the ward, and how far apart it is looked at
## first to find what a tap means.
const FLOOR := Rect2(-9.0, -3.9, 18.4, 7.9)
const LOOK_WIDE := 0.6
## Higher or lower than this over the floor is another room.
const STOREY := 5.0

## How much of the ring there is: 0 the usual row, 1 the ring.
var share := 0.0
## The ground the ring takes, in the ward's own metres.
var bounds := Rect2()
var _middle := Vector3.ZERO
## key -> [where it is in the ward, where it stands in the ring]
var _places := {}
var _moved := {}
## Whose children are moved, and the height of the floor they stand on.
var _roots: Array[Node3D] = []
var _floor := 0.0
## What isn't part of the ward's floor, and stays where it is.
var _leave: Array = []


func _init(root: Node3D = null, leave: Array = []) -> void:
	name = "Ring"
	if root != null:
		_roots.append(root)
	_leave = leave
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	get_tree().process_frame.connect(scatter)
	get_tree().physics_frame.connect(scatter)


func _process(_delta: float) -> void:
	gather()


## Says which places are to be seen, in the order they stand in, left to
## right: [key, its Transform3D in the ward]. fixed: the same for what
## stays put or has a spot of its own: [key, there, its spot].
func arrange(row: Array, fixed: Array, desk: Vector3, delta: float) -> void:
	_middle = desk + MIDDLE
	var step := minf(STEP_MOST, ALL_ROUND / maxf(row.size() - 1, 1.0))
	var far := maxf(LEAST, APART / (2.0 * sin(step / 2.0)))
	var goals := {}
	for index in row.size():
		var angle := (index - (row.size() - 1) / 2.0) * step
		var spot := Vector3(sin(angle) * far, 0, -cos(angle) * far * FLATTER)
		# Heads outwards, feet to the desk.
		var turn := Basis(Vector3.UP, -atan2(sin(angle), cos(angle) / FLATTER))
		goals[row[index][0]] = [row[index][1], Transform3D(turn, _middle + spot)]
	for entry: Array in fixed:
		goals[entry[0]] = [entry[1], entry[2]]
	var weight := 1.0 if _places.is_empty() else UiKit.motion_weight(1.0 - exp(-delta * GLIDE))
	var now := {}
	for key: String in goals:
		var goal := goals[key][1] as Transform3D
		var was := (_places[key][1] if _places.has(key) else goal) as Transform3D
		now[key] = [goals[key][0], was.interpolate_with(goal, weight)]
	_places = now
	bounds = Rect2(Vector2(_middle.x, _middle.z), Vector2.ZERO).grow(0.1)
	bounds = bounds.expand(Vector2(_middle.x - 1.9, _middle.z + FRONT)).expand(Vector2(_middle.x + 1.9, _middle.z))
	for key: String in _places:
		var at := (_places[key][1] as Transform3D).origin
		bounds = bounds.merge(Rect2(Vector2(at.x, at.z), Vector2.ZERO).grow(BED_REACH if not key == "desk" else 0.5))


## In another room: whose children stand in it, and how high its floor is.
func move_to(roots: Array[Node3D], floor_y: float) -> void:
	clear()
	bounds = Rect2()
	_roots = roots
	_floor = floor_y


## Forgets everything: the next ring is there at once.
func clear() -> void:
	scatter()
	_places.clear()
	share = 0.0


## Where something that stands here in the ward is seen, and turned how far.
func seen(at: Vector3) -> Vector3:
	return at.lerp((_shift(at)[0] as Vector3), share) if share > 0.0 else at


## The other way round: the place on the ward's floor that is seen nearest to
## a spot in the picture. The best few of a wide grid are looked at closely.
func meant(at: Vector3) -> Vector3:
	if share <= 0.0:
		return at
	var wide: Array[Array] = []
	for x in int(FLOOR.size.x / LOOK_WIDE) + 1:
		for z in int(FLOOR.size.y / LOOK_WIDE) + 1:
			var here := Vector3(FLOOR.position.x + x * LOOK_WIDE, at.y, FLOOR.position.y + z * LOOK_WIDE)
			wide.append([seen(here).distance_squared_to(at), here])
	wide.sort_custom(func(one: Array, other: Array) -> bool: return one[0] < other[0])
	var best := wide[0] as Array
	for start: Array in wide.slice(0, 4):
		var found := start
		for step: float in [LOOK_WIDE / 3.0, LOOK_WIDE / 9.0, LOOK_WIDE / 27.0]:
			var middle := found[1] as Vector3
			for x in range(-2, 3):
				for z in range(-2, 3):
					var here := middle + Vector3(x, 0.0, z) * step
					var off := seen(here).distance_squared_to(at)
					if off < found[0]:
						found = [off, here]
		if found[0] < best[0]:
			best = found
	return best[1]


## [where to, turned by], from the row to the ring.
func _shift(at: Vector3) -> Array:
	var sum := 0.0
	var there := Vector3.ZERO
	var way := Vector2.ZERO
	for key: String in _places:
		var place := _places[key] as Array
		var old := place[0] as Transform3D
		var new := place[1] as Transform3D
		var near := Vector2(at.x - old.origin.x, at.z - old.origin.z).length_squared()
		var weight := 1.0 / (pow(near, LOYAL) + 0.0001)
		var turn := new.basis * old.basis.inverse()
		there += (new.origin + turn * (at - old.origin)) * weight
		way += Vector2(turn.z.z, turn.z.x) * weight
		sum += weight
	if sum <= 0.0:
		return [at, 0.0]
	return [there / sum, way.angle()]


## Moves what is drawn over into the ring, for this picture.
func gather() -> void:
	scatter()
	if share <= 0.0 or _places.is_empty():
		return
	for root in _roots:
		_gather(root)


func _gather(root: Node3D) -> void:
	var level := _floor - root.global_position.y
	for child in root.get_children():
		var node := child as Node3D
		if node == null or not node.visible or node is VisualInstance3D and not node is OmniLight3D or node is Camera3D \
				or node in _leave or absf(node.position.y - level) > STOREY:
			continue
		var was := node.transform
		var shift := _shift(was.origin)
		var there := Transform3D(Basis(Vector3.UP, float(shift[1]) * share) * was.basis, was.origin.lerp(shift[0], share))
		if not node is CollisionObject3D:
			_moved[node] = was
			node.transform = there
			continue
		# What can be knocked over stays where it is, and only what is drawn
		# of it moves: the physics never hears of any ring.
		for part in node.get_children():
			if part is Node3D and not part is CollisionShape3D:
				_moved[part] = (part as Node3D).transform
				(part as Node3D).transform = was.affine_inverse() * there * (part as Node3D).transform


## And back, before anybody in the ward looks.
func scatter() -> void:
	for node: Node3D in _moved:
		if is_instance_valid(node):
			node.transform = _moved[node]
	_moved.clear()

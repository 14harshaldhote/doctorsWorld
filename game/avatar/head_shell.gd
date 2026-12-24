class_name HeadShell
extends RefCounted
## Hair, beards and headscarves: a layer that follows the head it sits on.
##
## They used to be half spheres and boxes put near a head, which passed from
## across the room and fell apart from close by. Now each cut is a grid
## wrapped round the head: columns go round it (0 degrees is the nose, 90 the
## character's left ear, 180 the nape), rows run down from the crown, and the
## cut says where its edge is and how thick it is on the way there.
##
## Every cut is made once for each shape of face and shared by everybody who
## has it (_made), so a full waiting room costs no more than one of each.

## Where the columns stand for hair: closer together where the edge turns, at
## the temples and round the ears.
const ROUND: Array[float] = [-180.0, -148.0, -115.0, -90.0, -68.0, -44.0, -20.0, 0.0, 20.0, 44.0, 68.0, 90.0, 115.0, 148.0]
## The same for a beard, from ear to ear.
const JAW: Array[float] = [-98.0, -76.0, -54.0, -32.0, -14.0, 0.0, 14.0, 32.0, 54.0, 76.0, 98.0]
## A hairline: how far down from the crown hair goes, in degrees, by how far
## round the head (either side the same).
const SHORT_LINE := [[0, 47], [20, 48], [44, 55], [68, 90], [90, 80], [115, 103], [148, 121], [180, 124]]
const PULLED_LINE := [[0, 42], [20, 43], [44, 51], [68, 74], [90, 79], [115, 100], [148, 117], [180, 119]]
const LONG_LINE := [[0, 44], [20, 47], [44, 58], [68, 90]]
const SCARF_LINE := [[0, 46], [20, 50], [44, 68], [68, 90]]
const FRINGE_LINE := [[0, 60], [20, 60], [44, 62], [68, 90]]
const CAP_LINE := [[0, 48], [20, 50], [44, 58], [68, 72], [90, 81], [115, 98], [148, 113], [180, 116]]
const TURBAN_LINE := [[0, 46], [20, 55], [44, 66], [68, 77], [90, 83], [115, 92], [148, 101], [180, 104]]
const BEARD_TOP := [[0, 129], [14, 124], [32, 112], [54, 106], [76, 92], [98, 86]]
const BEARD_END := [[0, 160], [14, 160], [32, 157], [54, 145], [76, 123], [98, 103]]
const RADIUS := 0.17

static var _made := {}


## The hair of a style on a head of this shape (AvatarRig.FACE_SCALES), or
## null for a style that has none of this kind.
static func hair(style: String, face: int, shape: Vector3) -> Mesh:
	var key := "%s|%d" % [style, face]
	if _made.has(key):
		return _made[key]
	var outer: Callable
	match style:
		"Short":
			outer = func(turn: float, part: float) -> Vector3:
				var front := maxf(0.0, cos(deg_to_rad(turn)))
				var end := line(SHORT_LINE, turn) + (_tuft(turn) * 4.0 if absf(turn) < 50.0 else 0.0)
				return on(shape, turn, end * part, 0.019 + 0.013 * front * part + 0.004 * _tuft(turn) * part)
		"Buzz cut":
			outer = func(turn: float, part: float) -> Vector3:
				return on(shape, turn, line(SHORT_LINE, turn) * part, 0.0135)
		"Side part":
			# Parted over one eye: up and across on the long side, flat on the other.
			outer = func(turn: float, part: float) -> Vector3:
				var swept := smoothstep(44.0, 14.0, turn) * smoothstep(-115.0, -30.0, turn)
				var parting := 1.0 - 0.75 * exp(-pow((turn - 40.0) / 15.0, 2.0)) * smoothstep(0.1, 0.5, part)
				var end := line(SHORT_LINE, turn) + 9.0 * exp(-pow((turn + 40.0) / 22.0, 2.0)) - 4.0 * exp(-pow((turn - 30.0) / 16.0, 2.0))
				return on(shape, turn, end * part, (0.018 + 0.034 * swept * sin(PI * clampf(part, 0.0, 0.86))) * parting)
		"Curly":
			outer = func(turn: float, part: float) -> Vector3:
				var row := roundi(part * 4.0)
				var curl := 1.0 if (ROUND.find(turn) + row) % 2 == 0 else -1.0
				var end := line(SHORT_LINE, turn) + _tuft(turn) * 4.0
				return on(shape, turn, end * part, lerpf(0.045, 0.026, part) + 0.012 * curl)
		"Afro":
			outer = func(turn: float, part: float) -> Vector3:
				var row := roundi(part * 4.0)
				var curl := 1.0 if (ROUND.find(turn) + row) % 2 == 0 else -1.0
				var end := maxf(line(SHORT_LINE, turn), 50.0) + (12.0 if absf(turn) > 85.0 else 0.0)
				var full := lerpf(0.05, 0.072, smoothstep(30.0, 90.0, absf(turn)))
				return on(shape, turn, end * part, (full if part < 0.99 else full * 0.7) + 0.006 * curl)
		"Ponytail", "Bun", "Braid":
			# Combed back flat, a little proud where the comb went.
			outer = func(turn: float, part: float) -> Vector3:
				return on(shape, turn, line(PULLED_LINE, turn) * part, 0.0165 + 0.003 * _tuft(turn) * part)
		"Long":
			outer = func(turn: float, part: float) -> Vector3:
				var parting := 1.0 - 0.7 * exp(-pow(turn / 11.0, 2.0)) * smoothstep(0.05, 0.4, part)
				# Locks of their own length beside the face, a shorter layer behind.
				var end: float = {68: -0.155, 90: -0.19}.get(roundi(absf(turn)), -0.1 + 0.012 * _tuft(turn))
				return _falling(shape, turn, part, LONG_LINE, end, 0.024 * parting, 0.03 if part < 0.95 else 0.02)
		"Bob":
			outer = func(turn: float, part: float) -> Vector3:
				var end := -0.105 - 0.02 * smoothstep(90.0, 180.0, absf(turn))
				var tucked := 0.036 if part < 0.95 else 0.024
				return _falling(shape, turn, part, FRINGE_LINE, end, 0.022 + 0.003 * _tuft(turn) * part, tucked)
		"Headscarf":
			outer = func(turn: float, part: float) -> Vector3:
				# Fuller at the temples, where the cloth turns down past the ear:
				# laid flat there, the head shows through between two folds.
				var temple := smoothstep(25.0, 44.0, absf(turn)) * (1.0 - smoothstep(90.0, 125.0, absf(turn)))
				return _falling(shape, turn, part, SCARF_LINE, -0.17, 0.022 + 0.012 * temple * smoothstep(0.1, 0.4, part),
					0.03 + 0.004 * temple + 0.004 * _tuft(turn) * part)
		"Turban":
			# Wound cloth: each turn lies over the one before, higher on one
			# side, and the edges meet in a point over the forehead.
			outer = func(turn: float, part: float) -> Vector3:
				var row := roundi(part * 5.0)
				var end := line(TURBAN_LINE, turn)
				var slant := 5.0 * sin(deg_to_rad(turn)) * sin(PI * part) * (1.0 if row % 2 == 0 else -1.0)
				var full := 0.034 + 0.034 * sin(PI * pow(part, 0.7)) + (0.009 if row % 2 == 1 else -0.004) * smoothstep(0.0, 0.3, part)
				return on(shape, turn, end * part + slant, full)
	if not outer.is_valid():
		return null
	var rows: int = {"Long": 5, "Bob": 5, "Headscarf": 5, "Turban": 5}.get(style, 4)
	var edge: float = {"Curly": 0.075, "Afro": 0.105, "Side part": 0.055, "Turban": 0.06}.get(style, 0.035)
	# Hair that hangs is seen from behind too, on the far side of a face.
	_made[key] = grid(ROUND, rows, true, outer, edge, 3 if style in ["Long", "Bob"] else rows)
	return _made[key]


## The part of long hair that hangs behind the shoulders and swings. It
## starts under the hair on the head, at at (where the joint is that turns it).
static func fall(face: int, shape: Vector3, at: Vector3) -> Mesh:
	var key := "fall|%d" % face
	if not _made.has(key):
		var columns: Array[float] = [102.0, 128.0, 154.0, 180.0, 206.0, 232.0, 258.0]
		var outer := func(turn: float, part: float) -> Vector3:
			var way := deg_to_rad(turn)
			var wide := RADIUS * lerpf(1.13, 0.98, part)
			var low := -0.02 - part * (0.33 + 0.022 * (1.0 if columns.find(turn) % 2 == 0 else -1.0) - 0.05 * absf(sin(way)))
			return Vector3(sin(way) * wide * shape.x, low, cos(way) * RADIUS * 1.06 * shape.z - 0.012) - at
		_made[key] = grid(columns, 2, false, outer, 0.024, 0)
	return _made[key]


## A theatre cap: gathered cloth, fuller at the back when there is hair to
## hold (full), and over whatever is worn already (over, in metres). The band
## at its edge is a mesh of its own.
static func cap(face: int, shape: Vector3, full: float, over: float, band: bool) -> Mesh:
	var key := "cap|%d|%.3f|%.3f|%s" % [face, full, over, band]
	if not _made.has(key):
		var outer := func(turn: float, part: float) -> Vector3:
			var end := line(CAP_LINE, turn) if over < 0.05 else line(TURBAN_LINE, turn) + 5.0
			if band:
				return on(shape, turn, lerpf(end - 6.0, end + 3.0, part), over + 0.02)
			var behind := smoothstep(60.0, 170.0, absf(turn))
			var puff := sin(PI * pow(part, 1.5)) * (0.016 + full * behind)
			return on(shape, turn, end * part, over + 0.021 + puff + 0.004 * _tuft(turn) * part)
		_made[key] = grid(ROUND, 1, true, outer, 0.02 + over) if band else grid(ROUND, 4, true, outer, 0.0)
	return _made[key]


## A beard: how thick at the cheeks, and at the chin. Reach is how far round
## it goes: all the way to the ears, or a goatee.
static func beard(face: int, shape: Vector3, cheek: float, chin: float, firm: bool, reach: float = 180.0) -> Mesh:
	var key := "beard|%d|%.3f|%.3f|%.0f" % [face, cheek, chin, reach]
	if not _made.has(key):
		var columns: Array[float] = []
		for turn: float in JAW:
			if absf(turn) <= reach:
				columns.append(turn)
		var outer := func(turn: float, part: float) -> Vector3:
			return _bearded(shape, turn, part, cheek, chin, firm)
		_made[key] = grid(columns, 3, false, outer, maxf(cheek, chin) + (0.05 if firm else 0.014))
	return _made[key]


## How far forward a beard reaches at a height (from the middle of the head)
## under the mouth, or -1 where there is none.
static func beard_front(shape: Vector3, cheek: float, chin: float, height: float) -> float:
	const STEPS := 12
	var before := _bearded(shape, 0.0, 0.0, cheek, chin, false)
	if height > before.y:
		return -1.0
	for step in range(1, STEPS + 1):
		var next := _bearded(shape, 0.0, float(step) / STEPS, cheek, chin, false)
		if height >= next.y:
			return lerpf(before.z, next.z, inverse_lerp(before.y, next.y, height))
		before = next
	return -1.0


static func _bearded(shape: Vector3, turn: float, part: float, cheek: float, chin: float, firm: bool) -> Vector3:
	var down := lerpf(line(BEARD_TOP, turn), line(BEARD_END, turn), part)
	return on(shape, turn, down, _beard_thick(turn, part, cheek, chin) + (_corner(turn, down) if firm else 0.0))


static func _beard_thick(turn: float, part: float, cheek: float, chin: float) -> float:
	var middle := exp(-pow(turn / 34.0, 2.0))
	return lerpf(cheek, chin, middle * sin(PI * clampf(part * 0.8 + 0.1, 0.0, 1.0)))


## How far beard and jaw stand off the head at a place on it (from its
## middle), so that a mask can lie over them. cheek 0 is no beard.
static func stands_off(shape: Vector3, at: Vector3, cheek: float, chin: float, firm: bool) -> float:
	var way := (at / shape).normalized()
	var turn := rad_to_deg(atan2(way.x, way.z))
	var down := rad_to_deg(acos(clampf(way.y, -1.0, 1.0)))
	var off := _corner(turn, down) if firm else 0.0
	if cheek > 0.0 and absf(turn) <= 98.0:
		# A little over its edge too: the mask is made of flat pieces.
		var part := inverse_lerp(line(BEARD_TOP, turn), line(BEARD_END, turn), down)
		off += _beard_thick(turn, clampf(part, 0.0, 1.0), cheek, chin) * smoothstep(-0.45, -0.1, part) * smoothstep(1.4, 1.1, part)
	return off


## The firmer jaw of square and wide faces, in skin: it stands out from the
## head at its two corners and nowhere else.
static func jaw(face: int, shape: Vector3) -> Mesh:
	var key := "jaw|%d" % face
	if not _made.has(key):
		var outer := func(turn: float, part: float) -> Vector3:
			var down := lerpf(90.0, 166.0, part)
			# In the middle it stays under the skin: the mouth is there.
			return on(shape, turn, down, _corner(turn, down) - 0.004 * (1.0 - part) - 0.016 * smoothstep(74.0, 98.0, absf(turn)) - (0.014 if part > 0.99 else 0.0) - 0.014 * exp(-pow(turn / 20.0, 2.0)) * (1.0 - part))
		_made[key] = grid(JAW, 3, false, outer, 0.0)
	return _made[key]


static func _corner(turn: float, down: float) -> float:
	return 0.034 * exp(-pow((absf(turn) - 52.0) / 26.0, 2.0)) * smoothstep(94.0, 128.0, down) * smoothstep(178.0, 140.0, down)


## A place over the head: turned from the nose, down from the crown, and how
## far off the skin. Relative to the middle of the head.
static func on(shape: Vector3, turn: float, down: float, thick: float) -> Vector3:
	var way := deg_to_rad(turn)
	var fallen := deg_to_rad(down)
	var out := Vector3(sin(way) * sin(fallen), cos(fallen), cos(way) * sin(fallen))
	return out * shape * RADIUS + (out / shape).normalized() * thick


## Hair that leaves the head at its widest and hangs straight down to end
## (the face's own columns stop at the hairline).
static func _falling(shape: Vector3, turn: float, part: float, hairline: Array, end: float, thick: float, low_thick: float) -> Vector3:
	if absf(turn) < 56.0:
		return on(shape, turn, line(hairline, turn) * part, thick)
	# Half the rows go round the head, the others hang.
	const ROUNDED := 0.6
	if part <= ROUNDED:
		return on(shape, turn, 90.0 * part / ROUNDED, thick)
	var hung := (part - ROUNDED) / (1.0 - ROUNDED)
	var from := on(shape, turn, 90.0, lerpf(thick, low_thick, hung))
	return Vector3(from.x, end * hung, from.z)


## Reads a hairline at a turn round the head.
static func line(points: Array, turn: float) -> float:
	var far := absf(turn)
	for index in points.size() - 1:
		if far <= float(points[index + 1][0]):
			return lerpf(points[index][1], points[index + 1][1], inverse_lerp(points[index][0], points[index + 1][0], far))
	return float(points[-1][1])


## Every other column stands out a little: strands.
static func _tuft(turn: float) -> float:
	return 1.0 if ROUND.find(turn) % 2 == 0 else -1.0


## The mesh through outer(column, part of the way down), with its edges
## turned in towards the head by edge (none at 0). Joined goes all the way round. From the
## row lined on, the inside is there to be seen too.
static func grid(columns: Array[float], rows: int, joined: bool, outer: Callable, edge: float, lined: int = 99) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var lines: Array[PackedVector3Array] = []
	var inside: Array[PackedVector3Array] = []
	for turn: float in columns:
		var points := PackedVector3Array()
		var within := PackedVector3Array()
		for row in rows + 1:
			var point: Vector3 = outer.call(turn, float(row) / rows)
			points.append(point)
			within.append(point)
		for row in rows + 1:
			# In, square to the way the column runs and to the way round.
			var along := points[mini(row + 1, rows)] - points[maxi(row - 1, 0)]
			var way := deg_to_rad(turn)
			var side := Vector3(cos(way), 0, -sin(way))
			within[row] = points[row] + along.cross(side).normalized() * edge * (1.0 if along.cross(side).dot(points[row]) < 0.0 else -1.0)
		lines.append(points)
		inside.append(within)
	var last := columns.size() if joined else columns.size() - 1
	for index in last:
		var next := (index + 1) % columns.size()
		for row in rows:
			_face(tool, lines[index][row], lines[next][row], lines[next][row + 1], lines[index][row + 1])
			if row >= lined:
				_face(tool, inside[next][row], inside[index][row], inside[index][row + 1], inside[next][row + 1])
		if edge <= 0.0:
			continue
		# The edge at the end, and at the start when it isn't the crown.
		_face(tool, lines[index][rows], lines[next][rows], inside[next][rows], inside[index][rows])
		if lines[index][0].distance_to(lines[next][0]) > 0.001:
			_face(tool, inside[index][0], inside[next][0], lines[next][0], lines[index][0])
	if not joined and edge > 0.0:
		for row in rows:
			_face(tool, inside[0][row], lines[0][row], lines[0][row + 1], inside[0][row + 1])
			_face(tool, lines[-1][row], inside[-1][row], inside[-1][row + 1], lines[-1][row + 1])
	tool.generate_normals()
	return tool.commit()


## A four-cornered facet, seen from outside with its corners going along the
## row above and back along the row below.
static func _face(tool: SurfaceTool, one: Vector3, two: Vector3, three: Vector3, four: Vector3) -> void:
	for corners: Array in [[one, two, three], [one, three, four]]:
		if (corners[1] - corners[0]).cross(corners[2] - corners[0]).length_squared() < 1e-12:
			continue
		for corner: Vector3 in corners:
			tool.add_vertex(corner)

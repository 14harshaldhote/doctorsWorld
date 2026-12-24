class_name TheatreWear
extends RefCounted
## What goes on a head for theatre: a cap with its band, and a pleated mask
## that follows the face under it, over the nose and under the chin
## (AvatarRig builds the gown).

const CAP := Color("#7DA7D6")
const BAND := Color("#5F8CC0")
const MASK := Color("#A9D3E8")
const FOLD := Color("#86B7D3")
const LOOP := Color("#E8F4F8")
const LONG_HAIR := ["Curly", "Afro", "Long", "Ponytail", "Bun", "Braid", "Bob"]
## Down the mask, from its wire to its hem: how far, and how far each line
## stands off the face. Every fold is a step out and a step back in.
const LINES := [[0.0, 0.0], [0.14, 0.002], [0.3, 0.006], [0.34, 0.001], [0.5, 0.007], [0.54, 0.001], [0.7, 0.006],
	[0.74, 0.001], [1.0, 0.0]]
const ACROSS := [-1.0, -0.78, -0.5, -0.25, 0.0, 0.25, 0.5, 0.78, 1.0]


## The cap on this head: round what is worn already (a headscarf, a turban),
## fuller at the back for long hair, with the band that holds it.
static func cap(rig: AvatarRig) -> Node3D:
	var style: String = AvatarConfig.HAIR_STYLES[rig.config.hair_style]
	var shape: Vector3 = AvatarRig.FACE_SCALES[rig.config.face]
	var full := 0.034 if style in LONG_HAIR else 0.008
	var over: float = {"Headscarf": 0.021, "Turban": 0.06}.get(style, 0.0)
	var made := Node3D.new()
	made.name = "TheatreCap"
	made.add_child(AvatarRig.layer(HeadShell.cap(rig.config.face, shape, full, over, false), CAP, "Cloth"))
	made.add_child(AvatarRig.layer(HeadShell.cap(rig.config.face, shape, full, over, true), BAND, "Band"))
	# The knot at the back, with its two ends.
	var knot := HeadShell.on(shape, 180.0, 113.0, over + 0.026)
	LowPoly.put(made, LowPoly.box(Vector3(0.04, 0.03, 0.03), BAND), knot)
	for side: int in [-1, 1]:
		LowPoly.put(made, LowPoly.box(Vector3(0.018, 0.085, 0.008), BAND), knot + Vector3(0.018 * side, -0.05, -0.002), Vector3(0.15, 0, 0.28 * side))
	return made


## The mask for this face, in the head's own space.
static func mask(rig: AvatarRig) -> Node3D:
	var made := MeshInstance3D.new()
	made.name = "Mask"
	var shape: Vector3 = AvatarRig.FACE_SCALES[rig.config.face]
	var wide := AvatarRig.HEAD_RADIUS * shape.x * 0.9
	var rows: Array[PackedVector3Array] = []
	for line: Array in LINES:
		var row := PackedVector3Array()
		for across: float in ACROSS:
			row.append(_point(rig, across, float(line[0]), wide, float(line[1])))
		rows.append(row)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for y in rows.size() - 1:
		# The inside of a fold, and the hems, are darker.
		var inner := y in [2, 4, 6]
		for x in ACROSS.size() - 1:
			tool.set_color(FOLD if inner or y == 0 else MASK)
			for corner: Vector3 in [rows[y][x], rows[y][x + 1], rows[y + 1][x + 1], rows[y][x], rows[y + 1][x + 1], rows[y + 1][x]]:
				tool.add_vertex(corner)
	tool.generate_normals()
	made.mesh = tool.commit()
	made.material_override = LowPoly.painted_material(true)
	# The loops go round the ears.
	for side: int in [-1, 1]:
		var edge := 0 if side < 0 else ACROSS.size() - 1
		var ear := Vector3((AvatarRig.HEAD_RADIUS * shape.x + 0.006) * side, 0.14, 0.004)
		for from: Vector3 in [rows[0][edge], rows[rows.size() - 1][edge]]:
			_loop(made, from, ear + Vector3(0, 0.024 if from.y > 0.09 else -0.024, 0))
	return made


## A point of it: across from ear to ear (-1 to 1), down from the wire to
## under the chin (0 to 1).
static func _point(rig: AvatarRig, across: float, down: float, wide: float, off: float) -> Vector3:
	var out := absf(across)
	var x := across * wide
	var top := lerpf(0.131, 0.104, pow(out, 0.8))
	var low := lerpf(0.0, 0.04, out * out)
	var y := lerpf(top, low, down)
	# Off the skin (which is faceted, so a little more), off the nose, and
	# straight down from there: cloth doesn't follow the lips.
	var face := rig._face_depth(x, maxf(y, 0.05)) + 0.026
	face = maxf(face, rig._beard_front(y) + 0.016 - out * 0.05)
	face += _off_the_skin(rig, x, maxf(y, 0.02))
	if rig.config.facial_hair >= 2:
		# A moustache under it.
		face = maxf(face, rig._face_depth(0.0, 0.097) + 0.034 - maxf(0.0, absf(x) - 0.045) * 1.2 - absf(y - 0.097) * 0.5)
	var nose: Vector3 = AvatarRig.NOSE_STYLES[rig.config.nose]
	var tip := rig._face_depth(0.0, 0.115) + nose.z * 1.45 + 0.016
	var tent := tip - absf(x) * 0.95 - (maxf(0.0, y - 0.112) * 1.9 + maxf(0.0, 0.1 - y) * 0.3)
	var z := maxf(face, tent) - maxf(0.0, 0.03 - y) * 0.9
	return Vector3(x, y, z + off * (1.0 - out * 0.6))


## How much further forward it has to hang at the sides, over a beard and the
## corners of a firm jaw.
static func _off_the_skin(rig: AvatarRig, x: float, y: float) -> float:
	var shape: Vector3 = AvatarRig.FACE_SCALES[rig.config.face]
	var at := Vector3(x, y, rig._face_depth(x, y)) - AvatarRig.HEAD_CENTRE
	var size: Vector2 = rig.beard_size()
	var off := HeadShell.stands_off(shape, at, size.x, size.y, rig.firm_jaw())
	return off / maxf(0.4, (at / shape).normalized().z) * smoothstep(0.012, 0.05, absf(x))


static func _loop(parent: Node3D, from: Vector3, to: Vector3) -> void:
	var along := to - from
	var piece := LowPoly.box(Vector3(0.006, along.length(), 0.006), LOOP)
	LowPoly.put(parent, piece, (from + to) / 2.0)
	piece.basis = Basis(Quaternion(Vector3.UP, along.normalized()))

class_name PotPlant
extends RefCounted
## A plant in a pot, with real leaves (1.41.0): three kinds that every Indian
## hospital has, and nobody remembers buying. Two meshes, so a corner full of
## them costs no more than the green balls did.

const GREENS := [Color("#3E8E5A"), Color("#2F7A4C"), Color("#57A86C"), Color("#6FB26A")]
const POT := Color("#E2E8E8")
const CLAY := Color("#C0603E")
const KINDS := ["rubber", "blades", "palm"]


## The plant with its pot, standing on its joint's floor. size 1 is about
## 95 cm high.
static func make(size: float, kind: String = "rubber", pot: Color = POT) -> Node3D:
	var plant := Node3D.new()
	plant.name = "Plant"
	LowPoly.put(plant, LowPoly.cylinder(0.185 * size, 0.135 * size, 0.3 * size, 10, pot), Vector3(0, 0.165 * size, 0))
	LowPoly.put(plant, LowPoly.cylinder(0.205 * size, 0.2 * size, 0.055 * size, 10, pot.lightened(0.08)), Vector3(0, 0.325 * size, 0))
	LowPoly.put(plant, LowPoly.cylinder(0.17 * size, 0.18 * size, 0.022 * size, 10, pot.darkened(0.18)), Vector3(0, 0.011 * size, 0))
	LowPoly.put(plant, LowPoly.cylinder(0.178 * size, 0.178 * size, 0.01 * size, 10, Color("#4A3426")), Vector3(0, 0.352 * size, 0))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	match kind:
		"blades":
			# Straight up, each with its light edge.
			for index in 11:
				var turn := index * 2.4
				var out := 0.03 + 0.09 * fmod(index * 0.37, 1.0)
				var high := 0.38 + 0.26 * fmod(index * 0.61 + 0.3, 1.0)
				var way := Vector3(cos(turn), 0, sin(turn))
				_leaf(tool, Vector3(0, 0.35, 0) + way * out, (Vector3.UP + way * 0.22).normalized(), high, 0.062, 0.04, GREENS[index % 2 * 2], size)
		"palm":
			for index in 9:
				var turn := index * TAU / 9.0 + 0.3 * sin(index * 2.0)
				var way := Vector3(cos(turn), 0, sin(turn))
				var steep := 0.5 + 0.5 * fmod(index * 0.43, 1.0)
				_frond(tool, Vector3(0, 0.36, 0), way, steep, 0.78 + 0.1 * sin(index * 3.1), GREENS[(index + 1) % 4], size)
		_:
			# Big leaves all the way up two stems.
			for stem in 2:
				var lean := Vector3(-0.05 + stem * 0.11, 0, 0.03 - stem * 0.05)
				_stalk(tool, Vector3(lean.x * 0.6, 0.35, lean.z), Vector3(lean.x * 1.6, 0.86 - stem * 0.12, lean.z), size)
				for index in 7:
					var t := 0.16 + index * 0.13
					var turn := index * 2.4 + stem * 1.3
					var way := Vector3(cos(turn), 0, sin(turn))
					var from := Vector3(lean.x * 0.6, 0.35, lean.z).lerp(Vector3(lean.x * 1.6, 0.86 - stem * 0.12, lean.z), t)
					_leaf(tool, from, (way + Vector3.UP * lerpf(0.35, 1.3, t)).normalized(), 0.31 - 0.08 * t, 0.15 - 0.03 * t, 0.09,
						GREENS[(index + stem) % 4], size)
	tool.generate_normals()
	var leaves := MeshInstance3D.new()
	leaves.mesh = tool.commit()
	leaves.material_override = LowPoly.painted_material(true)
	leaves.name = "Leaves"
	plant.add_child(leaves)
	return plant


## Which kind stands here: always the same one in the same place.
static func kind_at(at: Vector3) -> String:
	return KINDS[absi(int(at.x * 7.0) + int(at.z * 5.0)) % KINDS.size()]


## One leaf: folded along its middle, wide in the middle, hanging over at the
## tip.
static func _leaf(tool: SurfaceTool, from: Vector3, way: Vector3, far: float, wide: float, droop: float, colour: Color, size: float, narrow: bool = false) -> void:
	var side := way.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.05 else Vector3.RIGHT
	var over := side.cross(way).normalized()
	# A palm has more than a hundred of the narrow ones: two pieces do.
	var steps := [[0.0, 0.25], [0.45, 1.0], [1.0, 0.0]] if narrow else [[0.0, 0.16], [0.28, 0.85], [0.6, 1.0], [0.86, 0.55], [1.0, 0.0]]
	for index in steps.size() - 1:
		var a := _spine(from, way, far, droop, float(steps[index][0])) * size
		var b := _spine(from, way, far, droop, float(steps[index + 1][0])) * size
		for turn: float in [-1.0, 1.0]:
			var a_out := a + (side * turn * wide * 0.5 * float(steps[index][1]) + over * wide * 0.14 * float(steps[index][1])) * size
			var b_out := b + (side * turn * wide * 0.5 * float(steps[index + 1][1]) + over * wide * 0.14 * float(steps[index + 1][1])) * size
			tool.set_color(colour if turn > 0.0 else colour.lightened(0.1))
			for corner: Vector3 in ([a, b, a_out] if float(steps[index + 1][1]) <= 0.0 else [a, b, b_out, a, b_out, a_out]):
				tool.add_vertex(corner)


static func _spine(from: Vector3, way: Vector3, far: float, droop: float, t: float) -> Vector3:
	return from + way * far * t + Vector3.DOWN * droop * t * t


## A palm's leaf: a bent rib with narrow ones along both sides.
static func _frond(tool: SurfaceTool, from: Vector3, way: Vector3, steep: float, far: float, colour: Color, size: float) -> void:
	var up := (way + Vector3.UP * (0.8 + steep)).normalized()
	for index in 7:
		var t := 0.25 + index * 0.12
		var here := _spine(from, up, far, 0.26, t)
		var next := _spine(from, up, far, 0.26, t + 0.05)
		var along := (next - here).normalized()
		var side := along.cross(Vector3.UP).normalized()
		for turn: float in [-1.0, 1.0]:
			_leaf(tool, here, (along * 0.8 + side * turn + Vector3.UP * 0.1).normalized(), 0.2 * (1.15 - t * 0.6), 0.04, 0.05,
				colour.lightened(0.05 * (index % 2)), size, true)
	_stalk(tool, from, _spine(from, up, far, 0.26, 0.55), size)


static func _stalk(tool: SurfaceTool, from: Vector3, to: Vector3, size: float) -> void:
	var side := (to - from).cross(Vector3.FORWARD).normalized() * 0.011
	tool.set_color(Color("#6B7A45"))
	for corner: Vector3 in [from - side, to - side, to + side, from - side, to + side, from + side]:
		tool.add_vertex(corner * size)
	var deep := (to - from).cross(Vector3.RIGHT).normalized() * 0.011
	for corner: Vector3 in [from - deep, to - deep, to + deep, from - deep, to + deep, from + deep]:
		tool.add_vertex(corner * size)

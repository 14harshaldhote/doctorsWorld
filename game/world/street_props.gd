class_name StreetProps
extends RefCounted
## What stands in the street outside Riverside: neem trees, a wall with
## railings, lamps, the ambulance, an auto-rickshaw, the tea stall that keeps
## the hospital running, and the town behind. Everything stands on the ground
## at its own origin. Vehicles point along +x, the rest faces +z.

const TEAL := Color("#127C80")
const STEEL_DARK := Color("#5E7278")
const INK := Color("#1E2A2E")
const GLASS := Color("#37505A")
const LEAVES := [Color("#2F6B4F"), Color("#3B7D5A"), Color("#4A8F63"), Color("#35745A")]


## A shape cut out along its side: profile (x, y) counter-clockwise as seen
## from +z, pulled out along z to its width.
static func cut_out(profile: PackedVector2Array, wide: float, colour: Color) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var half := wide / 2.0
	var corners := Geometry2D.triangulate_polygon(profile)
	for index in range(0, corners.size(), 3):
		var a := profile[corners[index]]
		var b := profile[corners[index + 1]]
		var c := profile[corners[index + 2]]
		if (c - a).cross(b - a) < 0.0:
			var swap := b
			b = c
			c = swap
		for point: Vector2 in [a, b, c]:
			tool.add_vertex(Vector3(point.x, point.y, half))
		for point: Vector2 in [a, c, b]:
			tool.add_vertex(Vector3(point.x, point.y, -half))
	for index in profile.size():
		var a := profile[index]
		var b := profile[(index + 1) % profile.size()]
		for corner: Vector3 in [Vector3(a.x, a.y, half), Vector3(b.x, b.y, half), Vector3(b.x, b.y, -half),
				Vector3(a.x, a.y, half), Vector3(b.x, b.y, -half), Vector3(a.x, a.y, -half)]:
			tool.add_vertex(corner)
	tool.generate_normals()
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	made.material_override = LowPoly.material(colour)
	return made


## Flat pieces of light and glass, all in one mesh, facing +z and with their
## own colours whatever the hour: [lower left corner, size, colour at the
## bottom, colour at the top].
static func panes(pieces: Array) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.BACK)
	for piece: Array in pieces:
		var at: Vector3 = piece[0]
		var size: Vector2 = piece[1]
		for corner: Array in [[0.0, 0.0], [0.0, 1.0], [1.0, 1.0], [0.0, 0.0], [1.0, 1.0], [1.0, 0.0]]:
			tool.set_color(piece[3] if float(corner[1]) > 0.5 else piece[2])
			tool.add_vertex(at + Vector3(float(corner[0]) * size.x, float(corner[1]) * size.y, 0.0))
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	made.material_override = paint
	return made


## The town at the back of the picture: roofs, a few lit windows, a water
## tower. One mesh.
static func town(wide: float, seed: int, day: bool) -> MeshInstance3D:
	var rng := SeededRandom.new(seed)
	var pieces: Array = []
	var x := -wide / 2.0
	while x < wide / 2.0:
		var across := rng.range_float(2.4, 5.2)
		var high := rng.range_float(3.2, 8.4)
		var back := rng.range_float(0.0, 1.0)
		var top := Color("#9FC3CC").lerp(Color("#B9D5DA"), back) if day else Color("#2C3B4E").lerp(Color("#4A4658"), back)
		var low := top.lerp(Color("#C9E0DF") if day else Color("#7B5A58"), 0.45)
		var z := -back * 2.0
		pieces.append([Vector3(x, 0, z), Vector2(across, high), low, top])
		if rng.chance(0.4):
			pieces.append([Vector3(x + across * 0.6, high, z), Vector2(0.9, 0.8), top, top])
		var row := 1.0
		while row < high - 0.7:
			var column := 0.5
			while column < across - 0.6:
				if rng.chance(0.3):
					var light := Color("#C3DCE0") if day else [Color("#E8B96A"), Color("#F0D090"), Color("#A8C4C8")][rng.next_int_in(0, 2)] as Color
					pieces.append([Vector3(x + column, row, z + 0.02), Vector2(0.36, 0.46), light, light])
				column += 0.8
			row += 1.0
		x += across * rng.range_float(0.75, 1.15)
	return panes(pieces)


## A neem: a crooked trunk and a crown in a few pieces.
static func neem(high: float, seed: int) -> Node3D:
	var made := Node3D.new()
	var rng := SeededRandom.new(seed)
	var bark := Color("#6B5240")
	LowPoly.put(made, LowPoly.cylinder(0.11, 0.17, high * 0.55, 6, bark), Vector3(0, high * 0.27, 0), Vector3(0, 0, 0.05))
	for side: int in [-1, 1]:
		LowPoly.put(made, LowPoly.cylinder(0.05, 0.08, high * 0.34, 5, bark), Vector3(0.22 * side, high * 0.6, 0), Vector3(0, 0, -0.6 * side))
	for index in 5:
		var turn := index * TAU / 5.0 + rng.range_float(-0.3, 0.3)
		var out := 0.0 if index == 4 else high * rng.range_float(0.16, 0.24)
		var ball := LowPoly.sphere(high * rng.range_float(0.19, 0.25), LEAVES[index % LEAVES.size()], 7, 4)
		ball.scale = Vector3(1.15, 0.8, 1.0)
		LowPoly.put(made, ball, Vector3(cos(turn) * out, high * (0.92 if index == 4 else rng.range_float(0.68, 0.8)), sin(turn) * out * 0.7), Vector3(0, turn, 0))
	LowPoly.put(made, LowPoly.shadow_blob(high * 0.32), Vector3.ZERO)
	return made


## The compound wall, wide along x: plaster, a coping, railings.
static func wall(wide: float, plaster: Color) -> Node3D:
	var made := Node3D.new()
	LowPoly.put(made, LowPoly.box(Vector3(wide, 0.72, 0.2), plaster), Vector3(0, 0.36, 0))
	LowPoly.put(made, LowPoly.box(Vector3(wide, 0.22, 0.22), Color("#8E5B4A")), Vector3(0, 0.11, 0))
	LowPoly.put(made, LowPoly.box(Vector3(wide, 0.08, 0.28), plaster.lightened(0.2)), Vector3(0, 0.76, 0))
	var posts := maxi(2, roundi(wide / 2.4) + 1)
	for index in posts:
		LowPoly.put(made, LowPoly.box(Vector3(0.26, 1.42, 0.26), plaster.lightened(0.06)), Vector3(wide * (float(index) / (posts - 1) - 0.5), 0.71, 0))
	for y: float in [0.94, 1.3]:
		LowPoly.put(made, LowPoly.box(Vector3(wide, 0.035, 0.035), TEAL.darkened(0.2)), Vector3(0, y, 0))
	for index in int(wide / 0.3):
		LowPoly.put(made, LowPoly.box(Vector3(0.025, 0.56, 0.025), TEAL.darkened(0.2)), Vector3(-wide / 2.0 + 0.15 + index * 0.3, 1.08, 0))
	return made


## A street lamp with its arm towards -z, 4.4 high.
static func lamp(on: bool) -> Node3D:
	var made := Node3D.new()
	LowPoly.put(made, LowPoly.cylinder(0.045, 0.08, 4.3, 6, STEEL_DARK), Vector3(0, 2.15, 0))
	LowPoly.put(made, LowPoly.box(Vector3(0.06, 0.06, 1.1), STEEL_DARK), Vector3(0, 4.32, -0.45), Vector3(0.14, 0, 0))
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.2, 0.09, 0.5), STEEL_DARK.lightened(0.2), 0.03), Vector3(0, 4.44, -1.1), Vector3(0.14, 0, 0))
	var light := LowPoly.box(Vector3(0.15, 0.03, 0.4), Color("#FFE2A8") if on else Color("#E6EBEA"))
	if on:
		light.material_override = LowPoly.glow(Color("#FFE2A8"), 1.6)
	LowPoly.put(made, light, Vector3(0, 4.39, -1.1), Vector3(0.14, 0, 0))
	LowPoly.put(made, LowPoly.box(Vector3(0.3, 0.12, 0.3), Color("#9AA9A6")), Vector3(0, 0.06, 0))
	return made


## A cross for a white wall, flat, facing +z.
static func cross(parent: Node3D, at: Vector3, size: float, colour: Color, turn: Vector3 = Vector3.ZERO) -> void:
	var made := LowPoly.joint(parent, "Cross", at, turn)
	LowPoly.put(made, LowPoly.box(Vector3(size * 0.32, size, 0.03), colour), Vector3.ZERO)
	LowPoly.put(made, LowPoly.box(Vector3(size, size * 0.32, 0.03), colour), Vector3.ZERO)


## The ambulance: 4.6 long, 2.3 high, with its name written backwards on the
## bonnet for the mirrors of whoever is in the way. The light bar is the part
## called "LightBar" (its own material, so it can flash).
static func ambulance(headlights: bool) -> Node3D:
	var van := Node3D.new()
	var white := Color("#F4F7F7")
	# The body in one piece: box, screen, bonnet.
	LowPoly.put(van, cut_out(PackedVector2Array([Vector2(-2.3, 0.42), Vector2(2.3, 0.42), Vector2(2.3, 1.02), Vector2(1.72, 1.2),
		Vector2(1.18, 1.92), Vector2(0.9, 2.16), Vector2(-2.3, 2.16)]), 1.78, white), Vector3.ZERO)
	LowPoly.put(van, LowPoly.box(Vector3(4.62, 0.14, 1.8), STEEL_DARK), Vector3(0, 0.42, 0))
	# The windscreen, and the glass on both sides.
	LowPoly.put(van, LowPoly.box(Vector3(0.03, 0.84, 1.5), GLASS), Vector3(1.462, 1.57, 0), Vector3(0, 0, 0.644))
	for side: int in [-1, 1]:
		var z := 0.895 * side
		LowPoly.put(van, cut_out(PackedVector2Array([Vector2(0.52, 1.24), Vector2(1.56, 1.24), Vector2(1.1, 1.84), Vector2(0.52, 1.84)]), 0.02, GLASS), Vector3(0, 0, z))
		LowPoly.put(van, LowPoly.box(Vector3(1.5, 0.42, 0.02), GLASS.lightened(0.12)), Vector3(-1.25, 1.66, z))
		LowPoly.put(van, LowPoly.box(Vector3(4.54, 0.2, 0.02), TEAL), Vector3(0, 0.98, z))
		LowPoly.put(van, LowPoly.box(Vector3(2.7, 0.05, 0.02), Color("#F0A73A")), Vector3(-0.94, 0.82, z))
		LowPoly.put(van, LowPoly.box(Vector3(0.015, 1.4, 0.022), STEEL_DARK.lightened(0.4)), Vector3(0.42, 1.2, z))
		LowPoly.put(van, LowPoly.box(Vector3(0.14, 0.04, 0.05), STEEL_DARK), Vector3(0.62, 1.12, z))
		cross(van, Vector3(-0.12, 1.56, 0.9 * side), 0.34, TEAL, Vector3(0, 0.0 if side > 0 else PI, 0))
		var name_ := LabStation.label3d("AMBULANCE", 46, Color("#C0392B"), 0.0062)
		name_.position = Vector3(-1.2, 1.24, 0.91 * side)
		name_.rotation.y = 0.0 if side > 0 else PI
		name_.double_sided = false
		van.add_child(name_)
		LowPoly.put(van, LowPoly.box(Vector3(0.07, 0.2, 0.16), INK), Vector3(1.42, 1.34, 0.98 * side))
		for x: float in [-1.45, 1.5]:
			LowPoly.put(van, LowPoly.cylinder(0.46, 0.46, 0.03, 12, STEEL_DARK), Vector3(x, 0.4, 0.885 * side), Vector3(PI / 2, 0, 0))
			LowPoly.put(van, LowPoly.cylinder(0.37, 0.37, 0.24, 12, INK), Vector3(x, 0.37, 0.8 * side), Vector3(PI / 2, 0, 0))
			LowPoly.put(van, LowPoly.cylinder(0.19, 0.19, 0.26, 8, Color("#C3CDD0")), Vector3(x, 0.37, 0.8 * side), Vector3(PI / 2, 0, 0))
		var eye := LowPoly.box(Vector3(0.05, 0.17, 0.3), Color("#FFF1C9"))
		if headlights:
			eye.material_override = LowPoly.glow(Color("#FFF1C9"), 1.4)
		LowPoly.put(van, eye, Vector3(2.3, 0.82, 0.66 * side))
		LowPoly.put(van, LowPoly.box(Vector3(0.04, 0.34, 0.12), Color("#C0392B")), Vector3(-2.31, 1.1, 0.8 * side))
	LowPoly.put(van, LowPoly.box(Vector3(0.05, 0.16, 0.86), INK), Vector3(2.3, 0.8, 0))
	LowPoly.put(van, LowPoly.box(Vector3(0.14, 0.18, 1.8), Color("#C3CDD0")), Vector3(2.34, 0.52, 0))
	var mirrored := LabStation.label3d("AMBULANCE", 40, Color("#C0392B"), 0.0052)
	mirrored.position = Vector3(2.02, 1.125, 0)
	mirrored.rotation = Vector3(-1.27, PI / 2, 0)
	mirrored.scale.x = -1.0
	van.add_child(mirrored)
	LowPoly.put(van, LowPoly.box(Vector3(0.36, 0.05, 1.3), STEEL_DARK), Vector3(0.66, 2.19, 0))
	var bar := LowPoly.soft_box(Vector3(0.3, 0.17, 1.24), Color("#F07C5A"), 0.03, "LightBar")
	bar.material_override = LowPoly.glow(Color("#F07C5A"), 1.4)
	LowPoly.put(van, bar, Vector3(0.66, 2.29, 0))
	LowPoly.put(van, LowPoly.shadow_blob(2.5, Vector2(1.0, 0.46)), Vector3.ZERO)
	return van


## An auto-rickshaw, green and yellow, 2.6 long, waiting for a fare.
static func auto_rickshaw() -> Node3D:
	var made := Node3D.new()
	var green := Color("#2F7D4F")
	var yellow := Color("#F0C23C")
	LowPoly.put(made, cut_out(PackedVector2Array([Vector2(-1.25, 0.34), Vector2(0.95, 0.34), Vector2(1.2, 0.62), Vector2(1.02, 1.0),
		Vector2(0.72, 1.0), Vector2(0.62, 0.52), Vector2(-0.12, 0.52), Vector2(-0.2, 0.86), Vector2(-1.25, 0.92)]), 1.24, green), Vector3.ZERO)
	LowPoly.put(made, LowPoly.box(Vector3(2.3, 0.05, 1.26), yellow), Vector3(-0.1, 0.5, 0))
	LowPoly.put(made, cut_out(PackedVector2Array([Vector2(-1.3, 0.92), Vector2(-1.12, 0.92), Vector2(-1.06, 1.5), Vector2(0.66, 1.56),
		Vector2(0.6, 1.72), Vector2(-1.1, 1.74), Vector2(-1.26, 1.6)]), 1.28, yellow), Vector3.ZERO)
	LowPoly.put(made, LowPoly.box(Vector3(0.5, 0.36, 1.1), INK), Vector3(-0.72, 0.86, 0))
	LowPoly.put(made, LowPoly.box(Vector3(0.12, 0.5, 1.1), INK), Vector3(-0.98, 1.14, 0), Vector3(0, 0, 0.12))
	LowPoly.put(made, LowPoly.box(Vector3(0.3, 0.12, 0.5), INK), Vector3(0.24, 0.72, 0))
	LowPoly.put(made, LowPoly.box(Vector3(0.02, 0.54, 1.02), GLASS.lightened(0.35)), Vector3(0.83, 1.28, 0), Vector3(0, 0, 0.42))
	for side: int in [-1, 1]:
		LowPoly.put(made, LowPoly.box(Vector3(0.05, 0.66, 0.05), INK), Vector3(0.82, 1.28, 0.55 * side), Vector3(0, 0, 0.42))
		LowPoly.put(made, LowPoly.box(Vector3(0.04, 0.7, 0.04), INK), Vector3(-0.16, 1.2, 0.58 * side))
		LowPoly.put(made, LowPoly.cylinder(0.24, 0.24, 0.12, 10, INK), Vector3(-0.8, 0.24, 0.52 * side), Vector3(PI / 2, 0, 0))
	LowPoly.put(made, LowPoly.cylinder(0.24, 0.24, 0.12, 10, INK), Vector3(0.95, 0.24, 0), Vector3(PI / 2, 0, 0))
	LowPoly.put(made, LowPoly.cylinder(0.09, 0.09, 0.05, 8, Color("#FFF1C9")), Vector3(1.15, 0.84, 0), Vector3(0, 0, PI / 2 + 0.4))
	LowPoly.put(made, LowPoly.shadow_blob(1.3, Vector2(1.0, 0.56)), Vector3.ZERO)
	return made


## The tea stall: a cart, a stove with a kettle, glasses, jars of biscuits, a
## striped sheet for a roof, a bulb and a bench.
static func tea_stall(on: bool) -> Node3D:
	var made := Node3D.new()
	var blue := Color("#3E7FA8")
	LowPoly.put(made, LowPoly.box(Vector3(2.0, 0.62, 0.9), blue), Vector3(0, 0.62, 0))
	LowPoly.put(made, LowPoly.box(Vector3(2.1, 0.06, 1.0), Color("#C3CDD0")), Vector3(0, 0.96, 0))
	for index in 5:
		LowPoly.put(made, LowPoly.box(Vector3(0.3, 0.44, 0.02), [Color("#F0C23C"), blue.lightened(0.3)][index % 2]), Vector3(-0.8 + index * 0.4, 0.62, 0.46))
	var title := LabStation.label3d("CHAI", 60, Color("#C0392B"), 0.0062)
	title.position = Vector3(0, 0.62, 0.478)
	made.add_child(title)
	for x: float in [-0.7, 0.7]:
		for z: float in [-0.47, 0.47]:
			LowPoly.put(made, LowPoly.cylinder(0.26, 0.26, 0.05, 10, INK), Vector3(x, 0.26, z), Vector3(PI / 2, 0, 0))
	# The stove, the kettle that has never been off it, and the pan of milk.
	LowPoly.put(made, LowPoly.box(Vector3(0.8, 0.1, 0.5), INK), Vector3(-0.48, 1.04, 0))
	LowPoly.put(made, LowPoly.cylinder(0.12, 0.17, 0.2, 9, Color("#B9C2C5")), Vector3(-0.66, 1.2, 0))
	LowPoly.put(made, LowPoly.cylinder(0.03, 0.07, 0.07, 6, INK), Vector3(-0.66, 1.33, 0))
	LowPoly.put(made, LowPoly.cylinder(0.018, 0.03, 0.2, 5, Color("#B9C2C5")), Vector3(-0.47, 1.24, 0), Vector3(0, 0, -0.9))
	LowPoly.put(made, LowPoly.cylinder(0.18, 0.15, 0.13, 10, Color("#D5DCDE")), Vector3(-0.25, 1.16, 0))
	LowPoly.put(made, LowPoly.cylinder(0.16, 0.16, 0.012, 10, Color("#C98F5E")), Vector3(-0.25, 1.222, 0))
	for index in 3:
		LowPoly.put(made, LowPoly.cylinder(0.085, 0.085, 0.22, 8, [Color("#D9A766"), Color("#E9D3A0"), Color("#B97A4A")][index]), Vector3(0.28 + index * 0.23, 1.1, -0.22))
		LowPoly.put(made, LowPoly.cylinder(0.088, 0.088, 0.04, 8, Color("#C0392B")), Vector3(0.28 + index * 0.23, 1.23, -0.22))
	for index in 6:
		LowPoly.put(made, LowPoly.cylinder(0.032, 0.024, 0.08, 6, Color("#C98F5E")), Vector3(0.24 + (index % 3) * 0.1, 1.03, 0.14 + int(index / 3.0) * 0.12))
	for x: float in [-0.98, 0.98]:
		for z: float in [-0.44, 0.44]:
			LowPoly.put(made, LowPoly.box(Vector3(0.05, 1.5, 0.05), Color("#8A5F3C")), Vector3(x, 1.7, z))
	for index in 6:
		LowPoly.put(made, LowPoly.box(Vector3(0.4, 0.035, 1.6), [Color("#E8EEF0"), blue][index % 2]), Vector3(-1.0 + index * 0.4, 2.5, 0.14), Vector3(0.16, 0, 0))
		LowPoly.put(made, LowPoly.box(Vector3(0.4, 0.17, 0.03), [Color("#E8EEF0"), blue][index % 2]), Vector3(-1.0 + index * 0.4, 2.29, 0.93))
	LowPoly.put(made, LowPoly.box(Vector3(0.012, 0.3, 0.012), INK), Vector3(0.1, 2.32, 0.1))
	var bulb := LowPoly.sphere(0.06, Color("#FFE2A8"), 7, 4)
	if on:
		bulb.material_override = LowPoly.glow(Color("#FFE2A8"), 2.2)
	LowPoly.put(made, bulb, Vector3(0.1, 2.14, 0.1))
	LowPoly.put(made, LowPoly.box(Vector3(1.3, 0.06, 0.28), Color("#8A5F3C")), Vector3(0.1, 0.42, 1.25))
	for x: float in [-0.42, 0.62]:
		LowPoly.put(made, LowPoly.box(Vector3(0.06, 0.4, 0.24), Color("#6B4A2F")), Vector3(x, 0.2, 1.25))
	LowPoly.put(made, LowPoly.shadow_blob(1.3, Vector2(1.0, 0.6)), Vector3.ZERO)
	return made


## The street's dog, asleep. It belongs to nobody and has the best shift.
static func dog() -> Node3D:
	var made := Node3D.new()
	var coat := Color("#B98A5A")
	var body := LowPoly.sphere(0.24, coat, 8, 5)
	body.scale = Vector3(1.35, 0.62, 0.95)
	LowPoly.put(made, body, Vector3(0, 0.14, 0))
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.2, 0.14, 0.16), coat, 0.04), Vector3(0.31, 0.1, 0.14), Vector3(0, -0.7, 0))
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.12, 0.08, 0.09), coat.darkened(0.15), 0.02), Vector3(0.38, 0.07, 0.24), Vector3(0, -0.9, 0))
	LowPoly.put(made, LowPoly.box(Vector3(0.03, 0.08, 0.06), coat.darkened(0.35)), Vector3(0.26, 0.19, 0.2), Vector3(0.3, 0, 0.5))
	for x: float in [-0.12, 0.14]:
		LowPoly.put(made, LowPoly.box(Vector3(0.05, 0.05, 0.24), coat.lightened(0.1)), Vector3(x, 0.035, 0.24), Vector3(0, 0.6, 0))
	LowPoly.put(made, LowPoly.cylinder(0.015, 0.03, 0.3, 5, coat.darkened(0.2)), Vector3(-0.32, 0.05, 0.12), Vector3(PI / 2, 0.7, 0))
	LowPoly.put(made, LowPoly.shadow_blob(0.36), Vector3.ZERO)
	return made

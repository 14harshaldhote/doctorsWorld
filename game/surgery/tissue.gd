class_name Tissue
extends RefCounted
## What the inside of a body is made of (1.41.0): an opening with its layers,
## bowel with its bulges, organs that aren't quite round, and the lining a
## camera sees. All of it is one mesh a piece with one wet material a colour,
## painted lighter and darker corner by corner, so it costs no more than the
## balls and discs it was before.

const SKIN := Color("#C8874F")
const LIP := Color("#D98F6A")
const FAT := Color("#E9C46A")
const MUSCLE := Color("#A83434")
const DEEP := Color("#5A1414")
const VESSEL := Color("#8C2430")

static var _wet := {}


## Shiny, coloured by its corners times this colour.
static func wet(colour: Color, shine: float = 0.34) -> StandardMaterial3D:
	var key := "%s/%s" % [colour.to_html(), shine]
	if _wet.has(key):
		return _wet[key]
	var made := StandardMaterial3D.new()
	made.albedo_color = colour
	made.vertex_color_use_as_albedo = true
	made.vertex_color_is_srgb = true
	made.roughness = shine
	made.metallic_specular = 0.45
	_wet[key] = made
	return made


## Another colour for the same piece (a loop of bowel getting its blood back).
static func set_colour(piece: MeshInstance3D, colour: Color) -> void:
	var now := piece.material_override as StandardMaterial3D
	if now == null or not now.albedo_color.is_equal_approx(colour):
		piece.material_override = wet(colour)


## Smooth, never the same twice, and always the same for the same place.
static func uneven(at: Vector3, fine: float = 1.0) -> float:
	var p := at * fine
	return (sin(p.x * 7.3 + p.z * 4.1) + sin(p.y * 6.7 - p.x * 3.3 + 1.7) + sin(p.z * 8.9 + p.y * 2.9 + 4.2)) / 3.0


## A cut held open: skin that turns up at the edge, a thin line of fat, red
## muscle, and dark further in. half: how far it goes along and across.
static func opening(half: Vector2, deep: Color = DEEP) -> MeshInstance3D:
	var rings := [[1.13, 0.0005, SKIN], [1.05, 0.0042, SKIN.lerp(LIP, 0.6)], [0.99, 0.0062, LIP], [0.955, 0.0052, FAT],
		[0.89, 0.0036, FAT.darkened(0.08)], [0.86, 0.0032, MUSCLE.lightened(0.08)], [0.76, 0.0024, MUSCLE], [0.66, 0.0022, deep.lerp(MUSCLE, 0.35)],
		[0.4, 0.0024, deep], [0.0, 0.0026, deep.darkened(0.15)]]
	return _disc(half, rings, func(turn: float, ring: int) -> float:
		return 1.0 + (0.035 if ring < 7 else 0.0) * uneven(Vector3(cos(turn), 0.3 * ring, sin(turn)), 1.6), 30, 0.22)


## What a camera inside sees all round: folds, fat and small vessels, darker
## where its lamp doesn't reach.
static func lining(half: Vector2, colour: Color) -> Node3D:
	var rings := []
	for ring in 11:
		var out := 1.0 - ring / 10.0
		rings.append([out, 0.003 + 0.0022 * sin(ring * 1.9), colour.darkened(0.42 * pow(out, 3.0))])
	var root := _disc(half, rings, func(turn: float, ring: int) -> float:
		return 1.0 if ring == 0 else 1.0 + 0.05 * uneven(Vector3(cos(turn) * 1.4, ring * 0.7, sin(turn) * 1.4)), 28, 0.0, true)
	root.material_override = wet(Color.WHITE, 0.6)
	# Vessels that branch towards the middle, and lumps of fat at the edge.
	for index in 5:
		var turn := 0.5 + index * 1.31
		var line := PackedVector3Array()
		for step in 6:
			var out := 0.94 - step * 0.115
			var bent := turn + 0.16 * sin(step * 1.7 + index)
			line.append(Vector3(cos(bent) * half.x * out, 0.0062, sin(bent) * half.y * out))
		root.add_child(tube(line, [0.0016, 0.0005], VESSEL.lerp(colour, 0.25), 0.0, 4))
	for index in 7:
		var turn := 2.1 + index * 0.37
		var lump := blob(0.011 + 0.004 * absf(sin(index * 2.3)), Vector3(1.2, 0.35, 0.9), FAT.lerp(colour, 0.3), index)
		LowPoly.put(root, lump, Vector3(cos(turn) * half.x * 0.84, 0.004, sin(turn) * half.y * 0.84))
	return root


## Rings from the outside in: [share of the size, height, colour].
static func _disc(half: Vector2, rings: Array, wobble: Callable, sides: int, almond: float, lumps: bool = false) -> MeshInstance3D:
	var points: Array[PackedVector3Array] = []
	for ring in rings.size():
		var row := PackedVector3Array()
		for side in sides:
			var turn := TAU * side / sides
			var out := float(rings[ring][0]) * float(wobble.call(turn, ring))
			# A cut that is pulled open comes to a point at both ends.
			var across := sin(turn) * pow(absf(sin(turn)), almond)
			var high := float(rings[ring][1])
			if lumps and ring > 0:
				high += 0.0016 * uneven(Vector3(cos(turn) * out * 3.0, 0.0, sin(turn) * out * 3.0))
			row.append(Vector3(cos(turn) * half.x * out, high, across * half.y * out))
		points.append(row)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for ring in rings.size() - 1:
		for side in sides:
			var next := (side + 1) % sides
			var corners := [[ring, side], [ring, next], [ring + 1, next], [ring, side], [ring + 1, next], [ring + 1, side]]
			for corner: Array in corners:
				var at := points[corner[0]][corner[1]]
				tool.set_color((rings[corner[0]][2] as Color).darkened(0.07 * (1.0 + uneven(at, 60.0)) / 2.0))
				tool.add_vertex(at)
	tool.generate_normals()
	return _piece(tool, Color.WHITE)


## One soft pipe through these points. radius: [at the start, at the end];
## bulges: how deep the waists between them are (bowel has them, a duct
## doesn't); flat: how high it is for its width.
static func tube(line: PackedVector3Array, radius: Array, colour: Color, bulges: float = 0.0, sides: int = 8, flat: float = 1.0,
		closed: bool = false) -> MeshInstance3D:
	var count := line.size()
	var far := 0.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var rows := count if not closed else count + 1
	for index in rows:
		var here := line[index % count]
		var before := line[(index - 1 + count) % count] if closed or index > 0 else here
		var after := line[(index + 1) % count] if closed or index < count - 1 else here
		var along := (after - before).normalized()
		var side := along.cross(Vector3.UP).normalized()
		var up := side.cross(along)
		if index > 0:
			far += line[index % count].distance_to(line[(index - 1) % count])
		var t := float(index) / maxf(1.0, rows - 1)
		var wide := lerpf(float(radius[0]), float(radius[1]), t)
		var waist := 0.0
		if bulges > 0.0:
			# A waist every width or so.
			waist = pow(absf(cos(far / (float(radius[0]) * 2.1) * PI)), 6.0)
			wide *= 1.0 - bulges * waist
		for turn in sides + 1:
			var angle := TAU * turn / sides
			var out := side * cos(angle) + up * sin(angle) * flat
			# Lighter on top, darker in the waists and underneath.
			var shade := 0.8 + 0.2 * sin(angle) - 0.22 * waist
			tool.set_color(Color(shade, shade * (1.0 - 0.06 * waist), shade * (1.0 - 0.06 * waist)))
			tool.set_uv(Vector2(turn, index))
			tool.add_vertex(here + out * wide)
	for index in rows - 1:
		for turn in sides:
			var a := index * (sides + 1) + turn
			var b := a + sides + 1
			for corner: int in [a, a + 1, b, a + 1, b + 1, b]:
				tool.add_index(corner)
	if not closed:
		# Round ends.
		for end: int in [0, rows - 1]:
			var way := (line[1] - line[0]).normalized() * -1.0 if end == 0 else (line[count - 1] - line[count - 2]).normalized()
			tool.set_color(Color(0.86, 0.86, 0.86))
			tool.set_uv(Vector2.ZERO)
			tool.add_vertex(line[0 if end == 0 else count - 1] + way * float(radius[0 if end == 0 else 1]) * 0.7)
			var tip := rows * (sides + 1) + (0 if end == 0 else 1)
			for turn in sides:
				var a := end * (sides + 1) + turn
				for corner: int in ([a + 1, a, tip] if end == 0 else [a, a + 1, tip]):
					tool.add_index(corner)
	tool.generate_normals()
	return _piece(tool, colour)


## A loop of bowel lying flat: not quite round, with its bulges and the fan
## of fat and vessels it hangs from. inner and outer as a torus has them.
static func loop(inner: float, outer: float, colour: Color, kind: int = 0) -> MeshInstance3D:
	var middle := (inner + outer) / 2.0
	var thick := (outer - inner) / 2.0
	var line := PackedVector3Array()
	for step in 40:
		var turn := TAU * step / 40.0
		var out := middle * (1.0 + 0.09 * sin(turn * 2.0 + kind) + 0.05 * sin(turn * 3.0 + kind * 2.0))
		line.append(Vector3(cos(turn) * out, 0.0014 * sin(turn * 2.0 + kind * 1.3), sin(turn) * out))
	var made := tube(line, [thick, thick], colour, 0.2, 9, 0.72, true)
	var fan := _disc(Vector2(middle, middle) * 0.92, [[1.0, -0.001, FAT.lerp(MUSCLE, 0.65)], [0.55, -0.002, FAT.lerp(MUSCLE, 0.5)],
		[0.0, -0.003, MUSCLE.darkened(0.2)]], func(_turn: float, _ring: int) -> float: return 1.0, 12, 0.0)
	fan.name = "Fan"
	made.add_child(fan)
	return made


## An organ: a ball that isn't quite one.
static func blob(radius: float, shape: Vector3, colour: Color, kind: int = 0) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var sides := 14
	var rings := 9
	for ring in rings + 1:
		var fall := PI * ring / rings
		for side in sides + 1:
			var turn := TAU * (side % sides) / sides
			var way := Vector3(sin(fall) * cos(turn), cos(fall), sin(fall) * sin(turn))
			var out := 1.0 + 0.07 * uneven(way * 0.5 + Vector3.ONE * kind, 1.1) + 0.02 * uneven(way, 2.3)
			var shade := 0.78 + 0.22 * way.y + 0.05 * uneven(way + Vector3.ONE * kind, 2.0)
			tool.set_color(Color(shade, shade, shade))
			tool.set_uv(Vector2(side, ring))
			tool.add_vertex(way * radius * out * shape)
	for ring in rings:
		for side in sides:
			var a := ring * (sides + 1) + side
			var b := a + sides + 1
			for corner: int in [a, b, a + 1, a + 1, b, b + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	return _piece(tool, colour)


static func _piece(tool: SurfaceTool, colour: Color) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	made.material_override = wet(colour)
	return made

class_name LowPoly
extends RefCounted
## Helpers that build the game's flat-shaded, low-poly look in code.
##
## Every primitive is converted to a faceted mesh (one normal per triangle),
## so light catches each face separately. Materials are shared per colour.

const SHADOW := 0.16
const SHADOW_IN_SUN := 0.34

static var _discs: ArrayMesh
static var _materials := {}


## A matte material in one flat colour, shared by everything that uses it.
static func material(colour: Color, roughness: float = 0.9, double_sided: bool = false) -> StandardMaterial3D:
	var key := "%s/%s/%s" % [colour.to_html(), roughness, double_sided]
	if _materials.has(key):
		return _materials[key]
	var made := StandardMaterial3D.new()
	made.albedo_color = colour
	made.roughness = roughness
	made.metallic_specular = 0.2
	if double_sided:
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = made
	return made


## A glowing material for lamps and screens.
static func glow(colour: Color, energy: float = 1.5) -> StandardMaterial3D:
	var key := "glow/%s/%s" % [colour.to_html(), energy]
	if _materials.has(key):
		return _materials[key]
	var made := StandardMaterial3D.new()
	made.albedo_color = colour
	made.emission_enabled = true
	made.emission = colour
	made.emission_energy_multiplier = energy
	_materials[key] = made
	return made


## A matte material that takes its colour from each vertex, for meshes
## painted in more than one colour (like a head with hair on top).
static func painted_material(double_sided: bool = false) -> StandardMaterial3D:
	var key := "painted/both" if double_sided else "painted"
	if _materials.has(key):
		return _materials[key]
	var made := StandardMaterial3D.new()
	made.vertex_color_use_as_albedo = true
	made.vertex_color_is_srgb = true
	made.roughness = 0.9
	made.metallic_specular = 0.2
	if double_sided:
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = made
	return made


## A faceted sphere where each face is coloured by paint, a Callable that is
## given the face's direction from the centre (a unit vector) and returns a
## Color. Used to paint a hairline straight onto the skull.
static func painted_sphere(radius: float, sides: int, rings: int, paint: Callable,
		part_name: String = "") -> MeshInstance3D:
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = radius
	sphere_mesh.height = radius * 2.0
	sphere_mesh.radial_segments = sides
	sphere_mesh.rings = rings
	var source := SurfaceTool.new()
	source.create_from(sphere_mesh, 0)
	source.deindex()
	var corners: PackedVector3Array = source.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)  # -1 = flat: one normal per triangle
	for index in range(0, corners.size(), 3):
		var middle := (corners[index] + corners[index + 1] + corners[index + 2]) / 3.0
		var colour: Color = paint.call(middle.normalized())
		for corner in 3:
			tool.set_color(colour)
			tool.add_vertex(corners[index + corner])
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = painted_material()
	if not part_name.is_empty():
		node.name = part_name
	return node


## A soft contact shadow for the floor under a character or a piece of
## furniture: two see-through dark discs, darker in the middle.
static func shadow_blob(radius: float, stretch: Vector2 = Vector2.ONE, part_name: String = "Shadow") -> Node3D:
	var holder := Node3D.new()
	holder.name = part_name
	var node := MeshInstance3D.new()
	node.mesh = _two_discs()
	node.material_override = _shadow_material()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3(radius * stretch.x, 1.0, radius * stretch.y)
	holder.add_child(node)
	return holder


## Two flat discs, the smaller one a millimetre over the other: the one mesh
## under everybody and everything.
static func _two_discs() -> ArrayMesh:
	if _discs != null:
		return _discs
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for ring: Vector2 in [Vector2(1.0, 0.005), Vector2(0.68, 0.006)]:
		for index in 14:
			var a := index * TAU / 14.0
			var b := (index + 1) * TAU / 14.0
			tool.add_vertex(Vector3(0, ring.y, 0))
			tool.add_vertex(Vector3(cos(a) * ring.x, ring.y, sin(a) * ring.x))
			tool.add_vertex(Vector3(cos(b) * ring.x, ring.y, sin(b) * ring.x))
	_discs = tool.commit()
	return _discs


## A shadow with no edge at all, for what stands on a real floor or desk: it
## is what makes it stand there. size: how far it goes, x and z.
static func soft_shadow(size: Vector2, dark: float) -> MeshInstance3D:
	var key := "soft_shadow_%d" % roundi(dark * 100.0)
	if not _materials.has(key):
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.3, 0.65, 1.0])
		fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0)])
		var spot := GradientTexture2D.new()
		spot.gradient = fade
		spot.width = 64
		spot.height = 64
		spot.fill = GradientTexture2D.FILL_RADIAL
		spot.fill_from = Vector2(0.5, 0.5)
		spot.fill_to = Vector2(1.0, 0.5)
		var made := StandardMaterial3D.new()
		made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.albedo_color = Color(0.03, 0.05, 0.06, dark)
		made.albedo_texture = spot
		made.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		made.render_priority = -1
		_materials[key] = made
	var quad := PlaneMesh.new()
	quad.size = size
	var node := MeshInstance3D.new()
	node.name = "SoftShadow"
	node.mesh = quad
	node.material_override = _materials[key]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## How dark the contact shadows are: the sun's are darker than a tube light's.
static func in_sunlight(sun: bool) -> void:
	_shadow_material().albedo_color.a = SHADOW_IN_SUN if sun else SHADOW
	GroundShadow.in_sunlight(sun)


static func _shadow_material() -> StandardMaterial3D:
	if _materials.has("shadow"):
		return _materials["shadow"]
	var made := StandardMaterial3D.new()
	made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.albedo_color = Color(0.08, 0.14, 0.16, SHADOW)
	made.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_materials["shadow"] = made
	return made


## Turns a smooth primitive into a faceted mesh.
static func faceted(mesh: Mesh) -> ArrayMesh:
	var source := SurfaceTool.new()
	source.create_from(mesh, 0)
	source.deindex()
	var corners: PackedVector3Array = source.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)  # -1 = flat: one normal per triangle
	for corner in corners:
		tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()


static func _instance(mesh: Mesh, colour: Color, part_name: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = faceted(mesh)
	node.material_override = material(colour)
	if not part_name.is_empty():
		node.name = part_name
	return node


static func box(size: Vector3, colour: Color, part_name: String = "") -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _instance(mesh, colour, part_name)


## A box without sharp edges (a mattress, a pillow, a cushion): the slant
## along each edge catches the light, which is most of what makes a thing
## look soft. edge: how much is taken off.
static func soft_box(size: Vector3, colour: Color, edge: float = 0.02, part_name: String = "") -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	soft_into(tool, Transform3D.IDENTITY, size, edge)
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = material(colour)
	if not part_name.is_empty():
		node.name = part_name
	return node


## The same box as part of a larger mesh (several make a hand).
static func soft_into(tool: SurfaceTool, at: Transform3D, size: Vector3, edge: float) -> void:
	var half := size / 2.0
	var less := half - Vector3.ONE * minf(edge, minf(half.x, minf(half.y, half.z)) * 0.9)
	# A corner on the face of one axis: out to the face there, short of it on
	# the other two.
	var corner := func(axis: int, way: Vector3) -> Vector3:
		var out := less * way
		out[axis] = half[axis] * way[axis]
		return out
	var signs: Array[float] = [-1.0, 1.0]
	for axis in 3:
		var b := (axis + 1) % 3
		var c := (axis + 2) % 3
		for a_way in signs:
			var face := PackedVector3Array()
			for ways: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var way := Vector3.ZERO
				way[axis] = a_way
				way[b] = ways.x
				way[c] = ways.y
				face.append(corner.call(axis, way))
			_flat_face(tool, at, face)
			for b_way in signs:
				var strip := PackedVector3Array()
				for step: Array in [[axis, -1.0], [axis, 1.0], [b, 1.0], [b, -1.0]]:
					var way := Vector3.ZERO
					way[axis] = a_way
					way[b] = b_way
					way[c] = step[1]
					strip.append(corner.call(int(step[0]), way))
				_flat_face(tool, at, strip)
	for x in signs:
		for y in signs:
			for z in signs:
				var way := Vector3(x, y, z)
				_flat_face(tool, at, PackedVector3Array([corner.call(0, way), corner.call(1, way), corner.call(2, way)]))


## A limb lying along x, from one cut to the next: [x, height of its middle,
## half its height, half its depth]. Its top is flat enough to lie something
## on, and both ends are closed.
static func limb(cuts: Array, sides: int, colour: Color) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var rims: Array[PackedVector3Array] = []
	for cut: Array in cuts:
		var rim := PackedVector3Array()
		for index in sides:
			var turn := (index + 0.5) * TAU / sides
			# Corners pushed out so that the middle of the top facet is at full height.
			var out := 1.0 / cos(PI / sides)
			rim.append(Vector3(float(cut[0]), float(cut[1]) + cos(turn) * float(cut[2]) * out, sin(turn) * float(cut[3]) * out))
		rims.append(rim)
	for part in rims.size() - 1:
		for index in sides:
			var next := (index + 1) % sides
			for corner: Vector3 in [rims[part][index], rims[part + 1][next], rims[part][next],
					rims[part][index], rims[part + 1][index], rims[part + 1][next]]:
				tool.add_vertex(corner)
	for index in range(1, sides - 1):
		for corner: int in [0, index, index + 1]:
			tool.add_vertex(rims[0][corner])
		for corner: int in [0, index + 1, index]:
			tool.add_vertex(rims[-1][corner])
	tool.generate_normals()
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	made.material_override = material(colour)
	return made


## A strip of cloth lying on something: a scarf, a sash. Each step of its way
## is [where its middle is, which way is out there]; the middle stands a
## little proud of the edges, as a fold does. With joined, its end meets its
## start. A third number in a step makes it wider or narrower there.
static func strip(way: Array, wide: float, thick: float, colour: Color, joined: bool = false, part_name: String = "") -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var lines: Array[PackedVector3Array] = []
	for index in way.size():
		var middle: Vector3 = way[index][0]
		var out: Vector3 = (way[index][1] as Vector3).normalized()
		var last := index - 1 if index > 0 else (way.size() - 1 if joined else 0)
		var next := (index + 1) % way.size() if joined else mini(index + 1, way.size() - 1)
		var along := (way[next][0] as Vector3) - (way[last][0] as Vector3)
		var side := along.cross(out).normalized() * wide / 2.0 * (float(way[index][2]) if (way[index] as Array).size() > 2 else 1.0)
		lines.append(PackedVector3Array([middle - side, middle + out * thick, middle + side]))
	for index in way.size() if joined else way.size() - 1:
		var here := lines[index]
		var there := lines[(index + 1) % way.size()]
		var out: Vector3 = (way[index][1] as Vector3) + (way[(index + 1) % way.size()][1] as Vector3)
		for half in 2:
			for face: PackedVector3Array in [PackedVector3Array([here[half], there[half], there[half + 1]]),
					PackedVector3Array([here[half], there[half + 1], here[half + 1]])]:
				var turned := (face[0] - face[2]).cross(face[0] - face[1]).dot(out) < 0.0
				for corner: int in ([0, 2, 1] if turned else [0, 1, 2]):
					tool.add_vertex(face[corner])
	tool.generate_normals()
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	made.material_override = material(colour)
	if not part_name.is_empty():
		made.name = part_name
	return made


## A body, a sleeve: rings from the bottom up, each [height, half its width,
## half its depth, how far forward it stands]. A flat side faces the front, and
## both ends are closed.
static func trunk(rings: Array, sides: int, colour: Color, part_name: String = "") -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var rims: Array[PackedVector3Array] = []
	for ring: Array in rings:
		var rim := PackedVector3Array()
		for side in sides:
			var turn := TAU * (side + 0.5) / sides
			rim.append(Vector3(sin(turn) * float(ring[1]), float(ring[0]), cos(turn) * float(ring[2]) + (float(ring[3]) if ring.size() > 3 else 0.0)))
		rims.append(rim)
	for part in rims.size() - 1:
		for side in sides:
			var next := (side + 1) % sides
			for corner: Vector3 in [rims[part][side], rims[part + 1][next], rims[part][next],
					rims[part][side], rims[part + 1][side], rims[part + 1][next]]:
				tool.add_vertex(corner)
	for side in range(1, sides - 1):
		for corner: int in [0, side, side + 1]:
			tool.add_vertex(rims[0][corner])
		for corner: int in [0, side + 1, side]:
			tool.add_vertex(rims[-1][corner])
	tool.generate_normals()
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	made.material_override = material(colour)
	if not part_name.is_empty():
		made.name = part_name
	return made


## A shallow dome facing the front: an eye, an ear. Rounder from the front
## than half a ball, for fewer pieces. The upper half alone is an eyelid.
static func dome(radius: float, sides: int, colour: Color, upper_half: bool = false) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for side in sides:
		var turn := PI * side / sides if upper_half else TAU * (side + 0.5) / sides
		var next := PI * (side + 1) / sides if upper_half else TAU * (side + 1.5) / sides
		var edge := Vector3(cos(turn), sin(turn), 0) * radius
		var edge_next := Vector3(cos(next), sin(next), 0) * radius
		var lift := Vector3(0, 0, radius * 0.72)
		var back := Vector3(0, 0, -radius * 0.25)
		for corner: Vector3 in [lift * 1.25, edge_next * 0.62 + lift, edge * 0.62 + lift,
				edge * 0.62 + lift, edge_next * 0.62 + lift, edge_next + back, edge * 0.62 + lift, edge_next + back, edge + back]:
			tool.add_vertex(corner)
	tool.generate_normals()
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	made.material_override = material(colour)
	return made


## Something soft and round along a way: a ponytail, a braid. Each step is
## [where, how thick]; the way stays in the plane of up and forwards. Both
## ends are closed.
static func rope(way: Array, sides: int, colour: Color, part_name: String = "") -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var rims: Array[PackedVector3Array] = []
	for index in way.size():
		var at: Vector3 = way[index][0]
		var along := ((way[mini(index + 1, way.size() - 1)][0] as Vector3) - (way[maxi(index - 1, 0)][0] as Vector3)).normalized()
		var up := Vector3.RIGHT.cross(along).normalized()
		var rim := PackedVector3Array()
		for side in sides:
			var turn := TAU * side / sides
			rim.append(at + (Vector3.RIGHT * cos(turn) + up * sin(turn)) * float(way[index][1]))
		rims.append(rim)
	for part in rims.size() - 1:
		for side in sides:
			var next := (side + 1) % sides
			for corner: Vector3 in [rims[part][side], rims[part][next], rims[part + 1][next],
					rims[part][side], rims[part + 1][next], rims[part + 1][side]]:
				tool.add_vertex(corner)
	for side in range(1, sides - 1):
		for corner: int in [0, side + 1, side]:
			tool.add_vertex(rims[0][corner])
		for corner: int in [0, side, side + 1]:
			tool.add_vertex(rims[-1][corner])
	tool.generate_normals()
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	made.material_override = material(colour)
	if not part_name.is_empty():
		made.name = part_name
	return made


## A finger as part of a larger mesh: it hangs down from the palm, a little
## thinner towards its tip. Its upper end is inside the palm, so it has none.
static func finger_into(tool: SurfaceTool, at: Transform3D, size: Vector3, thinner: float = 0.74) -> void:
	var half := size / 2.0
	var ways: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var tip := PackedVector3Array()
	for index in 4:
		var one := ways[index]
		var next := ways[(index + 1) % 4]
		_flat_face(tool, at, PackedVector3Array([
			Vector3(one.x * half.x, half.y, one.y * half.z), Vector3(next.x * half.x, half.y, next.y * half.z),
			Vector3(next.x * half.x * thinner, -half.y, next.y * half.z * thinner), Vector3(one.x * half.x * thinner, -half.y, one.y * half.z * thinner)]))
		tip.append(Vector3(one.x * half.x * thinner, -half.y, one.y * half.z * thinner))
	_flat_face(tool, at, tip)


## One flat face of something rounded outwards, seen from outside whichever
## way round its corners are given.
static func _flat_face(tool: SurfaceTool, at: Transform3D, corners: PackedVector3Array) -> void:
	var middle := Vector3.ZERO
	for corner in corners:
		middle += corner / corners.size()
	var turned := (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(middle) > 0.0
	for index in range(1, corners.size() - 1):
		var order := [0, index + 1, index] if turned else [0, index, index + 1]
		for corner: int in order:
			tool.add_vertex(at * corners[corner])


## Cloth that hangs in folds from a rail: along z from the middle, down from
## y = 0, both sides shown.
static func pleats(width: float, height: float, folds: int, deep: float, colour: Color, part_name: String = "") -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var steps := folds * 2
	for index in steps:
		var places: Array[Vector3] = []
		for step: int in [index, index + 1]:
			var z := (float(step) / steps - 0.5) * width
			var x := deep * (0.5 if step % 2 == 0 else -0.5)
			# Gathered at the rail, fuller at the hem.
			places.append(Vector3(x * 0.55, 0.0, z))
			places.append(Vector3(x * (1.0 + 0.25 * sin(step * 2.3)), -height, z * 1.03))
		for corner: int in [0, 1, 3, 0, 3, 2]:
			tool.add_vertex(places[corner])
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = material(colour, 0.95, true)
	if not part_name.is_empty():
		node.name = part_name
	return node


## A tiled surface as one flat mesh, facing +z, from its lower left corner:
## the grout is whatever lies behind it. checker: the two colours take turns,
## otherwise each tile is picked (glazed tiles never match quite). high: how
## high each one is, for planks (0: as high as it is wide); every other row
## of planks starts half a plank further on.
static func tiles(columns: int, rows: int, step: float, colours: Array, checker: bool = true, gap: float = 0.012,
		high_step: float = 0.0) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.BACK)
	for row in rows:
		for column in columns:
			var pick := (row + column) % 2 if checker else (row * 7 + column * 5 + (row * column) % 3) % colours.size()
			tool.set_color(colours[pick])
			var tile := Vector2(step, high_step if high_step > 0.0 else step)
			var low := Vector2(column + (0.5 * (row % 2) if high_step > 0.0 else 0.0), row) * tile + Vector2(gap, gap) / 2.0
			var high := low + tile - Vector2(gap, gap)
			for corner: Vector2 in [low, Vector2(low.x, high.y), high, low, high, Vector2(high.x, low.y)]:
				tool.add_vertex(Vector3(corner.x, corner.y, 0.0))
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = painted_material()
	return node


static func cylinder(top_radius: float, bottom_radius: float, height: float, sides: int, colour: Color,
		part_name: String = "") -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = sides
	# Straight sides need nothing in between.
	mesh.rings = 0
	return _instance(mesh, colour, part_name)


## An open band hanging down from y = 0, part of the way round (the tails of
## a coat): from from_angle to to_angle round Y (0 is +Z, the front), both
## sides shown, faceted like everything else.
static func band(top_radius: float, bottom_radius: float, height: float, from_angle: float, to_angle: float,
		sides: int, colour: Color, part_name: String = "") -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in sides:
		var a := lerpf(from_angle, to_angle, float(index) / sides)
		var b := lerpf(from_angle, to_angle, float(index + 1) / sides)
		var top_a := Vector3(sin(a) * top_radius, 0.0, cos(a) * top_radius)
		var top_b := Vector3(sin(b) * top_radius, 0.0, cos(b) * top_radius)
		var low_a := Vector3(sin(a) * bottom_radius, -height, cos(a) * bottom_radius)
		var low_b := Vector3(sin(b) * bottom_radius, -height, cos(b) * bottom_radius)
		var normal := (low_b - top_a).cross(top_b - top_a).normalized()
		for corner: Vector3 in [top_a, top_b, low_b, top_a, low_b, low_a]:
			tool.set_normal(normal)
			tool.add_vertex(corner)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = material(colour, 0.9, true)
	if not part_name.is_empty():
		node.name = part_name
	return node


static func sphere(radius: float, colour: Color, sides: int = 8, rings: int = 5, hemisphere: bool = false,
		part_name: String = "") -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * (1.0 if hemisphere else 2.0)
	mesh.radial_segments = sides
	mesh.rings = rings
	mesh.is_hemisphere = hemisphere
	return _instance(mesh, colour, part_name)


static func torus(inner: float, outer: float, colour: Color, ring_sides: int = 8, tube_sides: int = 4,
		part_name: String = "") -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = ring_sides
	mesh.ring_segments = tube_sides
	return _instance(mesh, colour, part_name)


## A flat strip along a line of points in the XY plane, facing +Z.
## Used for mouths and eyebrows, which need curves.
static func ribbon(points: PackedVector2Array, width: float, colour: Color, closed: bool = false,
		part_name: String = "") -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := points.size()
	var segments := count if closed else count - 1
	for index in segments:
		var a := points[index]
		var b := points[(index + 1) % count]
		var along := (b - a).normalized()
		var side := Vector2(-along.y, along.x) * width * 0.5
		var corners := [a - side, b - side, b + side, a + side]
		for triangle in [[0, 1, 2], [0, 2, 3]]:
			for corner in triangle:
				tool.set_normal(Vector3.BACK)
				var point: Vector2 = corners[corner]
				tool.add_vertex(Vector3(point.x, point.y, 0.0))
	# Round the joints so curves do not show gaps.
	var joints := count if closed else count
	for index in joints:
		var centre := points[index]
		for step in 6:
			var angle_a := TAU * step / 6.0
			var angle_b := TAU * (step + 1) / 6.0
			tool.set_normal(Vector3.BACK)
			tool.add_vertex(Vector3(centre.x, centre.y, 0.0))
			tool.add_vertex(Vector3(centre.x + cos(angle_b) * width * 0.5, centre.y + sin(angle_b) * width * 0.5, 0.0))
			tool.add_vertex(Vector3(centre.x + cos(angle_a) * width * 0.5, centre.y + sin(angle_a) * width * 0.5, 0.0))
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = material(colour, 0.9, true)
	if not part_name.is_empty():
		node.name = part_name
	return node


## Places a node under a parent at a position, with an optional rotation
## (in radians) and scale. Returns the node for chaining.
static func put(parent: Node3D, node: Node3D, position: Vector3, rotation: Vector3 = Vector3.ZERO,
		scale: Vector3 = Vector3.ONE) -> Node3D:
	node.position = position
	node.rotation = rotation
	node.scale = scale
	parent.add_child(node)
	return node


## An empty joint that other parts hang from.
static func joint(parent: Node3D, joint_name: String, position: Vector3, rotation: Vector3 = Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = joint_name
	return put(parent, node, position, rotation)

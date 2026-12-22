class_name DrapedBody
extends RefCounted
## The patient under the drapes (1.36.0): one sheet that lies over their
## chest, belly, legs and feet, leaves the window of skin flat, and hangs
## over the sides of the table in folds. Since the theatre stands in the
## player's own room it is looked at from every side.
##
## Places are the operating table's own: its foot is the origin, the patient
## lies along x with their head at -x.

const FROM := -0.52
const TO := 1.06
## Half the table's width, with the mattress.
const HALF := 0.29
const COLUMNS := 30
## Across the top, from the middle to the edge.
const ACROSS := [0.0, 0.05, 0.1, 0.15, 0.2, 0.245, HALF]
## How far down the sides it hangs, and in how many steps.
const HEM := 0.4
const DOWN := 4
## The body under it: how far along, how high over the table, how wide each
## side of the middle.
const BODY := [[-0.52, 0.205, 0.2], [-0.36, 0.215, 0.22], [-0.18, 0.18, 0.21], [0.5, 0.176, 0.21], [0.62, 0.165, 0.2],
	[0.74, 0.15, 0.17], [0.86, 0.11, 0.13], [0.93, 0.13, 0.12], [0.985, 0.205, 0.11], [1.03, 0.14, 0.1], [1.06, 0.03, 0.1]]


## The sheet as one mesh: the top in one colour, the sides in another and
## the hem in a third. top: how high the table is; window: the skin's place
## on it (x, z), kept clear at "flat" metres high.
## start: how far up the body it comes (a blanket stops at the waist), and
## hem: how far down the sides. feet: how much higher over them (shoes).
static func sheet(top: float, window: Rect2, flat: float, colours: Array[Color], start: float = FROM, hem: float = HEM,
		feet: float = 0.0) -> MeshInstance3D:
	var made := ArrayMesh.new()
	var lines := _lines(top, window, flat, start, hem, feet)
	var over := ACROSS.size() * 2 - 1
	for part in 3:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		for x in lines.size() - 1:
			for step in (lines[x] as PackedVector3Array).size() - 1:
				if _part(step, over) != part:
					continue
				var a := lines[x][step] as Vector3
				var b := lines[x + 1][step] as Vector3
				var c := lines[x + 1][step + 1] as Vector3
				var d := lines[x][step + 1] as Vector3
				# Folds run both ways, so the light breaks up.
				var corners := [a, b, c, a, c, d] if (x + step) % 2 == 0 else [a, b, d, b, c, d]
				for corner: Vector3 in corners:
					tool.add_vertex(corner)
		tool.generate_normals()
		tool.commit(made)
		made.surface_set_material(part, LowPoly.material(colours[part], 0.95, true))
	var node := MeshInstance3D.new()
	node.name = "Sheet"
	node.mesh = made
	return node


## 0 the top, 1 the sides, 2 the hem.
static func _part(step: int, over: int) -> int:
	var hung := DOWN - 1 - step if step < DOWN else step - (DOWN + over - 1)
	return 0 if hung < 0 else 2 if hung == DOWN - 1 else 1


## The sheet's points: for every place along the table a line over it, from
## one hem to the other.
static func _lines(top: float, window: Rect2, flat: float, start: float, hem: float, feet: float) -> Array:
	var out := []
	for column in COLUMNS + 1:
		var x := lerpf(start, TO, float(column) / COLUMNS)
		var line := PackedVector3Array()
		for step in range(DOWN, 0, -1):
			line.append(_hanging(x, -1.0, float(step) / DOWN, top, hem))
		for index in range(ACROSS.size() - 1, 0, -1):
			line.append(Vector3(x, top + _height(x, -ACROSS[index], window, flat, feet), -ACROSS[index]))
		for across: float in ACROSS:
			line.append(Vector3(x, top + _height(x, across, window, flat, feet), across))
		for step in range(1, DOWN + 1):
			line.append(_hanging(x, 1.0, float(step) / DOWN, top, hem))
		out.append(line)
	# Over the foot of the table it hangs too.
	var last := out[-1] as PackedVector3Array
	for step in range(1, DOWN + 1):
		var line := PackedVector3Array()
		var share := float(step) / DOWN
		for index in last.size():
			var from := last[index]
			var low := top - hem * share + 0.012 * sin(from.z * 31.0 + 1.0) * share
			line.append(Vector3(TO + 0.02 + (0.035 + 0.02 * sin(from.z * 27.0)) * share, minf(from.y, low), from.z))
		out.append(line)
	return out


## The edge of the sheet hanging down, further out where it folds.
static func _hanging(x: float, side: float, share: float, top: float, hem: float) -> Vector3:
	var fold := sin(x * 23.0 + side) * 0.6 + sin(x * 41.0 + side * 2.0) * 0.4
	var out := HALF + 0.018 + (0.012 + 0.026 * fold) * smoothstep(0.0, 0.8, share)
	return Vector3(x + 0.008 * sin(x * 37.0) * share, top - hem * share + 0.014 * sin(x * 11.0 + side) * share, out * side)


## How high the sheet lies over the table.
static func _height(x: float, across: float, window: Rect2, flat: float, feet: float) -> float:
	var high := 0.0
	var wide := 0.0
	for index in BODY.size() - 1:
		var from: Array = BODY[index]
		var to: Array = BODY[index + 1]
		if x <= float(to[0]) or index == BODY.size() - 2:
			var share := clampf(inverse_lerp(float(from[0]), float(to[0]), x), 0.0, 1.0)
			high = lerpf(from[1], to[1], share)
			wide = lerpf(from[2], to[2], share)
			break
	var at_feet := smoothstep(0.84, 0.92, x) * (1.0 - smoothstep(1.035, 1.06, x)) if feet > 0.0 else 0.0
	high += feet * at_feet
	wide += 0.05 * at_feet
	# Two legs, with a dip between them.
	var legs := smoothstep(0.52, 0.7, x)
	var out := absf(across)
	high *= 1.0 - 0.34 * legs * (1.0 - smoothstep(0.02, 0.09, out))
	high *= 1.0 - smoothstep(wide - 0.03, wide + 0.075, out)
	high += 0.006 * sin(x * 29.0 + across * 17.0) + 0.004 * sin(x * 53.0 - across * 31.0)
	# Flat round the window, whatever lies under it.
	var beside := Vector2(maxf(0.0, maxf(window.position.x - x, x - window.end.x)), maxf(0.0, maxf(window.position.y - across, across - window.end.y)))
	return maxf(0.032, lerpf(flat, high, smoothstep(0.075, 0.16, beside.length())))

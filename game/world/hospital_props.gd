class_name HospitalProps
extends RefCounted
## What makes a room of Riverside a room of Riverside, for every scene that
## needs it: walls with a painted lower half, windows with bars, doors with
## a glass pane, a counter, rows of joined seats, boards and posters, a
## wheelchair, a skeleton who used to work here. Everything stands on the
## floor at its own origin and faces +z, unless it says otherwise.

const TEAL := Color("#127C80")
const MINT := Color("#BFDAD2")
const STEEL := Color("#AEBAC0")
const STEEL_DARK := Color("#6E7C84")
const INK := Color("#24343A")
const WOOD := Color("#C9A27A")
const WOOD_DARK := Color("#8A5F3C")
const PAPER := Color("#FBFAF5")
const GLASS := Color("#CDEBF3")
const BONE := Color("#F1EAD6")
const FILES := [Color("#C9573E"), Color("#E9B23B"), Color("#2C8C90"), Color("#5B7FB5"), Color("#8E6BA8"), Color("#3E8E5A")]


## The painted lower half of a wall: from one end to the other, standing
## just off the wall, facing +z. gaps: [from, to] along it left free (doors).
static func dado(parent: Node3D, wide: float, gaps: Array = [], paint: Color = MINT, high: float = 1.12) -> void:
	var from := -wide / 2.0
	var stops := gaps.duplicate()
	stops.append([wide / 2.0, wide / 2.0])
	for gap: Array in stops:
		var to := float(gap[0])
		if to - from > 0.02:
			var middle := (from + to) / 2.0
			LowPoly.put(parent, LowPoly.box(Vector3(to - from, high, 0.02), paint), Vector3(middle, high / 2.0, 0.01))
			LowPoly.put(parent, LowPoly.box(Vector3(to - from, 0.05, 0.035), TEAL.lightened(0.25)), Vector3(middle, high + 0.02, 0.0175))
			LowPoly.put(parent, LowPoly.box(Vector3(to - from, 0.15, 0.04), TEAL), Vector3(middle, 0.075, 0.02))
		from = float(gap[1])


## A window on a wall: frame, two panes with the morning in them, bars on
## the outside, a sill. Its middle is at the origin.
static func window(wide: float = 1.6, high: float = 1.3) -> Node3D:
	var made := Node3D.new()
	made.name = "Window"
	LowPoly.put(made, LowPoly.box(Vector3(wide + 0.14, high + 0.14, 0.04), Color("#F4F6F3")), Vector3(0, 0, 0.02))
	LowPoly.put(made, _outside(wide, high), Vector3(0, 0, 0.044))
	for bar in 5:
		LowPoly.put(made, LowPoly.box(Vector3(0.016, high, 0.008), STEEL.lightened(0.15)), Vector3(wide * (-0.4 + bar * 0.2), 0, 0.055))
	LowPoly.put(made, LowPoly.box(Vector3(0.06, high, 0.05), Color("#F4F6F3")), Vector3(0, 0, 0.045))
	LowPoly.put(made, LowPoly.box(Vector3(wide, 0.05, 0.05), Color("#F4F6F3")), Vector3(0, high * 0.16, 0.045))
	LowPoly.put(made, LowPoly.soft_box(Vector3(wide + 0.3, 0.06, 0.18), Color("#E8ECE8"), 0.02), Vector3(0, -high / 2.0 - 0.09, 0.09))
	return made


## What is seen through a window, in one flat piece: the sky, paler towards
## the bottom, somebody else's building and the top of a tree.
static func _outside(wide: float, high: float) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pane := func(from: Vector2, to: Vector2, low: Color, top: Color, z: float) -> void:
		for corner: Array in [[from.x, from.y, low], [from.x, to.y, top], [to.x, to.y, top], [from.x, from.y, low], [to.x, to.y, top], [to.x, from.y, low]]:
			tool.set_color(corner[2])
			tool.set_normal(Vector3.BACK)
			tool.add_vertex(Vector3(float(corner[0]) * wide, float(corner[1]) * high, z))
	pane.call(Vector2(-0.5, -0.5), Vector2(0.5, 0.5), Color("#DDF1F5"), Color("#A9D8E8"), 0.0)
	pane.call(Vector2(-0.44, -0.5), Vector2(-0.04, -0.06), Color("#B4CBD0"), Color("#B4CBD0"), 0.002)
	for floor_ in 3:
		for column in 3:
			var at := Vector2(-0.4 + column * 0.12, -0.42 + floor_ * 0.12)
			pane.call(at, at + Vector2(0.075, 0.06), Color("#8FAAB2"), Color("#8FAAB2"), 0.004)
	for leaf: Array in [[Vector2(0.14, -0.5), Vector2(0.46, -0.28), "#8DBE98"], [Vector2(0.2, -0.32), Vector2(0.38, -0.18), "#9CCBA5"]]:
		pane.call(leaf[0], leaf[1], Color(str(leaf[2])).darkened(0.08), Color(str(leaf[2])), 0.006)
	var made := MeshInstance3D.new()
	made.name = "Glass"
	made.mesh = tool.commit()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	made.material_override = paint
	return made


## The hour outside a window: by day, "rain" or "night".
static func outside(window: Node3D, hour: String) -> void:
	var glass := window.get_node_or_null("Glass") as MeshInstance3D
	if glass != null:
		(glass.material_override as StandardMaterial3D).albedo_color = {"night": Color("#24344A"), "rain": Color("#A9B4BC")}.get(hour, Color.WHITE)


## Two swing doors in a frame: a glass pane, a push plate and a kick plate
## each, and a name over them. lamp: the red light of a theatre door.
static func double_door(title: String, lamp: bool = false, leaf: Color = Color("#5FB7A6")) -> Node3D:
	var made := Node3D.new()
	made.name = "Door"
	for x: float in [-1.0, 1.0]:
		LowPoly.put(made, LowPoly.box(Vector3(0.12, 2.42, 0.14), Color("#E4EAE8")), Vector3(x, 1.21, 0.05))
	LowPoly.put(made, LowPoly.box(Vector3(2.12, 0.12, 0.14), Color("#E4EAE8")), Vector3(0, 2.42, 0.05))
	LowPoly.put(made, LowPoly.box(Vector3(1.9, 2.36, 0.02), INK), Vector3(0, 1.18, 0.01))
	for side: int in [-1, 1]:
		var x := 0.472 * side
		LowPoly.put(made, LowPoly.box(Vector3(0.925, 2.32, 0.05), leaf), Vector3(x, 1.17, 0.045))
		LowPoly.put(made, LowPoly.box(Vector3(0.34, 0.56, 0.012), Color("#F1F5F4")), Vector3(x, 1.62, 0.072))
		LowPoly.put(made, LowPoly.box(Vector3(0.28, 0.5, 0.012), GLASS), Vector3(x, 1.62, 0.076))
		LowPoly.put(made, LowPoly.box(Vector3(0.012, 0.5, 0.006), GLASS.darkened(0.2)), Vector3(x, 1.62, 0.084))
		LowPoly.put(made, LowPoly.box(Vector3(0.09, 0.34, 0.014), STEEL), Vector3(0.12 * side, 1.12, 0.074))
		LowPoly.put(made, LowPoly.box(Vector3(0.86, 0.3, 0.012), STEEL.lightened(0.12)), Vector3(x, 0.2, 0.074))
	LowPoly.put(made, LowPoly.soft_box(Vector3(1.6, 0.36, 0.08), TEAL, 0.03), Vector3(0, 2.72, 0.05))
	var label := LabStation.label3d(title, 48, Color.WHITE)
	label.position = Vector3(0, 2.72, 0.095)
	made.add_child(label)
	if lamp:
		var red := LowPoly.box(Vector3(0.5, 0.13, 0.08), Color("#FF6B6B"))
		red.material_override = LowPoly.glow(Color("#FF6B6B"), 0.9)
		LowPoly.put(made, red, Vector3(0, 2.98, 0.06))
	return made


## Joined seats on one beam, all facing +z, the middle one at the origin.
static func seats(count: int, colour: Color, step: float = 0.8) -> Node3D:
	var made := Node3D.new()
	var wide := count * step
	LowPoly.put(made, LowPoly.box(Vector3(wide - 0.2, 0.06, 0.07), STEEL_DARK), Vector3(0, 0.36, -0.02))
	for index in count:
		var x := (index - (count - 1) / 2.0) * step
		LowPoly.put(made, LowPoly.soft_box(Vector3(0.62, 0.08, 0.52), colour, 0.035), Vector3(x, 0.44, 0), Vector3(-0.05, 0, 0))
		LowPoly.put(made, LowPoly.soft_box(Vector3(0.62, 0.54, 0.07), colour.darkened(0.1), 0.035), Vector3(x, 0.75, -0.27), Vector3(-0.14, 0, 0))
		# The slot everybody's shirt gets caught in.
		LowPoly.put(made, LowPoly.box(Vector3(0.3, 0.04, 0.012), colour.darkened(0.35)), Vector3(x, 0.84, -0.245), Vector3(-0.14, 0, 0))
	for index in count + 1:
		var x := (index - count / 2.0) * step
		LowPoly.put(made, LowPoly.box(Vector3(0.05, 0.03, 0.4), INK), Vector3(x, 0.63, -0.03))
		LowPoly.put(made, LowPoly.box(Vector3(0.03, 0.24, 0.03), STEEL_DARK), Vector3(x, 0.51, -0.12))
	for x: float in [-wide * 0.34, wide * 0.34]:
		LowPoly.put(made, LowPoly.box(Vector3(0.06, 0.34, 0.06), STEEL_DARK), Vector3(x, 0.19, -0.02))
		LowPoly.put(made, LowPoly.box(Vector3(0.07, 0.04, 0.56), STEEL_DARK), Vector3(x, 0.02, -0.02))
	LowPoly.put(made, LowPoly.shadow_blob(wide * 0.52, Vector2(1.0, 0.72 / wide)), Vector3.ZERO)
	return made


## The reception counter, 4.2 across: what stands on it has been standing
## on it for years.
static func counter() -> Node3D:
	var made := Node3D.new()
	made.name = "Reception"
	LowPoly.put(made, LowPoly.box(Vector3(4.1, 0.98, 0.84), Color("#F4F7F7")), Vector3(0, 0.52, 0))
	LowPoly.put(made, LowPoly.box(Vector3(4.02, 0.09, 0.8), INK), Vector3(0, 0.045, 0))
	for index in 13:
		LowPoly.put(made, LowPoly.box(Vector3(0.2, 0.86, 0.03), WOOD.lightened(0.06 * (index % 2))), Vector3((index - 6) * 0.31, 0.53, 0.43))
	LowPoly.put(made, LowPoly.box(Vector3(4.14, 0.36, 0.05), TEAL), Vector3(0, 0.62, 0.46))
	LowPoly.put(made, LowPoly.soft_box(Vector3(4.4, 0.08, 1.1), WOOD, 0.03), Vector3(0, 1.055, 0.05))
	LowPoly.put(made, LowPoly.soft_box(Vector3(4.4, 0.05, 0.3), WOOD.lightened(0.12), 0.02), Vector3(0, 1.21, 0.42))
	for x: float in [-1.9, -0.65, 0.65, 1.9]:
		LowPoly.put(made, LowPoly.box(Vector3(0.05, 0.12, 0.2), WOOD_DARK), Vector3(x, 1.135, 0.42))
	var label := LabStation.label3d("RECEPTION", 54, Color.WHITE)
	label.position = Vector3(0, 0.62, 0.49)
	made.add_child(label)
	computer(made, Vector3(-1.1, 1.095, -0.14))
	# The register, open at today, with its pen on a string.
	for side: int in [-1, 1]:
		LowPoly.put(made, LowPoly.box(Vector3(0.27, 0.02, 0.36), PAPER), Vector3(0.1 + 0.137 * side, 1.115, -0.05), Vector3(0, 0, 0.05 * side))
		for line in 5:
			LowPoly.put(made, LowPoly.box(Vector3(0.2, 0.003, 0.008), Color("#8FA7C9")), Vector3(0.1 + 0.137 * side, 1.13, -0.17 + line * 0.06), Vector3(0, 0, 0.05 * side))
	LowPoly.put(made, LowPoly.box(Vector3(0.58, 0.012, 0.4), Color("#8E2F36")), Vector3(0.1, 1.1, -0.05))
	# A telephone, red, and it does ring.
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.24, 0.08, 0.22), Color("#C9473A"), 0.03), Vector3(1.0, 1.135, -0.05), Vector3(0, -0.2, 0))
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.28, 0.05, 0.07), Color("#A93A30"), 0.02), Vector3(1.0, 1.2, -0.09), Vector3(0, -0.2, 0))
	# Files nobody has taken upstairs.
	for index in 5:
		LowPoly.put(made, LowPoly.box(Vector3(0.34, 0.032, 0.25), FILES[index]), Vector3(1.42 + 0.012 * (index % 2), 1.112 + index * 0.034, 0.04), Vector3(0, 0.07 * (index % 3 - 1), 0))
	# A bell, and a card that asks.
	LowPoly.put(made, LowPoly.sphere(0.055, Color("#E2C163"), 8, 4, true), Vector3(0.55, 1.235, 0.44))
	LowPoly.put(made, LowPoly.box(Vector3(0.5, 0.2, 0.02), PAPER), Vector3(-0.35, 1.33, 0.44), Vector3(-0.2, 0, 0))
	var ask := LabStation.label3d("MAY I HELP YOU?\nAGAIN?", 17, TEAL)
	ask.position = Vector3(-0.35, 1.333, 0.453)
	ask.rotation.x = -0.2
	made.add_child(ask)
	LowPoly.put(made, LowPoly.shadow_blob(2.6, Vector2(1.0, 0.36)), Vector3(0, 0, 0.1))
	return made


## A computer on a desk whose worker sits at -z: the screen and the keys
## face them, a sticker and a note face everybody else.
static func computer(parent: Node3D, at: Vector3) -> void:
	var made := Node3D.new()
	LowPoly.put(parent, made, at)
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.52, 0.34, 0.045), Color("#D9E0E0"), 0.015), Vector3(0, 0.255, 0))
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.3, 0.2, 0.05), Color("#C5CFD0"), 0.02), Vector3(0, 0.245, 0.03))
	for index in 4:
		LowPoly.put(made, LowPoly.box(Vector3(0.2, 0.008, 0.004), STEEL_DARK), Vector3(0, 0.3 - index * 0.022, 0.056))
	LowPoly.put(made, LowPoly.box(Vector3(0.075, 0.075, 0.004), Color("#F5D04A")), Vector3(0.2, 0.36, 0.024), Vector3(0, 0, 0.12))
	var screen := LowPoly.box(Vector3(0.46, 0.28, 0.01), Color("#BFE7F0"))
	screen.material_override = LowPoly.glow(Color("#BFE7F0"), 0.6)
	LowPoly.put(made, screen, Vector3(0, 0.255, -0.02))
	LowPoly.put(made, LowPoly.box(Vector3(0.05, 0.1, 0.05), STEEL_DARK), Vector3(0, 0.05, 0.01))
	LowPoly.put(made, LowPoly.box(Vector3(0.2, 0.015, 0.14), STEEL_DARK), Vector3(0, 0.008, 0))
	LowPoly.put(made, LowPoly.box(Vector3(0.4, 0.02, 0.13), Color("#D9E0E0")), Vector3(0, 0.012, -0.24), Vector3(-0.05, 0, 0))


## A working desk on a ward: the nurses' station, or triage. What gets
## knocked over (LooseProp) stands at its two ends, so those stay free.
static func station(wide: float, trim: Color, title: String) -> Node3D:
	var made := Node3D.new()
	LowPoly.put(made, LowPoly.box(Vector3(wide, 0.88, 0.58), Color("#EAF1EF")), Vector3(0, 0.52, 0))
	LowPoly.put(made, LowPoly.box(Vector3(wide - 0.08, 0.1, 0.52), INK), Vector3(0, 0.05, 0))
	var panels := roundi(wide / 0.7)
	for index in panels:
		LowPoly.put(made, LowPoly.box(Vector3(wide / panels - 0.05, 0.46, 0.02), MINT.lightened(0.25)), Vector3(wide * ((index + 0.5) / panels - 0.5), 0.38, 0.295))
	LowPoly.put(made, LowPoly.box(Vector3(wide + 0.02, 0.2, 0.05), trim), Vector3(0, 0.76, 0.31))
	LowPoly.put(made, LowPoly.soft_box(Vector3(wide + 0.12, 0.07, 0.72), Color("#8FB9B3"), 0.025), Vector3(0, 0.98, 0))
	var label := LabStation.label3d(title, 30, Color.WHITE, 0.0036)
	label.position = Vector3(0, 0.76, 0.34)
	made.add_child(label)
	# Everything to the left is a computer, everything to the right is paper.
	# The screen looks at whoever works here; the rest of us get its back.
	var x := -wide * 0.25
	computer(made, Vector3(x, 1.015, -0.02))
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.2, 0.07, 0.18), INK, 0.02), Vector3(x + 0.48, 1.045, 0.02), Vector3(0, -0.2, 0))
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.23, 0.04, 0.06), INK.lightened(0.15), 0.015), Vector3(x + 0.48, 1.1, -0.01), Vector3(0, -0.2, 0))
	# The rack of folders, and the register that is always open.
	var right := wide * 0.18
	LowPoly.put(made, LowPoly.box(Vector3(0.46, 0.03, 0.26), STEEL_DARK), Vector3(right, 1.03, -0.14))
	for index in 6:
		LowPoly.put(made, LowPoly.box(Vector3(0.035, 0.27 + 0.02 * (index % 2), 0.22), FILES[index].lightened(0.08)), Vector3(right - 0.18 + index * 0.072, 1.17, -0.14), Vector3(0, 0, 0.03 * (index % 3 - 1)))
	LowPoly.put(made, LowPoly.box(Vector3(0.4, 0.014, 0.26), PAPER), Vector3(right - 0.06, 1.022, 0.14), Vector3(0, 0.08, 0))
	LowPoly.put(made, LowPoly.box(Vector3(0.012, 0.018, 0.26), Color("#B7C2C2")), Vector3(right - 0.06, 1.024, 0.14), Vector3(0, 0.08, 0))
	LowPoly.put(made, LowPoly.cylinder(0.03, 0.026, 0.09, 7, trim), Vector3(right + 0.3, 1.06, 0.1))
	for pen in 3:
		LowPoly.put(made, LowPoly.box(Vector3(0.009, 0.1, 0.009), [Color("#2C5F9E"), Color("#B3263A"), INK][pen]), Vector3(right + 0.29 + pen * 0.012, 1.13, 0.1), Vector3(0, 0, 0.15 * (1 - pen)))
	return made


## One leaf of a swing door, along z, 1.5 wide, the same from both sides.
static func swing_leaf(door: Node3D, colour: Color, trim: Color) -> void:
	LowPoly.put(door, LowPoly.box(Vector3(0.06, 2.3, 1.5), colour), Vector3(0, 1.15, 0))
	LowPoly.put(door, LowPoly.box(Vector3(0.075, 0.72, 0.5), Color("#F1F5F4")), Vector3(0, 1.62, 0.3))
	LowPoly.put(door, LowPoly.box(Vector3(0.085, 0.64, 0.42), GLASS), Vector3(0, 1.62, 0.3))
	LowPoly.put(door, LowPoly.box(Vector3(0.08, 0.3, 1.44), STEEL.lightened(0.12)), Vector3(0, 0.2, 0))
	LowPoly.put(door, LowPoly.box(Vector3(0.08, 0.34, 0.1), STEEL), Vector3(0, 1.1, 0.62))
	LowPoly.put(door, LowPoly.box(Vector3(0.1, 0.12, 1.7), trim), Vector3(0, 2.36, 0))


## A row of plastic chairs of a kind that is never thrown away: soft seat,
## bent back, two tube legs. Faces +z, middle at the origin.
static func bench(wide: float, colour: Color) -> Node3D:
	var made := Node3D.new()
	var count := maxi(1, roundi(wide / 0.76))
	for index in count:
		var x := wide * ((index + 0.5) / count - 0.5)
		LowPoly.put(made, LowPoly.soft_box(Vector3(wide / count - 0.05, 0.07, 0.5), colour, 0.03), Vector3(x, 0.45, 0))
		LowPoly.put(made, LowPoly.soft_box(Vector3(wide / count - 0.05, 0.48, 0.06), colour.darkened(0.06), 0.03), Vector3(x, 0.74, -0.24), Vector3(-0.1, 0, 0))
	LowPoly.put(made, LowPoly.box(Vector3(wide - 0.1, 0.05, 0.06), STEEL_DARK), Vector3(0, 0.39, -0.05))
	for x: float in [-wide * 0.42, wide * 0.42]:
		LowPoly.put(made, LowPoly.box(Vector3(0.05, 0.4, 0.05), STEEL_DARK), Vector3(x, 0.2, -0.05))
		LowPoly.put(made, LowPoly.box(Vector3(0.06, 0.035, 0.48), STEEL_DARK), Vector3(x, 0.02, -0.02))
	return made


## A low cupboard of patient files along a wall: every colour means
## something, and nobody remembers what.
static func file_shelves(wide: float, seed: int, shelves: int = 2) -> Node3D:
	var made := Node3D.new()
	var high := 0.1 + shelves * 0.42
	LowPoly.put(made, LowPoly.box(Vector3(wide, high, 0.03), WOOD_DARK), Vector3(0, high / 2.0, 0.02))
	for shelf in shelves + 1:
		LowPoly.put(made, LowPoly.box(Vector3(wide, 0.04, 0.34), WOOD), Vector3(0, 0.08 + shelf * 0.42, 0.17))
	for x: float in [-wide / 2.0, wide / 2.0]:
		LowPoly.put(made, LowPoly.box(Vector3(0.04, high, 0.34), WOOD), Vector3(x, high / 2.0, 0.17))
	var rng := SeededRandom.new(seed)
	for shelf in shelves:
		var x := -wide / 2.0 + 0.06
		while x < wide / 2.0 - 0.16:
			# A bundle at a time, so that a wall of files isn't a wall of shapes.
			var thick := 0.1 + rng.next_float() * 0.16
			var tall := 0.27 + rng.next_float() * 0.08
			if rng.next_float() > 0.12:
				var colour: Color = FILES[int(rng.next_float() * FILES.size()) % FILES.size()]
				LowPoly.put(made, LowPoly.box(Vector3(thick - 0.015, tall, 0.24), colour.lightened(0.12)), Vector3(x + thick / 2.0, 0.1 + shelf * 0.42 + tall / 2.0, 0.18))
				LowPoly.put(made, LowPoly.box(Vector3(thick * 0.55, 0.06, 0.006), PAPER), Vector3(x + thick / 2.0, 0.1 + shelf * 0.42 + tall * 0.68, 0.303))
			x += thick
	return made


## The token board: whose turn it is. Its middle is at the origin.
static func token_board(now: String, yours: String) -> Node3D:
	var made := Node3D.new()
	LowPoly.put(made, LowPoly.soft_box(Vector3(1.5, 0.5, 0.08), INK, 0.03), Vector3(0, 0, 0.04))
	LowPoly.put(made, LowPoly.box(Vector3(1.4, 0.4, 0.01), Color("#141E22")), Vector3(0, 0, 0.082))
	for one: Array in [["NOW SERVING", 20, Color("#9FB4B8"), Vector3(-0.36, 0.12, 0.09)], [now, 62, Color("#FF6A4D"), Vector3(-0.36, -0.06, 0.09)],
			["YOUR TOKEN", 20, Color("#9FB4B8"), Vector3(0.36, 0.12, 0.09)], [yours, 62, Color("#FF6A4D"), Vector3(0.36, -0.06, 0.09)]]:
		var label := LabStation.label3d(str(one[0]), int(one[1]), one[2])
		label.position = one[3]
		made.add_child(label)
	return made


## A board of words on a wall, white on a colour or ink on paper. Its
## middle is at the origin. lines: the first one is the heading.
static func board(lines: Array, size: Vector2, colour: Color = TEAL, letters: int = 26) -> Node3D:
	var made := Node3D.new()
	var dark := colour.get_luminance() < 0.55
	LowPoly.put(made, LowPoly.box(Vector3(size.x + 0.06, size.y + 0.06, 0.03), STEEL if dark else WOOD_DARK), Vector3(0, 0, 0.015))
	LowPoly.put(made, LowPoly.box(Vector3(size.x, size.y, 0.012), colour), Vector3(0, 0, 0.034))
	var words := LabStation.label3d("\n".join(PackedStringArray(lines)), letters, Color.WHITE if dark else INK)
	words.position = Vector3(0, 0, 0.044)
	made.add_child(words)
	return made


## A framed portrait of somebody important with a garland round it.
static func founder() -> Node3D:
	var made := Node3D.new()
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.74, 0.94, 0.06), WOOD_DARK, 0.02), Vector3(0, 0, 0.03))
	LowPoly.put(made, LowPoly.box(Vector3(0.6, 0.8, 0.01), Color("#CFC5AC")), Vector3(0, 0, 0.062))
	LowPoly.put(made, LowPoly.box(Vector3(0.4, 0.28, 0.02), Color("#3B4A55")), Vector3(0, -0.25, 0.07))
	LowPoly.put(made, LowPoly.box(Vector3(0.1, 0.16, 0.022), PAPER), Vector3(0, -0.19, 0.071))
	LowPoly.put(made, LowPoly.sphere(0.13, Color("#B98A63"), 9, 6), Vector3(0, 0.03, 0.07), Vector3.ZERO, Vector3(0.9, 1.15, 0.25))
	LowPoly.put(made, LowPoly.sphere(0.14, Color("#D9D7D0"), 9, 4, true), Vector3(0, 0.08, 0.066), Vector3.ZERO, Vector3(0.95, 0.85, 0.26))
	LowPoly.put(made, LowPoly.box(Vector3(0.13, 0.024, 0.02), Color("#D9D7D0")), Vector3(0, -0.035, 0.102))
	for x: float in [-0.05, 0.05]:
		LowPoly.put(made, LowPoly.torus(0.026, 0.034, INK, 8, 3), Vector3(x, 0.04, 0.104), Vector3(PI / 2, 0, 0))
	for bead in 15:
		var t := bead / 14.0 * 2.0 - 1.0
		LowPoly.put(made, LowPoly.box(Vector3(0.07, 0.07, 0.05), Color("#F28C28") if bead % 3 else Color("#F5C141")),
			Vector3(t * 0.4, 0.5 - (1.0 - t * t) * 0.78, 0.1), Vector3(0, 0, 0.8 * bead))
	return made


## A wheelchair, folded into nobody's way.
static func wheelchair(colour: Color = Color("#2C5F9E")) -> Node3D:
	var made := Node3D.new()
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.44, 0.06, 0.44), colour, 0.02), Vector3(0, 0.5, 0))
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.44, 0.44, 0.05), colour, 0.02), Vector3(0, 0.74, -0.22), Vector3(-0.1, 0, 0))
	for side: int in [-1, 1]:
		var x := 0.27 * side
		LowPoly.put(made, LowPoly.torus(0.27, 0.3, INK, 16, 3), Vector3(x, 0.3, -0.08), Vector3(0, 0, PI / 2))
		LowPoly.put(made, LowPoly.torus(0.23, 0.245, STEEL, 12, 3), Vector3(x + 0.03 * side, 0.3, -0.08), Vector3(0, 0, PI / 2))
		for spoke in 3:
			LowPoly.put(made, LowPoly.box(Vector3(0.012, 0.54, 0.014), STEEL), Vector3(x, 0.3, -0.08), Vector3(spoke * PI / 3.0, 0, 0))
		LowPoly.put(made, LowPoly.cylinder(0.08, 0.08, 0.04, 9, INK), Vector3(x * 0.9, 0.08, 0.36), Vector3(0, 0, PI / 2))
		LowPoly.put(made, LowPoly.box(Vector3(0.03, 0.03, 0.4), STEEL_DARK), Vector3(x, 0.7, 0.0))
		LowPoly.put(made, LowPoly.box(Vector3(0.05, 0.03, 0.26), INK), Vector3(x, 0.725, 0.02))
		LowPoly.put(made, LowPoly.box(Vector3(0.03, 0.42, 0.03), STEEL_DARK), Vector3(x * 0.85, 0.32, 0.26), Vector3(-0.3, 0, 0))
		LowPoly.put(made, LowPoly.box(Vector3(0.14, 0.02, 0.18), STEEL_DARK), Vector3(x * 0.5, 0.12, 0.42), Vector3(-0.25, 0, 0))
		LowPoly.put(made, LowPoly.box(Vector3(0.03, 0.03, 0.14), INK), Vector3(0.2 * side, 0.96, -0.31))
	LowPoly.put(made, LowPoly.shadow_blob(0.42, Vector2(0.85, 1.0)), Vector3.ZERO)
	return made


## A vending machine: three shelves of things, and a note.
static func vending() -> Node3D:
	var made := Node3D.new()
	made.name = "Vending"
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.98, 1.95, 0.7), Color("#D9593D"), 0.04), Vector3(0, 0.985, 0))
	LowPoly.put(made, LowPoly.box(Vector3(0.66, 1.3, 0.02), Color("#22343A")), Vector3(-0.12, 1.16, 0.352))
	for row in 4:
		LowPoly.put(made, LowPoly.box(Vector3(0.62, 0.02, 0.05), STEEL), Vector3(-0.12, 0.6 + row * 0.3, 0.37))
		for item in 5:
			# The third row down is all one thing, and nobody buys it.
			if (row * 5 + item * 3) % 7 == 0:
				continue
			var colour: Color = Color("#3E8E5A") if row == 1 else FILES[(row * 2 + item) % FILES.size()]
			LowPoly.put(made, LowPoly.box(Vector3(0.085, 0.17, 0.03), colour.lightened(0.15)), Vector3(-0.36 + item * 0.12, 0.7 + row * 0.3, 0.375))
	LowPoly.put(made, LowPoly.box(Vector3(0.16, 0.3, 0.02), STEEL), Vector3(0.35, 1.3, 0.355))
	LowPoly.put(made, LowPoly.box(Vector3(0.12, 0.05, 0.01), Color("#7BE0A4")), Vector3(0.35, 1.4, 0.367))
	LowPoly.put(made, LowPoly.box(Vector3(0.62, 0.16, 0.02), INK), Vector3(-0.12, 0.34, 0.355))
	LowPoly.put(made, LowPoly.box(Vector3(0.3, 0.2, 0.004), PAPER), Vector3(0.12, 1.02, 0.392), Vector3(0, 0, -0.07))
	var note := LabStation.label3d("TAKES COINS.\nGIVES HOPE.", 13, Color("#B3263A"))
	note.position = Vector3(0.12, 1.02, 0.397)
	note.rotation.z = -0.07
	made.add_child(note)
	LowPoly.put(made, LowPoly.shadow_blob(0.75, Vector2(1.0, 0.7)), Vector3.ZERO)
	return made


## A water cooler with its bottle and a sleeve of cups.
static func cooler() -> Node3D:
	var made := Node3D.new()
	made.name = "Cooler"
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.38, 1.0, 0.38), Color("#EEF2F2"), 0.03), Vector3(0, 0.5, 0))
	LowPoly.put(made, LowPoly.box(Vector3(0.28, 0.24, 0.02), Color("#5B6E76")), Vector3(0, 0.74, 0.186))
	for x: float in [-0.07, 0.07]:
		LowPoly.put(made, LowPoly.box(Vector3(0.035, 0.05, 0.06), Color("#4F8FD0") if x < 0.0 else Color("#C9473A")), Vector3(x, 0.8, 0.21))
	LowPoly.put(made, LowPoly.cylinder(0.15, 0.15, 0.3, 9, Color("#8FD0E8")), Vector3(0, 1.2, 0))
	LowPoly.put(made, LowPoly.cylinder(0.06, 0.15, 0.06, 9, Color("#8FD0E8")), Vector3(0, 1.38, 0))
	LowPoly.put(made, LowPoly.cylinder(0.045, 0.035, 0.34, 7, Color.WHITE), Vector3(0.24, 0.84, 0.05))
	LowPoly.put(made, LowPoly.shadow_blob(0.3), Vector3.ZERO)
	return made


## The skeleton of the skills lab, on his stand, with his badge on.
static func skeleton(badge: String) -> Node3D:
	var made := Node3D.new()
	made.name = "Bones"
	LowPoly.put(made, LowPoly.box(Vector3(0.62, 0.05, 0.08), STEEL_DARK), Vector3(0, 0.03, -0.1))
	LowPoly.put(made, LowPoly.box(Vector3(0.08, 0.05, 0.62), STEEL_DARK), Vector3(0, 0.03, -0.1))
	LowPoly.put(made, LowPoly.box(Vector3(0.035, 1.72, 0.035), STEEL_DARK), Vector3(0, 0.88, -0.12))
	# The head: the jaw hangs a little, as if he had just heard the news.
	LowPoly.put(made, LowPoly.sphere(0.115, BONE, 10, 7), Vector3(0, 1.66, 0.0), Vector3.ZERO, Vector3(0.92, 1.05, 1.08))
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.12, 0.08, 0.1), BONE, 0.02), Vector3(0, 1.565, 0.045))
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.105, 0.035, 0.09), BONE.darkened(0.06), 0.012), Vector3(0, 1.505, 0.04), Vector3(0.2, 0, 0))
	for x: float in [-0.043, 0.043]:
		LowPoly.put(made, LowPoly.sphere(0.03, INK, 7, 4), Vector3(x, 1.655, 0.1), Vector3.ZERO, Vector3(1.0, 1.1, 0.5))
	LowPoly.put(made, LowPoly.box(Vector3(0.022, 0.035, 0.01), INK), Vector3(0, 1.605, 0.115), Vector3(0, 0, PI / 4))
	LowPoly.put(made, LowPoly.box(Vector3(0.09, 0.012, 0.006), INK), Vector3(0, 1.548, 0.097))
	# Spine, ribs, collar bones and hips.
	for bone in 9:
		LowPoly.put(made, LowPoly.box(Vector3(0.05, 0.05, 0.05), BONE.darkened(0.05 * (bone % 2))), Vector3(0, 1.44 - bone * 0.062, -0.03))
	for rib in 5:
		var wide := [0.13, 0.155, 0.165, 0.16, 0.14][rib] as float
		LowPoly.put(made, LowPoly.torus(wide - 0.018, wide, BONE, 12, 3), Vector3(0, 1.36 - rib * 0.055, 0.03), Vector3(0.18, 0, 0), Vector3(1.0, 1.0, 0.72))
	LowPoly.put(made, LowPoly.box(Vector3(0.035, 0.2, 0.016), BONE), Vector3(0, 1.28, 0.135), Vector3(-0.12, 0, 0))
	LowPoly.put(made, LowPoly.box(Vector3(0.34, 0.022, 0.026), BONE), Vector3(0, 1.43, 0.03))
	LowPoly.put(made, LowPoly.torus(0.085, 0.125, BONE, 10, 4), Vector3(0, 0.9, 0.0), Vector3(0.5, 0, 0), Vector3(1.15, 1.6, 0.8))
	for side: int in [-1, 1]:
		_bone(made, Vector3(0.18 * side, 1.42, 0.02), Vector3(0.21 * side, 1.14, 0.0), 0.028)
		_bone(made, Vector3(0.21 * side, 1.13, 0.0), Vector3(0.2 * side, 0.87, 0.06), 0.024)
		LowPoly.put(made, LowPoly.box(Vector3(0.05, 0.12, 0.02), BONE), Vector3(0.2 * side, 0.8, 0.075), Vector3(-0.1, 0, 0.06 * side))
		_bone(made, Vector3(0.1 * side, 0.86, 0.0), Vector3(0.095 * side, 0.48, 0.02), 0.036)
		LowPoly.put(made, LowPoly.box(Vector3(0.055, 0.05, 0.05), BONE.darkened(0.06)), Vector3(0.095 * side, 0.47, 0.03))
		_bone(made, Vector3(0.095 * side, 0.45, 0.02), Vector3(0.095 * side, 0.12, 0.0), 0.03)
		LowPoly.put(made, LowPoly.box(Vector3(0.065, 0.035, 0.18), BONE), Vector3(0.095 * side, 0.1, 0.05))
	var card := LowPoly.joint(made, "Badge", Vector3(0.0, 1.13, 0.175))
	LowPoly.put(card, LowPoly.box(Vector3(0.21, 0.13, 0.008), PAPER), Vector3.ZERO)
	LowPoly.put(card, LowPoly.box(Vector3(0.21, 0.03, 0.01), TEAL), Vector3(0, 0.05, 0.001))
	var words := LabStation.label3d(badge, 10, INK)
	words.position = Vector3(0, -0.014, 0.006)
	card.add_child(words)
	LowPoly.put(made, LowPoly.shadow_blob(0.34), Vector3.ZERO)
	return made


static func _bone(parent: Node3D, from: Vector3, to: Vector3, thick: float) -> void:
	var way := to - from
	var shaft := LowPoly.box(Vector3(thick, way.length(), thick), BONE)
	shaft.transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())), (from + to) / 2.0)
	parent.add_child(shaft)


## Open shelves of plastic organs, in the order they come out.
static func organ_shelves() -> Node3D:
	var made := Node3D.new()
	made.name = "Shelf"
	LowPoly.put(made, LowPoly.box(Vector3(1.6, 1.86, 0.03), WOOD.lightened(0.2)), Vector3(0, 0.95, -0.19))
	for x: float in [-0.8, 0.8]:
		LowPoly.put(made, LowPoly.box(Vector3(0.05, 1.9, 0.42), WOOD), Vector3(x, 0.95, 0))
	for shelf in 5:
		LowPoly.put(made, LowPoly.box(Vector3(1.6, 0.045, 0.42), WOOD), Vector3(0, 0.06 + shelf * 0.45, 0))
	var stand := func(at: Vector3) -> void:
		LowPoly.put(made, LowPoly.cylinder(0.07, 0.09, 0.03, 8, INK), at + Vector3(0, 0.015, 0))
		LowPoly.put(made, LowPoly.box(Vector3(0.016, 0.07, 0.016), STEEL), at + Vector3(0, 0.06, 0))
	# Top: a heart, lungs, a brain.
	var y := 1.43
	stand.call(Vector3(-0.5, y, 0.05))
	LowPoly.put(made, LowPoly.sphere(0.085, Color("#C2413B"), 8, 6), Vector3(-0.5, y + 0.17, 0.05), Vector3(0, 0, 0.35), Vector3(0.95, 1.2, 0.85))
	LowPoly.put(made, LowPoly.cylinder(0.022, 0.026, 0.09, 6, Color("#5B7FB5")), Vector3(-0.48, y + 0.28, 0.05), Vector3(0, 0, -0.3))
	LowPoly.put(made, LowPoly.cylinder(0.024, 0.028, 0.08, 6, Color("#E07A66")), Vector3(-0.53, y + 0.275, 0.05), Vector3(0, 0, 0.25))
	stand.call(Vector3(0.0, y, 0.05))
	for side: int in [-1, 1]:
		LowPoly.put(made, LowPoly.sphere(0.08, Color("#E8A0A0"), 8, 6), Vector3(0.075 * side, y + 0.18, 0.05), Vector3(0, 0, 0.12 * side), Vector3(0.75, 1.45, 0.8))
	LowPoly.put(made, LowPoly.cylinder(0.018, 0.018, 0.12, 6, BONE), Vector3(0, y + 0.29, 0.05))
	stand.call(Vector3(0.5, y, 0.05))
	for side: int in [-1, 1]:
		LowPoly.put(made, LowPoly.sphere(0.09, Color("#E3B7A8"), 8, 6), Vector3(0.5 + 0.04 * side, y + 0.16, 0.05), Vector3.ZERO, Vector3(0.62, 0.8, 1.05))
	# A jaw, a kidney cut in half, a knee.
	y = 0.98
	LowPoly.put(made, LowPoly.torus(0.05, 0.085, Color("#E58F8F"), 10, 4), Vector3(-0.5, y + 0.05, 0.05), Vector3.ZERO, Vector3(1.0, 1.4, 1.2))
	for tooth in 5:
		var angle := -0.9 + tooth * 0.45
		LowPoly.put(made, LowPoly.box(Vector3(0.022, 0.035, 0.014), PAPER), Vector3(-0.5 + sin(angle) * 0.068, y + 0.095, 0.05 + cos(angle) * 0.082), Vector3(0, angle, 0))
	stand.call(Vector3(0.0, y, 0.05))
	LowPoly.put(made, LowPoly.sphere(0.09, Color("#A24B4B"), 8, 6), Vector3(0, y + 0.17, 0.05), Vector3(0, 0, 0.3), Vector3(0.75, 1.15, 0.6))
	LowPoly.put(made, LowPoly.sphere(0.05, Color("#F0C987"), 7, 5), Vector3(0.02, y + 0.17, 0.09), Vector3(0, 0, 0.3), Vector3(0.75, 1.15, 0.5))
	_bone(made, Vector3(0.5, y + 0.02, 0.05), Vector3(0.5, y + 0.15, 0.05), 0.045)
	_bone(made, Vector3(0.5, y + 0.19, 0.05), Vector3(0.53, y + 0.33, 0.0), 0.05)
	LowPoly.put(made, LowPoly.sphere(0.035, BONE.darkened(0.08), 7, 5), Vector3(0.5, y + 0.17, 0.09))
	# Boxes of gloves, and boxes of things with labels.
	for index in 6:
		var row := int(index / 3.0)
		var at := Vector3(-0.52 + (index % 3) * 0.5, 0.53 - row * 0.45, 0.02)
		LowPoly.put(made, LowPoly.box(Vector3(0.36, 0.2 + 0.05 * (index % 2), 0.28), FILES[(index + 2) % FILES.size()].lightened(0.3)), at + Vector3(0, 0.1 + 0.025 * (index % 2), 0))
		LowPoly.put(made, LowPoly.box(Vector3(0.2, 0.08, 0.006), PAPER), at + Vector3(0, 0.12, 0.143))
	LowPoly.put(made, LowPoly.shadow_blob(0.9, Vector2(1.0, 0.34)), Vector3.ZERO)
	return made


## A tall cupboard with glass doors, a thing behind each pane.
static func glass_cupboard() -> Node3D:
	var made := Node3D.new()
	made.name = "Cupboard"
	LowPoly.put(made, LowPoly.box(Vector3(1.5, 2.0, 0.42), Color("#E6ECEA")), Vector3(0, 1.0, 0))
	for side: int in [-1, 1]:
		LowPoly.put(made, LowPoly.box(Vector3(0.66, 1.16, 0.012), Color("#A9CBD0")), Vector3(0.36 * side, 1.34, 0.212))
		LowPoly.put(made, LowPoly.box(Vector3(0.68, 0.58, 0.012), Color("#D6E0DD")), Vector3(0.36 * side, 0.38, 0.212))
		for row in 3:
			LowPoly.put(made, LowPoly.box(Vector3(0.62, 0.02, 0.012), STEEL), Vector3(0.36 * side, 0.92 + row * 0.38, 0.216))
			for item in 3:
				var tall := 0.14 + 0.05 * ((item + row) % 3)
				LowPoly.put(made, LowPoly.box(Vector3(0.12, tall, 0.012), FILES[(item + row * 2 + 3 * int(side > 0)) % FILES.size()].lightened(0.35)),
					Vector3(0.36 * side - 0.18 + item * 0.18, 0.93 + row * 0.38 + tall / 2.0, 0.22))
		LowPoly.put(made, LowPoly.box(Vector3(0.025, 0.2, 0.03), STEEL_DARK), Vector3(0.06 * side, 1.2, 0.225))
		LowPoly.put(made, LowPoly.box(Vector3(0.025, 0.12, 0.03), STEEL_DARK), Vector3(0.06 * side, 0.52, 0.225))
	LowPoly.put(made, LowPoly.shadow_blob(0.86, Vector2(1.0, 0.4)), Vector3.ZERO)
	return made


## A monitor on a wall arm. Its screen (WallMonitor) shows nothing until
## there is somebody to show.
static func monitor() -> Node3D:
	var made := Node3D.new()
	LowPoly.put(made, LowPoly.box(Vector3(0.1, 0.16, 0.03), STEEL_DARK), Vector3(0, 0, 0.015))
	LowPoly.put(made, LowPoly.box(Vector3(0.05, 0.05, 0.16), STEEL_DARK), Vector3(0, 0, 0.1))
	var head := LowPoly.joint(made, "Head", Vector3(0, 0, 0.2), Vector3(0.12, 0, 0))
	LowPoly.put(head, LowPoly.soft_box(Vector3(0.56, 0.4, 0.07), Color("#E8EEEE"), 0.02), Vector3.ZERO)
	LowPoly.put(head, LowPoly.box(Vector3(0.5, 0.31, 0.01), INK), Vector3(0, 0.02, 0.034))
	for index in 4:
		LowPoly.put(head, LowPoly.box(Vector3(0.035, 0.016, 0.01), [Color("#D9593D"), STEEL, STEEL, TEAL][index]), Vector3(-0.12 + index * 0.08, -0.168, 0.036))
	var screen := MeshInstance3D.new()
	screen.name = "Screen"
	var flat := QuadMesh.new()
	flat.size = Vector2(0.47, 0.28)
	screen.mesh = flat
	var light := ShaderMaterial.new()
	light.shader = preload("res://game/world/wall_monitor.gdshader")
	screen.material_override = light
	screen.position = Vector3(0, 0.02, 0.041)
	head.add_child(screen)
	return made


## The monitor watches somebody (their vitals), or nobody ({}).
static func watch(monitor_: Node3D, vitals: Dictionary) -> void:
	var light := (monitor_.get_node("Head/Screen") as MeshInstance3D).material_override as ShaderMaterial
	light.set_shader_parameter("someone", 0.0 if vitals.is_empty() else 1.0)
	if not vitals.is_empty():
		light.set_shader_parameter("pulse", float(vitals.get("pulse", 80)))
		light.set_shader_parameter("breaths", float(vitals.get("breaths", 16)))


## The crash trolley: five red drawers, the machine that shocks on top, a
## board for under the back, and an oxygen cylinder on the side.
static func crash_trolley() -> Node3D:
	var made := Node3D.new()
	var red := Color("#C0392B")
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.72, 0.8, 0.5), red, 0.02), Vector3(0, 0.55, 0))
	for index in 5:
		LowPoly.put(made, LowPoly.box(Vector3(0.64, 0.115 if index < 4 else 0.2, 0.012), red.lightened(0.14)), Vector3(0, 0.88 - index * 0.135 - (0.04 if index == 4 else 0.0), 0.252))
		LowPoly.put(made, LowPoly.box(Vector3(0.24, 0.02, 0.02), STEEL), Vector3(0, 0.9 - index * 0.135, 0.264))
	LowPoly.put(made, LowPoly.box(Vector3(0.78, 0.03, 0.56), STEEL.lightened(0.2)), Vector3(0, 0.965, 0))
	for x: float in [-0.3, 0.3]:
		for z: float in [-0.19, 0.19]:
			LowPoly.put(made, LowPoly.cylinder(0.055, 0.055, 0.04, 8, INK), Vector3(x, 0.055, z), Vector3(0, 0, PI / 2))
	# The machine, its paddles and its small green line.
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.36, 0.26, 0.28), Color("#F0C23C"), 0.025), Vector3(-0.14, 1.11, -0.03))
	LowPoly.put(made, LowPoly.box(Vector3(0.18, 0.12, 0.01), INK), Vector3(-0.19, 1.14, 0.112))
	LowPoly.put(made, LowPoly.box(Vector3(0.15, 0.008, 0.012), Color("#54E085")), Vector3(-0.19, 1.14, 0.114))
	for x: float in [-0.055, 0.005]:
		LowPoly.put(made, LowPoly.box(Vector3(0.045, 0.16, 0.06), INK), Vector3(x, 1.12, 0.12))
	LowPoly.put(made, LowPoly.box(Vector3(0.2, 0.07, 0.26), Color("#4E8FC7")), Vector3(0.22, 1.015, 0))
	LowPoly.put(made, LowPoly.box(Vector3(0.6, 0.8, 0.02), WOOD), Vector3(0, 0.66, -0.262))
	LowPoly.put(made, LowPoly.cylinder(0.065, 0.065, 0.56, 8, INK), Vector3(0.44, 0.48, 0.02))
	LowPoly.put(made, LowPoly.cylinder(0.02, 0.065, 0.07, 8, Color.WHITE), Vector3(0.44, 0.795, 0.02))
	return made


## Three boxes of gloves over a yellow bin for needles, on a wall.
static func gloves_and_sharps() -> Node3D:
	var made := Node3D.new()
	for index in 3:
		var y := 0.34 - index * 0.13
		LowPoly.put(made, LowPoly.box(Vector3(0.25, 0.12, 0.09), [Color("#6FA8D6"), Color("#EDEFF2"), Color("#8E78C2")][index]), Vector3(0, y, 0.05))
		LowPoly.put(made, LowPoly.box(Vector3(0.12, 0.05, 0.01), INK), Vector3(0, y, 0.096))
		LowPoly.put(made, LowPoly.box(Vector3(0.07, 0.05, 0.03), [Color("#A9CDEB"), Color.WHITE, Color("#BCA9E2")][index]), Vector3(0.01, y - 0.015, 0.105))
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.22, 0.24, 0.14), Color("#F5D04A"), 0.015), Vector3(0, -0.13, 0.075))
	LowPoly.put(made, LowPoly.box(Vector3(0.23, 0.05, 0.15), Color("#D9593D")), Vector3(0, -0.01, 0.075))
	return made


## An anatomy chart: the body in its layers, and a line for each part.
static func anatomy_chart() -> Node3D:
	var made := Node3D.new()
	LowPoly.put(made, LowPoly.box(Vector3(0.84, 1.14, 0.012), PAPER), Vector3(0, 0, 0.012))
	for y: float in [-0.57, 0.57]:
		LowPoly.put(made, LowPoly.box(Vector3(0.9, 0.035, 0.035), WOOD_DARK), Vector3(0, y, 0.018))
	var skin := Color("#E9B79C")
	var at := Vector3(-0.08, 0, 0.022)
	LowPoly.put(made, LowPoly.sphere(0.062, skin, 9, 5), at + Vector3(0, 0.39, 0), Vector3.ZERO, Vector3(0.9, 1.1, 0.1))
	for part: Array in [[Vector3(0, 0.15, 0), Vector2(0.2, 0.36)], [Vector3(-0.135, 0.13, 0), Vector2(0.05, 0.36)], [Vector3(0.135, 0.13, 0), Vector2(0.05, 0.36)],
			[Vector3(-0.055, -0.24, 0), Vector2(0.075, 0.42)], [Vector3(0.055, -0.24, 0), Vector2(0.075, 0.42)], [Vector3(0, 0.33, 0), Vector2(0.05, 0.05)]]:
		var size: Vector2 = part[1]
		LowPoly.put(made, LowPoly.box(Vector3(size.x, size.y, 0.008), skin), at + (part[0] as Vector3))
	for part: Array in [[Vector3(-0.045, 0.24, 0.006), Vector2(0.06, 0.12), "#D98A8A"], [Vector3(0.045, 0.24, 0.006), Vector2(0.06, 0.12), "#D98A8A"],
			[Vector3(0.012, 0.22, 0.009), Vector2(0.05, 0.06), "#B8322F"], [Vector3(-0.03, 0.135, 0.006), Vector2(0.11, 0.055), "#8E4A3A"],
			[Vector3(0, 0.05, 0.006), Vector2(0.13, 0.1), "#E8A98F"], [Vector3(-0.045, 0.0, 0.009), Vector2(0.02, 0.04), "#C2413B"]]:
		var size: Vector2 = part[1]
		LowPoly.put(made, LowPoly.box(Vector3(size.x, size.y, 0.006), Color(str(part[2]))), at + (part[0] as Vector3))
	for line in 7:
		var y := 0.38 - line * 0.12
		LowPoly.put(made, LowPoly.box(Vector3(0.12, 0.005, 0.003), INK), Vector3(0.14, y, 0.024))
		LowPoly.put(made, LowPoly.box(Vector3(0.14 - 0.03 * (line % 3), 0.02, 0.003), Color("#7B8A90")), Vector3(0.29, y, 0.024))
	return made


## Lines on the floor for people to follow, corner by corner, flat in the
## parent's own space (x and z).
static func floor_line(parent: Node3D, corners: Array, colour: Color, wide: float = 0.1) -> void:
	for index in range(1, corners.size()):
		var a: Vector2 = corners[index - 1]
		var b: Vector2 = corners[index]
		var size := Vector3(absf(b.x - a.x) + wide, 0.006, absf(b.y - a.y) + wide)
		LowPoly.put(parent, LowPoly.box(size, colour), Vector3((a.x + b.x) / 2.0, 0.008, (a.y + b.y) / 2.0))

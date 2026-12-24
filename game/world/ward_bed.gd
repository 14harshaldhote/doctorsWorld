class_name WardBed
extends LabStation
## A bed on the surgical ward (or the trolley in the admissions bay): the
## bed, a curtain rail, a locker and a visitor's chair, and the patient in
## it. The patient is a person from the ward, laid down on their back or
## sat on the edge by lay_down() and sit_up().
##
## For an examination the station frames the part of the body being
## examined, and spot_point() turns a case's spot ("at": [joint, x, y, z],
## a point in that joint's own space) into a place on the patient's body,
## so the buttons follow them as they breathe.

const FRAME := Color("#C9D6DA")
const SHEET := Color("#F4F7F7")
const BLANKET := Color("#9CC7D9")
const MATTRESS_TOP := 0.69
## Where a lying patient's feet are, and how high their back sits.
const LIE_AT := Vector3(0, MATTRESS_TOP + 0.12, 0.95)
## How long somebody grown-up lies there.
const PERSON := 1.66
const SIT_AT := Vector3(0.36, 0.2, 0.15)
## Places round a turned bed (see turned), where the doctor and the family
## have changed sides, and where somebody sits on its edge.
const TURNED := {
	"side": Vector3(-0.84, 0, -0.1), "other": Vector3(0.8, 0, -0.45), "chair": Vector3(0.92, 0, 0.15),
	"foot": Vector3(-0.2, 0, 1.5), "head": Vector3(0.8, 0, -0.95), "top": Vector3(-0.15, 0, -1.5),
}
const SIT_TURNED := Vector3(-0.22, 0.2, 0.12)

var label := ""
var trolley := false
## A trolley's drip pole at the head end (off for the trolley run, where it
## would stand in front of the doctor's eyes).
var with_pole := true
## True while the doctor is at this bed with their own eyes (InsideRound).
## They stand on the patient's right then, as doctors do, and everybody
## else has the other side.
var turned := false
var patient: AvatarRig
## The curtain on its rail, which hangs from the ceiling: on a real table
## there is no ceiling, and it stays behind (TableView.leave_out_the_shell).
var curtain: Node3D
var _blanket_flat: Node3D
var _blanket_up: Node3D
var _blanket_legs: Node3D
var _left: Node3D


func _init(bed_id: String = "bed1", bed_label: String = "Bed 1", is_trolley: bool = false) -> void:
	id = bed_id
	name = bed_id.to_pascal_case()
	label = bed_label
	trolley = is_trolley
	spot = Vector3(0.9, 0, 0.2)
	trainer_spot = Vector3(-0.85, 0, -0.15)
	tag_point = Vector3(0.0, 1.2, 0.9)
	if trolley:
		footprints = [Rect2(-0.4, -1.0, 0.8, 2.0)]
	else:
		footprints = [Rect2(-0.55, -1.1, 1.1, 2.2), Rect2(0.58, -0.98, 0.5, 0.46)]
	frame_for("belly")


func _build() -> void:
	var width := 0.95 if not trolley else 0.7
	_blanket_flat = furniture(self, width, trolley)
	_blanket_up = LowPoly.put(self, cover(width, 0.02), Vector3(0, MATTRESS_TOP, 0))
	_blanket_up.visible = false
	# Folded down to the knees, for examining a lying patient's belly.
	_blanket_legs = LowPoly.put(self, cover(width, 0.41), Vector3(0, MATTRESS_TOP, 0))
	_blanket_legs.visible = false
	if trolley:
		# Side rails and a drip pole.
		for side: float in [-1.0, 1.0]:
			LowPoly.put(self, LowPoly.box(Vector3(0.02, 0.12, 1.4), STEEL), Vector3(side * 0.36, 0.78, 0.1))
		if with_pole:
			LowPoly.put(self, LowPoly.cylinder(0.012, 0.012, 1.3, 6, STEEL), Vector3(-0.32, 1.25, -0.9))
			LowPoly.put(self, LowPoly.box(Vector3(0.1, 0.18, 0.04), Color("#E8F4F8")), Vector3(-0.27, 1.8, -0.9))
		return
	# A curtain rail with the curtain pulled back, a locker and a chair.
	curtain = LowPoly.joint(self, "Curtain", Vector3(-1.15, 0, 0))
	LowPoly.put(curtain, LowPoly.pleats(0.56, 2.3, 7, 0.11, Color("#BFE3E8")), Vector3(0, 2.6, -0.82))
	LowPoly.put(curtain, LowPoly.pleats(0.56, 0.16, 7, 0.116, Color("#7FC4CC")), Vector3(0, 0.46, -0.82))
	LowPoly.put(curtain, LowPoly.box(Vector3(0.04, 0.04, 2.4), STEEL_DARK), Vector3(0, 2.62, 0.0))
	cupboard(self, Vector3(0.82, 0, -0.75))
	var chair := LowPoly.joint(self, "Chair", Vector3(-0.95, 0, 0.75), Vector3(0, PI / 2, 0))
	LowPoly.put(chair, LowPoly.box(Vector3(0.46, 0.06, 0.46), Color("#5FB7A6")), Vector3(0, 0.45, 0))
	LowPoly.put(chair, LowPoly.box(Vector3(0.46, 0.5, 0.06), Color("#5FB7A6")), Vector3(0, 0.72, -0.21))
	for x: float in [-0.19, 0.19]:
		for z: float in [-0.19, 0.19]:
			LowPoly.put(chair, LowPoly.box(Vector3(0.03, 0.44, 0.03), STEEL_DARK), Vector3(x, 0.22, z))
	var number := label3d(label.to_upper(), 34, TEAL, 0.004)
	number.position = Vector3(0, 1.2, -1.04)
	add_child(number)
	bedhead(self)


## A blanket over somebody lying down, from z on to the foot of the bed: it
## lies on the hips, the two legs and the feet, and hangs over the sides.
## Its first strip is the sheet, turned back.
static func cover(wide: float, from: float) -> MeshInstance3D:
	var half := wide / 2.0
	# How high it lies over the hips, the thighs, the knees, the shins, the feet.
	var lengths: Array[float] = [0.02, 0.2, 0.41, 0.6, 0.76, 0.86, 0.98, 1.03]
	var over: Array[float] = [0.27, 0.27, 0.235, 0.235, 0.22, 0.3, 0.305, 0.12]
	var rows: Array[float] = [from, from + 0.09]
	for z in lengths:
		if z > from + 0.13:
			rows.append(z)
	var across: Array[float] = [-1.0, -1.0, -0.8, -0.56, -0.27, 0.0, 0.27, 0.56, 0.8, 1.0, 1.0]
	var points: Array[PackedVector3Array] = []
	for row in rows.size():
		var z := rows[row]
		var part := 0
		while part < lengths.size() - 2 and z > lengths[part + 1]:
			part += 1
		var high := lerpf(over[part], over[part + 1], clampf(inverse_lerp(lengths[part], lengths[part + 1], z), 0.0, 1.0))
		var line := PackedVector3Array()
		for column in across.size():
			var x := across[column] * half
			var far := absf(across[column])
			var y := high
			if column in [0, across.size() - 1]:
				y = -0.1 - 0.02 * ((row * 3 + column) % 3)
				x *= 1.03
			elif far > 0.9:
				y = 0.045
			elif far > 0.7:
				y = high * 0.5
			elif far > 0.5:
				# The arms lie beside the hips with the hands beside the thighs, and
				# two shoes are wider than two shins.
				y = high * (0.92 if z < 0.35 else (1.06 if z < 0.5 else (0.97 if z > 0.8 else 0.82)))
			elif far < 0.1 and z > 0.45 and z < 0.8:
				# Between the legs.
				y = high * 0.8
			line.append(Vector3(x, y + 0.006 * (((row * 5 + column * 7) % 3) - 1), z))
		points.append(line)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for row in points.size() - 1:
		tool.set_color(SHEET if row == 0 else BLANKET)
		for column in across.size() - 1:
			var a := points[row][column]
			var b := points[row][column + 1]
			var c := points[row + 1][column + 1]
			var d := points[row + 1][column]
			for corner: Vector3 in [a, b, c, a, c, d]:
				tool.add_vertex(corner)
	# The foot end hangs down too.
	var last := points[-1]
	for column in across.size() - 1:
		var a := last[column]
		var b := last[column + 1]
		for corner: Vector3 in [a, b, Vector3(b.x, -0.1, b.z + 0.012), a, Vector3(b.x, -0.1, b.z + 0.012), Vector3(a.x, -0.1, a.z + 0.012)]:
			tool.add_vertex(corner)
	tool.generate_normals()
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	made.material_override = LowPoly.painted_material(true)
	return made


## The bed itself: its frame on wheels, the mattress and pillow, head and
## foot, and the flat blanket, which it returns (Day 3's ward has them too).
static func furniture(parent: Node3D, width: float, trolley: bool) -> MeshInstance3D:
	LowPoly.put(parent, LowPoly.box(Vector3(width - 0.04, 0.05, 1.98), FRAME if not trolley else STEEL), Vector3(0, 0.525, 0))
	for side: float in [-1.0, 1.0]:
		LowPoly.put(parent, LowPoly.box(Vector3(0.035, 0.07, 2.0), STEEL if not trolley else STEEL_DARK), Vector3(side * (width / 2.0 - 0.018), 0.5, 0))
	LowPoly.put(parent, LowPoly.soft_box(Vector3(width - 0.05, 0.15, 1.94), SHEET, 0.03), Vector3(0, 0.62, 0))
	LowPoly.put(parent, LowPoly.soft_box(Vector3(0.6, 0.12, 0.38), Color.WHITE, 0.045), Vector3(0, 0.745, -0.72), Vector3(0.08, 0, 0))
	var flat := LowPoly.put(parent, LowPoly.soft_box(Vector3(width - 0.03, 0.04, 1.2), BLANKET, 0.016), Vector3(0, 0.7, 0.32))
	# It hangs over both sides, with the sheet turned over at the top.
	for side: float in [-1.0, 1.0]:
		LowPoly.put(flat, LowPoly.box(Vector3(0.014, 0.17, 1.17), BLANKET.darkened(0.06)), Vector3(side * (width / 2.0 - 0.014), -0.09, 0), Vector3(0, 0, side * 0.05))
	LowPoly.put(flat, LowPoly.box(Vector3(width - 0.02, 0.046, 0.17), Color.WHITE), Vector3(0, 0.002, -0.54))
	if not trolley:
		# The head: two posts with a panel between them, and a lower one at the
		# foot with the chart on it.
		for end: Array in [[-1.0, 0.72, 0.76], [1.0, 0.42, 0.62]]:
			var z := float(end[0]) * 1.0
			LowPoly.put(parent, LowPoly.box(Vector3(0.88, float(end[1]) - 0.12, 0.04), Color("#DCE7E6")), Vector3(0, float(end[2]), z))
			LowPoly.put(parent, LowPoly.box(Vector3(0.84, 0.045, 0.046), TEAL), Vector3(0, float(end[2]) + float(end[1]) / 2.0 - 0.12, z))
			for side: float in [-1.0, 1.0]:
				LowPoly.put(parent, LowPoly.cylinder(0.022, 0.022, float(end[1]) + 0.3, 6, STEEL), Vector3(side * 0.46, float(end[2]) - 0.13, z))
		LowPoly.put(parent, LowPoly.box(Vector3(0.24, 0.3, 0.012), Color("#F4F7F7")), Vector3(0.12, 0.64, 1.03), Vector3(-0.06, 0, 0))
		LowPoly.put(parent, LowPoly.box(Vector3(0.1, 0.03, 0.02), STEEL_DARK), Vector3(0.12, 0.79, 1.03))
	for x: float in [-width * 0.44, width * 0.44]:
		for z: float in [-0.9, 0.9]:
			LowPoly.put(parent, LowPoly.box(Vector3(0.034, 0.44, 0.034), STEEL_DARK), Vector3(x, 0.26, z))
			LowPoly.put(parent, LowPoly.cylinder(0.05, 0.05, 0.03, 6, Color("#2B2B2B")), Vector3(x, 0.05, z), Vector3(0, 0, PI / 2))
	LowPoly.put(parent, LowPoly.shadow_blob(1.0, Vector2(0.55, 1.0)), Vector3.ZERO)
	return flat


## The cupboard beside every bed.
static func cupboard(parent: Node3D, at: Vector3, jug: bool = true) -> Node3D:
	var locker := LowPoly.joint(parent, "Locker", at)
	LowPoly.put(locker, LowPoly.box(Vector3(0.45, 0.62, 0.42), Color("#E2C7A4")), Vector3(0, 0.37, 0))
	LowPoly.put(locker, LowPoly.box(Vector3(0.49, 0.03, 0.46), Color("#CFAF87")), Vector3(0, 0.695, 0))
	LowPoly.put(locker, LowPoly.box(Vector3(0.39, 0.06, 0.36), STEEL_DARK), Vector3(0, 0.03, 0))
	LowPoly.put(locker, LowPoly.box(Vector3(0.4, 0.13, 0.012), Color("#EBD5B6")), Vector3(0, 0.595, 0.212))
	LowPoly.put(locker, LowPoly.box(Vector3(0.4, 0.4, 0.012), Color("#EBD5B6")), Vector3(0, 0.3, 0.212))
	LowPoly.put(locker, LowPoly.box(Vector3(0.1, 0.014, 0.02), STEEL_DARK), Vector3(0, 0.6, 0.224))
	LowPoly.put(locker, LowPoly.box(Vector3(0.014, 0.1, 0.02), STEEL_DARK), Vector3(0.15, 0.34, 0.224))
	if jug:
		# The steel jug with its glass upside down, as everywhere.
		LowPoly.put(locker, LowPoly.cylinder(0.042, 0.055, 0.15, 7, STEEL), Vector3(0.08, 0.785, 0.02))
		LowPoly.put(locker, LowPoly.box(Vector3(0.012, 0.09, 0.03), STEEL), Vector3(0.14, 0.79, 0.02))
		LowPoly.put(locker, LowPoly.cylinder(0.026, 0.033, 0.075, 6, Color("#BFE7F0")), Vector3(-0.06, 0.748, 0.07))
	return locker


## The panel on the wall over every bed: oxygen and suction, sockets, the
## call button on its cord, and a lamp to read by.
static func bedhead(parent: Node3D) -> void:
	var panel := LowPoly.joint(parent, "Bedhead", Vector3(0, 1.46, -1.06))
	LowPoly.put(panel, LowPoly.soft_box(Vector3(1.5, 0.17, 0.05), Color("#F4F7F7"), 0.014), Vector3.ZERO)
	LowPoly.put(panel, LowPoly.box(Vector3(1.46, 0.022, 0.054), TEAL), Vector3(0, -0.06, 0))
	for outlet: Array in [[-0.6, Color("#FFFFFF")], [-0.47, Color("#F5D04A")]]:
		LowPoly.put(panel, LowPoly.box(Vector3(0.066, 0.066, 0.014), STEEL_DARK), Vector3(float(outlet[0]), 0.018, 0.026))
		LowPoly.put(panel, LowPoly.cylinder(0.025, 0.025, 0.032, 6, outlet[1]), Vector3(float(outlet[0]), 0.018, 0.028), Vector3(PI / 2, 0, 0))
	# The oxygen's flow meter, with its little bottle.
	LowPoly.put(panel, LowPoly.box(Vector3(0.024, 0.13, 0.024), Color("#CFE9F2")), Vector3(-0.6, 0.09, 0.055))
	LowPoly.put(panel, LowPoly.cylinder(0.03, 0.026, 0.07, 6, Color("#9FD6EA")), Vector3(-0.6, -0.05, 0.055))
	for index in 3:
		LowPoly.put(panel, LowPoly.box(Vector3(0.062, 0.062, 0.008), Color("#D5DEDE")), Vector3(-0.28 + index * 0.085, 0.018, 0.027))
		LowPoly.put(panel, LowPoly.box(Vector3(0.026, 0.012, 0.01), Color("#6B7C80")), Vector3(-0.28 + index * 0.085, 0.018, 0.028))
	LowPoly.put(panel, LowPoly.box(Vector3(0.05, 0.06, 0.012), Color("#D9593D")), Vector3(0.2, 0.018, 0.028))
	LowPoly.put(panel, LowPoly.box(Vector3(0.008, 0.34, 0.008), Color("#F4F7F7").darkened(0.12)), Vector3(0.2, -0.17, 0.034), Vector3(0, 0, 0.12))
	LowPoly.put(panel, LowPoly.box(Vector3(0.026, 0.05, 0.024), Color("#D9593D")), Vector3(0.22, -0.35, 0.036))
	LowPoly.put(panel, LowPoly.box(Vector3(0.016, 0.24, 0.016), STEEL_DARK), Vector3(0.6, 0.12, 0.09), Vector3(0.7, 0, 0))
	LowPoly.put(panel, LowPoly.cylinder(0.03, 0.06, 0.08, 6, TEAL), Vector3(0.6, 0.2, 0.19), Vector3(0.5, 0, 0))


## What somebody who walked off in the night left behind: the drip, still
## running onto the floor, and a pair of slippers, side by side.
func leave_behind(on: bool) -> void:
	if _left != null:
		remove_child(_left)
		_left.queue_free()
		_left = null
	if not on:
		return
	_left = LowPoly.joint(self, "LeftBehind", Vector3.ZERO)
	LowPoly.put(_left, LowPoly.cylinder(0.013, 0.013, 1.75, 6, STEEL), Vector3(0.72, 0.9, -0.3))
	for turn in 3:
		LowPoly.put(_left, LowPoly.box(Vector3(0.44, 0.02, 0.03), STEEL_DARK), Vector3(0.72, 0.03, -0.3), Vector3(0, turn * PI / 3.0, 0))
	LowPoly.put(_left, LowPoly.box(Vector3(0.2, 0.02, 0.02), STEEL), Vector3(0.72, 1.77, -0.3))
	LowPoly.put(_left, LowPoly.box(Vector3(0.11, 0.2, 0.045), Color("#E8F4F8")), Vector3(0.64, 1.64, -0.3))
	LowPoly.put(_left, LowPoly.box(Vector3(0.1, 0.07, 0.047), Color("#BFE0EC")), Vector3(0.64, 1.575, -0.3))
	LowPoly.put(_left, LowPoly.cylinder(0.005, 0.005, 1.5, 5, Color("#DDEFF5")), Vector3(0.66, 0.8, -0.24), Vector3(0.03, 0, 0.02))
	LowPoly.put(_left, LowPoly.cylinder(0.2, 0.2, 0.006, 14, Color("#A9CFDC")), Vector3(0.7, 0.006, -0.12), Vector3.ZERO, Vector3(1.0, 1.0, 0.7))
	for side: float in [-0.065, 0.065]:
		LowPoly.put(_left, LowPoly.box(Vector3(0.095, 0.022, 0.25), Color("#5F3D2A")), Vector3(0.72 + side, 0.014, 0.62))
		LowPoly.put(_left, LowPoly.box(Vector3(0.097, 0.035, 0.06), Color("#2F4B8E")), Vector3(0.72 + side, 0.04, 0.68))


## Where a visitor sits beside the bed (on the far side from the doctor).
func chair_point() -> Vector3:
	return at(TURNED["chair"] if turned else Vector3(-0.95, 0, 0.75))


## The way somebody on that chair faces.
func chair_facing() -> float:
	return rotation.y + (-PI / 2 if turned else PI / 2)


## Places around the bed: "side" (the doctor's spot), "other" (across the
## bed), "chair" (the visitor's chair), "foot" (standing at the foot) and
## "head" (by the pillow, on the doctor's side).
func mark(which: String) -> Vector3:
	if turned:
		return at(TURNED.get(which, TURNED["side"]))
	match which:
		"other":
			return at(trainer_spot)
		"chair":
			return chair_point()
		"foot":
			return at(Vector3(0.25, 0, 1.45))
		"head":
			return at(Vector3(0.85, 0, -0.6))
		"top":
			return at(Vector3(0.15, 0, -1.5))
	return at(spot)


## Where the patient's head is, for people to look at.
func pillow_point() -> Vector3:
	return at(Vector3(0, 0.95, -0.6))

## Lays a person on their back in this bed, head on the pillow.
func lay_down(rig: AvatarRig) -> void:
	patient = rig
	rig.sitting = false
	rig.lying = true
	rig.moving = 0.0
	# A child's head is on the pillow too; their feet end sooner.
	rig.position = at(LIE_AT - Vector3(0, 0.12 * (1.0 - rig.scale.y), PERSON * (1.0 - rig.scale.y)))
	rig.rotation = Vector3(-PI / 2, rotation.y, 0)
	_blanket_flat.visible = false
	_blanket_up.visible = true
	_blanket_legs.visible = false


## Folds the blanket down to the knees (true) or back up (false).
func uncover(on: bool) -> void:
	if patient == null or not patient.lying:
		return
	_blanket_up.visible = not on
	_blanket_legs.visible = on


## Sits a person on the edge of this bed, facing the doctor's side.
func sit_up(rig: AvatarRig) -> void:
	patient = rig
	rig.lying = false
	rig.sitting = true
	rig.moving = 0.0
	rig.position = at(SIT_TURNED if turned else SIT_AT)
	rig.rotation = Vector3(0, rotation.y + (-PI / 2 if turned else PI / 2), 0)
	_blanket_flat.visible = true
	_blanket_up.visible = false
	_blanket_legs.visible = false


## The bed is empty again (the person is placed elsewhere by the ward).
func clear() -> void:
	if patient != null:
		patient.lying = false
		patient.sitting = false
		patient.rotation = Vector3(0, patient.rotation.y, 0)
	patient = null
	_blanket_flat.visible = true
	_blanket_up.visible = false
	_blanket_legs.visible = false


## Frames the close-up for an examination of the belly, a wrist or a whole
## injured body ("trauma"), or a bedside talk ("talk").
func frame_for(body: String) -> void:
	match body:
		"talk":
			# A patient sitting on the edge of the bed, face to face.
			close_from = Vector3(2.3, 1.45, 0.25)
			close_at = Vector3(0.36, 1.0, 0.15)
			close_fov = 48.0
			close_offset = 0.0
		"wrist":
			# Sitting on the edge, the right forearm held out to the doctor,
			# seen from beside that arm so it runs across the screen.
			close_from = Vector3(0.8, 2.05, -1.5)
			close_at = Vector3(0.55, 1.0, -0.1)
			close_fov = 36.0
			close_offset = -0.12
		"trauma":
			close_from = Vector3(0.95, 2.3, 0.3)
			# Looking a little higher and wider keeps the head clear of the
			# monitor in the corner.
			close_at = Vector3(0.2, 0.86, -0.05)
			close_fov = 55.0
			close_offset = -0.25
		_:
			close_from = Vector3(0.75, 2.15, 0.05)
			close_at = Vector3(0.2, 0.7, -0.2)
			close_fov = 46.0
			# The patient sits right of centre, clear of the notes card.
			close_offset = -0.3


## A case spot's place on the patient: "at" is [joint, x, y, z], a point in
## that joint's own space. null when there is no patient or no such joint.
func spot_point(entry: Dictionary) -> Variant:
	if patient == null:
		return null
	var where: Variant = entry.get("at", [])
	if typeof(where) != TYPE_ARRAY or (where as Array).size() < 4:
		return null
	var parts := where as Array
	var joint := patient.joint(str(parts[0]))
	if joint == null or not joint.is_inside_tree():
		return null
	return joint.global_transform * Vector3(float(parts[1]), float(parts[2]), float(parts[3]))

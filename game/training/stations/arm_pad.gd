class_name ArmPad
extends LabStation
## IV line: a plastic practice arm on a table, with three veins to choose
## from and a cannula. The needle tilts to the angle being set, goes in on
## the chosen vein, wanders while the player steadies it, and its chamber
## flashes red while the tip sits in the vein.

const ARM_HEIGHT := 0.862
const ARM_RADIUS := 0.048
const WRIST_X := -0.3
const ELBOW_X := 0.18
const VEIN := Color("#5C79B4")
## The rubber it is made of: nobody's skin, on purpose.
const SKIN := Color("#D9B08C")
## How far the needle visibly moves per millimetre the tip wanders (exaggerated).
const DRIFT_SCALE := 0.004

var _veins := {}
var _needle: Node3D
var _chamber: MeshInstance3D
var _rest := Vector3(0.36, 0.812, 0.2)


func _init() -> void:
	id = "iv"
	name = "ArmPad"
	spot = Vector3(0, 0, 0.82)
	trainer_spot = Vector3(0.62, 0, -0.62)
	close_from = Vector3(-0.02, 1.4, 0.6)
	close_at = Vector3(-0.04, 0.87, -0.04)
	close_fov = 42.0
	close_offset = 0.0
	tag_point = Vector3(0, 1.3, 0)
	footprints = [Rect2(-0.66, -0.42, 1.32, 0.74)]


func _build() -> void:
	var desk := LowPoly.joint(self, "Table", Vector3(0, 0, -0.05))
	table(desk, Vector3(1.24, 0.8, 0.66))
	LowPoly.put(self, LowPoly.box(Vector3(0.94, 0.008, 0.38), Color("#3E8E7A")), Vector3(-0.05, 0.804, 0.02))
	LowPoly.put(self, LowPoly.box(Vector3(0.9, 0.0085, 0.34), Color("#4B9C87")), Vector3(-0.05, 0.8045, 0.02))
	var arm := LowPoly.joint(self, "Arm", Vector3(0, ARM_HEIGHT, 0))
	# Wrist, the thick of the forearm, elbow, and what there is of the rest.
	var cuts: Array = []
	for cut: Array in [[-0.06, 0.66, 0.82], [0.0, 0.85, 0.98], [0.2, 0.9, 1.05], [0.45, 0.9625, 1.28], [0.7, 1.025, 1.42], [0.88, 1.07, 1.32],
			[1.0, 1.1, 1.24], [1.14, 1.12, 1.3], [1.38, 1.2, 1.36], [1.6, 1.22, 1.3]]:
		cuts.append([slot_x(float(cut[0])), 0.0, ARM_RADIUS * float(cut[1]), ARM_RADIUS * float(cut[2])])
	LowPoly.put(arm, LowPoly.limb(cuts, 14, SKIN), Vector3.ZERO)
	# A foam rest under it, and the end where it was never attached to anybody.
	LowPoly.put(arm, LowPoly.soft_box(Vector3(0.16, 0.03, 0.17), Color("#5B7FB5"), 0.01), Vector3(-0.2, -0.045, 0))
	LowPoly.put(arm, LowPoly.soft_box(Vector3(0.2, 0.016, 0.17), Color("#5B7FB5"), 0.006), Vector3(0.24, -0.05, 0))
	LowPoly.put(arm, LowPoly.cylinder(ARM_RADIUS * 1.3, ARM_RADIUS * 1.3, 0.018, 14, STEEL_DARK), Vector3(slot_x(1.6) + 0.004, 0, 0), Vector3(0, 0, PI / 2))
	LowPoly.put(arm, LowPoly.cylinder(0.012, 0.012, 0.03, 8, Color("#C0392B")), Vector3(slot_x(1.6) + 0.022, 0.012, 0), Vector3(0, 0, PI / 2))
	_build_hand(arm)
	# A blue tourniquet above the elbow, with its loose end.
	LowPoly.put(arm, LowPoly.cylinder(ARM_RADIUS * 1.4, ARM_RADIUS * 1.4, 0.022, 14, Color("#4FA0D8")), Vector3(ELBOW_X + 0.08, 0, 0), Vector3(0, 0, PI / 2), Vector3(0.86, 1.0, 1.0))
	LowPoly.put(arm, LowPoly.soft_box(Vector3(0.034, 0.018, 0.03), Color("#3A86BC"), 0.006), Vector3(ELBOW_X + 0.08, ARM_RADIUS * 1.2, 0.01))
	LowPoly.put(arm, LowPoly.box(Vector3(0.02, 0.004, 0.08), Color("#4FA0D8")), Vector3(ELBOW_X + 0.084, ARM_RADIUS * 1.2 - 0.005, 0.05), Vector3(0.5, 0.2, 0))
	_build_table_top()
	for which: String in IvTask.VEINS:
		var vein := LowPoly.joint(self, "Vein" + which.capitalize(), Vector3.ZERO)
		var strip := LowPoly.ribbon(_vein_shape(which), _vein_width(which), VEIN)
		LowPoly.put(vein, strip, Vector3.ZERO, Vector3(-PI / 2, 0, 0))
		_veins[which] = vein
	_place_veins({"wrist": 0.12, "forearm": 0.45, "thin": 0.8})
	_build_needle()


## The hand, palm down: a palm with knuckles, four fingers in two bends, a
## thumb, and nails, because somebody at the factory cared.
func _build_hand(arm: Node3D) -> void:
	var hand := LowPoly.joint(arm, "Hand", Vector3(WRIST_X - 0.06, -0.012, 0))
	LowPoly.put(hand, LowPoly.limb([[-0.058, -0.002, 0.011, 0.041], [-0.05, 0.0, 0.016, 0.044], [-0.02, 0.001, 0.019, 0.046], [0.02, 0.003, 0.022, 0.041], [0.045, 0.006, 0.026, 0.034]], 12, SKIN), Vector3.ZERO)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for finger in 4:
		var z := -0.0315 + finger * 0.021
		var long: float = [0.034, 0.041, 0.044, 0.038][finger]
		var spread := (z) * 1.6
		LowPoly.finger_into(tool, Transform3D(Basis(Vector3.UP, -spread) * Basis(Vector3.BACK, -PI / 2 + 0.12), Vector3(-0.054 - long * 0.45, -0.002, z * 1.03)), Vector3(0.0185, long + 0.012, 0.0195), 0.92)
		LowPoly.finger_into(tool, Transform3D(Basis(Vector3.UP, -spread) * Basis(Vector3.BACK, -PI / 2 + 0.5), Vector3(-0.054 - long * 1.24, -0.0105, z * 1.12)), Vector3(0.0168, long * 0.86, 0.0176), 0.82)
		LowPoly.put(hand, LowPoly.box(Vector3(0.0105, 0.0022, 0.0105), SKIN.lightened(0.45)), Vector3(-0.054 - long * 1.5, -0.0085, z * 1.15), Vector3(0, -spread, 0.5))
		LowPoly.put(hand, LowPoly.box(Vector3(0.006, 0.0012, 0.011), SKIN.darkened(0.12)), Vector3(-0.054 - long * 0.86, 0.0055, z * 1.07), Vector3(0, -spread, 0.25))
	LowPoly.finger_into(tool, Transform3D(Basis(Vector3.UP, 0.75) * Basis(Vector3.BACK, -PI / 2 + 0.1), Vector3(-0.012, -0.006, 0.054)), Vector3(0.021, 0.052, 0.022), 0.9)
	LowPoly.finger_into(tool, Transform3D(Basis(Vector3.UP, 0.35) * Basis(Vector3.BACK, -PI / 2 + 0.2), Vector3(-0.043, -0.01, 0.076)), Vector3(0.018, 0.036, 0.02), 0.8)
	tool.generate_normals()
	var fingers := MeshInstance3D.new()
	fingers.mesh = tool.commit()
	fingers.material_override = LowPoly.material(SKIN)
	hand.add_child(fingers)


## What lies around it: a steel dish of swabs, tape, wipes, and its card.
func _build_table_top() -> void:
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.19, 0.018, 0.12), STEEL, 0.008), Vector3(-0.34, 0.818, 0.2))
	LowPoly.put(self, LowPoly.box(Vector3(0.165, 0.004, 0.095), STEEL.lightened(0.25)), Vector3(-0.34, 0.828, 0.2))
	for index in 3:
		LowPoly.put(self, LowPoly.sphere(0.015, WHITE, 6, 4), Vector3(-0.39 + index * 0.03, 0.838, 0.19 + 0.014 * (index % 2)))
	LowPoly.put(self, LowPoly.box(Vector3(0.05, 0.006, 0.05), Color("#9FC6E3")), Vector3(-0.29, 0.833, 0.2), Vector3(0, 0.3, 0))
	LowPoly.put(self, LowPoly.torus(0.012, 0.03, Color("#EDEFF2"), 12, 4), Vector3(-0.18, 0.818, 0.21))
	LowPoly.put(self, LowPoly.box(Vector3(0.135, 0.004, 0.09), Color("#FBFAF5")), Vector3(0.0, 0.811, 0.15), Vector3(0, 0.05, 0))
	var card := label3d("ARM 3\nPLEASE DO NOT\nSHAKE HANDS", 20, Color("#127C80"), 0.0008)
	card.position = Vector3(0.0, 0.8145, 0.15)
	card.rotation = Vector3(-PI / 2, 0.05, 0)
	add_child(card)


func _vein_shape(which: String) -> PackedVector2Array:
	var points := PackedVector2Array()
	match which:
		"forearm":
			for index in 7:
				var x := -0.07 + index * 0.0233
				points.append(Vector2(x, 0.003 * sin(index * 0.6)))
		"thin":
			for index in 13:
				var x := -0.06 + index * 0.01
				points.append(Vector2(x, 0.009 * sin(index * 1.3)))
		_:
			for index in 6:
				var x := -0.03 + index * 0.012
				points.append(Vector2(x, 0.008 * sin(index * 0.9 + 0.5)))
	return points


func _vein_width(which: String) -> float:
	return {"forearm": 0.013, "thin": 0.0045, "wrist": 0.009}.get(which, 0.008)


func _place_veins(slots: Dictionary) -> void:
	for which: String in _veins:
		var slot := float(slots.get(which, 0.5))
		(_veins[which] as Node3D).position = Vector3(slot_x(slot), ARM_HEIGHT + ARM_RADIUS * lerpf(0.85, 1.1, slot) + 0.0012, 0)
		# The arm gets thicker towards the elbow, and its veins with it.
		(_veins[which] as Node3D).rotation.z = atan(ARM_RADIUS * 0.25 / (ELBOW_X - WRIST_X))


## Where along the arm a slot is: 0 at the wrist, 1 at the elbow.
static func slot_x(slot: float) -> float:
	return lerpf(WRIST_X, ELBOW_X, slot)


func _build_needle() -> void:
	_needle = LowPoly.joint(self, "Needle", _rest)
	var steel := LowPoly.cylinder(0.0016, 0.0016, 0.04, 5, STEEL)
	LowPoly.put(_needle, steel, Vector3(-0.02, 0, 0), Vector3(0, 0, PI / 2))
	var body := LowPoly.cylinder(0.0065, 0.0065, 0.05, 7, Color("#EEF4F4"))
	LowPoly.put(_needle, body, Vector3(-0.065, 0, 0), Vector3(0, 0, PI / 2))
	_chamber = LowPoly.cylinder(0.0072, 0.0072, 0.016, 7, Color("#F7F7F2"))
	LowPoly.put(_needle, _chamber, Vector3(-0.098, 0, 0), Vector3(0, 0, PI / 2))
	LowPoly.put(_needle, LowPoly.box(Vector3(0.022, 0.003, 0.05), Color("#F48FB1")), Vector3(-0.046, -0.003, 0))
	LowPoly.put(_needle, LowPoly.cylinder(0.005, 0.005, 0.012, 7, Color("#F48FB1")), Vector3(-0.112, 0, 0), Vector3(0, 0, PI / 2))


## The point on the arm that stands for a vein, in the lab.
func vein_point(which: String) -> Vector3:
	var vein: Node3D = _veins.get(which)
	return at(vein.position) if vein != null else at(Vector3.ZERO)


## The vein drawn nearest a screen point, or "".
func vein_at(camera: Camera3D, screen_point: Vector2) -> String:
	var points := {}
	for which: String in _veins:
		points[which] = vein_point(which)
	return nearest_on_screen(camera, screen_point, points, UiKit.px(42))


func reset_task(task: TrainingTask) -> void:
	var iv := task as IvTask
	if iv != null:
		_place_veins(iv.slots)
	_needle.position = _rest
	_needle.rotation = Vector3.ZERO
	set_colour(_chamber, Color("#F7F7F2"))


func show_task(task: TrainingTask, delta: float) -> void:
	var iv := task as IvTask
	if iv == null:
		return
	var goal := _rest
	var tilt := 0.0
	if iv.phase != "vein":
		var vein_at_point: Vector3 = (_veins[iv.vein] as Node3D).position
		tilt = deg_to_rad(iv.angle)
		match iv.phase:
			"angle":
				goal = vein_at_point + Vector3(-0.03, 0.014, 0)
			_:
				goal = vein_at_point + Vector3(0, -0.003, 0) \
					+ Vector3(iv.offset.x, 0, iv.offset.y) * DRIFT_SCALE
	_needle.position = _needle.position.lerp(goal, minf(1.0, delta * 10.0))
	_needle.rotation = Vector3(0, 0, -tilt)
	var flashback := iv.phase in ["steady", "done"] and iv.is_inside()
	set_colour(_chamber, Color("#C0392B") if flashback else Color("#F7F7F2"))

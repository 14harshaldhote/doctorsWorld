class_name CprSpot
extends LabStation
## Where an arrest happens (stage 29, physics): set down at the patient's
## chest, wherever they ended up (the floor by the benches, a trolley). The
## camera kneels beside them and looks down through the doctor's eyes at
## two gloved hands on the chest; the hands sink as the chest does, the
## chest squashes, the pads go on, and the shock jolts the body (Ragdoll).
##
## Local space: the chest at the origin, +z towards where the doctor
## kneels (and the camera), y up.

const GLOVE := Color("#E7D3A2")
const SLEEVE := Color("#E8EEEE")
const PAD := Color("#F4F7F7")
## How far the hands move per centimetre of chest, made bigger than life so
## the push shows on a phone.
const HANDS_PER_CM := 0.014

var ragdoll: Ragdoll
var _hands: Node3D
var _pads: Node3D
var _jolt_clock := 0.0


func _init() -> void:
	id = "cpr"
	# Kneeling at the side, eyes about a metre over the floor, looking down
	# at the hands on the breastbone with the face in the picture.
	close_from = Vector3(0, 0.98, 0.78)
	close_at = Vector3(0, -0.02, -0.08)
	close_fov = 50.0
	close_offset = 0.32
	footprints = []
	tag_point = Vector3(0, 0.8, 0)


func _build() -> void:
	_hands = Node3D.new()
	_hands.name = "Hands"
	add_child(_hands)
	# Heel of one hand on the breastbone, the other laced over it.
	LowPoly.put(_hands, LowPoly.box(Vector3(0.1, 0.035, 0.12), GLOVE, "Palm"), Vector3(0, 0.03, 0))
	LowPoly.put(_hands, LowPoly.box(Vector3(0.1, 0.035, 0.12), GLOVE, "Over"), Vector3(0.006, 0.062, 0.008),
		Vector3(0, 0.5, 0))
	# The doctor's own arms, straight, from the shoulders (just under and
	# either side of the eyes) down to the hands: they come in from the
	# bottom of the picture, the way your own arms do.
	for side: int in [-1, 1]:
		var wrist := Vector3(0.035 * side, 0.07, 0.04)
		var shoulder := close_from + Vector3(0.19 * side, -0.32, -0.12)
		_hands.add_child(_limb(wrist, wrist.lerp(shoulder, 0.14), 0.03, GLOVE, "Wrist"))
		_hands.add_child(_limb(wrist.lerp(shoulder, 0.12), shoulder, 0.048, SLEEVE, "Sleeve"))
	_pads = Node3D.new()
	_pads.name = "Pads"
	_pads.visible = false
	add_child(_pads)
	# One under the right collarbone, one on the left side, below the armpit.
	LowPoly.put(_pads, LowPoly.box(Vector3(0.1, 0.006, 0.13), PAD), Vector3(-0.09, 0.004, -0.1))
	LowPoly.put(_pads, LowPoly.box(Vector3(0.1, 0.006, 0.13), PAD), Vector3(0.13, 0.004, 0.06), Vector3(0, 0.4, 0))


## A cylinder from one point to another (in the hands' space).
func _limb(from: Vector3, to: Vector3, radius: float, colour: Color, part_name: String) -> MeshInstance3D:
	var length := from.distance_to(to)
	var made := LowPoly.cylinder(radius, radius * 0.9, length, 8, colour, part_name)
	var up := (to - from).normalized()
	var across := up.cross(Vector3.RIGHT)
	if across.length() < 0.01:
		across = up.cross(Vector3.FORWARD)
	across = across.normalized()
	made.transform = Transform3D(Basis(up.cross(across).normalized(), up, across), (from + to) / 2.0)
	return made


## Kneels beside a body: the chest, and the side the doctor kneels on.
func place_at(chest: Vector3, towards_doctor: Vector3) -> void:
	var side := Vector3(towards_doctor.x, 0.0, towards_doctor.z)
	side = side.normalized() if side.length() > 0.01 else Vector3(0, 0, 1)
	var right := Vector3.UP.cross(side).normalized()
	transform = Transform3D(Basis(right, Vector3.UP, side), chest)


## Kneels beside a limp body, on the side given (from the room: the one
## with floor to kneel on).
func kneel_by(doll: Ragdoll, side: Vector3) -> void:
	ragdoll = doll
	place_at(doll.chest_point(), side)


func reset_task(_task: TrainingTask) -> void:
	_hands.position = Vector3.ZERO
	_hands.visible = true
	_pads.visible = false
	_jolt_clock = 0.0


func show_task(task: TrainingTask, delta: float) -> void:
	var cpr := task as CprTask
	if cpr == null:
		return
	_pads.visible = cpr.pads_on
	var depth := cpr.chest.depth
	_hands.position = Vector3(0, -depth * HANDS_PER_CM, 0)
	if ragdoll != null and is_instance_valid(ragdoll):
		ragdoll.squash = depth / 7.0
		if cpr.jolt:
			cpr.jolt = false
			_jolt_clock = 1.4
			ragdoll.squash = 0.0
			ragdoll.jolt()
			Sfx.play(self, "shock")
		if _jolt_clock > 0.0:
			_jolt_clock -= delta
			_hands.visible = false
			if _jolt_clock <= 0.0 or (_jolt_clock < 0.9 and ragdoll.settled()):
				_jolt_clock = 0.0
				ragdoll.freeze(true)
				# The chest may have moved: kneel by it again.
				transform.origin = ragdoll.chest_point()
				_hands.visible = true
	elif cpr.jolt:
		cpr.jolt = false
		Sfx.play(self, "shock")

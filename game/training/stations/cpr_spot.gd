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
var _limbs: Array = []
## In a real room the hands are on the chest while the eyes are this near
## it (standing up counts) and turned to it within this many radians.
const ARMS_REACH := 1.8
const ARMS_SEEN := 0.85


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
		for part: Array in [[0.0, 0.14, 0.03, GLOVE, "Wrist"], [0.12, 1.0, 0.048, SLEEVE, "Sleeve"]]:
			var made := _limb(part[2], part[3], part[4])
			_hands.add_child(made)
			_limbs.append([made, side, part[0], part[1]])
	arms_from(usual_eyes())
	_pads = Node3D.new()
	_pads.name = "Pads"
	_pads.visible = false
	add_child(_pads)
	# One under the right collarbone, one on the left side, below the armpit.
	LowPoly.put(_pads, LowPoly.box(Vector3(0.1, 0.006, 0.13), PAD), Vector3(-0.09, 0.004, -0.1))
	LowPoly.put(_pads, LowPoly.box(Vector3(0.1, 0.006, 0.13), PAD), Vector3(0.13, 0.004, 0.06), Vector3(0, 0.4, 0))


## Where the doctor's eyes are in the usual shot, kneeling at the chest.
func usual_eyes() -> Transform3D:
	return Transform3D(Basis.IDENTITY, close_from).looking_at(close_at)


## A piece of an arm, a metre long until arms_from() puts it in place.
func _limb(radius: float, colour: Color, part_name: String) -> MeshInstance3D:
	return LowPoly.cylinder(radius, radius * 0.9, 1.0, 8, colour, part_name)


## The arms come from the shoulders of whoever's eyes these are (in this
## spot's own space): the usual ones, or a phone's in a real room.
## Somebody who has walked off, or looks elsewhere, has taken them along.
func arms_from(eyes: Transform3D) -> void:
	var to_chest := -eyes.origin
	var here := to_chest.length() < ARMS_REACH and (-eyes.basis.z).angle_to(to_chest) < ARMS_SEEN
	for part in _hands.get_children():
		(part as Node3D).visible = here
	var flat := Vector3(eyes.basis.x.x, 0, eyes.basis.x.z)
	var right := flat.normalized() if flat.length() > 0.01 else Vector3.RIGHT
	for limb: Array in _limbs:
		var side := int(limb[1])
		var wrist := Vector3(0.035 * side, 0.07, 0.04)
		var shoulder := eyes.origin + right * 0.19 * side + Vector3(0, -0.32, 0) + Vector3.UP.cross(right) * 0.12
		var from := wrist.lerp(shoulder, limb[2])
		var to := wrist.lerp(shoulder, limb[3])
		var up := (to - from).normalized()
		var across := up.cross(Vector3.RIGHT)
		if across.length() < 0.01:
			across = up.cross(Vector3.FORWARD)
		across = across.normalized()
		(limb[0] as Node3D).transform = Transform3D(Basis(up.cross(across).normalized(), up * from.distance_to(to), across), (from + to) / 2.0)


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

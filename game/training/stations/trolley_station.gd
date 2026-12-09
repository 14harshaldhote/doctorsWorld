class_name TrolleyStation
extends LabStation
## The trolley on a trolley run (stage 30, physics), and the doctor's eyes
## behind it: a casualty trolley with the patient on it, feet first, and two
## gloved hands on the push bar at the head end. TrolleyCorridor moves it up
## the corridor as the run goes (TrolleyTask); the camera rides with it,
## looking over the patient down the corridor.
##
## Local space: the trolley's middle at the origin, +z the way it's going
## (the patient's feet), y up.

const GLOVE := Color("#E7D3A2")
const SLEEVE := Color("#E8EEEE")
## Where the doctor's eyes are, behind the head end.
const EYES := Vector3(0, 1.74, -1.95)

var bed: WardBed
var patient: AvatarRig
var _hands: Node3D
var _clock := 0.0


func _init() -> void:
	id = "run"
	close_from = EYES
	close_at = Vector3(0, 0.98, 4.6)
	close_fov = 62.0
	close_offset = 0.0
	footprints = []
	tag_point = Vector3(0, 1.4, 0)


func _build() -> void:
	# The bed's own head is at -z and its feet at +z, as here.
	bed = WardBed.new("run_trolley", "", true)
	bed.with_pole = false
	add_child(bed)
	# A push bar across the head end, and the doctor's hands on it.
	LowPoly.put(self, LowPoly.cylinder(0.016, 0.016, 0.62, 6, STEEL), Vector3(0, 0.95, -1.06), Vector3(0, 0, PI / 2))
	for side: float in [-1.0, 1.0]:
		LowPoly.put(self, LowPoly.cylinder(0.014, 0.014, 0.3, 6, STEEL), Vector3(side * 0.31, 0.82, -1.06))
	_hands = Node3D.new()
	_hands.name = "Hands"
	add_child(_hands)
	for side: int in [-1, 1]:
		var grip := Vector3(0.2 * side, 0.97, -1.08)
		var shoulder := EYES + Vector3(0.21 * side, -0.34, 0.1)
		LowPoly.put(_hands, LowPoly.box(Vector3(0.09, 0.05, 0.11), GLOVE, "Hand"), grip + Vector3(0, 0.02, -0.02))
		_hands.add_child(_limb(grip, grip.lerp(shoulder, 0.16), 0.03, GLOVE, "Wrist"))
		_hands.add_child(_limb(grip.lerp(shoulder, 0.14), shoulder, 0.05, SLEEVE, "Sleeve"))


## A local position in the ward's space: the trolley rides inside the
## corridor, which sits far below the ward.
func at(local: Vector3) -> Vector3:
	var corridor := get_parent() as Node3D
	if corridor == null:
		return transform * local
	return corridor.transform * (transform * local)


## Lays the patient on the trolley (a body built for the run).
func lay(rig: AvatarRig) -> void:
	if patient != null and is_instance_valid(patient) and patient != rig:
		patient.queue_free()
	patient = rig
	if rig.get_parent() != bed:
		if rig.get_parent() != null:
			rig.get_parent().remove_child(rig)
		bed.add_child(rig)
	bed.lay_down(rig)
	# lay_down places by the room; on the moving trolley the body rides in
	# the bed's own space.
	rig.position = WardBed.LIE_AT
	rig.rotation = Vector3(-PI / 2, 0, 0)


func clear() -> void:
	if patient != null and is_instance_valid(patient):
		patient.queue_free()
	patient = null
	bed.patient = null


func reset_task(_task: TrainingTask) -> void:
	_clock = 0.0


## The camera's place: the doctor running behind the trolley, with a small
## bob in their step (none with reduced motion).
func show_task(task: TrainingTask, delta: float) -> void:
	var run := task as TrolleyTask
	if run == null:
		return
	var corridor := get_parent() as TrolleyCorridor
	if corridor != null:
		corridor.show_run(run, delta)
	var speed := run.velocity.length()
	_clock += delta * (2.0 + speed * 1.6)
	var bob := 0.0 if GameSettings.current.reduce_motion else sin(_clock * 2.0) * minf(speed, 4.0) * 0.008
	close_from = EYES + Vector3(0, bob, 0)
	_hands.position = Vector3(0, bob * 0.5, 0)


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

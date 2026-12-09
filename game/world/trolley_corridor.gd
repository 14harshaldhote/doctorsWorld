class_name TrolleyCorridor
extends Node3D
## The corridor from casualty to the lifts, for a trolley run (stage 30,
## physics). Built far below the ward (Ward.CORRIDOR_AT) and shown only
## during a run: terrazzo floor, walls painted green to waist height and
## cream above, tube lights, doors to X-ray, the lab and the pharmacy, two
## pairs of swing doors, and the lift at the far end with a STOP box
## painted in front of it.
##
## TrolleyTask decides everything; this only shows it. A point (x, y) of the
## run is (x, 0, -y) here: the doctor runs along -z, with +x on their right.
## Priya runs at the doctor's shoulder, out of the picture: she's the voice
## in the box at the bottom. The people of the run get bodies when it
## starts (start()); each frame
## show_run() puts the trolley, the people, the wheelchair and the doors
## where the run says, and makes what was bumped react: a drip stand or the
## wet floor sign falls for real (LooseProp), a person rubs their arm, and
## someone hit hard goes down (Ragdoll).

const FLOOR := Color("#D8D5CC")
const FLOOR_DOT := Color("#B9B4A8")
const WALL_LOW := Color("#9CC9B8")
const WALL_HIGH := Color("#F1ECDD")
const SKIRT := Color("#5E8F7E")
const CEILING := Color("#F4F4EF")
const DOOR := Color("#7FA7B5")
const DOOR_FRAME := Color("#4F6E78")
const STEEL := Color("#C7D3D6")
const STEEL_DARK := Color("#8FA1A6")
const STOP_PAINT := Color("#F2C230")
const WET := Color("#9DB8C8", 0.55)
const HEIGHT := 3.0
## The rooms off the corridor, on the left (-) and right (+), with where
## along it their doors are.
const ROOMS := [["X-RAY", -1, 4.5], ["PATHOLOGY LAB", 1, 8.5], ["BLOOD BANK", -1, 17.5], ["PHARMACY", 1, 21.0],
	["MEDICINE OPD", -1, 25.0], ["RECORDS", 1, 33.5], ["CT SCAN", -1, 37.0], ["DIETARY", 1, 40.5]]
const POSTERS := [["HAND HYGIENE\nSAVES LIVES", 1, 11.0], ["NO SPITTING.\nYES, YOU.", -1, 15.0],
	["SILENCE\nPLEASE", 1, 26.5], ["VISITING HOURS\n4 PM - 6 PM", -1, 31.5], ["YOUR SAFETY\nIS OUR PRIORITY", 1, 38.5]]

var station: TrolleyStation
var task: TrolleyTask
## Each person of the run (by their index in the run's obstacles): their body.
var people := {}
## Fallen people: index -> Ragdoll.
var fallen := {}
## Things that fall when hit: index -> LooseProp.
var props := {}
var wheelchair: Node3D
var _wheelchair_at := -1
var _doors: Array[Node3D] = []
var _run_parts: Array[Node] = []
var _bumps_seen := 0
var _rng := SeededRandom.new(7)


func _init() -> void:
	name = "TrolleyCorridor"
	_build()
	station = TrolleyStation.new()
	station.name = "Trolley"
	add_child(station)


func _ready() -> void:
	StaticBatch.optimise(self)


static func point(run_point: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(run_point.x, height, -run_point.y)


# --- The corridor itself -------------------------------------------------------

func _build() -> void:
	var length := TrolleyTask.LENGTH
	var half := TrolleyTask.HALF
	var middle_z := -length / 2.0 + 1.0
	var span := length + 6.0
	LowPoly.put(self, LowPoly.box(Vector3(half * 2.0 + 0.4, 0.1, span), FLOOR), Vector3(0, -0.05, middle_z))
	# Terrazzo chips, a few, so the floor reads as moving past.
	var chips := SeededRandom.new(31)
	for index in 70:
		var at := Vector3(chips.range_float(-half + 0.1, half - 0.1), 0.004, chips.range_float(-length, 3.0))
		LowPoly.put(self, LowPoly.box(Vector3(0.05, 0.006, 0.04), FLOOR_DOT), at, Vector3(0, chips.next_float() * 3.0, 0))
	LowPoly.put(self, LowPoly.box(Vector3(half * 2.0 + 0.4, 0.08, span), CEILING), Vector3(0, HEIGHT, middle_z))
	for side: float in [-1.0, 1.0]:
		var x := side * (half + 0.05)
		LowPoly.put(self, LowPoly.box(Vector3(0.1, 1.15, span), WALL_LOW), Vector3(x, 0.575, middle_z))
		LowPoly.put(self, LowPoly.box(Vector3(0.1, HEIGHT - 1.15, span), WALL_HIGH), Vector3(x, 1.15 + (HEIGHT - 1.15) / 2.0,
			middle_z))
		LowPoly.put(self, LowPoly.box(Vector3(0.02, 0.1, span), SKIRT), Vector3(x - side * 0.06, 0.05, middle_z))
		LowPoly.put(self, LowPoly.box(Vector3(0.02, 0.04, span), SKIRT), Vector3(x - side * 0.06, 1.15, middle_z))
	# The far end: the lift, and the wall behind the start.
	LowPoly.put(self, LowPoly.box(Vector3(half * 2.0 + 0.2, HEIGHT, 0.1), WALL_HIGH), Vector3(0, HEIGHT / 2.0, -length - 0.05))
	LowPoly.put(self, LowPoly.box(Vector3(half * 2.0 + 0.2, HEIGHT, 0.1), WALL_HIGH), Vector3(0, HEIGHT / 2.0, 3.05))
	_build_lift(length)
	# Tube lights down the middle, every four metres.
	var z := 1.0
	while z > -length:
		var tube := LowPoly.box(Vector3(0.08, 0.05, 1.2), Color("#F4FBFF"))
		tube.material_override = LowPoly.glow(Color("#F4FBFF"), 1.3)
		LowPoly.put(self, tube, Vector3(0, HEIGHT - 0.06, z))
		z -= 4.0
	for z_light: float in [-6.0, -18.0, -30.0, -41.0]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("#F6F4EA")
		lamp.light_energy = 1.1
		lamp.omni_range = 9.0
		lamp.position = Vector3(0, HEIGHT - 0.4, z_light)
		add_child(lamp)
	for room: Array in ROOMS:
		_side_door(str(room[0]), int(room[1]), float(room[2]))
	for poster: Array in POSTERS:
		_poster(str(poster[0]), int(poster[1]), float(poster[2]))
	# Signs hanging from the ceiling: the way to the lifts.
	for y: float in [6.0, 20.0, 34.0]:
		LowPoly.put(self, LowPoly.box(Vector3(1.5, 0.32, 0.04), Color("#127C80")), Vector3(0, HEIGHT - 0.42, -y))
		var sign := LabStation.label3d("LIFTS · THEATRE · ICU  >>", 30, Color.WHITE, 0.0035)
		sign.position = Vector3(0, HEIGHT - 0.42, -y + 0.03)
		add_child(sign)
	for door_y: float in TrolleyTask.DOORS:
		_swing_doors(door_y)
	# The STOP box in front of the lift.
	var stop_from := length - TrolleyTask.STOP_ZONE
	var box_len := TrolleyTask.STOP_ZONE
	for side: float in [-1.0, 1.0]:
		LowPoly.put(self, LowPoly.box(Vector3(0.06, 0.008, box_len), STOP_PAINT), Vector3(side * 0.85, 0.004,
			-stop_from - box_len / 2.0))
	LowPoly.put(self, LowPoly.box(Vector3(1.76, 0.008, 0.06), STOP_PAINT), Vector3(0, 0.004, -stop_from))
	var stop := LabStation.label3d("STOP", 64, STOP_PAINT, 0.006)
	stop.position = Vector3(0, 0.012, -stop_from - 0.9)
	stop.rotation = Vector3(-PI / 2, 0, 0)
	add_child(stop)
	_build_solids(length, half)


## The floor and walls for anything that falls (a drip stand, a person).
func _build_solids(length: float, half: float) -> void:
	PhysicsWorld.box(self, Vector3(0, -0.15, -length / 2.0 + 1.0), Vector3(half * 2.0 + 0.6, 0.3, length + 6.0), "Floor")
	for side: float in [-1.0, 1.0]:
		PhysicsWorld.box(self, Vector3(side * (half + 0.15), 1.5, -length / 2.0 + 1.0), Vector3(0.3, 3.0, length + 6.0), "Wall")
	PhysicsWorld.box(self, Vector3(0, 1.5, -length - 0.15), Vector3(half * 2.0 + 0.6, 3.0, 0.3), "End")


func _build_lift(length: float) -> void:
	var face := -length + 0.01
	LowPoly.put(self, LowPoly.box(Vector3(1.9, 2.3, 0.05), STEEL_DARK), Vector3(0, 1.15, face))
	for side: float in [-1.0, 1.0]:
		LowPoly.put(self, LowPoly.box(Vector3(0.84, 2.15, 0.04), STEEL), Vector3(side * 0.43, 1.1, face + 0.03))
	var panel := LowPoly.box(Vector3(0.5, 0.22, 0.03), Color("#1E2B30"))
	LowPoly.put(self, panel, Vector3(0, 2.5, face + 0.03))
	var arrow := LabStation.label3d("^ 3  THEATRE · ICU · CATH LAB", 22, Color("#FF9D4D"), 0.0026)
	arrow.position = Vector3(0, 2.5, face + 0.05)
	add_child(arrow)
	var call := LowPoly.box(Vector3(0.08, 0.14, 0.03), Color("#E8EEEE"))
	LowPoly.put(self, call, Vector3(1.1, 1.2, face + 0.03))
	var glow := LowPoly.box(Vector3(0.04, 0.04, 0.02), Color("#FF9D4D"))
	glow.material_override = LowPoly.glow(Color("#FF9D4D"), 2.0)
	LowPoly.put(self, glow, Vector3(1.1, 1.22, face + 0.05))


## A door in the wall, shut, with its room's name over it.
func _side_door(room: String, side: int, y: float) -> void:
	var x := side * (TrolleyTask.HALF - 0.005)
	LowPoly.put(self, LowPoly.box(Vector3(0.03, 2.2, 1.2), DOOR_FRAME), Vector3(x, 1.1, -y))
	LowPoly.put(self, LowPoly.box(Vector3(0.035, 2.05, 1.02), DOOR), Vector3(x, 1.03, -y))
	LowPoly.put(self, LowPoly.box(Vector3(0.04, 0.3, 0.2), Color("#E8EEEE")), Vector3(x, 1.5, -y - 0.25))
	var label := LabStation.label3d(room, 30, Color("#20363D"), 0.0035)
	label.position = Vector3(x - side * 0.03, 2.4, -y)
	label.rotation.y = -side * PI / 2.0
	add_child(label)


func _poster(text: String, side: int, y: float) -> void:
	var x := side * (TrolleyTask.HALF - 0.005)
	LowPoly.put(self, LowPoly.box(Vector3(0.02, 0.7, 0.55), Color("#FFFFFF")), Vector3(x, 1.65, -y))
	var label := LabStation.label3d(text, 26, Color("#B33A3A"), 0.0028)
	label.position = Vector3(x - side * 0.02, 1.65, -y)
	label.rotation.y = -side * PI / 2.0
	add_child(label)


## A pair of swing doors with their frame: the posts narrow the corridor
## (TrolleyTask's door posts) and each leaf swings open as the trolley
## comes through.
func _swing_doors(y: float) -> void:
	var half := TrolleyTask.HALF
	var gap := TrolleyTask.DOOR_HALF
	for side: float in [-1.0, 1.0]:
		var post_width := half - gap + 0.05
		LowPoly.put(self, LowPoly.box(Vector3(post_width, HEIGHT, 0.3), WALL_HIGH),
			Vector3(side * (gap + post_width / 2.0), HEIGHT / 2.0, -y))
		LowPoly.put(self, LowPoly.box(Vector3(post_width, 1.15, 0.31), WALL_LOW),
			Vector3(side * (gap + post_width / 2.0), 0.575, -y))
		var hinge := LowPoly.joint(self, "Door", Vector3(side * gap, 0, -y))
		LowPoly.put(hinge, LowPoly.box(Vector3(gap - 0.02, 2.1, 0.04), Color("#B9D6DE")), Vector3(-side * (gap / 2.0), 1.08, 0))
		var window := LowPoly.box(Vector3(0.3, 0.4, 0.05), Color("#DFF3FA", 0.7))
		LowPoly.put(hinge, window, Vector3(-side * (gap / 2.0), 1.5, 0))
		hinge.set_meta("side", side)
		hinge.set_meta("y", y)
		_doors.append(hinge)
	LowPoly.put(self, LowPoly.box(Vector3(gap * 2.0, 0.6, 0.3), WALL_HIGH), Vector3(0, HEIGHT - 0.3, -y))


# --- A run -----------------------------------------------------------------------

## Builds the run's people and things, and lays the patient on the trolley.
func start(run: TrolleyTask, patient_rig: AvatarRig) -> void:
	clear()
	task = run
	_bumps_seen = 0
	for index in run.obstacles.size():
		var thing: Dictionary = run.obstacles[index]
		var where := point(thing["at"])
		match str(thing["kind"]):
			"crosser", "dawdler", "pair":
				var look := PatientLook.make({"sex": str(thing["sex"])}, int(thing["age"]), int(thing["look"]))
				var rig := AvatarRig.new(look["config"])
				rig.name = "Walker%d" % index
				rig.outfit = str(look["outfit"])
				rig.position = where
				add_child(rig)
				_run_parts.append(rig)
				people[index] = rig
			"drip", "sign":
				var prop := LooseProp.make(str(thing["kind"]))
				add_child(prop)
				# Stood on the floor: the middle is half-way up.
				prop.position = point(thing["at"], 0.925 if thing["kind"] == "drip" else 0.31)
				prop.set_home()
				_run_parts.append(prop)
				props[index] = prop
			"wheelchair":
				wheelchair = _make_wheelchair()
				wheelchair.position = where
				wheelchair.rotation.y = PI / 2.0 * float(signf((thing["at"] as Vector2).x))
				add_child(wheelchair)
				_run_parts.append(wheelchair)
				_wheelchair_at = index
	for stretch: Vector2 in run.wet:
		var patch := LowPoly.box(Vector3(TrolleyTask.HALF * 2.0 - 0.1, 0.006, stretch.y - stretch.x), WET)
		patch.name = "WetFloor"
		LowPoly.put(self, patch, Vector3(0, 0.006, -(stretch.x + stretch.y) / 2.0))
		_run_parts.append(patch)
	if patient_rig != null:
		station.lay(patient_rig)
	for door in _doors:
		door.rotation.y = 0.0
	show_run(run, 0.0)


func clear() -> void:
	for part in _run_parts:
		if is_instance_valid(part):
			part.queue_free()
	_run_parts.clear()
	for doll: Ragdoll in fallen.values():
		if is_instance_valid(doll):
			doll.release()
	people.clear()
	fallen.clear()
	props.clear()
	wheelchair = null
	_wheelchair_at = -1
	station.clear()
	task = null


func _make_wheelchair() -> Node3D:
	var chair := Node3D.new()
	chair.name = "Wheelchair"
	LowPoly.put(chair, LowPoly.box(Vector3(0.5, 0.06, 0.48), Color("#2F4A55")), Vector3(0, 0.5, 0))
	LowPoly.put(chair, LowPoly.box(Vector3(0.5, 0.5, 0.05), Color("#2F4A55")), Vector3(0, 0.78, -0.22))
	for side: float in [-1.0, 1.0]:
		LowPoly.put(chair, LowPoly.cylinder(0.3, 0.3, 0.03, 12, Color("#3A3A3A")), Vector3(side * 0.28, 0.3, -0.05),
			Vector3(0, 0, PI / 2))
		LowPoly.put(chair, LowPoly.cylinder(0.07, 0.07, 0.03, 8, Color("#3A3A3A")), Vector3(side * 0.2, 0.07, 0.25),
			Vector3(0, 0, PI / 2))
		LowPoly.put(chair, LowPoly.cylinder(0.012, 0.012, 0.6, 6, STEEL), Vector3(side * 0.24, 0.9, -0.28))
	LowPoly.put(chair, LowPoly.shadow_blob(0.45), Vector3.ZERO)
	return chair


## Everything where the run says, this frame.
func show_run(run: TrolleyTask, delta: float) -> void:
	if run == null:
		return
	station.transform = Transform3D(Basis(Vector3.UP, PI - run.heading), point(run.at))
	var speed := run.velocity.length()
	for index: int in people:
		_show_person(run, index, delta)
	for index: int in props:
		var thing: Dictionary = run.obstacles[index]
		var prop: LooseProp = props[index]
		if str(thing["state"]) == "knocked" and not prop.knocked:
			var away: Vector2 = thing.get("feels", Vector2(0, 1))
			prop.knock(Vector3(away.x, 0, -away.y), 1.6 + speed * 0.5)
			Sfx.play(prop, "clatter", -2.0)
	if wheelchair != null and _wheelchair_at >= 0:
		var chair: Dictionary = run.obstacles[_wheelchair_at]
		wheelchair.position = point(chair["at"])
		if str(chair["state"]) == "rolling":
			wheelchair.rotation.y += delta * 2.0 * (chair["v"] as Vector2).length()
	# Swing doors: each leaf opens away from the trolley as its front comes
	# through, and swings back behind.
	var front_y := run.front().y
	for door in _doors:
		var y := float(door.get_meta("y"))
		var side := float(door.get_meta("side"))
		var open := clampf((front_y - (y - 0.9)) / 0.9, 0.0, 1.0) * clampf(((y + 2.2) - (run.at.y - 1.0)) / 1.2, 0.0, 1.0)
		var goal := -side * open * 1.45
		door.rotation.y = lerpf(door.rotation.y, goal, minf(1.0, delta * 9.0)) if delta > 0.0 else goal
	if run.bumps.size() > _bumps_seen:
		for bump in run.bumps.slice(_bumps_seen):
			match str(bump["kind"]):
				"person":
					Sfx.play(station, "thud", -3.0)
				"thing", "wall", "rammed":
					Sfx.play(station, "knock" if bump["kind"] != "thing" else "clatter", -4.0)
		_bumps_seen = run.bumps.size()


func _show_person(run: TrolleyTask, index: int, delta: float) -> void:
	var thing: Dictionary = run.obstacles[index]
	var rig: AvatarRig = people[index]
	if not is_instance_valid(rig):
		return
	var state := str(thing["state"])
	if state == "down":
		if not fallen.has(index):
			var away: Vector2 = thing.get("feels", Vector2(0, 1))
			fallen[index] = Ragdoll.collapse(rig, self, Vector3(away.x, 0.0, -away.y) * 26.0 + Vector3(0, 6, 0))
		return
	if state == "gone":
		rig.visible = false
		return
	# Crossers wait inside their door: hidden until they step out.
	rig.visible = state != "wait"
	var at := point(thing["at"])
	var moved := at - rig.position
	moved.y = 0.0
	rig.position = at
	var moving := moved.length() / maxf(delta, 0.001) if delta > 0.0 else 0.0
	rig.moving = clampf(moving / 1.2, 0.0, 1.0)
	match state:
		"walk", "aside", "heard":
			if moved.length() > 0.0005:
				rig.rotation.y = lerp_angle(rig.rotation.y, atan2(moved.x, moved.z), minf(1.0, delta * 8.0))
			elif thing["kind"] == "dawdler":
				rig.rotation.y = PI
			rig.set_gesture("hold" if thing["kind"] == "dawdler" and str(thing["label"]).contains("call") else "")
		"wait":
			rig.rotation.y = -PI / 2.0 * float(thing["side"])
			rig.moving = 0.0
		"stunned":
			rig.set_gesture("open_hands", "shake")
			rig.moving = 0.0
		"still":
			rig.moving = 0.0
			if thing["kind"] == "pair":
				# Deep in it: facing each other, hands going.
				var partner := _partner_of(run, index)
				if partner.length() > 0.0:
					rig.rotation.y = atan2(partner.x - at.x, partner.z - at.z)
				rig.set_gesture("explain" if index % 2 == 0 else "")
			else:
				rig.set_gesture("")


func _partner_of(run: TrolleyTask, index: int) -> Vector3:
	for other: int in people:
		if other != index and run.obstacles[other]["kind"] == "pair" \
				and absf((run.obstacles[other]["at"] as Vector2).y - (run.obstacles[index]["at"] as Vector2).y) < 0.5:
			return point(run.obstacles[other]["at"])
	return Vector3.ZERO

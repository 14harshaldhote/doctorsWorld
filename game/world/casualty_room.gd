class_name CasualtyRoom
extends Node3D
## Casualty, through the ward's door: four cubicles with trolleys along the
## back wall, curtains between them, benches for the people waiting, the
## triage desk with its nurse, and the door back to Ward 4. Built far below
## the ward (Ward.CASUALTY_AT) and shown only while the doctor is here.
##
## The people come and go with the shift (ShiftSim): sync() gives each
## patient a body (at most one built a frame, so nothing stutters when
## someone walks in), sits the waiting on the benches, walks whoever is
## taken to their cubicle and lays them down, and walks the finished out.
## Floor: x from the left wall (-7.2) to the door wall (7.2), z from the
## back wall (-4) towards the camera. The room sits straight below the
## ward (only its height differs), so a point's x and z are the same in the
## room and in the world, which is what the walking (Crowd) works in; world()
## adds the height for anything placed outside the room.

const WALL := Color("#EAF0EE")
const FLOOR := Color("#D3DDE0")
const TEAL := Color("#127C80")
const CURTAIN := Color("#9FD3D6")
const BENCH := Color("#F5B841")
const ROOM := Rect2(-7.2, -4.0, 14.4, 8.0)
## Each cubicle's middle (x); the trolleys stand in them, heads to the wall.
const CUBICLE_X := [-5.4, -1.8, 1.8, 5.4]
const TROLLEY_AT := Vector3(-0.3, 0, -2.45)
## Where people sit to wait, in the order they fill: two benches facing
## out of the room (towards the camera), so their faces show, with a gap
## between them to walk through to the cubicles.
const SEATS := [
	Vector3(0.9, 0, 2.3), Vector3(1.65, 0, 2.3), Vector3(2.4, 0, 2.3),
	Vector3(4.4, 0, 2.3), Vector3(5.15, 0, 2.3), Vector3(5.9, 0, 2.3),
]
const BENCH_X := [1.65, 5.15]
## The triage desk, its front (and the nurse's face) towards the camera.
const DESK := Vector3(-4.6, 0, 2.3)
## Where the doctor stands to go back through the door, and where they come in.
const DOOR := Vector3(6.55, 0, 0.6)
## Where the crash trolley waits for a bad minute, by the far wall.
const CRASH := Vector3(-6.85, 0, 0.5)
const WALK_SPEED := 1.3
const SEAT_HIGH := 0.45

var walk_area: WalkArea
## The corridor behind the door: its walls (RoomLid).
var beyond: Node3D
## The furniture's own places on the floor (x, z).
var _things: Array[Rect2] = []
var trolleys: Array[WardBed] = []
## The monitor over each trolley, and whose heart it shows (a patient's id).
var monitors: Array[Node3D] = []
var _watched: Array[int] = []
## Loose things standing on the floor that the doctor's body can walk into
## (a drip stand parked between the middle cubicles).
var floor_props: Array[LooseProp] = []
var nurse: AvatarRig
## Seconds left on the nurse's wave (someone looks worse).
var _wave_left := 0.0
## Patient id -> {"rig", "patient", "seat", "route", "state"}: the bodies on
## show. state is how the body was last placed ("seat", "walk_seat" (on
## the way in from the door), "walk_in" (to a cubicle), "lying", "walk_out").
var bodies := {}
var _rigs_built := 0
## False until every body has been built since the doctor came in: people
## already waiting just sit there; anyone who turns up after walks in
## through the door.
var _settled := false
## The patient whose result is on the card: they stay on the trolley until
## the doctor is done reading it (-1 for nobody).
var held := -1
## Stage 29 (physics): patient id -> the Ragdoll of someone whose heart
## stopped (ShiftSim "arrest"), fallen where they were.
var downed := {}
## Things a tired doctor can knock off the triage desk (Spills).
var props: Array[LooseProp] = []
## Family standing by a code (1.32.0).
var watchers: Array[AvatarRig] = []


func _ready() -> void:
	# Its trolleys build themselves on entering the tree; then the room's
	# still parts are merged into fewer draw calls (the ward's own merge
	# skips the room, which is hidden by then).
	StaticBatch.optimise(self)


func _init() -> void:
	name = "CasualtyRoom"
	walk_area = WalkArea.new(Rect2(ROOM.position.x + 0.3, ROOM.position.y + 0.25, ROOM.size.x - 0.6, ROOM.size.y - 0.6), 0.28)
	_build()


func _build() -> void:
	var centre := Vector3(ROOM.position.x + ROOM.size.x / 2.0, -0.05, ROOM.position.y + ROOM.size.y / 2.0)
	LowPoly.put(self, LowPoly.box(Vector3(ROOM.size.x + 0.4, 0.1, ROOM.size.y + 0.2), FLOOR.darkened(0.12)), centre)
	LowPoly.put(self, LowPoly.tiles(18, 10, 0.8, [FLOOR, FLOOR.darkened(0.035), FLOOR.lightened(0.1), Color("#D6E2DE")], false, 0.012),
		Vector3(ROOM.position.x, 0.003, ROOM.end.y), Vector3(-PI / 2, 0, 0))
	# A teal line on the floor in front of the cubicles: wait behind it.
	LowPoly.put(self, LowPoly.box(Vector3(ROOM.size.x - 0.4, 0.012, 0.08), TEAL), Vector3(0, 0.006, -0.95))
	LowPoly.put(self, LowPoly.box(Vector3(ROOM.size.x + 0.4, 3.2, 0.2), WALL), Vector3(centre.x, 1.6, ROOM.position.y - 0.1))
	HospitalProps.dado(_wall(Vector3(centre.x, 0, ROOM.position.y), 0.0), ROOM.size.x)
	HospitalProps.dado(_wall(Vector3(ROOM.position.x, 0, centre.z), PI / 2), ROOM.size.y)
	HospitalProps.dado(_wall(Vector3(ROOM.end.x, 0, centre.z), -PI / 2), ROOM.size.y, [[DOOR.z - centre.z - 0.86, DOOR.z - centre.z + 0.86]])
	LowPoly.put(self, LowPoly.box(Vector3(0.2, 3.2, ROOM.size.y + 0.2), WALL.darkened(0.04)),
		Vector3(ROOM.position.x - 0.1, 1.6, centre.z))
	# The door back up to the ward, in the far end, and a corridor beyond.
	beyond = SwingDoor.doorway(self, ROOM.end.x + 0.1, centre.z - (ROOM.size.y + 0.2) * 0.5, centre.z + (ROOM.size.y + 0.2) * 0.5,
		DOOR.z, WALL.darkened(0.04))
	var sign := LabStation.label3d("CASUALTY", 64, Color("#C0392B"))
	sign.position = Vector3(0, 2.8, ROOM.position.y + 0.02)
	add_child(sign)
	# What every casualty has on its walls, and what this one says there.
	LowPoly.put(_wall(Vector3(-7.18, 1.85, 1.9), PI / 2), HospitalProps.board(["WE SEE THE SICKEST FIRST.", "IF YOU ARE STILL WAITING,", "CONGRATULATIONS."], Vector2(1.5, 0.62), Color("#C0392B"), 24), Vector3.ZERO)
	LowPoly.put(_wall(Vector3(7.18, 1.7, -1.3), -PI / 2), HospitalProps.gloves_and_sharps(), Vector3.ZERO)
	var crash := LowPoly.joint(self, "CrashTrolley", CRASH, Vector3(0, PI / 2, 0))
	LowPoly.put(crash, HospitalProps.crash_trolley(), Vector3.ZERO)
	walk_area.add_blocker(Rect2(CRASH.x - 0.3, CRASH.z - 0.5, 0.6, 1.0))
	_things.append(Rect2(CRASH.x - 0.27, CRASH.z - 0.42, 0.54, 0.84))
	_build_cubicles()
	_build_benches()
	_build_desk()
	_build_door()
	_build_solids()


## Where something flat goes on a wall (Ward._wall).
func _wall(at: Vector3, turn: float) -> Node3D:
	var made := LowPoly.joint(self, "OnWall", at, Vector3(0, turn, 0))
	made.add_to_group(TableView.ON_A_WALL)
	return made


func _build_cubicles() -> void:
	for index in CUBICLE_X.size():
		var x: float = CUBICLE_X[index]
		var trolley := WardBed.new("cubicle%d" % (index + 1), "Cubicle %d" % (index + 1), true)
		trolley.position = Vector3(x, 0, 0) + TROLLEY_AT
		add_child(trolley)
		trolleys.append(trolley)
		for rect in trolley.blockers():
			walk_area.add_blocker(rect)
			_things.append(rect)
		var number := LabStation.label3d(str(index + 1), 54, TEAL, 0.005)
		number.position = Vector3(x, 2.35, ROOM.position.y + 0.03)
		add_child(number)
		# The gases over the trolley's head, and a monitor beside it.
		WardBed.bedhead(_wall(Vector3(x + TROLLEY_AT.x, 0, ROOM.position.y + 1.09), 0.0))
		var screen := HospitalProps.monitor()
		LowPoly.put(_wall(Vector3(x + 0.72, 1.86, ROOM.position.y), 0.0), screen, Vector3.ZERO)
		monitors.append(screen)
		_watched.append(-1)
	# Curtains between the cubicles, half drawn, on rails.
	for edge: float in [-3.6, 0.0, 3.6]:
		LowPoly.put(self, LowPoly.pleats(2.2, 2.15, 9, 0.1, CURTAIN), Vector3(edge, 2.33, -2.9))
		LowPoly.put(self, LowPoly.box(Vector3(0.05, 0.05, 3.0), LabStation.STEEL_DARK), Vector3(edge, 2.35, -2.5))
		walk_area.add_blocker(Rect2(edge - 0.1, -4.0, 0.2, 2.25))
	# A drip stand parked at the end of the middle curtain (physics for your
	# doctor): paths go round its pole; a doctor running to a code blue who
	# cuts it fine sets it swinging.
	var stand := LooseProp.make("drip")
	stand.position = Vector3(0.0, stand.size.y / 2.0 + 0.002, -1.42)
	add_child(stand)
	floor_props.append(stand)
	walk_area.add_blocker(Rect2(stand.position.x - 0.06, stand.position.z - 0.06, 0.12, 0.12), 0.0)


func _build_benches() -> void:
	var z: float = SEATS[0].z
	for middle: float in BENCH_X:
		var bench := LowPoly.joint(self, "Bench%d" % (BENCH_X.find(middle) + 1), Vector3(middle, 0, z))
		LowPoly.put(bench, HospitalProps.bench(2.3, BENCH), Vector3.ZERO)
		# Further back than front, so someone getting up steps out forwards,
		# not through the backrest.
		walk_area.add_blocker(Rect2(middle - 1.2, z - 0.32, 2.4, 0.5))
		_things.append(Rect2(middle - 1.15, z - 0.25, 2.3, 0.5))


func _build_desk() -> void:
	var desk := LowPoly.joint(self, "TriageDesk", DESK)
	LowPoly.put(desk, HospitalProps.station(2.2, Color("#C0392B"), "TRIAGE"), Vector3.ZERO)
	walk_area.add_blocker(Rect2(DESK.x - 1.15, DESK.z - 0.35, 2.3, 0.7))
	_things.append(Rect2(DESK.x - 1.15, DESK.z - 0.35, 2.3, 0.7))
	# A stack of files and a steel tray at either end of the desk.
	for entry: Array in [["files", Vector3(-0.8, 1.045, 0.16)], ["tray", Vector3(0.85, 1.03, 0.14)]]:
		var prop := LooseProp.make(str(entry[0]))
		prop.position = DESK + (entry[1] as Vector3)
		add_child(prop)
		props.append(prop)
	var look := AvatarConfig.random(SeededRandom.new(23))
	look.coat = false
	look.stethoscope = false
	look.scrubs = 2
	look.facial_hair = 0
	look.hair_style = 7
	look.hair_colour = 0
	look.skin = 6
	nurse = AvatarRig.new(look)
	nurse.name = "TriageNurse"
	nurse.position = DESK + Vector3(0.2, 0, -0.75)
	nurse.rotation.y = 0.0
	nurse.mood = AvatarConfig.Mood.FOCUSED
	add_child(nurse)


func _build_door() -> void:
	var door := LowPoly.joint(self, "Door", Vector3(ROOM.end.x - 0.02, 0, DOOR.z))
	HospitalProps.swing_leaf(door, Color("#7FB9CC"), TEAL)
	var label := LabStation.label3d("WARD 4", 34, TEAL, 0.004)
	label.position = Vector3(ROOM.end.x - 0.1, 2.62, DOOR.z)
	label.rotation.y = -PI / 2
	add_child(label)


## What a falling body lands on (stage 29): the floor, the walls (and an
## unseen one along the front, so nobody rolls out of the picture), the
## benches, the trolleys, the curtains and the triage desk.
func _build_solids() -> void:
	var solids := Node3D.new()
	solids.name = "Solids"
	add_child(solids)
	PhysicsWorld.floor_slab(solids, 0.0, ROOM.grow(0.3))
	PhysicsWorld.walls(solids, 0.0, ROOM, 3.2)
	var z: float = SEATS[0].z
	for middle: float in BENCH_X:
		PhysicsWorld.box(solids, Vector3(middle, 0.45, z), Vector3(2.3, 0.07, 0.5), "Bench")
		PhysicsWorld.box(solids, Vector3(middle, 0.72, z - 0.22), Vector3(2.3, 0.5, 0.06), "Backrest")
	for trolley in trolleys:
		PhysicsWorld.box(solids, trolley.position + Vector3(0, WardBed.MATTRESS_TOP / 2.0, 0),
			Vector3(0.75, WardBed.MATTRESS_TOP, 2.0), "Trolley")
	for edge: float in [-3.6, 0.0, 3.6]:
		PhysicsWorld.box(solids, Vector3(edge, 1.2, -2.9), Vector3(0.04, 2.2, 2.2), "Curtain")
	PhysicsWorld.box(solids, DESK + Vector3(0, 0.5, 0), Vector3(2.3, 1.0, 0.68), "TriageDesk")
	PhysicsWorld.box(solids, CRASH + Vector3(0, 0.6, 0), Vector3(0.5, 1.2, 0.86), "CrashTrolley")


# --- Places ------------------------------------------------------------------------

func floor_y() -> float:
	return position.y


## Everybody sitting on the benches.
func seated_rigs() -> Array[AvatarRig]:
	var found: Array[AvatarRig] = []
	for entry: Dictionary in bodies.values():
		if entry["state"] == "seat" and int(entry["seat"]) >= 0:
			found.append(entry["rig"])
	return found


## Whoever sits nearest to a point in the room: {"patient", "rig", "at" (the
## seat)}, or {} when the benches are empty.
func seated_nearest(point: Vector3) -> Dictionary:
	var best := {}
	for entry: Dictionary in bodies.values():
		if entry["state"] != "seat" or int(entry["seat"]) < 0:
			continue
		var at: Vector3 = SEATS[int(entry["seat"])]
		if best.is_empty() or at.distance_to(point) < (best["at"] as Vector3).distance_to(point):
			best = {"patient": entry["patient"], "rig": entry["rig"], "at": at}
	return best


## A point in the room, in the world.
func world(local: Vector3) -> Vector3:
	return position + local


## Where the doctor stands to see the patient in a cubicle (in the world).
func doctor_spot(cubicle: int) -> Vector3:
	return world(trolleys[clampi(cubicle, 0, trolleys.size() - 1)].mark("side"))


## The patient's head on a cubicle's trolley, for the doctor to face.
func pillow_point(cubicle: int) -> Vector3:
	return world(trolleys[clampi(cubicle, 0, trolleys.size() - 1)].pillow_point())


func door_spot() -> Vector3:
	return world(DOOR)


## Over a cubicle's trolley, for its tag.
func cubicle_tag_point(cubicle: int) -> Vector3:
	return world(trolleys[cubicle].at(Vector3(0, 1.75, 0.2)))


func door_tag_point() -> Vector3:
	return world(DOOR + Vector3(0.45, 2.1, 0))


# --- The people ------------------------------------------------------------------

## The bodies on show, for keeping walkers out of each other.
func rigs() -> Array:
	var found := [nurse]
	for id: int in bodies:
		found.append(bodies[id]["rig"])
	return found


func rig_of(patient: ShiftPatient) -> AvatarRig:
	if patient == null or not bodies.has(patient.id):
		return null
	return bodies[patient.id]["rig"]


## How many bodies have been built in all (for tests of the one-a-frame rule).
func rigs_built() -> int:
	return _rigs_built


## Brings the bodies in line with the shift. `everyone` is whoever else is
## on this floor (the doctor), for walking round them. At most one body is
## built each call.
## The triage nurse waves the doctor over, for a couple of seconds.
func wave_over() -> void:
	if nurse == null:
		return
	nurse.set_gesture("wave")
	nurse.mood = AvatarConfig.Mood.WORRIED
	_wave_left = 2.4


func sync(sim: ShiftSim, delta: float, everyone: Array = []) -> void:
	if _wave_left > 0.0:
		_wave_left -= delta
		if _wave_left <= 0.0 and nurse != null:
			nurse.set_gesture("")
			nurse.mood = AvatarConfig.Mood.FOCUSED
	if sim == null:
		return
	var walkers := everyone.duplicate()
	walkers.append_array(rigs())
	# Bodies for people who have gone.
	for id: int in bodies.keys():
		var entry: Dictionary = bodies[id]
		var patient: ShiftPatient = entry["patient"]
		if not patient.is_here() and entry["state"] != "walk_out":
			if patient.outcome == "left":
				_walk_out(entry, walkers)
			else:
				_remove(id)
	var built := false
	var missing := false
	for patient in sim.patients:
		if not patient.is_here():
			continue
		if not bodies.has(patient.id):
			if patient.state == "done":
				continue
			if built:
				missing = true
				continue
			_add_body(patient)
			built = true
			if _settled and patient.state == "waiting":
				_walk_to_seat(bodies[patient.id], walkers)
		var entry: Dictionary = bodies[patient.id]
		match patient.state:
			"waiting":
				if entry["state"] not in ["seat", "walk_seat"]:
					_seat(entry)
			"seeing":
				if entry["state"] in ["seat", "walk_seat"]:
					_walk_in(entry, walkers)
			"done":
				if entry["state"] in ["seat", "walk_seat", "walk_in", "lying"] and patient.id != held:
					_walk_out(entry, walkers)
			"arrest":
				if entry["state"] != "down":
					_go_down(entry)
	if not missing:
		_settled = true
	for id: int in bodies.keys():
		_step(id, delta, walkers)
	_read_monitors()


## The monitors show the hearts of whoever is lying under them.
func _read_monitors() -> void:
	for index in monitors.size():
		var who := -1
		var vitals := {}
		for id: int in bodies:
			var patient: ShiftPatient = bodies[id]["patient"]
			if bodies[id]["state"] == "lying" and patient.cubicle == index:
				who = id
				vitals = patient.vitals
		if who != _watched[index]:
			_watched[index] = who
			HospitalProps.watch(monitors[index], vitals)


## The doctor has just come in: whoever is already waiting is sitting down,
## not walking in.
func fresh_view() -> void:
	_settled = false
	for id: int in bodies:
		var entry: Dictionary = bodies[id]
		if entry["state"] == "walk_seat":
			_seat(entry)


## A body for a patient: their look, clothes and how they feel.
static func body_for(patient: ShiftPatient) -> AvatarRig:
	var look := PatientLook.make(patient.person, patient.age, patient.look_seed, patient.triage())
	var rig := AvatarRig.new(look["config"])
	rig.name = "Patient%d" % patient.id
	rig.scale = Vector3.ONE * PatientLook.size_at(patient.age)
	rig.outfit = str(look["outfit"])
	rig.mood = int(look["mood"])
	return rig


func _add_body(patient: ShiftPatient) -> void:
	var rig := body_for(patient)
	add_child(rig)
	_rigs_built += 1
	var entry := {"rig": rig, "patient": patient, "seat": -1, "route": {}, "state": ""}
	bodies[patient.id] = entry
	if patient.state == "seeing":
		entry["state"] = "seat"
		_lie(entry)


## Sits a waiting patient on the first free seat (or stands them by the
## benches if every seat is taken, which the shift's own limit prevents).
func _seat(entry: Dictionary) -> void:
	var rig: AvatarRig = entry["rig"]
	var seat := int(entry["seat"])
	if seat < 0:
		seat = _free_seat()
		entry["seat"] = seat
	entry["state"] = "seat"
	entry["route"] = {}
	rig.lying = false
	rig.moving = 0.0
	rig.rotation = Vector3.ZERO
	if seat >= 0:
		# Short legs hang off a bench.
		rig.position = SEATS[seat] + Vector3(0, SEAT_HIGH * (1.0 - rig.scale.y), 0)
		rig.sitting = true
	else:
		rig.position = Vector3(3.4, 0, 3.0)
		rig.sitting = false


## Someone who has just turned up: in through the door and over to the
## first free seat.
func _walk_to_seat(entry: Dictionary, walkers: Array) -> void:
	var rig: AvatarRig = entry["rig"]
	var seat := _free_seat()
	if seat < 0:
		_seat(entry)
		return
	entry["seat"] = seat
	rig.sitting = false
	rig.lying = false
	rig.position = DOOR + Vector3(0.3, 0, 0)
	rig.rotation = Vector3(0, -PI / 2, 0)
	var path := Crowd.plan(rig, world(SEATS[seat] + Vector3(0, 0, 0.55)), walkers, walk_area, floor_y())
	if path.is_empty():
		_seat(entry)
		return
	entry["state"] = "walk_seat"
	entry["route"] = {"path": path, "speed": WALK_SPEED}


func _free_seat() -> int:
	var taken := {}
	for id: int in bodies:
		var entry: Dictionary = bodies[id]
		if entry["state"] in ["seat", "walk_seat"] and int(entry["seat"]) >= 0:
			taken[int(entry["seat"])] = true
	for seat in SEATS.size():
		if not taken.has(seat):
			return seat
	return -1


## Gets up from the bench and walks to their cubicle.
func _walk_in(entry: Dictionary, walkers: Array) -> void:
	var patient: ShiftPatient = entry["patient"]
	var rig: AvatarRig = entry["rig"]
	entry["seat"] = -1
	rig.sitting = false
	var trolley := trolleys[clampi(patient.cubicle, 0, trolleys.size() - 1)]
	var to := trolley.mark("foot")
	var path := Crowd.plan(rig, to, walkers, walk_area, floor_y())
	if path.is_empty():
		_lie(entry)
		return
	entry["state"] = "walk_in"
	entry["route"] = {"path": path, "speed": WALK_SPEED}


## Whoever is still on their way to the trolley lies on it now.
func lie_now(patient: ShiftPatient) -> void:
	if patient != null and bodies.has(patient.id) and bodies[patient.id]["state"] in ["seat", "walk_seat", "walk_in"]:
		_lie(bodies[patient.id])


## Lies down on their cubicle's trolley.
func _lie(entry: Dictionary) -> void:
	var patient: ShiftPatient = entry["patient"]
	var rig: AvatarRig = entry["rig"]
	entry["state"] = "lying"
	entry["route"] = {}
	entry["seat"] = -1
	if patient.cubicle >= 0:
		trolleys[patient.cubicle].lay_down(rig)
	_read_monitors()


## A heart stops (stage 29): off the bench forwards, down where they were
## walking, or limp on the trolley (rolled flat there at once: a trolley
## patient doesn't fall).
func _go_down(entry: Dictionary) -> void:
	var patient: ShiftPatient = entry["patient"]
	var rig: AvatarRig = entry["rig"]
	var push := Vector3.ZERO
	var on_trolley := _trolley_of(rig) != null
	if entry["state"] in ["walk_seat", "walk_in", "walk_out"]:
		# Mid-step: forwards, the way they were going.
		push = rig.global_transform.basis.z.normalized() * 14.0
	var pitch := Vector3.ZERO
	if rig.sitting:
		# Forwards off the bench, a little sideways, as people do: the chest
		# pitches over the knees and the head hits the floor first.
		push = Vector3(0.12 if patient.id % 2 == 0 else -0.12, 0, 1).normalized() * 42.0
		pitch = Vector3(0, -8, 30)
	entry["state"] = "down"
	entry["route"] = {}
	entry["seat"] = -1
	rig.moving = 0.0
	var doll := Ragdoll.collapse(rig, self, push)
	if pitch != Vector3.ZERO:
		(doll.bodies["torso"] as RigidBody3D).apply_central_impulse(pitch)
	downed[patient.id] = doll
	if on_trolley:
		_trolley_of(rig).uncover(true)
		doll.lay_flat(world(Vector3.ZERO).y + WardBed.MATTRESS_TOP)


func _trolley_of(rig: AvatarRig) -> WardBed:
	for trolley in trolleys:
		if trolley.patient == rig:
			return trolley
	return null


## The body of someone down, or null.
func ragdoll_of(patient: ShiftPatient) -> Ragdoll:
	if patient == null or not downed.has(patient.id) or not is_instance_valid(downed[patient.id]):
		return null
	return downed[patient.id]


## Rolls someone down onto their back, straight, ready for CPR: on the
## trolley if that's where they are, else on the floor where they fell.
func roll_flat(patient: ShiftPatient) -> void:
	var doll := ragdoll_of(patient)
	if doll == null:
		return
	var on_trolley := bodies.has(patient.id) and _trolley_of(bodies[patient.id]["rig"]) != null
	if on_trolley:
		doll.lay_flat(floor_y() + WardBed.MATTRESS_TOP)
		return
	var spot := clear_spot(doll)
	doll.lay_flat(floor_y(), spot[0], spot[1])


## Where (and which way) to lay someone flat on the floor: where they fell,
## or the nearest spot, lying the way they fell or turned to fit, where all
## of them (feet to head, and room to kneel) is clear of the benches, the
## desk, the trolleys and the walls. Nobody lies half inside a bench.
## Returns [middle (x, z), head's way (x, z)].
func clear_spot(doll: Ragdoll) -> Array:
	var torso := doll.torso_spot()
	var here := Vector2(torso.x, torso.z)
	var along := doll.lying_along()
	var fell := Vector2(along.x, along.z)
	var reach := doll.reach()
	var ways: Array[Vector2] = [fell, Vector2(-fell.y, fell.x), Vector2(fell.y, -fell.x), -fell]
	for ring in range(0, 16):
		var step := ring * 0.15
		for turn in (1 if ring == 0 else 16):
			var angle := TAU * turn / 16.0
			var tried := here + Vector2(cos(angle), sin(angle)) * step
			for way in ways:
				if _lies_clear(tried, way, reach):
					return [tried, way]
	return [walk_area.closest_walkable(here), fell]


## The side to kneel on beside someone lying flat: the one with nothing
## between the doctor and them (a bench, for whoever fell off it), towards
## the room's middle when both are clear.
func kneel_side(doll: Ragdoll) -> Vector3:
	var along := doll.lying_along()
	var across := Vector3(-along.z, 0.0, along.x)
	var chest := doll.chest_point()
	if across.dot(middle_point() - chest) < 0.0:
		across = -across
	return across if _in_the_way(chest, across, along) <= _in_the_way(chest, -across, along) else -across


## How much stands where a doctor would kneel and look from, on that side.
func _in_the_way(chest: Vector3, across: Vector3, along: Vector3) -> int:
	var found := 0
	for far: float in [0.3, 0.45, 0.6, 0.75]:
		for by: float in [-0.5, -0.2, 0.0, 0.2]:
			var place := chest - global_position + across * far + along * by
			var at := Vector2(place.x, place.z)
			if not ROOM.has_point(at) or _things.any(func(thing: Rect2) -> bool: return thing.has_point(at)):
				found += 1
	return found


func _lies_clear(middle: Vector2, axis: Vector2, reach: Vector2) -> bool:
	for index in 7:
		var t := lerpf(-reach.x, reach.y, index / 6.0)
		if not walk_area.is_walkable(middle + axis * t):
			return false
	# And room beside them to kneel, on one side or the other.
	var side := Vector2(-axis.y, axis.x) * 0.55
	return walk_area.is_walkable(middle + side) or walk_area.is_walkable(middle - side)


## The middle of the room's floor (in the world), for kneeling on the
## open side of someone.
func middle_point() -> Vector3:
	return world(Vector3(0, 0, 0.6))


## Lies them down now if they are still on their way (the doctor got there
## first).
func settle(patient: ShiftPatient) -> void:
	if patient == null or not bodies.has(patient.id):
		return
	var entry: Dictionary = bodies[patient.id]
	if patient.state == "seeing" and entry["state"] != "lying":
		_lie(entry)


func _walk_out(entry: Dictionary, walkers: Array) -> void:
	var rig: AvatarRig = entry["rig"]
	for trolley in trolleys:
		if trolley.patient == rig:
			trolley.clear()
	entry["seat"] = -1
	rig.sitting = false
	rig.lying = false
	rig.rotation = Vector3(0, rig.rotation.y, 0)
	entry["state"] = "walk_out"
	var path := Crowd.plan(rig, world(DOOR + Vector3(0.3, 0, 0)), walkers, walk_area, floor_y())
	entry["route"] = {"path": path, "speed": WALK_SPEED}


func _step(id: int, delta: float, walkers: Array) -> void:
	var entry: Dictionary = bodies[id]
	var route: Dictionary = entry["route"]
	if route.is_empty():
		return
	var rig: AvatarRig = entry["rig"]
	var done := Crowd.advance(rig, route, delta, walkers, walk_area, floor_y())
	if not done:
		return
	rig.moving = 0.0
	entry["route"] = {}
	match entry["state"]:
		"walk_seat":
			_seat(entry)
		"walk_in":
			_lie(entry)
		"walk_out":
			_remove(id)


func _remove(id: int) -> void:
	var entry: Dictionary = bodies[id]
	var rig: AvatarRig = entry["rig"]
	if downed.has(id):
		var doll: Ragdoll = downed[id]
		downed.erase(id)
		if is_instance_valid(doll):
			doll.release()
	for trolley in trolleys:
		if trolley.patient == rig:
			trolley.clear()
	bodies.erase(id)
	rig.queue_free()


## Everyone gone, for a new day.
func clear_all() -> void:
	for id: int in bodies.keys():
		_remove(id)
	for rig in watchers.duplicate():
		remove_watcher(rig)


## Whoever came with a patient, or null: they look alike.
static func company_of(patient: ShiftPatient) -> AvatarRig:
	var with: Dictionary = patient.company
	if with.is_empty():
		return null
	var person := {"sex": str(with.get("sex", "f")), "first": str(with.get("first", "")),
		"community": str(patient.person.get("community", ""))}
	var look := PatientLook.make(person, int(with.get("age", 40)), absi(patient.look_seed + 17), "green")
	var rig := AvatarRig.new(look["config"])
	rig.name = "Watcher%d" % patient.id
	rig.scale = Vector3.ONE * PatientLook.size_at(int(with.get("age", 40)))
	rig.outfit = str(look["outfit"])
	return rig


## The family member who stays while the doctor runs the day's different
## code (1.32.0, Codes): standing back over the doctor's shoulder, nearer the
## middle of the room, watching. Null if the patient came alone.
func add_watcher(patient: ShiftPatient, there: Vector3) -> AvatarRig:
	var rig := company_of(patient)
	if rig == null:
		return null
	rig.mood = AvatarConfig.Mood.SHOCKED
	add_child(rig)
	var middle := middle_point()
	var out := Vector3(middle.x - there.x, 0, middle.z - there.z)
	out = out.normalized() if out.length() > 0.01 else Vector3(0, 0, 1)
	var side := Vector3(-out.z, 0, out.x)
	var spot := there + out * 1.6 + side * 0.9
	spot.x = clampf(spot.x, ROOM.position.x + 0.5, ROOM.end.x - 0.5)
	spot.z = clampf(spot.z, ROOM.position.y + 0.5, ROOM.end.y - 0.5)
	rig.position = Vector3(spot.x - position.x, 0, spot.z - position.z)
	rig.rotation.y = atan2(there.x - spot.x, there.z - spot.z)
	rig.set_gesture("chest")
	watchers.append(rig)
	return rig


func remove_watcher(rig: AvatarRig) -> void:
	watchers.erase(rig)
	if is_instance_valid(rig):
		rig.queue_free()


## The patient whose body is under a screen point, or null.
func patient_at(camera: Camera3D, screen_point: Vector2) -> ShiftPatient:
	var best: ShiftPatient = null
	var best_distance := UiKit.px(44)
	for id: int in bodies:
		var entry: Dictionary = bodies[id]
		if entry["state"] in ["walk_out", "down"]:
			continue
		var rig: AvatarRig = entry["rig"]
		var feet := rig.global_position
		var head := rig.face_point() + Vector3(0, 0.12, 0)
		if camera.is_position_behind(head) or camera.is_position_behind(feet):
			continue
		var a := camera.unproject_position(feet)
		var b := camera.unproject_position(head)
		var distance := Geometry2D.get_closest_point_to_segment(screen_point, a, b).distance_to(screen_point)
		if distance < best_distance:
			best_distance = distance
			best = entry["patient"]
	return best


## The seat someone is sitting on, or -1.
func seat_of(patient: ShiftPatient) -> int:
	if patient == null or not bodies.has(patient.id):
		return -1
	var entry: Dictionary = bodies[patient.id]
	return int(entry["seat"]) if entry["state"] == "seat" else -1


## The patient sitting on a seat, or null.
func patient_in_seat(seat: int) -> ShiftPatient:
	for id: int in bodies:
		var entry: Dictionary = bodies[id]
		if entry["state"] == "seat" and int(entry["seat"]) == seat:
			return entry["patient"]
	return null


## Where a body's tag floats: over their head on the bench, over the
## trolley in a cubicle.
func tag_point(patient: ShiftPatient) -> Vector3:
	if patient.cubicle >= 0:
		return cubicle_tag_point(patient.cubicle)
	var rig := rig_of(patient)
	if rig != null:
		return rig.global_position + Vector3(0, 1.75 if not rig.sitting else 1.45, 0)
	return world(Vector3(3.6, 1.6, 3.0))


## The camera over casualty: high enough to take in the benches and the
## cubicles at once, sliding sideways with the doctor (goal, target).
func camera_pose(focus: Vector3) -> Array:
	var local := focus - position
	var at := world(Vector3(clampf(local.x, -3.6, 3.6), 0, clampf(local.z, -0.4, 0.4)))
	return [at + Vector3(0, 7.0, 7.6), at + Vector3(0, 0.5, -0.4)]

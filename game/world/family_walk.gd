class_name FamilyWalk
extends EyesWalk
## Eleven steps to the relatives' room, before the first family is told
## (EyesWalk "family"). Behind the glass it is still an ordinary evening:
## somebody is telling a story. Then the door opens, and the telling itself
## is the FamilyCard, as always.

const LONG := 9.2
const HALF := 1.2
const HIGH := 2.7

var door: Node3D
var faces: Array[AvatarRig] = []
## {"relation", "first", "sex", "age"} of whoever is told.
var who := {}
var _open := 0.0
var _opening := false
var _beat := 0.0
var _story := 0.0


func _init() -> void:
	super()
	# Nobody hurries here.
	brisk = 0.78
	stride = 0.64


func _build_place() -> void:
	air.background_color = Color("#1B2A2E")
	air.ambient_light_color = Color("#BFD2D6")
	air.ambient_light_energy = 0.36
	path.add_point(Vector3(0, 0, 0.2))
	path.add_point(Vector3(0, 0, -7.0))
	for index in 3:
		var z := 0.9 - index * 3.4 - 1.7
		LowPoly.put(self, LowPoly.box(Vector3(HALF * 2.0, 0.1, 3.4), TrolleyCorridor.FLOOR), Vector3(0, -0.05, z))
		LowPoly.put(self, LowPoly.box(Vector3(HALF * 2.0, 0.08, 3.4), TrolleyCorridor.CEILING), Vector3(0, HIGH, z))
		for side: float in [-1.0, 1.0]:
			var x := side * (HALF + 0.05)
			LowPoly.put(self, LowPoly.box(Vector3(0.1, 1.15, 3.4), TrolleyCorridor.WALL_LOW), Vector3(x, 0.575, z))
			LowPoly.put(self, LowPoly.box(Vector3(0.1, HIGH - 1.15, 3.4), TrolleyCorridor.WALL_HIGH), Vector3(x, 1.15 + (HIGH - 1.15) / 2.0, z))
			LowPoly.put(self, LowPoly.box(Vector3(0.02, 0.1, 3.4), TrolleyCorridor.SKIRT), Vector3(x - side * 0.06, 0.05, z))
	var tube := LowPoly.box(Vector3(0.08, 0.05, 1.1), Color("#E8F2F4"))
	tube.material_override = LowPoly.glow(Color("#DDEBEF"), 0.9)
	LowPoly.put(self, tube, Vector3(0, HIGH - 0.06, -2.4))
	lamp(Vector3(0, HIGH - 0.4, -2.0), Color("#DCE9EC"), 0.6, 5.0)
	_build_room()
	_build_door()


## The way in: a wall with a door, half of it glass.
func _build_door() -> void:
	var z := -LONG + 0.9
	for side: float in [-1.0, 1.0]:
		LowPoly.put(self, LowPoly.box(Vector3(HALF - 0.52, HIGH, 0.1), TrolleyCorridor.WALL_HIGH), Vector3(side * (0.52 + (HALF - 0.52) / 2.0), HIGH / 2.0, z))
		LowPoly.put(self, LowPoly.box(Vector3(0.07, 2.14, 0.16), Color("#7A5A3E")), Vector3(side * 0.53, 1.07, z))
	LowPoly.put(self, LowPoly.box(Vector3(1.12, HIGH - 2.1, 0.1), TrolleyCorridor.WALL_HIGH), Vector3(0, 2.1 + (HIGH - 2.1) / 2.0, z))
	LowPoly.put(self, LowPoly.box(Vector3(1.0, 0.2, 0.04), Color("#127C80")), Vector3(0, 2.3, z + 0.07))
	var sign := LabStation.label3d("RELATIVES' ROOM", 24, Color.WHITE, 0.0034)
	sign.position = Vector3(0, 2.3, z + 0.1)
	add_child(sign)
	door = LowPoly.joint(self, "Door", Vector3(-0.49, 0, z))
	var wood := Color("#A87B52")
	LowPoly.put(door, LowPoly.box(Vector3(0.98, 0.98, 0.045), wood), Vector3(0.49, 0.5, 0))
	LowPoly.put(door, LowPoly.box(Vector3(0.98, 0.1, 0.045), wood), Vector3(0.49, 2.02, 0))
	for x: float in [0.06, 0.92]:
		LowPoly.put(door, LowPoly.box(Vector3(0.12, 1.06, 0.045), wood), Vector3(x, 1.5, 0))
	var pane := LowPoly.box(Vector3(0.76, 0.98, 0.01), Color.WHITE)
	var clear := StandardMaterial3D.new()
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	clear.albedo_color = Color(0.9, 0.95, 0.94, 0.14)
	pane.material_override = clear
	LowPoly.put(door, pane, Vector3(0.49, 1.48, 0))
	LowPoly.put(door, LowPoly.box(Vector3(0.12, 0.26, 0.012), Color("#C7D3D6")), Vector3(0.86, 0.86, 0.028))
	var push := LabStation.label3d("PUSH", 20, Color("#26323A"), 0.0022)
	push.position = Vector3(0.86, 0.86, 0.036)
	door.add_child(push)


func _build_room() -> void:
	var near := -LONG + 0.85
	var far := near - 3.6
	LowPoly.put(self, LowPoly.box(Vector3(4.6, 0.1, 3.7), Color("#C9B79C")), Vector3(0, -0.05, (near + far) / 2.0))
	LowPoly.put(self, LowPoly.box(Vector3(4.6, HIGH, 0.1), Color("#F0DFC0")), Vector3(0, HIGH / 2.0, far))
	LowPoly.put(self, LowPoly.box(Vector3(4.6, 0.08, 3.7), Color("#EFE6D2")), Vector3(0, HIGH, (near + far) / 2.0))
	for side: float in [-1.0, 1.0]:
		LowPoly.put(self, LowPoly.box(Vector3(0.1, HIGH, 3.7), Color("#EAD7B6")), Vector3(side * 2.3, HIGH / 2.0, (near + far) / 2.0))
	LowPoly.put(self, LowPoly.box(Vector3(0.92, 0.34, 0.02), Color.WHITE), Vector3(0.05, 2.02, far + 0.07))
	var note := LabStation.label3d("PLEASE KEEP YOUR\nVOICE DOWN", 22, Color("#B33A3A"), 0.0029)
	note.position = Vector3(0.05, 2.02, far + 0.09)
	add_child(note)
	lamp(Vector3(0, 2.15, far + 1.7), Color("#FFD9A0"), 1.5, 4.8)
	LowPoly.put(self, HospitalProps.bench(2.3, Color("#8A6B9E")), Vector3(0, 0, far + 0.55))
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.9, 0.05, 0.5), Color("#A87B52"), 0.02), Vector3(0, 0.42, far + 1.5))
	for x: float in [-0.36, 0.36]:
		LowPoly.put(self, LowPoly.box(Vector3(0.05, 0.4, 0.42), Color("#7A5A3E")), Vector3(x, 0.2, far + 1.5))
	LowPoly.put(self, LowPoly.box(Vector3(0.2, 0.09, 0.12), Color("#8FD0B2")), Vector3(-0.16, 0.49, far + 1.5))
	LowPoly.put(self, LowPoly.cylinder(0.05, 0.05, 0.24, 8, Color("#C7D3D6")), Vector3(0.24, 0.56, far + 1.46))
	# Whoever will be told, in the middle of the story, and two who laugh.
	var sex := str(who.get("sex", "f"))
	var age := int(who.get("age", 48))
	var seats: Array = [[sex, age, 3, 0.0], ["f" if sex == "m" else "m", clampi(age - 14, 19, 70), 8, -0.74], ["f", clampi(age + 9, 24, 80), 5, 0.74]]
	for seat: Array in seats:
		var rig := stranger(str(seat[0]), int(seat[1]), int(seat[2]), Vector3(float(seat[3]), 0, far + 0.62), 0.0)
		rig.sitting = true
		rig.set_mood(AvatarConfig.Mood.HAPPY)
		faces.append(rig)
	faces[0].set_gesture("open_hands")
	faces[1].look_at_rig(faces[0])
	faces[2].look_at_rig(faces[0])


func _do(what: String) -> void:
	match what:
		"door":
			look_to(null)
		"open":
			_opening = true
			Sfx.play(self, "tick", -4.0)
			for rig in faces:
				rig.set_gesture("")
				rig.set_mood(AvatarConfig.Mood.WORRIED)
				rig.look_at_point(camera.global_position)


func _place(delta: float) -> void:
	if _opening:
		_open = minf(1.0, _open + delta * 0.8)
		door.rotation.y = smoothstep(0.0, 1.0, _open) * 1.35
	else:
		_story -= delta
		if _story <= 0.0:
			_story = 2.6
			faces[0].set_gesture("explain" if faces[0].gesture == "open_hands" else "open_hands")
			faces[1].set_gesture("", "nod")
	# The heart is the loudest thing here, and gets quicker towards the door.
	_beat -= delta
	if _beat <= 0.0 and not closing:
		var near := at / length()
		_beat = lerpf(0.98, 0.56, near)
		Sfx.play(self, "heartbeat", lerpf(-16.0, -5.0, near))

class_name NightWalk
extends EyesWalk
## Three in the morning on the first night (EyesWalk "night"): a tube of
## blood to the lab, down a corridor whose lights come on one at a time as
## somebody comes, and go off behind them.

const LONG := 23.5
const HALF := 1.35
const HIGH := 2.8
const TUBES := 6
const BENCH := Vector3(-1.02, 0, -6.6)
const SEATS := Vector3(1.02, 0, -11.2)
const MACHINE := Vector3(-0.98, 0, -15.4)

var tubes: Array[Dictionary] = []
var lab_hand: Node3D
var _sat := 0.0
var _sitting := false
var _hand_out := 0.0
var _handing := false
var _breath := 0.0
var _sleeper: AvatarRig
var _paper: Node3D


func _build_place() -> void:
	words["clock"] = profile.clock_text()
	air.background_color = Color("#0B1418")
	air.ambient_light_color = Color("#8FB0C4")
	air.ambient_light_energy = 0.26
	path.add_point(Vector3(0.05, 0, 0.2))
	path.add_point(Vector3(0.05, 0, -LONG + 1.35))
	_build_walls()
	for index in TUBES:
		_tube(index, -2.0 - index * 4.0)
	_build_people()
	_build_lab()
	var sample := Node3D.new()
	LowPoly.put(sample, LowPoly.cylinder(0.011, 0.011, 0.09, 8, Color("#8E1F2C")), Vector3(0.012, 0.055, -0.06), Vector3(0.2, 0, 0.25))
	LowPoly.put(sample, LowPoly.cylinder(0.014, 0.014, 0.026, 8, Color("#7A4FA3")), Vector3(-0.002, 0.108, -0.071), Vector3(0.2, 0, 0.25))
	hand("R", sample)


func _build_walls() -> void:
	# In four-metre lengths, so each is lit by the lamps nearest to it.
	var from := 1.0
	var index := 0
	while from > -LONG + 0.01:
		var long := minf(4.0, from + LONG)
		var z := from - long / 2.0
		LowPoly.put(self, LowPoly.box(Vector3(HALF * 2.0, 0.1, long), TrolleyCorridor.FLOOR.darkened(0.06 * (index % 2))), Vector3(0, -0.05, z))
		LowPoly.put(self, LowPoly.box(Vector3(HALF * 2.0, 0.08, long), TrolleyCorridor.CEILING), Vector3(0, HIGH, z))
		for side: float in [-1.0, 1.0]:
			var x := side * (HALF + 0.05)
			LowPoly.put(self, LowPoly.box(Vector3(0.1, 1.15, long), TrolleyCorridor.WALL_LOW), Vector3(x, 0.575, z))
			LowPoly.put(self, LowPoly.box(Vector3(0.1, HIGH - 1.15, long), TrolleyCorridor.WALL_HIGH), Vector3(x, 1.15 + (HIGH - 1.15) / 2.0, z))
			LowPoly.put(self, LowPoly.box(Vector3(0.02, 0.1, long), TrolleyCorridor.SKIRT), Vector3(x - side * 0.06, 0.05, z))
			LowPoly.put(self, LowPoly.box(Vector3(0.02, 0.04, long), TrolleyCorridor.SKIRT), Vector3(x - side * 0.06, 1.15, z))
		from -= long
		index += 1
	LowPoly.put(self, LowPoly.box(Vector3(HALF * 2.0 + 0.2, HIGH, 0.1), TrolleyCorridor.WALL_HIGH), Vector3(0, HIGH / 2.0, 1.05))
	for door: Array in [["PHYSIOTHERAPY", 1, 3.4], ["ECG", -1, 10.6], ["RECORDS", 1, 16.4], ["SLUICE", -1, 19.2]]:
		_door(str(door[0]), float(door[1]), float(door[2]))
	_wall_note("NO SPITTING.\nYES, YOU.", 1.0, 7.4)
	_wall_note("SILENCE\nPLEASE", -1.0, 3.2)
	# A clock over the way ahead.
	LowPoly.put(self, LowPoly.box(Vector3(1.1, 0.34, 0.06), Color("#1A272C")), Vector3(0, HIGH - 0.32, -19.6))
	var time := LabStation.label3d(profile.clock_text(), 60, Color("#FF7A4D"), 0.0045)
	time.position = Vector3(0, HIGH - 0.32, -19.56)
	add_child(time)


func _door(room: String, side: float, along: float) -> void:
	var x := side * (HALF - 0.005)
	LowPoly.put(self, LowPoly.box(Vector3(0.03, 2.2, 1.1), TrolleyCorridor.DOOR_FRAME), Vector3(x, 1.1, -along))
	LowPoly.put(self, LowPoly.box(Vector3(0.035, 2.05, 0.94), TrolleyCorridor.DOOR), Vector3(x, 1.03, -along))
	var label := LabStation.label3d(room, 26, Color("#20363D"), 0.0032)
	label.position = Vector3(x - side * 0.03, 2.35, -along)
	label.rotation.y = -side * PI / 2.0
	add_child(label)


func _wall_note(text: String, side: float, along: float) -> void:
	var x := side * (HALF - 0.005)
	LowPoly.put(self, LowPoly.box(Vector3(0.02, 0.62, 0.5), Color.WHITE), Vector3(x, 1.7, -along))
	var label := LabStation.label3d(text, 24, Color("#B33A3A"), 0.0026)
	label.position = Vector3(x - side * 0.02, 1.7, -along)
	label.rotation.y = -side * PI / 2.0
	add_child(label)


## A tube on the ceiling, off, with its lamp.
func _tube(index: int, z: float) -> void:
	var glass_ := LowPoly.box(Vector3(0.09, 0.05, 1.2), Color("#F4FBFF"))
	var lit := LowPoly.glow(Color("#F4FBFF"), 1.3)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#5C6B70")
	glass_.material_override = dark
	LowPoly.put(self, glass_, Vector3(0, HIGH - 0.07, z))
	var light := lamp(Vector3(0, HIGH - 0.45, z), Color("#EEF6F2"), 0.0, 5.6)
	tubes.append({"z": z, "glass": glass_, "lit": lit, "dark": dark, "lamp": light, "on": false, "since": 0.0, "bad": index == 3})


func _build_people() -> void:
	LowPoly.put(self, HospitalProps.bench(1.9, Color("#3E7FA8")), BENCH, Vector3(0, PI / 2, 0))
	_sleeper = stranger("m", 54, 7, BENCH + Vector3(0.0, 0.5, 0.0), 0.0)
	_sleeper.lying = true
	_sleeper.rotation = Vector3(-PI / 2, 0, 0)
	_sleeper.position = BENCH + Vector3(0.06, 0.6, 0.86)
	_sleeper.set_mood(AvatarConfig.Mood.TIRED)
	_paper = Node3D.new()
	LowPoly.put(_paper, LowPoly.box(Vector3(0.34, 0.012, 0.42), Color("#ECE7DA")), Vector3.ZERO, Vector3(0.05, 0, 0.12))
	for row in 5:
		LowPoly.put(_paper, LowPoly.box(Vector3(0.26, 0.004, 0.012), Color("#9A958A")), Vector3(0, 0.02, -0.14 + row * 0.06))
	LowPoly.put(self, _paper, BENCH + Vector3(0.06, 0.86, -0.66))
	for side: float in [-0.06, 0.06]:
		LowPoly.put(self, LowPoly.soft_box(Vector3(0.1, 0.07, 0.26), Color("#6B4A32"), 0.02), BENCH + Vector3(0.36, 0.04, 0.5 + side * 1.1), Vector3(0, PI / 2, 0))
	LowPoly.put(self, HospitalProps.seats(3, Color("#E8803A"), 0.72), SEATS, Vector3(0, -PI / 2, 0))
	var her := person("hema", SEATS + Vector3(-0.06, 0, 0.72), -PI / 2)
	her.sitting = true
	her.set_gesture("", "down")
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.2, 0.26, 0.3), Color("#C2417A"), 0.04), SEATS + Vector3(-0.42, 0.13, 1.15))
	LowPoly.put(self, HospitalProps.vending(), MACHINE, Vector3(0, PI / 2, 0))
	lamp(MACHINE + Vector3(0.75, 1.2, 0), Color("#FFB48A"), 0.55, 2.4)


## The lab's window at the far end: a hatch with a bell, a light on, and
## somebody awake behind it.
func _build_lab() -> void:
	var z := -LONG
	LowPoly.put(self, LowPoly.box(Vector3(HALF * 2.0 + 0.2, 1.05, 0.1), TrolleyCorridor.WALL_LOW), Vector3(0, 0.525, z))
	LowPoly.put(self, LowPoly.box(Vector3(HALF * 2.0 + 0.2, HIGH - 1.95, 0.1), TrolleyCorridor.WALL_HIGH), Vector3(0, 1.95 + (HIGH - 1.95) / 2.0, z))
	for side: float in [-1.0, 1.0]:
		LowPoly.put(self, LowPoly.box(Vector3(HALF - 0.55, 0.92, 0.1), TrolleyCorridor.WALL_HIGH), Vector3(side * (0.55 + (HALF - 0.55) / 2.0), 1.5, z))
	LowPoly.put(self, LowPoly.box(Vector3(1.3, 0.05, 0.42), Color("#C7D3D6")), Vector3(0, 1.05, z + 0.1))
	# The lab behind it: a wall of its own, and a counter.
	LowPoly.put(self, LowPoly.box(Vector3(4.4, HIGH, 0.04), Color("#D8E8D8")), Vector3(0, HIGH / 2.0, z - 1.3))
	LowPoly.put(self, LowPoly.box(Vector3(4.4, 0.06, 1.3), Color("#E8EEEA")), Vector3(0, 2.4, z - 0.68))
	LowPoly.put(self, LowPoly.box(Vector3(4.4, 0.08, 0.6), Color("#8FB3AA")), Vector3(0, 1.0, z - 1.0))
	for shelf in 2:
		for bottle in 6:
			LowPoly.put(self, LowPoly.cylinder(0.045, 0.045, 0.17, 7, [Color("#D9A766"), Color("#7FB7C9"), Color("#C96A6A")][(bottle + shelf) % 3]),
				Vector3(-0.45 + bottle * 0.18, 1.3 + shelf * 0.34, z - 1.15))
	var sign := LowPoly.box(Vector3(1.5, 0.3, 0.05), Color("#127C80"))
	LowPoly.put(self, sign, Vector3(0, 2.18, z + 0.07))
	var words_ := LabStation.label3d("LAB · 24 HOURS · RING ONCE", 24, Color.WHITE, 0.0036)
	words_.position = Vector3(0, 2.18, z + 0.1)
	add_child(words_)
	LowPoly.put(self, LowPoly.sphere(0.05, Color("#E2B93B"), 8, 4, true), Vector3(0.42, 1.08, z + 0.2))
	lamp(Vector3(0, 1.75, z - 0.6), Color("#FFF3D0"), 1.3, 3.6)
	lab_hand = Node3D.new()
	var skin := Color("#8A5A3C")
	LowPoly.put(lab_hand, LowPoly.cylinder(0.05, 0.06, 0.5, 8, Color("#F3F6F6")), Vector3(0, 0, -0.32), Vector3(PI / 2, 0, 0))
	LowPoly.put(lab_hand, LowPoly.soft_box(Vector3(0.09, 0.05, 0.11), skin, 0.02), Vector3.ZERO)
	for finger in 4:
		LowPoly.put(lab_hand, LowPoly.soft_box(Vector3(0.02, 0.028, 0.08), skin, 0.008), Vector3(-0.034 + finger * 0.0225, 0.0, 0.08))
	LowPoly.put(lab_hand, LowPoly.torus(0.013, 0.018, Color("#E2B93B"), 8, 4), Vector3(0.011, 0.0, 0.07), Vector3(PI / 2, 0, 0))
	LowPoly.put(lab_hand, LowPoly.box(Vector3(0.03, 0.004, 0.03), Color("#2C4E9E")), Vector3(-0.02, 0.026, 0.01))
	var thumb := LowPoly.joint(lab_hand, "Thumb", Vector3(-0.05, 0.01, 0.0))
	LowPoly.put(thumb, LowPoly.soft_box(Vector3(0.024, 0.024, 0.07), skin, 0.008), Vector3(0, 0, 0.03))
	LowPoly.put(self, lab_hand, Vector3(-0.1, 1.22, z - 0.45))


func sink() -> float:
	return -0.42 * _sat


func _do(what: String) -> void:
	match what:
		"sit":
			_sitting = true
			Sfx.play(self, "cloth", -10.0)
		"stand":
			_sitting = false
		"bottle":
			Sfx.play(self, "bottle", -4.0)
			look_to(MACHINE + Vector3(0.3, 0.9, 0))
		"hand":
			_handing = true
			look_to(Vector3(-0.05, 1.3, -LONG + 0.5))
			Sfx.play(self, "chime", -12.0)


func _place(delta: float) -> void:
	_sat = move_toward(_sat, 1.0 if _sitting else 0.0, delta * 1.3)
	_breath += delta
	if _paper != null and not GameSettings.current.reduce_motion:
		_paper.position.y = BENCH.y + 0.86 + sin(_breath * 1.5) * 0.012
	var here := camera.position.z
	for tube: Dictionary in tubes:
		var near: bool = float(tube["z"]) > here - 6.4 and float(tube["z"]) < here + 3.4
		if near != bool(tube["on"]):
			tube["on"] = near
			tube["since"] = 0.0
			if near:
				Sfx.play(self, "tube", -13.0)
		tube["since"] = float(tube["since"]) + delta
		var since := float(tube["since"])
		var shining := near
		if near and not GameSettings.current.reduce_motion:
			# Two tries before it catches; the bad one keeps thinking about it.
			shining = since > 0.34 or (since > 0.08 and since < 0.16)
			if bool(tube["bad"]) and fmod(since, 4.3) > 4.12:
				shining = false
		var glow_ := move_toward((tube["lamp"] as OmniLight3D).light_energy, 1.05 if shining else 0.0, delta * (14.0 if near else 2.5))
		(tube["lamp"] as OmniLight3D).light_energy = glow_
		(tube["lamp"] as OmniLight3D).visible = glow_ > 0.01
		(tube["glass"] as MeshInstance3D).material_override = tube["lit"] if shining else tube["dark"]
	if _look_at != null and pace > 0.2 and choices.is_empty() and not _held:
		if camera.position.z < MACHINE.z - 0.8:
			look_to(null)
	if _handing:
		_hand_out = minf(1.0, _hand_out + delta * 0.55)
		var reach := smoothstep(0.0, 0.45, _hand_out) - smoothstep(0.72, 1.0, _hand_out) * 0.55
		lab_hand.position = Vector3(-0.1, 1.24, -LONG - 0.45 + reach * 1.2)
		if _hand_out > 0.45:
			drop_hand("R")
			(lab_hand.get_node("Thumb") as Node3D).rotation.x = -PI / 2 * smoothstep(0.5, 0.68, _hand_out)

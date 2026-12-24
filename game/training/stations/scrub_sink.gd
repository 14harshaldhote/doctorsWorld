class_name ScrubSink
extends LabStation
## Scrub in: a theatre sink with a tap, soap, sterile towels, a gown and a
## box of gloves, and the doctor's own hands over the basin in close-up.
## The hands get wet, foam up, rub while an area is scrubbed, dry off, go
## into gown sleeves and finally into gloves.

const GOWN := Color("#6E9FD1")
const GLOVE := Color("#E7D3A2")
const FOAM := Color("#FBFDFD")
const WATER := Color("#BFE7F0")
## How far each hand is from the middle, and where the tap's water falls.
const APART := 0.068
const UNDER_THE_TAP := -0.02
const READY := 0.08

var look: AvatarConfig
## The area being scrubbed now ("" when not scrubbing): set by the screen.
var scrubbing := ""
var hands: Node3D
var _hand := {}
var _skin: Array[MeshInstance3D] = []
var _nails: Array[MeshInstance3D] = []
var _sleeves: Array[MeshInstance3D] = []
var _foam: Array[Node3D] = []
var _drips: Array[Node3D] = []
var _water: Node3D
var _towel: Node3D
var _clock := 0.0
var _rub := 0.0


func _init(for_look: AvatarConfig = null) -> void:
	id = "scrub"
	name = "ScrubSink"
	look = for_look if for_look != null else AvatarConfig.new()
	trainer_spot = Vector3(-1.05, 0, 0.5)
	close_from = Vector3(0.0, 1.66, 0.7)
	close_at = Vector3(0.02, 1.13, -0.1)
	close_offset = 0.1
	tag_point = Vector3(0, 1.45, 0.1)
	footprints = [Rect2(-0.8, -0.6, 1.95, 0.9)]


func _build() -> void:
	# Cabinet, steel trough and a tiled splashback.
	LowPoly.put(self, LowPoly.box(Vector3(1.3, 0.86, 0.6), WHITE), Vector3(0, 0.43, -0.25))
	LowPoly.put(self, LowPoly.box(Vector3(1.32, 0.06, 0.62), TEAL), Vector3(0, 0.03, -0.25))
	# The trough: four walls and a floor with its drain, open at the top.
	for wall: Array in [[Vector3(1.3, 0.24, 0.045), Vector3(0, 0.97, 0.04)], [Vector3(1.3, 0.24, 0.045), Vector3(0, 0.97, -0.5375)],
			[Vector3(0.045, 0.24, 0.6), Vector3(-0.6275, 0.97, -0.25)], [Vector3(0.045, 0.24, 0.6), Vector3(0.6275, 0.97, -0.25)]]:
		LowPoly.put(self, LowPoly.soft_box(wall[0], STEEL, 0.012), wall[1])
	LowPoly.put(self, LowPoly.box(Vector3(1.25, 0.02, 0.56), STEEL.darkened(0.16)), Vector3(0, 0.885, -0.25))
	LowPoly.put(self, LowPoly.cylinder(0.045, 0.045, 0.012, 12, STEEL_DARK), Vector3(0, 0.898, -0.24))
	LowPoly.put(self, LowPoly.cylinder(0.03, 0.03, 0.014, 10, Color("#4A585C")), Vector3(0, 0.898, -0.24))
	LowPoly.put(self, LowPoly.box(Vector3(1.4, 1.0, 0.06), Color("#DDEFEE")), Vector3(0, 1.5, -0.55))
	for row in 4:
		for column in 6:
			if (row + column) % 2 == 0:
				LowPoly.put(self, LowPoly.box(Vector3(0.22, 0.22, 0.01), Color("#C7E6E3")),
					Vector3(-0.575 + column * 0.23, 1.12 + row * 0.23, -0.515))
	# A gooseneck tap worked by the elbow.
	LowPoly.put(self, LowPoly.cylinder(0.02, 0.02, 0.36, 6, STEEL_DARK), Vector3(0, 1.26, -0.44))
	LowPoly.put(self, LowPoly.cylinder(0.016, 0.016, 0.4, 6, STEEL_DARK), Vector3(0, 1.43, -0.25), Vector3(PI / 2, 0, 0))
	LowPoly.put(self, LowPoly.cylinder(0.018, 0.012, 0.07, 6, STEEL_DARK), Vector3(0, 1.4, -0.06))
	LowPoly.put(self, LowPoly.box(Vector3(0.24, 0.025, 0.03), STEEL), Vector3(0.12, 1.26, -0.44), Vector3(0, 0, -0.3))
	_water = LowPoly.joint(self, "Water", Vector3(0, 1.2, -0.06))
	var stream := LowPoly.cylinder(0.011, 0.016, 0.49, 7, WATER)
	stream.material_override = LowPoly.glow(WATER, 0.6)
	LowPoly.put(_water, stream, Vector3(0, -0.065, 0))
	# Where it lands: a film of water running to the drain.
	for pool: Array in [[0.1, Vector3(0, -0.303, -0.06), 0.35], [0.055, Vector3(0, -0.3, -0.01), 0.6]]:
		var film := LowPoly.cylinder(float(pool[0]), float(pool[0]), 0.003, 12, WATER)
		film.material_override = LowPoly.glow(WATER, float(pool[2]))
		LowPoly.put(_water, film, pool[1], Vector3.ZERO, Vector3(0.75, 1.0, 1.5))
	_water.visible = false
	# Soap and a brush tray on the splashback.
	var soap := LowPoly.joint(self, "Soap", Vector3(-0.48, 1.32, -0.48))
	LowPoly.put(soap, LowPoly.box(Vector3(0.12, 0.2, 0.08), WHITE), Vector3.ZERO)
	LowPoly.put(soap, LowPoly.box(Vector3(0.08, 0.06, 0.02), Color("#F07C5A")), Vector3(0, 0.03, 0.045))
	LowPoly.put(soap, LowPoly.box(Vector3(0.03, 0.04, 0.06), STEEL_DARK), Vector3(0, -0.12, 0.02))
	var poster := label3d("HANDS UP.\nWATER DOWN.", 44, TEAL, 0.0035)
	poster.position = Vector3(0.38, 1.82, -0.51)
	add_child(poster)
	# A side trolley: sterile towels, a folded gown, a box of gloves.
	var side := LowPoly.joint(self, "Side", Vector3(0.92, 0, -0.18))
	table(side, Vector3(0.5, 0.88, 0.5))
	for index in 3:
		LowPoly.put(side, LowPoly.box(Vector3(0.18, 0.025, 0.16), Color("#3E8E7A").lightened(index * 0.06)),
			Vector3(-0.1, 0.9 + index * 0.026, -0.1))
	LowPoly.put(side, LowPoly.box(Vector3(0.22, 0.07, 0.18), GOWN), Vector3(0.08, 0.93, 0.08))
	LowPoly.put(side, LowPoly.box(Vector3(0.16, 0.08, 0.1), WHITE), Vector3(-0.1, 0.94, 0.13))
	LowPoly.put(side, LowPoly.box(Vector3(0.1, 0.03, 0.005), Color("#4FA0D8")), Vector3(-0.1, 0.95, 0.183))
	# The towel goes round both hands, with the fingers out at the top.
	_towel = LowPoly.joint(self, "Towel", Vector3(0, 1.235, READY + 0.004), Vector3(-0.74, 0, 0))
	LowPoly.put(_towel, LowPoly.soft_box(Vector3(0.235, 0.11, 0.062), Color("#3E8E7A"), 0.022), Vector3(0, 0.012, 0))
	for fold: Array in [[-0.05, 0.05], [0.03, -0.09], [0.085, 0.04]]:
		LowPoly.put(_towel, LowPoly.soft_box(Vector3(0.05, 0.1, 0.012), Color("#4C9D88"), 0.005), Vector3(float(fold[0]), 0.008, 0.032), Vector3(0, 0, float(fold[1])))
	LowPoly.put(_towel, LowPoly.soft_box(Vector3(0.12, 0.1, 0.02), Color("#37806E"), 0.008), Vector3(-0.045, -0.075, 0.014), Vector3(0.12, 0, 0.06))
	_towel.visible = false
	_build_hands()
	LowPoly.put(self, LowPoly.shadow_blob(0.8, Vector2(1.0, 0.45)), Vector3(0, 0, -0.25))


## The doctor's forearms and hands, held fingertips up over the basin, seen
## from their backs.
func _build_hands() -> void:
	hands = LowPoly.joint(self, "Hands", Vector3(0, 1.2, READY))
	var skin := look.skin_colour()
	var scrubs := look.scrubs_colour()
	var rng := SeededRandom.new(5)
	for side: String in ["L", "R"]:
		var mirror := -1.0 if side == "L" else 1.0
		var wrist := LowPoly.joint(hands, "Hand" + side, Vector3(APART * mirror, 0, 0), Vector3(-0.74, -0.22 * mirror, 0.14 * mirror))
		_hand[side] = wrist
		var made := _hand_mesh(mirror, skin)
		wrist.add_child(made)
		_skin.append(made)
		var nails := _nail_mesh(mirror, skin.lerp(Color("#F6D9CC"), 0.55))
		wrist.add_child(nails)
		_nails.append(nails)
		var arm := LowPoly.cylinder(0.0265, 0.04, 0.27, 8, skin)
		LowPoly.put(wrist, arm, Vector3(0, -0.128, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
		_skin.append(arm)
		var sleeve := LowPoly.cylinder(0.045, 0.05, 0.12, 8, scrubs)
		LowPoly.put(wrist, sleeve, Vector3(0, -0.24, 0))
		_sleeves.append(sleeve)
		# Foam, hidden until the soap: on the hand itself, so it goes with it.
		for index in 13:
			var bubble := LowPoly.sphere(0.0065 + rng.next_float() * 0.0085, FOAM, 6, 4)
			LowPoly.put(wrist, bubble, Vector3((rng.next_float() - 0.5) * 0.085, -0.045 + rng.next_float() * 0.17,
				0.013 + rng.next_float() * 0.006), Vector3.ZERO, Vector3(1.0, 1.0, 0.7))
			bubble.visible = false
			_foam.append(bubble)
	for index in 4:
		var drip := LowPoly.sphere(0.006, WATER, 5, 3)
		drip.material_override = LowPoly.glow(WATER, 0.5)
		LowPoly.put(hands, drip, Vector3(-0.09 + index * 0.06, -0.18, 0.02))
		drip.visible = false
		_drips.append(drip)


## Where a finger starts, how it stands and how long its two halves are:
## [place, lean to the side, near half, far half, width]. The thumb is last.
static func _digits(mirror: float) -> Array:
	var made := []
	for finger in 4:
		# The first finger is on the thumb's side, the inner one here.
		var across := (finger - 1.5) * 0.0196 * mirror
		var far: float = [0.047, 0.053, 0.05, 0.039][finger]
		made.append([Vector3(across, 0.092 - absf(finger - 1.2) * 0.002, 0.0), -across * 3.4, far * 0.54, far * 0.52, 0.0168])
	made.append([Vector3(-0.031 * mirror, 0.032, 0.002), 0.72 * mirror, 0.034, 0.028, 0.0205])
	return made


## How the two halves of a finger stand: the far one bent a little inwards.
static func _halves(digit: Array) -> Array[Transform3D]:
	var up := Basis(Vector3.BACK, float(digit[1])) * Basis(Vector3.RIGHT, -0.1)
	var bent := up * Basis(Vector3.RIGHT, -0.26)
	var from: Vector3 = digit[0]
	var joint_at := from + up * Vector3(0, float(digit[2]), 0)
	# finger_into() hangs down: turned over, it stands up.
	var over := Basis(Vector3.BACK, PI)
	return [Transform3D(up * over, from + up * Vector3(0, float(digit[2]) / 2.0, 0)),
		Transform3D(bent * over, joint_at + bent * Vector3(0, float(digit[3]) / 2.0 - 0.003, 0))]


func _hand_mesh(mirror: float, colour: Color) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	LowPoly.soft_into(tool, Transform3D(Basis.IDENTITY, Vector3(0, 0.056, 0)), Vector3(0.08, 0.082, 0.028), 0.009)
	# The heel of the hand, down to the wrist.
	LowPoly.soft_into(tool, Transform3D(Basis.IDENTITY, Vector3(-0.004 * mirror, 0.014, 0)), Vector3(0.062, 0.05, 0.031), 0.01)
	for digit: Array in _digits(mirror):
		var wide: float = digit[4]
		var halves := _halves(digit)
		LowPoly.finger_into(tool, halves[0], Vector3(wide, float(digit[2]) + 0.006, 0.0195), 0.93)
		LowPoly.soft_into(tool, halves[1], Vector3(wide * 0.93, float(digit[3]), 0.0175), 0.0045)
	tool.generate_normals()
	var made := MeshInstance3D.new()
	made.name = "Skin"
	made.mesh = tool.commit()
	made.material_override = LowPoly.material(colour)
	return made


func _nail_mesh(mirror: float, colour: Color) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for digit: Array in _digits(mirror):
		var far: Transform3D = _halves(digit)[1]
		var long: float = digit[3]
		LowPoly.soft_into(tool, far * Transform3D(Basis.IDENTITY, Vector3(0, -long * 0.29, 0.0082)),
			Vector3(float(digit[4]) * 0.62, long * 0.36, 0.0035), 0.0012)
	tool.generate_normals()
	var made := MeshInstance3D.new()
	made.name = "Nails"
	made.mesh = tool.commit()
	made.material_override = LowPoly.material(colour)
	return made


func reset_task(_task: TrainingTask) -> void:
	scrubbing = ""
	_rub = 0.0
	_clock = 0.0


func show_task(task: TrainingTask, delta: float) -> void:
	var scrub := task as ScrubTask
	if scrub == null:
		return
	_clock += delta
	var stage := scrub.stage
	_water.visible = stage >= 1 and stage < 4
	_towel.visible = stage == 5
	var soaped := stage == 2
	var amount := float(scrub.areas_done()) / ScrubTask.AREAS.size()
	for index in _foam.size():
		var bubble := _foam[index]
		bubble.visible = soaped and index % 13 < 6 + int(amount * 7)
		bubble.scale = Vector3(1.0, 1.0, 0.7) * (0.8 + 0.35 * amount + 0.1 * sin(_clock * 6.0 + index))
	var wet := stage >= 1 and stage < 5
	for index in _drips.size():
		var drip := _drips[index]
		drip.visible = wet
		drip.position.y = -0.18 - fposmod(_clock * 0.5 + index * 0.27, 0.6) * 0.3
	var sleeve_colour := GOWN if stage >= 6 else look.scrubs_colour()
	for sleeve in _sleeves:
		set_colour(sleeve, sleeve_colour)
		sleeve.scale = Vector3(1, 2.2, 1) if stage >= 6 else Vector3.ONE
		sleeve.position.y = -0.16 if stage >= 6 else -0.24
	var hand_colour := GLOVE if stage >= 7 else look.skin_colour()
	for part in _skin:
		set_colour(part, hand_colour)
	for nail in _nails:
		nail.visible = stage < 7
	# Under the water to get wet and to rinse, out of it for the scrubbing.
	var under := stage == 1 or stage == 3
	hands.position.z = move_toward(hands.position.z, UNDER_THE_TAP if under else READY, delta * 0.5)
	var apart := 0.052 if under else APART
	# Rub the hands together while an area is held.
	var target := 1.0 if not scrubbing.is_empty() and soaped else 0.0
	_rub = move_toward(_rub, target, delta * 6.0)
	var swing := sin(_clock * 15.0) * 0.022 * _rub
	(_hand["L"] as Node3D).position = Vector3(-apart + 0.03 * _rub + swing, 0.01 * sin(_clock * 15.0) * _rub, 0.036 * _rub)
	(_hand["R"] as Node3D).position = Vector3(apart - 0.03 * _rub - swing, 0, 0)

class_name StoryRoom
extends Node3D
## The rooms of Riverside a doctor only sees when something is wrong
## (1.39.0): the records room, the morgue, the water tanks on the roof, the
## medicine store, Theatre 4, the back stairs, the purchase office, the
## quiet room and the ambulance bay.
##
## Every room has the layout of an evening's places (EveningSet), so a talk
## is staged the same way in all of them: the doctor stands front right at
## "you", the others at "g1" to "g4" facing them, "door" is where somebody
## comes in, and some rooms have a place of their own ("bed", "seat"). The
## ward shows them far below its floor, like the seminar room; an evening
## builds them on their own.

const PLACES := ["records", "morgue", "tanks", "store", "theatre4", "stairs", "lift", "office", "quiet", "bay"]
const TITLES := {"records": "Records room", "morgue": "Morgue", "tanks": "The roof", "store": "Medicine store",
	"theatre4": "Theatre 4", "stairs": "Back stairs", "lift": "Back stairs", "office": "Purchase office", "quiet": "The quiet room",
	"bay": "Ambulance bay"}
const YOU := Vector3(1.3, 0, 0.75)
const GUESTS := [Vector3(-0.3, 0, -0.35), Vector3(-1.35, 0, 0.1), Vector3(-2.4, 0, -0.05), Vector3(0.65, 0, -1.75)]
const DOOR := Vector3(3.7, 0, -1.6)
## Each room's own places: {name: [spot, facing, "sit" or "lie" or ""]}.
const SPOTS := {
	"quiet": {"seat": [Vector3(-0.9, 0.02, -0.75), 0.75, "sit"], "beside": [Vector3(-2.05, 0, -0.35), 1.1, ""]},
	"records": {"seat": [Vector3(-1.05, 0, -1.25), 0.45, "sit"]},
	"office": {"seat": [Vector3(-0.85, 0, -1.7), 0.35, "sit"]},
	"stairs": {"seat": [Vector3(-2.3, 0, -1.9), 0.4, "sit"]},
	"lift": {"seat": [Vector3(-2.3, 0, -1.9), 0.4, "sit"]},
	"bay": {"seat": [Vector3(-0.75, 0.34, -0.95), 0.6, "sit"]},
	"theatre4": {"table": [Vector3(0.12, 0.98, -0.75), PI / 2, "lie"]},
	"tanks": {"edge": [Vector3(-1.75, 0.45, -1.35), 0.6, "sit"]},
	"morgue": {"drawer": [Vector3(-2.08, 0.5, -2.62), PI, "lie"]},
}
## What a room can do in a scene ({"do": "room", "what": ...}).
const ACTS := {"morgue": ["drawer"], "stairs": ["paint"]}
## How far drawer four slides out, and how long it takes.
const DRAWER_OUT := 1.62
const DRAWER_TIME := 1.5
## [sky, light, how much, the sun's colour, how much] for each room.
const LIGHTS := {
	"records": [Color("#15120E"), Color("#C9B48E"), 0.3, Color("#FFD9A0"), 0.34],
	"morgue": [Color("#0C1418"), Color("#A9C6D6"), 0.36, Color("#CFE6F2"), 0.36],
	"tanks": [Color("#0D1826"), Color("#8FA6C8"), 0.34, Color("#B8C8F0"), 0.4],
	"store": [Color("#121815"), Color("#CFE0D2"), 0.42, Color("#EAF6E8"), 0.46],
	"theatre4": [Color("#0F1D1E"), Color("#DDEFEF"), 0.52, Color("#F4FFFF"), 0.6],
	"stairs": [Color("#0B1014"), Color("#A4B7B4"), 0.3, Color("#D5E6DC"), 0.32],
	"lift": [Color("#0D1215"), Color("#BFC9BE"), 0.36, Color("#F1E6D0"), 0.38],
	"office": [Color("#1A1410"), Color("#E0CDB0"), 0.42, Color("#FFE3B8"), 0.5],
	"quiet": [Color("#1A1613"), Color("#E6D3BE"), 0.42, Color("#FFE4C4"), 0.46],
	"bay": [Color("#0A121C"), Color("#8399B8"), 0.32, Color("#AFC2E8"), 0.34],
}
## The roof in the morning, under a white sky.
const DAYLIGHT := [Color("#BCD0DA"), Color("#DCE6EC"), 0.62, Color("#FFF3DC"), 0.95]
const TALK := {"from": Vector3(2.5, 1.95, 4.5), "at": Vector3(-0.35, 1.08, -0.45), "fov": 38.0, "offset": 0.5}
const WIDE := {"from": Vector3(4.3, 2.9, 6.6), "at": Vector3(-0.7, 1.0, -0.5), "fov": 46.0}
const STEEL := Color("#9AA5AB")
const PAPER := Color("#EFE6D2")

var place := "records"
## By day (only the roof can tell).
var by_day := false
var _clock := 0.0
## Lamps that flicker: [light or glowing mesh, how badly].
var _flicker: Array = []
var _swing: Node3D
var _rain: Array[MeshInstance3D] = []
## The paper on the lift, until somebody important needs it (stairs).
var _notice: Node3D
## Drawer four: its tray, who is on it, and how far it is out (0 to 1).
var _drawer: Node3D
var _drawer_door: Node3D
var _in_drawer: AvatarRig
var _drawer_out := 0.0
var _drawer_goes := false


func _init(where: String = "records", daytime: bool = false) -> void:
	place = where if where in PLACES else "records"
	by_day = daytime
	name = "Room" + place.capitalize().replace(" ", "")
	match place:
		"records":
			_build_records()
		"morgue":
			_build_morgue()
		"tanks":
			_build_tanks()
		"store":
			_build_store()
		"theatre4":
			_build_theatre()
		"stairs":
			_build_stairs()
		"lift":
			_build_stairs(true)
		"office":
			_build_office()
		"quiet":
			_build_quiet()
		"bay":
			_build_bay()


static func has(where: String) -> bool:
	return where in PLACES


static func title(where: String) -> String:
	return str(TITLES.get(where, "Riverside"))


## Where a named place is in this room, or null.
func mark(which: String) -> Variant:
	if which == "you":
		return position + YOU
	if which == "door":
		return position + DOOR
	if which.begins_with("g") and which.substr(1).is_valid_int():
		return position + (GUESTS[clampi(int(which.substr(1)) - 1, 0, GUESTS.size() - 1)] as Vector3)
	var own: Dictionary = SPOTS.get(place, {})
	return position + ((own[which] as Array)[0] as Vector3) if own.has(which) else null


## Which way somebody at a named place faces (radians): the doctor looks at
## the others and they look at the doctor.
func facing(which: String) -> float:
	var own: Dictionary = SPOTS.get(place, {})
	if own.has(which):
		return float((own[which] as Array)[1])
	if which == "you":
		return atan2(-0.6 - YOU.x, -0.2 - YOU.z)
	var at: Vector3 = (mark(which) as Vector3) - position
	return atan2(YOU.x - at.x, YOU.z - at.z)


## "sit", "lie" or "": how somebody is at a named place.
func pose(which: String) -> String:
	var own: Dictionary = SPOTS.get(place, {})
	return str((own[which] as Array)[2]) if own.has(which) else ""


## Puts somebody at a named place, standing, sitting or lying as it asks.
func seat(rig: AvatarRig, which: String) -> void:
	var how := pose(which)
	rig.position = mark(which)
	rig.sitting = how == "sit"
	rig.lying = how == "lie"
	rig.moving = 0.0
	rig.rotation = Vector3(-PI / 2 if how == "lie" else 0.0, facing(which), 0)
	# Asleep, or something that looks very much like it.
	rig.unconscious = how == "lie"
	if which == "drawer":
		_in_drawer = rig
		_slide_drawer()


## Something the room does in a scene (ACTS). Returns the seconds to wait.
func act(what: String) -> float:
	if what not in ACTS.get(place, []):
		push_error("%s cannot do %s" % [title(place), what])
		return 0.0
	match what:
		"drawer":
			_drawer_goes = true
			return DRAWER_TIME + 0.3
		"paint":
			_paint_stairs()
	return 0.0


func _slide_drawer() -> void:
	var out := smoothstep(0.0, 1.0, _drawer_out) * DRAWER_OUT
	if _drawer != null:
		_drawer.position.z = out
		_drawer_door.rotation.y = -1.95 * minf(1.0, _drawer_out * 2.2)
	if _in_drawer != null and is_instance_valid(_in_drawer):
		# Feet first, so the head is the last thing in and the first out.
		var inside: Vector3 = ((SPOTS["morgue"] as Dictionary)["drawer"] as Array)[0]
		_in_drawer.position = position + inside + Vector3(0, 0, out - DRAWER_OUT)
		_in_drawer.visible = _drawer_out > 0.02


## The camera for a talk: [from, at].
func camera_pose() -> Array:
	return [position + (TALK["from"] as Vector3), position + (TALK["at"] as Vector3)]


## The room's own light.
func light(environment: Environment, sun: DirectionalLight3D) -> void:
	var with := lights()
	environment.background_color = with[0]
	environment.ambient_light_color = with[1]
	environment.ambient_light_energy = with[2]
	if sun != null:
		sun.light_color = with[3]
		sun.light_energy = with[4]


## [sky, light, how much, the sun's colour, how much] here and now.
func lights() -> Array:
	return DAYLIGHT if by_day and place == "tanks" else LIGHTS[place]


func tick(delta: float) -> void:
	_clock += delta
	if _drawer_goes and _drawer_out < 1.0:
		_drawer_out = minf(1.0, _drawer_out + delta / DRAWER_TIME)
		_slide_drawer()
	if _swing != null:
		_swing.rotation.z = sin(_clock * 0.9) * 0.05
	for entry: Array in _flicker:
		var on := sin(_clock * 13.0) + sin(_clock * 7.3) + sin(_clock * 1.7) * 1.6 > -2.9 + float(entry[1])
		(entry[0] as Node3D).visible = on
	for index in _rain.size():
		var drop := _rain[index]
		drop.position.y = 3.6 - fmod(_clock * 5.2 + index * 0.731, 3.7)


# --- Pieces ---------------------------------------------------------------------------

func _box(size: Vector3, colour: Color, at: Vector3, turn: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var made := LowPoly.box(size, colour)
	LowPoly.put(parent if parent != null else self, made, at, turn)
	return made


func _round(top: float, bottom: float, height: float, colour: Color, at: Vector3, sides: int = 10,
		turn: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var made := LowPoly.cylinder(top, bottom, height, sides, colour)
	LowPoly.put(parent if parent != null else self, made, at, turn)
	return made


func _glow(size: Vector3, colour: Color, at: Vector3, energy: float = 0.9, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var made := LowPoly.box(size, colour)
	made.material_override = LowPoly.glow(colour, energy)
	LowPoly.put(self, made, at, turn)
	return made


func _lamp(at: Vector3, colour: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = colour
	light.light_energy = energy
	light.omni_range = reach
	add_child(light)
	return light


func _sign(text: String, at: Vector3, size: int, colour: Color, turn: float = 0.0) -> Label3D:
	var made := LabStation.label3d(text, size, colour)
	made.position = at
	made.rotation.y = turn
	add_child(made)
	return made


## A floor, a back wall and two sides reaching past what the shots see, and
## a ceiling (none: open to the sky). doorway: the back wall has a hole in it
## there (left and right edge, and how high).
func _shell(wall: Color, ground: Color, ceiling: bool = true, doorway: Vector3 = Vector3.ZERO) -> void:
	_box(Vector3(14, 0.1, 14), ground, Vector3(1.2, -0.05, 3.4))
	if doorway == Vector3.ZERO:
		_box(Vector3(12, 3.3, 0.2), wall, Vector3(1.2, 1.65, -3.1))
	else:
		for part: Vector2 in [Vector2(-4.8, doorway.x), Vector2(doorway.y, 7.2)]:
			_box(Vector3(part.y - part.x, 3.3, 0.2), wall, Vector3((part.x + part.y) / 2.0, 1.65, -3.1))
		_box(Vector3(doorway.y - doorway.x, 3.3 - doorway.z, 0.2), wall, Vector3((doorway.x + doorway.y) / 2.0, (3.3 + doorway.z) / 2.0, -3.1))
	_box(Vector3(0.2, 3.3, 13), wall.darkened(0.08), Vector3(-4.6, 1.65, 3.4))
	_box(Vector3(0.2, 3.3, 13), wall.darkened(0.12), Vector3(7.0, 1.65, 3.4))
	_box(Vector3(12, 3.3, 0.2), wall.darkened(0.12), Vector3(1.2, 1.65, 9.9))
	if ceiling:
		_box(Vector3(12, 0.12, 13.2), wall.darkened(0.3), Vector3(1.2, 3.36, 3.4))


func _tube(at: Vector3, bad: float = 0.0) -> void:
	_box(Vector3(1.3, 0.06, 0.14), Color("#C9CED2"), at + Vector3(0, 0.05, 0))
	var tube := _glow(Vector3(1.2, 0.045, 0.06), Color("#EAF6F2"), at, 1.5)
	var light := _lamp(at - Vector3(0, 0.35, -0.2), Color("#E3F2EA"), 0.75, 6.0)
	if bad > 0.0:
		_flicker.append([tube, bad])
		_flicker.append([light, bad])


# --- The rooms --------------------------------------------------------------------------

## Steel racks of files tied with red string, a clerk's desk, and one bulb.
## One shelf is dusted.
func _build_records() -> void:
	_shell(Color("#6E6553"), Color("#5A5348"))
	var rng := SeededRandom.new(4107)
	for rack in 4:
		var at := Vector3(-3.55 + rack * 1.75, 0, -2.55)
		for side: float in [-0.76, 0.76]:
			_box(Vector3(0.05, 2.5, 0.5), Color("#59646A"), at + Vector3(side, 1.25, 0))
		for shelf in 5:
			var y := 0.18 + shelf * 0.54
			_box(Vector3(1.52, 0.035, 0.5), Color("#59646A"), at + Vector3(0, y, 0))
			if rack == 2 and shelf == 3:
				# The dusted one: three files, standing straight.
				for index in 3:
					_box(Vector3(0.08, 0.36, 0.3), Color("#D9C08C"), at + Vector3(-0.6 + index * 0.1, y + 0.2, 0.04))
				continue
			var x := -0.68
			while x < 0.62:
				var wide := 0.06 + rng.next_float() * 0.08
				var tall := 0.3 + rng.next_float() * 0.14
				_box(Vector3(wide, tall, 0.34), (rng.pick([PAPER, Color("#D8C39A"), Color("#C7AE80"), Color("#B9A98C")]) as Color).darkened(rng.next_float() * 0.25),
					at + Vector3(x + wide / 2.0, y + 0.02 + tall / 2.0, 0.04), Vector3(0, 0, (rng.next_float() - 0.5) * 0.12))
				if rng.next_float() < 0.4:
					_box(Vector3(wide + 0.01, 0.014, 0.36), Color("#A8322B"), at + Vector3(x + wide / 2.0, y + 0.16, 0.04))
				x += wide + 0.012
	# Files that never made it to a shelf.
	for index in 7:
		_box(Vector3(0.42, 0.07, 0.32), PAPER.darkened(0.06 * index), Vector3(2.75, 0.04 + index * 0.072, -1.55),
			Vector3(0, 0.12 * (index % 3) - 0.1, 0))
	var desk := LowPoly.joint(self, "Desk", Vector3(-0.95, 0, -0.62), Vector3(0, 0.12, 0))
	_box(Vector3(1.5, 0.05, 0.68), Color("#7A5038"), Vector3(0, 0.74, 0), Vector3.ZERO, desk)
	for x: float in [-0.68, 0.68]:
		_box(Vector3(0.07, 0.72, 0.6), Color("#5F3D2A"), Vector3(x, 0.36, 0), Vector3.ZERO, desk)
	_box(Vector3(0.44, 0.05, 0.32), Color("#2F4B3A"), Vector3(-0.1, 0.79, 0.06), Vector3(0, 0.1, 0), desk)
	_box(Vector3(0.4, 0.012, 0.29), PAPER, Vector3(-0.1, 0.822, 0.06), Vector3(0, 0.1, 0), desk)
	_round(0.035, 0.04, 0.09, Color("#B0733F"), Vector3(0.52, 0.81, 0.14), 8, Vector3.ZERO, desk)
	_round(0.05, 0.08, 0.03, Color("#2E3A3F"), Vector3(-0.58, 0.78, -0.12), 8, Vector3.ZERO, desk)
	_round(0.012, 0.012, 0.32, Color("#2E3A3F"), Vector3(-0.58, 0.93, -0.12), 6, Vector3.ZERO, desk)
	_round(0.05, 0.13, 0.12, Color("#2F6B4F"), Vector3(-0.5, 1.1, -0.1), 10, Vector3(0, 0, -0.3), desk)
	_lamp(Vector3(-1.35, 1.25, -0.45), Color("#FFCF87"), 1.2, 3.2)
	_swing = LowPoly.joint(self, "Bulb", Vector3(0.4, 3.3, -0.4))
	_round(0.008, 0.008, 0.6, Color("#1E1E1E"), Vector3(0, -0.3, 0), 4, Vector3.ZERO, _swing)
	var bulb := LowPoly.sphere(0.06, Color("#FFE2A8"), 8, 6)
	bulb.material_override = LowPoly.glow(Color("#FFE2A8"), 2.0)
	LowPoly.put(_swing, bulb, Vector3(0, -0.64, 0))
	_lamp(Vector3(0.4, 2.4, -0.2), Color("#FFD796"), 0.9, 5.5)
	# Damp, coming up from the floor.
	for index in 5:
		_box(Vector3(0.9 + 0.3 * (index % 2), 0.5 - 0.07 * index, 0.01), Color("#5B5444"), Vector3(-4.0 + index * 2.1, 0.2, -2.985))
	_sign("NO FILE LEAVES THIS ROOM", Vector3(1.5, 2.95, -2.97), 44, Color("#D9C9A2"))


## Steel doors with numbers, a trolley under a sheet, a register, and a
## light that has been reported three times.
func _build_morgue() -> void:
	_shell(Color("#7C9096"), Color("#6C7C80"))
	for tile in 9:
		_box(Vector3(12, 0.012, 0.01), Color("#69797E"), Vector3(1.2, 0.35 + tile * 0.35, -2.994))
	# Numbered from the floor up, three to a column. Four slides out.
	_drawer = LowPoly.joint(self, "DrawerFour", Vector3.ZERO)
	_drawer_door = LowPoly.joint(self, "DoorFour", Vector3(-2.56, 0.52, -2.47))
	for column in 4:
		for row in 3:
			var at := Vector3(-3.1 + column * 1.02, 0.52 + row * 0.8, -2.72)
			var number := column * 3 + row + 1
			var four := number == 4
			if four:
				# An empty hole, black, behind the front that moves.
				_box(Vector3(0.96, 0.74, 0.02), Color("#0B1114"), at + Vector3(0, 0, 0.02))
				_box(Vector3(0.84, 0.05, 1.75), STEEL.lightened(0.15), Vector3(at.x, 0.44, -3.32), Vector3.ZERO, _drawer)
			var front: Node3D = _drawer_door if four else self
			var on := at - _drawer_door.position if four else at
			_box(Vector3(0.96, 0.74, 0.06 if four else 0.5), STEEL.darkened(0.04 * ((row + column) % 2)),
				on + Vector3(0, 0, 0.22 if four else 0.0), Vector3.ZERO, front)
			_box(Vector3(0.3, 0.035, 0.06), Color("#D7DEE2"), on + Vector3(0.18, 0.02, 0.28), Vector3.ZERO, front)
			_box(Vector3(0.16, 0.1, 0.012), PAPER, on + Vector3(-0.3, 0.2, 0.256), Vector3.ZERO, front)
			var label := _sign(str(number), on + Vector3(-0.3, 0.2, 0.266), 26, Color("#26343A"))
			if four:
				label.reparent(front, false)
	# A sheet, up to the chest.
	_box(Vector3(0.62, 0.2, 1.08), Color("#E3EAEC"), Vector3(-2.08, 0.6, -3.62), Vector3.ZERO, _drawer)
	_box(Vector3(0.64, 0.06, 0.12), Color("#F4F8F9"), Vector3(-2.08, 0.68, -3.1), Vector3.ZERO, _drawer)
	# The trolley. Nobody is on it: only a folded sheet.
	var trolley := LowPoly.joint(self, "Trolley", Vector3(2.55, 0, -1.7), Vector3(0, 1.35, 0))
	_box(Vector3(1.9, 0.06, 0.62), STEEL, Vector3(0, 0.8, 0), Vector3.ZERO, trolley)
	for x: float in [-0.8, 0.8]:
		_box(Vector3(0.05, 0.72, 0.5), STEEL.darkened(0.2), Vector3(x, 0.44, 0), Vector3.ZERO, trolley)
		for z: float in [-0.22, 0.22]:
			_round(0.06, 0.06, 0.04, Color("#2B3236"), Vector3(x, 0.06, z), 8, Vector3(PI / 2, 0, 0), trolley)
	_box(Vector3(0.5, 0.1, 0.44), Color("#E9EEF0"), Vector3(-0.55, 0.88, 0), Vector3(0, 0.1, 0), trolley)
	# The register on its stand, with a pen on a string.
	_round(0.03, 0.05, 1.0, STEEL.darkened(0.3), Vector3(1.25, 0.5, -1.75))
	_box(Vector3(0.52, 0.04, 0.38), Color("#3A2A22"), Vector3(1.25, 1.02, -1.75), Vector3(0.35, 0.0, 0))
	_box(Vector3(0.48, 0.02, 0.34), PAPER, Vector3(1.25, 1.05, -1.74), Vector3(0.35, 0.0, 0))
	_round(0.24, 0.24, 0.012, Color("#55646A"), Vector3(-0.2, 0.006, 0.9), 12)
	_box(Vector3(0.95, 2.1, 0.08), Color("#51636A"), Vector3(3.6, 1.05, -2.96))
	_box(Vector3(0.24, 0.3, 0.02), Color("#0F181C"), Vector3(3.6, 1.6, -2.91))
	_tube(Vector3(-1.2, 3.18, -0.9), 0.75)
	_tube(Vector3(1.6, 3.18, 0.6))
	_sign("KEEP THIS DOOR SHUT", Vector3(2.3, 2.4, -2.97), 40, Color("#2E4148"))


## The roof at night: three black tanks on a platform, a ladder, a clothes
## line nobody has taken in, and the city.
func _build_tanks() -> void:
	_box(Vector3(14, 0.1, 14), Color("#4B5054"), Vector3(1.2, -0.05, 3.4))
	for crack in 5:
		_box(Vector3(2.4, 0.006, 0.02), Color("#3E4347"), Vector3(-3 + crack * 1.6, 0.004, -1.2 + crack * 0.7), Vector3(0, 0.3 * crack, 0))
	# The parapet, and the town behind it with its windows on.
	_box(Vector3(12, 0.95, 0.2), Color("#6B7176"), Vector3(1.2, 0.47, -3.1))
	var rng := SeededRandom.new(901)
	for block in 11:
		var tall := 1.2 + rng.next_float() * 2.4
		var at := Vector3(-6.5 + block * 1.45, tall / 2.0 - 0.6, -7.5 - rng.next_float() * 2.0)
		_box(Vector3(1.2, tall, 0.8), (Color("#9FB0B8") if by_day else Color("#17232F")).lightened(rng.next_float() * 0.05), at)
		for window in 5:
			if by_day:
				_box(Vector3(0.1, 0.13, 0.01), Color("#7D919C"), at + Vector3(-0.42 + (window % 3) * 0.4, tall * 0.5 - 0.35 - int(window / 3.0) * 0.4, 0.41))
			elif rng.next_float() < 0.6:
				_glow(Vector3(0.1, 0.13, 0.01), rng.pick([Color("#FFD48A"), Color("#CFE3F5"), Color("#FFB86B")]),
					at + Vector3(-0.42 + (window % 3) * 0.4, tall * 0.5 - 0.35 - int(window / 3.0) * 0.4, 0.41), 0.8)
	_box(Vector3(3.9, 0.4, 1.4), Color("#7B8084"), Vector3(-2.2, 0.2, -2.2))
	for index in 3:
		var at := Vector3(-3.45 + index * 1.22, 1.06, -2.25)
		_round(0.52, 0.55, 1.3, Color("#1B1F22"), at, 14)
		for ring in 4:
			_round(0.56, 0.56, 0.035, Color("#2A3034"), at + Vector3(0, -0.45 + ring * 0.3, 0), 14)
		if index == 1:
			# The middle one's lid is beside it.
			_round(0.24, 0.24, 0.015, Color("#050708"), at + Vector3(0, 0.655, 0), 12)
			_round(0.27, 0.27, 0.05, Color("#2A3034"), Vector3(-1.2, 0.27, -1.18), 12, Vector3(1.25, 0, 0.2))
		else:
			_round(0.27, 0.27, 0.08, Color("#2A3034"), at + Vector3(0, 0.68, 0), 12)
		_box(Vector3(0.05, 0.05, 0.9), Color("#8E979C"), at + Vector3(0, -0.62, 0.6))
	for side: float in [-0.17, 0.17]:
		_box(Vector3(0.035, 1.9, 0.035), Color("#B9A25A"), Vector3(-2.23 + side, 1.05, -1.52), Vector3(-0.18, 0, 0))
	for rung in 6:
		_box(Vector3(0.36, 0.025, 0.03), Color("#B9A25A"), Vector3(-2.23, 0.32 + rung * 0.29, -1.4 - rung * 0.052))
	# Hospital sheets on a line, still wet.
	for pole: float in [0.55, 3.35]:
		_round(0.025, 0.03, 2.0, Color("#8E979C"), Vector3(pole, 1.0, -2.35), 6)
	_box(Vector3(2.8, 0.012, 0.012), Color("#D7DEE2"), Vector3(1.95, 1.95, -2.35))
	for index in 3:
		_box(Vector3(0.78, 1.1, 0.015), Color("#C5D6DC").darkened(0.05 * index), Vector3(1.05 + index * 0.9, 1.4, -2.35),
			Vector3(0.05 * index, 0, 0))
	_box(Vector3(1.1, 2.2, 0.12), Color("#59646A"), Vector3(4.7, 1.1, -2.6))
	if by_day:
		_box(Vector3(0.12, 0.2, 0.1), Color("#C9C2B0"), Vector3(4.0, 2.2, -2.7))
	else:
		_glow(Vector3(0.12, 0.2, 0.1), Color("#FFD48A"), Vector3(4.0, 2.2, -2.7), 1.6)
		_lamp(Vector3(3.6, 2.2, -1.9), Color("#FFCF87"), 0.9, 5.0)
		_lamp(Vector3(-2.0, 2.8, 0.4), Color("#9DB6E0"), 0.55, 6.0)


## Cartons behind a steel grille, a cold cabinet, and a calendar with a
## rising sun on it.
func _build_store() -> void:
	_shell(Color("#A9B8A8"), Color("#7F8B82"))
	var rng := SeededRandom.new(5120)
	for rack in 3:
		var at := Vector3(-3.4 + rack * 1.85, 0, -2.6)
		for shelf in 4:
			var y := 0.12 + shelf * 0.62
			_box(Vector3(1.7, 0.04, 0.52), Color("#6F7D74"), at + Vector3(0, y, 0))
			for box in 4:
				if rng.next_float() < 0.14:
					continue
				var tall := 0.26 + rng.next_float() * 0.2
				var spot := at + Vector3(-0.6 + box * 0.4, y + 0.02 + tall / 2.0, 0.02)
				_box(Vector3(0.36, tall, 0.42), (rng.pick([Color("#C9A77A"), Color("#BFD6E0"), Color("#E4E2D6"), Color("#D8B78A")]) as Color), spot)
				_box(Vector3(0.2, 0.1, 0.01), Color.WHITE, spot + Vector3(0, 0, 0.215))
				if (rack + box + shelf) % 4 == 1:
					_sun(spot + Vector3(0, 0, 0.222), 0.075)
	for x: float in [-4.3, -2.5, -0.65, 1.2]:
		_box(Vector3(0.05, 2.55, 0.55), Color("#5D6A62"), Vector3(x, 1.27, -2.6))
	# The cold cabinet, humming.
	_box(Vector3(1.0, 1.9, 0.6), Color("#DDE6E8"), Vector3(2.35, 0.95, -2.6))
	_glow(Vector3(0.8, 1.5, 0.02), Color("#BFE9F5"), Vector3(2.35, 1.0, -2.285), 0.7)
	for shelf in 4:
		_box(Vector3(0.78, 0.015, 0.02), Color("#8FB6C2"), Vector3(2.35, 0.5 + shelf * 0.36, -2.27))
		for vial in 6:
			_round(0.025, 0.025, 0.09, [Color("#B3263A"), Color("#F5D58A"), Color("#5E9FD0")][(vial + shelf) % 3],
				Vector3(2.06 + vial * 0.115, 0.56 + shelf * 0.36, -2.265), 6)
	_lamp(Vector3(2.35, 1.2, -1.7), Color("#BFE9F5"), 0.7, 3.0)
	# The counter with a hatch, a stamp pad and the stock register.
	_box(Vector3(2.5, 0.06, 0.62), Color("#8A6A4A"), Vector3(-0.8, 0.98, -0.95), Vector3(0, 0.08, 0))
	_box(Vector3(2.4, 0.95, 0.5), Color("#6E5338"), Vector3(-0.8, 0.48, -0.97), Vector3(0, 0.08, 0))
	_box(Vector3(0.5, 0.05, 0.36), Color("#7A2A2A"), Vector3(-1.15, 1.03, -0.9), Vector3(0, 0.2, 0))
	_box(Vector3(0.14, 0.03, 0.1), Color("#3B3F73"), Vector3(-0.35, 1.02, -0.82))
	_box(Vector3(0.62, 0.85, 0.015), Color("#F7F4EE"), Vector3(3.6, 1.85, -2.985))
	_sun(Vector3(3.6, 2.0, -2.97), 0.2)
	_tube(Vector3(-0.8, 3.18, -0.8), 0.25)
	_tube(Vector3(2.2, 3.18, 0.5))


## A half sun over a line: the supplier's mark.
func _sun(at: Vector3, size: float) -> void:
	_round(size, size, 0.004, Color("#E8762C"), at, 14, Vector3(PI / 2, 0, 0))
	_box(Vector3(size * 2.1, size, 0.006), Color.WHITE, at + Vector3(0, -size * 0.52, 0.002))
	_box(Vector3(size * 2.3, size * 0.14, 0.008), Color("#E8762C"), at + Vector3(0, -size * 0.05, 0.003))


## The new theatre, all green tiles and ribbon, with four gas outlets on
## the wall and four pipes running up from them.
func _build_theatre() -> void:
	_shell(Color("#7FB3A6"), Color("#5E8F88"))
	for line in 8:
		_box(Vector3(12, 0.012, 0.01), Color("#73A598"), Vector3(1.2, 0.4 + line * 0.4, -2.994))
	for line in 12:
		_box(Vector3(0.012, 3.2, 0.01), Color("#73A598"), Vector3(-4.4 + line * 1.0, 1.6, -2.994))
	# The outlets: white and blue, side by side, and the same white and blue
	# going into the ceiling the other way round.
	_box(Vector3(1.5, 0.42, 0.06), Color("#DDE6E8"), Vector3(-2.2, 1.45, -2.96))
	var colours := [Color("#F7F7F7"), Color("#2F62C9"), Color("#E0B52E"), Color("#20252B")]
	var above := [Color("#2F62C9"), Color("#F7F7F7"), Color("#E0B52E"), Color("#20252B")]
	for index in 4:
		var x := -2.74 + index * 0.36
		_round(0.075, 0.075, 0.05, colours[index], Vector3(x, 1.47, -2.91), 10, Vector3(PI / 2, 0, 0))
		_round(0.024, 0.024, 1.62, above[index], Vector3(x, 2.48, -2.95), 6)
	var table := LowPoly.joint(self, "Table", Vector3(-0.75, 0, -0.75))
	_box(Vector3(1.95, 0.12, 0.58), Color("#2B4A50"), Vector3(0, 0.82, 0), Vector3.ZERO, table)
	_round(0.12, 0.2, 0.75, STEEL, Vector3(0, 0.38, 0), 10, Vector3.ZERO, table)
	_box(Vector3(0.8, 0.06, 0.55), STEEL.darkened(0.2), Vector3(0, 0.03, 0), Vector3.ZERO, table)
	# The lamp over the table, and the anaesthetic machine at the head.
	_round(0.03, 0.03, 0.9, STEEL, Vector3(-0.75, 2.9, -0.9), 6)
	_round(0.42, 0.3, 0.14, Color("#E9EEF0"), Vector3(-0.75, 2.42, -0.9), 14)
	var disc := LowPoly.cylinder(0.34, 0.34, 0.02, 14, Color("#FBFFF4"))
	disc.material_override = LowPoly.glow(Color("#FBFFF4"), 1.8)
	LowPoly.put(self, disc, Vector3(-0.75, 2.34, -0.9))
	_lamp(Vector3(-0.75, 1.9, -0.6), Color("#F4FFF6"), 1.1, 3.4)
	_box(Vector3(0.6, 1.25, 0.5), Color("#CFDADD"), Vector3(-2.35, 0.62, -1.35))
	_box(Vector3(0.44, 0.3, 0.05), Color("#0D1B20"), Vector3(-2.35, 1.45, -1.28), Vector3(-0.15, 0.3, 0))
	_glow(Vector3(0.36, 0.02, 0.01), Color("#7CF2A2"), Vector3(-2.33, 1.47, -1.245), 1.5, Vector3(-0.15, 0.3, 0))
	# Yesterday's ribbon, and a marigold garland that was paid for.
	_box(Vector3(2.0, 0.09, 0.012), Color("#C62839"), Vector3(3.0, 1.15, -2.2), Vector3(0, 0.1, 0.02))
	for pole: float in [2.02, 4.0]:
		_round(0.02, 0.05, 1.2, Color("#C9A24A"), Vector3(pole, 0.6, -2.2), 8)
	for index in 13:
		var ball := LowPoly.sphere(0.06, Color("#F08A24") if index % 2 == 0 else Color("#F5C02E"), 6, 4)
		LowPoly.put(self, ball, Vector3(0.9 + index * 0.24, 2.72 - sin(index / 12.0 * PI) * 0.28, -2.93))
	_sign("THEATRE 4", Vector3(2.4, 2.95, -2.97), 64, Color("#F4FFF6"))
	_tube(Vector3(1.6, 3.18, 0.4))


## The back stairs an hour before a minister: painted exactly as high as he
## is, and still wet.
func _paint_stairs(dry: bool = false) -> void:
	_box(Vector3(3.0, 1.72, 0.02), Color("#F3C9A8"), Vector3(-3.05, 0.86, -2.975))
	_box(Vector3(6.7, 1.72, 0.02), Color("#F3C9A8"), Vector3(3.65, 0.86, -2.975))
	_notice.visible = false
	_glow(Vector3(0.34, 0.13, 0.03), Color("#7CF2A2"), Vector3(-0.6, 2.5, -2.94), 1.5)
	for index in 9:
		var x := -4.2 + index * 0.29 if index < 5 else 0.55 + (index - 5) * 0.33
		_box(Vector3(0.035, 0.09 + 0.07 * (index % 3), 0.008), Color("#F3C9A8"), Vector3(x, 1.72 + 0.03 * (index % 2), -2.968))
	if dry:
		return
	_box(Vector3(0.56, 0.2, 0.012), PAPER, Vector3(1.24, 1.42, -2.955), Vector3(0, 0, 0.05))
	_sign("WET PAINT", Vector3(1.24, 1.42, -2.945), 24, Color("#8E1F2C"))
	_round(0.13, 0.11, 0.26, Color("#D7DEE2"), Vector3(-3.0, 0.13, -1.05), 12)
	_round(0.12, 0.12, 0.012, Color("#F3C9A8"), Vector3(-3.0, 0.255, -1.05), 12)


## The back stairs at night: a lift with a notice on it, a door to the
## stairs, a wheelchair nobody has claimed, and a light that hums. mended:
## after the minister's visit, with the paint dry and the lift standing open.
func _build_stairs(mended: bool = false) -> void:
	if mended:
		_open_lift()
	else:
		_shell(Color("#87958E"), Color("#69756F"))
		_box(Vector3(12, 1.15, 0.02), Color("#5E7F74"), Vector3(1.2, 0.58, -2.99))
		# The lift: two steel doors, not quite shut.
		_box(Vector3(1.75, 2.35, 0.1), Color("#4C575C"), Vector3(-0.6, 1.17, -2.97))
		for side: float in [-0.39, 0.39]:
			_box(Vector3(0.74, 2.15, 0.05), STEEL, Vector3(-0.6 + side, 1.08, -2.9))
		_box(Vector3(0.035, 2.15, 0.02), Color("#07090A"), Vector3(-0.6, 1.08, -2.87))
	_notice = LowPoly.joint(self, "Notice", Vector3(-0.8, 1.76, -2.85), Vector3(0, 0, -0.04))
	_box(Vector3(0.98, 0.62, 0.012), PAPER, Vector3.ZERO, Vector3.ZERO, _notice)
	_box(Vector3(0.1, 0.05, 0.014), Color("#D9CFA8"), Vector3(0, 0.31, 0.001), Vector3(0, 0, 0.1), _notice)
	_sign("LIFT NOT WORKING\nUSE LEGS", Vector3(0, 0.1, 0.012), 25, Color("#8E1F2C")).reparent(_notice, false)
	var added := _sign("whose?", Vector3(-0.2, -0.19, 0.012), 34, Color("#2C4A8E"))
	added.reparent(_notice, false)
	added.rotation.z = 0.12
	_glow(Vector3(0.1, 0.1, 0.02), Color("#E8762C"), Vector3(0.52, 1.3, -2.97), 1.2)
	# The stairs, going up into the dark.
	_box(Vector3(1.5, 2.6, 0.06), Color("#090C0E"), Vector3(2.75, 1.3, -2.985))
	for step in 7:
		_box(Vector3(1.4, 0.17, 0.3), Color("#7B857F").darkened(0.09 * step), Vector3(2.75, 0.085 + step * 0.17, -1.55 - step * 0.2))
	_box(Vector3(0.05, 0.05, 2.0), Color("#8E6A3A"), Vector3(2.02, 1.35, -2.1), Vector3(0.68, 0, 0))
	_sign("ROOF", Vector3(2.75, 2.8, -2.96), 40, Color("#D9E6DF"))
	var chair := LowPoly.joint(self, "Wheelchair", Vector3(-3.35, 0, -1.7), Vector3(0, 0.7, 0))
	_box(Vector3(0.5, 0.06, 0.48), Color("#1F5B66"), Vector3(0, 0.5, 0), Vector3.ZERO, chair)
	_box(Vector3(0.5, 0.55, 0.05), Color("#1F5B66"), Vector3(0, 0.8, -0.24), Vector3.ZERO, chair)
	for side: float in [-0.3, 0.3]:
		_round(0.3, 0.3, 0.04, Color("#23292C"), Vector3(side, 0.3, -0.05), 14, Vector3(0, 0, PI / 2), chair)
	# A bench, a water cooler with a dry tap, and a fire bucket of cigarette ends.
	_box(Vector3(1.3, 0.06, 0.36), Color("#8A6A4A"), Vector3(-2.3, 0.44, -2.1), Vector3(0, 0.1, 0))
	for x: float in [-0.5, 0.5]:
		_box(Vector3(0.05, 0.42, 0.3), Color("#4C575C"), Vector3(-2.3 + x, 0.21, -2.1 - x * 0.1))
	_box(Vector3(0.42, 1.15, 0.38), Color("#C9CED2"), Vector3(1.25, 0.58, -2.75))
	_round(0.02, 0.02, 0.1, Color("#5D6A62"), Vector3(1.25, 0.95, -2.52), 6, Vector3(PI / 2, 0, 0))
	_box(Vector3(0.22, 0.14, 0.01), PAPER, Vector3(1.25, 0.72, -2.555))
	_sign("DRY", Vector3(1.25, 0.72, -2.545), 26, Color("#8E1F2C"))
	_tube(Vector3(-1.4, 3.18, -1.0), 0.0 if mended else 1.15)
	_lamp(Vector3(1.8, 2.6, 1.2), Color("#CFE3D8"), 0.5, 5.0)
	if mended:
		_paint_stairs(true)


## The lift on the ground floor with its door open and its light on: a wooden
## panel, a mirror, a stool that has gone up and down for thirty years, and
## the register nobody opens.
func _open_lift() -> void:
	_shell(Color("#87958E"), Color("#69756F"), true, Vector3(-1.34, 0.14, 2.16))
	for part: Vector2 in [Vector2(-4.8, -1.34), Vector2(0.14, 7.2)]:
		_box(Vector3(part.y - part.x, 1.15, 0.02), Color("#5E7F74"), Vector3((part.x + part.y) / 2.0, 0.58, -2.99))
	var frame := Color("#4C575C")
	for x: float in [-1.41, 0.21]:
		_box(Vector3(0.14, 2.35, 0.12), frame, Vector3(x, 1.17, -2.96))
	_box(Vector3(1.48, 0.19, 0.12), frame, Vector3(-0.6, 2.255, -2.96))
	# The doors, slid into the wall as far as they go.
	for x: float in [-1.31, 0.11]:
		_box(Vector3(0.22, 2.15, 0.05), STEEL, Vector3(x, 1.08, -3.05))
	var wood := Color("#9A6B45")
	_box(Vector3(1.7, 0.06, 1.35), Color("#5C6467"), Vector3(-0.6, -0.02, -3.85))
	_box(Vector3(1.7, 2.4, 0.06), wood, Vector3(-0.6, 1.17, -4.5))
	for x: float in [-1.44, 0.24]:
		_box(Vector3(0.06, 2.4, 1.35), wood.darkened(0.16), Vector3(x, 1.17, -3.85))
	_box(Vector3(1.7, 0.06, 1.35), Color("#C9BFA6"), Vector3(-0.6, 2.32, -3.85))
	_glow(Vector3(0.6, 0.03, 0.3), Color("#FFEFC8"), Vector3(-0.6, 2.28, -3.75), 1.6)
	_lamp(Vector3(-0.6, 1.9, -3.5), Color("#FFE2AE"), 1.1, 3.0)
	_box(Vector3(0.62, 0.78, 0.015), Color("#B9CDD2"), Vector3(-0.6, 1.5, -4.46))
	_box(Vector3(1.55, 0.05, 0.05), Color("#C9A24A"), Vector3(-0.6, 0.92, -4.42))
	_box(Vector3(0.34, 0.05, 0.3), Color("#6A3F28"), Vector3(-0.25, 0.48, -4.0))
	for leg: Vector2 in [Vector2(-0.13, -0.11), Vector2(0.13, -0.11), Vector2(-0.13, 0.11), Vector2(0.13, 0.11)]:
		_box(Vector3(0.035, 0.46, 0.035), Color("#59331F"), Vector3(-0.25 + leg.x, 0.23, -4.0 + leg.y))
	_box(Vector3(0.24, 0.04, 0.17), Color("#8E1F2C"), Vector3(-0.25, 0.525, -4.0), Vector3(0, 0.25, 0))


## The purchase office: thirty years of files, a crate of mangoes, a small
## brass lamp in front of a garlanded photograph.
func _build_office() -> void:
	_shell(Color("#B79F78"), Color("#7C6A54"))
	_box(Vector3(12, 0.9, 0.03), Color("#8A6A4A"), Vector3(1.2, 0.45, -2.985))
	var desk := LowPoly.joint(self, "Desk", Vector3(-0.75, 0, -1.05), Vector3(0, 0.06, 0))
	_box(Vector3(1.9, 0.07, 0.8), Color("#6A3F28"), Vector3(0, 0.76, 0), Vector3.ZERO, desk)
	_box(Vector3(1.8, 0.72, 0.06), Color("#59331F"), Vector3(0, 0.38, 0.32), Vector3.ZERO, desk)
	_box(Vector3(1.0, 0.004, 0.5), Color("#2F6B4F"), Vector3(-0.1, 0.798, 0.05), Vector3.ZERO, desk)
	for index in 4:
		_box(Vector3(0.36, 0.05, 0.27), PAPER.darkened(0.05 * index), Vector3(0.66, 0.825 + index * 0.052, -0.1), Vector3(0, 0.14 * index, 0), desk)
	_round(0.035, 0.045, 0.1, Color("#C9CED2"), Vector3(-0.72, 0.85, 0.12), 8, Vector3.ZERO, desk)
	_box(Vector3(0.2, 0.07, 0.12), Color("#1E2427"), Vector3(-0.62, 0.83, -0.18), Vector3(0, 0.3, 0), desk)
	# The crate, with straw, and nobody ever leaves without one.
	var crate := LowPoly.joint(self, "Crate", Vector3(-2.85, 0, -1.2), Vector3(0, 0.35, 0))
	_box(Vector3(0.85, 0.34, 0.55), Color("#C9A15A"), Vector3(0, 0.17, 0), Vector3.ZERO, crate)
	_box(Vector3(0.8, 0.03, 0.5), Color("#E4D28E"), Vector3(0, 0.345, 0), Vector3.ZERO, crate)
	for index in 9:
		var mango := LowPoly.sphere(0.085, [Color("#F2A81D"), Color("#F5C02E"), Color("#E88C1A")][index % 3], 8, 5)
		LowPoly.put(crate, mango, Vector3(-0.28 + (index % 4) * 0.19, 0.41 + 0.06 * int(index / 8.0), -0.13 + int(index / 4.0) * 0.14),
			Vector3(0, index, 0), Vector3(1.0, 0.8, 1.35))
	# Steel cupboards, and a wall of thank-you photographs.
	for index in 2:
		_box(Vector3(0.9, 1.95, 0.5), Color("#7D8A84").darkened(0.05 * index), Vector3(-3.7 + index * 0.95, 0.98, -2.7))
		_box(Vector3(0.05, 0.16, 0.03), Color("#C9CED2"), Vector3(-3.4 + index * 0.95, 1.0, -2.44))
	for index in 6:
		_box(Vector3(0.36, 0.27, 0.02), Color("#3A2A22"), Vector3(-1.25 + (index % 3) * 0.48, 2.35 - int(index / 3.0) * 0.36, -2.98))
		_box(Vector3(0.3, 0.21, 0.012), [Color("#BFD6E0"), Color("#E8D9B5"), Color("#CFE0C8")][index % 3],
			Vector3(-1.25 + (index % 3) * 0.48, 2.35 - int(index / 3.0) * 0.36, -2.965))
	# The shelf with her photograph, a garland and the lamp.
	_box(Vector3(0.95, 0.05, 0.3), Color("#6A3F28"), Vector3(1.55, 1.35, -2.86))
	_box(Vector3(0.46, 0.58, 0.03), Color("#C9A24A"), Vector3(1.55, 1.72, -2.93))
	_box(Vector3(0.38, 0.5, 0.015), Color("#E8D9B5"), Vector3(1.55, 1.72, -2.91))
	_round(0.085, 0.085, 0.01, Color("#C78F68"), Vector3(1.55, 1.8, -2.9), 10, Vector3(PI / 2, 0, 0))
	_box(Vector3(0.24, 0.17, 0.01), Color("#F0BE3C"), Vector3(1.55, 1.6, -2.9))
	for index in 15:
		var turn := index / 14.0 * PI
		var ball := LowPoly.sphere(0.032, Color("#F08A24") if index % 2 == 0 else Color("#F5C02E"), 5, 4)
		LowPoly.put(self, ball, Vector3(1.55 + cos(turn) * 0.26, 1.98 - sin(turn) * 0.62, -2.88))
	_round(0.06, 0.03, 0.04, Color("#C9A24A"), Vector3(1.9, 1.4, -2.8), 8)
	var flame := LowPoly.sphere(0.02, Color("#FFB347"), 5, 4)
	flame.material_override = LowPoly.glow(Color("#FFB347"), 2.6)
	LowPoly.put(self, flame, Vector3(1.9, 1.46, -2.8), Vector3.ZERO, Vector3(0.7, 1.7, 0.7))
	_lamp(Vector3(1.75, 1.6, -2.35), Color("#FFB866"), 0.7, 2.6)
	_box(Vector3(0.62, 0.8, 0.015), Color("#F7F4EE"), Vector3(3.15, 1.9, -2.98))
	_sun(Vector3(3.15, 2.05, -2.965), 0.19)
	_tube(Vector3(-0.6, 3.18, 0.1))


## A room with a door that shuts: two soft chairs, a couch behind a curtain,
## a lamp instead of the ceiling light, water, tissues, and a clock that
## doesn't tick.
func _build_quiet() -> void:
	_shell(Color("#C9B8A2"), Color("#8F7E6B"))
	_box(Vector3(12, 1.0, 0.02), Color("#B09C84"), Vector3(1.2, 0.5, -2.99))
	_box(Vector3(3.6, 0.02, 2.6), Color("#8C5A4A"), Vector3(-1.0, 0.01, -0.5))
	_box(Vector3(3.3, 0.022, 2.3), Color("#A56E5B"), Vector3(-1.0, 0.012, -0.5))
	for chair: Array in [[Vector3(-0.9, 0, -0.85), 0.75, Color("#4E7C74")], [Vector3(0.75, 0, -1.55), 0.1, Color("#5B6E8C")]]:
		var seat := LowPoly.joint(self, "Chair", chair[0], Vector3(0, chair[1], 0))
		_box(Vector3(0.68, 0.24, 0.62), chair[2], Vector3(0, 0.34, 0), Vector3.ZERO, seat)
		_box(Vector3(0.68, 0.6, 0.14), (chair[2] as Color).darkened(0.08), Vector3(0, 0.72, -0.3), Vector3.ZERO, seat)
		for side: float in [-0.38, 0.38]:
			_box(Vector3(0.1, 0.46, 0.6), (chair[2] as Color).darkened(0.14), Vector3(side, 0.4, 0), Vector3.ZERO, seat)
	# A small table: water, tissues, a pen.
	_round(0.3, 0.3, 0.04, Color("#8A6A4A"), Vector3(-0.05, 0.5, -1.25), 12)
	_round(0.03, 0.04, 0.5, Color("#6A4A32"), Vector3(-0.05, 0.25, -1.25), 6)
	_round(0.035, 0.03, 0.11, Color("#CFE9F2"), Vector3(-0.13, 0.575, -1.2), 8)
	_box(Vector3(0.2, 0.08, 0.11), Color("#E9EEF0"), Vector3(0.05, 0.56, -1.3), Vector3(0, 0.4, 0))
	# The couch, and the curtain that goes all the way round.
	_box(Vector3(1.8, 0.14, 0.66), Color("#DCE8E6"), Vector3(-3.15, 0.68, -2.3))
	_box(Vector3(1.7, 0.6, 0.55), Color("#8E9A9C"), Vector3(-3.15, 0.32, -2.3))
	_box(Vector3(2.4, 0.03, 0.03), STEEL, Vector3(-3.1, 2.35, -1.72))
	for fold in 9:
		_box(Vector3(0.13, 1.95, 0.05), Color("#7FA8A0").darkened(0.07 * (fold % 2)), Vector3(-4.2 + fold * 0.125, 1.35, -1.72 + 0.03 * (fold % 2)))
	_round(0.02, 0.14, 0.03, Color("#3A3F42"), Vector3(1.75, 0.02, -2.3), 10)
	_round(0.016, 0.016, 1.45, Color("#3A3F42"), Vector3(1.75, 0.75, -2.3), 6)
	var shade := LowPoly.cylinder(0.15, 0.24, 0.3, 12, Color("#FFDDA6"))
	shade.material_override = LowPoly.glow(Color("#FFDDA6"), 1.1)
	LowPoly.put(self, shade, Vector3(1.75, 1.6, -2.3))
	_lamp(Vector3(1.6, 1.7, -1.8), Color("#FFD9A0"), 1.15, 5.2)
	_lamp(Vector3(-2.0, 2.3, 0.4), Color("#FFE8CC"), 0.45, 5.0)
	_round(0.2, 0.2, 0.03, Color("#F7F4EE"), Vector3(-0.6, 2.35, -2.97), 14, Vector3(PI / 2, 0, 0))
	_box(Vector3(0.015, 0.12, 0.01), Color("#26343A"), Vector3(-0.6, 2.4, -2.945))
	_box(Vector3(0.09, 0.015, 0.01), Color("#26343A"), Vector3(-0.56, 2.35, -2.945))
	_sign("KNOCK. THEN WAIT.", Vector3(0.95, 2.62, -2.97), 34, Color("#6B5A48"))


## The ambulance bay in the rain: the back doors open, a light on inside,
## and room for two on the step.
func _build_bay() -> void:
	_box(Vector3(14, 0.1, 14), Color("#3B4248"), Vector3(1.2, -0.05, 3.4))
	for puddle in 5:
		_box(Vector3(1.3 - puddle * 0.12, 0.006, 0.55), Color("#55657A"), Vector3(-3.0 + puddle * 1.5, 0.004, 0.6 + (puddle % 2) * 0.9), Vector3(0, 0.3 * puddle, 0))
	_box(Vector3(12, 3.6, 0.2), Color("#4E5960"), Vector3(1.2, 1.8, -5.4))
	_box(Vector3(12, 0.2, 5.6), Color("#39434A"), Vector3(1.2, 3.75, -2.8))
	# The van, seen from behind, doors open.
	var van := LowPoly.joint(self, "Van", Vector3(-1.05, 0, -2.9))
	_box(Vector3(2.1, 2.15, 0.06), Color("#EDEFF0"), Vector3(0, 1.5, -1.6), Vector3.ZERO, van)
	for side: float in [-1.05, 1.05]:
		_box(Vector3(0.07, 2.15, 3.2), Color("#EDEFF0"), Vector3(side, 1.5, 0), Vector3.ZERO, van)
		_box(Vector3(0.075, 0.2, 3.2), Color("#C62839"), Vector3(side * 1.004, 1.25, 0), Vector3.ZERO, van)
		_round(0.33, 0.33, 0.2, Color("#1A1D20"), Vector3(side * 0.93, 0.33, 0.7), 14, Vector3(0, 0, PI / 2), van)
		# An open door, folded back.
		_box(Vector3(0.95, 2.0, 0.05), Color("#E3E6E8"), Vector3(side * 1.36, 1.5, 1.9), Vector3(0, side * -0.95, 0), van)
		_box(Vector3(0.5, 0.5, 0.052), Color("#2B3A44"), Vector3(side * 1.36, 1.95, 1.902), Vector3(0, side * -0.95, 0), van)
	_box(Vector3(2.15, 0.07, 3.2), Color("#EDEFF0"), Vector3(0, 2.6, 0), Vector3.ZERO, van)
	_box(Vector3(2.05, 0.1, 3.2), Color("#6C7A80"), Vector3(0, 0.62, 0), Vector3.ZERO, van)
	_box(Vector3(1.9, 0.07, 0.42), Color("#5A666B"), Vector3(0, 0.36, 1.78), Vector3.ZERO, van)
	_box(Vector3(0.6, 0.12, 1.9), Color("#D7E2E4"), Vector3(-0.55, 0.95, -0.3), Vector3.ZERO, van)
	_box(Vector3(0.5, 0.05, 0.35), Color.WHITE, Vector3(-0.55, 1.04, -1.0), Vector3.ZERO, van)
	_box(Vector3(0.45, 0.7, 2.2), Color("#B9C6CA"), Vector3(0.78, 1.0, -0.4), Vector3.ZERO, van)
	_glow(Vector3(0.9, 0.03, 0.2), Color("#FFF1D0"), Vector3(-1.05, 2.52, -2.5), 1.6)
	_lamp(Vector3(-1.05, 2.1, -1.9), Color("#FFE3B0"), 1.25, 4.2)
	for side: float in [-0.85, 0.85]:
		_glow(Vector3(0.22, 0.1, 0.06), Color("#3F7BF0"), Vector3(-1.05 + side, 2.72, -1.4), 1.3)
	_box(Vector3(0.12, 3.6, 0.12), Color("#59646A"), Vector3(2.5, 1.8, -0.8))
	_glow(Vector3(1.0, 0.36, 0.05), Color("#C62839"), Vector3(3.3, 2.9, -5.25), 1.0)
	_sign("CASUALTY", Vector3(3.3, 2.9, -5.2), 44, Color.WHITE)
	_lamp(Vector3(3.2, 2.5, -4.2), Color("#FF8A80"), 0.6, 4.0)
	for index in 46:
		var x := -4.6 + fmod(index * 1.317, 10.8)
		var z := 0.35 + fmod(index * 0.913, 3.2)
		var drop := _box(Vector3(0.008, 0.26, 0.008), Color("#9DB6D0"), Vector3(x, 2.0, z))
		_rain.append(drop)

class_name HospitalFront
extends Node3D
## Riverside City Hospital from the street: at dusk behind the title screen,
## and on a bright morning for the first day. The building sits on the right
## so the menu has room on the left.

const WALL := Color("#E6EEF0")
const TEAL := Color("#127C80")
const STONE := Color("#8E8578")
const STEEL := Color("#7E8D93")
const INK := Color("#26323A")
## The middles of the windows upstairs, from the building's own middle.
const WINDOWS := [Vector2(-5.5, 7.25), Vector2(-3.7, 7.25), Vector2(-1.9, 7.25), Vector2(-0.1, 7.25), Vector2(1.7, 7.25), Vector2(3.5, 7.25),
	Vector2(-5.5, 4.6), Vector2(-3.7, 4.6), Vector2(-1.9, 4.6), Vector2(-0.1, 4.6), Vector2(1.7, 4.6), Vector2(3.5, 4.6)]
const ODD_WINDOW := Vector2(1.7, 7.25)

## Where the ambulance parks, and where it drives in from in the morning.
const PARKED := Vector3(9.7, 0, 1.9)
const ROAD_START := Vector3(-18.0, 0, 5.0)
## The tea stall by the gate.
const TEA := Vector3(13.7, 0, 2.1)

var daytime := false
var own_camera := true
var ambulance: Node3D
## When true the ambulance only moves through tick(), so a story scene can
## keep it in step with the story clock.
var manual_time := false

var _camera: FitCamera
var _clock := 0.0
var _walker: AvatarRig
var _light_bar: MeshInstance3D
var _drive := -1.0
var _drive_time := 3.6
var _odd_light: MeshInstance3D


func _init(in_daytime: bool = false, with_camera: bool = true) -> void:
	daytime = in_daytime
	own_camera = with_camera


func _ready() -> void:
	if daytime:
		_add_daylight()
	else:
		StageLighting.add_dusk(self)
	_build_ground()
	_build_building()
	_build_ambulance(PARKED)
	_build_street()
	_build_park()
	_build_people()
	StaticBatch.optimise(self)
	if own_camera:
		_camera = FitCamera.new()
		_camera.name = "Camera"
		_camera.designed_fov = 40
		add_child(_camera)
		_place_camera(0.0)


func _add_daylight() -> void:
	var environment := StageLighting.add_to(self, Color("#BFE3EE"), Vector3(-42, 40, 0), 0.85, Color("#DDE8F0"), 0.5)
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#7FC3E0")
	sky_material.sky_horizon_color = Color("#DDF0F4")
	sky_material.ground_horizon_color = Color("#DDF0F4")
	sky_material.ground_bottom_color = Color("#9CCDB0")
	sky_material.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky


## Morning: the ambulance comes down the road with its lights going and
## pulls up by the entrance. Returns how long it takes.
## Moves the arriving ambulance on by delta seconds.
func tick(delta: float) -> void:
	if _drive < 0.0:
		return
	_drive = minf(_drive + delta, _drive_time)
	var t := _drive / _drive_time
	# Fast down the road, slowing to a stop by the entrance.
	var eased := 1.0 - pow(1.0 - t, 2.4)
	var stop := Vector3(PARKED.x + 0.8, 0, ROAD_START.z)
	ambulance.position = ROAD_START.lerp(stop, eased)
	# Under three flashes a second, and none at all with Reduce motion on.
	var flash := GameSettings.current.reduce_motion or int(_drive * 5.0) % 2 == 0
	(_light_bar.material_override as StandardMaterial3D).emission = Color("#F07C5A") if flash else Color("#5E9FD0")
	if _drive >= _drive_time:
		_drive = -1.0


func is_driving() -> bool:
	return _drive >= 0.0


func drive_in() -> float:
	_drive = 0.0
	# The flashing changes the light bar's own material, not the shared one.
	_light_bar.material_override = _light_bar.material_override.duplicate()
	ambulance.position = ROAD_START
	ambulance.rotation.y = 0.0
	return _drive_time


func _build_ground() -> void:
	LowPoly.put(self, LowPoly.box(Vector3(80, 0.2, 60), Color("#2F6B5E")), Vector3(0, -0.13, -14))
	# The compound, the kerb, the road, the other kerb, and the path you see
	# all this from.
	LowPoly.put(self, LowPoly.box(Vector3(80, 0.1, 4.4), Color("#A3AFAB")), Vector3(0, -0.04, 1.4))
	LowPoly.put(self, LowPoly.tiles(26, 4, 0.98, [Color("#B4BFBB"), Color("#A9B5B1"), Color("#BDC7C3")], false, 0.03), Vector3(-6.0, 0.012, 3.5), Vector3(-PI / 2, 0, 0))
	LowPoly.put(self, LowPoly.box(Vector3(80, 0.04, 3.8), Color("#34464D")), Vector3(0, -0.01, 5.6))
	LowPoly.put(self, LowPoly.box(Vector3(80, 0.1, 2.0), Color("#7F8C8A")), Vector3(0, -0.01, 8.6))
	LowPoly.put(self, LowPoly.tiles(44, 2, 0.9, [Color("#9AA6A3"), Color("#8F9B99"), Color("#A4AFAC")], false, 0.035), Vector3(-20, 0.045, 9.5), Vector3(-PI / 2, 0, 0))
	# A strip of park on the near side, with a hedge somebody still clips.
	LowPoly.put(self, LowPoly.box(Vector3(80, 0.1, 14.0), Color("#3F8060")), Vector3(0, 0.0, 16.6))
	var rng := SeededRandom.new(17)
	for index in 30:
		var bush := LowPoly.sphere(rng.range_float(0.34, 0.5), StreetProps.LEAVES[index % 4], 6, 3)
		bush.scale = Vector3(1.4, 0.8, 0.9)
		LowPoly.put(self, bush, Vector3(-15.0 + index * 1.02, 0.18, 10.1 + rng.range_float(-0.12, 0.12)), Vector3(0, rng.range_float(0.0, 3.0), 0))
	for index in 22:
		LowPoly.put(self, LowPoly.box(Vector3(1.3, 0.01, 0.12), Color("#C9D2C8")), Vector3(-26 + index * 2.6, 0.018, 5.6))
	for index in 44:
		var paint := Color("#E9B93E") if index % 2 == 0 else Color("#2B343A")
		for z: float in [3.66, 7.6]:
			LowPoly.put(self, LowPoly.box(Vector3(0.9, 0.14, 0.16), paint), Vector3(-19.4 + index * 0.9, 0.05, z))


## What only a tall screen sees: a bench in the park, and marigolds.
func _build_park() -> void:
	var rng := SeededRandom.new(29)
	for index in 46:
		var flower := LowPoly.box(Vector3(0.09, 0.09, 0.09), [Color("#F0A73A"), Color("#F5C84C"), Color("#E9803A")][index % 3])
		LowPoly.put(self, flower, Vector3(rng.range_float(-11.0, 14.0), 0.1, 11.0 + rng.range_float(0.0, 0.7)), Vector3(rng.range_float(0.0, 1.5), rng.range_float(0.0, 1.5), 0))
	for bench: Vector3 in [Vector3(1.4, 0.05, 16.4), Vector3(-6.2, 0.05, 16.2)]:
		var made := LowPoly.joint(self, "ParkBench", bench)
		for slat in 3:
			LowPoly.put(made, LowPoly.box(Vector3(1.7, 0.05, 0.13), Color("#8A5F3C")), Vector3(0, 0.44, -0.16 + slat * 0.16))
			LowPoly.put(made, LowPoly.box(Vector3(1.7, 0.12, 0.05), Color("#8A5F3C")), Vector3(0, 0.6 + slat * 0.16, 0.26 + slat * 0.03))
		for x: float in [-0.7, 0.7]:
			LowPoly.put(made, LowPoly.box(Vector3(0.07, 0.44, 0.5), INK), Vector3(x, 0.22, 0.02))
			LowPoly.put(made, LowPoly.box(Vector3(0.06, 0.62, 0.06), INK), Vector3(x, 0.7, 0.32), Vector3(0.18, 0, 0))


func _build_street() -> void:
	var town := StreetProps.town(76.0, 4, daytime)
	LowPoly.put(self, town, Vector3(2.0, 0, -22.0))
	var plaster := Color("#DAD2BE")
	LowPoly.put(self, StreetProps.wall(13.0, plaster), Vector3(-9.8, 0, 3.0))
	LowPoly.put(self, StreetProps.wall(9.0, plaster), Vector3(21.6, 0, 3.0))
	for tree: Array in [[Vector3(-3.6, 0, 0.6), 4.0, 3], [Vector3(-7.4, 0, 1.4), 4.8, 8], [Vector3(13.2, 0, -0.6), 5.2, 5],
			[Vector3(16.6, 0, 0.8), 4.2, 13], [Vector3(-12.6, 0, 0.4), 4.4, 21]]:
		LowPoly.put(self, StreetProps.neem(tree[1], tree[2]), tree[0])
	for x: float in [-3.6, 16.2]:
		LowPoly.put(self, StreetProps.lamp(not daytime), Vector3(x, 0, 3.4), Vector3(0, PI, 0))
	LowPoly.put(self, StreetProps.tea_stall(not daytime), TEA, Vector3(0, -0.12, 0))
	LowPoly.put(self, StreetProps.dog(), TEA + Vector3(-1.7, 0, 0.5))
	if daytime:
		LowPoly.put(self, StreetProps.auto_rickshaw(), Vector3(-5.2, 0, 4.5))


## Riverside itself: three floors, a stair tower with a cross on it, the old
## wing with its arches, and the tanks on the roof. Its front is at z 0 and
## its doors at x 4.5.
func _build_building() -> void:
	var building := LowPoly.joint(self, "Hospital", Vector3(4.5, 0, 0))
	LowPoly.put(building, LowPoly.box(Vector3(13.0, 8.4, 6.0), WALL), Vector3(0, 4.2, -3.0))
	LowPoly.put(building, LowPoly.box(Vector3(13.08, 0.8, 6.08), STONE), Vector3(0, 0.4, -3.0))
	for y: float in [3.1, 5.75]:
		LowPoly.put(building, LowPoly.box(Vector3(13.24, 0.14, 6.24), WALL.darkened(0.1)), Vector3(0, y, -3.0))
	LowPoly.put(building, LowPoly.box(Vector3(13.4, 0.5, 6.4), WALL.darkened(0.04)), Vector3(0, 8.6, -3.0))
	LowPoly.put(building, LowPoly.box(Vector3(13.6, 0.1, 6.6), TEAL), Vector3(0, 8.88, -3.0))
	_build_windows(building)
	_build_tower(building)
	_build_old_wing(building)
	_build_roof(building)
	_build_entrance(building)


## Two floors of windows, each with a frame, a sill, a slab for shade and
## whatever the people behind it have hung there. Most are lit at night.
func _build_windows(building: Node3D) -> void:
	var lit := [1, 0, 1, 1, 0, 1, 1, 1, 0, 1, 1, 1, 1, 0]
	var panes: Array = []
	var index := 0
	for spot: Vector2 in WINDOWS:
		var on: bool = lit[index % lit.size()] == 1 and not daytime
		var high := 1.3
		LowPoly.put(building, LowPoly.box(Vector3(1.3, high + 0.14, 0.08), Color("#F6F9F9")), Vector3(spot.x, spot.y, 0.02))
		LowPoly.put(building, LowPoly.box(Vector3(1.5, 0.07, 0.44), WALL.darkened(0.12)), Vector3(spot.x, spot.y + high * 0.5 + 0.17, 0.2))
		LowPoly.put(building, LowPoly.box(Vector3(1.42, 0.06, 0.2), WALL.darkened(0.12)), Vector3(spot.x, spot.y - high * 0.5 - 0.09, 0.1))
		var low := Vector3(spot.x - 0.58, spot.y - high * 0.5, 0.064)
		var shade := [Color("#F9D98A"), Color("#FBE7B4"), Color("#D9F0EA")][(index * 5) % 3] as Color
		if on:
			panes.append([low, Vector2(1.16, high), shade.darkened(0.16), shade])
		elif daytime:
			panes.append([low, Vector2(1.16, high), Color("#5F8791"), Color("#9CC9D6")])
			panes.append([low + Vector3(0.12, 0.2, 0.002), Vector2(0.2, high - 0.2), Color("#86AEB8"), Color("#C4E1E8")])
		else:
			panes.append([low, Vector2(1.16, high), Color("#33505C"), Color("#4A6672")])
		# A curtain to one side, a drip stand, or somebody who can't sleep.
		var hung := Color("#7FB7B0") if on else Color("#6E929A")
		if index % 3 != 2:
			for fold in 3:
				panes.append([low + Vector3((0.0 if index % 2 == 0 else 0.86) + fold * 0.1, 0.0, 0.003), Vector2(0.09, high), hung.darkened(0.06 * fold), hung.lightened(0.08 - 0.05 * fold)])
		if on and index in [3, 11]:
			var dark := Color("#6B5A3E")
			panes.append([low + Vector3(0.42, 0, 0.004), Vector2(0.4, 0.5), dark, dark])
			panes.append([low + Vector3(0.53, 0.54, 0.004), Vector2(0.18, 0.22), dark, dark])
		if on and index == 6:
			panes.append([low + Vector3(0.6, 0, 0.004), Vector2(0.03, 0.95), STEEL, STEEL])
			panes.append([low + Vector3(0.53, 0.72, 0.005), Vector2(0.14, 0.24), Color("#F3FBFB"), Color("#F3FBFB")])
		LowPoly.put(building, LowPoly.box(Vector3(0.05, high, 0.03), Color("#F6F9F9")), Vector3(spot.x, spot.y, 0.08))
		LowPoly.put(building, LowPoly.box(Vector3(1.2, 0.04, 0.03), Color("#F6F9F9")), Vector3(spot.x, spot.y + 0.32, 0.08))
		if index in [1, 5, 7]:
			LowPoly.put(building, LowPoly.box(Vector3(0.72, 0.5, 0.34), Color("#DCE3E2")), Vector3(spot.x + 0.2, spot.y - 1.02, 0.2))
			LowPoly.put(building, LowPoly.cylinder(0.19, 0.19, 0.02, 10, STEEL), Vector3(spot.x + 0.1, spot.y - 1.02, 0.375), Vector3(PI / 2, 0, 0))
		index += 1
	LowPoly.put(building, StreetProps.panes(panes), Vector3.ZERO)
	if daytime:
		return
	# The last window on the top floor is the old records room, and it has
	# been locked for years.
	var dim := Color("#9BD0A8")
	_odd_light = StreetProps.panes([[Vector3(ODD_WINDOW.x - 0.58, ODD_WINDOW.y - 0.65, 0.0), Vector2(1.16, 1.3), dim.darkened(0.45), dim.darkened(0.2)],
		[Vector3(ODD_WINDOW.x - 0.02, ODD_WINDOW.y - 0.65, 0.002), Vector2(0.36, 0.62), Color("#1C2B26"), Color("#1C2B26")],
		[Vector3(ODD_WINDOW.x + 0.07, ODD_WINDOW.y + 0.0, 0.002), Vector2(0.18, 0.24), Color("#1C2B26"), Color("#1C2B26")]])
	_odd_light.name = "OddLight"
	_odd_light.visible = false
	LowPoly.put(building, _odd_light, Vector3(0, 0, 0.072))


## The stairs, behind a screen of blocks with holes in them.
func _build_tower(building: Node3D) -> void:
	var tower := LowPoly.joint(building, "Tower", Vector3(5.35, 0, 0))
	LowPoly.put(tower, LowPoly.box(Vector3(2.0, 10.0, 6.0), TEAL.lightened(0.12)), Vector3(0, 5.0, -2.62))
	LowPoly.put(tower, LowPoly.box(Vector3(2.16, 0.14, 6.2), WALL.lightened(0.1)), Vector3(0, 10.05, -2.62))
	var holes: Array = []
	for row in 22:
		for column in 4:
			var glow := Color("#F3D48C") if not daytime else Color("#4C7F84")
			if not daytime and row > 13:
				glow = Color("#3A6A6E")
			holes.append([Vector3(-0.5 + column * 0.27, 3.3 + row * 0.24, 0.0), Vector2(0.19, 0.16), glow.darkened(0.08), glow])
	LowPoly.put(tower, StreetProps.panes(holes), Vector3(0, 0, 0.392))
	LowPoly.put(tower, LowPoly.cylinder(0.52, 0.52, 0.08, 18, Color.WHITE), Vector3(0, 9.25, 0.4), Vector3(PI / 2, 0, 0))
	StreetProps.cross(tower, Vector3(0, 9.25, 0.46), 0.66, TEAL)


## What was here before the rest: one floor, arches, a tiled roof.
func _build_old_wing(building: Node3D) -> void:
	var wing := LowPoly.joint(building, "OldWing", Vector3(-11.0, 0, -1.4))
	var plaster := Color("#C9BFA6")
	LowPoly.put(wing, LowPoly.box(Vector3(9.0, 2.7, 4.0), plaster), Vector3(0, 1.35, -2.0))
	LowPoly.put(wing, StreetProps.cut_out(PackedVector2Array([Vector2(0.5, 0), Vector2(0, 1.2), Vector2(-2.6, 0)]), 9.6, Color("#A65A45")), Vector3(0, 2.7, -0.1), Vector3(0, -PI / 2, 0))
	var arches: Array = []
	for index in 6:
		var x := -4.1 + index * 1.45
		var inside := Color("#5B5A55") if daytime else Color("#3A3F44")
		arches.append([Vector3(x, 0.1, 0.02), Vector2(0.95, 1.7), inside.darkened(0.2), inside])
		for step in 4:
			var narrow := 0.95 * cos((step + 0.5) / 4.0 * PI / 2.0)
			arches.append([Vector3(x + 0.475 - narrow / 2.0, 1.8 + step * 0.11, 0.02), Vector2(narrow, 0.11), inside, inside])
	LowPoly.put(wing, StreetProps.panes(arches), Vector3.ZERO)


## Every roof in town has the same black tanks. One of them leaks.
func _build_roof(building: Node3D) -> void:
	for index in 3:
		var tank := LowPoly.joint(building, "Tank", Vector3(-5.1 + index * 1.5, 8.9, -1.7 - 0.4 * (index % 2)))
		LowPoly.put(tank, LowPoly.box(Vector3(1.3, 0.3, 1.3), WALL.darkened(0.2)), Vector3(0, 0.15, 0))
		for ring in 3:
			LowPoly.put(tank, LowPoly.cylinder(0.56, 0.56, 0.3, 12, INK), Vector3(0, 0.47 + ring * 0.34, 0))
			LowPoly.put(tank, LowPoly.cylinder(0.52, 0.52, 0.05, 12, INK.lightened(0.08)), Vector3(0, 0.64 + ring * 0.34, 0))
		LowPoly.put(tank, LowPoly.cylinder(0.18, 0.54, 0.2, 12, INK), Vector3(0, 1.4, 0))
	# The name, in letters that light up. All of them, most nights.
	var board := LowPoly.joint(building, "Sign", Vector3(0.9, 9.62, -0.3))
	LowPoly.put(board, LowPoly.box(Vector3(6.2, 1.12, 0.14), TEAL.darkened(0.1)), Vector3.ZERO)
	LowPoly.put(board, LowPoly.box(Vector3(6.36, 0.06, 0.2), Color("#F2F6F7")), Vector3(0, 0.58, 0))
	LowPoly.put(board, LowPoly.box(Vector3(6.36, 0.06, 0.2), Color("#F2F6F7")), Vector3(0, -0.58, 0))
	for x: float in [-2.6, 0.0, 2.6]:
		LowPoly.put(board, LowPoly.box(Vector3(0.08, 1.4, 0.08), STEEL), Vector3(x, -0.2, -0.5), Vector3(0.55, 0, 0))
	for line: Array in [["RIVERSIDE CITY", 96, 0.17], ["HOSPITAL", 62, -0.31]]:
		var sign := Label3D.new()
		sign.text = str(line[0])
		sign.font = UiKit.heading_font()
		sign.font_size = int(line[1])
		sign.pixel_size = 0.0066
		sign.outline_size = 0
		sign.modulate = Color("#FFF6DF") if not daytime else Color.WHITE
		sign.position = Vector3(0, float(line[2]), 0.09)
		board.add_child(sign)


## The way in: a porch deep enough for an ambulance, glass doors, a ramp's
## railing, a wheelchair nobody has brought back.
func _build_entrance(building: Node3D) -> void:
	LowPoly.put(building, LowPoly.box(Vector3(5.6, 0.3, 3.0), WALL.lightened(0.05)), Vector3(0, 2.98, 1.5))
	LowPoly.put(building, LowPoly.box(Vector3(5.7, 0.46, 0.1), Color("#B3362B")), Vector3(0, 3.0, 3.02))
	for side: int in [-1, 1]:
		LowPoly.put(building, LowPoly.box(Vector3(0.1, 0.46, 3.0), Color("#B3362B")), Vector3(2.8 * side, 3.0, 1.5))
		LowPoly.put(building, LowPoly.cylinder(0.15, 0.17, 2.84, 10, WALL.lightened(0.1)), Vector3(2.45 * side, 1.42, 2.65))
		LowPoly.put(building, LowPoly.cylinder(0.24, 0.24, 0.3, 10, STONE), Vector3(2.45 * side, 0.15, 2.65))
	var words := LabStation.label3d("CASUALTY · OPEN 24 HOURS", 60, Color("#FFF3DC"), 0.0062)
	words.position = Vector3(0, 3.0, 3.08)
	building.add_child(words)
	# The glass front, and the hall behind it with its lights on.
	LowPoly.put(building, LowPoly.box(Vector3(4.4, 2.62, 0.1), Color("#E9F0F0")), Vector3(0, 1.31, 0.02))
	var hall: Array = []
	for index in 4:
		var wide := 0.92 if index in [1, 2] else 1.02
		var x: float = [-2.06, -0.96, 0.04, 1.04][index]
		var low := Color("#8FC9BC") if not daytime else Color("#5F9A97")
		var top := Color("#DDF6EC") if not daytime else Color("#A9D8D6")
		hall.append([Vector3(x, 0.08, 0.075), Vector2(wide, 2.36), low, top])
	# The counter and whoever is on it tonight.
	var far := Color("#6FAEA3") if not daytime else Color("#4F8886")
	hall.append([Vector3(-1.9, 0.3, 0.077), Vector2(0.8, 0.62), far, far])
	hall.append([Vector3(-1.66, 0.92, 0.077), Vector2(0.3, 0.3), far.darkened(0.2), far.darkened(0.2)])
	hall.append([Vector3(-1.58, 1.24, 0.077), Vector2(0.15, 0.18), far.darkened(0.35), far.darkened(0.35)])
	LowPoly.put(building, StreetProps.panes(hall), Vector3.ZERO)
	for x: float in [-0.12, 0.12]:
		LowPoly.put(building, LowPoly.box(Vector3(0.035, 0.8, 0.05), STEEL), Vector3(x, 1.1, 0.11))
	LowPoly.put(building, LowPoly.box(Vector3(1.96, 0.05, 1.1), INK.lightened(0.1)), Vector3(0, 0.02, 0.75))
	# Lights under the porch.
	var spots: Array = []
	for x: float in [-1.7, 0.0, 1.7]:
		spots.append(x)
		var light := LowPoly.box(Vector3(0.6, 0.04, 0.3), Color("#FFF1CF") if not daytime else Color("#E6EBEA"))
		if not daytime:
			light.material_override = LowPoly.glow(Color("#FFF1CF"), 1.2)
		LowPoly.put(building, light, Vector3(x, 2.82, 1.7))
	LowPoly.put(building, HospitalProps.wheelchair(), Vector3(-3.3, 0, 0.75), Vector3(0, 0.5, 0))
	LowPoly.put(building, HospitalProps.bench(1.7, Color("#3E7FA8")), Vector3(3.9, 0, 0.5))
	for x: float in [-4.6, 5.0]:
		LowPoly.put(building, PotPlant.make(0.9, "palm" if x < 0.0 else "rubber"), Vector3(x if x < 0.0 else 3.05, 0, 0.55))
	# The ground floor's own windows, frosted, with bars.
	var frosted: Array = []
	for x: float in [-5.2, -3.4]:
		LowPoly.put(building, LowPoly.box(Vector3(1.24, 0.94, 0.08), Color("#F6F9F9")), Vector3(x, 2.0, 0.02))
		var tint := Color("#DDEFE8") if not daytime else Color("#A9C6CB")
		frosted.append([Vector3(x - 0.55, 1.6, 0.066), Vector2(1.1, 0.8), tint.darkened(0.2), tint])
		for bar in 5:
			LowPoly.put(building, LowPoly.box(Vector3(0.025, 0.86, 0.03), STEEL), Vector3(x - 0.44 + bar * 0.22, 2.0, 0.09))
	LowPoly.put(building, StreetProps.panes(frosted), Vector3.ZERO)
	if daytime:
		return
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#FFE0AE")
	lamp.light_energy = 1.5
	lamp.omni_range = 6.0
	lamp.position = Vector3(0, 2.5, 2.4)
	building.add_child(lamp)


func _build_ambulance(at: Vector3) -> void:
	var van := StreetProps.ambulance(not daytime)
	van.name = "Ambulance"
	LowPoly.put(self, van, at, Vector3(0, -0.22, 0))
	ambulance = van
	_light_bar = van.get_node("LightBar") as MeshInstance3D


func _build_people() -> void:
	var rng := SeededRandom.new(11)
	var look := AvatarConfig.random(rng)
	look.coat = true
	if not daytime:
		# In the morning the path to the doors belongs to the new doctor.
		_walker = AvatarRig.new(look)
		_walker.name = "Walker"
		_walker.moving = 1.0
		add_child(_walker)
	var nurse_look := AvatarConfig.random(rng)
	nurse_look.coat = false
	nurse_look.scrubs = 4
	var nurse := AvatarRig.new(nurse_look)
	nurse.name = "Nurse"
	nurse.position = Vector3(5.6, 0, 1.15)
	nurse.rotation.y = 0.6
	add_child(nurse)
	var tea_look := AvatarConfig.random(rng)
	tea_look.coat = false
	tea_look.stethoscope = false
	tea_look.scrubs = 0
	var tea := AvatarRig.new(tea_look)
	tea.name = "TeaSeller"
	tea.outfit = "kurta"
	tea.position = TEA + Vector3(0.1, 0, -0.8)
	tea.rotation.y = -0.15
	add_child(tea)


## Whether the light is on in the room that has no key: for a few seconds,
## not often, and never the first time you look.
static func odd_light_at(clock: float) -> bool:
	var at := fmod(clock, 47.0)
	return at > 31.0 and at < 35.5 and not (at > 31.25 and at < 31.4)


func _place_camera(sway: float) -> void:
	_camera.look_at_from_position(Vector3(-3.2 + sway, 2.0, 21.2), Vector3(0.0 + sway * 0.4, 5.1, 0.0))


func _process(delta: float) -> void:
	_clock += delta
	if _camera != null:
		_place_camera(0.0 if GameSettings.current.reduce_motion else sin(_clock * 0.25) * 0.35)
	if not manual_time:
		tick(delta)
	if _odd_light != null:
		_odd_light.visible = odd_light_at(_clock)
	if _walker != null:
		# A doctor strolls along the path to the entrance and back.
		var t := fmod(_clock * 0.12, 2.0)
		var going := t < 1.0
		var x := lerpf(1.0, 3.9, t if going else 2.0 - t)
		_walker.position = Vector3(x, 0, 1.75)
		_walker.rotation.y = PI / 2 if going else -PI / 2

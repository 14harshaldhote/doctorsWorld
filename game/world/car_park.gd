class_name CarPark
extends Node3D
## The hospital car park at night, where the late shift plays cricket
## (physics part 2): tarmac, the compound wall with glass along its top,
## the gate end, Ward 4's windows up the side of the hospital, Mani's
## canteen wall behind the batter, sodium lamps, and what's parked: a
## Maruti, the Medical Superintendent's white car, the laundry van and the
## ambulance. The dustbin at the origin is the wicket.
##
## It draws a CricketMatch: the bowler's run-up, the ball (a taped tennis
## ball, drawn a little big so it reads on a phone, with a short trail),
## the doctor's swing, the fielders running, the dustbin knocked flying
## (for real, in Jolt), and a car alarm. The match's metres are this node's
## metres, x to the batter's right, the bowler down -z.

const TARMAC := Color("#3B3F45")
const LINE := Color("#D9D6C8")
const WALL := Color("#B9B0A0")
const HOSPITAL := Color("#C9CFC8")
const SODIUM := Color("#FFB55A")
## Where the doctor stands to bat (beside the dustbin, off side), and which
## way they face (side-on, towards the off side).
const BATS_AT := Vector3(0.42, 0, -0.75)
const BALL_SIZE := 0.075
const TRAIL := 4
const RUN_FROM := 6.0
## The camera behind the batter, and where it looks while the ball comes.
const BEHIND_FROM := Vector3(1.05, 2.15, 4.3)
const BEHIND_AT := Vector3(-0.05, 0.85, -9.0)

## The rigs, by fielder id ("you" bats).
var rigs := {}
var bin: LooseProp
var ball_mesh: MeshInstance3D
var ball_shadow: Node3D
var alarm_lights: Array[MeshInstance3D] = []
var _trail: Array[MeshInstance3D] = []
var _match: CricketMatch
var _clock := 0.0
var _dt := 0.0
var _alarm := 0.0
var _seen_ends := 0
var _look := BEHIND_AT
var _from := BEHIND_FROM
var _fov := 50.0


func _ready() -> void:
	_build()


# --- The place ---------------------------------------------------------------------

func _build() -> void:
	LowPoly.put(self, LowPoly.box(Vector3(30, 0.1, 48), TARMAC), Vector3(-0.5, -0.05, -15.0))
	# Parking bays along the compound wall and a chalk crease at each end.
	for index in 8:
		LowPoly.put(self, LowPoly.box(Vector3(2.6, 0.012, 0.08), LINE), Vector3(-11.6, 0.006, -6.0 - index * 3.4))
	LowPoly.put(self, LowPoly.box(Vector3(2.4, 0.012, 0.06), Color.WHITE), Vector3(0.1, 0.007, CricketMatch.HIT_Z))
	LowPoly.put(self, LowPoly.box(Vector3(2.4, 0.012, 0.06), Color.WHITE), Vector3(0.1, 0.007, -11.4))
	# Oil stains, because it's a car park.
	var rng := SeededRandom.new(4417)
	for index in 9:
		LowPoly.put(self, LowPoly.cylinder(0.5, 0.5, 0.004, 9, TARMAC.darkened(0.25)),
			Vector3(rng.range_float(-11.0, 10.0), 0.003, rng.range_float(-33.0, -2.0)), Vector3.ZERO,
			Vector3(rng.range_float(0.5, 1.4), 1, rng.range_float(0.4, 1.0)))
	_build_walls()
	_build_vehicles()
	_build_lamps()
	bin = LooseProp.make("dustbin")
	bin.name = "Dustbin"
	add_child(bin)
	bin.position = Vector3(0, CricketMatch.BIN_TOP / 2.0, 0)
	ball_mesh = LowPoly.sphere(BALL_SIZE, Color("#D9E541"), 8, 5)
	ball_mesh.name = "Ball"
	add_child(ball_mesh)
	LowPoly.put(ball_mesh, LowPoly.torus(BALL_SIZE * 0.92, BALL_SIZE * 1.04, Color("#C8402F"), 10, 3), Vector3.ZERO,
		Vector3(PI / 2, 0, 0.4))
	for index in TRAIL:
		var ghost := LowPoly.sphere(BALL_SIZE * (0.85 - index * 0.15), Color("#E9F07A", 0.5 - index * 0.11), 6, 4)
		ghost.name = "Trail%d" % index
		add_child(ghost)
		_trail.append(ghost)
	ball_shadow = LowPoly.shadow_blob(0.09, Vector2.ONE, "BallShadow")
	add_child(ball_shadow)
	_reset_ball()


func _build_walls() -> void:
	var left := CricketMatch.LEFT_WALL
	var right := CricketMatch.RIGHT_WALL
	var far := CricketMatch.FAR_WALL
	var back := CricketMatch.BACK_WALL
	var top := CricketMatch.WALL_TOP
	# The compound wall, glass along its top, and a gate at the far end.
	LowPoly.put(self, LowPoly.box(Vector3(0.3, top, 44), WALL), Vector3(left - 0.15, top / 2.0, -15.5))
	LowPoly.put(self, LowPoly.box(Vector3(9.4, top, 0.3), WALL.darkened(0.06)), Vector3(-8.3, top / 2.0, far - 0.15))
	LowPoly.put(self, LowPoly.box(Vector3(8.4, top, 0.3), WALL.darkened(0.06)), Vector3(7.8, top / 2.0, far - 0.15))
	for index in 13:
		LowPoly.put(self, LowPoly.box(Vector3(0.05, top + 0.2, 0.05), Color("#3C4A52")),
			Vector3(-3.3 + index * 0.55, (top + 0.2) / 2.0, far - 0.1))
	LowPoly.put(self, LowPoly.box(Vector3(7.2, 0.08, 0.08), Color("#3C4A52")), Vector3(0, top + 0.05, far - 0.1))
	var shards := SeededRandom.new(812)
	for index in 70:
		var along := shards.range_float(0.0, 1.0)
		var at := Vector3(left - 0.15, top + 0.06, lerpf(4.0, far, along)) if index < 44 \
			else Vector3(lerpf(left, right, shards.range_float(0.0, 1.0)), top + 0.06, far - 0.15)
		if index >= 44 and absf(at.x) < 3.6:
			continue
		LowPoly.put(self, LowPoly.box(Vector3(0.05, 0.12, 0.05), Color("#7FB89A", 0.85)), at,
			Vector3(shards.range_float(-0.4, 0.4), 0, shards.range_float(-0.4, 0.4)))
	_sign("NO PARKING\nIN FRONT OF GATE", Vector3(-6.0, 1.5, far + 0.02), 40, Color("#C8402F"), Color("#F2EEE4"))
	# The hospital's side, Ward 4 lit up above the ground floor.
	LowPoly.put(self, LowPoly.box(Vector3(0.6, 11.0, 46), HOSPITAL), Vector3(right + 0.3, 5.5, -15.5))
	LowPoly.put(self, LowPoly.box(Vector3(0.62, 0.3, 46), HOSPITAL.darkened(0.15)), Vector3(right + 0.28, 3.0, -15.5))
	var lit := SeededRandom.new(2211)
	for floor_index in 3:
		for index in 9:
			var at := Vector3(right - 0.02, 4.4 + floor_index * 2.6, -1.0 - index * 4.0)
			var on := lit.chance(0.6)
			var glass := LowPoly.box(Vector3(0.05, 1.3, 1.6), Color("#F5D58A") if on else Color("#24364C"))
			if on:
				glass.material_override = LowPoly.glow(Color("#F5D58A"), 0.7)
			LowPoly.put(self, glass, at)
			LowPoly.put(self, LowPoly.box(Vector3(0.06, 0.06, 1.7), HOSPITAL.darkened(0.2)), at + Vector3(0, -0.68, 0))
	var ward := LabStation.label3d("WARD 4", 70, Color("#127C80"), 0.006)
	ward.position = Vector3(right - 0.05, 3.6, -12.0)
	ward.rotation.y = -PI / 2
	add_child(ward)
	# The ground floor: a shutter and the side door, a bulb over it.
	LowPoly.put(self, LowPoly.box(Vector3(0.05, 2.2, 3.0), Color("#7D868A")), Vector3(right - 0.02, 1.1, -6.0))
	LowPoly.put(self, LowPoly.box(Vector3(0.05, 2.1, 1.0), Color("#5E9FD0")), Vector3(right - 0.02, 1.05, -20.0))
	# Mani's canteen behind the batter: its back wall, the kitchen window and
	# its exhaust fan.
	LowPoly.put(self, LowPoly.box(Vector3(28, 3.6, 0.3), Color("#D8C9A8")), Vector3(-0.5, 1.8, back + 0.15))
	var kitchen := LowPoly.box(Vector3(2.4, 1.0, 0.05), Color("#F5D58A"))
	kitchen.material_override = LowPoly.glow(Color("#F5D58A"), 0.8)
	LowPoly.put(self, kitchen, Vector3(-1.2, 1.9, back - 0.02))
	for x in [-2.0, -1.2, -0.4]:
		LowPoly.put(self, LowPoly.box(Vector3(0.04, 1.0, 0.06), Color("#5B4A3A")), Vector3(x, 1.9, back - 0.04))
	LowPoly.put(self, LowPoly.cylinder(0.32, 0.32, 0.08, 10, Color("#6E7378")), Vector3(2.0, 2.6, back - 0.02),
		Vector3(PI / 2, 0, 0))
	# Scooters parked behind the batter, out of play.
	for index in 3:
		var x := 8.6 + index * 0.9
		LowPoly.put(self, LowPoly.box(Vector3(0.36, 0.55, 1.3), [Color("#C8402F"), Color("#2B5F8A"), Color("#E4E1D8")][index]),
			Vector3(x, 0.45, 2.6), Vector3(0, 0.15, 0))
		LowPoly.put(self, LowPoly.cylinder(0.2, 0.2, 0.12, 8, Color("#1E2226")), Vector3(x, 0.2, 2.0), Vector3(0, 0, PI / 2))
		LowPoly.put(self, LowPoly.cylinder(0.2, 0.2, 0.12, 8, Color("#1E2226")), Vector3(x, 0.2, 3.2), Vector3(0, 0, PI / 2))


func _build_vehicles() -> void:
	for id: String in CricketMatch.CARS:
		var car: Array = CricketMatch.CARS[id]
		var low: Vector3 = car[0]
		var high: Vector3 = car[1]
		var size := high - low
		var middle := (low + high) / 2.0
		var body := Color("#B83A2E")
		match id:
			"ms_car":
				body = Color("#EEF0EE")
			"van":
				body = Color("#2B5F8A")
			"ambulance":
				body = Color("#F4F6F4")
		var holder := Node3D.new()
		holder.name = "Car_" + id
		holder.position = Vector3(middle.x, 0, middle.z)
		add_child(holder)
		var lower := size.y * (0.55 if id in ["van", "ambulance"] else 0.5)
		LowPoly.put(holder, LowPoly.box(Vector3(size.x, lower, size.z), body), Vector3(0, lower / 2.0 + 0.18, 0))
		var cabin_long := size.z * (0.55 if id in ["maruti", "ms_car"] else 0.95)
		var cabin_at := 0.0 if id in ["maruti", "ms_car"] else 0.0
		LowPoly.put(holder, LowPoly.box(Vector3(size.x * 0.92, size.y - lower - 0.18, cabin_long), body.darkened(0.04)),
			Vector3(0, lower + 0.18 + (size.y - lower - 0.18) / 2.0, cabin_at))
		# Windows, darker glass on both long sides.
		for side: float in [-1.0, 1.0]:
			LowPoly.put(holder, LowPoly.box(Vector3(0.02, (size.y - lower - 0.18) * 0.6, cabin_long * 0.85), Color("#1C2A36")),
				Vector3(side * size.x * 0.465, lower + 0.18 + (size.y - lower - 0.18) * 0.5, cabin_at))
		for x: float in [-size.x / 2.0 + 0.05, size.x / 2.0 - 0.05]:
			for z: float in [-size.z / 2.0 + 0.55, size.z / 2.0 - 0.55]:
				LowPoly.put(holder, LowPoly.cylinder(0.3, 0.3, 0.16, 10, Color("#1E2226")), Vector3(x, 0.3, z),
					Vector3(0, 0, PI / 2))
		LowPoly.put(holder, LowPoly.shadow_blob(maxf(size.x, size.z) * 0.6, Vector2(size.x / size.z, 1.0)), Vector3(0, 0.01, 0))
		match id:
			"ms_car":
				var board := LabStation.label3d("MEDICAL\nSUPERINTENDENT", 26, Color("#B3263A"), 0.004)
				board.position = Vector3(size.x * 0.47, lower + 0.5, -cabin_long * 0.2)
				board.rotation.y = PI / 2
				holder.add_child(board)
			"van":
				var name_label := LabStation.label3d("RIVERSIDE\nLAUNDRY", 36, Color("#F2EEE4"), 0.005)
				name_label.position = Vector3(size.x / 2.0 + 0.02, lower * 0.65, 0)
				name_label.rotation.y = PI / 2
				holder.add_child(name_label)
			"ambulance":
				LowPoly.put(holder, LowPoly.box(Vector3(0.03, 0.22, size.z * 0.96), Color("#C8402F")),
					Vector3(-size.x / 2.0 - 0.01, lower * 0.7, 0))
				var word := LabStation.label3d("AMBULANCE", 40, Color("#C8402F"), 0.005)
				word.position = Vector3(-size.x / 2.0 - 0.03, lower * 0.95 + 0.25, 0)
				word.rotation.y = -PI / 2
				holder.add_child(word)
				for z: float in [-0.5, 0.5]:
					var bar := LowPoly.box(Vector3(0.3, 0.12, 0.3), Color("#2F7FD0"))
					bar.material_override = LowPoly.glow(Color("#2F7FD0"), 1.4)
					LowPoly.put(holder, bar, Vector3(0, size.y + 0.06, size.z * 0.38 + z * 0.4))
		# Hazard lights for the alarm, off until a ball finds the car.
		if id != "ambulance":
			for z: float in [-size.z / 2.0 - 0.01, size.z / 2.0 + 0.01]:
				for x: float in [-size.x * 0.35, size.x * 0.35]:
					var light := LowPoly.box(Vector3(0.18, 0.1, 0.03), Color("#FFB347"))
					light.material_override = LowPoly.glow(Color("#FFB347"), 2.2)
					light.name = "Hazard%s%d" % [id, alarm_lights.size()]
					light.visible = false
					light.set_meta("car", id)
					LowPoly.put(holder, light, Vector3(x, lower * 0.8 + 0.18, z))
					alarm_lights.append(light)


func _build_lamps() -> void:
	for spot: Vector3 in [Vector3(-12.4, 0, -4.0), Vector3(11.4, 0, -22.0), Vector3(-12.4, 0, -28.0)]:
		LowPoly.put(self, LowPoly.cylinder(0.07, 0.09, 6.0, 6, Color("#56636E")), spot + Vector3(0, 3.0, 0))
		var toward := 1.0 if spot.x < 0 else -1.0
		LowPoly.put(self, LowPoly.box(Vector3(1.0, 0.06, 0.06), Color("#56636E")), spot + Vector3(toward * 0.5, 6.0, 0))
		var head := LowPoly.box(Vector3(0.45, 0.12, 0.22), SODIUM)
		head.material_override = LowPoly.glow(SODIUM, 2.4)
		LowPoly.put(self, head, spot + Vector3(toward * 0.95, 5.92, 0))
		var lamp := OmniLight3D.new()
		lamp.light_color = SODIUM
		lamp.light_energy = 2.2
		lamp.omni_range = 18.0
		lamp.position = spot + Vector3(toward * 1.2, 5.6, 0)
		add_child(lamp)
	# Light over the pitch, from the canteen's tube light by the back door.
	var tube := OmniLight3D.new()
	tube.light_color = Color("#EAF4FF")
	tube.light_energy = 1.4
	tube.omni_range = 9.0
	tube.position = Vector3(0.5, 3.4, 3.2)
	add_child(tube)


func _sign(text: String, at: Vector3, size: int, colour: Color, board: Color) -> void:
	LowPoly.put(self, LowPoly.box(Vector3(2.4, 0.7, 0.04), board), at)
	var label := LabStation.label3d(text, size, colour, 0.004)
	label.position = at + Vector3(0, 0, 0.03)
	add_child(label)


# --- The game ------------------------------------------------------------------------

## Puts everyone in their places for a match: the doctor ("you" in rigs)
## beside the dustbin with the bat, the bowler at the top of their run, the
## fielders in their spots.
func start(innings: CricketMatch, people: Dictionary) -> void:
	_match = innings
	rigs = people
	_seen_ends = 0
	bin.put_back()
	var you: AvatarRig = rigs.get("you")
	if you != null:
		you.sitting = false
		you.position = BATS_AT
		you.rotation.y = PI / 2
		you.hold("bat")
		you.set_gesture("bat")
		you.look_at_point(to_global(CricketMatch.RELEASE))
	show_match(0.0)


## Draws the match as it stands.
func show_match(delta: float) -> void:
	if _match == null:
		return
	_clock += delta
	_dt = delta
	var innings := _match
	_show_ball(innings)
	_show_bowler(innings)
	_show_fielders(innings, delta)
	_show_batter(innings)
	if innings.history.size() > _seen_ends:
		_seen_ends = innings.history.size()
		_on_ball_over(innings.history[innings.history.size() - 1])
	if innings.state == "runup" and bin.knocked and innings.run_up() < 0.2:
		bin.put_back()
	_alarm = maxf(0.0, _alarm - delta)
	for light in alarm_lights:
		light.visible = _alarm > 0.0 and fmod(_clock, 0.5) < 0.25 and str(light.get_meta("car")) in innings.cars_hit
	_aim_camera(innings, delta)


func _reset_ball() -> void:
	ball_mesh.visible = false
	ball_shadow.visible = false
	for ghost in _trail:
		ghost.visible = false


func _show_ball(innings: CricketMatch) -> void:
	if innings.state == "runup":
		_reset_ball()
		return
	var at := innings.ball
	var fresh := not ball_mesh.visible
	ball_mesh.visible = true
	ball_mesh.position = at
	ball_mesh.rotation += Vector3(0.3, 0.1, 0.0)
	ball_shadow.visible = true
	ball_shadow.position = Vector3(at.x, 0.012, at.z)
	var flying := innings.state in ["coming", "hit", "past"] and innings.ball_v.length() > 3.0
	for index in _trail.size():
		var ghost := _trail[index]
		ghost.visible = flying and not fresh
		if ghost.visible:
			ghost.position = at - innings.ball_v * (0.012 * (index + 1))


func _show_bowler(innings: CricketMatch) -> void:
	var rig: AvatarRig = rigs.get(innings.bowler)
	if rig == null:
		return
	if innings.state == "runup":
		var t := innings.run_up()
		var start := Vector3(CricketMatch.RELEASE.x + 0.15, 0, CricketMatch.RELEASE.z - RUN_FROM)
		var crease := Vector3(CricketMatch.RELEASE.x + 0.15, 0, CricketMatch.RELEASE.z - 0.4)
		rig.position = start.lerp(crease, t)
		rig.rotation.y = 0.0
		rig.moving = 1.0 if t < 0.97 else 0.0
		rig.set_gesture("raise" if t > 0.82 else "")
	elif innings.state == "coming":
		# The follow-through, down towards where they'll field from.
		var home: Vector3 = innings.fielders[innings.fielders.size() - 1]["home"]
		rig.position = rig.position.move_toward(home, 3.0 * _dt)
		rig.moving = 0.5
		rig.set_gesture("")


func _show_fielders(innings: CricketMatch, _delta: float) -> void:
	for fielder: Dictionary in innings.fielders:
		var id := str(fielder["id"])
		var rig: AvatarRig = rigs.get(id)
		if rig == null:
			continue
		if id == innings.bowler and innings.state in ["runup", "coming"]:
			continue
		var at: Vector3 = fielder["at"]
		var step := at - rig.position
		rig.position = at
		var speed := float(fielder["moving"])
		rig.moving = clampf(speed / 5.0, 0.0, 1.0)
		if speed > 0.4 and step.length() > 0.0005:
			rig.rotation.y = atan2(step.x, step.z)
		else:
			var watch := innings.ball if innings.state in ["hit", "dead"] else Vector3.ZERO
			rig.rotation.y = lerp_angle(rig.rotation.y, atan2(watch.x - at.x, watch.z - at.z), 0.1)


func _show_batter(innings: CricketMatch) -> void:
	var you: AvatarRig = rigs.get("you")
	if you == null:
		return
	var swing := innings.bat_swing()
	# Wound up, then round through the line of the ball: the body turns, the
	# arms (and the bat in them) go with it.
	var wound := -0.55 + 0.08 * sin(_clock * 2.2)
	you.twist = lerpf(wound, 1.15, ease(swing, 0.6)) if swing > 0.0 else wound
	if innings.state == "runup" and innings.run_up() < 0.05:
		you.twist = wound


func _on_ball_over(what: Dictionary) -> void:
	var kind := str(what["kind"])
	match kind:
		"bowled", "dragged_on":
			bin.knock(Vector3(_match.ball_v.x, 0, -1.0 if _match.ball_v.z < 0.0 else 1.0), 0.9)
		"car", "ms_car":
			_alarm = 4.0
			Sfx.play(self, "alarm", -6.0)
		"four", "six":
			Sfx.play(self, "applause", -10.0)
	var you: AvatarRig = rigs.get("you")
	if you != null:
		var good := kind in ["four", "six", "ms_car", "car", "runs2", "runs3"]
		var bad := bool(what.get("out", false))
		you.set_gesture("cheer" if good else ("shrug" if bad else "bat"))
	var by := str(what.get("by", ""))
	if not by.is_empty() and rigs.has(by) and bool(what.get("out", false)):
		(rigs[by] as AvatarRig).set_gesture("cheer")
	elif rigs.has(_match.bowler) and bool(what.get("out", false)):
		(rigs[_match.bowler] as AvatarRig).set_gesture("cheer")


## The next ball: everyone back to ready.
func ready_for_ball() -> void:
	for id: String in rigs:
		var rig: AvatarRig = rigs[id]
		rig.set_gesture("bat" if id == "you" else "")


func on_contact() -> void:
	Sfx.play(self, "bat", -2.0)


# --- The camera --------------------------------------------------------------------

## Where the camera should be: {from, at, fov}, in this node's space.
func camera_shot() -> Dictionary:
	return {"from": _from, "at": _look, "fov": _fov}


func _aim_camera(innings: CricketMatch, delta: float) -> void:
	var from := BEHIND_FROM
	var look := BEHIND_AT
	var fov := 50.0
	var follow := innings.state == "hit" or (innings.state == "dead" and innings.contact.has("timing"))
	if follow:
		var ball := innings.ball
		var far := Vector2(ball.x, ball.z).length()
		look = Vector3(ball.x * 0.8, clampf(ball.y * 0.7, 0.6, 4.0), minf(ball.z, -2.0) * 0.85)
		# Up for a better look, never back through the canteen wall.
		from = BEHIND_FROM + Vector3(0, clampf(far * 0.14, 0.0, 3.6), 0)
		fov = clampf(50.0 + far * 0.5, 50.0, 62.0)
	var rate := 1.0 - exp(-delta * (5.0 if follow else 2.5)) if delta > 0.0 else 1.0
	_from = _from.lerp(from, rate)
	_look = _look.lerp(look, rate)
	_fov = lerpf(_fov, fov, rate)

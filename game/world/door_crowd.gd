class_name DoorCrowd
extends Node3D
## "The family at the door" in the flesh (physics part 3): half the colony
## in the ward's doorway, pressed against the guard, the glass door rattling.
## CrowdPush moves them; this draws them and listens to the crisis card:
## each right answer eases them back, each wrong one leans them in, and a
## wrong call when someone picks up a weapon breaks the line. Then they
## surge, and the drip stand and the dustbin go over. When it's done they
## leave, one after another, and whatever fell stays fallen for the day.

const EXTRAS := 6
## Where they stand when they arrive (x, z on the ward floor), the guard's
## spot, and where the props go.
const HOMES := [Vector2(8.55, 0.45), Vector2(8.6, 1.05), Vector2(8.5, 1.65), Vector2(8.0, 0.75), Vector2(8.0, 1.4),
	Vector2(8.45, 2.25)]
const GUARD_AT := Vector2(7.35, 1.1)
## Both on the way a surge goes, clear of where the crowd stands when it's
## calm, and clear of the doctor's way from the door to the desk.
const DRIP_AT := Vector2(5.2, 2.15)
const BIN_AT := Vector2(6.1, 2.1)
## Where they push towards (in front of the desk) and leave by.
const GOAL := Vector2(3.0, 2.0)
const EXIT := Vector2(8.75, 1.0)
const START := 0.45
const EASE := 0.12
const LEAN_IN := 0.18
const SAYS := "physics_crowd"
## A dozen real people talking over each other behind a door, round and
## round (tools/make_crowd.py).
const VOICES := "res://assets/voices/crowd.ogg"
const CLOTHES := [Color("#F07C5A"), Color("#3E8E5A"), Color("#24427A"), Color("#C9A15A"), Color("#6A4C9C"),
	Color("#E8EEEE"), Color("#8C2F4B"), Color("#2B2F33"), Color("#5E9FD0")]
const LOWER := [Color("#2B2F33"), Color("#3A3F58"), Color("#5A4B3C"), Color("#E8E2D0")]
const KHAKI := Color("#B49A5E")

var profile: PlayerProfile
var push: CrowdPush
## "", then "calm" (every answer right), "rough" (not all right) or "burst"
## (the line broke) once the card is done.
var outcome := ""
## The card's moment has been shown (the camera looked at the door).
var moment_done := false
var props: Array[LooseProp] = []
var knocked := 0
var figures: Array[Dictionary] = []
## The guard's body in the push (the last one).
var guard := -1

var _rng: SeededRandom
var _door: Node3D
var _door_home := Transform3D.IDENTITY
var _door_open := 0.0
var _answered := 0
var _murmur: AudioStreamPlayer
var _clock := 0.0


func _init(for_profile: PlayerProfile = null, area: WalkArea = null, with_seed: int = 1) -> void:
	profile = for_profile
	_rng = SeededRandom.new(with_seed)
	push = CrowdPush.new(GOAL, EXIT, area, with_seed * 7 + 3)
	push.pressure = START
	name = "DoorCrowd"


## Puts everyone in place. door: the ward's glass door, swung open by the
## crowd; seated: where the family already sits (they don't move); extra:
## props already on the floor that a surge can knock (the rains' sign).
func build(door: Node3D, seated: Array, extra: Array = []) -> void:
	for at: Vector2 in seated:
		push.add(at, 1.0, true)
	for index in EXTRAS:
		var home: Vector2 = HOMES[index]
		var body := push.add(home + Vector2(_rng.range_float(-0.06, 0.06), _rng.range_float(-0.06, 0.06)),
			_rng.range_float(0.85, 1.2))
		figures.append(_figure(body, false))
	guard = push.add(GUARD_AT, 2.6)
	figures.append(_figure(guard, true))
	for kind_at: Array in [["drip", DRIP_AT, 0.925], ["dustbin", BIN_AT, CricketMatch.BIN_TOP / 2.0]]:
		var prop := LooseProp.make(str(kind_at[0]))
		add_child(prop)
		prop.position = Vector3((kind_at[1] as Vector2).x, float(kind_at[2]), (kind_at[1] as Vector2).y)
		prop.set_home()
		props.append(prop)
	for thing: Variant in extra:
		if thing is LooseProp and not (thing as LooseProp).knocked:
			props.append(thing as LooseProp)
	_door = door
	if _door != null:
		_door_home = _door.transform
	_door_open = 1.0
	_murmur = AudioStreamPlayer.new()
	_murmur.name = "Murmur"
	add_child(_murmur)
	_place_all()


func _ready() -> void:
	if _murmur != null and Voice.enabled and GameSettings.current.effects > 0.0:
		GameSettings.ensure_buses()
		var voices := (load(VOICES) as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		voices.loop = true
		_murmur.stream = voices
		_murmur.bus = &"Effects"
		_murmur.volume_db = _murmur_db()
		_murmur.play()


func _murmur_db() -> float:
	if push.leaving:
		return -40.0
	return lerpf(-26.0, -12.0, push.pressure)


## Gives the loudest their props from the crisis card: the cousin films on
## his phone, someone holds the bill up for the corridor.
func dress(facts: Array) -> void:
	var all := " ".join(facts)
	if all.contains("filming") and figures.size() > 1:
		_hold(figures[1], LowPoly.box(Vector3(0.07, 0.13, 0.012), Color("#1E2226")))
		figures[1]["filming"] = true
	if all.contains("bill") and figures.size() > 2:
		_hold(figures[2], LowPoly.box(Vector3(0.2, 0.28, 0.006), Color("#F4F1E8")))
		figures[2]["waving"] = true


func _hold(figure: Dictionary, thing: MeshInstance3D) -> void:
	var arm: Node3D = figure["arm_r"]
	arm.add_child(thing)
	thing.position = Vector3(0, -0.6, 0.04)


## Reads the crisis card as it goes: each answered step eases the crowd or
## leans it in, and a wrong call at the weapon breaks the line.
func read(task: CrisisTask) -> void:
	while _answered < task.marks.size():
		var right := task.marks[_answered] >= 0.999
		var step_id := str(task.steps[_answered].get("id", ""))
		_answered += 1
		if step_id == "s4" and not right:
			_burst()
		elif not push.surge:
			push.pressure = clampf(push.pressure + (-EASE if right else LEAN_IN), 0.05, 0.95)
	if task.finished and outcome.is_empty():
		# The same split as Grace's line after it: all right, they go down
		# with the forms; anything less, security walks them down.
		if push.surge:
			outcome = "burst"
		elif task.all_right():
			outcome = "calm"
			push.pressure = minf(push.pressure, 0.12)
		else:
			outcome = "rough"


func _burst() -> void:
	if push.surge:
		return
	push.break_line()
	Sfx.play(self, "thud", -2.0)


## The card is done: the moment the camera shows (see Ward).
func settle() -> void:
	if outcome.is_empty():
		outcome = "calm"
	if outcome == "calm":
		push.pressure = 0.05


## Everyone goes home (or is walked down by security).
func leave() -> void:
	push.leave()


func tick(delta: float) -> void:
	_clock += delta
	push.tick(delta)
	_knock_props()
	_place_all()
	_swing_door(delta)
	if _murmur != null and _murmur.playing:
		_murmur.volume_db = lerpf(_murmur.volume_db, _murmur_db(), minf(1.0, delta * 2.0))
		if push.all_gone() and _murmur.volume_db < -38.0:
			_murmur.stop()


func _knock_props() -> void:
	for body: Dictionary in push.bodies:
		if body["gone"] or body["fixed"]:
			continue
		var speed := (body["v"] as Vector2).length()
		if speed < 0.4:
			continue
		var at: Vector2 = body["p"]
		for prop in props:
			if prop.knocked or not is_instance_valid(prop):
				continue
			var spot := Vector2(prop.global_position.x, prop.global_position.z)
			if at.distance_to(spot) < float(body["r"]) + 0.25:
				var way: Vector2 = body["v"]
				prop.knock(Vector3(way.x, 0.0, way.y), 1.2)
				knocked += 1


## The glass door: pushed wide by the crowd, rattling with the pressure,
## swinging shut once they've gone.
func _swing_door(delta: float) -> void:
	if _door == null or not is_instance_valid(_door):
		return
	var want := 0.0 if push.all_gone() else 1.0
	_door_open = move_toward(_door_open, want, delta * 0.8)
	var angle := -deg_to_rad(78.0) * _door_open
	if not push.leaving:
		angle += sin(_clock * 23.0) * 0.035 * push.pressure
	var hinge := _door_home.origin + Vector3(0, 0, -0.75)
	var basis := Basis(Vector3.UP, angle)
	_door.transform = Transform3D(basis * _door_home.basis, hinge + basis * Vector3(0, 0, 0.75))


func _place_all() -> void:
	for figure: Dictionary in figures:
		_place(figure)


func _place(figure: Dictionary) -> void:
	var index := int(figure["body"])
	var body := push.bodies[index]
	var node: Node3D = figure["node"]
	var p: Vector2 = body["p"]
	if body["gone"]:
		# Through the door and out of sight.
		node.position.x += 1.3 * get_process_delta_time()
		node.visible = node.position.x < 9.3
		return
	var v: Vector2 = body["v"]
	var speed := v.length()
	node.position = Vector3(p.x, 0.0, p.y)
	var facing := v if speed > 0.3 else (push.exit - p if push.leaving else push.goal - p)
	if figure["guard"] and not push.leaving and not push.surge:
		# The guard faces the crowd, holding the line.
		facing = Vector2(1, 0)
	if facing.length() > 0.01:
		var yaw := atan2(facing.x, facing.y)
		node.rotation.y = lerp_angle(node.rotation.y, yaw, 0.25)
	var down := push.down_share(index)
	var lean: Node3D = figure["lean"]
	var push_lean := 0.0 if push.leaving else (0.1 + 0.18 * push.pressure)
	if figure["guard"] and not push.leaving:
		push_lean = -0.08 - 0.12 * push.pressure
	lean.rotation.x = lerpf(push_lean, 1.35, down)
	lean.position.y = -0.35 * down
	# Legs walk while they move.
	figure["step"] = float(figure["step"]) + speed * 9.0 * get_process_delta_time()
	var swing := sin(float(figure["step"])) * minf(0.6, speed * 0.7)
	(figure["leg_l"] as Node3D).rotation.x = swing
	(figure["leg_r"] as Node3D).rotation.x = -swing
	var arm_l: Node3D = figure["arm_l"]
	var arm_r: Node3D = figure["arm_r"]
	if figure["guard"]:
		var spread := 0.0 if push.leaving else 1.25
		arm_l.rotation = Vector3(-0.3, 0, -spread)
		arm_r.rotation = Vector3(-0.3, 0, spread)
	elif figure.get("filming", false) and not push.leaving:
		arm_r.rotation = Vector3(-2.2, 0, 0.15)
		arm_l.rotation = Vector3(-swing * 0.5, 0, 0)
	elif not push.leaving and (figure.get("waving", false) or (figure["loud"] and push.pressure > 0.55)):
		var shake := sin(_clock * 9.0 + float(figure["shake"])) * 0.35 * push.pressure
		arm_r.rotation = Vector3(-2.5 + shake, 0, 0.1)
		arm_l.rotation = Vector3(-swing * 0.5, 0, 0)
	else:
		arm_r.rotation = Vector3(swing * 0.5, 0, 0)
		arm_l.rotation = Vector3(-swing * 0.5, 0, 0)


## A standing figure, front towards +z: legs, a kurta or shirt, arms that
## hinge at the shoulder, a head. The guard in khaki with a cap.
func _figure(body: int, is_guard: bool) -> Dictionary:
	var node := Node3D.new()
	node.name = "Guard" if is_guard else "Relative"
	add_child(node)
	var lean := LowPoly.joint(node, "Lean", Vector3.ZERO)
	var top: Color = KHAKI if is_guard else _rng.pick(CLOTHES)
	var bottom: Color = KHAKI.darkened(0.25) if is_guard else _rng.pick(LOWER)
	var skin: Color = AvatarConfig.SKIN_TONES[_rng.next_int_in(2, 9)]
	var hair: Color = AvatarConfig.HAIR_COLOURS[_rng.pick([0, 0, 0, 1, 1, 2, 5, 6])]
	var legs: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var hip := LowPoly.joint(lean, "Hip", Vector3(0.085 * side, 0.8, 0))
		LowPoly.put(hip, LowPoly.box(Vector3(0.11, 0.8, 0.13), bottom), Vector3(0, -0.4, 0))
		LowPoly.put(hip, LowPoly.box(Vector3(0.11, 0.06, 0.2), Color("#2A2522")), Vector3(0, -0.78, 0.03))
		legs.append(hip)
	LowPoly.put(lean, LowPoly.cylinder(0.17, 0.2, 0.58, 6, top), Vector3(0, 1.08, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.7))
	var arms: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var shoulder := LowPoly.joint(lean, "Shoulder", Vector3(0.22 * side, 1.33, 0))
		LowPoly.put(shoulder, LowPoly.box(Vector3(0.08, 0.56, 0.09), top), Vector3(0, -0.27, 0))
		LowPoly.put(shoulder, LowPoly.sphere(0.045, skin, 6, 4), Vector3(0, -0.58, 0))
		arms.append(shoulder)
	LowPoly.put(lean, LowPoly.cylinder(0.05, 0.05, 0.08, 5, skin), Vector3(0, 1.4, 0))
	LowPoly.put(lean, LowPoly.sphere(0.13, skin, 7, 4), Vector3(0, 1.53, 0))
	if is_guard:
		LowPoly.put(lean, LowPoly.cylinder(0.13, 0.14, 0.07, 8, Color("#5B4B2E")), Vector3(0, 1.66, 0))
	else:
		LowPoly.put(lean, LowPoly.sphere(0.14, hair, 7, 3, true), Vector3(0, 1.55, -0.015), Vector3(-0.4, 0, 0))
	return {"node": node, "lean": lean, "body": body, "guard": is_guard, "leg_l": legs[0], "leg_r": legs[1],
		"arm_l": arms[0], "arm_r": arms[1], "step": _rng.range_float(0.0, TAU), "loud": _rng.chance(0.5),
		"shake": _rng.range_float(0.0, TAU)}


## The line for the walk after it's over (told once each, then nothing).
func after_line() -> String:
	if profile == null or outcome.is_empty():
		return ""
	return profile.fresh_telling(SAYS + "_" + outcome, lines().get(outcome, []))


static func lines() -> Dictionary:
	return StoryBook.chapter("physics").get("crowd", {})

class_name Monsoon
extends Node3D
## The rains (physics part 3): on a monsoon day the ward's windows run with
## rain, the roof leaks into steel buckets (each drop falls and lands for
## real, and the buckets fill through the day), walked-in water lies in
## puddles with a yellow sign, and the floor is slippery: stop on a wet
## patch and you slide on a little; walk into one short of sleep and your
## feet go. Plain seeded code, the same on every phone; the sign is a
## LooseProp, so if you walk into it, it goes over for real.
##
## Days: the dengue day of the written story (Day 15, "it's dengue season")
## and every day of a Chief's monsoon week (ChiefDays.event_for).

signal slipped

const STORY_DAY := 15
## Rain streaks on each window, how fast they fall and how long they are.
const STREAKS := 10
const RAIN_SPEED := 3.6
const STREAK := 0.13
## Drops from a leak: one every DRIP_EVERY seconds or so, falling for real.
const GRAVITY := 9.8
const DRIP_EVERY := 0.85
## How much a drop raises the water in a bucket (metres), and how full a
## bucket gets.
const DROP_RISE := 0.0006
const BUCKET_TOP := 0.26
## Sliding on a wet floor: how much of your walking speed carries on when you
## stop, how fast it dies, and a slip's sideways shove.
const CARRY := 0.45
const GRIP := 5.0
const SLIP_SHOVE := 1.05
const SLIP_TIME := 0.7
## From this tiredness (Life.tremor) a puddle can take your feet, at most
## once a day.
const SLIP_FROM := 0.35
const SAYS := "monsoon"
const WATER := Color("#3D5566")
const RAIN := Color("#DCE9F2")
const STEEL := Color("#A8B2BA")
const OVERCAST := Color("#7F909C")
## Water on the floor: pale and glassy, so it reads as wet, not as a hole.
const PUDDLE := Color(0.62, 0.75, 0.84, 0.62)

var profile: PlayerProfile
var day := 0
var walk_area: WalkArea
## Puddles on the floor: {"at": Vector2 (x, z), "radii": Vector2, "turn": float}.
var puddles: Array[Dictionary] = []
## Leaks: {"from": Vector3, "bucket": Vector3, "level": float, "drop": node,
## "y": float, "v": float, "wait": float}.
var leaks: Array[Dictionary] = []
var sign: LooseProp
var slips := 0
var slides := 0
var sign_knocked := false
var _rng: SeededRandom
var _streaks: Array[MeshInstance3D] = []
var _windows: Array[Vector3] = []
var _rain_sound: AudioStreamPlayer
var _last := Vector2.INF
var _speed := Vector2.ZERO
var _slide := Vector2.ZERO
var _was_walking := false
var _in_puddle := false
var _slip_left := 0.0
var _rig: Node3D
var _clock := 0.0


static func on(for_profile: PlayerProfile, on_day: int) -> bool:
	return on_day == STORY_DAY or ChiefDays.event_for(for_profile, on_day) == "monsoon"


static func lines() -> Dictionary:
	return (StoryBook.chapter("physics").get("monsoon", {}) as Dictionary)


func _init(for_profile: PlayerProfile = null, on_day: int = 0, area: WalkArea = null, with_seed: int = 1) -> void:
	profile = for_profile
	day = on_day
	walk_area = area
	name = "Monsoon"
	_rng = SeededRandom.new(absi(with_seed) % 1000003 + 29)


## windows: the middle of each window's glass; leak_spots and puddle_spots:
## where on the floor (x, z) leaks and puddles may go.
func build(windows: Array, leak_spots: Array, puddle_spots: Array) -> void:
	for window: Vector3 in windows:
		_windows.append(window)
		for index in STREAKS:
			var streak := LowPoly.box(Vector3(0.006, STREAK, 0.004), RAIN)
			streak.name = "Rain"
			add_child(streak)
			streak.position = window + Vector3(_rng.range_float(-0.42, 0.42), _rng.range_float(-0.5, 0.5), 0.054)
			streak.rotation.z = 0.12
			_streaks.append(streak)
	var leak_order := _rng.shuffled(leak_spots)
	for spot: Vector2 in leak_order.slice(0, 2):
		var bucket := Vector3(spot.x, 0.0, spot.y)
		var pail := LowPoly.joint(self, "Bucket", bucket)
		LowPoly.put(pail, LowPoly.cylinder(0.17, 0.13, 0.3, 10, STEEL), Vector3(0, 0.15, 0))
		LowPoly.put(pail, LowPoly.torus(0.16, 0.18, STEEL.darkened(0.15), 10, 3), Vector3(0, 0.3, 0))
		var water := LowPoly.cylinder(0.155, 0.155, 0.01, 10, WATER)
		water.name = "Water"
		pail.add_child(water)
		var drop := LowPoly.sphere(0.014, RAIN, 6, 4)
		drop.name = "Drop"
		add_child(drop)
		drop.visible = false
		var start_level := _rng.range_float(0.04, 0.09)
		water.position = Vector3(0, start_level, 0)
		leaks.append({"from": bucket + Vector3(0, 3.15, 0), "bucket": bucket, "level": start_level, "drop": drop,
			"water": water, "y": 3.15, "v": 0.0, "wait": _rng.range_float(0.0, DRIP_EVERY)})
		if walk_area != null:
			walk_area.add_blocker(Rect2(spot.x - 0.2, spot.y - 0.2, 0.4, 0.4))
	# Puddles where water was walked in, and round the buckets where it
	# splashes.
	# The first spot (by the door, where water is walked in) always gets one,
	# and the sign goes by it.
	var puddle_order: Array = []
	if not puddle_spots.is_empty():
		puddle_order = [puddle_spots[0]] + _rng.shuffled(puddle_spots.slice(1))
	for spot: Vector2 in puddle_order.slice(0, 3):
		_add_puddle(spot, Vector2(_rng.range_float(0.45, 0.7), _rng.range_float(0.3, 0.45)), _rng.range_float(0.0, PI))
	for leak: Dictionary in leaks:
		var at := Vector2((leak["bucket"] as Vector3).x, (leak["bucket"] as Vector3).z)
		_add_puddle(at + Vector2(0.32, 0.18), Vector2(0.38, 0.26), _rng.range_float(0.0, PI))
	if not puddles.is_empty():
		var first: Dictionary = puddles[0]
		sign = LooseProp.make("sign")
		add_child(sign)
		var at: Vector2 = first["at"] + Vector2(0.0, -(first["radii"] as Vector2).y - 0.25)
		# Stood on the floor: the middle is half-way up.
		sign.position = Vector3(at.x, 0.31, at.y)
		sign.set_home()
	_rain_sound = AudioStreamPlayer.new()
	_rain_sound.name = "RainSound"
	add_child(_rain_sound)


func _add_puddle(at: Vector2, radii: Vector2, turn: float) -> void:
	var puddle := Node3D.new()
	puddle.name = "Puddle"
	add_child(puddle)
	puddle.position = Vector3(at.x, 0.008, at.y)
	puddle.rotation.y = turn
	# One wide pool and a smaller lobe off its end, so it isn't a perfect disc.
	for lobe: Array in [[Vector2.ZERO, radii], [Vector2(radii.x * 0.62, radii.y * 0.25), radii * 0.5]]:
		var part := LowPoly.cylinder(1.0, 1.0, 0.004, 14, WATER)
		part.material_override = _puddle_material()
		puddle.add_child(part)
		part.position = Vector3((lobe[0] as Vector2).x, 0.0, (lobe[0] as Vector2).y)
		part.scale = Vector3((lobe[1] as Vector2).x, 1.0, (lobe[1] as Vector2).y)
	puddles.append({"at": at, "radii": radii, "turn": turn})


static var _puddle_look: StandardMaterial3D


static func _puddle_material() -> StandardMaterial3D:
	if _puddle_look == null:
		_puddle_look = StandardMaterial3D.new()
		_puddle_look.albedo_color = PUDDLE
		_puddle_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_puddle_look.roughness = 0.05
		_puddle_look.metallic_specular = 0.9
	return _puddle_look


func _ready() -> void:
	if _rain_sound != null and Voice.enabled and GameSettings.current.effects > 0.0:
		GameSettings.ensure_buses()
		var loop := Sfx.stream("rain").duplicate() as AudioStreamWAV
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin = 0
		loop.loop_end = loop.data.size() / 2
		_rain_sound.stream = loop
		_rain_sound.bus = &"Effects"
		_rain_sound.volume_db = -22.0
		_rain_sound.play()


## Is this spot on the floor (x, z) in a puddle?
func wet(spot: Vector2) -> bool:
	for puddle: Dictionary in puddles:
		var local := (spot - (puddle["at"] as Vector2)).rotated(float(puddle["turn"]))
		var radii: Vector2 = puddle["radii"]
		if Vector2(local.x / radii.x, local.y / radii.y).length() <= 1.0:
			return true
	return false


## Every frame: the rain, the drips, and the doctor's feet on a wet floor.
## walking: the doctor is on a route this frame. Returns true if the doctor
## slipped this frame (the ward says something about it).
func tick(delta: float, rig: Node3D, walking: bool) -> bool:
	_clock += delta
	_rain(delta)
	_drips(delta)
	return _feet(delta, rig, walking)


func _rain(delta: float) -> void:
	for index in _streaks.size():
		var streak := _streaks[index]
		var window := _windows[index / STREAKS]
		streak.position.y -= RAIN_SPEED * delta
		streak.position.x -= RAIN_SPEED * delta * 0.12
		if streak.position.y < window.y - 0.5 + STREAK * 0.5:
			streak.position.y = window.y + 0.5 - STREAK * 0.5
			streak.position.x = window.x + _rng.range_float(-0.42, 0.42)


func _drips(delta: float) -> void:
	for leak: Dictionary in leaks:
		var drop: Node3D = leak["drop"]
		if not drop.visible:
			leak["wait"] = float(leak["wait"]) - delta
			if float(leak["wait"]) <= 0.0:
				drop.visible = true
				leak["y"] = 3.15
				leak["v"] = 0.0
				drop.position = leak["from"]
			continue
		leak["v"] = float(leak["v"]) + GRAVITY * delta
		leak["y"] = float(leak["y"]) - float(leak["v"]) * delta
		var surface := (leak["bucket"] as Vector3).y + float(leak["level"])
		if float(leak["y"]) <= surface:
			drop.visible = false
			leak["wait"] = DRIP_EVERY * _rng.range_float(0.7, 1.3)
			leak["level"] = minf(BUCKET_TOP, float(leak["level"]) + DROP_RISE)
			(leak["water"] as Node3D).position.y = float(leak["level"])
			if _near_camera(leak["bucket"] as Vector3):
				Sfx.play(self, "plink", -16.0)
		else:
			drop.position = Vector3((leak["from"] as Vector3).x, float(leak["y"]), (leak["from"] as Vector3).z)


func _near_camera(point: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	return camera != null and camera.global_position.distance_to(to_global(point)) < 7.0


func _feet(delta: float, rig: Node3D, walking: bool) -> bool:
	if rig == null:
		return false
	_rig = rig
	var here := Vector2(rig.position.x, rig.position.z)
	if _last != Vector2.INF and delta > 0.0:
		_speed = _speed.lerp((here - _last) / delta, minf(1.0, delta * 12.0))
	var slipped_now := false
	var on_wet := wet(here)
	if walking and on_wet and not _in_puddle:
		slipped_now = _maybe_slip()
		# A doctor with a body of their own (DoctorWeight) wobbles for real:
		# a kick to the balance and arms out, instead of the old rock.
		var weight: Variant = _weight_of(rig)
		if slipped_now and weight != null:
			(weight as DoctorWeight).slip(Vector3(_slide.x, 0.0, _slide.y))
			_slip_left = 0.0
	_in_puddle = on_wet
	# Stopping on a wet floor: the feet carry on a little.
	if _was_walking and not walking and on_wet and _speed.length() > 0.4:
		_slide = _speed * CARRY
		slides += 1
	_was_walking = walking
	if _slide.length() > 0.02:
		var next := here + _slide * delta
		if walk_area == null or walk_area.is_walkable(next):
			rig.position.x = next.x
			rig.position.z = next.y
		else:
			_slide = Vector2.ZERO
		_slide *= exp(-GRIP * delta)
	else:
		_slide = Vector2.ZERO
	# A slip: arms out, a wobble, then steady.
	if _slip_left > 0.0:
		_slip_left -= delta
		var share := maxf(0.0, _slip_left / SLIP_TIME)
		rig.rotation.z = sin(_clock * 19.0) * 0.16 * share
		if _slip_left <= 0.0:
			rig.rotation.z = 0.0
	_last = Vector2(rig.position.x, rig.position.z)
	_knock_sign(rig)
	return slipped_now


static func _weight_of(rig: Node3D) -> Variant:
	var rig_body: Variant = rig.get("body") if rig is AvatarRig else null
	if rig_body is DoctorBody and (rig_body as DoctorBody).weight != null:
		return (rig_body as DoctorBody).weight
	return null


func _maybe_slip() -> bool:
	var tired := Life.tremor(profile) if profile != null else 0.0
	if tired < SLIP_FROM or slips > 0:
		return false
	if not _rng.chance(0.3 + 0.5 * tired):
		return false
	slips += 1
	var side := 1.0 if _rng.chance(0.5) else -1.0
	var along := _speed.normalized() if _speed.length() > 0.05 else Vector2(1, 0)
	_slide = (along + along.orthogonal() * side * 0.8).normalized() * SLIP_SHOVE
	_slip_left = SLIP_TIME
	Sfx.play(self, "splash", -8.0)
	slipped.emit()
	return true


## Walk into the yellow sign and over it goes.
func _knock_sign(rig: Node3D) -> void:
	if sign == null or sign.knocked or _speed.length() < 0.5:
		return
	var gap := Vector2(sign.position.x - rig.position.x, sign.position.z - rig.position.z)
	if gap.length() < 0.38:
		sign.knock(Vector3(gap.x, 0.0, gap.y).normalized() if gap.length() > 0.01 else Vector3(_speed.x, 0, _speed.y), 0.9)
		sign_knocked = true


## Which way a slip is sliding the doctor (world, flat), for a fall.
func slide_way() -> Vector3:
	return Vector3(_slide.x, 0.0, _slide.y).normalized() if _slide.length() > 0.01 else Vector3.ZERO


## The sign went over this frame (the ward says something, once).
func take_sign_knock() -> bool:
	var was := sign_knocked
	sign_knocked = false
	return was


func sign_line() -> String:
	if profile == null:
		return ""
	return profile.fresh_telling(SAYS + "_sign", lines().get("sign", []))


## What a nurse or the doctor's own head says about a slip: told once each
## per career, then nothing.
func slip_line() -> String:
	if profile == null:
		return ""
	return profile.fresh_telling(SAYS + "_slip", lines().get("slips", []))


## The rains' first line of the day, for the walk (told once each).
func morning_line() -> String:
	if profile == null:
		return ""
	return profile.fresh_telling(SAYS + "_morning", lines().get("mornings", []))

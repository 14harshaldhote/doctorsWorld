extends SceneTree
## The rains on the ward (physics part 3), run in a real world: Day 15 with
## rain on the windows, two leaks dripping into buckets, puddles and the
## yellow sign. The doctor walks to a bucket, stops on a puddle (the feet
## carry on), walks the puddles tired until they slip once, then walks into
## the sign. Checks each moment and saves pictures of it.
##
##   xvfb-run -a godot --path . --resolution 1688x780 -s res://tools/monsoon_look.gd -- OUT_DIR
##
## Without a display (--headless) it runs the checks and skips the pictures.

const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]

var _ward: Ward
var _doctor: PlayerProfile
var _out := ""
var _phase := "start"
var _clock := 0.0
var _failed := 0
var _fails: Array[String] = []
var _shots := {}
var _level_at_start := 0.0
var _stop_at := Vector2.ZERO
var _crossings := 0
var _ends: Array[Vector2] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	_doctor = PlayerProfile.new()
	_doctor.name = "Kabir Mehta"
	_doctor.day = 15
	_doctor.opening_seen = true
	_doctor.created = true
	_doctor.total_xp = 800
	_doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		_doctor.set_flag(flag)
	_sleep(8.0)
	_ward = Ward.new(_doctor)
	root.add_child(_ward)


func _sleep(hours: float) -> void:
	_doctor.set_count(Life.BED_DAY, _doctor.day)
	_doctor.set_count(Life.BED, 24 * 60 + int(Life.rule("wake", 390)) - int(hours * 60.0))
	_doctor.set_count(Life.ATE, 1)


func _expect(ok: bool, what: String) -> void:
	print("%s %s" % ["  ok  " if ok else "  FAIL", what])
	if not ok:
		_failed += 1
		_fails.append(what)


## Is this point in the room on screen (inside the safe part of the view)?
func _seen(point: Vector3) -> bool:
	var camera := _ward.camera
	if camera.is_position_behind(point):
		return false
	var at := camera.unproject_position(point)
	var size := root.get_viewport().get_visible_rect().size
	return at.x > 0.0 and at.y > 0.0 and at.x < size.x and at.y < size.y


func _shot(name: String) -> void:
	print("  %s: doctor at %s, on screen %s, looking at %s" % [name, _here(), _seen(_ward.player.position + Vector3(0, 1, 0)), _ward._camera_target])
	if _out.is_empty() or _shots.has(name) or DisplayServer.get_name() == "headless":
		return
	_shots[name] = true
	var path := "%s/%s.png" % [_out, name]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("  saved %s" % path)


func _go(to: Vector2) -> void:
	_ward._send("you", Vector3(to.x, 0.0, to.y), Ward.WALK_SPEED)


func _here() -> Vector2:
	return Vector2(_ward.player.position.x, _ward.player.position.z)


func _arrived() -> bool:
	return not _ward._routes.has("you")


func _rains() -> Monsoon:
	return _ward.monsoon


## A walkable spot about `far` metres from a puddle, to run at it from.
func _run_up(at: Vector2, far: float) -> Vector2:
	for turn in 16:
		var spot := at + Vector2(far, 0.0).rotated(TAU * turn / 16.0)
		if _ward.walk_area.is_walkable(spot) and not _rains().wet(spot):
			return spot
	return at + Vector2(-far, 0.0)


func _process(delta: float) -> bool:
	_clock += delta
	match _phase:
		"start":
			if _clock < 0.5:
				return false
			Autoplay.until(_ward, func() -> bool: return _ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
			var rains := _rains()
			_expect(rains != null, "it rains on Day 15")
			if rains == null:
				return _finish()
			_expect(rains.leaks.size() == 2 and rains.puddles.size() >= 3 and rains.sign != null,
				"two leaks, %d puddles and the sign" % rains.puddles.size())
			_expect(rains.wet(rains.puddles[0]["at"]) and Vector2(rains.puddles[0]["at"]).distance_to(
				Vector2(Ward.DOOR.x, Ward.DOOR.z)) < 2.0, "water walked in by the door")
			_level_at_start = float(rains.leaks[0]["level"])
			_phase = "look"
			_clock = 0.0
		"look":
			if _clock > 1.6:
				_shot("01_rainy_ward")
				var bucket: Vector3 = _rains().leaks[0]["bucket"]
				_go(_run_up(Vector2(bucket.x, bucket.z), 0.9))
				_phase = "to_bucket"
				_clock = 0.0
		"to_bucket":
			if _arrived() and _clock > 0.3:
				var leak: Dictionary = _rains().leaks[0]
				var drop: Node3D = leak["drop"]
				if drop.visible and float(leak["y"]) < 1.6:
					_shot("02_drip_into_bucket")
				if _clock > 6.0:
					_expect(float(leak["level"]) > _level_at_start, "the bucket fills (%.3f to %.3f m)" % [
						_level_at_start, float(leak["level"])])
					_expect(_shots.has("02_drip_into_bucket") or DisplayServer.get_name() == "headless",
						"a drop caught falling")
					var puddle: Dictionary = _rains().puddles[1]
					_go(_run_up(puddle["at"], 2.4))
					_phase = "run_up"
					_clock = 0.0
		"run_up":
			if _arrived() and _clock > 0.3:
				_go(_rains().puddles[1]["at"])
				_phase = "into_puddle"
				_clock = 0.0
		"into_puddle":
			if _arrived():
				_stop_at = _here()
				_expect(_rains().wet(_stop_at), "stopped in the puddle")
				_phase = "sliding"
				_clock = 0.0
		"sliding":
			if _clock > 0.12:
				_shot("03_slide_on_wet_floor")
			if _clock > 1.2:
				var slid := _here().distance_to(_stop_at)
				_expect(_rains().slides >= 1 and slid > 0.05 and slid < 0.7, "the feet carry on (%.2f m)" % slid)
				_expect(_rains().slips == 0, "rested: no slip")
				_sleep(3.0)
				_ends = [_run_up(_rains().puddles[0]["at"], 2.2), _run_up(_rains().puddles[2]["at"], 2.2)]
				_go(_ends[0])
				_phase = "tired_walks"
				_clock = 0.0
		"tired_walks":
			var rains := _rains()
			var weight := _ward.body.weight
			if rains.slips > 0:
				_lurch = maxf(_lurch, absf(weight.balance.lean.y))
				_arms = maxf(_arms, weight.balance.reflex)
				if weight.slipping() and weight.balance.reflex > 0.8 and absf(weight.balance.lean.y) > 0.1:
					_shot("04_tired_slip")
			if rains.slips > 0 and not weight.slipping() and weight.balance.lean.length() < 0.03:
				_expect(rains.slips == 1, "one slip")
				_expect(_doctor.count("monsoon_slips") == 1, "counted once")
				_expect(_lurch > 0.12 and _arms > 0.9, "the body lurches (%.0f degrees) and the arms go out" % rad_to_deg(_lurch))
				_expect(is_zero_approx(_ward.player.rotation.z), "steady again, on the doctor's own feet")
				_phase = "to_sign"
				_clock = 0.0
				var sign_at := Vector2(rains.sign.position.x, rains.sign.position.z)
				_go(_run_up(sign_at, 1.6))
			elif _arrived() and _clock > 0.2:
				_crossings += 1
				if _crossings > 10:
					_expect(false, "a tired doctor slips in ten puddle walks")
					return _finish()
				_go(_ends[_crossings % 2])
				_clock = 0.0
		"to_sign":
			if _arrived() and _clock > 0.3:
				var sign_at := Vector2(_rains().sign.position.x, _rains().sign.position.z)
				_go(sign_at + (sign_at - _here()).normalized() * 0.9)
				_phase = "through_sign"
				_clock = 0.0
		"through_sign":
			if _rains().sign.knocked:
				if _clock > 0.0 and not _shots.has("05_sign_over"):
					_clock = 0.0
					_phase = "sign_falls"
			elif _arrived() and _clock > 0.3:
				_expect(false, "walked through the sign")
				return _finish()
		"sign_falls":
			if _clock > 0.5:
				_shot("05_sign_tipping")
			if _clock > 3.0:
				var sign := _rains().sign
				var tilt := rad_to_deg(sign.global_transform.basis.y.angle_to(Vector3.UP))
				_shot("06_sign_down")
				_expect(sign.knocked and tilt > 50.0, "over goes the sign (%.0f degrees)" % tilt)
				_expect(sign.global_position.y > -0.05 and sign.global_position.y < 0.4, "and it lies on the floor (%.2f m)" %
					sign.global_position.y)
				_expect(_seen(sign.global_position), "where you can see it")
				return _finish()
	return false


var _lurch := 0.0
var _arms := 0.0


func _finish() -> bool:
	print("monsoon look: %s" % ("PASS" if _failed == 0 else "FAIL %s" % ", ".join(_fails)))
	quit(1 if _failed > 0 else 0)
	return true

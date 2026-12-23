extends SceneTree
## The doctor goes down (physics for your doctor, step 3), run in a real
## world: Day 15 on the ward, after three hours' sleep. Walking down the
## aisle the doctor's feet go (a slip that turns into a fall): down on the
## floor for real, then up onto one knee and back on their feet. Then, on
## another day with no dinner, a faint: knees first, out for a moment, up
## again. Checks each moment and saves pictures of it.
##
##   xvfb-run -a godot --path . --resolution 1688x780 -s res://tools/fall_look.gd -- OUT_DIR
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
var _close: Camera3D
var _lowest := 9.0
var _landed_at := -1.0
var _toasts_before := 0
var _shut := false
## The longest frame seen: a stage ends on the frame after its time is up.
var _frame := 0.0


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
	_doctor.total_xp = 900
	_doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		_doctor.set_flag(flag)
	_sleep(3.0, true)
	_ward = Ward.new(_doctor)
	root.add_child(_ward)


func _sleep(hours: float, ate: bool) -> void:
	_doctor.set_count(Life.BED_DAY, _doctor.day)
	_doctor.set_count(Life.BED, 24 * 60 + int(Life.rule("wake", 390)) - int(hours * 60.0))
	_doctor.set_count(Life.ATE, 1 if ate else 0)


func _expect(ok: bool, what: String) -> void:
	print("%s %s" % ["  ok  " if ok else "  FAIL", what])
	if not ok:
		_failed += 1
		_fails.append(what)


func _shot(name: String) -> void:
	if _out.is_empty() or _shots.has(name) or DisplayServer.get_name() == "headless":
		_shots[name] = true
		return
	_shots[name] = true
	var path := "%s/%s.png" % [_out, name]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("  saved %s" % path)


func _close_up() -> void:
	if _close == null:
		_close = Camera3D.new()
		_close.fov = 42.0
		_ward.add_child(_close)
	_close.make_current()


func _aim_close() -> void:
	if _close == null:
		return
	var at := _ward.player.global_position
	if _phase == "standing":
		# Standing again: back a little, so the head is in.
		_close.global_position = at + Vector3(2.0, 1.8, 3.2)
		_close.look_at(at + Vector3(0, 0.95, 0))
		return
	_close.global_position = at + Vector3(1.6, 1.6, 2.6)
	_close.look_at(at + Vector3(0, 0.6, 0))


func _hips_height() -> float:
	return _ward.player.joint("Hips").global_position.y - _ward.player.global_position.y


func _process(delta: float) -> bool:
	_clock += delta
	_frame = maxf(_frame, delta)
	_aim_close()
	match _phase:
		"start":
			if _clock < 0.5:
				return false
			Autoplay.until(_ward, func() -> bool: return _ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
			# Day 15 rains: the monsoon's own near-slip (monsoon_look) would
			# tell its "you stay up" line over this fall, so it's had today.
			if _ward.monsoon != null:
				_ward.monsoon.slips = 1
			_ward.player.global_position = Vector3(-5.6, 0, 0.1)
			_ward.settle_camera()
			_close_up()
			_ward._send("you", Vector3(1.0, 0, 0.1), Ward.WALK_SPEED)
			_phase = "walk"
			_clock = 0.0
		"walk":
			if _clock > 1.2:
				_toasts_before = _ward.toasts_waiting().size()
				_expect(_ward._fall("slip", Vector3(1, 0, 0) * Ward.SLIP_FALL), "the feet go: the doctor falls")
				_expect(not _ward._fall("slip", Vector3(1, 0, 0)), "and only once a day")
				_phase = "slip"
				_clock = 0.0
		"slip":
			var fall := _ward.fall
			if fall != null:
				_lowest = minf(_lowest, _hips_height())
				if fall.stage == "lying" and _landed_at < 0.0:
					_landed_at = _clock
				if fall.stage == "lying":
					_shot("07_slip_down")
				if fall.stage == "kneeling" and fall.clock > DoctorFall.KNEEL_TIME * 0.8:
					_shot("08_getting_up")
			else:
				_expect(_landed_at > 0.0 and _landed_at <= DoctorFall.MOST_DOWN + _frame * 2.0,
					"down on the floor in %.2f s" % _landed_at)
				_expect(_lowest < 0.4, "really down: the hips at %.2f m" % _lowest)
				_expect(_clock < DoctorFall.longest("slip") + _frame * 2.0, "and back up in %.2f s" % _clock)
				_expect(_ward.mode == "walk", "walking again")
				var lean := _ward.player.joint("Model").rotation
				_expect(_ward.player.ragdoll == null and absf(lean.x) < 0.3 and absf(lean.z) < 0.3,
					"standing on their own feet (ragdoll %s, lean %.2f, %.2f)" % [_ward.player.ragdoll, lean.x, lean.z])
				_expect(absf(_hips_height() - AvatarRig.HIP_HEIGHT) < 0.02, "upright (hips at %.2f m)" % _hips_height())
				_expect(_ward.walk_area.is_walkable(Vector2(_ward.player.position.x, _ward.player.position.z)),
					"somewhere the doctor can walk from")
				_expect(_ward.toasts_waiting().size() > _toasts_before, "and the fall has its line")
				_phase = "standing"
				_clock = 0.0
		"standing":
			if _clock > 0.4:
				_shot("09_back_up")
			if _clock > 1.0:
				# Another day: no dinner, an awful night.
				_doctor.day += 1
				_sleep(3.0, false)
				_doctor.set_count("fall_day", -1)
				_ward._send("you", Vector3(-4.0, 0, 0.1), Ward.WALK_SPEED)
				_phase = "faint_walk"
				_clock = 0.0
				_landed_at = -1.0
				_lowest = 9.0
		"faint_walk":
			if _clock > 0.8:
				_toasts_before = _ward.toasts_waiting().size()
				_expect(_ward._fall("faint", _ward.player.global_transform.basis.z * Ward.FAINT_PUSH), "the doctor faints")
				_phase = "faint"
				_clock = 0.0
		"faint":
			var fall := _ward.fall
			if fall != null:
				_lowest = minf(_lowest, _hips_height())
				if fall.stage == "lying":
					_shut = _shut or _ward.player.unconscious
					if _landed_at < 0.0:
						_landed_at = _clock
					if _clock > _landed_at + 1.0:
						_shot("10_fainted")
			else:
				_expect(_lowest < 0.45, "down (hips at %.2f m)" % _lowest)
				_expect(_shut, "out cold for a moment: eyes shut")
				_expect(_clock < DoctorFall.longest("faint") + _frame * 2.0, "up again in %.1f s" % _clock)
				_expect(_ward.mode == "walk" and not _ward.player.unconscious, "eyes open, walking again")
				_expect(_ward.toasts_waiting().size() > _toasts_before, "and the faint has its line")
				return _finish()
	if _clock > 20.0:
		_expect(false, "the %s step finished in time" % _phase)
		return _finish()
	return false


func _finish() -> bool:
	print("\n%s: %d failed" % ["PASS" if _failed == 0 else "FAIL", _failed])
	for fail in _fails:
		print("  FAIL %s" % fail)
	quit(0 if _failed == 0 else 1)
	return true

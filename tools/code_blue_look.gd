extends SceneTree
## A code blue in casualty, run in a real world with physics stepping (the
## unit tests can't step physics): someone on a bench collapses, the doctor
## runs over, the CPR screen opens, the robot pushes, shocks and finishes.
## Checks the fall lands on the floor in front of the bench and the screen
## opens once it's still, and saves pictures of each moment.
##
##   xvfb-run -a godot --path . --resolution 1688x780 -s res://tools/code_blue_look.gd -- OUT_DIR
##
## Without a display (--headless) it runs the checks and skips the pictures.

const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]

var _ward: Ward
var _out := ""
var _phase := "start"
var _clock := 0.0
var _patient: ShiftPatient
var _bot := AutoPlayer.new()
var _failed := 0
var _shots := {}
var _seen_shock := false
var _fails: Array[String] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.day = 12
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	_ward = Ward.new(doctor)
	root.add_child(_ward)
	_bot.pace = 0.25


func _expect(ok: bool, what: String) -> void:
	print("%s %s" % ["  ok  " if ok else "  FAIL", what])
	if not ok:
		_failed += 1
		_fails.append(what)


func _shot(name: String) -> void:
	if _out.is_empty() or _shots.has(name) or DisplayServer.get_name() == "headless":
		return
	_shots[name] = true
	var path := "%s/%s.png" % [_out, name]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("  saved %s" % path)


func _process(delta: float) -> bool:
	_clock += delta
	match _phase:
		"start":
			if _clock < 0.5:
				return false
			Autoplay.until(_ward, func() -> bool: return _ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
			_ward._walk_to_door()
			_phase = "to_casualty"
		"to_casualty":
			if _ward.place == "casualty":
				_ward.shift.collapse_at = -1
				_ward.shift.special_at = -1
				_patient = _ward.shift.make_patient("heart_attack")
				_patient.age = 58
				_patient.worsens = 0.0
				_ward.shift.patients.append(_patient)
				_phase = "seated"
				_clock = 0.0
		"seated":
			if _ward.casualty.seat_of(_patient) >= 0 and _clock > 1.0:
				_shot("01_waiting")
				_patient.severity = ShiftSim.CRASH_AT - 0.01
				_patient.worsens = 60.0
				_phase = "falling"
				_clock = 0.0
		"falling":
			if _ward.mode != "code" and _ward.view == null:
				_clock = 0.0
			elif _ward.mode == "code" and _ward.view == null:
				var doll := _ward.casualty.ragdoll_of(_patient)
				if _clock > 0.35:
					_shot("02_collapse")
				if doll != null and doll.settled() and not _shots.has("03_down"):
					var torso := (doll.bodies["torso"] as RigidBody3D).global_position
					var floor_y := _ward.casualty.floor_y()
					_expect(doll.head_point().y - floor_y < 0.3, "slumped off the bench, head on the floor (%.2f m up)" % (doll.head_point().y - floor_y))
					var seat := _ward.casualty.world(CasualtyRoom.SEATS[0])
					_expect(torso.z > seat.z - 0.1, "fell forwards, in front of the bench")
					_shot("03_down")
			elif _ward.view is CprView:
				_expect(_clock <= Ward.CODE_SETTLE + 0.2, "the CPR screen opens within %.0f s (%.1f s)" % [Ward.CODE_SETTLE, _clock])
				_phase = "cpr"
				_clock = 0.0
		"cpr":
			var view := _ward.view as CprView
			if view == null:
				_phase = "done"
				return false
			var task := view.task as CprTask
			if _clock > 0.4 and not _shots.has("04_check"):
				_shot("04_check")
				# And once from the room's camera, to see where they lie.
				_ward._camera_mode = "follow"
				_ward.active = ""
				_ward.settle_camera()
				_phase = "overview"
				_clock = 0.0
				return false
			if not task.finished:
				_bot.step(view, delta)
			if task.phase == "compress" and task.chest.depth > 4.0:
				_shot("05_push")
			if task.pads_on and task.phase == "rhythm":
				_shot("06_monitor")
			if task.jolt or (_seen_shock == false and task.shocks > 0):
				_seen_shock = true
				_clock = 0.0
				_phase = "shock"
			if view.result_open():
				_shot("08_result")
				_phase = "result"
				_clock = 0.0
		"overview":
			if _clock > 0.15 and not _shots.has("04b_overview"):
				# From straight above the body, nothing in the way.
				_shot("04b_overview")
				var body := _ward.casualty.ragdoll_of(_patient)
				_ward.set_process(false)
				_ward._layer.visible = false
				_ward.cpr_spot.visible = false
				var top := body.chest_point() if body != null else _ward.casualty.middle_point()
				_ward.camera.global_position = top + Vector3(0.0, 2.2, 0.6)
				_ward.camera.h_offset = 0.0
				_ward.camera.look_at(top)
				_clock = 0.0
				_phase = "above"
				return false
		"above":
			if _clock > 0.15:
				_shot("04c_above")
				_ward.set_process(true)
				_ward._layer.visible = true
				_ward.cpr_spot.visible = true
				var doll := _ward.casualty.ragdoll_of(_patient)
				if doll != null:
					var torso := doll.torso_spot()
					var spot := Vector2(torso.x, torso.z)
					_expect(_ward.casualty._lies_clear(spot, Vector2(doll.lying_along().x, doll.lying_along().z),
						doll.reach()), "lying clear of the benches and the desk")
				_ward.active = "cpr"
				_ward._camera_mode = "close"
				_ward.settle_camera()
				_phase = "cpr"
				_clock = 1.0
		"shock":
			if _clock > 0.12:
				_shot("07_shock")
				_phase = "cpr"
			var view := _ward.view as CprView
			if view != null and not view.task.finished:
				_bot.step(view, delta)
		"result":
			if _clock > 0.6:
				_ward.view.done_pressed.emit()
				_phase = "after"
				_clock = 0.0
		"after":
			if _clock > 0.8:
				_shot("09_after")
				_expect(_ward.mode in ["walk", "family"], "back to casualty (%s)" % _ward.mode)
				_expect(_patient.outcome in ["revived", "died"], "the arrest ended (%s)" % _patient.outcome)
				_phase = "done"
		"done":
			for what in _fails:
				print("  failed: " + what)
			print("\n%s: %d failed" % ["FAIL" if _failed > 0 else "PASS", _failed])
			quit(1 if _failed > 0 else 0)
			return true
	if _clock > 300.0:
		_expect(false, "stuck in %s" % _phase)
		quit(1)
		return true
	return false

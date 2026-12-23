extends SceneTree
## Hands on things (physics for your doctor, step 4), run in a real world:
## Day 12 on the ward. The doctor walks out to casualty and pushes the door
## open with a palm; comes back and rests a hand on the nurses' station
## counter; then a slip by a bed, and a hand grabs the bed. Checks each
## moment and saves pictures of it.
##
##   xvfb-run -a godot --path . --fixed-fps 60 --resolution 1688x780 -s res://tools/hands_look.gd -- OUT_DIR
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
var _gap := 9.0
var _grab_at := Vector3.ZERO


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	_doctor = PlayerProfile.new()
	_doctor.name = "Meera Pillai"
	_doctor.day = 12
	_doctor.opening_seen = true
	_doctor.created = true
	_doctor.total_xp = 900
	_doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		_doctor.set_flag(flag)
	_doctor.set_count(Life.BED_DAY, _doctor.day)
	_doctor.set_count(Life.BED, 24 * 60 + int(Life.rule("wake", 390)) - 8 * 60)
	_doctor.set_count(Life.ATE, 1)
	_ward = Ward.new(_doctor)
	root.add_child(_ward)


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


func _look(from: Vector3, at: Vector3) -> void:
	if _close == null:
		_close = Camera3D.new()
		_close.fov = 44.0
		_ward.add_child(_close)
	_close.make_current()
	_close.global_position = from
	_close.look_at(at)


func _hand() -> Variant:
	return _ward.body.weight.hand()


func _process(delta: float) -> bool:
	_clock += delta
	match _phase:
		"start":
			if _clock < 0.5:
				return false
			Autoplay.until(_ward, func() -> bool: return _ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
			_ward._toasts.clear()
			_ward.player.global_position = Ward.DOOR + Vector3(-2.6, 0, 0.1)
			_ward.player.rotation.y = PI / 2
			_ward.settle_camera()
			_ward._walk_to_door()
			_phase = "door"
			_clock = 0.0
		"door":
			_look(Ward.DOOR + Vector3(0.1, 3.3, 2.6), Ward.DOOR + Vector3(0.8, 0.6, -0.1))
			var push := _ward._door_push
			# Most of the way out, before the door has swung far.
			if push != null and push.share() > 0.7 and _ward.ward_door.open_share() < 0.3 and _hand() != null:
				_gap = minf(_gap, (_hand() as Vector3).distance_to(push.target(_ward.player)))
			if _ward.place == "ward" and _ward.ward_door.open_share() > 0.3:
				_shot("11_door_push")
			if _ward.place == "casualty":
				_expect(_gap < 0.25, "a palm on the door's plate (%.2f m off)" % _gap)
				_expect(_ward.ward_door.open_share() >= Ward.DOOR_THROUGH - 0.001, "through once it's open")
				_expect(_clock < 3.0, "and quickly (%.1f s)" % _clock)
				_expect(_ward.casualty_door.swinging(), "casualty's door swings shut behind")
				_phase = "back"
				_clock = 0.0
		"back":
			if _clock > 0.6:
				_ward.leave_casualty()
				_expect(_ward.ward_door.swinging(), "back on the ward, its door swings shut behind")
				_ward.player.global_position = Ward.DESK + Vector3(-0.35, 0, 0.85)
				_ward.player.rotation.y = PI
				_ward.player.moving = 0.0
				_ward.settle_camera()
				_ward._hand_on_counter()
				_expect(_ward._counter_hand != null, "at the nurses' station, a hand goes to the counter")
				_phase = "counter"
				_clock = 0.0
		"counter":
			_look(Ward.DESK + Vector3(1.9, 1.55, 2.3), Ward.DESK + Vector3(-0.4, 1.0, 0.55))
			if _clock > 0.8:
				var hand: Variant = _hand()
				_expect(hand != null and absf((hand as Vector3).y - Ward.COUNTER_TOP) < 0.06,
					"resting on the counter (hand at %s)" % str(hand))
				_shot("12_hand_on_counter")
				# Then off down the aisle, past the beds.
				var bed := _ward.bed("bed3")
				_ward.player.global_position = bed.at(Vector3(1.0, 0, 1.6))
				_ward.player.rotation.y = 0.0
				_ward.settle_camera()
				_ward._send("you", bed.at(Vector3(0.95, 0, -0.4)), Ward.WALK_SPEED)
				_phase = "aisle"
				_clock = 0.0
		"aisle":
			var bed := _ward.bed("bed3")
			_look(bed.at(Vector3(2.6, 1.6, 1.8)), bed.at(Vector3(0.6, 0.8, 0.3)))
			if _clock > 0.35:
				# The feet go on a wet patch: a hand for the bed.
				var grab := _ward.grab_spot(_ward.player.global_position)
				_expect(str(grab.get("what", "")) == "bed", "a bed in reach to grab")
				if not grab.is_empty():
					_grab_at = grab["at"]
					_ward.body.weight.slip(_grab_at - _ward.player.global_position)
					_ward._grab(_grab_at)
				_phase = "grab"
				_clock = 0.0
		"grab":
			var bed := _ward.bed("bed3")
			_look(bed.at(Vector3(2.6, 1.6, 1.8)), bed.at(Vector3(0.6, 0.8, 0.3)))
			var hand: Variant = _hand()
			if hand != null:
				_gap = minf(_gap, (hand as Vector3).distance_to(_grab_at)) if _clock > 0.15 else 9.0
			if _clock > 0.25:
				_shot("13_grab_bed")
			if _clock > 0.5:
				_expect(_gap < 0.15, "the hand gets to the bed (%.2f m off)" % _gap)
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

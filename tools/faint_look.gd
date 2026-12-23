extends SceneTree
## A faint that feels like one (1.27.0), run in a real world: Day 12 on the
## ward after a terrible night and no dinner. Walking down the aisle the
## world goes grey and closes in; the doctor goes down; comes round on the
## floor looking up at the ceiling fan with Grace leaning in; gets up
## slowly. Then on another day a tap in time sits the doctor down instead.
## Then the smaller things: a tired moment, a tough moment, stars after a
## knock on the head, and a faint in casualty with the triage nurse.
## Checks each moment and saves pictures of it.
##
##   xvfb-run -a godot --path . --fixed-fps 60 --resolution 1688x780 -s res://tools/faint_look.gd -- OUT_DIR
##
## Without a display (--headless) it runs the checks and skips the pictures.

const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]
## Pictures to take during the full faint: [stage, seconds into it, name].
const FAINT_SHOTS := [["warn", 1.6, "01_warn_greying"], ["warn", 3.4, "02_warn_tunnel"], ["warn", 5.0, "03_warn_stars"],
	["warn", 5.85, "04_warn_closing"], ["out", 1.2, "05_out_cold"], ["eyes", 0.7, "06_eyes_lids_red"],
	["eyes", 1.8, "07_eyes_first_light"], ["eyes", 3.4, "08_eyes_after_blink"], ["eyes", 4.6, "09_eyes_nurse"],
	["eyes", 7.1, "10_eyes_clear"], ["lying", 0.8, "11_lying_nurse_beside"], ["rising", 1.6, "12_getting_up"],
	["after", 3.0, "13_after_haze"]]

var _ward: Ward
var _doctor: PlayerProfile
var _out := ""
var _phase := "start"
var _clock := 0.0
var _failed := 0
var _fails: Array[String] = []
var _shots := {}
var _stages := []
var _saw_eyes_nurse := false
var _saw_ceiling := false
var _helper_near := false
var _deaf_cutoff := 20000.0
var _close: Camera3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	_doctor = PlayerProfile.new()
	_doctor.name = "Kabir Mehta"
	_doctor.day = 12
	_doctor.opening_seen = true
	_doctor.created = true
	_doctor.total_xp = 900
	_doctor.set_count("hospital_seed", 4242)
	_sleep(2.0, false)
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
	if _shots.has(name):
		return
	_shots[name] = true
	if _out.is_empty() or DisplayServer.get_name() == "headless":
		return
	var path := "%s/%s.png" % [_out, name]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("  saved %s" % path)


## A camera beside the doctor, for the moments the ward's own is too far.
func _close_up(on: bool) -> void:
	if not on:
		_ward.camera.make_current()
		return
	if _close == null:
		_close = Camera3D.new()
		_close.fov = 40.0
		_ward.add_child(_close)
	var at := _ward.player.global_position
	# Aimed above the doctor, so the doctor sits in the lower half, clear of
	# the toast at the top.
	_close.global_position = at + Vector3(1.6, 1.2, 2.6)
	_close.look_at(at + Vector3(0, 1.0, 0))
	_close.make_current()


func _process(delta: float) -> bool:
	_clock += delta
	match _phase:
		"start":
			if _clock < 0.5:
				return false
			Autoplay.until(_ward, func() -> bool: return _ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
			_ward._toasts.clear()
			_ward.hud.hide_toast()
			_expect(_ward.present("grace"), "Grace is on the ward to find the doctor")
			_ward.player.global_position = Vector3(-6.4, 0, 0.3)
			_ward.settle_camera()
			_ward._send("you", Vector3(-0.8, 0, 0.3), Ward.WALK_SPEED)
			_phase = "walk"
			_clock = 0.0
		"walk":
			if _clock > 0.4:
				_expect(_ward.start_faint(), "the faint starts while walking")
				_expect(not _ward.start_faint(), "only one faint at a time")
				_phase = "faint"
				_clock = 0.0
		"faint":
			_watch_faint()
		"sit_day":
			if _clock < 0.3:
				return false
			_new_day(11)
			_ward._send("you", Vector3(-1.2, 0, 0.3), Ward.WALK_SPEED)
			_expect(_ward.start_faint(), "a faint starts on another day")
			_phase = "sit"
			_clock = 0.0
		"sit":
			_watch_sit()
		"senses":
			_watch_senses()
		"casualty":
			_watch_casualty()
		"end":
			if _clock > 0.3:
				_finish()
				return true
	return false


func _new_day(day: int) -> void:
	_doctor.day = day
	_doctor.set_count("fall_day", -1)
	_sleep(2.0, false)
	_ward.queue_free()
	_ward = Ward.new(_doctor)
	root.add_child(_ward)
	Autoplay.until(_ward, func() -> bool: return _ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
	_ward._toasts.clear()
	_ward.hud.hide_toast()
	_ward.player.global_position = Vector3(-6.0, 0, 0.3)
	_ward.settle_camera()


func _watch_faint() -> void:
	var faint := _ward.faint
	if faint == null:
		_expect(_stages.has("after"), "the faint ran through to the haze lifting")
		_expect(_saw_ceiling, "the ceiling was there to look up at")
		_expect(_saw_eyes_nurse, "the nurse's face was in view as the doctor came round")
		_expect(_helper_near, "the nurse knelt right beside the doctor")
		_expect(_deaf_cutoff < 2000.0, "the world went dull and far away")
		_expect(SensesView.cutoff(&"Voices") > 19000.0, "hearing came back")
		_expect(_ward.player.visible, "the doctor is seen again")
		_expect(_ward.mode == "walk", "back to walking")
		_expect(_ward._helper.is_empty() and _ward.rig_for("grace").poser == null, "Grace went back to what she was doing")
		_phase = "sit_day"
		_clock = 0.0
		return
	if not _stages.has(faint.stage):
		_stages.append(faint.stage)
		print("  stage %s" % faint.stage)
	for entry: Array in FAINT_SHOTS:
		if faint.stage == entry[0] and faint.clock >= float(entry[1]):
			_shot(entry[2])
	if faint.stage == "out" and faint.clock > 1.0:
		_deaf_cutoff = minf(_deaf_cutoff, SensesView.cutoff(&"Voices"))
		if not _shots.has("_out_checked"):
			_shots["_out_checked"] = true
			_expect(_ward.fall != null and _ward.fall.hold, "out cold: the doctor stays down")
	if faint.stage == "eyes":
		var ceiling := _ward._ceilings.get("ward") as Ceiling
		_saw_ceiling = _saw_ceiling or (ceiling != null and ceiling.visible)
		var helper := _ward._helper.get("rig") as AvatarRig
		if helper != null:
			var face := helper.joint("Head").global_position
			var size := root.get_viewport().get_visible_rect().size
			var seen := _ward.camera.unproject_position(face)
			if not _ward.camera.is_position_behind(face) and Rect2(Vector2.ZERO, size).has_point(seen):
				_saw_eyes_nurse = true
			var head := _ward.fall.doll.head_point() if _ward.fall != null and _ward.fall.doll != null else face
			_helper_near = _helper_near or Vector2(helper.global_position.x - head.x, helper.global_position.z - head.z).length() < 1.0
		if faint.clock > 1.0 and not _shots.has("_eyes_hud"):
			_shots["_eyes_hud"] = true
			_expect(not _ward.player.visible, "through the doctor's own eyes (the body hidden)")
	if faint.stage == "lying":
		if not _shots.has("_lying"):
			_shots["_lying"] = true
			_expect(not (_ward._ceilings["ward"] as Ceiling).visible, "the ceiling goes, back in the room")


func _watch_sit() -> void:
	var faint := _ward.faint
	if faint == null:
		_expect(_ward.mode == "walk" and _ward.fall == null, "after sitting it out, walking again")
		_expect(_doctor.count("faints_sat") == 1, "sitting it out is counted")
		_phase = "senses"
		_clock = 0.0
		return
	if faint.stage == "warn" and faint.clock >= 2.4 and not _shots.has("_tapped"):
		_shots["_tapped"] = true
		_shot("14_warn_before_sitting")
		var size := root.get_viewport().get_visible_rect().size
		_ward.tap(size * 0.5)
		_expect(faint.stage == "sit" and faint.saved, "a tap in time sits the doctor down")
		_expect(_ward.fall != null and _ward.fall.kind == "sit", "the doctor goes down to the floor on purpose")
	if faint.stage == "sit":
		_close_up(true)
		if faint.clock >= 1.6:
			_shot("15_sat_down_head_down")
			if not _shots.has("_sat"):
				_shots["_sat"] = true
				_expect(_ward.fall.stage == "sat", "sitting on the floor, head down")
				var hips := _ward.player.joint("Hips").global_position.y - _ward.player.global_position.y
				_expect(hips < 0.3, "hips down on the floor (%.2f m)" % hips)
		if faint.clock >= 4.0:
			_close_up(false)
		if faint.clock >= 4.3:
			_shot("16_sat_world_clearing")
	if faint.stage == "sit_rising":
		_close_up(false)


func _watch_senses() -> void:
	# A tired moment, a tough moment, and stars after a knock on the head.
	if _clock < 0.1:
		return
	if not _shots.has("_lapse_start"):
		_shots["_lapse_start"] = true
		_ward.senses.tired = 0.85
		_ward.senses.start_lapse()
		return
	if _clock > 1.9 and not _shots.has("17_tired_lapse"):
		_expect(_ward.senses.lapse() > 0.9, "a tired moment: the eyes won't focus")
		_shot("17_tired_lapse")
		_ward.senses.tired = 0.0
		_ward.senses.shock(0.85)
		return
	if _clock > 3.0 and not _shots.has("18_tough_moment"):
		_expect(SensesView.cutoff(&"Voices") < 9000.0, "a tough moment: sound goes dull")
		_shot("18_tough_moment")
		_ward.senses.stress = 0.0
		_ward._stars = Ward.STARS_TIME
		return
	if _clock > 3.25 and not _shots.has("19_stars"):
		_shot("19_stars")
		return
	if _clock > 5.0:
		_phase = "casualty"
		_clock = 0.0


func _watch_casualty() -> void:
	if not _shots.has("_cas_start"):
		_shots["_cas_start"] = true
		_doctor.set_count("fall_day", -1)
		_ward.enter_casualty()
		# Well behind the benches, so they don't hide the doctor on the floor.
		_ward.player.global_position = Vector3(-2.0, Ward.CASUALTY_AT.y, -0.3)
		_ward.settle_camera()
		_ward._send("you", Vector3(2.0, Ward.CASUALTY_AT.y, -0.3), Ward.WALK_SPEED)
		return
	if _ward.faint == null and not _shots.has("_cas_faint"):
		if _clock > 0.6:
			_shots["_cas_faint"] = true
			_expect(_ward.start_faint(), "a faint in casualty starts")
		return
	var faint := _ward.faint
	if faint == null:
		_expect(_ward._helper.is_empty(), "the triage nurse went back to her desk")
		_phase = "end"
		_clock = 0.0
		return
	if faint.stage == "eyes" and faint.clock >= 4.6:
		_shot("20_casualty_eyes")
		var ceiling := _ward._ceilings.get("casualty") as Ceiling
		if not _shots.has("_cc"):
			_shots["_cc"] = true
			_expect(ceiling != null and ceiling.visible, "casualty has its own ceiling")
			_expect(_ward._helper.get("id", "") == "triage", "the triage nurse is the one beside the doctor")
	if faint.stage == "lying" and faint.clock >= 0.8:
		_shot("21_casualty_lying")


func _finish() -> void:
	print("faint look: %d failed" % _failed)
	for what in _fails:
		print("  - %s" % what)
	quit(1 if _failed > 0 else 0)

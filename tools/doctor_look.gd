extends SceneTree
## The doctor's own body (physics for your doctor), run in a real world:
## Day 12 on the ward. The doctor squeezes past Priya (shoulders touch: she
## steps back, turns and looks), cuts the corner round the drip stand parked
## by the nurses' station (it rocks and stands), and runs straight into it
## when it's been left in the way (over it goes). Checks each moment and
## saves pictures of it.
##
##   xvfb-run -a godot --path . --resolution 1688x780 -s res://tools/doctor_look.gd -- OUT_DIR
##
## Then the body's weight (step 2), with a camera close beside the doctor:
## a walk (tips forward into it, feet that stay put, the coat's tails
## flowing back, a rock back on the stop), and a night of three hours'
## sleep: walking past the chai on the counter, the doctor stumbles, a hand
## goes out and the chai goes over.
##
## Without a display (--headless) it runs the checks and skips the pictures.

const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]
## Where the drip stand is left in the way, for the run.
const IN_THE_WAY := Vector3(4.6, 0, 0.3)

var _ward: Ward
var _doctor: PlayerProfile
var _out := ""
var _phase := "start"
var _clock := 0.0
var _failed := 0
var _fails: Array[String] = []
var _shots := {}
var _most_lean := 0.0
var _bumped := false
var _closest := 99.0
var _gap := 99.0
var _close: Camera3D
var _close_side := Vector3(0, 0, 1)
var _forward := 0.0
var _back := 0.0
var _tails := 0.0
var _drift := 0.0
var _planted := [Vector3.INF, Vector3.INF]
var _stopped := false
var _chai: LooseProp
var _lane: Array[Vector3] = []
var _passes := 0
var _hand_gap := 99.0
var _touched := false
var _hit: LooseProp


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
	_doctor.total_xp = 800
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


func _go(to: Vector3, speed: float = Ward.WALK_SPEED) -> void:
	_ward._send("you", to, speed)


func _arrived() -> bool:
	return not _ward._routes.has("you")


func _stand() -> LooseProp:
	return _ward.floor_props[0]


func _process(delta: float) -> bool:
	_clock += delta
	_aim_close()
	match _phase:
		"start":
			if _clock < 0.5:
				return false
			Autoplay.until(_ward, func() -> bool: return _ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
			_ward.player.global_position = Vector3(-5.6, 0, 0.1)
			_ward.settle_camera()
			_go(Vector3(2.0, 0, 0.1))
			_phase = "steps_out"
			_clock = 0.0
		"steps_out":
			if _clock > 0.5:
				# Priya steps out into the aisle with a chart, just ahead: the
				# doctor squeezes past.
				var priya := _ward.rig_for("priya")
				_ward._routes.erase("priya")
				priya.visible = true
				priya.sitting = false
				priya.lying = false
				priya.global_position = _ward.player.global_position + Vector3(1.3, 0, 0.42)
				priya.rotation.y = PI
				_phase = "bump"
				_clock = 0.0
		"bump":
			var priya := _ward.rig_for("priya")
			_closest = minf(_closest, Vector2(priya.position.x - _ward.player.position.x, priya.position.z - _ward.player.position.z).length())
			if _ward.body._reacting.has(priya):
				if not _bumped:
					_bumped = true
					_clock = 0.0
				if _clock > 0.25:
					_shot("01_shoulders_touch")
			if _arrived() and _clock > 1.6:
				_expect(_bumped, "the doctor's shoulder brushes Priya's on the way past (closest %.2f m)" % _closest)
				_expect(_doctor.count("bump_line_day", -1) == _doctor.day, "and she has something to say about it")
				# Round the drip stand by the nurses' station, cutting the corner.
				_ward.player.global_position = Vector3(4.6, 0, 1.75)
				_go(Vector3(2.55, 0, 0.45))
				_phase = "brush"
				_clock = 0.0
		"brush":
			_most_lean = maxf(_most_lean, _stand().lean())
			_gap = minf(_gap, _stand().reach_gap(Vector2(_ward.player.position.x, _ward.player.position.z)))
			if _stand().lean() > 0.05:
				_shot("02_drip_stand_rocks")
			if _arrived() and _clock > 5.0:
				_expect(_most_lean > 0.02, "brushing past rocks the drip stand (%.1f degrees, closest %.2f m)" % [
					rad_to_deg(_most_lean), _gap])
				_expect(not _stand().knocked, "and it stands")
				_expect(_stand().freeze and not _stand().rocking, "then it's still again")
				# Somebody left it in the aisle. The doctor runs through.
				_stand().freeze = true
				_stand().global_position = IN_THE_WAY + Vector3(0, _stand().size.y / 2.0 + 0.002, 0)
				_stand().global_rotation = Vector3.ZERO
				_stand().set_home()
				_ward.player.global_position = Vector3(8.0, 0, 0.3)
				_go(Vector3(1.5, 0, 0.3), Ward.RUN_SPEED)
				_most_lean = 0.0
				_phase = "run"
				_clock = 0.0
		"run":
			_most_lean = maxf(_most_lean, _stand().lean())
			if _stand().lean() > 0.5:
				_shot("03_drip_stand_goes_over")
			if _arrived() and _clock > 4.0:
				_expect(_stand().knocked, "running into it knocks it over (leaned %.0f degrees, now %.0f)" % [
					rad_to_deg(_most_lean), rad_to_deg(_stand().lean())])
				_expect(_ward.body.ghosted == 0, "the body never had to be let through anything")
				_stand().put_back()
				_ward.player.global_position = Vector3(-5.6, 0, 0.1)
				_close_up(Vector3(0.6, 0.0, -1))
				_go(Vector3(-1.2, 0, 0.1))
				_phase = "weight_walk"
				_clock = 0.0
		"weight_walk":
			var weight := _ward.body.weight
			_forward = maxf(_forward, weight.balance.lean.x)
			_tails = maxf(_tails, _ward.player.joint("CoatTail").rotation.x)
			_track_feet(weight)
			if _clock > 1.0:
				_shot("04_weight_mid_stride")
			if _arrived():
				if not _stopped:
					_stopped = true
					_clock = 0.0
				_back = minf(_back, weight.balance.lean.x)
				if _clock > 1.6:
					_expect(_forward > 0.03, "the body tips forward into the walk (%.1f degrees)" % rad_to_deg(_forward))
					_expect(_back < -0.015, "and rocks back on the stop (%.1f degrees)" % rad_to_deg(_back))
					_expect(_drift < 0.002, "a foot on the floor never slides (%.1f mm)" % (_drift * 1000.0))
					_expect(weight.feet.steps >= 6, "real steps all the way (%d)" % weight.feet.steps)
					_expect(_tails > 0.05, "the coat's tails flow back (%.0f degrees)" % rad_to_deg(_tails))
					_expect(weight.balance.lean.length() < 0.01, "and the doctor stands up straight")
					_start_tired()
		"tired_pass":
			var weight := _ward.body.weight
			if weight.reaching():
				if not _touched:
					_touched = true
					_clock = 0.0
				if _hit == null:
					_hit = _nearest_spill(weight._reach["to"] as Vector3)
				if weight.hand() != null and _clock < DoctorWeight.REACH_TIME + 0.05:
					_hand_gap = minf(_hand_gap, (weight.hand() as Vector3).distance_to(weight._reach["to"] as Vector3))
				if _clock > DoctorWeight.REACH_TIME - 0.02:
					_shot("05_tired_hand_spills")
			if _touched and _clock > 2.5:
				_expect(_hit != null and _hit.knocked, "on three hours' sleep, a hand goes out and knocks the %s flying" % [
					_hit.kind if _hit != null else "nothing"])
				_expect(_hand_gap < 0.3, "the hand that hit it was right there (%.2f m)" % _hand_gap)
				_expect(_doctor.count("spills") == 1, "one spill")
				return _finish()
			if not _touched and _arrived() and _clock > 0.2:
				_passes += 1
				if _passes > 8:
					_expect(false, "a doctor on three hours' sleep stumbles in eight passes")
					return _finish()
				_go(_lane[_passes % 2])
				_clock = 0.0
	if _clock > 30.0:
		_expect(false, "the %s step finished in time" % _phase)
		return _finish()
	return false


## A camera close beside the doctor, from side (a direction on the floor).
func _close_up(side: Vector3) -> void:
	_close_side = side.normalized()
	if _close == null:
		_close = Camera3D.new()
		_close.fov = 42.0
		_ward.add_child(_close)
	_close.make_current()
	_aim_close()


func _aim_close() -> void:
	if _close == null:
		return
	var at := _ward.player.global_position
	_close.global_position = at + _close_side * 3.2 + Vector3(0, 1.35, 0)
	_close.look_at(at + Vector3(0, 0.85, 0))


func _track_feet(weight: DoctorWeight) -> void:
	for index in 2:
		var foot: FootPlant.Foot = weight.feet.feet[index]
		if foot.swinging:
			_planted[index] = Vector3.INF
			continue
		if _planted[index] != Vector3.INF:
			_drift = maxf(_drift, foot.at.distance_to(_planted[index]))
		_planted[index] = foot.at


## Three hours' sleep, and walks up and down beside the counter with the chai.
func _start_tired() -> void:
	_doctor.set_count(Life.BED_DAY, _doctor.day)
	_doctor.set_count(Life.BED, 24 * 60 + int(Life.rule("wake", 390)) - 3 * 60)
	_doctor.set_count(Life.ATE, 1)
	_ward.spills.new_day(_doctor.day, ShiftDay.hospital_seed(_doctor))
	for entry in _ward.spills.props:
		if (entry["prop"] as LooseProp).kind == "chai" and str(entry["place"]) == "ward":
			_chai = entry["prop"]
	var cup := Vector2(_chai.global_position.x, _chai.global_position.z)
	var off := Vector2(0, 0.6)
	if not _ward.walk_area.is_walkable(cup + off):
		off = -off
	var along := Vector2(1.8, 0)
	_lane = [Vector3(cup.x - along.x + off.x, 0, cup.y + off.y), Vector3(cup.x + along.x + off.x, 0, cup.y + off.y)]
	_ward.player.global_position = _lane[0]
	_close_up(Vector3(off.x - 0.9, 0, off.y * 1.6))
	_go(_lane[1])
	_phase = "tired_pass"
	_clock = 0.0


func _nearest_spill(point: Vector3) -> LooseProp:
	var best: LooseProp = null
	for entry in _ward.spills.props:
		var prop := entry["prop"] as LooseProp
		if best == null or prop.global_position.distance_to(point) < best.global_position.distance_to(point):
			best = prop
	return best


func _finish() -> bool:
	print("\n%s: %d failed" % ["PASS" if _failed == 0 else "FAIL", _failed])
	for fail in _fails:
		print("  FAIL %s" % fail)
	quit(0 if _failed == 0 else 1)
	return true

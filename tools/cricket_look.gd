extends SceneTree
## Car-park cricket, played in a real evening with physics stepping: the
## canteen's list offers it, the rules card, then an over where the robot
## plays a set of shots (a drive, a loft to the leg side, one at the MS's
## car, a leave, and so on), and back to the canteen. Saves a picture of
## each moment and checks the evening carries on after.
##
##   xvfb-run -a godot --path . --resolution 1688x780 -s res://tools/cricket_look.gd -- OUT_DIR [BOWLER]
##
## Without a display (--headless) it runs the checks and skips the pictures.

## The shots, ball by ball: [angle, power], or [] to leave it alone.
const SHOTS := [[0.0, 0.5], [-0.75, 0.86], [-0.55, 0.62], [0.5, 0.6], [-0.3, 0.6], [0.0, 0.9], [0.2, 0.6], [], [0.0, 0.5]]

var _evening: Evening
var _out := ""
var _phase := "start"
var _clock := 0.0
var _failed := 0
var _shots := {}
var _seen := 0
var _swung := -1
var _bowler := ""
var _minutes := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	var day := 6
	while not CricketNights.on(doctor, day) or (args.size() > 1 and CricketNights.bowler(doctor, day) != args[1]):
		day += 1
		if day > 200:
			break
	doctor.day = day + 1
	_evening = Evening.new(doctor, day, 18 * 60 + 40)
	root.add_child(_evening)
	print("cricket on the evening after day %d, %s bowling" % [day, CricketNights.bowler(doctor, day)])


func _expect(ok: bool, what: String) -> void:
	print("%s %s" % ["  ok  " if ok else "  FAIL", what])
	if not ok:
		_failed += 1


func _shot(name: String) -> void:
	if _out.is_empty() or _shots.has(name) or DisplayServer.get_name() == "headless":
		return
	_shots[name] = true
	var path := "%s/%s.png" % [_out, name]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("  saved %s" % path)


func _game() -> CricketGame:
	return _evening.game as CricketGame


func _process(delta: float) -> bool:
	_clock += delta
	match _phase:
		"start":
			if _evening.phase == "card":
				_evening.overlay.skip_end_card()
			if _evening.phase == "menu" and _clock > 1.0:
				_expect("cricket" in Array(_evening.panel.row_ids()), "cricket is on the canteen's list")
				_shot("01_menu")
				_minutes = _evening.minutes
				_evening.choose("cricket")
				_expect(_evening.where == "car_park", "out in the car park")
				_phase = "rules"
				_clock = 0.0
		"rules":
			if _clock > 1.2:
				_shot("02_rules")
				_evening.overlay.skip_end_card()
				_phase = "playing"
				_clock = 0.0
		"playing":
			var game := _game()
			if game == null:
				if _bowler != "" and _evening.phase == "card":
					_phase = "result"
					_clock = 0.0
				return false
			var innings := game.innings
			_bowler = innings.bowler
			var index := innings.history.size()
			if innings.state == "runup" and innings.run_up() > 0.55:
				_shot("03_runup")
			if innings.state == "coming" and innings.since_release() > innings.ideal * 0.55:
				_shot("04_coming")
			if innings.can_swing() and _swung != index and index < SHOTS.size():
				var plan: Array = SHOTS[index]
				if not plan.is_empty() and innings.since_release() >= innings.ideal - CricketMatch.SWING:
					innings.swing(float(plan[0]), float(plan[1]))
					_swung = index
			if innings.state == "hit" and innings.contact.has("timing"):
				if innings._in_play > 0.05:
					_shot("05_contact")
				if innings._in_play > 0.6:
					_shot("06_flight")
			if innings.history.size() > _seen:
				_seen = innings.history.size()
				var what: Dictionary = innings.history[_seen - 1]
				print("  ball %d: %s (%d)" % [_seen, what["kind"], int(what["runs"])])
				_phase = "after_ball"
				_clock = 0.0
			if innings.is_over() and game.is_over():
				_shot("19_end_of_over")
		"after_ball":
			if _clock > 0.35:
				var game := _game()
				if game != null:
					var what: Dictionary = game.innings.history[_seen - 1]
					_shot("%02d_ball%d_%s" % [6 + _seen, _seen, str(what["kind"])])
				_phase = "playing"
		"result":
			if _clock > 1.2:
				_shot("20_result")
				_evening.overlay.skip_end_card()
				_phase = "back"
				_clock = 0.0
		"back":
			if _evening.phase == "menu" and _clock > 0.8:
				_shot("21_back")
				_expect(_evening.where == "canteen", "back in the canteen")
				_expect(_evening.minutes == _minutes + 45, "forty-five minutes went (%d)" % (_evening.minutes - _minutes))
				_expect(not _evening.available("cricket"), "once a night")
				_expect(_evening.profile.count(CricketNights.PLAYED) == 1, "the game is counted")
				var you: AvatarRig = _evening.current_set.actors.get("you")
				_expect(you != null and you.held().is_empty(), "the bat's put down")
				print("PASS" if _failed == 0 else "FAIL: %d failed" % _failed)
				quit(1 if _failed > 0 else 0)
	if _clock > 240.0:
		_expect(false, "stuck in %s" % _phase)
		quit(1)
	return false

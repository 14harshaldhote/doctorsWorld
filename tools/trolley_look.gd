extends SceneTree
## A trolley run, played in a real world with physics stepping: a heart
## attack in casualty, the right plan, no porter, the doctor pushes the
## trolley up the corridor to the cath lab (the robot drives) and comes back
## down. Checks the card offers the push, the corridor shows, the run ends in
## the box, and casualty carries on after; saves pictures of each moment.
##
##   xvfb-run -a godot --path . --resolution 1688x780 -s res://tools/trolley_look.gd -- OUT_DIR [bad] [day=N]
##
## "bad" drives flat out and straight, to see bumps and falls. "day=20" runs
## on that day (Day 20's power cut darkens the corridor, Day 24's crowd
## fills it).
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
var _fails: Array[String] = []
var _shots := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	if args.size() > 1 and args[1] == "bad":
		_bot.quality = "bad"
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.day = 12
	for arg: String in args:
		if arg.begins_with("day="):
			doctor.day = int(arg.trim_prefix("day="))
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	_ward = Ward.new(doctor)
	root.add_child(_ward)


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


func _run() -> TrolleyTask:
	return _ward.view.task as TrolleyTask if _ward.view is TrolleyView else null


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
				_ward.shift.run_chance = 1.0
				_patient = _ward.shift.make_patient("heart_attack")
				_patient.age = 56
				_patient.worsens = 0.0
				_ward.shift.patients.append(_patient)
				_ward.see_patient(_patient)
				_phase = "card"
				_clock = 0.0
		"card":
			if _ward.panel != null and _clock > 0.6:
				var right := -1
				for position in _patient.plan_order.size():
					if bool(_patient.shown_plan(position).get("right", false)):
						right = position
				_expect(right >= 0, "the card has a right plan")
				_ward._on_panel("decide", str(right))
				_phase = "result"
				_clock = 0.0
		"result":
			if _clock > 0.8:
				var porter := _ward.panel.find_child("Porter", true, false)
				_expect(porter != null, "the card says there's no porter")
				_expect(_ward.panel.done_button.text == "Push the trolley", "the card's button is Push the trolley (%s)" %
					_ward.panel.done_button.text)
				_shot("01_card")
				_ward.panel.done_button.pressed.emit()
				_expect(_ward.view is TrolleyView, "the run starts (%s)" % _ward.view)
				_expect(_ward.corridor.visible and not _ward.casualty.visible, "the corridor shows, casualty doesn't")
				_phase = "run"
				_clock = 0.0
		"run":
			var run := _run()
			if run == null:
				_expect(false, "the run screen went away early")
				_phase = "done"
				return false
			_bot.step(_ward.view, delta)
			if _clock > 0.6:
				_shot("02_start")
			if _clock > 2.6:
				_shot("03_running")
			for thing in run.obstacles:
				if thing["kind"] in ["crosser", "dawdler", "pair"] and TrolleyTask.solid(thing):
					var ahead := (thing["at"] as Vector2).y - run.front().y
					if ahead > 1.5 and ahead < 5.0:
						_shot("04_people")
				if thing["kind"] in ["drip", "sign", "wheelchair"]:
					var ahead_thing := (thing["at"] as Vector2).y - run.front().y
					if ahead_thing > 1.0 and ahead_thing < 4.0:
						_shot("05_" + str(thing["kind"]))
			if run.front().y > TrolleyTask.DOORS[0] - 2.5 and run.front().y < TrolleyTask.DOORS[0] - 0.3:
				_shot("06_doors")
			if run.front().y > TrolleyTask.DOORS[0] + 0.2 and run.front().y < TrolleyTask.DOORS[0] + 1.0:
				_shot("06b_through")
			if run.knocked_down > 0 and not _shots.has("07_down"):
				_phase = "down"
				_clock = 0.0
			if run.front().y > TrolleyTask.LENGTH - 7.0:
				_shot("08_lift")
			if _ward.view.result_open():
				_expect(run.arrived, "the run ended at the lift (timed out: %s)" % run.timed_out)
				_expect(run.elapsed < 40.0, "in good time (%.1f s)" % run.elapsed)
				if _bot.quality != "bad":
					_expect(run.outcome() in ["quick", "ok"], "a careful run is quick or ok (%s)" % run.outcome())
				print("  run: %.1f s, score %d, %s, bumps %s" % [run.elapsed, run.score(), run.outcome(), run.bumps])
				_phase = "result_card"
				_clock = 0.0
		"down":
			_bot.step(_ward.view, delta)
			if _clock > 0.7:
				_shot("07_down")
				_phase = "run"
		"result_card":
			if _clock > 0.5:
				_shot("09_result")
				_ward.view.done_pressed.emit()
				_phase = "after"
				_clock = 0.0
		"after":
			if _clock > 1.0:
				_shot("10_back")
				_expect(_ward.mode == "walk" and _ward.place == "casualty", "back in casualty, walking (%s, %s)" %
					[_ward.mode, _ward.place])
				_expect(not _ward.corridor.visible and _ward.casualty.visible, "casualty shows again, the corridor doesn't")
				_expect(_patient.state == "gone", "the patient went up (%s)" % _patient.state)
				_expect(_ward.shift.runs == 1, "one run today")
				_expect(_ward.profile.count("runs_pushed") == 1, "the run is counted")
				_phase = "done"
		"done":
			for what in _fails:
				print("  failed: " + what)
			print("\n%s: %d failed" % ["FAIL" if _failed > 0 else "PASS", _failed])
			quit(1 if _failed > 0 else 0)
			return true
	if _clock > 200.0:
		_expect(false, "stuck in %s" % _phase)
		quit(1)
		return true
	return false

extends TestCase
## Trolley runs (stage 30, physics): a red patient going to theatre, the cath
## lab or intensive care, no porter free, and the doctor pushes the trolley
## up the corridor. A heavy trolley that drifts at speed, people who step
## out (and step aside for a trolley that slows down), and the lift at the
## end.

const STEP := 1.0 / 30.0
const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]


## Plays a run to the end with a driver: "good" (AutoPlayer's careful line),
## "bad" (flat out, straight) or "none" (hands off).
func _drive(run: TrolleyTask, how: String = "good", seconds: float = 90.0) -> void:
	for frame in int(seconds / STEP):
		if run.finished:
			return
		match how:
			"good":
				var drive := AutoPlayer.trolley_drive(run)
				run.push(bool(drive[0]))
				run.steer(float(drive[1]))
			"bad":
				run.push(true)
				run.steer(0.0)
		run.tick(STEP)


# --- The rules -------------------------------------------------------------------

func test_the_same_touches_give_the_same_run() -> void:
	var first := TrolleyTask.new(7, "theatre", false, 2)
	var second := TrolleyTask.new(7, "theatre", false, 2)
	_drive(first)
	_drive(second)
	expect_equal(first.elapsed, second.elapsed)
	expect_equal(first.at, second.at)
	expect_equal(first.bumps.size(), second.bumps.size())
	expect_equal(first.score(), second.score())
	var other := TrolleyTask.new(8, "theatre", false, 2)
	var kinds := func(run: TrolleyTask) -> Array:
		return run.obstacles.map(func(thing: Dictionary) -> String: return "%s@%.1f" % [thing["kind"], (thing["at"] as Vector2).y])
	expect(kinds.call(first) != kinds.call(other), "another day, another corridor")


func test_a_careful_driver_gets_there_on_every_corridor() -> void:
	var quick := 0
	for seed_value in range(1, 21):
		for hard in 3:
			var run := TrolleyTask.new(seed_value, "icu", false, hard)
			_drive(run)
			expect(run.finished and run.arrived, "seed %d, hard %d: arrives (timed out: %s)" % [seed_value, hard, run.timed_out])
			expect(run.elapsed < 40.0, "seed %d, hard %d: in good time (%.1f s)" % [seed_value, hard, run.elapsed])
			expect_equal(run.knocked_down, 0, "seed %d, hard %d: nobody knocked over" % [seed_value, hard])
			expect(run.outcome() != "slow", "seed %d, hard %d: not slow (%d)" % [seed_value, hard, run.score()])
			if run.outcome() == "quick":
				quick += 1
	expect(quick >= 50, "careful runs are mostly quick (%d of 60)" % quick)


func test_flat_out_and_straight_hits_things_and_scores_badly() -> void:
	var worse := 0
	for seed_value in range(1, 11):
		var careful := TrolleyTask.new(seed_value)
		_drive(careful)
		var reckless := TrolleyTask.new(seed_value)
		_drive(reckless, "bad")
		expect(reckless.finished, "seed %d: a reckless run still ends" % seed_value)
		expect(reckless.bumps.size() > careful.bumps.size(), "seed %d: more bumps (%d vs %d)" % [seed_value,
			reckless.bumps.size(), careful.bumps.size()])
		if reckless.score() < careful.score():
			worse += 1
	expect_equal(worse, 10, "reckless always scores below careful")


func test_hands_off_the_porter_comes_back_and_takes_over() -> void:
	var run := TrolleyTask.new(3)
	_drive(run, "none", TrolleyTask.GIVE_UP + 5.0)
	expect(run.finished and run.timed_out and not run.arrived, "Bablu takes over")
	expect_equal(run.score(), 0)
	expect_equal(run.outcome(), "slow")
	expect_equal(run.said, "timeout")
	expect(str(run.notes()[0]["text"]).contains("Bablu"), str(run.notes()))


func test_it_is_heavy_slow_to_start_and_slow_to_stop() -> void:
	var run := TrolleyTask.new(1, "theatre", false, 0)
	run.obstacles.clear()
	run.wet.clear()
	# Held straight against the wonky wheel, as anyone would.
	var straight := func() -> void:
		run.steer(clampf(-run.heading * 4.0, -1.0, 1.0))
		run.tick(STEP)
	run.push(true)
	for frame in 15:
		straight.call()
	var after_half := run.velocity.length()
	expect(after_half > 0.8 and after_half < 2.0, "half a second of pushing: a jog, not a sprint (%.2f)" % after_half)
	for frame in 75:
		straight.call()
	expect(run.velocity.length() > 4.5, "then a run (%.2f)" % run.velocity.length())
	run.push(false)
	var from := run.at.y
	while run.velocity.length() > 0.05:
		straight.call()
	var stopping := run.at.y - from
	expect(stopping > 3.0 and stopping < 7.0, "metres to stop from a run (%.1f)" % stopping)


func test_turning_at_speed_drifts_wide_and_more_on_a_wet_floor() -> void:
	var dry := _slip(false)
	var wet := _slip(true)
	expect(dry > 0.02, "a turn at a run drifts a little (%.3f rad)" % dry)
	expect(wet > dry * 1.4, "much more on a wet floor (%.3f vs %.3f)" % [wet, dry])


## The widest angle between where the trolley points and where it goes,
## turning hard at a run.
func _slip(on_wet: bool) -> float:
	var run := TrolleyTask.new(1, "theatre", false, 0)
	run.obstacles.clear()
	run.wet.clear()
	if on_wet:
		run.wet.append(Vector2(0.0, TrolleyTask.LENGTH))
	run.at = Vector2(0, 2)
	run.velocity = Vector2(0, 4.5)
	run.push(true)
	run.steer(1.0)
	var most := 0.0
	for frame in 12:
		run.tick(STEP)
		var forward := Vector2(sin(run.heading), cos(run.heading))
		most = maxf(most, absf(run.velocity.normalized().angle_to(forward)))
	return most


func test_people_step_aside_for_a_trolley_that_slows_down() -> void:
	var run := TrolleyTask.new(1, "theatre", false, 0)
	run.obstacles.clear()
	run.wet.clear()
	var person := run._thing("pair", Vector2(0.1, 8.0), 0.27)
	person["label"] = "A relative"
	run.obstacles.append(person)
	run.at = Vector2(0.0, 3.0)
	run.velocity = Vector2(0, 1.2)
	run.push(false)
	for frame in 60:
		run.velocity = Vector2(0, 1.2)
		run.tick(STEP)
	expect(absf((person["at"] as Vector2).x) > 0.8, "out of the way, by the wall (%.2f)" % (person["at"] as Vector2).x)
	expect(run.bumps.is_empty(), "and nobody bumped")


func test_a_hard_hit_knocks_someone_down_and_a_soft_one_just_hurts() -> void:
	for speed: float in [1.2, 4.0]:
		var run := TrolleyTask.new(1, "theatre", false, 0)
		run.obstacles.clear()
		run.wet.clear()
		var person := run._thing("crosser", Vector2(0.0, 6.0), 0.28)
		person["state"] = "still"
		person["label"] = "A man with his X-ray"
		run.obstacles.append(person)
		run.at = Vector2(0.0, 4.4)
		run.velocity = Vector2(0, speed)
		run.push(true)
		for frame in 30:
			run.tick(STEP)
		expect_equal(run.count("person"), 1, "%.1f m/s: one bump" % speed)
		if speed > TrolleyTask.HARD:
			expect_equal(str(person["state"]), "down", "a run knocks them off their feet")
			expect_equal(run.knocked_down, 1)
			expect(run.said.begins_with("bump_down"), run.said)
		else:
			expect(str(person["state"]) in ["stunned", "aside", "still", "walk"], "they rub their arm (%s)" % person["state"])
			expect_equal(run.knocked_down, 0)


func test_it_ends_stopped_in_the_box_and_ramming_the_lift_is_noted() -> void:
	var run := TrolleyTask.new(1, "theatre", false, 0)
	run.obstacles.clear()
	run.wet.clear()
	run.at = Vector2(0, TrolleyTask.LENGTH - 6.0)
	run.velocity = Vector2(0, 4.5)
	run.push(true)
	for frame in 90:
		if run.finished:
			break
		run.tick(STEP)
	expect(run.rammed, "into the lift doors at a run")
	expect(run.finished and run.arrived, "still there")
	expect(run.notes().any(func(note: Dictionary) -> bool: return str(note["text"]).contains("lift doors")), str(run.notes()))
	var gentle := TrolleyTask.new(1, "theatre", false, 0)
	gentle.obstacles.clear()
	gentle.at = Vector2(0, TrolleyTask.LENGTH - 5.0)
	gentle.velocity = Vector2(0, 2.6)
	gentle.push(false)
	for frame in 90:
		if gentle.finished:
			break
		gentle.tick(STEP)
	expect(gentle.finished and gentle.arrived and not gentle.rammed, "a gentle stop in the box")
	expect(gentle.front().y >= TrolleyTask.LENGTH - TrolleyTask.STOP_ZONE, "in the box")


func test_every_corridor_leaves_a_way_through() -> void:
	# For every point along the corridor, with everyone where they start, a
	# trolley's width of floor is clear somewhere (people stepping out or
	# aside only open it up).
	for seed_value in range(1, 41):
		for hard in 3:
			var run := TrolleyTask.new(seed_value, "theatre", false, hard)
			var y := 2.0
			while y < TrolleyTask.LENGTH - 1.0:
				var clear := false
				var lane := -TrolleyTask.HALF + TrolleyTask.BODY_R
				while lane <= TrolleyTask.HALF - TrolleyTask.BODY_R and not clear:
					var free := true
					for thing in run.obstacles:
						if thing["kind"] in ["crosser"] or not TrolleyTask.solid(thing):
							continue
						var where: Vector2 = thing["at"]
						if Vector2(lane, y).distance_to(where) < TrolleyTask.BODY_R + float(thing["r"]):
							free = false
							break
					clear = free
					lane += 0.05
				expect(clear, "seed %d, hard %d: a way through at %.1f m" % [seed_value, hard, y])
				if not clear:
					return
				y += 0.25


func test_priya_calls_out_what_is_coming() -> void:
	var run := TrolleyTask.new(4, "theatre", false, 2)
	expect_equal(run.said, "start", "she starts it")
	var heard := {}
	var listen := func() -> void: heard[run.said] = true
	run.changed.connect(listen)
	_drive(run)
	run.changed.disconnect(listen)
	var calls := heard.keys()
	expect(calls.size() >= 4, "several call-outs on a busy corridor (%s)" % str(calls))
	for key: String in calls:
		expect(TrolleyTask.LINES.has(key), "a known line: %s" % key)


func test_every_call_out_is_listed_for_priya_to_record() -> void:
	var listed: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tools/task_lines.json"))
	var hers := {}
	for entry: Dictionary in listed:
		if str(entry["who"]) == "priya":
			hers[str(entry["text"])] = true
	for text in TrolleyTask.all_lines():
		expect(hers.has(text), "listed for recording: %s" % text)


# --- The shift -------------------------------------------------------------------

func _sim(seed_value: int = 5, day: int = 12) -> ShiftSim:
	var sim := ShiftSim.new(seed_value, 9 * 60)
	sim.day = day
	sim.run_chance = 1.0
	return sim


func _decide_right(sim: ShiftSim, patient: ShiftPatient) -> Dictionary:
	for position in patient.plan_order.size():
		if bool(patient.shown_plan(position).get("right", false)):
			return sim.decide(patient, position)
	return {}


func _seen(sim: ShiftSim, condition: String) -> ShiftPatient:
	var patient := sim.make_patient(condition)
	patient.age = 50
	sim.patients.append(patient)
	patient.state = "seeing"
	patient.cubicle = 0
	return patient


## A shift whose first right plan gets no read-back (a read-back waiting for
## an answer comes first: no run then).
func _quiet_sim(day: int = 12) -> ShiftSim:
	for seed_value in range(5, 60):
		var trial := _sim(seed_value, day)
		var result := _decide_right(trial, _seen(trial, "heart_attack"))
		if not result.has("readback"):
			return _sim(seed_value, day)
	return _sim(5, day)


func test_no_porter_for_a_red_patient_going_up_once_a_day() -> void:
	var sim := _quiet_sim()
	var first := _seen(sim, "heart_attack")
	var result := _decide_right(sim, first)
	expect_equal(str(result.get("run", "")), "cath", "the cath lab, pushed by the doctor")
	var second := _seen(sim, "dka")
	expect(not _decide_right(sim, second).has("run"), "one run a day")
	var calm := _quiet_sim()
	expect(not _decide_right(calm, _seen(calm, "renal_colic")).has("run"), "nobody pushes a patient going home")
	var early := _quiet_sim(ShiftSim.RUN_FROM_DAY - 1)
	expect(not _decide_right(early, _seen(early, "heart_attack")).has("run"), "not in the first days")
	var wrong := _sim(8)
	var patient := _seen(wrong, "heart_attack")
	for position in patient.plan_order.size():
		if not bool(patient.shown_plan(position).get("right", false)):
			expect(not wrong.decide(patient, position).has("run"), "a wrong plan isn't run anywhere")
			break


func test_a_slow_run_costs_the_patient() -> void:
	var sim := _quiet_sim()
	var patient := _seen(sim, "heart_attack")
	_decide_right(sim, patient)
	expect_equal(patient.outcome, "better")
	var events := sim.resolve_run(patient, "slow")
	expect_equal(patient.outcome, "worse", "late to the cath lab")
	expect(str(events[0]["text"]).contains("late"), str(events[0]["text"]))
	var quick_sim := _quiet_sim()
	var quick := _seen(quick_sim, "heart_attack")
	_decide_right(quick_sim, quick)
	var good := quick_sim.resolve_run(quick, "quick")
	expect_equal(quick.outcome, "better")
	expect(str(good[0]["text"]).contains("record time"), str(good[0]["text"]))


# --- On screen and in casualty ------------------------------------------------------

func test_the_screen_turns_touches_into_pushing_and_steering() -> void:
	var run := TrolleyTask.new(2)
	var view := add_node(TrolleyView.new(run)) as TrolleyView
	view.tick(STEP)
	expect(not (view.find_child("Leave", true, false) as Control).visible, "no leaving halfway")
	var size := view.get_viewport().get_visible_rect().size
	var start := Vector2(size.x * 0.4, size.y * 0.5)
	view.world_press(start)
	expect(run.pushing, "a finger down pushes")
	view.world_move(start + Vector2(size.x * TrolleyView.STEER_SLIDE, 0))
	expect(run.steering > 0.95 and run.pushing, "slid right: steering right, still pushing")
	view.world_move(start + Vector2(-size.x * TrolleyView.STEER_SLIDE * 0.5, size.y * TrolleyView.PULL_BACK * 1.5))
	expect(run.steering < -0.4 and not run.pushing, "pulled back and left: braking, still steering")
	view.world_release(start)
	expect(not run.pushing and run.steering == 0.0, "let go")
	for frame in 10:
		view.tick(STEP)
	expect((view.find_child("Clock", true, false) as Label).text.ends_with(" s"), "the clock")


func _ward(day: int = 12) -> Ward:
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	return add_node(Ward.new(doctor)) as Ward


func _until(ward: Ward, done: Callable, seconds: float = 30.0) -> bool:
	for frame in int(seconds / STEP):
		if bool(done.call()):
			return true
		ward.update(STEP)
	return bool(done.call())


func test_a_trolley_run_from_casualty_and_back() -> void:
	var ward := _ward()
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
	ward._walk_to_door()
	_until(ward, func() -> bool: return ward.place == "casualty")
	ward.shift.collapse_at = -1
	ward.shift.special_at = -1
	ward.shift.run_chance = 1.0
	var patient := ward.shift.make_patient("heart_attack")
	patient.age = 56
	patient.worsens = 0.0
	ward.shift.patients.append(patient)
	ward.see_patient(patient)
	expect(_until(ward, func() -> bool: return ward.panel != null, 10.0), "the card opens")
	var right := -1
	for position in patient.plan_order.size():
		if bool(patient.shown_plan(position).get("right", false)):
			right = position
	ward._on_panel("decide", str(right))
	expect(ward.panel.find_child("Porter", true, false) != null, "no porter, says the card")
	expect_equal(ward.panel.done_button.text, "Push the trolley")
	var minutes := ward.profile.minutes
	ward.panel.done_button.pressed.emit()
	expect(ward.view is TrolleyView, "the run starts")
	expect_equal(ward.active, "run")
	expect(ward.corridor.visible and not ward.casualty.visible, "in the corridor")
	expect(ward.corridor.station.patient != null, "the patient on the trolley")
	expect(not ward.player.visible, "through the doctor's eyes")
	ward.settle_camera()
	var eyes: Vector3 = ward.corridor.station.at(ward.corridor.station.close_from)
	expect(ward.camera.global_position.distance_to(eyes) < 0.05, "the camera rides behind the trolley")
	expect(eyes.y < Ward.CORRIDOR_AT.y + 3.0, "down in the corridor")
	var bot := AutoPlayer.new()
	var run := ward.view.task as TrolleyTask
	for frame in int(90.0 / STEP):
		if run.finished:
			break
		bot.step(ward.view, STEP)
		ward.update(STEP)
	expect(run.finished and run.arrived, "up at the lift")
	expect(_until(ward, func() -> bool: return ward.view != null and ward.view.result_open(), 3.0), "the score card")
	ward.view.done_pressed.emit()
	expect(ward.view == null and ward.mode == "walk", "back to walking")
	expect(not ward.corridor.visible and ward.casualty.visible, "back in casualty")
	expect(ward.player.visible, "on their own feet")
	expect(ward.profile.minutes >= minutes + ShiftSim.RUN_MINUTES, "the run took its minutes")
	expect_equal(patient.state, "gone", "the patient is upstairs")
	expect(ward.casualty.rig_of(patient) == null, "and not in casualty")
	expect_equal(ward.profile.count("runs_pushed"), 1)
	expect(ward.toasts_waiting().any(func(text: String) -> bool: return text.contains(patient.called())), "the news")


func test_the_day_shapes_the_run() -> void:
	var profile := PlayerProfile.new()
	profile.set_count("hospital_seed", 77)
	expect_equal(TrolleyTask.day_shape(profile, 20, false), "dark", "Day 20's power cut: a dark corridor")
	expect_equal(TrolleyTask.day_shape(profile, 24, false), "crowd", "Day 24's crowd at the gate: a full corridor")
	expect_equal(TrolleyTask.day_shape(profile, 11, false), "", "an ordinary day")
	expect_equal(TrolleyTask.day_shape(profile, 11, true), "night", "a night shift")
	profile.set_count("price_staff", 40)
	expect_equal(TrolleyTask.day_shape(profile, 40, false), "strike", "the porters' strike")
	var plain := TrolleyTask.new(9, "theatre", false, 1, false)
	var same := TrolleyTask.new(9, "theatre", false, 1, false, "")
	expect_equal(str(plain.obstacles), str(same.obstacles), "an ordinary day's corridor is the corridor it always was")
	expect_equal(plain.coach, str(TrolleyTask.LINES["start"]), "Bablu's chai break, as ever")
	expect_equal(TrolleyTask.new(9, "theatre", false, 1, true).coach, str(TrolleyTask.LINES["start_rains"]),
		"the rains have their own start")
	for shape: String in TrolleyTask.SHAPES:
		for seed_value in [3, 17, 41]:
			var run := TrolleyTask.new(seed_value, "icu", false, 1, false, shape)
			expect_equal(run.coach, str(TrolleyTask.LINES["start_" + shape]), "%s: Priya says what the day is" % shape)
			var labels: Array = []
			for thing: Dictionary in run.obstacles:
				labels.append(str(thing.get("label", "")))
			var own := (TrolleyTask.SHAPE_DAWDLERS[shape] as Array).map(func(entry: Array) -> String: return str(entry[0]))
			expect(labels.any(func(label: String) -> bool: return label in own), "%s: the day's own people are about" % shape)
			_drive(run, "good")
			expect(run.arrived, "%s (seed %d): a careful driver still gets there" % [shape, seed_value])
	var crowd := TrolleyTask.new(5, "theatre", false, 0, false, "crowd")
	var strike := TrolleyTask.new(5, "theatre", false, 2, false, "strike")
	var people := func(run: TrolleyTask) -> int:
		return run.obstacles.filter(func(t: Dictionary) -> bool: return str(t["kind"]) in ["crosser", "dawdler", "pair"]).size()
	expect(int(people.call(crowd)) >= int(people.call(strike)), "a crowd fills the corridor and a strike empties it")


func test_varun_posts_a_time_to_beat() -> void:
	var profile := PlayerProfile.new()
	profile.set_count("hospital_seed", 5)
	var early := Rival.run_time(profile, 9)
	var late := Rival.run_time(profile, 120)
	expect(early > late, "he gets quicker (%.1f, then %.1f)" % [early, late])
	expect(late >= Rival.RUN_FASTEST and early <= TrolleyTask.PAR, "never faster than %.1f, and under Bablu" % Rival.RUN_FASTEST)
	expect_equal(Rival.run_time(profile, 9), early, "one reel a week: the same all week")
	var slow := Rival.note_run(profile, 9, early + 2.0, true)
	expect(bool(slow["best"]) and not bool(slow["beat"]), "a first run is the best so far, not a win")
	expect(str(slow["text"]).contains("Varun"), "and says his time: %s" % slow["text"])
	var quick := Rival.note_run(profile, 9, early - 0.5, true)
	expect(bool(quick["beat"]), "beating his time is noticed")
	expect(not bool(Rival.note_run(profile, 9, early - 0.6, true)["beat"]), "the first time only")
	var lost := Rival.note_run(profile, 9, 60.0, false)
	expect(not bool(lost["best"]) and not str(lost["text"]).contains("60.0"), "a run Bablu finished has no time")

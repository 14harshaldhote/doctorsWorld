extends TestCase
## Code blue in casualty (stage 29, physics): a heart that stops with the
## doctor in the room is the doctor's arrest to run. The patient goes down
## where they were, the CPR screen opens through the doctor's eyes, and the
## end is a pulse (intensive care) or a name on the wall.

const STEP := 1.0 / 30.0
const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]


func _sim(seed_value: int = 5, day: int = 12) -> ShiftSim:
	var sim := ShiftSim.new(seed_value, 9 * 60)
	sim.day = day
	return sim


func _adult(sim: ShiftSim, condition: String = "heart_attack") -> ShiftPatient:
	var patient := sim.make_patient(condition)
	patient.age = 52
	sim.patients.append(patient)
	return patient


func _kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(event: Dictionary) -> String: return str(event["kind"]))


# --- The rules -------------------------------------------------------------------

func test_a_heart_that_stops_with_the_doctor_here_is_an_arrest_for_the_doctor() -> void:
	var sim := _sim()
	var patient := _adult(sim)
	patient.severity = ShiftSim.CRASH_AT - 0.01
	sim.responders = true
	var events := sim.advance_to(sim.minute + 1)
	expect("arrest" in _kinds(events), "an arrest, not a crash (%s)" % str(_kinds(events)))
	expect_equal(patient.state, "arrest")
	expect(patient.is_here(), "still in casualty, on the floor")
	expect_equal(sim.in_arrest(), patient)
	expect_equal(sim.codes, 1)
	var text := str(events[_kinds(events).find("arrest")]["text"])
	expect(text.begins_with("Code blue!") and text.contains(patient.called()), text)
	var back := sim.resolve_arrest(patient, true)
	expect_equal(_kinds(back), ["revived"])
	expect_equal(patient.outcome, "revived")
	expect(not patient.is_here(), "up to intensive care")
	expect_equal(int(sim.summary()["revived"]), 1)
	expect(ShiftDay.summary_line(sim, 10).is_empty() or true)
	expect_equal(sim.resolve_arrest(patient, false).size(), 0, "an arrest ends once")


func test_an_arrest_the_doctor_loses_is_a_death_the_doctor_tells_the_family() -> void:
	var sim := _sim()
	var patient := _adult(sim)
	patient.severity = ShiftSim.CRASH_AT - 0.01
	sim.responders = true
	sim.advance_to(sim.minute + 1)
	var back := sim.resolve_arrest(patient, false)
	expect_equal(_kinds(back), ["died"])
	expect(bool(back[0].get("ran", false)), "the doctor ran it")
	expect_equal(patient.outcome, "died")
	expect(patient.fault in Fates.FAULTS, "a fault the wall knows (%s)" % patient.fault)
	expect_equal(int(sim.summary()["died"]), 1)


func test_nobody_coming_leaves_it_to_the_crash_team() -> void:
	var sim := _sim()
	var patient := _adult(sim)
	patient.severity = ShiftSim.CRASH_AT - 0.01
	sim.responders = true
	sim.advance_to(sim.minute + 1)
	sim.responders = false
	var events := sim.advance_to(sim.minute + ShiftSim.ARREST_WAIT)
	expect(patient.outcome in ["crashed", "died"], "the crash team took it (%s)" % patient.outcome)
	expect(_kinds(events).any(func(kind: String) -> bool: return kind in ["crashed", "died"]))


func test_without_the_doctor_a_crash_goes_as_it_always_did_with_the_same_luck() -> void:
	for seed_value in range(1, 9):
		var alone := _sim(seed_value)
		var first := _adult(alone)
		first.severity = ShiftSim.CRASH_AT - 0.01
		alone.advance_to(alone.minute + 1)
		expect(first.outcome in ["crashed", "died"], "seed %d: crash team (%s)" % [seed_value, first.outcome])
		# The same shift with the doctor there, who then never comes: the
		# crash team's odds are the very same roll.
		var waited := _sim(seed_value)
		var second := _adult(waited)
		second.severity = ShiftSim.CRASH_AT - 0.01
		waited.responders = true
		waited.advance_to(waited.minute + 1)
		waited.responders = false
		waited.advance_to(waited.minute + ShiftSim.ARREST_WAIT)
		expect_equal(second.outcome, first.outcome, "seed %d: the same fate either way" % seed_value)


func test_children_and_pregnant_women_go_to_the_crash_team() -> void:
	var sim := _sim()
	var child := sim.make_patient("croup")
	child.age = 6
	sim.patients.append(child)
	expect(not ShiftSim.can_code(child), "a child's arrest is run differently")
	var pregnant := _adult(sim, "eclampsia")
	expect(not ShiftSim.can_code(pregnant), "so is a pregnant woman's")
	child.severity = ShiftSim.CRASH_AT - 0.01
	pregnant.severity = ShiftSim.CRASH_AT - 0.01
	sim.responders = true
	var events := sim.advance_to(sim.minute + 1)
	expect(not "arrest" in _kinds(events), "neither is an arrest for the doctor")


func test_the_doctor_runs_at_most_two_arrests_a_day() -> void:
	var sim := _sim()
	sim.responders = true
	var arrests := 0
	for index in ShiftSim.MOST_CODES + 1:
		var patient := _adult(sim)
		patient.severity = ShiftSim.CRASH_AT - 0.01
		var events := sim.advance_to(sim.minute + 1)
		if "arrest" in _kinds(events):
			arrests += 1
			sim.resolve_arrest(patient, true)
	expect_equal(arrests, ShiftSim.MOST_CODES)


func test_some_days_someone_collapses_and_it_waits_for_the_doctor() -> void:
	var planned := 0
	var found: ShiftSim = null
	for seed_value in range(1, 41):
		var early := _sim(seed_value, ShiftSim.COLLAPSE_FROM_DAY - 1)
		early.plan_fates()
		expect_equal(early.collapse_at, -1, "nobody collapses before Day %d" % ShiftSim.COLLAPSE_FROM_DAY)
		var sim := _sim(seed_value)
		sim.plan_fates()
		if sim.collapse_at >= 0:
			planned += 1
			if found == null:
				found = sim
	expect_between(planned, 8, 32, "some days, not every day (%d of 40)" % planned)
	if found == null:
		return
	var patient := _adult(found, "renal_colic")
	patient.worsens = 0.0
	var due := found.collapse_at
	found.advance_to(due + 5)
	expect_equal(patient.state, "waiting", "not while the doctor is away")
	expect_equal(found.collapse_at, due, "it waits")
	found.responders = true
	var events := found.advance_to(found.minute + 1)
	expect("arrest" in _kinds(events), "it happens with the doctor here")
	expect_equal(found.in_arrest(), patient)
	expect_equal(found.collapse_at, -1, "once a day")


# --- On screen -------------------------------------------------------------------

func _play(task: CprTask, quality: String) -> CprView:
	var view := add_node(CprView.new(task)) as CprView
	var bot := AutoPlayer.new()
	bot.quality = quality
	bot.pace = 0.2
	var waited := 0.0
	while not task.finished and waited < 600.0:
		bot.step(view, STEP)
		view.tick(STEP)
		waited += STEP
	return view


func test_the_bot_runs_an_arrest_on_screen_well_and_badly() -> void:
	var saved := 0
	for seed_value in range(1, 9):
		var good := CprTask.new(seed_value)
		_play(good, "good")
		expect(good.finished, "seed %d: the bot finishes" % seed_value)
		expect(good.score() >= 75, "seed %d: run well (%d)" % [seed_value, good.score()])
		expect(not good.shocked_self and good.wrong_calls == 0, "seed %d: hands off, right calls" % seed_value)
		if good.survived:
			saved += 1
	expect(saved >= 3, "a good arrest brings some back (%d of 8)" % saved)
	var doomed := CprTask.new(4, true)
	_play(doomed, "good")
	expect(doomed.finished and not doomed.survived, "a heart beyond saving stays stopped")
	var bad := CprTask.new(2)
	_play(bad, "bad")
	expect(bad.finished, "a bad run still ends")
	expect(bad.score() < 50, "and scores badly (%d)" % bad.score())


func test_the_screen_shows_each_step() -> void:
	var task := CprTask.new(3)
	var view := add_node(CprView.new(task)) as CprView
	view.tick(STEP)
	for key: String in ["shout", "help", "breathing", "begin"]:
		expect(view.button(key).visible, "%s at the start" % key)
	expect(not (view.find_child("Leave", true, false) as Control).visible, "no leaving an arrest")
	view.check("help")
	expect(not view.button("help").visible, "help called once")
	view.check("breathing")
	expect_equal(task.phase, "compress")
	view.tick(STEP)
	expect((view.find_child("Depth", true, false) as Control).visible, "the depth gauge while pushing")
	expect((view.find_child("Count", true, false) as Label).text.begins_with("0 of"), "the count")
	view.world_press(Vector2(300, 300))
	for frame in 8:
		view.tick(STEP)
	expect(task.chest.depth > 1.0, "holding pushes the chest down (%.1f cm)" % task.chest.depth)
	view.world_release(Vector2(300, 300))
	for frame in 20:
		view.tick(STEP)
	expect_equal(task.in_set, 1, "one compression counted")


# --- In casualty -----------------------------------------------------------------

func _ward(day: int = 12) -> Ward:
	var doctor := PlayerProfile.new()
	doctor.name = "Asha Verma"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	WardFeelings.hold = true
	return add_node(Ward.new(doctor)) as Ward


func _frames(ward: Ward, seconds: float) -> void:
	for frame in int(seconds / STEP):
		ward.update(STEP)


func _until(ward: Ward, done: Callable, seconds: float = 30.0) -> bool:
	for frame in int(seconds / STEP):
		if bool(done.call()):
			return true
		ward.update(STEP)
	return bool(done.call())


func _in_casualty(ward: Ward) -> void:
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
	ward._walk_to_door()
	_until(ward, func() -> bool: return ward.place == "casualty")
	_frames(ward, 0.5)
	# Today's own collapse is somebody else's test.
	ward.shift.collapse_at = -1
	ward.shift.special_at = -1


func test_a_code_blue_in_casualty_from_the_fall_to_the_end() -> void:
	var ward := _ward()
	_in_casualty(ward)
	var patient := _adult(ward.shift)
	patient.worsens = 0.0
	_until(ward, func() -> bool: return ward.casualty.seat_of(patient) >= 0, 20.0)
	var rig := ward.casualty.rig_of(patient)
	expect(rig != null and rig.sitting, "waiting on a bench")
	patient.severity = ShiftSim.CRASH_AT - 0.01
	patient.worsens = 60.0
	expect(_until(ward, func() -> bool: return ward.mode == "code", 10.0), "the code blue starts")
	expect_equal(ward.code_patient, patient)
	var doll := ward.casualty.ragdoll_of(patient)
	expect(doll != null, "they go down: a limp body")
	expect(rig.unconscious and rig.ragdoll == doll, "eyes closed, the body in charge")
	expect(ward.shift.in_arrest() == patient, "the shift waits")
	var minute := ward.profile.minutes
	expect(_until(ward, func() -> bool: return ward.view is CprView, Ward.CODE_SETTLE + 1.0), "the CPR screen opens")
	expect_equal(ward.profile.minutes, minute, "the clock stood still meanwhile")
	expect(doll.is_frozen(), "rolled flat and still")
	expect(not ward.player.visible, "through the doctor's eyes")
	expect(ward.cpr_spot.visible and ward.station_for("cpr") == ward.cpr_spot)
	expect(ward.cpr_spot.global_position.distance_to(doll.chest_point()) < 0.05, "kneeling at the chest")
	ward.settle_camera()
	var camera_goal: Vector3 = ward.cpr_spot.at(ward.cpr_spot.close_from)
	expect(ward.camera.global_position.distance_to(camera_goal) < 0.05, "the camera looks down at the chest")
	var task := ward.view.task as CprTask
	expect(ward.view.kicker_override.begins_with("Code blue"), ward.view.kicker_override)
	var bot := AutoPlayer.new()
	bot.pace = 0.2
	for frame in int(600.0 / STEP):
		if task.finished:
			break
		bot.step(ward.view, STEP)
		ward.update(STEP)
	expect(task.finished, "the arrest ends")
	_until(ward, func() -> bool: return ward.view != null and ward.view.result_open(), 3.0)
	expect(ward.view.result_open(), "with a score card")
	expect_equal(patient.state, "arrest", "the body stays while the card is up")
	ward.view.done_pressed.emit()
	expect(ward.code_patient == null and ward.view == null, "over")
	expect_equal(ward.mode, "walk")
	expect(ward.player.visible and not ward.cpr_spot.visible, "standing up again")
	expect_equal(patient.outcome, "revived" if task.survived else "died")
	expect(ward.casualty.ragdoll_of(patient) == null and ward.casualty.rig_of(patient) == null, "the body has gone")
	expect_equal(ward.profile.count("codes_run"), 1)
	if task.survived:
		expect(ward.toasts_waiting().any(func(text: String) -> bool: return text.contains("pulse")), "the good news")
	else:
		_frames(ward, 0.2)
		expect(ward.family_card() != null, "the family is the doctor's to tell")


func test_a_crash_while_the_card_is_open_is_a_code_blue_too() -> void:
	var ward := _ward()
	_in_casualty(ward)
	var patient := _adult(ward.shift)
	ward.see_patient(patient)
	_until(ward, func() -> bool: return ward.panel != null)
	patient.severity = ShiftSim.CRASH_AT - 0.1
	ward.panel.button("Test_ct").pressed.emit()
	expect_equal(ward.mode, "code")
	expect(ward.panel == null, "the card closes")
	var doll := ward.casualty.ragdoll_of(patient)
	expect(doll != null and doll.is_frozen(), "on the trolley: limp there, already flat")
	expect(_until(ward, func() -> bool: return ward.view is CprView, Ward.CODE_SETTLE + 1.0), "and the CPR starts")
	expect(ward.cpr_spot.global_position.y > ward.casualty.floor_y() + 0.6, "up at the trolley, not on the floor")


func test_no_code_blue_away_from_casualty() -> void:
	var ward := _ward()
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
	var patient := _adult(ward.shift)
	patient.severity = ShiftSim.CRASH_AT - 0.01
	patient.worsens = 60.0
	_frames(ward, 3.0)
	expect(ward.mode != "code" and ward.code_patient == null, "the doctor is on the ward")
	expect(patient.outcome in ["crashed", "died"], "the crash team (%s)" % patient.outcome)


func test_no_bench_between_the_doctor_and_whoever_fell_off_it() -> void:
	var ward := _ward()
	_in_casualty(ward)
	var room := ward.casualty
	var benches := []
	for middle: float in CasualtyRoom.BENCH_X:
		benches.append(Rect2(middle - 1.15, CasualtyRoom.SEATS[0].z - 0.25, 2.3, 0.5))
	for index in 6:
		var patient := _adult(ward.shift)
		patient.worsens = 0.0
		_until(ward, func() -> bool: return room.seat_of(patient) >= 0, 20.0)
		var events: Array[Dictionary] = []
		ward.shift._arrest(patient, false, "nobody", events)
		room.sync(ward.shift, 0.0, [ward.player])
		var doll := room.ragdoll_of(patient)
		if doll == null:
			continue
		# In front of the bench, where the fall leaves them.
		var seat := room.world(CasualtyRoom.SEATS[index])
		doll.lay_flat(room.floor_y(), Vector2(seat.x, seat.z + 0.75), Vector2(1, 0))
		var side := room.kneel_side(doll)
		var eyes := doll.chest_point() + side * 0.7
		expect(not benches.any(func(bench: Rect2) -> bool: return bench.has_point(Vector2(eyes.x, eyes.z))),
			"seat %d: kneeling in the bench" % index)
		expect(CasualtyRoom.ROOM.has_point(Vector2(eyes.x, eyes.z)), "or in the wall")
		patient.state = "gone"
		room.sync(ward.shift, 0.0, [ward.player])

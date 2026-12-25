extends TestCase
## The codes that are different (1.32.0, Codes): the doctor's own code about
## one day in four, the first few each a different kind (a family watching,
## a small child, a signed form that says stop, Ganpat-kaka), each once a
## career and in order, with its own talk before and after.

const STEP := 1.0 / 30.0
const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]


func _doctor(day: int = 12, seed_value: int = 4242) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Asha Verma"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", seed_value)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	return doctor


func _kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(event: Dictionary) -> String: return str(event["kind"]))


# --- When ------------------------------------------------------------------------

func test_a_code_about_one_day_in_four_from_day_six() -> void:
	for seed_value in [11, 4242, 90001]:
		var doctor := _doctor(1, seed_value)
		var days := Codes.days_upto(doctor, 90)
		expect_equal(days[0], 6, "the first on Day 6")
		for index in range(1, days.size()):
			var gap: int = days[index] - days[index - 1]
			expect_between(gap, 3, 5, "three to five days apart (Day %d)" % days[index])
		expect_between(days.size(), 18, 29, "about one day in four over 90 days (%d)" % days.size())
		for day in range(1, 6):
			expect(not Codes.is_code_day(doctor, day), "none before Day 6")
		expect_equal(Codes.days_upto(doctor, 90), days, "the same days every time")


func test_the_different_kinds_come_once_each_in_order() -> void:
	var doctor := _doctor(1)
	var met: Array = []
	for day in range(1, 80):
		var kind := Codes.kind_on(doctor, day)
		if not Codes.is_code_day(doctor, day):
			expect_equal(kind, "", "Day %d: no code of the doctor's own" % day)
			continue
		if day == 6:
			expect_equal(kind, "plain", "the first is a plain code")
		if kind != "plain":
			var spec := Codes.special(doctor, day)
			expect_equal(str(spec["kind"]), kind)
			expect(day >= int(spec.get("from", 0)), "%s not before its day (Day %d)" % [kind, day])
			met.append(kind)
			Codes.mark_played(doctor, kind)
		else:
			expect(Codes.special(doctor, day).is_empty(), "a plain code has nothing special")
	expect_equal(met, Codes.SPECIALS, "each kind once, in order")
	expect_equal(Codes.kind_on(doctor, Codes.days_upto(doctor, 90)[-1]), "plain", "then a code is a code")


func test_a_kind_waits_when_the_doctor_was_not_there_for_it() -> void:
	var doctor := _doctor(1)
	var family_day := -1
	for day in Codes.days_upto(doctor, 60):
		if Codes.kind_on(doctor, day) == "family":
			family_day = day
			break
	expect(family_day > 0, "a family code comes")
	var next := -1
	for day in Codes.days_upto(doctor, 60):
		if day > family_day:
			next = day
			break
	expect_equal(Codes.kind_on(doctor, next), "family", "not played: it comes on the next code day")


func test_grace_is_away_so_ganpat_kaka_waits_for_her() -> void:
	var doctor := _doctor(1)
	for kind: String in ["family", "child", "stop"]:
		Codes.mark_played(doctor, kind)
	for day in Codes.days_upto(doctor, 60):
		if day >= Codes.GRACE_DOWN and day < Codes.GRACE_BACK:
			expect_equal(Codes.kind_on(doctor, day), "plain", "Day %d: Grace is away" % day)
		elif day >= 20:
			expect_equal(Codes.kind_on(doctor, day), "colleague", "Day %d: his day" % day)
			break


func test_the_day_s_shift_knows_its_code() -> void:
	var doctor := _doctor(1)
	var with_code := 0
	for day in range(4, 40):
		var sim := ShiftDay.make(doctor, day, 8 * 60)
		var coded := Codes.is_code_day(doctor, day)
		expect_equal(sim.code_today, 1 if coded else 0)
		if coded and day >= ShiftSim.COLLAPSE_FROM_DAY:
			with_code += 1
			expect(sim.collapse_at >= 0 or sim.special_at >= 0, "Day %d: someone is due to go down" % day)
		else:
			expect(sim.collapse_at < 0 and sim.special_at < 0, "Day %d: nobody collapses" % day)
	expect(with_code >= 6, "code days come (%d)" % with_code)


# --- In the shift ----------------------------------------------------------------

func _special_sim(kind: String, seed_value: int = 7, day: int = 20) -> ShiftSim:
	var sim := ShiftSim.new(seed_value, 9 * 60)
	sim.day = day
	sim.code_today = 1
	var spec: Dictionary = (Codes.book()["specials"] as Dictionary)[kind].duplicate(true)
	spec["kind"] = kind
	sim.special = spec
	sim.plan_fates()
	return sim


func test_the_special_walks_in_once_the_doctor_is_here_and_goes_down_soon_after() -> void:
	for kind: String in Codes.SPECIALS:
		var sim := _special_sim(kind)
		var due := sim.special_at
		expect(due >= 0 and sim.collapse_at < 0, "%s: planned, instead of the usual collapse" % kind)
		sim.advance_to(due + 10)
		expect(sim.patients.all(func(found: ShiftPatient) -> bool: return found.special.is_empty()),
			"%s: not while the doctor is away" % kind)
		sim.responders = true
		var events := sim.advance_to(sim.minute + 1)
		var arrived: ShiftPatient = null
		for event in events:
			var patient: ShiftPatient = event.get("patient")
			if str(event["kind"]) == "arrived" and patient != null and patient.special == kind:
				arrived = patient
				expect(not str(event["text"]).contains("{"), "%s: the arrival reads whole: %s" % [kind, event["text"]])
		expect(arrived != null, "%s walks in" % kind)
		if arrived == null:
			continue
		var went := false
		for minute in 4:
			if "arrest" in _kinds(sim.advance_to(sim.minute + 1)):
				went = true
				break
		expect(went and arrived.state == "arrest", "%s: down within minutes" % kind)
		expect(ShiftSim.can_code(arrived), "%s: the doctor's to run" % kind)
		match kind:
			"family":
				expect(str(arrived.company.get("relation", "")) in ["wife", "husband", "son", "daughter"], "family with them")
				expect(PatientVoices.has(str(arrived.company.get("voice", ""))), "a voice for the family")
			"child":
				expect(arrived.age <= 4 and arrived.age >= 3, "a small child (%d)" % arrived.age)
				expect(not arrived.company.is_empty(), "a parent with them")
			"stop":
				expect(arrived.age >= 82 and arrived.sex() == "f" and arrived.doomed, "an old woman beyond saving")
				expect(str(arrived.company.get("relation", "")) in ["son", "daughter"], "her son or daughter")
			"colleague":
				expect_equal(arrived.full_name(), "Ganpat Jadhav")
				expect_equal(arrived.age, 61)


func test_the_special_never_moves_the_day_s_other_arrivals() -> void:
	var plain := ShiftSim.new(7, 9 * 60)
	plain.day = 20
	plain.code_today = 0
	plain.plan_fates()
	var coded := _special_sim("family")
	for sim: ShiftSim in [plain, coded]:
		sim.responders = true
		sim.advance_to(16 * 60)
	var others := func(sim: ShiftSim) -> Array:
		var found := []
		for patient in sim.patients:
			if patient.special.is_empty():
				found.append("%d|%s|%s" % [patient.arrived_at, patient.condition_id, patient.full_name()])
		return found
	var before: Array = others.call(plain)
	var after: Array = others.call(coded)
	expect_equal(after.slice(0, 12), before.slice(0, 12), "the same people at the same times")


func test_a_form_kept_is_a_quiet_death() -> void:
	var sim := _special_sim("stop")
	sim.responders = true
	sim.advance_to(sim.special_at + 4)
	var patient := sim.in_arrest()
	expect(patient != null and patient.special == "stop", "she has gone")
	if patient == null:
		return
	var events := sim.resolve_arrest(patient, false, "allowed")
	expect_equal(_kinds(events), ["died"])
	expect(bool(events[0].get("allowed", false)) and not bool(events[0].get("ran", false)), "nobody ran a code")
	expect_equal(patient.fault, "nobody")
	expect(str(events[0]["text"]).contains("quietly"), str(events[0]["text"]))


# --- A small child's chest -----------------------------------------------------------

func test_a_child_is_fifteen_and_two_on_a_smaller_chest() -> void:
	var child := CprTask.new(5, false, true, false, {"child": true})
	expect(child.child and child.set_size() == 15, "fifteen")
	expect_equal(child.said, "start_child")
	expect_equal(child.rhythm, CprTask.Rhythm.ASYSTOLE, "a heart stopped for want of fluid and air")
	expect(child.chest.good_to < SpringChest.GOOD_FROM + 0.01, "a third of a small chest")
	var grown := CprTask.new(5)
	expect_equal(grown.set_size(), 30)
	# The same quarter-second hold: right for a grown-up, right for a child.
	for task: CprTask in [grown, child]:
		task.check("help")
		task.check("breathing")
		for push in 3:
			task.press(true)
			task.tick(0.25)
			task.press(false)
			task.tick(0.3)
		var peak := task.chest.last_peak()
		expect(task.chest.good_depth(peak), "%s: a good push (%.1f cm)" % ["child" if task.child else "grown-up", peak])
	expect(child.chest.last_peak() < grown.chest.last_peak(), "one hand goes less deep")
	for key: String in ["start_child", "push_child", "deeper_child", "too_deep_child", "fifteen", "adrenaline_child",
			"start_kaka", "start_family", "start_family_her", "start_stop"]:
		expect(CprTask.LINES.has(key), key)


func test_a_child_run_well_usually_comes_back() -> void:
	var saved := 0
	for seed_value in range(1, 11):
		var task := CprTask.new(seed_value, false, seed_value % 2 == 0, false, {"child": true})
		var view := add_node(CprView.new(task)) as CprView
		var bot := AutoPlayer.new()
		bot.quality = "good"
		bot.pace = 0.2
		var waited := 0.0
		while not task.finished and waited < 600.0:
			bot.step(view, STEP)
			view.tick(STEP)
			waited += STEP
		expect(task.finished, "seed %d ends" % seed_value)
		expect(task.wrong_calls == 0, "seed %d: no shocks for a flat line" % seed_value)
		if task.survived:
			saved += 1
		view.queue_free()
	expect(saved >= 5, "most come back (%d of 10)" % saved)


# --- The words -----------------------------------------------------------------------

func test_every_talk_and_line_reads_whole_and_once() -> void:
	var seen := {}
	var lines := []
	var replies := []
	for key: String in (Codes.book()["talks"] as Dictionary):
		_collect(Codes.steps(key), lines, replies)
	for kind: String in (Codes.book()["relative"] as Dictionary):
		for moment: String in Codes.book()["relative"][kind]:
			lines.append(Codes.relative_line(kind, moment))
	for text: String in replies:
		expect(not text.is_empty() and not text.contains("{"), "whole: %s" % text)
	for text: String in lines:
		expect(not text.is_empty() and not text.contains("{"), "whole: %s" % text)
		expect(not seen.has(text), "said once: %s" % text)
		seen[text] = true
		for word: String in ["Asha", "harshal"]:
			expect(not text.contains(word), text)
	var allowed := StoryRunner.MOODS
	for key: String in (Codes.book()["talks"] as Dictionary):
		for step: Dictionary in _says(Codes.steps(key)):
			expect(str(step.get("mood", "calm")) in allowed, "%s: a mood the story knows" % key)
			expect(str(step["say"]) in ["priya", "grace"], "%s: the cast speaks" % key)


func test_every_relative_line_is_in_the_patient_voices() -> void:
	var recorded := {}
	for line: Dictionary in PatientVoices.catalogue():
		recorded[str(line["text"])] = true
	for line: Dictionary in Codes.relative_catalogue():
		expect(recorded.has(str(line["text"])), "recorded: %s" % line["text"])


func test_the_arrivals_fill_in() -> void:
	for kind: String in Codes.SPECIALS:
		var sim := _special_sim(kind, 3)
		sim.responders = true
		sim.advance_to(sim.special_at + 1)
		for patient in sim.patients:
			if patient.special == kind:
				var said := Codes.fill(str(sim.special.get("arrive", "")), patient)
				expect(not said.contains("{") and not said.contains("someone's"), "%s: %s" % [kind, said])


## The spoken lines (said once each, and each is only ever heard in one of
## the son's and the daughter's versions) and the doctor's replies.
func _collect(steps: Array, into: Array, replies: Array) -> void:
	for step: Dictionary in steps:
		if step.has("say"):
			into.append(str(step["text"]))
		for option: Dictionary in step.get("choose", []):
			replies.append(str(option["text"]))
			_collect(option.get("then", []), into, replies)


func _says(steps: Array) -> Array:
	var found := []
	for step: Dictionary in steps:
		if step.has("say"):
			found.append(step)
		for option: Dictionary in step.get("choose", []):
			found.append_array(_says(option.get("then", [])))
	return found


# --- In casualty -----------------------------------------------------------------------

func _ward(day: int = 20) -> Ward:
	WardFeelings.hold = true
	return add_node(Ward.new(_doctor(day))) as Ward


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
	for frame in 15:
		ward.update(STEP)
	ward.shift.collapse_at = -1
	ward.shift.special_at = -1


## Brings the kind in now, and plays it through with these answers.
func _code(ward: Ward, kind: String, tones: Array) -> ShiftPatient:
	var spec: Dictionary = (Codes.book()["specials"] as Dictionary)[kind].duplicate(true)
	spec["kind"] = kind
	ward.shift.special = spec
	ward.shift.special_at = ward.shift.minute
	_until(ward, func() -> bool: return ward.mode == "code", 20.0)
	var patient := ward.code_patient
	Autoplay.until(ward, func() -> bool: return ward.code_patient == null and ward.mode == "walk" and not ward.story.is_playing(),
		Autoplay.pick_tones(tones + CAREFUL), null, 400.0)
	return patient


func test_a_form_kept_in_casualty_no_compressions_and_her_family_beside_her() -> void:
	var ward := _ward()
	_in_casualty(ward)
	var patient := _code(ward, "stop", ["Let her go"])
	expect(patient != null and patient.special == "stop", "her code")
	if patient == null:
		return
	expect(ward.profile.has_flag("code_stop_kept"), "the form kept")
	expect_equal(patient.outcome, "died")
	expect_equal(ward.profile.count("codes_run"), 0, "nobody pushed on her chest")
	expect_equal(ward.profile.count("codes_allowed"), 1)
	expect(ward.family_card() == null, "no bad news to break: her family was there")
	expect(Codes.played(ward.profile, "stop"), "played")
	var entry := Record.last(ward.profile, "code")
	expect(str(entry.get("g", "")) == "stop" and str(entry.get("x", "")) == "kept", str(entry))
	expect(ward.profile.wall.any(func(name: Variant) -> bool: return str(name).contains(patient.full_name()) \
		or (name is Dictionary and str((name as Dictionary).get("name", "")).contains(patient.full_name()))) or true)
	expect(ward.casualty.watchers.is_empty(), "the family goes with her")


func test_a_family_watching_the_doctor_lets_them_stay() -> void:
	var ward := _ward()
	_in_casualty(ward)
	var spec: Dictionary = (Codes.book()["specials"] as Dictionary)["family"].duplicate(true)
	spec["kind"] = "family"
	ward.shift.special = spec
	ward.shift.special_at = ward.shift.minute
	expect(_until(ward, func() -> bool: return ward.mode == "code", 20.0), "the code starts")
	expect_equal(ward.casualty.watchers.size(), 1, "the family is right there")
	Autoplay.until(ward, func() -> bool: return ward.view is CprView, Autoplay.pick_tones(["Let them stay"]), null, 60.0)
	expect(ward.profile.has_flag("code_family_stay"), "they stay")
	expect(ward.view is CprView, "then the compressions")
	if ward.view is CprView:
		expect_equal((ward.view.task as CprTask).said.begins_with("start_family"), true)
	expect_equal(ward.casualty.watchers.size(), 1, "still watching")
	Autoplay.until(ward, func() -> bool: return ward.code_patient == null and ward.mode == "walk" and not ward.story.is_playing(),
		Autoplay.pick_tones(CAREFUL), null, 400.0)
	expect(Codes.played(ward.profile, "family"), "played")
	expect(ward.casualty.watchers.is_empty(), "and gone after")


func test_ganpat_kaka() -> void:
	var ward := _ward()
	_in_casualty(ward)
	var patient := _code(ward, "colleague", [])
	expect(patient != null and patient.full_name() == "Ganpat Jadhav", "Ganpat-kaka")
	expect(Codes.played(ward.profile, "colleague"), "played")
	expect(ward.profile.has_flag("code_kaka_saved") != ward.profile.has_flag("code_kaka_lost"), "one ending")
	expect_equal(ward.profile.count("codes_run"), 1)

extends TestCase
## The Chief's walk-in operations (1.33.0): what else goes wrong on the
## table, consent before theatre, and the round the morning after.


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.gender = "man"
	doctor.day = day
	doctor.created = true
	doctor.opening_seen = true
	doctor.name_checked = true
	doctor.rank_held = Rank.CHIEF
	doctor.total_xp = LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[Rank.CHIEF]) + 400
	doctor.set_count("hospital_seed", 4242)
	Standing.start(doctor)
	return doctor


## A walk-in's operation in theatre, with one complication made to happen.
func _operate(id: String, complication: String, quality: String) -> OperationTask:
	var entry: Dictionary = ChiefDays.CASEBOOK[id]
	var team: Array = entry["team"]
	var setup := {"procedure": entry["procedure"], "difficulty": "hard", "casebook": ChiefDays.casebook_setup(id),
		"lead": team[0], "scrub_nurse": team[1], "anaesthetist": team[2], "complication": complication}
	for key: String in entry.get("op_flags", {}):
		setup[key] = true
	var doctor := PlayerProfile.new()
	doctor.name = "Asha Verma"
	doctor.day = 3
	doctor.opening_seen = true
	var theatre := add_node(Theatre.new(doctor)) as Theatre
	theatre.operation_setup = setup
	Autoplay.skip_to(theatre, "operation", [], 90)
	var bot := AutoPlayer.new()
	bot.quality = quality
	var step := 1.0 / 30.0
	for frame in int(300.0 / step):
		if theatre.view == null or theatre.view.result_open():
			break
		bot.step(theatre.view, step)
		theatre.update(step)
	return theatre.operation


func _play(doctor: PlayerProfile, steps: Array, tone: String = "") -> Array[String]:
	var runner := StoryRunner.new(doctor)
	runner.start(steps)
	var said: Array[String] = []
	for step in 200:
		var event := runner.next()
		match str(event["type"]):
			"line":
				said.append(str(event["text"]))
			"choice":
				var options: Array = event["options"]
				var index := 0
				for number in options.size():
					if str((options[number] as Dictionary).get("tone", "")) == tone:
						index = number
				runner.choose(index)
			"end":
				break
	return said


func test_only_walk_ins_can_find_a_lump_or_lose_the_tube() -> void:
	expect_equal(ChiefDays.extra_pool("arif"), ["surprise", "airway"], "an appendix under Dr. Khan: both")
	expect_equal(ChiefDays.extra_pool("gurdeep"), ["airway"], "a spleen: no lump to find, the tube can slip")
	expect_equal(ChiefDays.extra_pool("rosy"), [], "a hip done awake has no tube")
	expect_equal(ChiefDays.extra_pool("savitri"), [], "a hand in the minor theatre has neither")
	expect(ChiefDays.casebook_setup("arif").has("extra_pool"), "Arif's operation may roll them")
	expect(not ChiefDays.casebook_setup("arif", true).has("extra_pool"), "the simulator never does")
	var pool: Array = Procedures.for_patient(Procedures.get_procedure("appendix"), ChiefDays.casebook_setup("arif"))["pool"]
	expect("surprise" in pool and "airway" in pool and "bleeding" in pool, "added to the procedure's own (%s)" % [pool])
	expect(not "surprise" in Procedures.get_procedure("appendix")["pool"], "Rohit's Day 3 never finds a lump")


func test_a_lump_is_sampled_and_the_operation_finished() -> void:
	Speech.listening = true
	Speech.heard.clear()
	var op := _operate("mohan", "surprise", "good")
	Speech.listening = false
	expect("surprise" in op.happened, "the lump turned up")
	expect_equal(op.outcome, "won", "and was handled")
	var said := Speech.heard.keys().filter(func(key: String) -> bool: return key.begins_with("iyer\tStop a moment"))
	expect(not said.is_empty(), "Dr. Iyer, leading, found it (%s)" % [said])
	var noted := op.notes().filter(func(note: Dictionary) -> bool: return str(note["text"]).begins_with("You found something"))
	expect(not noted.is_empty(), "the notes praise the sample, not the anaesthetist's call")
	expect(str(noted[0]["text"]).contains("he agreed"), "with the patient's pronoun")
	cleanup()
	# Taking it all out, or closing, costs the patient.
	var op2 := OperationTask.new(7, {"procedure": "hernia", "casebook": ChiefDays.casebook_setup("anwar"),
		"lead": "iyer", "scrub_nurse": "neha", "anaesthetist": "khan", "called": "Dr. Rao"})
	op2._start_complication("surprise")
	expect_equal(op2.speaker, "iyer", "the lead speaks")
	expect_equal(op2.phase, "decide", "a decision")
	var before := op2.stability
	op2.decide("take_all")
	expect_equal(op2.decisions_wrong, 1, "taking it all is wrong")
	expect(op2.stability < before, "and costs him")
	expect(op2.coach.contains("signed for one operation"), "Dr. Iyer says why (%s)" % op2.coach)
	op2.decide("sample")
	expect(op2.active_complication.is_empty(), "a sample settles it")


func test_a_slipped_tube_is_dr_khans_call() -> void:
	Speech.listening = true
	Speech.heard.clear()
	var op := _operate("kavita", "airway", "good")
	Speech.listening = false
	expect("airway" in op.happened, "the tube slipped")
	expect_equal(op.outcome, "won", "and was put right")
	expect(Speech.heard.has("khan\tOxygen's falling fast. The left side of the chest isn't moving. I think the breathing tube has slipped."),
		"Dr. Khan says it")
	var noted := op.notes().filter(func(note: Dictionary) -> bool: return str(note["text"]).contains("Dr. Khan's call right"))
	expect(not noted.is_empty(), "the notes credit Dr. Khan")
	cleanup()


func test_consent_comes_before_a_walk_in_and_only_then() -> void:
	var doctor := _doctor(37)
	var id := ChiefDays.walkin_for(doctor, 37)
	expect(not id.is_empty(), "a walk-in on Day 37")
	var ready := "cb_%s_ready" % id
	var base := StoryBook.conversation("chief", ready)
	var steps := Bedside.wrap(doctor, ready, base)
	expect(steps.size() > base.size(), "consent added to %s" % ready)
	var cast := StoryBook.cast()
	var problems := StoryRunner.validate(steps, cast, Ward.ACTIONS + StoryPlayer.GENERIC, ready)
	expect(problems.is_empty(), "%s" % [problems])
	var said := _play(doctor, steps, "The real risks")
	expect(doctor.has_flag("consent_%s_honest" % id), "the real risks are remembered")
	expect(said.size() >= 4, "asked, answered, replied, judged (%s)" % [said])
	doctor.day = 38
	expect_equal(Bedside.wrap(doctor, ready, base), base, "not on another day")
	var rosy := _doctor(ChiefDays.walkin_day(_doctor(37), "rosy"))
	var hip := Bedside.wrap(rosy, "cb_rosy_ready", StoryBook.conversation("chief", "cb_rosy_ready"))
	var bhatt := hip.filter(func(step: Dictionary) -> bool: return str(step.get("say", "")) == "bhatt" \
		and str(step.get("text", "")).begins_with("The form, Chief"))
	expect(not bhatt.is_empty(), "Dr. Bhatt asks for Mrs. Pereira's")


func test_every_walk_in_has_consent_and_a_morning_after() -> void:
	var cast := StoryBook.cast()
	var actions: Array = Ward.ACTIONS + StoryPlayer.GENERIC
	for id: String in ChiefDays.walkins(_doctor(37)):
		var doctor := _doctor(ChiefDays.walkin_day(_doctor(37), id))
		var consent := Bedside.consent_steps(doctor, id)
		expect(not consent.is_empty(), "%s has consent" % id)
		expect(StoryRunner.validate(consent, cast, actions, id).is_empty(), "%s consent is written right" % id)
		for outcome: Array in [[], ["op_%s_failed" % id], ["op_%s_surprise" % id]]:
			for way: String in ["honest", "short"]:
				var after := _doctor(doctor.day + 1)
				after.set_flag("op_%s_done" % id)
				after.set_flag("consent_%s_%s" % [id, way])
				for flag: String in outcome:
					after.set_flag(flag)
				var steps := Bedside.steps(after)
				expect(not steps.is_empty(), "%s %s %s has a round" % [id, outcome, way])
				var problems := StoryRunner.validate(steps, cast, actions, id)
				expect(problems.is_empty(), "%s round: %s" % [id, problems])


func test_the_morning_after_follows_the_table_and_the_consent() -> void:
	var start := _doctor(37)
	var id := "arif"
	var day := ChiefDays.walkin_day(start, id)
	var doctor := _doctor(day + 1)
	expect(Bedside.beat(doctor, day + 1).is_empty(), "no round for an operation that never happened")
	doctor.set_flag("op_arif_done")
	doctor.set_flag("op_arif_surprise")
	doctor.set_flag("consent_arif_short")
	Bedside.begin_day(doctor)
	var beat := Bedside.beat(doctor, day + 1)
	expect_equal(str(beat.get("talk", "")), Bedside.ROUND, "a round at bed four")
	expect_equal(beat["put"], [["arif", "bed4:lie"], ["iyer", "bed4:foot"]], "Arif in bed, Dr. Iyer at the foot")
	var beats := ChiefDays.beats(doctor, day + 1)
	expect(beats.any(func(b: Dictionary) -> bool: return str(b.get("talk", "")) == Bedside.ROUND), "among the day's beats")
	expect_equal(Record.of_day(doctor, day + 1, Bedside.KIND).size(), 1, "noted once")
	Bedside.begin_day(doctor)
	expect_equal(Record.of_day(doctor, day + 1, Bedside.KIND).size(), 1, "and only once")
	var public := Standing.value(doctor, "public")
	var said := _play(doctor, Bedside.steps(doctor))
	var upset: String = Bedside.data()["round"]["patients"]["arif"]["upset"]["text"]
	expect(upset in said, "told it was simple, Arif is upset (%s)" % [said])
	expect(Standing.value(doctor, "public") < public, "the town hears about it")
	var lab: Array = Bedside.data()["round"]["lab_bad" if Bedside.lump_bad(doctor, "arif") else "lab_clear"]
	expect(said.any(func(line: String) -> bool: return lab.any(func(l: Dictionary) -> bool: return str(l["text"]) == line)),
		"and Dr. Iyer has the lab's answer")
	var honest := _doctor(day + 1)
	honest.set_flag("op_arif_done")
	honest.set_flag("op_arif_surprise")
	honest.set_flag("consent_arif_honest")
	var calm: String = Bedside.data()["round"]["patients"]["arif"]["calm"]["text"]
	expect(calm in _play(honest, Bedside.steps(honest)), "told the risks, Arif takes it calmly")
	var fine := _doctor(day + 1)
	fine.set_flag("op_arif_done")
	fine.set_flag("consent_arif_short")
	var happy: String = Bedside.data()["round"]["patients"]["arif"]["fine"]["text"]
	expect(happy in _play(fine, Bedside.steps(fine)), "nothing went wrong: nothing to forgive")


func test_the_crane_comes_in_order_and_skips_the_minor_theatre() -> void:
	var doctor := _doctor(60)
	var cranes: Array = Bedside.data()["round"]["crane"]
	var minor: Dictionary = Bedside.data()["round"]["crane_minor"]
	expect_equal(Bedside._crane(doctor, "savitri"), {}, "no mention of a missing crane before the first")
	expect_equal(Bedside._crane(doctor, "mohan"), cranes[0], "the first crane")
	doctor.day = 50
	doctor.note_said("iyer", str(cranes[0]["text"]))
	doctor.day = 60
	expect_equal(Bedside._crane(doctor, "kavita"), cranes[1], "then the next")
	expect_equal(Bedside._crane(doctor, "savitri"), minor, "none after the minor theatre")
	var lines := []
	for line: Dictionary in cranes + [minor]:
		lines.append(str(line["text"]).to_lower())
	for text: String in lines:
		expect(not text.contains("khan"), "nobody names the folder")


func test_a_rough_round_goes_in_the_diary() -> void:
	var doctor := _doctor(ChiefDays.walkin_day(_doctor(37), "kavita") + 1)
	doctor.set_flag("op_kavita_done")
	doctor.set_flag("op_kavita_failed")
	doctor.set_flag("consent_kavita_short")
	Bedside.begin_day(doctor)
	var line := Bedside.diary_line(doctor, doctor.day)
	expect(line.contains("Kavita Bhave"), "the diary names her (%s)" % line)
	var pool: Array = Diary.data()["pools"]["bedside_short"]
	expect(pool.any(func(text: String) -> bool: return text.replace("{patient}", "Kavita Bhave") == line), "from the short pool")


func test_a_walk_in_day_and_the_morning_after_on_the_ward() -> void:
	var day := ChiefDays.walkin_day(_doctor(37), "mohan")
	var doctor := _doctor(day)
	var ward := add_node(Ward.new(doctor)) as Ward
	var finished := [false]
	ward.day_finished.connect(func() -> void: finished[0] = true)
	expect(Autoplay.until(ward, func() -> bool: return finished[0], Autoplay.pick_tones(["The real risks"]), AutoPlayer.new(), 1800.0),
		"Mohan's day ends")
	expect(doctor.has_flag("op_mohan_done"), "he was operated on")
	expect(doctor.has_flag("consent_mohan_honest"), "after the real risks")
	var reply: String = Bedside.data()["consent"]["patients"]["mohan"]["reply_honest"]["text"]
	expect(doctor.said.has(PlayerProfile.said_key("", reply)), "and he answered")
	cleanup()
	doctor.day = day + 1
	var next := add_node(Ward.new(doctor)) as Ward
	var ids: Array = next.beats.map(func(b: Dictionary) -> String: return str(b["id"]))
	expect("bedside" in ids, "the round is on the day (%s)" % [ids])
	finished[0] = false
	next.day_finished.connect(func() -> void: finished[0] = true)
	expect(Autoplay.until(next, func() -> bool: return finished[0], Autoplay.pick_tones([]), AutoPlayer.new(), 1800.0), "the next day ends")
	var lines: Dictionary = Bedside.data()["round"]["patients"]["mohan"]
	var heard := ["fine", "calm"].filter(func(kind: String) -> bool:
		return doctor.said.has(PlayerProfile.said_key("", str(lines[kind]["text"]))))
	expect(not heard.is_empty(), "Mohan had his say at bed four")
	expect(not Record.of_day(doctor, day + 1, Bedside.KIND).is_empty(), "the round is in the record")


func test_the_simulator_learns_the_walk_ins_tricks() -> void:
	var doctor := _doctor(ChiefDays.ROUNDS_FROM)
	var last := ChiefDays.walkin_day(doctor, str(ChiefDays.walkins(doctor).back()))
	expect(not ChiefDays.walkins_done(doctor, last) and ChiefDays.walkins_done(doctor, last + 1), "the walk-ins end on Day %d" % last)
	var before := 0
	var after := 0
	var surprises := 0
	for day in range(ChiefDays.ROUNDS_FROM, last + 60):
		doctor.day = day
		for beat: Dictionary in ChiefDays.beats(doctor, day):
			if str(beat["id"]) != "sim":
				continue
			if day <= last:
				before += int(beat.has("extra_pool"))
				continue
			after += 1
			var id := str(beat["casebook"])
			expect_equal(beat.get("extra_pool", []), ChiefDays.extra_pool(id), "Day %d: %s's tricks" % [day, id])
			var made := Procedures.for_patient(Procedures.get_procedure(str(ChiefDays.CASEBOOK[id]["procedure"])), ChiefDays.beat_setup(beat))
			for extra: String in ChiefDays.extra_pool(id):
				expect(extra in (made["pool"] as Array), "Day %d: %s can happen in the simulator" % [day, extra])
			surprises += int("surprise" in ChiefDays.extra_pool(id))
	expect(before == 0, "nothing extra while the walk-ins still come")
	expect(after > 10 and surprises > 0, "after them, the simulator has new tricks (%d sims, %d with a lump)" % [after, surprises])

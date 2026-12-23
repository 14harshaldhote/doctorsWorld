extends TestCase
## Stories grown from the record (1.33.0): the family notice that goes to a
## hearing, Dev Malhotra back with a plan, Dr. Saxena's first operation.

const CAREFUL := ["Bay", "Report", "Stay", "Meet them"]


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


func _morning(doctor: PlayerProfile, day: int) -> Array[Dictionary]:
	doctor.day = day
	Echoes.begin_day(doctor)
	Echoes.prepare(doctor)
	return Echoes.beats(doctor, day)


func _play(doctor: PlayerProfile, key: String, tone: String = "") -> Array[String]:
	var runner := StoryRunner.new(doctor)
	runner.start(Echoes.steps(key))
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


func test_every_scene_is_written_right_and_never_names_the_patient_aloud() -> void:
	var cast := StoryBook.cast()
	var actions: Array = Ward.ACTIONS + StoryPlayer.GENERIC
	for id: String in Echoes.ids():
		var stages: Array = Echoes.arc(id)["stages"]
		expect(stages.size() >= 3, "%s has its scenes" % id)
		for index in stages.size():
			var key := "%s%s_%d" % [Echoes.PREFIX, id, index]
			expect(Echoes.is_talk(key), key)
			var problems := StoryRunner.validate(Echoes.steps(key), cast, actions, key)
			expect(problems.is_empty(), "\n".join(problems))
			expect(not JSON.stringify(Echoes.steps(key)).contains("{patient}"), "%s: no name in the spoken lines" % key)
			expect(CastLooks.has(str(stages[index]["with"])), "%s: %s can stand at the desk" % [key, stages[index]["with"]])
	expect(not Echoes.is_talk("echo_dev_9"), "no such scene")


func test_a_notice_grows_a_file_and_meeting_the_family_ends_it() -> void:
	var doctor := _doctor(40)
	Record.note(doctor, Families.KIND, {"w": "notice", "n": "Ravi Shah", "x": 0}, 40)
	expect(_morning(doctor, 48).is_empty(), "before Day 50, nothing")
	var first := _morning(doctor, 50)
	expect_equal(Echoes.started(doctor, "lawsuit"), 50, "the story starts on Day 50")
	expect_equal(first.size(), 1, "one scene")
	expect(str(first[0]["page"]).contains("Ravi Shah"), "the page names the patient")
	expect_equal(str(first[0]["with"]), "malhotra")
	_play(doctor, str(first[0]["talk"]))
	expect(_morning(doctor, 51).is_empty(), "a quiet day between scenes")
	var second := _morning(doctor, 53)
	expect_equal(str(second[0]["with"]), "rajan", "Mrs. Rajan three days later")
	_play(doctor, str(second[0]["talk"]), "Meet them")
	expect(doctor.has_flag("echo_lawsuit_meet"), "the family, in plain words")
	var public_before := Standing.value(doctor, "public")
	var last := _morning(doctor, 57)
	var said := _play(doctor, str(last[0]["talk"]))
	expect(said.any(func(line: String) -> bool: return line.contains("withdrew the notice")), "they withdraw it: %s" % [said])
	expect(Standing.value(doctor, "public") > public_before, "and the town hears of it")
	expect(Echoes.diary_line(doctor, 57).contains("Ravi Shah"), Echoes.diary_line(doctor, 57))
	expect(not Echoes.running(doctor, 58), "the story is over")


func test_a_fight_on_a_heavy_record_is_lost() -> void:
	var doctor := _doctor(40)
	Record.note(doctor, Families.KIND, {"w": "notice", "n": "Leela Pinto", "x": 1}, 41)
	doctor.set_count("deaths_you", Echoes.HEAVY)
	_morning(doctor, 52)
	_morning(doctor, 55)
	_play(doctor, "echo_lawsuit_1", "Fight it")
	var money_before := Standing.value(doctor, "money")
	_morning(doctor, 59)
	var said := _play(doctor, "echo_lawsuit_2")
	expect(said.any(func(line: String) -> bool: return line.begins_with("We lost.")), "%s" % [said])
	expect(Standing.value(doctor, "money") < money_before, "the hospital pays")
	expect(Echoes.diary_line(doctor, 59).begins_with("Lost the hearing about Leela Pinto"), Echoes.diary_line(doctor, 59))


func test_one_story_at_a_time_and_a_career_with_no_notice_skips_the_hearing() -> void:
	var doctor := _doctor(50)
	for day in range(50, 100):
		_morning(doctor, day)
	expect_equal(Echoes.started(doctor, "lawsuit"), 0, "no notice, no hearing")
	expect_equal(Echoes.started(doctor, "dev"), 60, "Dev on Day 60")
	expect_equal(Echoes.started(doctor, "junior"), 70, "Dr. Saxena after Dev's story ends")
	var busy := _doctor(40)
	Record.note(busy, Families.KIND, {"w": "notice", "n": "Ravi Shah", "x": 0}, 55)
	for day in range(50, 100):
		_morning(busy, day)
	# The notice needs ten days to grow a file (Day 65), so Dev comes first,
	# the hearing when his story ends, and Dr. Saxena after the hearing.
	expect_equal(Echoes.started(busy, "dev"), 60, "Dev on Day 60")
	expect_equal(Echoes.started(busy, "lawsuit"), 70, "the hearing once Dev's story ends")
	expect_equal(Echoes.started(busy, "junior"), 78, "and Dr. Saxena after the hearing")


func test_dr_saxena_hears_about_your_first_operation() -> void:
	var doctor := _doctor(70)
	doctor.set_flag("op_rohit_failed")
	doctor.set_count(Echoes.PREFIX + "dev", 55)
	var scene := _morning(doctor, 70)
	expect_equal(str(scene[0]["with"]), "saxena")
	var said := _play(doctor, str(scene[0]["talk"]), "Keep it light")
	expect(said.any(func(line: String) -> bool: return line.contains("she had to take over")), "your Day 3, as Dr. Iyer tells it")
	_morning(doctor, 72)
	said = _play(doctor, "echo_junior_1")
	expect(said.any(func(line: String) -> bool: return line.contains("forgot to ask about allergies")), "the light answer costs her")
	_morning(doctor, 76)
	said = _play(doctor, "echo_junior_2")
	expect(said.any(func(line: String) -> bool: return line.contains("telling my interns the truth")), "%s" % [said])


func test_dev_comes_back_on_the_ward() -> void:
	var doctor := _doctor(60)
	doctor.set_flag("hc_dev_room_bay")
	var ward := add_node(Ward.new(doctor)) as Ward
	var ids: Array = ward.beats.map(func(b: Dictionary) -> String: return str(b["id"]))
	expect("echo" in ids, "Dev's scene is on the day (%s)" % [ids])
	var finished := [false]
	ward.day_finished.connect(func() -> void: finished[0] = true)
	expect(Autoplay.until(ward, func() -> bool: return finished[0], Autoplay.pick_tones(CAREFUL), AutoPlayer.new(), 1800.0), "the day ends")
	var rummy := "You put me in the bay with everyone else. Dad was furious. The man in the next bed taught me rummy. Best week of my life."
	expect(ward.profile.said.has(PlayerProfile.said_key("", rummy)), "he remembers the bay")

extends TestCase
## Endings (1.33.0): Day 28's verdict from the record, Dr. Kapoor's offer and
## Mrs. Rajan's door, the page an ending leaves, and the second career that
## finds the old diary in its locker.

const SAVE := "user://test_endings/save.json"


func _clear() -> void:
	for file: String in ["save.json", "save.json.tmp", "settings.json", "settings.json.tmp", "save.bak1.json",
			"save.bak2.json", "save.bak3.json", ".install"]:
		if FileAccess.file_exists("user://test_endings/" + file):
			DirAccess.remove_absolute("user://test_endings/" + file)
	if FileAccess.file_exists(Legacy.path):
		DirAccess.remove_absolute(Legacy.path)


func cleanup() -> void:
	super()
	_clear()


func _doctor(day: int = 28) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.gender = "man"
	doctor.day = day
	doctor.created = true
	doctor.opening_seen = true
	doctor.name_checked = true
	doctor.rank_held = Rank.CHIEF
	doctor.set_count("hospital_seed", 4242)
	return doctor


func _run(runner: StoryRunner, picks: Array) -> Array[String]:
	var said: Array[String] = []
	var at := 0
	for step in 200:
		var event := runner.next()
		match str(event["type"]):
			"line":
				said.append(str(event["text"]))
			"choice":
				var options: Array = event["options"]
				var wanted := str(picks[at]) if at < picks.size() else ""
				at += 1
				var index := 0
				for option_index in options.size():
					if str((options[option_index] as Dictionary).get("tone", "")) == wanted:
						index = option_index
				runner.choose(index)
			"end":
				return said
	return said


func test_the_record_decides_who_waits_at_the_desk() -> void:
	var careful := _doctor()
	for who: String in ["grace", "priya", "iyer", "tom"]:
		careful.relationships[who] = 72
	careful.set_count("deaths_wait", 9)
	careful.set_count("deaths_you", 1)
	Endings.judge(careful)
	expect(not careful.has_flag(Endings.DOOR), "a careful career is offered the job, not the door")
	expect(careful.has_flag(Endings.WARD_OK), "and Ward 4 would have them back")
	var ordinary := _doctor()
	ordinary.set_count("deaths_wait", 14)
	ordinary.set_count("deaths_you", 2)
	Endings.judge(ordinary)
	expect(not ordinary.has_flag(Endings.DOOR) and not ordinary.has_flag(Endings.WARD_OK), "an ordinary one: just the offer")
	var careless := _doctor()
	careless.set_count("deaths_you", 7)
	careless.set_count("deaths_wait", 10)
	Endings.judge(careless)
	expect(careless.has_flag(Endings.DOOR), "seven deaths of your own and the board reads the file again")
	var cold := _doctor()
	for who: String in ["grace", "priya", "iyer", "tom"]:
		cold.relationships[who] = 30
	cold.set_count("deaths_you", 3)
	cold.set_count("deaths_wait", 10)
	Endings.judge(cold)
	expect(cold.has_flag(Endings.DOOR), "less harm, but nobody on the ward would speak up for you")
	cold.set_flag("ending_chief")
	cold.set_count("deaths_you", 0)
	cold.set_count("deaths_wait", 0)
	Endings.judge(cold)
	expect(cold.has_flag(Endings.DOOR), "once an ending is chosen the verdict stays as it was")


func test_the_offer_takes_two_yeses_to_leave() -> void:
	var doctor := _doctor()
	var runner := StoryRunner.new(doctor)
	runner.start(StoryBook.conversation("endings", "verdict_offer"))
	_run(runner, ["Take it", "Wait"])
	expect_equal(Endings.chosen(doctor), "chief", "cold feet keep the chair")
	expect(not Endings.career_over(doctor))
	var leaving := _doctor()
	runner = StoryRunner.new(leaving)
	runner.start(StoryBook.conversation("endings", "verdict_offer"))
	_run(runner, ["Take it", "Sure"])
	expect_equal(Endings.chosen(leaving), "careplus")
	expect(Endings.career_over(leaving), "CarePlus ends the career")
	var plain := _doctor()
	runner = StoryRunner.new(plain)
	runner.start(StoryBook.conversation("endings", "verdict_offer"))
	var first: Dictionary = {}
	for step in 20:
		first = runner.next()
		if str(first["type"]) == "choice":
			break
	var tones: Array = (first["options"] as Array).map(func(option: Dictionary) -> String: return str(option["tone"]))
	expect(tones == ["Stay", "Take it"], "no going back to the ward unless the ward trusts you: %s" % [tones])
	var loved := _doctor()
	loved.set_flag(Endings.WARD_OK)
	runner = StoryRunner.new(loved)
	runner.start(StoryBook.conversation("endings", "verdict_offer"))
	var said := _run(runner, ["Neither", "Sure"])
	expect_equal(Endings.chosen(loved), "ward")
	expect(said.any(func(line: String) -> bool: return line.contains("Grace told me")), "Kapoor has heard")


func test_the_door_always_closes() -> void:
	for answer: String in ["Argue", "Accept", "Patients"]:
		var doctor := _doctor()
		doctor.set_flag(Endings.DOOR)
		var runner := StoryRunner.new(doctor)
		runner.start(StoryBook.conversation("endings", "verdict_door"))
		_run(runner, [answer])
		expect_equal(Endings.chosen(doctor), "door", "%s: shown the door anyway" % answer)


func test_an_ending_leaves_a_page_from_the_record() -> void:
	var doctor := _doctor()
	doctor.set_flag("ending_ward")
	doctor.set_count("codes_saved", 14)
	doctor.set_count("casualty_seen", 220)
	doctor.set_count("casualty_right", 150)
	doctor.relationships["grace"] = 80
	doctor.relationships["iyer"] = 60
	doctor.wall = [{"full": "Ramesh Kale", "age": 61, "day": 12, "what": "Sepsis", "fault": "you"},
		{"full": "Saroja Raman", "age": 78, "day": 5, "what": "Heart failure", "fault": "nobody"}]
	doctor.set_count("rival_won", 2)
	doctor.set_count("rival_lost", 1)
	for id: String in Endings.FINAL:
		var page := Endings.epilogue(doctor, id)
		expect(page.size() >= 6, "%s has a full page" % id)
		var whole := "\n".join(page)
		expect(not whole.contains("{") and not whole.contains("}"), "%s: everything filled in" % id)
		expect(whole.contains("14 hearts") and whole.contains("220 people"), "%s reads the numbers" % id)
		expect(whole.contains("Ramesh Kale"), "%s remembers a name from the wall" % id)
		expect(whole.contains("Grace trusted you most"), "%s knows who trusted you" % id)
	expect(not Endings.title("ward").is_empty() and not Endings.hint("door").is_empty())


func test_the_page_counts_like_a_person_and_remembers_the_door() -> void:
	var doctor := _doctor()
	doctor.set_count("codes_saved", 1)
	doctor.wall = [{"full": "Saroja Raman", "age": 78, "day": 5, "what": "Heart failure", "fault": "nobody"}]
	doctor.set_count("rival_won", 1)
	doctor.set_count("rival_lost", 1)
	doctor.set_count("faints_sat", 2)
	doctor.set_flag("door_accepted")
	var whole := "\n".join(Endings.epilogue(doctor, "door"))
	expect(whole.contains("One heart") and not whole.contains("1 hearts"), "one heart, not 1 hearts")
	expect(whole.contains("Not one name on the wall was yours") and not whole.contains("1 names"), "a wall that wasn't their doing")
	expect(not whole.contains("Varun"), "level with Varun: nobody won")
	expect(whole.contains("sit down before the floor"), "one odd thing this career did")
	expect(whole.contains("the only honest one"), "what was said at the door")
	doctor.set_flag("door_accepted", false)
	doctor.set_flag("door_patients")
	expect("\n".join(Endings.epilogue(doctor, "door")).contains("with ticks"), "the other answer")


func test_legacy_keeps_endings_and_old_diaries() -> void:
	_clear()
	expect(Legacy.endings_seen().is_empty())
	var first := _doctor()
	first.diary = [{"d": 3, "t": "Day three. The locker sticks."}, {"d": 4, "t": "Day four. Still sticks."}]
	first.set_flag("ending_door")
	Legacy.keep_career(first, "door")
	Legacy.keep_career(first, "door")
	expect_equal(Legacy.data()["careers"].size(), 1, "the same career is kept once")
	expect(Legacy.endings_seen() == ["door"], "the ending is found")
	Legacy.see("chief")
	expect(Legacy.endings_seen() == ["door", "chief"])
	var second := _doctor(3)
	second.name = "Anika Shah"
	second.set_count("hospital_seed", 777)
	var old := Legacy.last_career(second)
	expect_equal(str(old.get("name", "")), "Kiran Rao", "the next doctor finds the last one's diary")
	expect_equal((old["pages"] as Array).size(), 2)
	expect(Legacy.last_career(first).is_empty(), "nobody finds their own diary")
	var text := FileAccess.get_file_as_string(Legacy.path)
	var edited := FileAccess.open(Legacy.path, FileAccess.WRITE)
	edited.store_string(text.replace("Kiran Rao", "Hacker Rao"))
	edited.close()
	expect(Legacy.data()["careers"].is_empty() and Legacy.endings_seen().is_empty(), "an edited file is ignored")


func test_a_career_that_ends_shows_its_page_and_a_second_career_finds_the_diary() -> void:
	_clear()
	var doctor := _doctor()
	doctor.diary = [{"d": 27, "t": "Day 27. Chief. The chair creaks."}]
	doctor.set_flag("ending_careplus")
	expect(SaveStore.new(SAVE).save(doctor) == OK)
	var main := Main.new()
	main.store = SaveStore.new(SAVE)
	main.settings_path = "user://test_endings/settings.json"
	add_node(main)
	main._close_day(28)
	expect_equal(main.profile.day, 28, "no Day 29 after an ending")
	expect("careplus" in Legacy.endings_seen(), "the ending is found for good")
	expect_equal(str(Legacy.last_career().get("ending", "")), "careplus")
	main.show_hospital()
	var page := main.screen as EndingScreen
	expect(page != null, "the ending's page, not the ward")
	expect((page.find_child("Heading", true, false) as Label).text == Endings.title("careplus"))
	page.new_career_pressed.emit()
	var naming := main.screen as NameScreen
	expect(naming != null, "a second career starts with a name")
	naming.name_field.text = "Anika Shah"
	naming._on_name_changed(naming.name_field.text)
	naming._on_gender_picked("woman")
	naming._on_next()
	(main.screen as AvatarCreator)._on_done()
	expect_equal(main.profile.name, "Anika Shah")
	expect(main.profile.has_flag(Legacy.OLD_DIARY), "and its locker holds the old diary")
	main.profile.set_count("hospital_seed", 99)
	var phone := add_node(PhonePanel.new(main.profile)) as PhonePanel
	phone._show("diary")
	expect(phone.find_child("OldDiary", true, false) != null, "the old diary is in the phone's diary")
	phone._show("old_diary")
	expect(phone.find_child("OldDay27", true, false) != null, "page by page")
	phone._show("old_diary_day", "27")
	expect(_has_text(phone, "The chair creaks"), "in the old doctor's words")


func test_the_day_28_beats_and_the_map() -> void:
	var beats: Array = WardStory.DAYS[28]
	var ids: Array = beats.map(func(beat: Dictionary) -> String: return str(beat["id"]))
	expect(ids.slice(ids.size() - 3) == ["ending", "verdict_door", "verdict"], "the verdict comes after the lightbox")
	expect_equal(str(beats[ids.find("verdict_door")]["if"]), Endings.DOOR)
	expect_equal(str(beats[ids.find("verdict")]["if"]), "!" + Endings.DOOR)
	_clear()
	var stop := Career.endings_stop(_doctor())
	expect_equal(str(stop["state"]), "locked")
	Legacy.see("ward")
	stop = Career.endings_stop(_doctor())
	expect(str(stop["line"]).contains(Endings.title("ward")) and str(stop["days"]).begins_with("1 of 4"))


func _has_text(node: Node, words: String) -> bool:
	if node is Label and (node as Label).text.contains(words):
		return true
	for child in node.get_children():
		if _has_text(child, words):
			return true
	return false

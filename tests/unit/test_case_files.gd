extends TestCase
## The Files app (CaseFiles, FilesPages): a hundred and fifty short true
## mysteries, handed out three a day, answered once, kept for good.


func _doctor(day: int = 1) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.name = "Asha Verma"
	profile.gender = "woman"
	profile.day = day
	profile.created = true
	profile.opening_seen = true
	return profile


func _phone(doctor: PlayerProfile) -> PhonePanel:
	return add_node(PhonePanel.new(doctor)) as PhonePanel


func _tap(control: Control) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.global_position = Vector2(50, 50)
		control.gui_input.emit(event)


func _words(text: String) -> int:
	return text.split(" ", false).size()


func test_every_file_is_short_whole_and_asks_something() -> void:
	expect(CaseFiles.all().size() >= 150, "a hundred and fifty of them")
	var drawers := CaseFiles.drawers().map(func(entry: Dictionary) -> String: return str(entry["id"]))
	var scenes := Threads.parts().map(func(part: Dictionary) -> String: return str(part["id"]))
	var seen := {}
	for entry: Dictionary in CaseFiles.all():
		var id := str(entry["id"])
		expect(not seen.has(id) and not seen.has(entry["title"]), "%s comes once" % id)
		seen[id] = true
		seen[entry["title"]] = true
		expect(entry["in"] in drawers, "%s has a drawer" % id)
		expect(not entry.has("after") or entry["after"] in scenes, "%s follows a scene that exists" % id)
		expect(_words(str(entry["text"])) <= 48 and _words(str(entry["truth"])) <= 46, "%s can be read standing up" % id)
		expect(str(entry["ask"]).ends_with("?"), "%s asks a question" % id)
		var answers: Array = entry["answers"]
		expect_equal(answers.size(), 3, "%s: three answers" % id)
		expect(answers[0] != answers[1] and answers[1] != answers[2] and answers[0] != answers[2], "%s: three different ones" % id)
		for text: String in [entry["title"], entry["text"], entry["ask"], entry["truth"]] + answers:
			expect(not text.strip_edges().is_empty(), "%s: nothing is empty" % id)
			for index in text.length():
				expect(text.unicode_at(index) < 0x2000, "%s: plain letters only: %s" % [id, text])
	for id: String in CaseFiles.book()["first"]:
		expect(not CaseFiles.file(id).is_empty() and not CaseFiles.file(id).has("after"), "%s can be among the first" % id)


func test_no_two_files_say_the_same_thing_and_nobody_in_the_game_says_it_either() -> void:
	var said := {}
	for line in Threads.every_line():
		said[str(line["text"]).to_lower()] = "a scene"
	for entry: Dictionary in CaseFiles.all():
		for text: String in [entry["text"], entry["truth"]]:
			for sentence in text.replace("? ", ".|").replace("! ", ".|").replace(". ", ".|").split("|"):
				var plain := sentence.strip_edges().to_lower()
				if _words(plain) < 5:
					continue
				expect(not said.has(plain), "%s repeats %s: %s" % [entry["id"], said.get(plain, ""), sentence])
				said[plain] = entry["id"]


func test_three_come_each_day_from_different_drawers() -> void:
	var doctor := _doctor()
	expect_equal(CaseFiles.deliver(doctor), 3, "three on the first day")
	expect_equal(CaseFiles.deliver(doctor), 0, "once a day")
	var drawers := {}
	for entry in CaseFiles.unread(doctor):
		drawers[entry["in"]] = true
		expect(entry["id"] in CaseFiles.book()["first"], "%s is one everybody starts with" % entry["id"])
	expect_equal(drawers.size(), 3, "from three drawers")
	doctor.day = 2
	expect_equal(CaseFiles.deliver(doctor), 3)
	doctor.day = 3
	expect_equal(CaseFiles.deliver(doctor), 0, "no heaps: six are waiting already")
	expect_equal(CaseFiles.unread(doctor).size(), 6)


func test_an_answer_counts_once_and_stays() -> void:
	var doctor := _doctor()
	CaseFiles.deliver(doctor)
	var id := str(CaseFiles.unread(doctor)[0]["id"])
	var before := doctor.total_xp
	expect_equal(CaseFiles.answer(doctor, "S140", 1), 0, "a file that hasn't come can't be answered")
	expect_equal(CaseFiles.answer(doctor, id, 2), CaseFiles.XP_READ, "something for reading it")
	expect_equal(CaseFiles.answer(doctor, id, 1), 0, "no second guess")
	expect_equal(doctor.total_xp - before, CaseFiles.XP_READ)
	expect(CaseFiles.is_read(doctor, id) and not CaseFiles.was_right(doctor, id))
	var other := str(CaseFiles.unread(doctor)[0]["id"])
	expect_equal(CaseFiles.answer(doctor, other, 1), CaseFiles.XP_RIGHT)
	expect_equal([CaseFiles.read_count(doctor), CaseFiles.right_count(doctor)], [2, 1])
	var shown := CaseFiles.answers(id)
	expect_equal(shown, CaseFiles.answers(id), "the same order every time")
	expect_equal(shown.size(), 3)
	var first_places := {}
	for entry: Dictionary in CaseFiles.all():
		first_places[int((CaseFiles.answers(str(entry["id"]))[0] as Array)[1])] = true
	expect_equal(first_places.size(), 3, "the right one isn't always in the same place")


func test_the_truth_behind_a_scene_comes_the_morning_after_it() -> void:
	var doctor := _doctor(5)
	expect(not "S003" in CaseFiles._on_their_way(doctor).map(func(entry: Dictionary) -> String: return str(entry["id"])), "not before")
	Threads.mark_played(doctor, "drw_sign", 5)
	CaseFiles.deliver(doctor)
	expect(not CaseFiles.has_come(doctor, "S003"), "not on the same day")
	doctor.day = 6
	CaseFiles.deliver(doctor)
	expect(CaseFiles.has_come(doctor, "S003"), "the next morning")
	expect(CaseFiles.was_there(doctor, "S003") and not CaseFiles.was_there(doctor, "S094"))


func test_a_long_career_reads_every_one_of_them() -> void:
	var doctor := _doctor()
	var most := 0
	for day in range(1, 90):
		doctor.day = day
		most = maxi(most, CaseFiles.deliver(doctor))
		for entry in CaseFiles.unread(doctor):
			CaseFiles.answer(doctor, str(entry["id"]), 1)
		if CaseFiles.one_more(doctor):
			expect(not CaseFiles.can_have_more(doctor), "one more a day, not two")
			CaseFiles.answer(doctor, str(CaseFiles.unread(doctor)[0]["id"]), 3)
	expect_equal(most, 3)
	expect_equal(CaseFiles.read_count(doctor), CaseFiles.all().size(), "all of them, in the end")
	expect_equal(CaseFiles.reader(doctor)[1], 0, "and there's no higher name")
	expect(not CaseFiles.can_have_more(doctor))
	var again := PlayerProfile.from_dict(JSON.parse_string(JSON.stringify(doctor.to_dict())))
	expect_equal(CaseFiles.read_count(again), CaseFiles.all().size(), "saved with the career")


func test_the_app_reads_one_file_after_another() -> void:
	var doctor := _doctor()
	CaseFiles.deliver(doctor)
	expect_equal(PhoneBook.app_unread(doctor, "files"), 3, "a dot on the app")
	var phone := _phone(doctor)
	(phone.find_child("App_files", true, false) as Button).pressed.emit()
	expect_equal(phone.page, "files")
	var first := str(CaseFiles.unread(doctor)[0]["id"])
	_tap(phone.find_child("File_" + first, true, false))
	expect_equal([phone.page, phone.page_arg], ["file", first])
	expect(phone.find_child("Truth", true, false) == null, "not before an answer")
	_tap(phone.find_child("Answer3", true, false))
	expect(CaseFiles.is_read(doctor, first), "answered")
	expect(phone.find_child("Truth", true, false) != null, "then it says what it was")
	(phone.find_child("NextFile", true, false) as Button).pressed.emit()
	expect(phone.page_arg != first, "the next one")
	_tap(phone.find_child("Answer1", true, false))
	phone.back()
	expect_equal(phone.page, "files", "back to the folders, not to the last file")
	expect_equal(CaseFiles.unread(doctor).size(), 1)
	CaseFiles.answer(doctor, str(CaseFiles.unread(doctor)[0]["id"]), 1)
	phone._show("files")
	(phone.find_child("More", true, false) as Button).pressed.emit()
	expect_equal(CaseFiles.unread(doctor).size(), 1, "one more was asked for")


func test_the_old_clerk_reads_a_file_and_how_it_ended_only_when_asked() -> void:
	GameSettings.current = GameSettings.new()
	var music_before := Music.player
	Music.player = add_node(Music.new()) as Music
	var doctor := _doctor()
	var phone := _phone(doctor)
	phone.open_app("files")
	var id := str(CaseFiles.unread(doctor)[0]["id"])
	var entry := CaseFiles.file(id)
	# Without his recordings there's no button at all.
	VoiceBank.use({"lines": []})
	phone._go("file", id)
	expect(phone.find_child("Listen", true, false) == null, "nothing to press without a recording")
	var recorded: Array = []
	for part: String in ["text", "ask", "truth"]:
		var clip := AudioStreamWAV.new()
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		clip.mix_rate = 8000
		clip.data = PackedByteArray()
		clip.data.resize(16000)
		recorded.append({"who": CaseFiles.READER, "key": VoiceBank.normalize(str(entry[part])),
			"parts": [{"stream": clip, "length": 1.0, "words": [0.5, 1.0]}]})
	VoiceBank.use({"lines": recorded})
	phone._show("file", id, false)
	Speech.heard.clear()
	Speech.noting = true
	phone._process(0.05)
	expect(Speech.heard.is_empty(), "he waits to be asked")
	_tap(phone.find_child("Listen", true, false) as Control)
	for step in 1200:
		phone._process(0.05)
		if phone.reading_file.is_empty():
			break
	expect_equal(Speech.heard.keys(), ["tawde\t" + str(entry["text"]), "tawde\t" + str(entry["ask"])], "the mystery, then the question")
	_tap(phone.find_child("Answer2", true, false) as Control)
	phone._process(0.05)
	expect_equal(Speech.heard.keys().back(), "tawde\t" + str(entry["truth"]), "whoever was listening hears how it ended")
	expect(Speech.speaking(), "at once")
	_tap(phone.find_child("Listen", true, false) as Control)
	expect(phone.reading_file.is_empty() and not Speech.speaking(), "and can stop him")
	_tap(phone.find_child("Listen", true, false) as Control)
	phone._process(0.05)
	expect(Speech.speaking(), "or have it again")
	phone.back()
	expect(phone.reading_file.is_empty() and not Speech.speaking(), "he stops when the page is left")
	Speech.noting = false
	Speech.heard.clear()
	VoiceBank.reset()
	Music.player = music_before


func test_the_open_questions_and_the_rising_sun() -> void:
	var doctor := _doctor(12)
	var phone := _phone(doctor)
	phone._show("files")
	expect(phone.find_child("Questions", true, false) == null and phone.find_child("Sun", true, false) == null, "nothing to ask yet")
	Threads.mark_played(doctor, "w7_letter", 9)
	Threads.mark_played(doctor, "bed_night", 6)
	phone._show("files")
	expect(phone.find_child("Questions", true, false) != null)
	expect(phone.find_child("Sun", true, false) == null, "no sun seen yet")
	doctor.set_flag("sun_claims")
	phone._show("files")
	_tap(phone.find_child("Sun", true, false))
	expect_equal(phone.page, "files_sun")
	expect_equal(phone.find_child("Stamps", true, false).get_child_count(), (Threads.book()["suns"] as Array).size())
	expect(phone.find_child("Person_malhotra", true, false) != null, "somebody signs everything in green")
	phone._show("files_open")
	expect(phone.find_child("Thread_ward7", true, false) != null and phone.find_child("Thread_bed", true, false) != null)
	for drawer: Dictionary in CaseFiles.drawers():
		phone._show("files_drawer", str(drawer["id"]))

extends TestCase
## Everything is remembered (1.28.0): the record of a career, the diary
## written from it (never the same sentence twice), grief, the locker's
## pages, the ward's nickname for the doctor, the wall that remembers and
## the phone's Diary app.


func cleanup() -> void:
	PhoneBook.forget()
	super()


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Desai"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.set_count("hospital_seed", 777)
	return doctor


## A day lived and closed the way the game does it: the morning snapshot,
## then what happened (a callable on the profile), then the page written on
## the next morning's side (as the evening does).
func _live(doctor: PlayerProfile, day: int, happen: Callable, evening: Dictionary = {}) -> String:
	doctor.day = day
	doctor.begin_day()
	happen.call(doctor)
	doctor.day = day + 1
	return Diary.write(doctor, day, evening)


func _death(doctor: PlayerProfile, full: String, fault: String = "nobody") -> Dictionary:
	var entry := {"full": full, "age": 54, "day": doctor.day, "what": "Heart attack", "fault": fault}
	Fates.add_to_wall(doctor.wall, entry)
	doctor.add_count("deaths", 1)
	return entry


# --- The book --------------------------------------------------------------------------

func test_the_diary_book_hangs_together() -> void:
	expect("diary" not in StoryBook.chapter_names(), "the diary is a rule book, not a chapter of talks")
	var book := Diary.data()
	for pool: String in ["death_ran", "death_told_plain", "death_told_jargon", "death_told_nurse", "death_seen",
			"death_fault", "death_heard", "deaths_many", "code_saved", "op_won", "op_struggled", "op_failed", "rank",
			"tests_many", "casualty_sharp", "casualty_rough", "spill", "fall", "party", "chai", "cricket", "call",
			"no_call", "no_food", "scroll", "study", "bed_late", "grief_heavy", "grief_some", "close", "quiet_day"]:
		var lines: Array = (book["pools"] as Dictionary).get(pool, [])
		expect(lines.size() >= 5, "%s has sentences to choose from" % pool)
		for line: Variant in lines:
			if pool.begins_with("death_"):
				expect("{name}" in str(line), "a death is always named in full, so the wall can find it: %s" % line)
	for band: Array in book["grief_bands"]:
		expect((book["pools"] as Dictionary).has(str(band[1])), "the grief band %s has a pool" % band[1])
	for day in [1, 2, 3]:
		expect(not str((book["fixed"] as Dictionary).get(str(day), "")).is_empty(), "Day %d has its own page" % day)
	expect_equal(Diary.locker().size(), 7, "seven pages in the locker")
	var last := 0
	for page: Dictionary in Diary.locker():
		expect(int(page["found"]) > last, "the locker's pages turn up in order")
		last = int(page["found"])
		for key: String in ["title", "morning", "text"]:
			expect(not str(page.get(key, "")).is_empty(), "a locker page has its %s" % key)


func test_every_answer_in_the_story_has_a_line_and_every_line_an_answer() -> void:
	var set_by := {}
	for file in DirAccess.get_files_at("res://story"):
		if file.ends_with(".json"):
			_flags_in(JSON.parse_string(FileAccess.get_file_as_string("res://story/" + file)), set_by)
	var lines: Dictionary = Diary.data()["flags"]
	expect(lines.size() >= 260, "the diary knows the story's answers")
	for flag: String in lines:
		expect(set_by.has(flag), "the answer %s is one the story can give" % flag)
	for side: String in PlayerProfile.GENDERS:
		var words := AfterHours.tokens(side)
		for flag: String in lines:
			var line := str(lines[flag]).format(words)
			expect("{" not in line, "%s reads whole for a %s: %s" % [flag, side, line])


func _flags_in(item: Variant, found: Dictionary) -> void:
	if item is Dictionary:
		if (item as Dictionary).has("choose"):
			for option: Variant in item["choose"]:
				if option is Dictionary and (option as Dictionary).has("flag"):
					found[str(option["flag"])] = true
		for value: Variant in (item as Dictionary).values():
			_flags_in(value, found)
	elif item is Array:
		for value: Variant in item:
			_flags_in(value, found)


# --- The record ------------------------------------------------------------------------

func test_closing_a_day_records_what_it_held_and_closing_it_again_does_not_count_twice() -> void:
	var doctor := _doctor(10)
	doctor.day = 10
	doctor.begin_day()
	doctor.add_count("casualty_seen", 6)
	doctor.add_count("casualty_right", 5)
	doctor.add_count("casualty_tests", 9)
	_death(doctor, "Ravi Kumar")
	doctor.set_flag("strike_backed")
	doctor.set_flag("played_ah_meet")
	Record.note(doctor, "code", {"n": "Ravi Kumar", "s": 0, "a": 54})
	doctor.day = 11
	var evening := {"did": ["canteen", "call"], "chai": "priya", "bed": 24 * 60 + 20, "ate": true, "hours": 6.0}
	var summary := Record.close_day(doctor, 10, evening)
	expect_equal(int(summary["s"]), 6, "seen today")
	expect_equal(int(summary["r"]), 5, "right today")
	expect_equal(int(summary["t"]), 9, "tests sent")
	expect_equal(int(summary["x"]), 1, "one death")
	expect_equal(str(summary["n"]), "priya", "chai with Priya")
	expect_equal(str(summary["w"]), "canteen,call", "what the evening held")
	expect_equal(Record.of_day(doctor, 10, "death").size(), 1, "the death by name")
	expect_equal(str(Record.of_day(doctor, 10, "death")[0]["n"]), "Ravi Kumar")
	var flags := Record.of_day(doctor, 10, "flag").map(func(entry: Dictionary) -> String: return str(entry["w"]))
	expect(flags.has("strike_backed"), "the story's answer is kept")
	expect(not flags.has("played_ah_meet"), "the game's own flags aren't")
	Record.close_day(doctor, 10, evening)
	expect_equal(Record.of_day(doctor, 10, "day").size(), 1, "closed again: one summary")
	expect_equal(Record.of_day(doctor, 10, "death").size(), 1, "and one death")
	expect_equal(Record.of_day(doctor, 10, "code").size(), 1, "what was noted as it happened stays as it was")


func test_a_day_played_over_starts_its_record_again() -> void:
	var doctor := _doctor(12)
	doctor.begin_day()
	Record.note(doctor, "code", {"n": "Leela Rao", "s": 1})
	expect_equal(doctor.record.size(), 1)
	doctor.begin_day()
	expect_equal(doctor.record.size(), 0, "the morning snapshot holds the record too")


## Answers remembered another way than by name: a story that ends on its
## other answer's line, a payoff days later, or a pattern in the code.
const ECHOED := ["echo_", "papers_", "nc_", "ending_"]
## Saying goodbye to Varun without a word about his Sundays: nothing to say.
const NOTHING_TO_SAY := ["vc_left_it"]


## Every answer the story asks for comes back somewhere: another scene, a
## text, the diary, the ending page. A choice nobody remembers isn't one.
func test_no_answer_is_ever_forgotten() -> void:
	var written := {}
	var all := PackedStringArray()
	for file in DirAccess.get_files_at("res://story"):
		if not file.ends_with(".json"):
			continue
		var text := FileAccess.get_file_as_string("res://story/" + file)
		all.append(text)
		_answer_flags(JSON.parse_string(text), written)
	var folders := ["res://game"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(folder):
			folders.append(folder + "/" + sub)
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				all.append(FileAccess.get_file_as_string(folder + "/" + file))
	var whole := "\n".join(all)
	expect(written.size() > 350, "the story asks a lot (%d answers)" % written.size())
	# How often each answer's name is quoted or tested, besides where it's given.
	var word := RegEx.create_from_string("(\"(?:flag|unflag)\":\\s*)?[\"!&|]([a-z][a-z0-9_]+)(?=[\"&|])")
	var read := {}
	for found in word.search_all(whole):
		if found.get_string(1).is_empty():
			read[found.get_string(2)] = true
	for flag: String in written:
		if flag in NOTHING_TO_SAY or ECHOED.any(func(prefix: String) -> bool: return flag.begins_with(prefix)):
			continue
		expect(read.has(flag), "%s is remembered somewhere" % flag)


## The flags the replies of a story set.
func _answer_flags(item: Variant, found: Dictionary) -> void:
	if item is Dictionary:
		var step: Dictionary = item
		for option: Variant in (step["choose"] if step.get("choose") is Array else []):
			if option is Dictionary and (option as Dictionary).has("flag"):
				found[str(option["flag"])] = true
		for value: Variant in step.values():
			_answer_flags(value, found)
	elif item is Array:
		for value: Variant in item:
			_answer_flags(value, found)


func test_a_saved_record_and_diary_are_read_safely() -> void:
	var record := Record.clean([{"d": 3, "k": "day", "s": 4, "zz": 1}, {"d": "x", "k": "day"}, "junk",
		{"d": 4, "k": "death", "n": "A".repeat(500)}, {"d": 5, "k": ""}])
	expect_equal(record.size(), 2, "only entries of the known shape")
	expect(not record[0].has("zz"), "unknown fields go")
	expect_equal(str(record[1]["n"]).length(), Record.MAX_TEXT, "long text is cut")
	var diary := Diary.clean([{"d": 2, "t": "Fine."}, {"d": 3, "p": 0, "t": ""}, {"d": 4, "p": "x"}, {"t": "no day"},
		{"d": 5, "t": "B".repeat(5000)}])
	expect_equal(diary.size(), 3, "pages and found pages")
	expect_equal(int(diary[1]["p"]), 0, "a found page keeps which one it is")
	expect_equal(str(diary[2]["t"]).length(), Diary.MAX_TEXT, "a long page is cut")
	var doctor := _doctor(6)
	doctor.record = record
	doctor.diary = diary
	var back := PlayerProfile.from_dict(doctor.to_dict())
	expect_equal(back.record.size(), 2, "the record survives a save")
	expect_equal(back.diary.size(), 3, "and the diary")


# --- The diary -------------------------------------------------------------------------

func test_a_page_names_the_dead_tells_the_answers_and_the_wall_remembers() -> void:
	var doctor := _doctor(10)
	var page := _live(doctor, 10, func(career: PlayerProfile) -> void:
		_death(career, "Ravi Kumar")
		Record.note(career, "code", {"n": "Ravi Kumar", "s": 0, "a": 54})
		career.set_flag("strike_backed"),
		{"did": ["canteen", "call"], "chai": "priya", "bed": 23 * 60, "ate": true, "hours": 7.0})
	expect("Ravi Kumar" in page, "the death is named: %s" % page)
	expect(str(Diary.data()["flags"]["strike_backed"]) in page, "the answer given today is written down")
	var memory := Diary.about(doctor, doctor.wall[0])
	expect("Ravi Kumar" in memory, "the wall finds that night's sentence about him: %s" % memory)
	expect(Diary.sentences_of(page).size() >= 3, "a page of a few sentences")
	expect_equal(Diary.page(doctor, 10), page, "kept in the diary")
	var again := Diary.write(doctor, 10, {"did": ["canteen"], "chai": "priya", "bed": 23 * 60, "ate": true})
	expect_equal(Diary.pages(doctor).size(), 1, "the same night written again replaces its page")
	expect(not again.is_empty())
	var old := Diary.about(doctor, {"full": "Meena Iyer", "day": 2})
	expect(not old.is_empty() and "Meena" in old, "a name from before the diary still gets a line: %s" % old)


func test_sentences_are_split_without_breaking_titles() -> void:
	var parts := Diary.sentences_of("Told Dr. Iyer. Mrs. Raman died today. Why? Because.")
	expect_equal(Array(parts), ["Told Dr. Iyer.", "Mrs. Raman died today.", "Why?", "Because."])


func test_the_diary_never_writes_the_same_sentence_twice_in_a_long_career() -> void:
	var doctor := _doctor(4)
	var seen := {}
	var pages := 0
	for day in range(4, 160):
		var page := _live(doctor, day, func(career: PlayerProfile) -> void:
			career.add_count("casualty_seen", 6)
			career.add_count("casualty_right", 6),
			{"did": ["canteen", "call", "eat"], "chai": "priya", "bed": 25 * 60, "ate": true, "hours": 5.5})
		expect(not page.is_empty(), "Day %d has a page" % day)
		pages += 1
		for sentence in Diary.sentences_of(page):
			# Short openers ("Called home.", "Bed at 01:00.") start many
			# different entries; a whole thought is never written twice.
			if sentence.split(" ").size() < 5:
				continue
			expect(not seen.has(sentence), "Day %d repeats Day %s: %s" % [day, seen.get(sentence, 0), sentence])
			seen[sentence] = day
	expect_equal(pages, 156)
	expect(seen.size() > 100, "and plenty was written")


func test_days_one_to_three_have_their_own_pages_and_the_operation() -> void:
	var doctor := _doctor(1)
	var first := _live(doctor, 1, func(_career: PlayerProfile) -> void: pass)
	expect(first.begins_with(str(Diary.data()["fixed"]["1"])), "Day 1's own page")
	var third := _live(doctor, 3, func(career: PlayerProfile) -> void:
		DayHooks.record_operation(career, "won", "Appendectomy", "Rohit Kulkarni"))
	expect("appendectomy on Rohit Kulkarni" in third or "Rohit Kulkarni" in third, "the first operation: %s" % third)


func test_a_night_with_no_evening_still_gets_its_page() -> void:
	var main_day := Ward.NIGHT_DAY
	expect(not Life.has_evening(main_day))
	var doctor := _doctor(main_day)
	doctor.begin_day()
	Life.day_closed(doctor, main_day, 8 * 60)
	Diary.write(doctor, main_day)
	expect(not Diary.page(doctor, main_day).is_empty())


# --- Grief -----------------------------------------------------------------------------

func test_grief_comes_with_deaths_eases_with_people_and_costs_sleep() -> void:
	var rules: Dictionary = Life.rule("grief", {})
	expect_equal(Life.death_grief(true, true, "you"), int(rules["ran"]) + int(rules["your_fault"]), "a code you ran, your fault")
	expect(Life.death_grief(false, false, "nobody") < Life.death_grief(false, true, "nobody"), "a name heard weighs less")
	var doctor := _doctor(8)
	Life.grieve(doctor, Life.death_grief(true, true, "you"))
	var grief := doctor.count(Life.GRIEF)
	Life.go_to_bed(doctor, 8, 23 * 60, true, ["canteen"])
	expect_equal(doctor.count(Life.LOST), Life.grief_minutes(grief), "lying awake")
	expect(doctor.count(Life.LOST) >= 15, "a heavy death costs a real part of the night")
	expect_equal(doctor.count(Life.GRIEF), Life.after_night(grief, ["canteen"]))
	expect(doctor.count(Life.GRIEF) < grief, "chai and a night take some of it")
	doctor.day = 9
	expect_near(Life.slept(doctor), Life.sleep_hours(23 * 60, true) - float(doctor.count(Life.LOST)) / 60.0, 0.001,
		"and the morning feels the lost sleep")
	var line := Life.morning_grief(doctor)
	expect(not line.is_empty(), "the morning says so")
	expect_equal(Life.morning_grief(doctor), line, "the same morning says the same")
	Life.go_to_bed(doctor, 8, 23 * 60, true, ["canteen"])
	expect_equal(doctor.count(Life.GRIEF_IN), grief, "the same night again starts from the same grief")
	var lonely := Life.after_night(50, ["scroll"])
	expect(lonely > Life.after_night(50, ["canteen", "call"]), "people help more than a phone in bed")


func test_a_night_shift_lets_grief_fade_too() -> void:
	var doctor := _doctor(Ward.NIGHT_DAY)
	Life.grieve(doctor, 30)
	Life.day_closed(doctor, Ward.NIGHT_DAY, 8 * 60)
	expect(doctor.count(Life.GRIEF) < 30)


# --- The locker ------------------------------------------------------------------------

func test_the_locker_gives_up_a_page_at_a_time_in_order() -> void:
	var doctor := _doctor(4)
	expect(Diary.morning(doctor).is_empty(), "nothing before its day")
	doctor.day = 5
	var first := Diary.morning(doctor)
	expect_equal(first, str(Diary.locker()[0]["morning"]), "the first page")
	expect(Diary.morning(doctor).is_empty(), "once")
	doctor.day = 6
	expect(Diary.morning(doctor).is_empty(), "the next waits for its day")
	doctor.day = 40
	expect_equal(Diary.morning(doctor), str(Diary.locker()[1]["morning"]), "a late career finds them one a morning")
	expect(Diary.morning(doctor).is_empty())
	doctor.day = 41
	expect_equal(Diary.morning(doctor), str(Diary.locker()[2]["morning"]))
	expect_equal(Diary.unread(doctor), 3, "three to read")
	doctor.begin_day()
	doctor.begin_day()
	expect_equal(Diary.found(doctor).size(), 3, "a found page stays found when the day starts over")
	Diary.read_locker(doctor, 1)
	expect_equal(Diary.unread(doctor), 1)


# --- The nickname ----------------------------------------------------------------------

func test_the_ward_names_the_doctor_from_the_record_and_not_too_often() -> void:
	var doctor := _doctor(5)
	for day in range(1, 10):
		Record.note(doctor, "day", {"b": Diary.LATE + 30, "w": "canteen", "n": "", "a": 1, "s": 2, "r": 2}, day)
	expect(Nickname.fits(doctor, 10).has("owl"), "late nights make an owl")
	doctor.day = 5
	expect(Nickname.morning(doctor, ["priya"]).is_empty(), "nobody has a name for you before Day %d" % Nickname.FIRST)
	doctor.day = 10
	var told := Nickname.morning(doctor, ["priya"])
	expect_equal(Nickname.current(doctor), "Dr. Owl")
	expect(told.size() == 2 and (told[1] as Array).size() == 2, "Priya says it aloud: %s" % [told])
	expect_equal(str(told[1][1]), "priya")
	expect(str(told[0]).begins_with("Priya: "), "on the toast as hers")
	doctor.day = 11
	expect(Nickname.morning(doctor, ["priya"]).is_empty(), "a name sticks for a while")
	doctor.day = 10 + Nickname.EVERY
	expect(Nickname.morning(doctor, ["priya"]).is_empty(), "the same name isn't given twice in a row")
	var quiet := _doctor(10)
	for day in range(5, 10):
		Record.note(quiet, "day", {"b": Diary.LATE + 30, "w": "canteen", "a": 1}, day)
	var unheard := Nickname.morning(quiet, [])
	expect(unheard.size() == 2 and (unheard[1] as Array).is_empty(), "with nobody around it's only the word on the ward")
	expect("Dr. Owl" in str(unheard[0]))
	expect_equal(Nickname.given(quiet), ["Dr. Owl"], "the casebook keeps it")


func test_every_nickname_has_its_lines() -> void:
	expect(Nickname.names().size() >= 12)
	var ids := {}
	for entry: Dictionary in Nickname.names():
		expect(not ids.has(entry["id"]), "one of each")
		ids[entry["id"]] = true
		for who: String in ["priya", "tom"]:
			expect_equal(StoryBook.said_by(entry["lines"], who).size(), 1, "%s lets %s slip" % [who, entry["name"]])


# --- On screen -------------------------------------------------------------------------

func test_the_wall_opens_a_name_to_what_was_written() -> void:
	var doctor := _doctor(10)
	_live(doctor, 10, func(career: PlayerProfile) -> void: _death(career, "Ravi Kumar"))
	var wall := add_node(WallPanel.new(doctor.wall, doctor)) as WallPanel
	var row := wall.list.get_child(0) as Control
	var memory := row.find_child("Memory", true, false) as Label
	expect(memory != null and not memory.visible, "hidden until tapped")
	expect("Ravi Kumar" in memory.text)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.global_position = Vector2(10, 10)
	row.gui_input.emit(press)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	row.gui_input.emit(release)
	expect(memory.visible, "a tap opens it")


func test_the_phone_has_a_diary_with_the_locker_and_the_casebook() -> void:
	var doctor := _doctor(10)
	_live(doctor, 9, func(career: PlayerProfile) -> void:
		career.add_count(ShiftDay.CASE + "dka", 2)
		career.add_count("casualty_seen", 2))
	doctor.day = 12
	Diary.morning(doctor)
	var hud := add_node(LobbyHud.new(doctor)) as LobbyHud
	var phone := hud.open_phone()
	var icon := phone.find_child("App_diary", true, false) as Button
	expect(icon != null, "a Diary app")
	expect(icon.find_child("Unread", true, false) != null, "a page from the locker waiting")
	phone.open_app("diary")
	expect(phone.find_child("Casebook", true, false) != null, "the casebook")
	expect(phone.find_child("Locker", true, false) != null, "the locker's pages")
	expect(phone.find_child("Day9", true, false) != null, "the day's page")
	phone._go("locker_page", "0")
	expect_equal(Diary.unread(doctor), 0, "read")
	phone._go("casebook", "")
	var rows := Diary.casebook(doctor)
	expect_equal(str(rows[0][1]), "1 of %d" % Conditions.ids().size(), "one illness seen")
	phone._go("diary_day", "9")
	expect(phone.find_child("Title", true, false) != null)

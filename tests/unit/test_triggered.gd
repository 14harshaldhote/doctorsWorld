extends TestCase
## Triggered moments (1.29.0): a moment because of something that just
## happened to this doctor, read from the record, the day's counters or the
## real clock; once a career, one a day, with a colleague who is there.

const CAREFUL := ["Careful", "Kind", "Honest", "Plain", "Help"]
const PAID := ["neha", "nair", "mum", "dad", "anu", "family", "bose", "maria", "peter", "rubina", "boy"]
const EVERYONE := ["grace", "priya", "tom", "iyer", "zoya", "sethi", "khan", "saxena"]


func _init() -> void:
	Triggered.hour_override = 12
	Triggered.session_override = 5


func cleanup() -> void:
	Triggered.hour_override = -1
	Triggered.session_override = -1
	super()


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Desai"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.set_count("hospital_seed", 777)
	return doctor


func _night(doctor: PlayerProfile, day: int, fields: Dictionary = {}) -> void:
	var summary := {"s": 0, "r": 0, "t": 0, "c": 0, "x": 0, "m": 0, "g": 0, "b": 22 * 60, "a": 1, "p": "", "n": "",
		"w": "eat,bed", "h": 75, "v": 0}
	summary.merge(fields, true)
	Record.note(doctor, "day", summary, day)


## Today's morning snapshot, so today's counters count from here.
func _morning(doctor: PlayerProfile) -> void:
	doctor.morning = {"day": doctor.day, "counters": doctor.counters.duplicate()}


func _all_here(_who: String) -> bool:
	return true


func _due(doctor: PlayerProfile) -> String:
	return Triggered.due(doctor, _all_here)


func test_the_book_hangs_together() -> void:
	var directions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_direction.json"))["lines"]
	expect_equal(Triggered.moments().size(), 34, "thirty-four moments")
	var seen := {}
	for line: Dictionary in Triggered.every_line():
		var who := str(line["who"])
		var text := str(line["text"])
		expect(who in EVERYONE and who not in PAID, "%s is on the ward with a free voice" % who)
		expect("{" not in text, "recorded once, nothing filled in: %s" % text)
		expect(text.split(" ").size() <= 24, "short: %s" % text)
		expect(directions.has(text), "directed: %s" % text)
		expect(not seen.has(text), "said once: %s" % text)
		seen[text] = true
	for id: String in Triggered.moments():
		var entry: Dictionary = Triggered.moments()[id]
		expect(not Feelings.moments().has(id), "%s doesn't clash with the director's moments" % id)
		expect((entry.get("choices", []) as Array).size() == 2, "%s has two things to do" % id)
		expect(str(entry["line"]["say"]) == str(entry["who"]), "%s is said by whoever is in it" % id)
		var card := Feelings.moment(id)
		expect(not card.is_empty() and "{name}" not in JSON.stringify(card), "%s fills its card" % id)
		var lower := JSON.stringify(entry).to_lower()
		expect(not lower.contains("harshal") and not lower.contains("asha"), "no real or sample names")


func test_the_first_save_and_the_first_name_on_the_wall() -> void:
	var doctor := _doctor(6)
	_morning(doctor)
	expect_equal(_due(doctor), "", "nothing yet")
	Record.note(doctor, "code", {"n": "Ravi Kumar", "w": "mi", "s": 1, "a": 60}, 6)
	expect_equal(_due(doctor), "first_save", "the first one brought back")
	expect(Feelings.moment("first_save")["text"] is String, "on the card")
	Triggered.queued(doctor)
	expect_equal(_due(doctor), "", "one a day")
	doctor.day = 7
	_morning(doctor)
	expect_equal(_due(doctor), "", "the first save is only the first on its day")
	doctor.wall.append({"full": "Lata Pawar", "day": 7, "what": "sepsis", "fault": "", "age": 71})
	expect_equal(_due(doctor), "first_death", "the first name on the wall")
	Feelings.choose(doctor, "first_death", "go", null)
	doctor.day = 8
	expect_equal(_due(doctor), "", "once a career")
	doctor.day = 37
	_morning(doctor)
	expect_equal(_due(doctor), "death_month", "a month later, a marigold")
	expect("Lata Pawar" in str(Feelings.moment("death_month")["text"]), "with the name: %s" % Feelings.moment("death_month")["text"])
	doctor.set_count("moment_death_month", 37)
	doctor.day = 36
	expect_equal(_due(doctor), "save_month", "and a month since the first save")


func test_today_counts_from_the_morning() -> void:
	var doctor := _doctor(12)
	doctor.set_count("codes_run", 4)
	_morning(doctor)
	expect_equal(_due(doctor), "", "yesterday's codes don't count")
	doctor.add_count("codes_run", 2)
	expect_equal(_due(doctor), "", "two isn't three")
	doctor.add_count("codes_run", 1)
	expect_equal(_due(doctor), "three_codes", "the third code in one shift")
	doctor.set_count("moment_three_codes", 12)
	doctor.add_count("deaths", 3)
	expect_equal(_due(doctor), "three_deaths", "three names in one day")


func test_streaks_of_nights() -> void:
	var doctor := _doctor(15)
	for day in [12, 13]:
		_night(doctor, day, {"a": 0})
	_night(doctor, 14, {"a": 1})
	expect_equal(_due(doctor), "", "one dinner breaks it")
	doctor.day = 17
	_night(doctor, 15, {"a": 0})
	_night(doctor, 16, {"a": 0})
	expect_equal(_due(doctor), "", "two isn't three")
	doctor.day = 18
	_night(doctor, 17, {"a": 0, "h": 40})
	expect_equal(_due(doctor), "no_dinner", "three nights without dinner: a tiffin")
	doctor.set_count("moment_no_dinner", 18)
	expect_equal(_due(doctor), "", "short sleep needs three short nights")
	doctor.day = 21
	for day in [18, 19, 20]:
		_night(doctor, day, {"h": 45, "w": "study,bed"})
	expect_equal(_due(doctor), "short_nights", "three short nights")
	doctor.set_count("moment_short_nights", 21)
	expect_equal(_due(doctor), "study_nights", "three nights of study")


func test_the_record_of_codes_ops_and_families() -> void:
	var doctor := _doctor(20)
	Record.note(doctor, "code", {"n": "A", "w": "mi", "s": 1}, 18)
	Record.note(doctor, "code", {"n": "B", "w": "mi", "s": 0}, 19)
	Record.note(doctor, "code", {"n": "C", "w": "mi", "s": 0}, 20)
	expect_equal(_due(doctor), "codes_lost", "two lost in a row, the second today")
	doctor.set_count("moment_codes_lost", 20)
	Record.note(doctor, "op", {"n": "Appendix", "w": "won"}, 20)
	expect_equal(_due(doctor), "first_op_won", "the first operation that went well, today")
	doctor.set_count("moment_first_op_won", 20)
	for day in [10, 15, 19]:
		Record.note(doctor, "told", {"n": "X", "w": "jargon"}, day)
	expect_equal(_due(doctor), "jargon", "three families told in big words in a fortnight")
	doctor.set_count("moment_jargon", 20)
	Record.note(doctor, "rank", {"v": 2}, 19)
	expect_equal(_due(doctor), "promoted", "the morning after a promotion")


func test_quiet_weeks_parties_and_grief() -> void:
	var doctor := _doctor(30)
	doctor.wall.append({"full": "Old Case", "day": 5})
	for day in range(23, 30):
		_night(doctor, day, {"p": "diwali" if day >= 27 else ""})
	expect_equal(_due(doctor), "party_nights", "three parties in five nights")
	doctor.set_count("moment_party_nights", 30)
	doctor.set_count(Life.FIRST, 2)
	doctor.set_count(Life.CALLED, 22)
	expect_equal(_due(doctor), "quiet_week", "seven nights with no deaths")
	doctor.set_count("moment_quiet_week", 30)
	expect_equal(_due(doctor), "no_call", "and no call home all that time")
	doctor.set_count("moment_no_call", 30)
	doctor.set_count(Life.GRIEF, 75)
	expect_equal(_due(doctor), "grief", "grief that builds")
	Triggered.queued(doctor)
	Triggered.chosen(doctor, "grief", "talk")
	expect_equal(doctor.count(Life.GRIEF), 65, "talking eases it")


func test_the_real_clock_and_the_real_calendar() -> void:
	var doctor := _doctor(9)
	Triggered.hour_override = 3
	expect_equal(_due(doctor), "late_real", "three in the morning where the player is")
	Triggered.hour_override = 12
	doctor.set_count("moment_late_real", 9)
	Triggered.session_override = 130
	expect_equal(_due(doctor), "long_session", "two hours in one sitting")
	Triggered.session_override = 5
	doctor.last_played = "2027-01-01"
	DailyReward.claim(doctor, "2027-01-09")
	expect_equal(_due(doctor), "came_back", "back after a week away")
	var other := _doctor(9)
	other.last_played = "2027-01-01"
	DailyReward.claim(other, "2027-01-03")
	expect_equal(_due(other), "", "two days away is nothing")
	expect_equal(DailyReward.days_between("2027-02-25", "2027-03-04"), 7, "across a month end")


func test_a_colleague_who_isnt_there_doesnt_come() -> void:
	var doctor := _doctor(6)
	_morning(doctor)
	Record.note(doctor, "code", {"n": "Ravi Kumar", "w": "mi", "s": 1}, 6)
	expect_equal(Triggered.due(doctor, func(who: String) -> bool: return who != "grace"), "", "Grace's moment waits for Grace")
	expect_equal(Triggered.due(doctor, func(who: String) -> bool: return who == "grace"), "first_save", "and comes with her")
	doctor.day = 2
	expect_equal(_due(doctor), "", "not in the first days")


func test_the_card_on_the_ward() -> void:
	var doctor := _doctor(10)
	doctor.total_xp = 800
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	var ward := add_node(Ward.new(doctor)) as Ward
	WardFeelings.hold = true
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk" and ward.place == "ward", Autoplay.pick_tones(CAREFUL))
	WardFeelings.hold = false
	# Whoever is on the floor brings their moment.
	var setups := {
		"grace": ["first_save", func() -> void: Record.note(ward.profile, "code", {"n": "Ravi Kumar", "w": "mi", "s": 1}, 10)],
		"iyer": ["first_death", func() -> void: ward.profile.wall.append({"full": "Lata Pawar", "day": 10, "what": "sepsis"})],
		"priya": ["long_session", func() -> void: Triggered.session_override = 130],
		"zoya": ["grief", func() -> void: ward.profile.set_count(Life.GRIEF, 80)],
	}
	var who := ""
	for id: String in setups:
		if ward.present(id):
			who = id
			break
	expect(not who.is_empty(), "somebody with a moment is on the floor")
	if who.is_empty():
		return
	var feelings := ward.feelings
	feelings._breath = 0.0
	feelings._tick_triggered(1.0)
	expect(feelings.moments.is_empty(), "nothing due, nothing comes")
	(setups[who][1] as Callable).call()
	feelings._tick_triggered(1.0)
	expect(feelings.moments.is_empty(), "not the moment the doctor is free")
	feelings._tick_triggered(25.0)
	expect_equal(feelings.moments.size(), 1, "after a little while, %s's moment" % who)
	feelings._open_moment()
	var card := feelings.moment_card()
	expect(card != null, "on a card")
	if card == null:
		return
	expect_equal(card.id, str(setups[who][0]), "the right one")
	card.choose(str(Triggered.moments()[card.id]["choices"][0]["id"]))
	card._on_done()
	expect(feelings.moment_card() == null, "done closes it")
	expect(Triggered.seen(ward.profile, str(setups[who][0])), "remembered")
	expect_equal(ward.profile.count(Triggered.DAY), 10, "and nothing else today")

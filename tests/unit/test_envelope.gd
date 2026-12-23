extends TestCase
## Dr. Iyer's envelope (1.29.0): given on Day 4 with her prediction from the
## first three days, opened the first free day as Chief, and judged against
## what really happened.

const CAREFUL := ["Careful", "Kind", "Honest", "Plain", "Help"]


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Desai"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.set_count("hospital_seed", 777)
	return doctor


## A night's summary: bed at this time (minutes after the day's midnight).
func _night(doctor: PlayerProfile, day: int, bed: int, called: bool = false) -> void:
	Record.note(doctor, "day", {"s": 0, "r": 0, "t": 0, "c": 0, "x": 0, "m": 0, "g": 0, "b": bed, "a": 1, "p": "",
		"n": "", "w": "eat,bed", "h": 70, "v": 0}, day)
	if called:
		Record.note(doctor, "call", {"x": "mum"}, day)


## A doctor who listened, was kind to Grace, had steady hands and went to bed.
func _careful_start(doctor: PlayerProfile) -> void:
	doctor.set_flag("asked_nair_wait")
	doctor.set_flag("asked_leela_symptoms")
	doctor.change_trust("grace", 5)
	doctor.set_flag("op_rohit_done")
	doctor.set_flag("op_rohit_won")
	for day in [1, 2, 3]:
		_night(doctor, day, 22 * 60 + 30, day == 1)


func test_the_book_hangs_together() -> void:
	var directions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_direction.json"))["lines"]
	var seen := {}
	for line: Dictionary in Envelope.every_line():
		var text := str(line["text"])
		expect_equal(str(line["who"]), "iyer", "Dr. Iyer says it all")
		expect(text.split(" ").size() <= 32 and directions.has(text) and not seen.has(text), "short, directed, once: %s" % text)
		seen[text] = true
	expect_equal(seen.size(), 13, "thirteen lines")
	var letter: Dictionary = Envelope.data()["letter"]
	var real: Dictionary = Envelope.data()["real"]
	for part: String in Envelope.PARTS:
		for what: String in letter[part]:
			expect((real[part] as Dictionary).has(what), "%s: what really happened can match '%s'" % [part, what])
	expect_equal((Envelope.data()["open"]["verdict"] as Array).size(), 5, "a verdict for none to all four")
	expect_equal((Envelope.data()["diary"] as Array).size(), 5, "and a diary line for each")
	expect(not JSON.stringify(Envelope.data()).contains("M.K."), "her signature isn't the locker's")


func test_given_on_day_four_and_opened_as_chief() -> void:
	var doctor := _doctor(3)
	expect_equal(Envelope.due(doctor), "", "not before Day 4")
	doctor.day = 4
	expect_equal(Envelope.due(doctor), Envelope.GIVE, "Day 4: the envelope")
	Envelope.done(doctor, Envelope.GIVE)
	expect_equal(doctor.count(Envelope.GIVEN), 4, "given on Day 4")
	doctor.day = 28
	expect_equal(Envelope.due(doctor), "", "sealed until Chief")
	doctor.rank_held = Rank.CHIEF
	expect_equal(Envelope.due(doctor), Envelope.OPEN, "Chief: open it")
	Envelope.done(doctor, Envelope.OPEN)
	expect_equal(Envelope.due(doctor), "", "opened once")
	var late := _doctor(30)
	expect_equal(Envelope.due(late), "", "a career already past it isn't handed one at the end")


func test_the_prediction_reads_the_first_three_days() -> void:
	var careful := _doctor(4)
	_careful_start(careful)
	Envelope.predict(careful)
	expect_equal([Envelope.predicted(careful, "patients"), Envelope.predicted(careful, "nurses"),
		Envelope.predicted(careful, "hands"), Envelope.predicted(careful, "self")], ["listen", "warm", "steady", "cares"],
		"the careful start")
	var hasty := _doctor(4)
	hasty.change_trust("grace", -2)
	hasty.set_flag("op_rohit_done")
	hasty.set_flag("op_rohit_failed")
	for day in [1, 2, 3]:
		_night(hasty, day, 25 * 60 + 30)
	Envelope.predict(hasty)
	expect_equal([Envelope.predicted(hasty, "patients"), Envelope.predicted(hasty, "nurses"),
		Envelope.predicted(hasty, "hands"), Envelope.predicted(hasty, "self")], ["hurry", "cold", "shaky", "forgets"],
		"the hasty start")
	expect(Envelope.letter(hasty).contains("I had to take over"), "the letter says it: %s" % Envelope.letter(hasty))
	expect(not Record.story_flag(Envelope.PREDICTED + "hands_shaky"), "the prediction stays out of the diary")


func test_opened_against_what_really_happened() -> void:
	var doctor := _doctor(4)
	_careful_start(doctor)
	Envelope.done(doctor, Envelope.GIVE)
	doctor.day = 30
	doctor.rank_held = Rank.CHIEF
	doctor.set_count("casualty_seen", 40)
	doctor.set_count("casualty_right", 32)
	doctor.change_trust("grace", 25)
	doctor.change_trust("priya", 25)
	for index in 6:
		Record.note(doctor, "op", {"n": "Hernia", "w": "won" if index < 5 else "failed"}, 10 + index)
	for day in range(16, 30):
		_night(doctor, day, 22 * 60 + 40, day % 5 == 0)
	expect_equal(Envelope.score(doctor), 4, "all four came true")
	var reality := Envelope.reality(doctor)
	expect(reality.contains("40 patients") and reality.contains("32") and reality.contains("5 of your 6"), "with the numbers: %s" % reality)
	expect(reality.contains("22:40") and reality.contains("all four right"), "bed times and the score: %s" % reality)
	var steps := Envelope.steps(doctor, Envelope.OPEN)
	expect_equal(str(steps[1].get("do", "")), "card", "the letter on a card")
	expect_equal(str(steps[1]["text"]), Envelope.letter(doctor), "her letter")
	expect_equal(str(steps[3]["text"]), str(Envelope.data()["open"]["verdict"][4]["text"]), "she says so")
	doctor.change_trust("grace", -60)
	doctor.change_trust("priya", -60)
	expect_equal(Envelope.score(doctor), 3, "the ward went cold: three of four")
	Envelope.done(doctor, Envelope.OPEN)
	expect_equal(doctor.count(Envelope.RIGHT), 3, "kept")
	expect_equal(Envelope.diary_line(doctor, 30), str(Envelope.data()["diary"][3]), "the diary writes it down")


func test_dr_iyer_brings_it_on_the_ward() -> void:
	var doctor := _doctor(4)
	var ward := add_node(Ward.new(doctor)) as Ward
	WardFeelings.hold = true
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk" and ward.place == "ward", Autoplay.pick_tones(CAREFUL))
	WardFeelings.hold = false
	expect(ward.place == "ward" and ward.mode == "walk" and ward.present("iyer"), "Dr. Iyer is on the ward on Day 4")
	if ward.night or ward.place != "ward" or ward.mode != "walk" or not ward.present("iyer"):
		return
	ward.profile.minutes = maxi(ward.profile.minutes, 11 * 60)
	# She finishes whatever she was walking to first.
	WardFeelings.hold = true
	Autoplay.until(ward, func() -> bool: return not ward.is_walking("iyer") and ward.mode == "walk", Autoplay.pick_tones(CAREFUL), null, 60.0)
	WardFeelings.hold = false
	ward.feelings._maybe_side()
	expect_equal(str(ward.feelings.side.get("talk", "")), Envelope.GIVE, "Dr. Iyer comes over with the envelope")
	expect(ward.feelings.talk_finished(Envelope.GIVE), "the talk ends")
	expect_equal(ward.profile.count(Envelope.GIVEN), 4, "given, and the prediction written down")
	expect(not Envelope.predicted(ward.profile, "hands").is_empty(), "with something about the hands")

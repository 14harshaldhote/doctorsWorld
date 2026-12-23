extends TestCase
## The monthly mortality meeting and the families who come back (1.29.0).

const CAREFUL := ["Careful", "Kind", "Honest", "Plain", "Help"]
const PAID := ["neha", "nair", "mum", "dad", "anu", "family", "bose", "maria", "peter", "rubina", "boy"]


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Desai"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.set_count("hospital_seed", 777)
	return doctor


func _death(doctor: PlayerProfile, full: String, day: int, fault: String) -> void:
	doctor.wall.append({"full": full, "age": 64, "day": day, "what": "Sepsis", "fault": fault})
	Record.note(doctor, "death", {"n": full, "w": "Sepsis", "x": fault, "a": 64}, day)


## Plays a meeting through, picking an answer: what Iyer said, in order.
func _meet(doctor: PlayerProfile, answer: int) -> Array:
	var runner := StoryRunner.new(doctor)
	runner.start(Review.steps(doctor))
	var said := []
	for guard in 50:
		var event := runner.next()
		if event["type"] == "end":
			break
		if event["type"] == "line" and str(event.get("speaker", event.get("say", ""))) != "you":
			said.append(str(event.get("text", "")))
		if event["type"] == "choice":
			runner.choose(answer)
	Review.done(doctor)
	return said


func test_the_meeting_book_hangs_together() -> void:
	var directions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_direction.json"))["lines"]
	var seen := {}
	for line: Dictionary in Review.every_line():
		var text := str(line["text"])
		expect(str(line["say"]) == "iyer", "Dr. Iyer runs it")
		expect("{" not in text and text.split(" ").size() <= 24, "short, nothing filled in: %s" % text)
		expect(directions.has(text), "directed: %s" % text)
		expect(not seen.has(text), "said once: %s" % text)
		seen[text] = true
	for fault: String in Fates.FAULTS:
		expect((Review.lines()["framing"][fault] as Array).size() >= 2, "two ways in for %s" % fault)
	for kind: String in ["notice", "thanks", "saved"]:
		var family: Dictionary = Families.data()[kind]
		expect(str(family["from"]) not in PAID and StoryBook.cast().has(str(family["from"])), "%s comes from a colleague" % kind)
		for text: String in family["texts"]:
			expect(text.contains("{name}"), "about the patient: %s" % text)
			expect(text.split(" ").size() <= 45, "a text, not a letter: %s" % text)


func test_the_worst_death_of_the_month_and_when() -> void:
	var doctor := _doctor(30)
	_death(doctor, "Old Case", 1, "you")
	_death(doctor, "Nobody's Case", 20, "nobody")
	_death(doctor, "Lab Case", 22, "lab")
	_death(doctor, "Waited Case", 25, "wait")
	expect(not Review.due(doctor), "not before Day 31")
	doctor.day = 31
	expect(Review.due(doctor), "the first meeting")
	expect_equal(str(Review.worst(doctor)["full"]), "Waited Case", "waiting is worse than a lab error or nobody's fault")
	_death(doctor, "Your Case", 31, "you")
	expect_equal(str(Review.worst(doctor)["full"]), "Your Case", "the doctor's own call is the worst")
	Review.done(doctor)
	expect(not Review.due(doctor), "once a month")
	doctor.day = 35
	doctor.set_count(Review.LAST, 0)
	expect(not Review.due(doctor), "missed by more than a few days, it waits for next month")
	doctor.day = 61
	expect(not Review.due(doctor), "no death this month, no meeting")
	_death(doctor, "Next Month", 50, "team")
	expect(Review.due(doctor), "a death this month: the meeting")


func test_what_iyer_says_depends_on_whose_fault_it_was() -> void:
	var doctor := _doctor(31)
	_death(doctor, "Lata Pawar", 28, "nobody")
	var steps := Review.steps(doctor)
	expect(str(steps[0]["text"]).contains("Lata Pawar"), "the case on the screen: %s" % steps[0]["text"])
	var trust := doctor.trust("iyer")
	var said := _meet(doctor, 0)
	expect(said.has(str(Review.lines()["responses"]["own_nobody"][0]["text"])), "owning nobody's death is vanity")
	expect_equal(doctor.trust("iyer"), trust, "and earns nothing")
	expect_equal(str(Record.last(doctor, "review").get("w", "")), "own", "noted in the record")
	expect(not doctor.has_flag("mm_own"), "the answer is cleared for next month")
	doctor.day = 61
	_death(doctor, "Ramesh Gowda", 55, "you")
	trust = doctor.trust("iyer")
	said = _meet(doctor, 1)
	expect(said.has(str(Review.lines()["responses"]["defend_real"][0]["text"])), "defending your own call is noticed")
	expect(doctor.trust("iyer") < trust, "and costs")
	expect(not said.has(str(Review.lines()["openers"][0]["text"])), "a new opening each month")
	doctor.day = 91
	_death(doctor, "Shanti Rao", 80, "wait")
	said = _meet(doctor, 2)
	expect(said.has(str(Review.lines()["responses"]["system_wait"][0]["text"])), "blaming the system is fair when they waited")


func test_families_come_back() -> void:
	var doctor := _doctor(10)
	Record.note(doctor, "death", {"n": "Your Case", "x": "you"}, 10)
	var notice := 0
	for day in range(11, 30):
		doctor.day = day
		Families.morning(doctor)
		if not Record.of_day(doctor, day, Families.KIND).is_empty():
			notice = day
			break
	expect(notice >= 15 and notice <= 22, "the notice comes days later (%d)" % notice)
	var texts := Families.items(doctor)
	expect_equal(texts.size(), 1, "one text")
	if texts.size() == 1:
		expect(str(texts[0]["text"]).contains("Your Case"), "about the patient: %s" % texts[0]["text"])
		expect_equal(str(texts[0]["chat"]), "malhotra", "from the administrator")
	Families.morning(doctor)
	expect_equal(Record.between(doctor, Families.KIND, 0, 99).size(), 1, "each family once")
	Record.note(doctor, "death", {"n": "Kind Case", "x": "nobody"}, notice)
	Record.note(doctor, "code", {"n": "Saved Man", "s": 1}, notice)
	var kinds := []
	for day in range(notice + 1, notice + 60):
		doctor.day = day
		Families.morning(doctor)
		for entry: Dictionary in Record.of_day(doctor, day, Families.KIND):
			kinds.append(str(entry["w"]))
	expect_equal(kinds, ["thanks", "saved"], "a thank-you anyway, then the wedding card weeks later")
	var days := Record.between(doctor, Families.KIND, 0, 999).map(func(entry: Dictionary) -> int: return int(entry["d"]))
	for index in range(1, days.size()):
		expect(days[index] - days[index - 1] >= int(Review.rule("family_gap", 4)), "never two in a few days")


func test_a_family_that_missed_its_day_doesnt_write_months_later() -> void:
	var doctor := _doctor(60)
	Record.note(doctor, "death", {"n": "Long Ago", "x": "you"}, 10)
	Families.morning(doctor)
	expect(Record.between(doctor, Families.KIND, 0, 99).is_empty(), "too late")


func test_iyer_comes_for_the_meeting_on_the_ward() -> void:
	var doctor := _doctor(31)
	doctor.total_xp = 5000
	_death(doctor, "Lata Pawar", 28, "nobody")
	var ward := add_node(Ward.new(doctor)) as Ward
	WardFeelings.hold = true
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk" and ward.place == "ward", Autoplay.pick_tones(CAREFUL))
	WardFeelings.hold = false
	if ward.night or ward.place != "ward" or ward.mode != "walk":
		return
	ward.profile.minutes = maxi(ward.profile.minutes, 11 * 60)
	ward.feelings._maybe_side()
	expect_equal(str(ward.feelings.side.get("talk", "")), Review.TALK, "Dr. Iyer comes over for the meeting")
	expect(not Review.steps(ward.profile).is_empty(), "with the month's case")

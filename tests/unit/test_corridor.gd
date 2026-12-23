extends TestCase
## Corridor talk (1.29.0): a colleague the doctor walks past says one short
## line about the doctor's day, read from the record, and a few days after
## an answer in the story, whoever heard it brings it up.

const STEP := 1.0 / 30.0
const CAREFUL := ["Careful", "Kind", "Honest", "Plain", "Help"]
## Voices the free voice maker can't make (their new lines wait for credits).
const PAID := ["neha", "nair", "mum", "dad", "anu", "family", "bose", "maria", "peter", "rubina", "boy"]


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Desai"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.set_count("hospital_seed", 777)
	return doctor


## Yesterday's summary as the diary writes it when the day closes.
func _yesterday(doctor: PlayerProfile, fields: Dictionary) -> void:
	var summary := {"s": 0, "r": 0, "t": 0, "c": 0, "x": 0, "m": 0, "g": 0, "b": 22 * 60, "a": 1, "p": "", "n": "",
		"w": "eat,bed", "h": 75, "v": 0}
	summary.merge(fields, true)
	Record.note(doctor, "day", summary, doctor.day - 1)


func test_the_corridor_book_hangs_together() -> void:
	expect("corridor" not in StoryBook.chapter_names(), "corridor talk is a rule book, not a chapter of talks")
	var directions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_direction.json"))["lines"]
	var seen := {}
	for line: Dictionary in Corridor.every_line():
		var who := str(line["say"])
		var text := str(line["text"])
		expect(StoryBook.cast().has(who), "%s is in the cast" % who)
		expect(who not in PAID, "%s's voice is one the free maker makes" % who)
		expect("{" not in text, "recorded once, so nothing filled in: %s" % text)
		expect(text.split(" ").size() <= 24, "short enough to say in passing: %s" % text)
		expect(directions.has(text), "directed: %s" % text)
		expect(not seen.has(text), "said once: %s" % text)
		seen[text] = true
	for reason: String in ["code_saved", "code_lost", "codes_two", "deaths_yesterday", "deaths_many", "no_dinner",
			"hungry_two", "late_bed", "short_sleep", "party", "skipped_party", "called_home", "no_call", "cricket",
			"study", "scroll", "op_good", "op_bad", "casualty_sharp", "casualty_rough", "tests_many", "fell", "spilled",
			"grief", "promoted", "told_plain", "told_jargon"]:
		expect(Corridor.lines(reason).size() >= 2, "%s has lines from more than one colleague" % reason)
	for flag: String in (Corridor.data()["answers"] as Dictionary):
		expect(Corridor.lines(str(Corridor.data()["answers"][flag])).size() == 1, "%s has its colleague's line" % flag)
	for who: String in (Life.rule("staff", {}) as Dictionary).get("chief", []):
		if who not in PAID:
			expect(Corridor.lines("chai_" + who).size() == 1, "chai with %s is remembered" % who)


func test_the_reasons_come_from_the_record() -> void:
	var doctor := _doctor(12)
	_yesterday(doctor, {"x": 1, "a": 0, "b": 25 * 60 + 20, "p": "diwali", "n": "priya", "w": "party,canteen,bed",
		"h": 42, "s": 6, "r": 2})
	Record.note(doctor, "code", {"n": "Ravi Kumar", "w": "mi", "s": 1, "a": 60}, 12)
	Record.note(doctor, "flag", {"w": "lv_priya_no"}, 10)
	var reasons := Corridor.reasons(doctor)
	for reason: String in ["code_saved", "deaths_yesterday", "no_dinner", "late_bed", "short_sleep", "party",
			"chai_priya", "casualty_rough", "refused_priya"]:
		expect(reason in reasons, "%s holds" % reason)
	expect("code_saved" in reasons and reasons.find("code_saved") < reasons.find("no_dinner"),
		"what happened today comes before last night")
	var night := Corridor.reasons(doctor, true)
	expect("deaths_yesterday" in night and "no_dinner" not in night and "party" not in night,
		"on a night shift last night's evening didn't happen")


func test_two_hungry_nights_and_a_week_without_calling() -> void:
	var doctor := _doctor(20)
	for day in range(14, 20):
		doctor.day = day + 1
		_yesterday(doctor, {"a": 0 if day >= 18 else 1, "w": "eat,bed" if day >= 18 else "canteen,bed"})
	doctor.day = 20
	var reasons := Corridor.reasons(doctor)
	expect("hungry_two" in reasons and "no_dinner" not in reasons, "the second night running is its own thing")
	expect("no_call" in reasons, "six evenings without calling home")


func test_a_line_for_whoever_is_near_once_a_career_and_a_few_a_day() -> void:
	var doctor := _doctor(12)
	_yesterday(doctor, {"a": 0})
	expect(Corridor.pick(doctor, []).is_empty(), "nobody near, nothing said")
	var line := Corridor.pick(doctor, ["grace"])
	expect_equal(line.size(), 2, "Grace has something to say")
	if line.size() < 2:
		return
	expect_equal(line[1], "grace", "and it's Grace who says it")
	expect(line[0] in Corridor.lines("no_dinner").map(func(entry: Dictionary) -> String: return str(entry["text"])),
		"about dinner")
	Corridor.said(doctor, line)
	var second := Corridor.pick(doctor, ["grace", "priya"])
	expect(not second.is_empty() and second[0] != line[0], "never the same line twice in a day")
	Corridor.said(doctor, second)
	expect(Corridor.pick(doctor, ["grace", "priya", "tom", "zoya"]).is_empty(), "two a day at most")
	doctor.day = 13
	_yesterday(doctor, {"a": 0})
	for index in 10:
		var next := Corridor.pick(doctor, ["grace"])
		if next.is_empty():
			break
		expect(next[0] != line[0], "a line said once is never said again")
		doctor.day += 1
		_yesterday(doctor, {"a": 0})
	var early := _doctor(2)
	_yesterday(early, {"a": 0})
	expect(Corridor.pick(early, ["grace"]).is_empty(), "the first days are the story's")


func test_a_callback_from_whoever_heard_it() -> void:
	var doctor := _doctor(20)
	Record.note(doctor, "flag", {"w": "pt_grace_left"}, 17)
	_yesterday(doctor, {"a": 0})
	var line := Corridor.pick(doctor, ["grace", "priya"])
	expect_equal(line, [str(Corridor.callbacks()["pt_grace_left"]["text"]), "grace"],
		"three days after leaving her party, Grace brings it up before anything else")
	expect(Corridor.callback(doctor, ["priya"]).is_empty(), "only Grace can say it")
	doctor.day = 30
	expect(Corridor.callback(doctor, ["grace"]).is_empty(), "and only for a few days")


func _ward(day: int) -> Ward:
	var doctor := _doctor(day)
	doctor.total_xp = 800
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	return add_node(Ward.new(doctor)) as Ward


func test_walking_past_a_colleague_on_the_ward() -> void:
	var ward := _ward(10)
	WardFeelings.hold = true
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk" and ward.place == "ward", Autoplay.pick_tones(CAREFUL))
	WardFeelings.hold = false
	_yesterday(ward.profile, {"a": 0, "x": 1})
	var who := ""
	for id: String in Corridor.speakers():
		var rig := ward.rig_for(id)
		if rig != null and rig.visible and not rig.lying:
			who = id
			break
	expect(not who.is_empty(), "someone with a line is on the ward")
	if who.is_empty():
		return
	var rig := ward.rig_for(who)
	ward._toasts.clear()
	ward.player.position = rig.position + Vector3(1.2, 0, 0)
	ward.passing.tick(0.6)
	expect(ward.toasts_waiting().is_empty(), "not in the first minute of walking about")
	ward.passing._free = 100.0
	ward.passing._look_in = 0.0
	ward.player.position = rig.position + Vector3(5.0, 0, 0)
	ward.passing.tick(0.1)
	expect(ward.toasts_waiting().is_empty(), "not from across the ward")
	ward.passing._look_in = 0.0
	ward.player.position = rig.position + Vector3(1.2, 0, 0)
	ward.passing.tick(0.1)
	var waiting := ward.toasts_waiting()
	expect_equal(waiting.size(), 1, "close by, %s says something" % who)
	if waiting.size() == 1:
		expect(str(waiting[0]).begins_with(Life.short_name(who) + ": \""), "in their name: %s" % waiting[0])
	expect_equal(Corridor.said_today(ward.profile), 1, "counted")
	ward.passing._look_in = 0.0
	ward.passing.tick(0.1)
	expect_equal(Corridor.said_today(ward.profile), 1, "and then a long gap before the next")


# --- Trust that opens and shuts doors ------------------------------------------------

func test_trust_lines_are_voiced_and_directed() -> void:
	var directions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_direction.json"))["lines"]
	for line: Dictionary in TrustDoors.every_line():
		expect(str(line["say"]) not in PAID, "%s's voice is one the free maker makes" % line["say"])
		expect(directions.has(str(line["text"])), "directed: %s" % line["text"])
		expect("{" not in str(line["text"]), "recorded once: %s" % line["text"])
	for crisis: String in Crises.IDS:
		expect(((TrustDoors.data()["warn"] as Dictionary).get(crisis, []) as Array).size() >= 2,
			"a heads-up for %s, and another for when it comes round again" % crisis)


func test_a_heads_up_from_someone_who_trusts_you() -> void:
	var doctor := _doctor(10)
	expect_equal(Crises.for_day(doctor, 10), "ramesh", "Day 10 has the two Ramesh Kumars")
	TrustDoors.morning(doctor)
	expect(Record.of_day(doctor, 10, "warn").is_empty(), "nobody trusts a new doctor enough to warn them")
	doctor.change_trust("tom", 40)
	TrustDoors.morning(doctor)
	expect_equal(Record.of_day(doctor, 10, "warn").size(), 1, "Tom does")
	TrustDoors.morning(doctor)
	expect_equal(Record.of_day(doctor, 10, "warn").size(), 1, "once a morning")
	var texts := TrustDoors.items(doctor)
	expect_equal(texts.size(), 1, "it's a text")
	if texts.size() == 1:
		expect_equal(texts[0]["from"], "tom", "from Tom")
		expect("Ramesh Kumar" in str(texts[0]["text"]), "about today's crisis")
	expect(PhoneBook.items(doctor).any(func(item: Dictionary) -> bool: return str(item["id"]) == "warn_10"),
		"and the phone shows it")
	PhoneBook.forget()


func test_hr_wants_a_word_when_two_colleagues_give_up() -> void:
	var doctor := _doctor(12)
	doctor.change_trust("grace", -20)
	TrustDoors.morning(doctor)
	expect(Record.last(doctor, "hr").is_empty(), "one cold colleague isn't a pattern")
	doctor.change_trust("priya", -25)
	TrustDoors.morning(doctor)
	expect(not Record.last(doctor, "hr").is_empty(), "two is")
	doctor.day = 13
	TrustDoors.morning(doctor)
	expect_equal(Record.between(doctor, "hr", 1, 13).size(), 1, "once a career")
	expect(TrustDoors.items(doctor).any(func(item: Dictionary) -> bool: return str(item["from"]) == "malhotra"),
		"Mr. Malhotra texts")


func test_someone_comes_running_to_your_code() -> void:
	var doctor := _doctor(20)
	expect(TrustDoors.code_line(doctor).is_empty(), "nobody, yet")
	doctor.change_trust("priya", 45)
	doctor.change_trust("tom", 30)
	var first := TrustDoors.code_line(doctor)
	expect_equal(first.size(), 2, "someone comes")
	if first.size() == 2:
		expect_equal(first[1], "priya", "the one who trusts you most first")
	var said := {}
	for index in 20:
		doctor.day += 1
		var line := TrustDoors.code_line(doctor)
		if line.is_empty():
			break
		expect(not said.has(line[0]), "never the same words twice")
		said[line[0]] = true
	expect(said.size() >= 3, "Priya and Tom have a few things to say between them")


func test_covering_for_you_and_the_curt_handover() -> void:
	var doctor := _doctor(20)
	expect(TrustDoors.cover_line(doctor, "grace").is_empty(), "Grace doesn't cover for just anyone")
	doctor.change_trust("grace", 40)
	expect(not TrustDoors.cover_line(doctor, "grace").is_empty(), "she covers for someone she trusts")
	doctor.day = 21
	expect(TrustDoors.cover_line(doctor, "grace").is_empty(), "but not every day")
	doctor.day = 24
	expect(not TrustDoors.cover_line(doctor, "grace").is_empty(), "every few days")
	var cold := _doctor(20)
	cold.change_trust("grace", -30)
	expect(TrustDoors.handover(cold, ["priya"]).is_empty(), "Priya has no reason to be curt")
	var curt := TrustDoors.handover(cold, ["grace", "priya"])
	expect(curt.size() == 2 and curt[1] == "grace", "Grace keeps it short")
	cold.day = 21
	expect(TrustDoors.handover(cold, ["grace"]).is_empty(), "every other morning at most")
	cold.day = 22
	var again := TrustDoors.handover(cold, ["grace"])
	expect(again.size() == 2 and again[0] != curt[0], "and never the same words")


func test_a_colleague_who_trusts_you_asks_for_sure() -> void:
	var doctor := _doctor(10)
	var asked_by := {}
	for id: String in Lives.ids():
		doctor.change_trust(Lives.who(id), 40)
	for day in range(9, 60):
		doctor.day = day
		var id := Lives.today(doctor)
		if not id.is_empty():
			asked_by[id] = day
			Lives.asked(doctor, id)
	for id: String in Lives.ids():
		var entry := Lives.arc(id)
		if "junior" in (entry.get("chapters", []) as Array) or "senior" in (entry.get("chapters", []) as Array):
			expect(asked_by.has(id), "%s asks someone who trusts them" % Lives.who(id))

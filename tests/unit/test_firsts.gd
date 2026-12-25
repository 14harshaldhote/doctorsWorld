extends TestCase
## A first every day (1.29.0): something that has never happened in this
## career, one a day, with a colleague who is there; it goes in the diary
## and the casebook counts it.

const CAREFUL := ["Careful", "Kind", "Honest", "Plain", "Help"]
const PAID := ["neha", "nair", "mum", "dad", "anu", "family", "bose", "maria", "peter", "rubina", "boy"]
const EVERYONE := ["grace", "priya", "tom", "iyer", "zoya", "sethi", "khan", "saxena", "malhotra"]


func _doctor(day: int, seed_value: int = 777) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Desai"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.set_count("hospital_seed", seed_value)
	return doctor


func _all_here(_who: String) -> bool:
	return true


## Marks a first as come, the way the card does.
func _come(doctor: PlayerProfile, id: String) -> void:
	Feelings.choose(doctor, id, str(Firsts.card(id)["choices"][0]["id"]), null)
	Firsts.chosen(doctor, id, str(Firsts.card(id)["choices"][0]["id"]))


func test_the_book_hangs_together() -> void:
	var directions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_direction.json"))["lines"]
	expect(Firsts.all().size() >= 48, "a big pool (%d)" % Firsts.all().size())
	var seen := {}
	for line: Dictionary in Firsts.every_line():
		var who := str(line["who"])
		var text := str(line["text"])
		expect(who in EVERYONE and who not in PAID, "%s is on the ward with a free voice" % who)
		expect("{" not in text, "recorded once, nothing filled in: %s" % text)
		expect(text.split(" ").size() <= 32, "short enough to say in one breath or two: %s" % text)
		expect(directions.has(text), "directed: %s" % text)
		expect(not seen.has(text), "said once: %s" % text)
		seen[text] = true
	var diaries := {}
	for id: String in Firsts.all():
		var entry: Dictionary = Firsts.all()[id]
		expect(not Feelings.moments().has(id) and not Triggered.is_triggered(id), "%s doesn't clash with another moment" % id)
		expect((entry.get("choices", []) as Array).size() == 2, "%s has two things to do" % id)
		expect(str(entry["line"]["say"]) == str(entry["who"]), "%s is said by whoever is in it" % id)
		for choice: Dictionary in entry["choices"]:
			expect(str(choice["line"]["say"]) == str(entry["who"]), "%s: the answer comes from the same person" % id)
			expect(not str(choice.get("after", "")).is_empty(), "%s: something happens after" % id)
		expect(str(entry.get("place", "ward")) in ["ward", "casualty"], "%s happens somewhere real" % id)
		expect(str(entry.get("need", "")) in ["", "dry"], "%s needs a real kind of day" % id)
		var diary := str(entry.get("diary", ""))
		expect(not diary.is_empty() and not diaries.has(diary), "%s has its own diary sentence" % id)
		diaries[diary] = true
		expect(Feelings.moment(id) == entry, "%s plays on the moment card" % id)
		var lower := JSON.stringify(entry).to_lower()
		expect(not lower.contains("harshal") and not lower.contains("asha") and not lower.contains("bed 6"),
			"no real or sample names, and bed 6 is left alone")


func test_one_a_day_in_an_order_each_career_shuffles() -> void:
	var doctor := _doctor(3)
	expect_equal(Firsts.due(doctor, _all_here, {"place": "ward"}), "", "not in the first three days")
	doctor.day = 12
	var first := Firsts.due(doctor, _all_here, {"place": "ward"})
	expect(not first.is_empty(), "something new on Day 12")
	expect_equal(Firsts.due(doctor, _all_here, {"place": "ward"}), first, "the same one until it comes")
	Firsts.queued(doctor)
	expect_equal(Firsts.due(doctor, _all_here, {"place": "ward"}), "", "one a day")
	_come(doctor, first)
	doctor.day = 13
	var second := Firsts.due(doctor, _all_here, {"place": "ward"})
	expect(not second.is_empty() and second != first, "the next day, another, never the same one")
	expect(Firsts.order(_doctor(20, 777)) == Firsts.order(doctor), "a career keeps its order")
	expect(Firsts.order(_doctor(20, 31337)) != Firsts.order(doctor), "another career meets them differently")
	expect_equal(Firsts.tally(doctor), [1, Firsts.all().size()], "the casebook counts the ones that came")


func test_it_waits_for_its_colleague_its_place_and_its_day() -> void:
	var doctor := _doctor(40)
	var only_grace := func(who: String) -> bool: return who == "grace"
	var id := Firsts.due(doctor, only_grace, {"place": "ward"})
	expect(not id.is_empty() and str(Firsts.card(id)["who"]) == "grace", "with only Grace on the floor, one of hers")
	expect_equal(Firsts.due(doctor, func(_who: String) -> bool: return false, {"place": "ward"}), "",
		"nobody on the floor, nothing")
	var everywhere := {}
	for day in range(4, 120):
		doctor.day = day
		var found := Firsts.due(doctor, _all_here, {"place": "casualty", "rain": true})
		if found.is_empty():
			continue
		var entry := Firsts.card(found)
		expect(str(entry.get("place", "casualty")) == "casualty", "%s: only where it can happen" % found)
		expect(str(entry.get("need", "")) != "dry", "%s: not on a monsoon day" % found)
		expect(day >= int(entry.get("from_day", 0)), "%s: not before its day" % found)
		expect(PhoneBook.holds(doctor, str(entry.get("when", ""))), "%s: only when it fits the career" % found)
		everywhere[found] = true
		_come(doctor, found)
	expect(not everywhere.has("nursing_school") and not everywhere.has("med_rep"), "an intern isn't asked to lecture or courted by reps")
	var chief := _doctor(60)
	chief.rank_held = 3
	var met := {}
	for day in range(60, 200):
		chief.day = day
		var found := Firsts.due(chief, _all_here, {"place": "ward"})
		if not found.is_empty():
			met[found] = true
			_come(chief, found)
	expect(met.has("nursing_school"), "a senior doctor is asked to lecture")
	expect(not met.has("wedding_band"), "the wedding band only marches into casualty")


func test_it_goes_in_the_diary_and_eases_a_little() -> void:
	var doctor := _doctor(15)
	doctor.set_count(Life.GRIEF, 40)
	Feelings.choose(doctor, "curd_rice", "eat", null)
	Firsts.chosen(doctor, "curd_rice", "eat")
	expect(doctor.count(Life.GRIEF) < 40, "Dr. Iyer's curd rice eases grief a little")
	expect(doctor.trust("iyer") > 50, "and she likes that you ate it")
	var line := Firsts.diary_line(doctor, 15)
	expect_equal(line, str(Firsts.card("curd_rice")["diary"]), "the diary knows")
	var page := Diary.compose(doctor, 15, {"s": 0, "r": 0, "t": 0, "c": 0, "x": 0, "m": 0, "g": 0, "b": 22 * 60, "a": 1,
		"p": "", "n": "", "w": "eat,bed", "h": 75, "v": 0})
	expect(page.contains(line), "the day's page tells it: %s" % page)
	var rows := Diary.casebook(doctor)
	var found := false
	for row: Array in rows:
		if str(row[0]) == "Firsts":
			found = str(row[1]) == "1 of %d" % Firsts.all().size()
	expect(found, "the casebook counts firsts")


func test_a_first_comes_on_the_ward() -> void:
	var doctor := _doctor(14)
	doctor.total_xp = 900
	var ward := add_node(Ward.new(doctor)) as Ward
	WardFeelings.hold = true
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk" and ward.place == "ward", Autoplay.pick_tones(CAREFUL))
	WardFeelings.hold = false
	var feelings := ward.feelings
	feelings._breath = 0.0
	feelings._tick_triggered(1.0)
	expect(feelings.moments.is_empty(), "not the moment the doctor is free")
	feelings._tick_triggered(25.0)
	expect(feelings.moments.is_empty(), "a first waits a little longer than a moment")
	feelings._tick_triggered(25.0)
	expect_equal(feelings.moments.size(), 1, "then something new")
	if feelings.moments.is_empty():
		return
	var id := str(feelings.moments[0]["moment"])
	expect(Firsts.is_first(id), "a first: %s" % id)
	expect(ward.present(str(Firsts.card(id)["who"])), "with its colleague on the floor")
	feelings._open_moment()
	var card := feelings.moment_card()
	expect(card != null and card.id == id, "on a card")
	if card == null:
		return
	card.choose(str(Firsts.card(id)["choices"][1]["id"]))
	card._on_done()
	expect(feelings.moment_card() == null, "done closes it")
	expect(Firsts.seen(ward.profile, id), "it has come, and won't again")
	expect_equal(Record.of_day(ward.profile, 14, Firsts.KIND).size(), 1, "the record keeps it")
	feelings._tick_triggered(60.0)
	expect(feelings.moments.is_empty(), "one a day")


## Somebody who goes straight from one thing to the next has a few free
## seconds in a whole day, and still meets people.
func test_a_player_in_a_hurry_meets_somebody_too() -> void:
	var doctor := _doctor(16)
	doctor.total_xp = 1200
	doctor.set_count("hospital_seed", 5)
	var ward := add_node(Ward.new(doctor)) as Ward
	var how := Autoplay.pick_tones(CAREFUL)
	expect(Autoplay.until(ward, func() -> bool: return ward.feelings.moment_card() != null, how), "a card, without a minute's rest")
	var card := ward.feelings.moment_card()
	if card == null:
		return
	expect(Firsts.is_first(card.id) or Triggered.is_triggered(card.id) or Moods.is_act(card.id), "one of the small ones: %s" % card.id)
	expect(ward.feelings._breath < 1.0, "the next one waits its turn")
	var going := ward.feelings._on_the_way
	card.choose(str((card.entry["choices"] as Array)[0]["id"]))
	card._on_done()
	if going:
		expect_equal(ward.mode, "approach", "stopped on the way, the doctor walks on")


func test_nobody_stops_a_doctor_on_the_way_or_in_shock() -> void:
	var doctor := _doctor(14)
	doctor.total_xp = 900
	var ward := add_node(Ward.new(doctor)) as Ward
	WardFeelings.hold = true
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk" and ward.place == "ward", Autoplay.pick_tones(CAREFUL))
	WardFeelings.hold = false
	ward.heading = "cubicle"
	ward.feelings._tick_triggered(90.0)
	expect(ward.feelings.moments.is_empty(), "not now")
	ward.heading = ""
	ward.senses.shock(0.9)
	ward.feelings._tick_triggered(2.0)
	expect(ward.feelings.moments.is_empty(), "nor straight after something terrible")
	ward.senses.stress = 0.0
	ward.feelings._tick_triggered(2.0)
	expect_equal(ward.feelings.moments.size(), 1, "but as soon as they're free")


func test_a_stroll_goes_on_after_a_card() -> void:
	var doctor := _doctor(14)
	doctor.total_xp = 900
	var ward := add_node(Ward.new(doctor)) as Ward
	WardFeelings.hold = true
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk" and ward.place == "ward", Autoplay.pick_tones(CAREFUL))
	WardFeelings.hold = false
	ward.feelings._breath = 60.0
	var end := Vector3(-7.4, 0, -0.9) if ward.player.position.x > 0.0 else Vector3(8.4, 0, 1.6)
	ward._send("you", end, Ward.WALK_SPEED)
	var card: MomentCard = null
	for frame in 300:
		ward.update(1.0 / 30.0)
		card = ward.feelings.moment_card()
		if card != null:
			break
	expect(card != null, "somebody stops them")
	if card == null:
		return
	expect(not ward.is_walking("you"), "they stand still for it")
	card.choose(str((card.entry["choices"] as Array)[0]["id"]))
	card._on_done()
	expect(ward.is_walking("you"), "and walk on")
	for frame in 900:
		if not ward.is_walking("you"):
			break
		ward.update(1.0 / 30.0)
	expect(ward.player.position.distance_to(end) < 1.2, "to where they were going")

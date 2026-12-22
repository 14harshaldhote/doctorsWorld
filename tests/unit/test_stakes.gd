extends TestCase
## Something to lose (1.30.0): the meters drift back to the middle, a meter
## low two mornings sends its bill, the board votes every thirty days, a
## wrong call leaves marks, the City Times prints a front page, and the
## hospital's small secrets (the intercom, the generator, Varun's transfer
## and his call) come once each, when they are due.

const PAID := ["neha", "nair", "mum", "dad", "anu", "family", "bose", "maria", "peter", "rubina", "boy",
	"aarav", "leela", "relative_a", "relative_b", "relative_c"]
const STORY_FLAGS := ["op_rohit_done", "op_rohit_won", "promoted", "beds_saved", "rider_treated", "jump_9",
	"op_raju_won", "jump_14", "op_gomes_won", "jump_19", "op_kurup_won", "candour_together", "jump_24",
	"strike_backed", "sinha_together", "hos_iyer"]


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Desai"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[Rank.CHIEF]) + 400
	doctor.rank_held = Rank.CHIEF
	for flag: String in STORY_FLAGS:
		doctor.set_flag(flag)
	Standing.start(doctor)
	return doctor


## Puts the meters at these values.
func _meters(doctor: PlayerProfile, values: Dictionary) -> void:
	for meter: String in values:
		Standing.change(doctor, {meter: int(values[meter]) - Standing.value(doctor, meter)})


## Every spoken line under a story item: [who, text].
func _lines(item: Variant, found: Array) -> Array:
	if item is Dictionary:
		var step: Dictionary = item
		if step.has("say") and str(step["say"]) != "you":
			found.append([str(step["say"]), str(step.get("text", ""))])
		for value: Variant in step.values():
			_lines(value, found)
	elif item is Array:
		for value: Variant in item:
			_lines(value, found)
	return found


# --- The meters ----------------------------------------------------------------------

func test_favours_and_grudges_drift_back_to_the_middle() -> void:
	var doctor := _doctor(40)
	_meters(doctor, {"staff": 85, "money": 30, "public": Standing.MIDDLE})
	Standing.settle(doctor, 40)
	expect_equal(Standing.value(doctor, "staff"), 83, "thirty above the middle slips two")
	expect_equal(Standing.value(doctor, "money"), 31, "well below climbs one on an even morning")
	expect_equal(Standing.value(doctor, "public"), Standing.MIDDLE, "the middle stays put")
	Standing.settle(doctor, 41)
	expect_equal(Standing.value(doctor, "money"), 31, "and rests on an odd one")
	for day in range(42, 140):
		Standing.settle(doctor, day)
	expect_equal(Standing.value(doctor, "staff"), Standing.MIDDLE, "a favour wears off in the end")
	expect_equal(Standing.value(doctor, "money"), Standing.MIDDLE - 10, "a grudge eases, but never by itself to the middle")


func test_a_meter_low_two_mornings_sends_its_bill_once_in_ten_days() -> void:
	var doctor := _doctor(40)
	_meters(doctor, {"staff": 30})
	expect_equal(Standing.charge(doctor, 40), "", "one low morning is a warning")
	expect_equal(Standing.charge(doctor, 41), "staff", "the second is a bill")
	expect_equal(Standing.price_today(doctor, 41), "strike", "the nurses at the gate")
	expect_equal(Standing.price_today(doctor, 42), "", "for a day")
	for day in range(42, 51):
		expect_equal(Standing.charge(doctor, day), "", "Day %d: not again within ten days" % day)
	expect_equal(Standing.charge(doctor, 51), "staff", "ten days on, the same bill again")
	expect_equal(doctor.count("prices_staff"), 2)
	var poor := _doctor(40)
	_meters(poor, {"staff": 30, "money": 20})
	Standing.charge(poor, 40)
	expect_equal(Standing.charge(poor, 41), "money", "the lowest meter sends its bill first")
	expect_equal(Standing.price_today(poor, 41), "shut")
	_meters(poor, {"staff": 60})
	expect_equal(Standing.charge(poor, 42), "", "a meter back up sends nothing")


func test_a_low_meter_puts_its_price_on_the_chiefs_day() -> void:
	var boardroom: Dictionary = StoryBook.chapter(Stakes.CHAPTER)
	for price: String in ["strike", "shut"]:
		var meter := "staff" if price == "strike" else "money"
		var doctor := _doctor(40)
		_meters(doctor, {meter: 20})
		ChiefDays.prepare(doctor, 40)
		doctor.day = 41
		ChiefDays.prepare(doctor, 41)
		expect_equal(Standing.price_today(doctor, 41), price, "%s low two mornings" % meter)
		expect(doctor.has_flag("price_" + price))
		var beats := ChiefDays.beats(doctor, 41)
		var found := beats.filter(func(beat: Dictionary) -> bool: return str(beat.get("talk", "")) == "price_" + price)
		expect_equal(found.size(), 1, "the %s comes to the desk" % price)
		expect(boardroom.has("price_" + price), "price_%s is written" % price)
		if not found.is_empty():
			expect(str(found[0].get("page", "")).length() > 10, "with a page")
		if price == "shut":
			expect(Marks.active(doctor, "ward_shut", 41) and Marks.active(doctor, "ward_shut", 47), "a ward shut for a week")
			expect(not Marks.active(doctor, "ward_shut", 48))
	var crowd := _doctor(40)
	_meters(crowd, {"public": 20})
	ChiefDays.prepare(crowd, 40)
	crowd.day = 41
	ChiefDays.prepare(crowd, 41)
	expect_equal(Standing.price_today(crowd, 41), "tv")
	expect_equal(Crises.for_day(crowd, 41), "crowd", "the town's bill is a crowd at the door")


func test_a_second_strike_never_comes_silent() -> void:
	var doctor := _doctor(41)
	for price: String in ["price_strike", "price_shut"]:
		var heard := {}
		for visit in 6:
			doctor.day = 41 + visit * 11
			var runner := StoryRunner.new(doctor)
			runner.start(StoryBook.conversation(Stakes.CHAPTER, price))
			var said := 0
			var event := runner.next()
			while event.get("type", "") == "line":
				said += 1
				var text := str(event.get("text", ""))
				expect(not heard.has(text) or visit >= 3, "%s visit %d: %s said once" % [price, visit + 1, text])
				heard[text] = true
				event = runner.next()
			expect_equal(str(event.get("type", "")), "choice", "%s visit %d asks" % [price, visit + 1])
			expect(said > 0, "%s visit %d: somebody speaks before the choice" % [price, visit + 1])


# --- The board's vote ----------------------------------------------------------------

func test_the_board_votes_every_thirty_days_and_can_put_you_out() -> void:
	var doctor := _doctor(58)
	expect(Standing.is_vote_day(doctor, 58) and Standing.is_vote_day(doctor, 88), "every thirty days")
	expect(not Standing.is_vote_day(doctor, 63) and not Standing.is_vote_day(doctor, 57))
	expect_equal(Standing.vote(doctor, 58), "kept", "nothing low: kept")
	_meters(doctor, {"staff": 30})
	expect_equal(Standing.vote(doctor, 88), "close", "one low: by one vote")
	_meters(doctor, {"money": 30})
	doctor.day = 118
	expect_equal(Standing.vote(doctor, 118), "out", "two low: out")
	expect(Standing.out(doctor, 118) and Standing.out(doctor, 125))
	expect_equal(Standing.title(doctor), Rank.title(Rank.CHIEF - 1), "Head of Department again")
	expect(not Standing.is_vote_day(doctor, 123), "no vote for ten days")
	expect(not ChiefDays.reports_today(doctor, 123), "and Dr. Bhatt takes the report")
	expect(Standing.is_vote_day(doctor, 128), "then a vote at the next report")
	expect_equal(Standing.vote(doctor, 128), "still_out")
	expect(not Standing.is_vote_day(doctor, 133))
	_meters(doctor, {"staff": 60, "money": 60})
	expect_equal(Standing.vote(doctor, 138), "back", "numbers up: back in the chair")
	expect(not Standing.out(doctor, 139))
	doctor.day = 139
	expect_equal(Standing.title(doctor), Rank.title(Rank.CHIEF))
	expect_equal(doctor.count("comebacks"), 1)
	var votes := doctor.record.filter(func(entry: Dictionary) -> bool: return str(entry.get("k", "")) == "vote")
	expect_equal(votes.size(), 5, "each vote is in the record")


func test_after_three_votes_out_the_board_gives_in() -> void:
	var doctor := _doctor(58)
	_meters(doctor, {"staff": 20, "money": 20})
	expect_equal(Standing.vote(doctor, 58), "out")
	expect_equal(Standing.vote(doctor, 68), "still_out")
	expect_equal(Standing.vote(doctor, 78), "still_out")
	expect_equal(Standing.vote(doctor, 88), "mercy", "the board has had enough of Dr. Bhatt")
	expect(not Standing.out(doctor, 89))


func test_the_vote_day_report_is_the_vote_and_says_the_result_once() -> void:
	var doctor := _doctor(58)
	var beats := ChiefDays.beats(doctor, 58)
	var vote := beats.filter(func(beat: Dictionary) -> bool: return str(beat.get("talk", "")) == "board_vote")
	expect_equal(vote.size(), 1, "the report is a vote")
	expect(ChiefDays.day_line(doctor, 58).contains("votes"))
	ChiefDays.before_beat(doctor, vote[0])
	expect(doctor.has_flag("board_vote_kept") and not doctor.has_flag("board_vote_again"))
	_meters(doctor, {"staff": 30})
	doctor.day = 88
	ChiefDays.before_beat(doctor, vote[0])
	expect(doctor.has_flag("board_vote_close") and not doctor.has_flag("board_vote_kept"), "only today's result")
	# Every result, every time, opens with somebody speaking.
	for result: String in Standing.VOTES:
		for visit in 4:
			doctor.day = 200 + visit * 30 + Standing.VOTES.find(result) * 200
			for each: String in Standing.VOTES:
				doctor.set_flag("board_vote_" + each, each == result)
			doctor.set_flag("board_vote_again", result in ["back", "mercy", "still_out"])
			var runner := StoryRunner.new(doctor)
			runner.start(StoryBook.conversation(Stakes.CHAPTER, "board_vote"))
			var said := 0
			var event := runner.next()
			while event.get("type", "") == "line":
				said += 1
				event = runner.next()
			expect(said >= 2, "%s, vote %d: the board says why (%d lines)" % [result, visit + 1, said])
			if result == "out":
				expect_equal(str(event.get("type", "")), "choice", "out, vote %d: the doctor answers" % [visit + 1])


func test_the_acting_chief_decides_while_you_are_out() -> void:
	var doctor := _doctor(58)
	_meters(doctor, {"staff": 20, "money": 20})
	Standing.vote(doctor, 58)
	var list: Array = StoryBook.chapter("stakes")["acting"]
	expect(list.size() >= 10, "a decision a morning for ten days")
	expect(str(Standing.acting(doctor, 59)["text"]).contains("fountain"), "the fountain first, as the board remembers")
	var seen := {}
	for day in range(59, 69):
		var decision := Standing.acting(doctor, day)
		expect(not seen.has(decision["text"]), "Day %d: a new decision" % day)
		seen[decision["text"]] = true
		for meter: String in (decision["standing"] as Dictionary):
			expect(meter in Standing.METERS, "%s is a meter" % meter)
	var beats := ChiefDays.beats(doctor, 60)
	expect(beats.filter(func(beat: Dictionary) -> bool: return str(beat.get("talk", "")).begins_with("hc_")).is_empty(),
		"no hard call while Dr. Bhatt has the chair")
	expect(ChiefDays.teaser(doctor, 60).contains("Dr. Bhatt"), "and the evening before says so")


# --- Marks ---------------------------------------------------------------------------

func test_a_wrong_call_leaves_a_mark_for_days() -> void:
	for crisis: String in Crises.IDS:
		var id := Marks.for_crisis(crisis)
		expect(not Marks.mark(id).is_empty(), "%s leaves a real mark (%s)" % [crisis, id])
	var doctor := _doctor(40)
	Marks.crisis_wrong(doctor, "power_cut")
	var days := int(Marks.mark("theatre_shut")["days"])
	expect(not Marks.active(doctor, "theatre_shut", 40), "from tomorrow")
	for day in range(41, 41 + days):
		expect(Marks.active(doctor, "theatre_shut", day), "Day %d marked" % day)
	expect(not Marks.active(doctor, "theatre_shut", 41 + days), "and then gone")
	expect_equal(Marks.morning(doctor, 41).size(), 1, "the morning after says so")
	expect(Marks.morning(doctor, 42).is_empty(), "once")
	var money := Standing.value(doctor, "money")
	Marks.cost(doctor, 41)
	expect_equal(Standing.value(doctor, "money"), money - 1, "and each morning of it costs the money")
	var intern := PlayerProfile.new()
	intern.name = "Kiran Desai"
	intern.day = 12
	Marks.crisis_wrong(intern, "power_cut")
	Marks.cost(intern, 13)
	expect(not Standing.started(intern), "before the Chief's chair, a mark costs no standing")
	expect(not Marks.diary_line(intern, 13).is_empty(), "but the diary keeps it")


# --- The City Times ------------------------------------------------------------------

func test_the_paper_prints_a_front_page_and_never_the_same_one_twice() -> void:
	var doctor := _doctor(28)
	expect_equal(Headline.today(doctor, 28), "", "no paper before the Chief's days")
	var printed := {}
	var pages := 0
	for day in range(29, 400):
		doctor.day = day
		var page := Headline.today(doctor, day)
		expect_equal(Headline.today(doctor, day), page, "Day %d: one front page a day" % day)
		if page.is_empty():
			continue
		pages += 1
		expect(not printed.has(page), "Day %d: printed once: %s" % [day, page])
		expect(not page.contains("{"), "filled in: %s" % page)
		printed[page] = true
	expect(pages >= 30, "a month of front pages at the least (%d)" % pages)


func test_the_paper_leads_with_the_biggest_news() -> void:
	var doctor := _doctor(58)
	_meters(doctor, {"staff": 20, "money": 20})
	Standing.vote(doctor, 58)
	doctor.day = 59
	var page := Headline.today(doctor, 59)
	expect(Headline.pools()["vote_out"].has(page), "a vote out is the front page: %s" % page)
	var strike := _doctor(40)
	_meters(strike, {"staff": 20})
	Standing.charge(strike, 40)
	Standing.charge(strike, 41)
	strike.day = 41
	expect(Headline.pools()["price_strike"].has(Headline.today(strike, 41)), "a strike is the front page")


# --- The hospital's secrets ----------------------------------------------------------

func test_each_secret_comes_once_when_it_is_due() -> void:
	var intern := _doctor(20)
	intern.rank_held = Rank.SURGEON
	expect("stakes_transfer" in Stakes.due(intern, false), "Varun's transfer on a ward day")
	expect(Stakes.due(intern, true).is_empty(), "never at night")
	Stakes.done(intern, "stakes_transfer")
	expect(not "stakes_transfer" in Stakes.due(intern, false), "once")
	var chief := _doctor(44)
	expect(not "stakes_varun_call" in Stakes.due(chief, false))
	chief.day = 45
	expect("stakes_varun_call" in Stakes.due(chief, false), "Varun calls back from Day 45")
	var thursday := 28 + 3
	while thursday < 42:
		thursday += 7
	var generator := _doctor(thursday)
	for week in 3:
		var day := thursday + week * 7
		generator.day = day
		expect(not Stakes.thursday(generator, day).is_empty(), "the generator fails on Thursday %d" % day)
		Stakes.thursday(generator, day)
	expect_equal(generator.count("gen_thursdays"), 3, "counted once a Thursday")
	expect("stakes_generator" in Stakes.due(generator, false), "Priya follows her nose on the third")
	expect(Stakes.thursday(generator, thursday + 1).is_empty(), "only on Thursdays")
	for talk: String in Stakes.TALKS:
		expect(not StoryBook.conversation(Stakes.CHAPTER, talk).is_empty(), "%s is written" % talk)


func test_the_office_leaks_until_the_intercom_is_found() -> void:
	var doctor := _doctor(40)
	var flag := str((ChiefDays.CALL_FLAGS.values()[0] as Array)[0])
	expect(not Stakes.quote(flag).is_empty(), "the paper can quote %s" % flag)
	var leaked := 0
	for day in range(40, 80):
		Record.note(doctor, "flag", {"w": flag}, day)
		var leak := Stakes.leak(doctor, day)
		if not leak.is_empty():
			leaked += 1
			expect_equal(leak, flag)
	expect(leaked > 8 and leaked < 32, "about every other hard call leaks (%d of 40)" % leaked)
	doctor.set_count(Stakes.DONE["stakes_intercom"], 80)
	for day in range(80, 120):
		Record.note(doctor, "flag", {"w": flag}, day)
		expect(Stakes.leak(doctor, day).is_empty(), "Day %d: the intercom is fixed" % day)


## Varun has a word the morning after, about what the doctor chose: one
## text for each story, whichever answer it was.
func test_varun_answers_every_answer() -> void:
	var choices := {"stakes_transfer": ["fx_called", "fx_noted", "fx_posted"],
		"stakes_varun_call": ["vc_owned", "vc_blamed", "vc_thanked", "vc_sundays"]}
	var heard := {}
	for talk: String in choices:
		for flag: String in choices[talk]:
			var doctor := _doctor(50)
			doctor.set_count(Stakes.DONE[talk], 50)
			doctor.set_flag(flag)
			if flag == "vc_sundays":
				doctor.set_flag("vc_owned")
			var texts := Stakes.items(doctor, 1, 60)
			expect_equal(texts.size(), 1, "%s: one text" % flag)
			heard[JSON.stringify(texts)] = true
	expect_equal(heard.size(), 7, "all different")


# --- The hospital opens up ----------------------------------------------------------

func test_the_hospital_opens_up_as_you_rise() -> void:
	var intern := PlayerProfile.new()
	intern.day = 2
	var all := HospitalPlaces.all(intern)
	expect_equal(all.size(), HospitalPlaces.BASE.size() + HospitalPlaces.LATER.size(), "every place is on the plan")
	expect_equal(all.filter(func(place: Array) -> bool: return bool(place[7])).size(), HospitalPlaces.BASE.size(),
		"an intern has the run of eight")
	for place: Array in all:
		var box := Rect2(float(place[3]), float(place[4]), float(place[5]), float(place[6]))
		expect(Rect2(0, 0, 100, 100).encloses(box), "%s is on the plan" % place[0])
		for other: Array in all:
			if other[0] != place[0]:
				expect(not box.intersects(Rect2(float(other[3]), float(other[4]), float(other[5]), float(other[6]))),
					"%s and %s don't overlap" % [place[0], other[0]])
		if not bool(place[7]):
			expect_equal(str(place[1]), HospitalPlaces.LOCKED, "a locked place keeps its name to itself")
	var chief := _doctor(45)
	expect(HospitalPlaces.all(chief).all(func(place: Array) -> bool: return bool(place[7])), "a Chief has every key")
	var diesel := HospitalPlaces.words(chief, "old_wing")
	var light := HospitalPlaces.words(chief, "chief")
	chief.set_count(Stakes.DONE["stakes_generator"], 45)
	chief.set_count(Stakes.DONE["stakes_intercom"], 45)
	expect(diesel.contains("diesel") and not HospitalPlaces.words(chief, "old_wing").contains("diesel"), "the diesel goes with the secret")
	expect(light.contains("red light") and HospitalPlaces.words(chief, "chief").contains("off"), "and the intercom light")
	var phone := PhonePanel.new(chief)
	add_node(phone)
	phone._show("maps")
	for place: Array in HospitalPlaces.all(chief):
		expect(phone.find_child("Place_" + str(place[0]), true, false) != null, "%s is listed" % place[1])


# --- Lines ---------------------------------------------------------------------------

func test_every_new_line_is_free_voiced_directed_and_said_once() -> void:
	var directions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_direction.json"))["lines"]
	var seen := {}
	for line: Array in _lines(StoryBook.chapter(Stakes.CHAPTER), []):
		var text := str(line[1])
		expect(str(line[0]) not in PAID, "%s has a free voice" % line[0])
		expect(directions.has(text), "directed: %s" % text)
		expect(not seen.has(text), "once: %s" % text)
		seen[text] = true
	var written := {}
	for text: String in Headline.every_line() + Marks.every_line() + Stakes.every_line() + HospitalPlaces.every_line():
		expect(not written.has(text), "written once: %s" % text)
		written[text] = true
		for bad: String in ["Asha", "arshal"]:
			expect(not text.contains(bad), "no %s: %s" % [bad, text])

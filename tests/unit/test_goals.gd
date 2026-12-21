extends TestCase
## Monthly goals (1.33.0): the Chief picks one at the month's first morning,
## the month counts it, and the next month's first morning settles it.


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.gender = "man"
	doctor.day = day
	doctor.created = true
	doctor.opening_seen = true
	doctor.name_checked = true
	doctor.rank_held = Rank.CHIEF
	doctor.set_count("hospital_seed", 4242)
	Standing.start(doctor)
	return doctor


## The morning of a day, as the ward runs it (the meters' own moves left out).
func _morning(doctor: PlayerProfile, day: int) -> void:
	doctor.day = day
	Goals.before_morning(doctor)
	Rival.begin_day(doctor)
	Goals.begin_day(doctor)


func _pick(doctor: PlayerProfile, tone: String) -> Array[String]:
	var runner := StoryRunner.new(doctor)
	runner.start(Goals.steps(doctor))
	var said: Array[String] = []
	for step in 300:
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


func test_the_first_chief_month_with_goals_asks_for_one_at_morning_rounds() -> void:
	var doctor := _doctor(Goals.first_day())
	_morning(doctor, Goals.first_day())
	expect(Goals.picking_today(doctor, doctor.day), "Day %d is a pick day" % doctor.day)
	var beats := ChiefDays.beats(doctor, doctor.day)
	expect_equal(str(beats[0]["talk"]), Goals.TALK, "the morning talk ends with the pick")
	var offered := Goals.offered(doctor, doctor.day)
	expect_equal(offered.size(), 3, "three goals offered")
	var unique := {}
	for id: String in offered:
		unique[id] = true
	expect_equal(unique.size(), 3, "three different goals")
	var cast := StoryBook.cast()
	var actions: Array = Ward.ACTIONS + StoryPlayer.GENERIC
	var problems := StoryRunner.validate(Goals.steps(doctor), cast, actions, "goal_morning")
	expect(problems.is_empty(), "\n".join(problems))
	var said := _pick(doctor, str(Goals.goal(str(offered[0]))["tone"]))
	expect(str(Goals.goal(str(offered[0]))["picked"]["text"]) in said, "Dr. Iyer answers the pick")
	expect_equal(Goals.current(doctor), str(offered[0]), "the pick is this month's goal")
	expect(not Goals.picking_today(doctor, doctor.day), "and nothing more to pick today")
	doctor.day += 1
	expect(not Goals.picking_today(doctor, doctor.day), "the pick is only on the month's first day")
	expect_equal(str(ChiefDays.beats(doctor, doctor.day)[0]["talk"]), "rounds_morning", "an ordinary morning after")


func test_need_puts_the_hospital_first() -> void:
	var doctor := _doctor(Goals.first_day())
	Standing.change(doctor, {"money": -30, "staff": -30})
	var offered := Goals.offered(doctor, doctor.day)
	expect("cath_lab" in offered, "low money offers the cath lab")
	expect("nurses" in offered, "low staff offers the nurses")
	Record.note(doctor, Goals.KIND, {"w": "cath_lab", "x": "made", "b": 28}, 37)
	expect(not "cath_lab" in Goals.offered(doctor, doctor.day), "never last month's goal again straight away")


func test_seven_quiet_days_make_the_goal_and_the_paper() -> void:
	var start := Goals.first_day()
	var doctor := _doctor(start)
	_morning(doctor, start)
	doctor.set_flag(Goals.PICK + "quiet_week")
	expect_equal(Goals.current(doctor), "quiet_week", "picked")
	var public_before := Standing.value(doctor, "public")
	# One death on the second day (somebody's fault), then nothing.
	Record.note(doctor, "death", {"n": "Ravi Shah", "w": "Stroke", "x": "wait"}, start + 1)
	Record.note(doctor, "death", {"n": "Leela Iyer", "w": "Old age", "x": "nobody"}, start + 3)
	for day in range(start + 1, Goals.month_end(start) + 1):
		_morning(doctor, day)
	expect_equal(doctor.count("goal_best"), 7, "seven quiet days in a row (an unpreventable death doesn't break it)")
	expect(Goals.line(doctor).begins_with("Goal: nobody lost · best run 7 of 7"), Goals.line(doctor))
	_morning(doctor, Goals.month_end(start) + 1)
	var kept := Record.last(doctor, Goals.KIND)
	expect_equal(str(kept.get("x", "")), "made", "made")
	expect_equal(doctor.count(Goals.MADE), 1, "counted")
	expect(Standing.value(doctor, "public") > public_before, "the town notices")
	expect_equal(Goals.headline(doctor, doctor.day), ["goal_quiet_week"], "a front page of its own")
	var page := Headline.today(doctor, doctor.day)
	expect(page in (Goals.data()["headlines"]["goal_quiet_week"] as Array), "printed: " + page)
	expect(not Goals.diary_line(doctor, doctor.day).is_empty(), "the diary has it")
	expect(Goals.picking_today(doctor, doctor.day), "and a new month asks again")
	var said := _pick(doctor, str(Goals.goal(str(Goals.offered(doctor, doctor.day)[0]))["tone"]))
	expect(str(Goals.goal("quiet_week")["made"]["text"]) in said, "Dr. Iyer says how last month went")


func test_one_operation_lost_misses_a_clean_month() -> void:
	var start := Goals.first_day()
	var doctor := _doctor(start)
	_morning(doctor, start)
	doctor.set_flag(Goals.PICK + "theatre")
	expect_equal(Goals.current(doctor), "theatre", "picked")
	for day in range(start, start + 7):
		Record.note(doctor, "op", {"n": "Hernia repair", "w": "won", "p": "sim"}, day)
	Record.note(doctor, "op", {"n": "Spleen", "w": "failed", "p": "Ashok Pillai"}, start + 8)
	doctor.day = start + 8
	expect(Goals.line(doctor).contains("one lost"), Goals.line(doctor))
	_morning(doctor, Goals.month_end(start) + 1)
	expect_equal(str(Record.last(doctor, Goals.KIND).get("x", "")), "missed", "one loss is enough")
	expect_equal(doctor.count(Goals.MISSED), 1, "counted as missed")
	expect_equal(Goals.headline(doctor, doctor.day), ["goal_missed"], "the paper's shrug")


func test_counted_goals_count_from_the_pick() -> void:
	var start := Goals.first_day()
	var doctor := _doctor(start)
	doctor.set_count("codes_saved", 5)
	doctor.set_count(Life.CALLS, 9)
	_morning(doctor, start)
	doctor.set_flag(Goals.PICK + "home")
	expect_equal(Goals.current(doctor), "home", "picked")
	expect_equal(Goals.progress(doctor, "home"), 0, "calls before the month don't count")
	for call in 4:
		doctor.add_count(Life.CALLS, 1)
	_morning(doctor, Goals.month_end(start) + 1)
	expect_equal(str(Record.last(doctor, Goals.KIND).get("x", "")), "made", "four calls home")
	# No goal picked: nothing settled.
	var idle := _doctor(start)
	_morning(idle, start)
	_morning(idle, Goals.month_end(start) + 1)
	expect(Record.last(idle, Goals.KIND).is_empty(), "no pick, no verdict")


func test_no_goals_before_the_chief_months() -> void:
	var doctor := _doctor(30)
	_morning(doctor, 30)
	expect(not Goals.picking_today(doctor, 30), "the casebook week has no goals")
	expect_equal(Goals.line(doctor), "", "nor a goal line")

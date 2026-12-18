extends TestCase
## Drills that come from the career (1.32): the week's worst case reviewed
## with Dr. Iyer before every seventh day, Zoya's six lessons from Day 18,
## and the plastic patient that is never quite as it was left.

const STEP := 1.0 / 30.0


func _profile(day: int) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.name = "Kiran Rao"
	profile.created = true
	profile.day = day
	profile.total_xp = 900
	for flag in ["met_iyer", "day1_iyer", "lab_welcome", "training_done", "op_rohit_done", "op_rohit_won"]:
		profile.set_flag(flag)
	return profile


## A remembered patient: the plan is an index into the condition's plans.
func _case(day: int, condition: String, outcome: String, right: bool, first: String = "Sunil") -> Dictionary:
	var plans: Array = Conditions.get_condition(condition).get("plans", [])
	var plan := -1
	for index in plans.size():
		if bool((plans[index] as Dictionary).get("right", false)) == right:
			plan = index
			break
	return {"id": "d%d_%s" % [day, first], "day": day, "first": first, "last": "Patil", "full": first + " Patil",
		"community": "marathi", "sex": "m", "home": "Satara", "age": 54, "look": 3, "voice": "", "personality": "",
		"job": "", "condition": condition, "outcome": outcome, "back": 0, "plan": plan}


func _card(lab: SkillsLab) -> DrillCard:
	for frame in 150:
		if lab.drill_card != null:
			break
		lab.update(STEP)
	return lab.drill_card


## Answers every step of the crisis on show, right or wrong.
func _answer_all(lab: SkillsLab, right: bool) -> void:
	var task := lab.view.task as CrisisTask
	var guard := 10
	while task != null and not task.finished and guard > 0:
		guard -= 1
		var step := task.current()
		var answer := str(CrisisTask.right_answer(step))
		if not right:
			for option: Dictionary in step.get("options", []):
				if str(option["id"]) != answer:
					answer = str(option["id"])
					break
		task.choose(answer)
		task.confirm()
	for frame in 150:
		if lab.view == null or lab.view.result_open():
			break
		lab.update(STEP)


func test_the_week_brings_a_review_a_lesson_or_a_station() -> void:
	var profile := _profile(15)
	expect_equal(str(Drills.planned(profile, 15).get("kind", "")), "station", "a good week: the station as usual")
	profile.patients = [_case(12, "asthma", "back", false)]
	var plan := Drills.planned(profile, 15)
	expect_equal(str(plan.get("kind", "")), "review", "a wrong plan this week: the case comes back before Day 15")
	expect_equal(str(plan.get("trainer", "")), "iyer", "with Dr. Iyer")
	expect_equal(str((plan.get("case", {}) as Dictionary).get("condition", "")), "asthma", "the asthma case")
	expect_equal(str(Drills.planned(profile, 16).get("kind", "")), "station", "only every seventh day")
	expect_equal(str(Drills.planned(profile, 22).get("kind", "")), "station", "and only that week's cases")
	profile.patients = [_case(12, "asthma", "better", true)]
	expect_equal(str(Drills.planned(profile, 15).get("kind", "")), "station", "a right plan is never reviewed")
	var lessons: Array[String] = []
	for day in range(1, 200):
		var lesson := Drills.lesson_before(day)
		if not lesson.is_empty():
			lessons.append(lesson)
			expect(day >= Drills.TEACH_FROM, "no lesson before Zoya has been here a few days (Day %d)" % day)
			var taught := Drills.planned(profile, day)
			expect(str(taught.get("kind", "")) == "teach" and str(taught.get("trainer", "")) == "zoya",
				"Day %d: Zoya's lesson" % day)
	expect_equal(lessons.size(), Lessons.ids().size(), "each lesson once")
	expect_equal(lessons, Array(Lessons.ids(), TYPE_STRING, "", null), "in order")
	profile.patients = []
	expect(Drills.planned(profile, 36).is_empty(), "after Day 28 a good week brings no drill")
	profile.patients = [_case(33, "heart_attack", "worse", false)]
	expect_equal(str(Drills.planned(profile, 36).get("kind", "")), "review", "and a bad one still does, for the whole career")


func test_the_worst_case_of_the_week_comes_back() -> void:
	var profile := _profile(22)
	profile.patients = [_case(14, "dka", "died", false, "Amit"), _case(15, "asthma", "worse", false, "Bala"),
		_case(17, "renal_colic", "harmed", false, "Chetan"), _case(18, "malaria", "back", false, "Dev"),
		_case(19, "pneumonia", "died", true, "Eshan"), _case(20, "gastro", "fine", false, "Farid")]
	expect_equal(str(Drills.worst_case(profile, 22).get("first", "")), "Chetan",
		"harm beats a return, a turn for the worse and luck; a week ago is too long ago")
	profile.patients.append(_case(21, "stroke", "died", false, "Gopal"))
	expect_equal(str(Drills.worst_case(profile, 22).get("first", "")), "Gopal", "a death after a wrong plan beats them all")
	expect(not Drills.wrong_plan(_case(19, "pneumonia", "died", true)), "a death after the right plan isn't the doctor's mistake")
	var old := _case(12, "asthma", "back", false)
	old.erase("plan")
	profile.patients = [old]
	expect(Drills.worst_case(profile, 15).is_empty(), "a record older than plans being kept is never reviewed")


func test_the_plan_and_a_death_stay_on_the_record() -> void:
	var raw := [_case(12, "asthma", "died", false), _case(13, "malaria", "back", false, "Ravi")]
	var cleaned := ShiftDay.clean_patients(raw)
	expect_equal(cleaned.size(), 2, "a death is kept on the record")
	expect_equal(int((cleaned[0] as Dictionary).get("plan", -9)), int(raw[0]["plan"]), "with the plan chosen")
	expect(ShiftDay.past(_profile_with(cleaned), 14).size() == 1, "and the dead never walk back in")
	var odd: Dictionary = raw[1].duplicate()
	odd["plan"] = "two"
	expect_equal(int((ShiftDay.clean_patients([odd])[0] as Dictionary).get("plan", -9)), -1, "a plan that isn't a number is dropped")


func _profile_with(patients: Array) -> PlayerProfile:
	var profile := _profile(14)
	profile.patients = patients
	return profile


func test_every_illness_can_be_reviewed_from_its_own_facts() -> void:
	for id: String in Conditions.ids():
		var condition := Conditions.get_condition(id)
		var made := Crises.build(CaseReview.ID, SeededRandom.new(7), "easy", {"case": _case(12, id, "back", false)})
		var steps: Array = made.get("steps", [])
		expect(steps.size() >= 2, "%s: at least what it was and the plan" % id)
		for step: Dictionary in steps:
			var texts := {}
			for option: Dictionary in step.get("options", []):
				texts[str(option["text"])] = true
			expect_equal(texts.size(), (step.get("options", []) as Array).size(), "%s: no answer twice in %s" % [id, step["id"]])
			expect((step.get("options", []) as Array).size() == 4, "%s: four answers in %s" % [id, step["id"]])
		var what: Dictionary = steps[0]
		var right_text := ""
		for option: Dictionary in what["options"]:
			if str(option["id"]) == str(what["answer"]):
				right_text = str(option["text"])
		expect_equal(right_text, str(condition.get("name", "")), "%s: the answer is its name" % id)
		var plan: Dictionary = steps[steps.size() - 1]
		var index := int(str(plan["answer"]).trim_prefix("p"))
		expect(bool((condition["plans"][index] as Dictionary).get("right", false)), "%s: the right plan is the answer" % id)
		if steps.size() == 3:
			var test := str((steps[1] as Dictionary)["answer"])
			expect((condition.get("results", {}) as Dictionary).has(test), "%s: the test answer shows something" % id)
		expect(not CaseReview.outcome_text(_case(12, id, "back", false)).is_empty(), "%s: the card says what happened" % id)


func test_every_lesson_is_whole_and_zoya_has_a_line_for_each_moment() -> void:
	var lines: Dictionary = Crises.lines()
	for id: String in Lessons.ids():
		var made := Crises.build(Lessons.crisis_id(id), SeededRandom.new(3), "easy")
		expect_equal(str(made.get("actor", "")), "zoya", "%s: Zoya asks" % id)
		var steps: Array = made.get("steps", [])
		expect_equal(steps.size(), 2, "%s: two questions" % id)
		for step: Dictionary in steps:
			var ids := (step["options"] as Array).map(func(o: Dictionary) -> String: return str(o["id"]))
			expect(str(step["answer"]) in ids, "%s: the answer is one of the options" % id)
			expect(not str(step.get("why", "")).is_empty(), "%s: with a reason" % id)
		var said: Dictionary = lines.get(Lessons.crisis_id(id), {})
		for key: String in ["brief_easy", "s1_right", "s1_wrong", "s1_hint", "s2_hint", "end_all", "end_some", "end_none"]:
			expect(str((said.get(key, {}) as Dictionary).get("say", "")) == "zoya", "%s: Zoya's %s" % [id, key])
	var review: Dictionary = lines.get(CaseReview.ID, {})
	for key: String in ["brief_easy", "what_right", "what_wrong", "what_hint", "test_right", "test_wrong", "test_hint",
			"plan_hint", "end_all", "end_some", "end_none"]:
		expect(str((review.get(key, {}) as Dictionary).get("say", "")) == "iyer", "review: Dr. Iyer's %s" % key)
	for key: String in ["brief", "right", "end_all", "end_some", "end_none"]:
		expect(((lines.get("_again", {}) as Dictionary).get("zoya", {}) as Dictionary).has(key), "Zoya's short %s" % key)


func test_the_new_lines_are_said_nowhere_else() -> void:
	var lines: Dictionary = Crises.lines()
	var ours := {}
	for group: String in lines:
		if group == CaseReview.ID or Lessons.is_lesson(group):
			for key: String in lines[group]:
				var text := str((lines[group][key] as Dictionary).get("text", ""))
				expect(not ours.has(text), "said once: %s" % text)
				ours[text] = true
	for group: String in lines:
		if group == CaseReview.ID or Lessons.is_lesson(group) or not lines[group] is Dictionary:
			continue
		for key: String in lines[group]:
			var entry: Variant = lines[group][key]
			if entry is Dictionary:
				expect(not ours.has(str((entry as Dictionary).get("text", ""))), "not in another crisis: %s" % key)
	for file in DirAccess.get_files_at("res://story"):
		if not file.ends_with(".json") or file == "crisis_lines.json":
			continue
		var found: Array[String] = []
		_said_in(JSON.parse_string(FileAccess.get_file_as_string("res://story/" + file)), found)
		for text in found:
			expect(not ours.has(text), "not in %s: %s" % [file, text])


func _said_in(item: Variant, found: Array[String]) -> void:
	if item is Dictionary:
		if (item as Dictionary).has("say") and (item as Dictionary).has("text"):
			found.append(str(item["text"]))
		for value: Variant in (item as Dictionary).values():
			_said_in(value, found)
	elif item is Array:
		for value: Variant in item:
			_said_in(value, found)


func test_a_review_in_the_lab() -> void:
	var profile := _profile(15)
	profile.patients = [_case(12, "asthma", "back", false)]
	var plan := Drills.planned(profile, 15)
	var lab := add_node(SkillsLab.new(profile, str(plan["station"]), plan)) as SkillsLab
	expect_equal(lab.drill_kind(), "review", "the lab knows it's a review")
	var card := _card(lab)
	expect(card != null, "the card comes up")
	if card == null:
		return
	expect_equal((card.find_child("Headline", true, false) as Label).text, "Case review", "called a case review")
	expect(card.fact_label.text.contains("Mr. Patil") and card.fact_label.text.contains("came back"),
		"the card shows the case and what happened: %s" % card.fact_label.text)
	expect_equal(card.line, 0, "nothing read aloud on the card: the review speaks once it opens")
	var before := profile.total_xp
	card.start_button.pressed.emit()
	expect(lab.view is CrisisView, "the review opens as a puzzle")
	expect_equal(lab.view.trainer, "iyer", "run by Dr. Iyer")
	_answer_all(lab, true)
	var task := lab.view.task as CrisisTask
	expect(task.finished and task.stars() == 3, "every answer right: three stars")
	expect(profile.total_xp - before == Drills.xp(profile.rank(), 3, false), "free XP, with the stars")
	expect(not profile.has_flag(Drills.FLAG), "and it counts as done")
	expect(not Record.of_day(profile, 15, "drill").is_empty(), "the record keeps it")
	lab.view.done_pressed.emit()


func test_teaching_zoya_at_the_plastic_patient() -> void:
	var profile := _profile(18)
	var plan := Drills.planned(profile, 18)
	var lab := add_node(SkillsLab.new(profile, str(plan["station"]), plan)) as SkillsLab
	expect(lab.rig_for("zoya") != null, "Zoya is in the lab")
	var card := _card(lab)
	expect(card != null and (card.find_child("Headline", true, false) as Label).text.begins_with("Teaching Zoya"),
		"the card says what she wants to learn")
	if card == null:
		return
	card.start_button.pressed.emit()
	expect(lab.view is CrisisView and lab.view.trainer == "zoya", "she asks the questions")
	_answer_all(lab, false)
	expect(profile.has_flag(Lessons.flag_for("airway", false)), "taught badly, and it's remembered")
	expect(not profile.has_flag(Lessons.flag_for("airway", true)), "not as taught well")
	var page := Diary.write(profile, 18)
	var line := str((Lessons.lesson("airway")["diary"] as Dictionary)["badly"])
	expect(page.contains(line.left(30)), "that night's diary remembers the lesson: %s" % page)


func test_the_plastic_patient_is_never_quite_as_it_was_left() -> void:
	var odd_days := (Lessons.book().get("oddities", {}) as Dictionary).keys()
	expect(odd_days.size() >= 6, "several odd mornings")
	var profile := _profile(19)
	var lab := add_node(SkillsLab.new(profile, Drills.before_day(19))) as SkillsLab
	var card := _card(lab)
	expect(card != null and card.find_child("Oddity", true, false) != null, "Day 19: the card notices something")
	expect((lab.station_for("monitor") as Node).has_node("Oddity"), "and it's there on the bed")
	var plain := add_node(SkillsLab.new(_profile(20), Drills.before_day(20))) as SkillsLab
	var plain_card := _card(plain)
	expect(plain_card != null and plain_card.find_child("Oddity", true, false) == null, "most mornings it's just a plastic patient")
	for text: Variant in (Lessons.book().get("oddities", {}) as Dictionary).values():
		expect(not str(text).to_lower().contains("zoya"), "it never says who: %s" % text)

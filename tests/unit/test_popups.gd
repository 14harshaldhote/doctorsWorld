extends TestCase
## Fewer pop-ups, and fewer of the same ones: casualty's routine news folds
## into one message, a full casualty is mentioned once a day, a silly moment
## or a breather is seen once in a career, and a tip is put up once.


func _profile(day: int = 20) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.name = "Kiran Rao"
	profile.gender = "woman"
	profile.day = day
	profile.created = true
	profile.opening_seen = true
	return profile


func test_routine_news_about_several_patients_is_one_message() -> void:
	expect_equal(Ward.notice_text("result", ["Mr. Baig"], "Mr. Baig's x-ray is back."), "Mr. Baig's x-ray is back.",
		"one patient: the message as it came")
	expect_equal(Ward.notice_text("result", ["Mr. Baig", "Ms. Rao"], "x"), "Results back for Mr. Baig and Ms. Rao.", "two")
	expect_equal(Ward.notice_text("worse", ["Mr. Baig", "Ms. Rao", "Mrs. Iyer"], "x"),
		"Mr. Baig, Ms. Rao and Mrs. Iyer look worse.", "three")
	expect_equal(Ward.notice_text("arrived", ["Mr. Baig", "Ms. Rao"], "x"), "New in casualty: Mr. Baig and Ms. Rao.", "arrivals")


func test_a_full_casualty_is_put_several_ways() -> void:
	var lines: Array = Feelings.rule("diverted_lines", [])
	expect(lines.size() >= 5, "a handful of ways to say it")
	var seen := {}
	for line: String in lines:
		expect(not seen.has(line), "no two the same")
		seen[line] = true


func test_a_silly_moment_or_breather_is_seen_once_in_a_career() -> void:
	var profile := _profile(20)
	var silly: String = Feelings.sillies().keys()[0]
	var lift: String = Feelings.lifts().keys()[0]
	expect(Feelings.seen_extras(profile, 20).is_empty(), "nothing seen yet")
	Feelings.mark_extra(profile, silly)
	Feelings.mark_extra(profile, lift)
	expect(Feelings.seen_extras(profile, 20).is_empty(), "the same day played over may show them again")
	var later := Feelings.seen_extras(profile, 21)
	expect(later.has(silly) and later.has(lift), "a later day treats both as used")
	var used := later.duplicate()
	var rng := SeededRandom.new(7)
	for guard in 50:
		var id := Feelings.pick_silly(rng, 21, used)
		if id.is_empty():
			break
		expect(id != silly, "the seen one is never picked again")
		used[id] = true


func test_the_director_starts_a_day_knowing_what_was_seen() -> void:
	var profile := _profile(20)
	var silly: String = Feelings.sillies().keys()[0]
	Feelings.mark_extra(profile, silly)
	profile.day = 21
	var sim := ShiftDay.make(profile, 21, 8 * 60)
	expect(sim != null and sim.director.used.has(silly), "yesterday's silly moment is already used today")


func test_a_tip_is_put_up_in_the_morning_once() -> void:
	var profile := _profile(10)
	var who := "iyer"
	var mornings := 0
	for night in 12:
		var finished := 10 + night
		Life.had_chai(profile, who, finished)
		profile.day = finished + 1
		if not Life.morning_tip(profile).is_empty():
			mornings += 1
	var tips: Array = (Life.rule("tips", {}) as Dictionary).get(who, [])
	expect(mornings >= 1 and mornings <= tips.size(), "each of Dr. Iyer's tips at most once: %d mornings" % mornings)


func test_the_missed_patient_handover_is_put_different_ways() -> void:
	var seen := {}
	for day in range(10, 60):
		seen[Fates.handover_line(day)] = true
	expect(seen.size() >= 3, "several ways over fifty days: %d" % seen.size())

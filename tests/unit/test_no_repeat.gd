extends TestCase
## Nobody in the story says the same thing twice: a line heard on an earlier
## day is skipped (unless it is an instruction marked "again"), a pool of
## fresh lines gives one new line a visit and then goes quiet, and the
## evening and the Chief's days don't rerun what has been had.


func _profile(day: int = 40) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.name = "Kiran Rao"
	profile.gender = "woman"
	profile.day = day
	profile.created = true
	profile.opening_seen = true
	return profile


## The lines a runner says through steps, picking the first reply each time.
func _said(profile: PlayerProfile, steps: Array) -> Array:
	var runner := StoryRunner.new(profile)
	runner.start(steps)
	var lines := []
	for guard in 200:
		var event := runner.next()
		match str(event["type"]):
			"line":
				if str(event["speaker"]) != "you":
					lines.append(str(event["text"]))
			"choice":
				runner.choose(0)
			"end":
				break
	return lines


func test_a_line_heard_on_an_earlier_day_is_not_said_again() -> void:
	var profile := _profile(40)
	var steps := [{"say": "iyer", "text": "Morning."}, {"say": "iyer", "text": "Rota first.", "again": true}]
	expect_equal(_said(profile, steps), ["Morning.", "Rota first."], "the first time, every line")
	expect_equal(_said(profile, steps), ["Morning.", "Rota first."], "the same day starting over hears them again")
	profile.day = 41
	expect_equal(_said(profile, steps), ["Rota first."], "the next day only the instruction marked again")


func test_a_pool_gives_one_fresh_line_a_visit_then_goes_quiet() -> void:
	var profile := _profile(40)
	var steps := [{"one_of": [[{"say": "iyer", "text": "One."}], [{"say": "iyer", "text": "Two."}],
		[{"say": "iyer", "text": "Three."}]]}]
	var heard := []
	for day in range(40, 45):
		profile.day = day
		heard.append(_said(profile, steps))
	expect_equal(heard, [["One."], ["Two."], ["Three."], [], []], "each visit a new one, then nothing")


func test_has_news_knows_when_a_talk_has_nothing_new() -> void:
	var profile := _profile(40)
	var steps := [{"say": "grace", "text": "Wash your hands."}, {"choose": [
		{"tone": "Yes", "text": "Yes, Sister.", "then": [{"say": "grace", "text": "Good."}]},
		{"tone": "No", "text": "No.", "then": [{"say": "grace", "text": "Hm."}]}]}]
	expect(StoryRunner.has_news(profile, steps), "a talk never heard has news")
	_said(profile, steps)
	profile.day = 41
	expect(StoryRunner.has_news(profile, steps), "the reply not picked is still news")
	_said(profile, steps[1]["choose"][1]["then"])
	profile.day = 42
	expect(not StoryRunner.has_news(profile, steps), "everything heard: nothing new")


func test_what_was_said_is_saved_and_read_back_safely() -> void:
	var profile := _profile(40)
	_said(profile, [{"say": "iyer", "text": "Saved."}])
	var back := PlayerProfile.from_dict(JSON.parse_string(JSON.stringify(profile.to_dict())))
	back.day = 41
	expect(back.said_before("iyer", "Saved."), "kept across a save")
	expect(not back.said_before("iyer", "Never said."), "and nothing else")
	var broken := PlayerProfile.from_dict({"said": {"x": 3, "0123456789ab": "nine", "abcdefabcdef": 4}})
	expect_equal(broken.said, {"abcdefabcdef": 4}, "junk in a save is dropped")


func test_every_pool_in_the_story_is_valid_and_its_variants_differ() -> void:
	var found := 0
	for chapter_name in StoryBook.chapter_names():
		var book := StoryBook.chapter(chapter_name)
		for id: String in book:
			var pools := []
			_pools(book[id], pools)
			for pool: Array in pools:
				found += 1
				var openings := {}
				for variant: Variant in pool:
					expect(typeof(variant) == TYPE_ARRAY and not (variant as Array).is_empty(),
						"%s.%s: a variant is a list of steps" % [chapter_name, id])
					var first := ""
					for step: Variant in variant:
						if typeof(step) == TYPE_DICTIONARY and (step as Dictionary).has("say"):
							first = "%s|%s" % [step["say"], step["text"]]
							break
					expect(not first.is_empty(), "%s.%s: every variant opens with a line" % [chapter_name, id])
					expect(not openings.has(first), "%s.%s: two variants open the same way: %s" % [chapter_name, id, first])
					openings[first] = true
	expect(found >= 20, "the Chief's busiest scenes have pools of fresh lines (%d)" % found)


func _pools(item: Variant, out: Array) -> void:
	if item is Array:
		for step: Variant in item:
			_pools(step, out)
	elif item is Dictionary:
		if (item as Dictionary).has("one_of"):
			out.append(item["one_of"])
		for key: String in item:
			if item[key] is Array or item[key] is Dictionary:
				_pools(item[key], out)


func test_every_generated_hard_call_comes_once_before_any_comes_back() -> void:
	var profile := _profile(39)
	var first := ChiefDays._last_written_call() + 1
	var seen := {}
	for day in range(first, first + ChiefDays.ROUNDS_CALLS.size()):
		var call := ChiefDays.call_for(profile, day)
		expect(not seen.has(call), "Day %d brings %s again before every call has come" % [day, call])
		seen[call] = true
	expect_equal(seen.size(), ChiefDays.ROUNDS_CALLS.size(), "all of them, once each")
	var last := {}
	for day in range(first, first + 80):
		var call := ChiefDays.call_for(profile, day)
		if last.has(call):
			expect(day - int(last[call]) >= ChiefDays.CALL_GAP, "%s came back after %d days" % [call, day - int(last[call])])
		last[call] = day


func test_chai_chats_and_calls_home_are_never_rerun() -> void:
	var profile := _profile(12)
	var chats: Array = (Life.rule("chai", {}) as Dictionary).get("priya", [])
	expect(chats.size() >= 2, "Priya has chats")
	var had := []
	for step in chats.size() + 1:
		var id := Life.chai_talk(profile, "priya")
		if id.is_empty():
			break
		expect(id not in had, "chat %s twice" % id)
		had.append(id)
		_said(profile, StoryBook.conversation("evenings", id))
		for option: Variant in _choices(StoryBook.conversation("evenings", id)):
			_said(profile, (option as Dictionary).get("then", []))
		Life.had_chai(profile, "priya", profile.day)
		profile.day += 1
	expect_equal(had.size(), chats.size(), "every chat once")
	expect_equal(Life.chai_talk(profile, "priya"), "", "then nothing new to sit down for")
	var calls := []
	for step in 12:
		var entry := Life.call_for(profile, profile.day)
		if entry.is_empty():
			break
		var id := str(entry["id"])
		expect(id not in calls, "call home %s twice" % id)
		calls.append(id)
		var steps := StoryBook.conversation("evenings", id)
		_said(profile, steps)
		for option: Variant in _choices(steps):
			_said(profile, (option as Dictionary).get("then", []))
		Life.called_home(profile, profile.day)
		profile.day += 1
	expect(calls.size() >= 5, "the ordinary calls home all come (%d)" % calls.size())
	expect(Life.call_for(profile, profile.day).is_empty(), "and none comes round again")


func _choices(steps: Variant) -> Array:
	var found := []
	if steps is Array:
		for step: Variant in steps:
			found.append_array(_choices(step))
	elif steps is Dictionary:
		if (steps as Dictionary).has("choose"):
			found.append_array(steps["choose"])
		for key: String in steps:
			if key != "choose" and (steps[key] is Array or steps[key] is Dictionary):
				found.append_array(_choices(steps[key]))
	return found


func test_mani_never_says_the_same_hello_twice() -> void:
	var profile := _profile(5)
	var said := {}
	for step in 12:
		var hello := Life.mani_line(profile, profile.day)
		if hello.is_empty():
			break
		expect(not said.has(hello["text"]), "Mani said %s twice" % hello["text"])
		said[hello["text"]] = true
		_said(profile, [hello])
		profile.day += 1
	expect(said.size() >= 4, "every hello once")
	expect(Life.mani_line(profile, profile.day).is_empty(), "then he just waves")


func test_a_daily_rota_and_triage_tell_their_brief_and_ending_afresh_then_use_short_calls() -> void:
	var profile := PlayerProfile.new()
	var cases: Dictionary = StoryBook.chapter("cases")
	var briefs: Array[String] = []
	for day in range(40, 46):
		profile.day = day
		briefs.append(RotaTask.new("chief_rota", 3, "extreme", profile).coach)
	var written: Dictionary = cases["chief_rota"]["brief"]
	expect_equal(str(briefs.slice(0, 4)), str([str(written["extreme"]), str(written["extreme~2"]), str(written["extreme~3"]),
		str(written["extreme~4"])]), "each telling once, in order")
	expect_equal(briefs[4], str(cases["chief_rota"]["again"]["brief"]), "then the short call-out")
	expect_equal(briefs[5], briefs[4], "which may come back")
	profile.day = 40
	expect_equal(RotaTask.new("chief_rota", 3, "extreme", profile).coach, str(written["extreme"]),
		"replaying a day hears that day's telling again")
	expect_equal(RotaTask.new("chief_rota", 3, "extreme").coach, str(written["extreme"]), "practice: the first telling")
	for case_id: String in ["chief_rota", "outbreak_rota", "chief_triage", "festival_triage"]:
		var case: Dictionary = cases[case_id]
		var again: Dictionary = case.get("again", {})
		expect(again.has("brief"), "%s has a short brief" % case_id)
		var endings: Dictionary = case.get("signed", case.get("sent", {}))
		for key: String in endings:
			if not "~" in key:
				expect(again.has(key), "%s has a short '%s' ending" % [case_id, key])
				expect(Crises.tellings(endings, key).size() >= 2, "%s.%s has a second telling" % [case_id, key])
		for level: String in ["easy", "hard", "extreme"]:
			expect(Crises.tellings(case["brief"], level).size() >= 2, "%s's %s brief has a second telling" % [case_id, level])

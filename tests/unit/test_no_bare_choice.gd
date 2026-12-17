extends TestCase
## A choice never comes on screen with nothing said before it. A talk that
## comes round again (a hard call, the board's report) has a short call-out
## for when its story lines have all been heard, and a talk that would open
## with nothing new (a chai chat, a call home, Mum's visit) isn't started.


func _profile(day: int = 40) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.name = "Kiran Rao"
	profile.gender = "woman"
	profile.day = day
	profile.created = true
	profile.opening_seen = true
	return profile


## Plays steps, picking the first reply each time. Returns how many lines
## (not the player's own) came before each choice, in order, and every line.
func _play(profile: PlayerProfile, steps: Array) -> Dictionary:
	var runner := StoryRunner.new(profile)
	runner.start(steps)
	var before := []
	var lines := []
	var since := 0
	for guard in 300:
		var event := runner.next()
		match str(event["type"]):
			"line":
				if str(event["speaker"]) != "you":
					since += 1
					lines.append(str(event["text"]))
			"choice":
				before.append(since)
				since = 0
				runner.choose(0)
			"end":
				break
	return {"before": before, "lines": lines}


func _choice() -> Dictionary:
	return {"choose": [{"tone": "Yes", "text": "Yes."}, {"tone": "No", "text": "No."}]}


func test_quiet_speaks_only_when_nothing_new_was_said() -> void:
	var profile := _profile(40)
	var steps := [{"one_of": [[{"say": "iyer", "text": "First."}], [{"say": "iyer", "text": "Second."}]]},
		{"quiet": [{"say": "iyer", "text": "You know this one.", "again": true}]}, _choice()]
	var heard := []
	for day in range(40, 44):
		profile.day = day
		heard.append(_play(profile, steps)["lines"])
	expect_equal(heard, [["First."], ["Second."], ["You know this one."], ["You know this one."]],
		"the story lines first, then the call-out every time")


func test_a_pool_falls_back_on_its_else() -> void:
	var profile := _profile(40)
	var steps := [{"one_of": [[{"say": "rajan", "text": "One."}], [{"say": "rajan", "text": "Two."}]],
		"else": [{"say": "rajan", "text": "The usual.", "again": true}]}, _choice()]
	var heard := []
	for day in range(40, 44):
		profile.day = day
		heard.append(_play(profile, steps)["lines"])
	expect_equal(heard, [["One."], ["Two."], ["The usual."], ["The usual."]], "each variant, then the else")


func test_quiet_and_else_lines_are_never_news() -> void:
	var profile := _profile(40)
	var steps := [{"quiet": [{"say": "iyer", "text": "Again.", "again": true}]},
		{"one_of": [[{"say": "iyer", "text": "Pool."}], [{"say": "iyer", "text": "Pool two."}]],
			"else": [{"say": "iyer", "text": "Else.", "again": true}]}]
	expect(StoryRunner.has_news(profile, steps), "an unheard pool is news")
	_play(profile, steps)
	profile.day = 41
	_play(profile, steps)
	profile.day = 42
	expect(not StoryRunner.has_news(profile, steps), "only call-outs left: nothing new")


func test_opens_with_news_ignores_a_reply_never_picked() -> void:
	var profile := _profile(40)
	var steps := [{"say": "grace", "text": "Chai?"}, {"choose": [
		{"tone": "Yes", "text": "Yes.", "then": [{"say": "grace", "text": "Good."}]},
		{"tone": "No", "text": "No.", "then": [{"say": "grace", "text": "Your loss."}]}]}]
	expect(StoryRunner.opens_with_news(profile, steps), "never heard: it opens with something new")
	_play(profile, steps)
	profile.day = 41
	expect(StoryRunner.has_news(profile, steps), "the other reply is still news somewhere")
	expect(not StoryRunner.opens_with_news(profile, steps), "but the talk would open on a bare choice")


func test_a_quiet_line_without_again_is_refused() -> void:
	var steps := [{"quiet": [{"say": "iyer", "text": "Forgot again."}]}, _choice()]
	var problems := StoryRunner.validate(steps, StoryBook.cast(), [], "test")
	expect(not problems.is_empty(), "a call-out that repeats must say so")
	var pooled := [{"one_of": [[{"say": "iyer", "text": "A."}], [{"say": "iyer", "text": "B."}]],
		"else": [{"say": "iyer", "text": "C."}]}]
	expect(not StoryRunner.validate(pooled, StoryBook.cast(), [], "test").is_empty(), "the same for a pool's else")


## Every hard call, however often it comes back, asks its question first.
func test_every_hard_call_asks_before_its_choice_on_every_visit() -> void:
	var profile := _profile(39)
	var calls: Array = ChiefDays.ROUNDS_CALLS.duplicate()
	calls.append_array(ChiefDays.CALL_DAYS.values())
	for call: String in calls:
		var steps: Array = StoryBook.conversation("chief", "hc_" + call)
		expect(not steps.is_empty(), "%s has a talk" % call)
		for visit in 6:
			profile.day = 39 + visit * 15
			for index in 3:
				profile.set_flag("rounds_" + "abc"[index], profile.day % 3 == index)
			var played := _play(profile, steps)
			var before: Array = played["before"]
			expect(not before.is_empty(), "%s visit %d offers its choice" % [call, visit + 1])
			if not before.is_empty() and ChiefDays.ROUNDS_CALLS.has(call):
				expect(int(before[0]) > 0, "%s visit %d: a line comes before the choice" % [call, visit + 1])


func test_the_board_asks_its_question_at_every_report() -> void:
	var profile := _profile(33)
	var steps: Array = StoryBook.conversation("chief", "board_report")
	for report in 10:
		profile.day = 33 + report * ChiefDays.REPORT_EVERY
		profile.set_flag("board_first", report == 0)
		profile.set_flag("board_strong", true)
		var played := _play(profile, steps)
		var before: Array = played["before"]
		expect(not before.is_empty() and int(before[0]) > 0, "report %d: Mrs. Rajan speaks before the choice" % (report + 1))
		var lines: Array = played["lines"]
		expect(not lines.is_empty() and str(lines[lines.size() - 1]).ends_with("?") or _asks(lines),
			"report %d: the question is put" % (report + 1))


func _asks(lines: Array) -> bool:
	for line: String in lines:
		if line.ends_with("?"):
			return true
	return false


func test_a_chai_chat_with_nothing_new_to_open_on_is_not_offered() -> void:
	var profile := _profile(10)
	var chats: Dictionary = Life.rule("chai", {})
	for who: String in chats:
		for guard in 30:
			var id := Life.chai_talk(profile, who)
			if id.is_empty():
				break
			var played := _play(profile, StoryBook.conversation("evenings", id))
			var before: Array = played["before"]
			for count: int in before.slice(0, 1):
				expect(count > 0, "%s's chat %s opens with a line before its choice" % [who, id])
			profile.add_count(Life.CHAI + who, 1)
			profile.day += 1
		expect(Life.chai_talk(profile, who).is_empty(), "%s runs out of new chats in the end" % who)


func test_a_call_home_never_opens_on_a_bare_choice() -> void:
	var profile := _profile(10)
	for night in 40:
		profile.day = 10 + night
		var entry := Life.call_for(profile, profile.day)
		if entry.is_empty():
			continue
		var played := _play(profile, StoryBook.conversation("evenings", str(entry.get("id", ""))))
		var before: Array = played["before"]
		for count: int in before.slice(0, 1):
			expect(count > 0, "night %d: the call %s opens with Mum speaking" % [night, entry.get("id", "")])
		profile.add_count(Life.CALLS, 1)


func test_mum_only_visits_while_her_visit_is_new() -> void:
	var profile := _profile(20)
	var talk: Array = StoryBook.conversation("evenings", str(Life.rule("visit_talk", "lf_mum_visit")))
	expect(StoryRunner.opens_with_news(profile, talk), "her first visit is news")
	_play(profile, talk)
	profile.day = 30
	expect(not StoryRunner.opens_with_news(profile, talk), "a second visit would be a bare choice, so she texts instead")

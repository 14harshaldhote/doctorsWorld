extends TestCase
## What the doctor is after once they have the chair: Mum asks, and one of
## four chains opens (Chase, story/chase.json, played by Web).


func _chief(day: int, gender: String = "man") -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.day = day
	profile.gender = gender
	profile.set_flag("ending_chief")
	return profile


func _everybody(_who: String) -> bool:
	return true


## Plays the days on, taking a path and then `which` of every pair of
## choices; every second day an operation goes well. Returns [[day, id], ...].
func _play(profile: PlayerProfile, path: String, which: int, days: int, operating: bool = true) -> Array:
	var came := []
	for number in days:
		var id := Web.due(profile, _everybody)
		if not id.is_empty():
			Web.queued(profile)
			var choices: Array = Web.card(id)["choices"]
			var choice_id := path if id == Chase.ASK else str((choices[mini(which, choices.size() - 1)] as Dictionary)["id"])
			Feelings.choose(profile, id, choice_id, null)
			Web.chosen(profile, id, choice_id)
			came.append([profile.day, id])
		if operating and number % 2 == 1:
			profile.add_count("ops_won", 1)
		profile.day += 1
	return came


func test_mum_asks_once_the_doctor_has_the_chair() -> void:
	var before := _chief(28)
	before.set_flag("ending_chief", false)
	expect_equal(Web.due(before, _everybody), "", "not before")
	var profile := _chief(29)
	Web.due(profile, _everybody)
	profile.day = 30
	profile.set_flag("night_sat")
	expect_equal(Web.due(profile, _everybody), Chase.ASK, "the first thing that comes")
	var card := Web.card(Chase.ASK)
	expect_equal((card["choices"] as Array).size(), 4, "four things to want")
	expect_equal(Chase.picked(profile), "", "nothing picked yet")


func test_every_path_gets_to_its_end() -> void:
	for path: String in Chase.paths():
		for which in 2:
			for gender in PlayerProfile.GENDERS:
				var profile := _chief(29, gender)
				if which == 1:
					profile.set_flag("amb_love")
				var came := _play(profile, path, which, 75)
				var ids := came.map(func(entry: Array) -> String: return entry[1])
				expect(Chase.done(profile), "%s, %d: %s" % [path, which, ids])
				expect_equal(ids.size(), 6, "%s has five steps after the question: %s" % [path, ids])
				var page := Chase.page(profile)
				expect(page.size() >= 8 and page[0].contains(str(Chase.path(path)["wanted"])), "the page tells it")
				for line: String in page:
					expect(not line.contains("{"), "nothing left to fill in: %s" % line)
				expect_equal(Chase.line(profile), "", "nothing left to chase")
	Web.tell_for(_chief(1))


func test_the_best_have_to_operate() -> void:
	var idle := _chief(29)
	var came := _play(idle, "best", 0, 16, false)
	expect_equal(came.map(func(entry: Array) -> String: return entry[1]), ["goal_ask", "best_1"], "the clipboard waits")
	expect(Chase.line(idle).contains("2 good operations to go"), Chase.line(idle))
	idle.add_count("ops_won", 1)
	expect(Chase.line(idle).contains("one good operation to go"), Chase.line(idle))
	idle.add_count("ops_won", 1)
	expect_equal(Web.due(idle, _everybody), "best_2", "and comes when there's something to see")


func test_whoever_the_doctor_could_love_is_the_right_one() -> void:
	for gender: String in PlayerProfile.GENDERS:
		var profile := _chief(29, gender)
		Web.tell_for(profile)
		var who := AfterHours.cast_id("amb", gender)
		var line: Dictionary = Web.card("love_2")["line"]
		expect_equal(str(line["say"]), who, "their voice")
		expect(str(Web.card("love_1b")["text"]).contains(str(StoryBook.cast()[who]["name"])), "their name")
	Web.tell_for(_chief(1))


func test_the_ways_not_taken_go_on_alone() -> void:
	var profile := _chief(29)
	_play(profile, "love", 0, 4)
	expect(Chase.let_go(profile, 600).is_empty(), "not at once")
	var sent := []
	for number in 60:
		profile.day += 1
		for item: Dictionary in Chase.let_go(profile, 600):
			sent.append(str(item["from"]))
	expect_equal(sent.size(), 3, "one each")
	expect("iyer" in sent and "grace" in sent and "dad" in sent, "%s" % [sent])


func test_the_last_card_turns_into_the_page() -> void:
	var profile := _chief(60)
	profile.set_flag("goal_home")
	for index in 4:
		profile.set_count("moment_home_%d" % (index + 1), 33 + index * 6)
	profile.set_count("moment_goal_ask", 30)
	expect(Chase.ends("home_5", "road") and not Chase.ends("home_4", "share"), "only the last one ends it")
	var card := MomentCard.new("home_5", null)
	card.page_for = func(_choice: String) -> Dictionary: return {"kicker": "What you wanted", "title": "Medium",
		"lines": Chase.page(profile, "home_5")}
	add_node(card)
	var closed := [false]
	card.finished.connect(func(_choice: String) -> void: closed[0] = true)
	card.choose("road")
	card.done_button.pressed.emit()
	expect(not closed[0], "first the page")
	expect_equal((card.find_child("Title", true, false) as Label).text, "Medium", "with its title")
	card.done_button.pressed.emit()
	expect(closed[0], "then back to work")


func test_the_book_is_whole() -> void:
	var cast := StoryBook.cast()
	var said := {}
	for gender: String in PlayerProfile.GENDERS:
		Web.tell_for(_chief(1, gender))
		for id: String in Web.pieces():
			var piece := Web.card(id)
			if not str(piece["thread"]).begins_with("goal"):
				continue
			for key in ["who", "kicker", "title", "text", "diary", "because"]:
				# Mum's question says itself why it comes.
				if id == Chase.ASK and key == "because":
					continue
				expect(not str(piece.get(key, "")).is_empty() and not str(piece[key]).contains("{"), "%s has a %s" % [id, key])
			var lines: Array = [piece["line"]]
			for choice: Dictionary in piece["choices"]:
				lines.append(choice["line"])
				expect(not str(choice["after"]).contains("{"), "%s: %s" % [id, choice["after"]])
				for who: String in choice.get("trust", {}):
					expect(cast.has(who), "%s trusts" % who)
			for line: Dictionary in lines:
				expect(cast.has(line["say"]) or line.has("name"), "%s is somebody" % line["say"])
				expect(str(line["text"]).split(" ").size() <= 27, "too long: %s" % line["text"])
				expect(str(said.get(line["text"], id)) == id, "said twice: %s" % line["text"])
				said[line["text"]] = id
	Web.tell_for(_chief(1))

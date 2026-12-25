extends TestCase
## The big days have a part of their own for every career (Spine).


func _doctor(day: int) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.day = day
	return profile


func _all_known(profile: PlayerProfile, trust: int) -> void:
	for who: String in Spine.data()["guests"]:
		profile.relationships[who] = trust


func _plain(steps: Array) -> Array:
	var found := []
	Spine._collect(steps, found)
	return found.map(func(line: Dictionary) -> String: return line["text"])


func _talk(key: String) -> Array:
	for chapter: String in ["ward"] + WardStory.CHAPTERS:
		var steps := StoryBook.conversation(chapter, key)
		if not steps.is_empty():
			return steps
	return []


func test_every_part_finds_its_place_in_the_big_talks() -> void:
	for key: String in Spine.data()["talks"]:
		var talk: Dictionary = Spine.data()["talks"][key]
		var steps := _talk(key)
		var year := Spine.place(steps, str(talk["year_before"]))
		var door := Spine.place(steps, str(talk["door_before"]))
		expect(year > 0 and door > year, "%s has both places, in order (%d, %d of %d)" % [key, year, door, steps.size()])
		expect((Spine.data()["door"] as Dictionary).has(talk["stage"]) and (Spine.data()["nobody"] as Dictionary).has(talk["stage"]),
			"%s has its own words at the door" % key)
	expect(Spine.place(_talk("ending"), str(Spine.data()["ending"]["before"])) >= 0, "the last evening has its place")
	var days := {"review": 8, "review_senior": 13, "review_surgeon": 18, "review_hod": 23, "board_vote": 27}
	for key: String in days:
		expect_equal(Ward.REVIEWS[days[key]], key, "day %d" % days[key])


func test_the_warmest_comes_in_and_never_too_often() -> void:
	var profile := _doctor(13)
	_all_known(profile, 40)
	profile.relationships["tom"] = 80
	profile.relationships["priya"] = 70
	var talk: Dictionary = Spine.data()["talks"]["review_senior"]
	expect_equal(Spine.who_comes(profile, talk["in_the_room"]), "tom", "whoever trusts them most comes")
	var made := Spine.wrap(profile, "review_senior", _talk("review_senior"))
	var texts := _plain(made)
	expect(texts.any(func(text: String) -> bool: return text.begins_with("Excuse me. Theatre's empty")), "Tom has said his piece")
	expect(made.any(func(step: Dictionary) -> bool: return step.get("do", "") == "walk" and step.get("who", "") == "tom"), "and walked in")
	expect_equal(Spine.who_comes(profile, talk["in_the_room"]), "priya", "next time somebody who hasn't come yet")
	for who: String in Spine.data()["guests"]:
		profile.counters[Spine.CAME + who] = 2
	expect_equal(Spine.who_comes(profile, talk["in_the_room"]), "", "nobody comes a third time")


func test_nobody_at_the_door_when_nobody_would() -> void:
	var profile := _doctor(18)
	_all_known(profile, 25)
	var texts := _plain(Spine.wrap(profile, "review_surgeon", _talk("review_surgeon")))
	var nobody: String = Spine.data()["nobody"]["day18"][0]["text"]
	expect(nobody in texts, "the empty chair")
	var cold: Dictionary = Spine.data()["cold"]["rao"]
	expect(cold.values().any(func(line: Dictionary) -> bool: return line["text"] in texts), "and what one of them sent instead")


func test_the_chair_has_noticed_how_it_went() -> void:
	var profile := _doctor(23)
	profile.wall.assign([{"day": 19, "name": "A"}, {"day": 20, "name": "B"}, {"day": 21, "name": "C"}])
	var texts := _plain(Spine.wrap(profile, "review_hod", _talk("review_hod")))
	var year: Array = Spine.data()["year"]["rajan"]
	var many: String = (year.filter(func(entry: Array) -> bool: return entry[0] == "many")[0][1] as Dictionary)["text"]
	expect(many in texts, "three names on the wall aren't passed over")
	expect(not many in _plain(Spine.wrap(profile, "board_vote", _talk("board_vote"))), "nor said twice")
	var other := _doctor(23)
	texts = _plain(Spine.wrap(other, "review_hod", _talk("review_hod")))
	var clean: String = (year.filter(func(entry: Array) -> bool: return entry[0] == "clean")[0][1] as Dictionary)["text"]
	expect(clean in texts, "and a clean stretch is noticed too")


func test_two_careers_are_two_talks_and_the_main_things_stay() -> void:
	for key: String in Spine.data()["talks"]:
		var warm := _doctor(27)
		_all_known(warm, 80)
		var cold := _doctor(27)
		_all_known(cold, 20)
		var main := _plain(_talk(key))
		var first := _plain(Spine.wrap(warm, key, _talk(key)))
		var second := _plain(Spine.wrap(cold, key, _talk(key)))
		expect(first != second, "%s differs" % key)
		for text: String in main:
			expect(text in first and text in second, "%s still says: %s" % [key, text])


func test_the_last_evening_remembers() -> void:
	var profile := _doctor(28)
	_all_known(profile, 40)
	profile.relationships["khan"] = 90
	profile.set_flag("gate_chai")
	profile.counters["feel_guilty"] = 3
	var texts := _plain(Spine.wrap(profile, "ending", _talk("ending")))
	var ending: Dictionary = Spine.data()["ending"]
	expect(ending["close"]["khan"]["text"] in texts, "Khan left something")
	expect(ending["back"][0]["line"]["text"] in texts, "Rafiq's bill came up")
	expect(ending["lean"]["guilty"]["text"] in texts, "and how they took it")


## Every wrapped talk is still a talk the story player knows.
func test_the_talks_are_valid_with_every_guest() -> void:
	var cast := StoryBook.cast()
	var actions: Array = Ward.ACTIONS + StoryPlayer.GENERIC
	for key: String in Spine.data()["talks"]:
		for who: String in Spine.data()["guests"]:
			var profile := _doctor(27)
			_all_known(profile, 40)
			profile.relationships[who] = 90
			for here in [true, false]:
				profile.counters.erase(Spine.CAME + who)
				var steps := Spine.wrap(profile, key, _talk(key), func(_who: String) -> bool: return here)
				var problems := StoryRunner.validate(steps, cast, actions, "%s with %s" % [key, who])
				expect(problems.is_empty(), "\n".join(problems))


func test_lines_are_short_enough_and_said_once() -> void:
	var seen := {}
	for line: Dictionary in Spine.every_line():
		var text := str(line["text"])
		expect(text.split(" ").size() <= 34, "too long: %s" % text)
		expect(not seen.has(text), "twice: %s" % text)
		seen[text] = true


func test_the_guest_walks_round_the_table_and_goes_again() -> void:
	var doctor := _doctor(13)
	_all_known(doctor, 40)
	doctor.relationships["tom"] = 92
	var ward := add_node(Ward.new(doctor)) as Ward
	var tom := ward.rig_for("tom")
	var table := ward.seminar.position + SeminarRoom.TABLE
	var how := Autoplay.pick_tones(["Patient first", "Honest", "Calm"])
	var across := [false]
	var speaking := func() -> bool:
		if ward.place == "seminar" and tom.visible:
			var from := tom.position - table
			across[0] = across[0] or (absf(from.x) < 1.5 and absf(from.z) < 0.6)
		return ward.talk_ui.line_text().begins_with("I've handed instruments")
	expect(Autoplay.until(ward, speaking, how), "he says his piece")
	expect(tom.position.z < table.z - 1.0, "from behind the table")
	expect(tom.global_basis.z.dot((table - tom.position).normalized()) > 0.5, "facing the table")
	# Out by the door, or gone with the meeting if somebody taps faster than
	# he walks.
	expect(Autoplay.until(ward, func() -> bool: return ward.place != "seminar" or not tom.visible, how), "and goes")
	expect(not tom.visible, "for good")
	expect(not across[0], "and never across the table")
	cleanup()

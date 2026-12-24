extends TestCase
## The long stories (Threads): what is said, who says it, when each part
## comes, and that every one of them can be played to its end.

const SIDES := ["man", "woman"]
const RUNNER_TOKENS := ["name", "first", "last", "called", "title"]


func _profile(side: String = "man", day: int = 4) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.name = "Asha Verma"
	profile.gender = side
	profile.day = day
	profile.created = true
	profile.opening_seen = true
	return profile


func _actions() -> Array:
	return Ward.ACTIONS + Evening.ACTIONS + StoryPlayer.GENERIC


## Everything written in a talk or a part, as a flat list.
func _texts(value: Variant, into: Array[String]) -> void:
	if value is Dictionary:
		for key: Variant in value:
			if str(key) != "tone" and str(key) != "_about":
				_texts(value[key], into)
	elif value is Array:
		for item: Variant in value:
			_texts(item, into)
	elif value is String:
		into.append(value)


func test_every_talk_is_a_valid_conversation_with_real_people() -> void:
	var cast := StoryBook.cast()
	var talks: Dictionary = StoryBook.chapter(Threads.TALKS)
	expect(talks.size() >= 34, "eleven stories are there")
	for side: String in SIDES:
		var resolved: Dictionary = AfterHours.resolve(talks, side)
		for id: String in resolved:
			if resolved[id] is not Array:
				continue
			var problems := StoryRunner.validate(resolved[id], cast, _actions(), "%s.%s" % [side, id])
			expect(problems.is_empty(), "\n".join(problems))
			var texts: Array[String] = []
			_texts(resolved[id], texts)
			for text in texts:
				expect(text != "amb" and not text.contains("{amb") and not text.contains("{Amb"), "%s.%s names the paramedic: %s" % [side, id, text])


func test_nobody_says_the_same_thing_twice_and_nothing_is_an_emoji() -> void:
	var seen := {}
	for line in Threads.every_line():
		var text := str(line["text"])
		for index in text.length():
			expect(text.unicode_at(index) < 0x2000, "plain letters only: %s" % text)
		if line["who"] in ["tara", "veer"]:
			continue
		expect(not seen.has(text.to_lower()), "said twice: %s" % text)
		seen[text.to_lower()] = true


func test_nobody_in_these_stories_is_without_a_voice() -> void:
	VoiceBank.reset()
	GameSettings.current = GameSettings.new()
	var missing: Array[String] = []
	for line in Threads.every_line():
		var text := str(line["text"]).replace("{called}", "Dr. Verma")
		if str(line["who"]) == Speech.PLAYER or VoiceBank.normalize(text).is_empty():
			continue
		if VoiceBank.find(str(line["who"]), text).is_empty():
			missing.append("%s: %s" % [line["who"], text])
	expect(missing.is_empty(), "%d lines have no recording, e.g. %s" % [missing.size(), missing.slice(0, 3)])


func test_every_part_has_its_talk_its_people_and_its_place() -> void:
	var ids := {}
	for part in Threads.parts():
		var id := str(part["id"])
		expect(not ids.has(id), "%s is there once" % id)
		ids[id] = true
		expect(part.has("note") and part.has("days"), "%s has a note and its days" % id)
		for before: Variant in part.get("after", []):
			expect(ids.has(str(before)), "%s follows a part that comes earlier: %s" % [id, before])
		for side: String in SIDES:
			var made: Dictionary = AfterHours.resolve(part, side)
			for who in Threads._names_in(made):
				expect(who.is_empty() or who == "you" or CastLooks.has(who), "%s: %s has a look" % [id, who])
				expect(who.is_empty() or who == "you" or StoryBook.cast().has(who), "%s: %s is in the cast" % [id, who])
		if part["when"] == "evening":
			expect(Threads.is_talk(str(part.get("talk", id))), "%s has a talk" % id)
			expect(str(part["place"]) in EveningSet.PLACES or StoryRoom.has(str(part["place"])), "%s has a place" % id)
			for entry: Variant in [part["with"]] + (part.get("also", []) as Array):
				if ":" in str(entry):
					var room := StoryRoom.new(str(part["place"]))
					expect(room.mark(str(entry).get_slice(":", 1)) != null, "%s: %s is a place in that room" % [id, entry])
					room.free()
			continue
		for beat: Dictionary in part["beats"]:
			expect(Threads.is_talk(str(beat.get("talk", id))), "%s has a talk" % id)
			expect(beat.has("where") != beat.has("go"), "%s goes to a room or to a place on the ward" % id)
			if not beat.has("where"):
				continue
			var room := StoryRoom.new(str(beat["where"]).trim_prefix("room:"))
			expect(beat.has("card"), "%s opens on a card" % id)
			for spot: Array in beat["put"]:
				expect(room.mark(str(spot[1]).trim_prefix("room:")) != null, "%s: %s is a place in that room" % [id, spot[1]])
			room.free()


## Plays a whole career's calendar without the scenes: which part came when.
func _calendar(side: String, last_day: int, flags: Array, evenings: bool) -> Dictionary:
	var profile := _profile(side)
	for flag: String in flags:
		profile.set_flag(flag)
	var came := {}
	for day in range(4, last_day + 1):
		profile.day = day
		Threads.settle(profile, day)
		var part := Threads.today(profile, day)
		if not part.is_empty():
			came[part["id"]] = day
			Threads.mark_played(profile, part["id"], day)
		if not evenings:
			continue
		var tonight := Threads.tonight(profile, day)
		while not tonight.is_empty():
			came[tonight["id"]] = day
			Threads.mark_played(profile, tonight["id"], day)
			tonight = Threads.tonight(profile, day)
	return came


func test_a_career_meets_every_story_in_its_days() -> void:
	var came := _calendar("woman", 40, ["bed_up", "bed_saved", "amb_kiss", "sun_tank", "sun_gas", "sun_batch"], true)
	for part in Threads.parts():
		var id := str(part["id"])
		if id == "bed_tank":
			expect(not came.has(id), "bed three was found in time")
			continue
		expect(came.has(id), "%s comes" % id)
		var days: Array = part["days"]
		expect(int(came.get(id, 0)) >= int(days[0]) and int(came.get(id, 0)) <= int(days[1]), "%s comes in its days, not on Day %s" % [id, came.get(id)])


func test_a_career_that_goes_to_bed_early_still_gets_the_ward_parts() -> void:
	var came := _calendar("man", 28, ["sun_tank", "sun_gas", "sun_batch"], false)
	for id: String in ["bed_night", "bed_morning", "bed_tank", "meher_bed", "som_day", "th4_ribbon", "th4_first", "c10_quiet", "bat_two",
			"kit_room", "bat_office", "lift_stairs", "lift_minister", "sun_name"]:
		expect(came.has(id), "%s comes without going out" % id)
	expect(not came.has("w7_records"), "but nobody told them about the seventh ward")


func test_an_old_career_gets_the_stories_as_chief() -> void:
	var profile := _profile("man", 29)
	expect(Threads.today(profile, 29).is_empty(), "nothing that belongs to an earlier year on Day 29")
	var came := {}
	for day in range(30, 130):
		profile.day = day
		Threads.settle(profile, day)
		var part := Threads.today(profile, day)
		if not part.is_empty():
			expect(day - int(came.values().max() if not came.is_empty() else 0) >= Threads.LATE_GAP, "never two days running")
			came[part["id"]] = day
			Threads.mark_played(profile, part["id"], day)
			for flag: String in ["sun_gas", "sun_batch", "sun_lift"]:
				profile.set_flag(flag)
	expect(profile.has_flag(Threads.LATE_FLAG), "people say it differently to the Chief")
	for id: String in ["meher_bed", "som_day", "th4_first", "c10_quiet", "bat_office", "kit_room", "lift_minister", "sun_name"]:
		expect(came.has(id), "%s comes late" % id)
	expect(not came.has("bed_night"), "the empty bed belongs to the first week")
	for id: String in came:
		if id in ["bat_two"]:
			expect(int(came[id]) < 35 or int(came[id]) > 42, "not while Sister Grace is away")


func test_a_day_keeps_its_part_when_it_is_begun_again() -> void:
	var profile := _profile("man", 20)
	Threads.settle(profile, 20)
	var part := str(Threads.today(profile, 20)["id"])
	Threads.mark_played(profile, part, 20)
	expect_equal(str(Threads.today(profile, 20).get("id", "")), part, "still that part after it was played")
	var loaded := PlayerProfile.from_dict(profile.to_dict())
	expect_equal(str(Threads.today(loaded, 20).get("id", "")), part, "and after the game was closed")


func test_the_phone_knows_what_the_doctor_has_seen() -> void:
	var profile := _profile("woman", 8)
	expect(Threads.known(profile, 8).is_empty(), "nothing yet")
	Threads.mark_played(profile, "drw_sign", 5)
	var known := Threads.known(profile, 8)
	expect_equal(known.size(), 1)
	expect_equal(known[0]["state"], "open")
	expect(not (known[0]["notes"] as Array).is_empty() and not str(known[0]["question"]).is_empty())
	Threads.mark_played(profile, "amb_one", 8)
	var text := JSON.stringify(Threads.known(profile, 8))
	expect(text.contains("Veer Rane") and not text.contains("{"  + "amb"), "a woman's paramedic is Veer: %s" % text)
	for id: String in ["drw_bed", "drw_real"]:
		Threads.mark_played(profile, id, 15)
	profile.set_flag("drw_saved")
	var drawer: Dictionary = Threads.known(profile, 16).filter(func(entry: Dictionary) -> bool: return entry["id"] == "drawer")[0]
	expect_equal(drawer["state"], "closed")
	expect(str(drawer["end"]).contains("proofreads"), "and how it ended")


func test_only_one_person_fits_every_clue_about_the_stamp() -> void:
	var profile := _profile()
	expect(Threads.suns(profile).is_empty() and Threads.clues(profile).is_empty())
	for flag: String in ["sun_gas", "sun_batch", "clue_green", "clue_friday", "clue_left", "clue_shelf", "bal_wife", "bat_copied"]:
		profile.set_flag(flag)
	expect_equal(Threads.suns(profile).size(), 2)
	expect_equal(Threads.clues(profile).size(), 4)
	expect_equal(Threads.suspects(profile).size(), 4)
	for person in Threads.suspects(profile):
		expect((person["facts"] as Array).size() >= 2, "%s has something about them" % person["id"])
		for fact: String in person["facts"]:
			expect(not fact.to_lower().contains("sunrise"), "the phone never says what a name means")


func remove_child_node(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func test_the_ward_parts_play_to_their_end_whatever_is_said() -> void:
	var needs := {"th4_first": ["th4_trusted"], "sun_name": ["sun_gas", "sun_batch", "sun_lift"]}
	var before := {"bed_morning": [["bed_night", 6]], "bed_tank": [["bed_night", 6], ["bed_morning", 7]], "w7_records": [["w7_letter", 10]],
		"th4_first": [["th4_ribbon", 15]], "bat_office": [["bat_two", 19]], "lift_minister": [["lift_stairs", 24]]}
	for part in Threads.parts():
		if part["when"] != "ward":
			continue
		var id := str(part["id"])
		for reply in 3:
			var profile := _profile(SIDES[reply % 2], int(part["days"][0]))
			for flag: String in needs.get(id, []):
				profile.set_flag(flag)
			for done: Array in before.get(id, []):
				Threads.mark_played(profile, done[0], done[1])
			for other in Threads.parts():
				# What came on the days before this one is over.
				if other["when"] == "ward" and other["id"] != id and int(other["days"][0]) < int(part["days"][0]):
					profile.set_flag(AfterHours.played_flag(other["id"]))
			_play_part(profile, id, reply)


func _play_part(profile: PlayerProfile, id: String, reply: int) -> void:
	var ward := add_node(Ward.new(profile)) as Ward
	var first := id + "_0"
	if not ward.beats.any(func(beat: Dictionary) -> bool: return beat.get("id") == first):
		expect(false, "%s is on the list on Day %d" % [id, profile.day])
		remove_child_node(ward)
		return
	Autoplay.skip_to(ward, first)
	var gone := func() -> bool:
		return ward.beat_index >= ward.beats.size() or str(ward.beat().get("thread", "")) != id
	expect(Autoplay.until(ward, gone, reply, AutoPlayer.new(), 400.0), "%s plays to its end (reply %d)" % [id, reply])
	expect(profile.has_flag(AfterHours.played_flag(id)), "%s is remembered" % id)
	if ward.beat_index < ward.beats.size() and not ward.beat().has("where"):
		expect_equal(ward.place, "ward", "and the doctor is back on the ward after %s" % id)
	remove_child_node(ward)


func test_the_evening_parts_play_to_their_end_whatever_is_said() -> void:
	for part in Threads.parts():
		if part["when"] != "evening":
			continue
		var id := str(part["id"])
		for reply in 3:
			var day := int(part["days"][0]) + int({6: 1, 11: 1, 14: 1, 16: 2, 20: 1, 26: 2, 31: 2}.get(int(part["days"][0]), 0))
			var profile := _profile(SIDES[reply % 2], day + 1)
			for before: Variant in part.get("after", []):
				Threads.mark_played(profile, str(before), maxi(0, day - 14))
			if part.has("if") and not str(part["if"]).begins_with("!"):
				profile.set_flag(str(part["if"]).get_slice("|", 0))
			for other in Threads.parts():
				# Only this one is on offer tonight.
				if other["id"] != id and other["when"] == "evening" and not profile.has_flag(AfterHours.played_flag(other["id"])) \
						and other["id"] not in part.get("after", []):
					profile.set_flag(AfterHours.played_flag(other["id"]))
			# The evening is free of the after-hours stories.
			profile.set_count(AfterHours.NEXT, day + 2)
			var evening := add_node(Evening.new(profile, day, 18 * 60 + 40)) as Evening
			Autoplay.until(evening, func() -> bool: return evening.phase == "menu", 0, 0.8, 400.0)
			evening.party = ""
			if not evening.available("thread"):
				expect(false, "%s is offered on Day %d" % [id, day])
				remove_child_node(evening)
				continue
			expect_equal(str(evening.thread["id"]), id, "it's the one that was meant")
			evening.choose("thread")
			var done := func() -> bool: return evening.phase == "menu" and profile.has_flag(AfterHours.played_flag(id))
			expect(Autoplay.until(evening, done, reply, 0.8, 400.0), "%s plays to its end (reply %d)" % [id, reply])
			expect_equal(evening.where, "canteen", "%s: back in the canteen" % id)
			remove_child_node(evening)

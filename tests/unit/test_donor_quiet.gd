extends TestCase
## The anonymous donor and the small scenes of quiet days (1.33.0): gifts on
## their days, clues that never name anybody, and one short scene at the desk
## on a day with room for it, each once a career.


func _chief(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.gender = "man"
	doctor.created = true
	doctor.opening_seen = true
	doctor.name_checked = true
	doctor.rank_held = Rank.CHIEF
	doctor.total_xp = LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[Rank.CHIEF]) + 400
	doctor.set_count("hospital_seed", 4242)
	Standing.start(doctor)
	doctor.day = day
	return doctor


func _play(doctor: PlayerProfile, steps: Array) -> Array[String]:
	var runner := StoryRunner.new(doctor)
	runner.start(steps)
	var said: Array[String] = []
	for step in 200:
		var event := runner.next()
		match str(event["type"]):
			"line":
				said.append(str(event["text"]))
			"choice":
				runner.choose(0)
			"end":
				break
	return said


## The days from first to last with room for a quiet scene.
func _room_days(doctor: PlayerProfile, first: int, last: int) -> Array[int]:
	var found: Array[int] = []
	for day in range(first, last + 1):
		if Quiet.has_room(doctor, day):
			found.append(day)
	return found


func test_gifts_come_on_their_days_once_each() -> void:
	var doctor := _chief(43)
	var money := Standing.value(doctor, "money")
	Donor.begin_day(doctor)
	expect(Donor.given(doctor) == 0, "no gift before Day 44")
	doctor.day = 44
	Donor.begin_day(doctor)
	Donor.begin_day(doctor)
	expect(Donor.given(doctor) == 1, "one gift on Day 44, however often the day begins")
	expect(Standing.value(doctor, "money") > money, "the gift helps the money")
	expect(not Record.of_day(doctor, 44, Donor.KIND).is_empty(), "the record keeps the gift")
	doctor.day = 50
	Donor.begin_day(doctor)
	expect(Donor.given(doctor) == 1, "nothing between gifts")
	doctor.day = 56
	Donor.begin_day(doctor)
	expect(Donor.given(doctor) == 2, "the next twelve days on")
	for day in range(57, 400):
		doctor.day = day
		Donor.begin_day(doctor)
	expect(Donor.given(doctor) == Donor.gifts().size(), "every gift comes once, and then no more")


func test_the_texts_come_and_go_from_the_phone() -> void:
	var doctor := _chief(44)
	Donor.begin_day(doctor)
	var items := Donor.items(doctor)
	expect(items.size() == 1, "the gift's text is on the phone that day")
	var text := str((items[0] as Dictionary).get("text", ""))
	expect(text == str((Donor.gifts()[0] as Dictionary)["text"]), "and it's the first gift's")
	expect(not Donor.diary_line(doctor, 44).is_empty(), "the diary writes about it")
	doctor.day = 44 + PhoneBook.WINDOW + 1
	expect(Donor.items(doctor).is_empty(), "a week later it has scrolled away")


func test_the_childrens_parcel_follows_the_room_you_gave() -> void:
	var doctor := _chief(80)
	var plain := Donor.text(doctor, 3)
	for flag: String in ["hc_dev_room_bay", "hc_dev_room_side", "hc_dev_room_ask"]:
		var other := _chief(80)
		other.set_flag(flag, true)
		var text := Donor.text(other, 3)
		expect(text != plain and text.contains("Green ink"), "%s changes the parcel, still in green ink" % flag)


func test_nobody_names_the_donor() -> void:
	var texts: Array[String] = []
	for gift: Dictionary in Donor.gifts():
		texts.append(str(gift.get("text", "")))
		for text: String in (gift.get("by_flag", {}) as Dictionary).values():
			texts.append(text)
	for scene: Dictionary in Quiet.scenes():
		if str(scene.get("need", "")) == "donor":
			for step: Dictionary in scene["lines"]:
				texts.append(str(step.get("text", "")))
	var pools: Dictionary = Diary.data().get("pools", {})
	for line: String in pools.get("donor", []):
		texts.append(line)
	expect(texts.size() > 10, "there are gifts, scenes and diary lines to check")
	for text in texts:
		expect(not text.contains("Malhotra") and not text.contains("Vikram"), "never said: %s" % text)
	expect((pools.get("donor", []) as Array).size() >= Donor.gifts().size(), "a fresh diary line for every gift")


func test_quiet_scenes_only_on_days_with_room() -> void:
	var doctor := _chief(30)
	expect(Quiet.beat(doctor, 30).is_empty(), "none before the rounds begin")
	for day in range(ChiefDays.ROUNDS_FROM, 90):
		var beat := Quiet.beat(doctor, day)
		if beat.is_empty():
			continue
		expect(ChiefDays.patient_today(doctor, day).is_empty(), "Day %d: not on an operating day" % day)
		expect(not ChiefDays.busy_day(doctor, day), "Day %d: not on a busy day" % day)
		expect(Seasons.beat(doctor, day).is_empty(), "Day %d: not on a season's first day" % day)
		expect(not ChiefDays.reports_today(doctor, day), "Day %d: not on a board day" % day)
		expect(str(beat["go"]) == "desk" and Quiet.is_talk(str(beat["talk"])), "Day %d: a talk at the desk" % day)
	expect(not _room_days(doctor, ChiefDays.ROUNDS_FROM, 90).is_empty(), "some days have room")
	doctor.set_count("chief_out_from", 50)
	expect(Quiet.beat(doctor, 52).is_empty(), "none while the board has the doctor out")


func test_quiet_beat_sits_among_the_days_beats() -> void:
	var doctor := _chief(ChiefDays.ROUNDS_FROM)
	var days := _room_days(doctor, ChiefDays.ROUNDS_FROM, 90)
	var day := days[0]
	doctor.day = day
	var beats := ChiefDays.beats(doctor, day)
	var talks := beats.map(func(beat: Dictionary) -> String: return str(beat.get("talk", "")))
	expect(talks.has(str(Quiet.beat(doctor, day)["talk"])), "Day %d has its quiet scene among the beats" % day)
	expect(str(beats[0]["id"]) == "morning", "the morning still comes first")


func test_each_scene_once_in_order_while_grace_is_away() -> void:
	var doctor := _chief(ChiefDays.ROUNDS_FROM)
	for flag: String in ["room0_family", "hc_dev_room_bay"]:
		doctor.set_flag(flag, true)
	doctor.set_count(Donor.COUNT, 1)
	var crane: Dictionary = (Bedside.data()["round"]["crane"] as Array)[0]
	doctor.day = ChiefDays.ROUNDS_FROM - 1
	doctor.note_said(str(crane["say"]), str(crane["text"]))
	var seen: Array[String] = []
	var heard: Array[String] = []
	for day in range(ChiefDays.ROUNDS_FROM, 400):
		doctor.day = day
		var beat := Quiet.beat(doctor, day)
		if beat.is_empty():
			continue
		var who := str(beat["with"])
		if ChiefDays.grace_away(day):
			expect(who != "grace", "Day %d: Grace is away, so no scene of hers" % day)
			expect(not JSON.stringify(Quiet.steps(str(beat["talk"]))).contains("Grace"), "Day %d: nor one about her" % day)
		expect(str(beat["talk"]) not in seen, "Day %d: %s comes once" % [day, beat["talk"]])
		seen.append(str(beat["talk"]))
		var said := _play(doctor, Quiet.steps(str(beat["talk"])))
		expect(not said.is_empty(), "Day %d: %s has lines" % [day, beat["talk"]])
		heard.append_array(said)
	expect(seen.size() == Quiet.scenes().size(), "all %d scenes come in a long career (%d)" % [Quiet.scenes().size(), seen.size()])
	var unique := {}
	for line in heard:
		unique[line] = true
	expect(unique.size() == heard.size(), "no line said twice")


func test_scenes_wait_for_what_they_need() -> void:
	var doctor := _chief(ChiefDays.ROUNDS_FROM)
	var needy: Array[String] = []
	for scene: Dictionary in Quiet.scenes():
		if not str(scene.get("need", "")).is_empty():
			needy.append(Quiet.PREFIX + str(scene["id"]))
	expect(needy.size() >= 4, "some scenes wait for something")
	for day in range(ChiefDays.ROUNDS_FROM, 400):
		doctor.day = day
		var beat := Quiet.beat(doctor, day)
		if beat.is_empty():
			continue
		expect(str(beat["talk"]) not in needy, "Day %d: %s waits" % [day, beat["talk"]])
		_play(doctor, Quiet.steps(str(beat["talk"])))


func test_every_quiet_line_is_directed_and_the_texts_are_not_voiced() -> void:
	var directions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_direction.json"))["lines"]
	var count := 0
	for scene: Dictionary in Quiet.scenes():
		var steps: Array = scene["lines"]
		var queue := steps.duplicate()
		while not queue.is_empty():
			var step: Dictionary = queue.pop_front()
			if step.has("say"):
				count += 1
				expect(directions.has(str(step["text"])), "directed: %s" % step["text"])
			for option: Dictionary in step.get("choose", []):
				queue.append_array(option.get("then", []))
		expect(str(scene["page"]).contains(": "), "%s's page says who sent it" % scene["id"])
	expect(count >= 40, "the scenes have lines (%d)" % count)
	for gift: Dictionary in Donor.gifts():
		expect(not gift.has("say"), "a gift is a text, read not heard")


func test_every_scene_is_well_formed() -> void:
	var cast := StoryBook.cast()
	for scene: Dictionary in Quiet.scenes():
		var key := Quiet.PREFIX + str(scene["id"])
		var problems := StoryRunner.validate(Quiet.steps(key), cast, Ward.ACTIONS + StoryPlayer.GENERIC, key)
		expect(problems.is_empty(), "%s: %s" % [key, problems])
		expect(cast.has(str(scene["with"])), "%s is with somebody in the cast" % key)


func test_a_quiet_day_on_the_ward() -> void:
	var doctor := _chief(ChiefDays.ROUNDS_FROM)
	var day := _room_days(doctor, ChiefDays.ROUNDS_FROM, 90)[0]
	doctor.day = day
	var beat := Quiet.beat(doctor, day)
	var opening: Dictionary = Quiet.steps(str(beat["talk"]))[0]
	var ward := add_node(Ward.new(doctor)) as Ward
	var ids: Array = ward.beats.map(func(b: Dictionary) -> String: return str(b["id"]))
	expect("quiet" in ids, "Day %d has its scene (%s)" % [day, ids])
	var finished := [false]
	ward.day_finished.connect(func() -> void: finished[0] = true)
	expect(Autoplay.until(ward, func() -> bool: return finished[0], Autoplay.pick_tones([]), AutoPlayer.new(), 1800.0), "the day ends")
	expect(doctor.said.has(PlayerProfile.said_key("", str(opening["text"]))), "and %s was heard" % beat["talk"])
	cleanup()
	doctor.day = 44
	add_node(Ward.new(doctor))
	expect(Donor.given(doctor) == 1, "a Chief's Day 44 on the ward brings the first gift")
	var texts := PhoneWriter.items(doctor).filter(func(item: Dictionary) -> bool:
		return str(item.get("id", "")) == "donor_44")
	expect(texts.size() == 1 and str((texts[0] as Dictionary).get("chat", "")) == "iyer", "and Dr. Iyer texts about it")

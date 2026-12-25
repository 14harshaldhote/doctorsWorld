extends TestCase
## Stories set off by what the doctor did, one piece growing out of another
## (Web, story/web.json).


func _doctor(day: int) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.day = day
	return profile


func _everybody(_who: String) -> bool:
	return true


## Plays a career on from a day, one day at a time, choosing by `pick`:
## (piece, choices) -> index. Returns the pieces as [day, id, choice].
func _play(profile: PlayerProfile, until_day: int, pick: Callable) -> Array:
	var came := []
	while profile.day < until_day:
		var id := Web.due(profile, _everybody)
		if not id.is_empty():
			Web.queued(profile)
			var choices: Array = Web.card(id)["choices"]
			var choice: Dictionary = choices[pick.call(id, choices)]
			Feelings.choose(profile, id, str(choice["id"]), null)
			Web.chosen(profile, id, str(choice["id"]))
			came.append([profile.day, id, str(choice["id"])])
			expect_equal(Web.due(profile, _everybody), "", "one a day")
		profile.day += 1
	return came


func _ids(came: Array) -> Array:
	return came.map(func(entry: Array) -> String: return entry[1])


func _start_everything(profile: PlayerProfile) -> void:
	for flag in ["mood_priya_hidden", "night_sat", "gate_said", "gate_chai", "mood_sethi_let"]:
		profile.set_flag(flag)
	Record.note(profile, "code", {"n": "Kiran Rao", "s": 1})
	Record.note(profile, "told", {"n": "Kiran Rao", "w": "jargon"})
	profile.wall.append({"day": profile.day, "full": "Suresh Naik", "what": "sepsis"})


func test_nothing_comes_by_itself() -> void:
	expect_equal(_play(_doctor(6), 90, func(_id: String, _choices: Array) -> int: return 0), [], "no cause, no story")


func test_each_piece_grows_from_the_one_before() -> void:
	var profile := _doctor(9)
	profile.set_flag("night_sat")
	var came := _play(profile, 60, func(_id: String, _choices: Array) -> int: return 0)
	expect_equal(_ids(came), ["bench_1a", "bench_2", "bench_3", "bench_4"], "the bench, in order")
	for index in range(1, came.size()):
		var apart: int = came[index][0] - came[index - 1][0]
		expect(apart >= int(Web.card(came[index][1])["days"]), "%s took its time (%d days)" % [came[index][1], apart])
	expect(profile.has_flag("web_bench_letter"), "and what was chosen stays")


func test_the_choice_decides_what_comes() -> void:
	var endings := {}
	for which in 2:
		var profile := _doctor(12)
		profile.set_flag("mood_priya_hidden")
		var ids := _ids(_play(profile, 80, func(id: String, _choices: Array) -> int: return which if id == "amp_1" else 0))
		endings[which] = ids
		expect(ids.has("amp_2a") == (which == 0) and ids.has("amp_2b") == (which == 1), "told or signed: %s" % [ids])
		expect_equal(ids[-1], "amp_4", "both can be put right")
	var silent := _doctor(12)
	silent.set_flag("mood_priya_hidden")
	var ids := _ids(_play(silent, 80, func(_id: String, choices: Array) -> int: return choices.size() - 1))
	expect_equal(ids, ["amp_1", "amp_2b", "amp_3"], "or never put right, and then it just stops")


func test_every_piece_can_come_and_none_twice() -> void:
	var met := {}
	var rng := SeededRandom.new(77)
	for career in 40:
		var profile := _doctor(6)
		_start_everything(profile)
		if career % 2 == 1:
			profile.flags.erase("mood_priya_hidden")
			profile.flags.erase("night_sat")
			profile.set_flag("mood_priya_written")
			profile.set_flag("night_walked")
		var ids := _ids(_play(profile, 130, func(_id: String, choices: Array) -> int: return rng.next_int(choices.size())))
		var once := {}
		for id: String in ids:
			expect(not once.has(id), "%s came twice" % id)
			once[id] = true
			met[id] = true
	for id: String in Web.pieces():
		# The goals have their own way in (test_chase).
		expect(met.has(id) or str(Web.card(id)["thread"]).begins_with("goal"), "%s is never reached" % id)


func test_nobody_who_died_brings_the_auto_driver_back() -> void:
	var profile := _doctor(8)
	Record.note(profile, "code", {"n": "Kiran Rao", "s": 1})
	profile.wall.append({"day": 8, "full": "Kiran Rao", "what": "heart"})
	expect(not Web.started(profile, {"saved": 1}), "they didn't live")
	Record.note(profile, "code", {"n": "Meena Shah", "s": 1})
	expect(Web.started(profile, {"saved": 1}), "somebody else did")


func test_the_card_says_what_it_goes_back_to() -> void:
	var profile := _doctor(10)
	profile.set_flag("night_sat")
	Web.notice(profile)
	profile.day = 14
	expect_equal(Web.due(profile, _everybody), "bench_1a", "it's time")
	expect_equal(Web.because(profile, "bench_1a"), "Day 10: you sat down on the night bench", "the day it began")
	var card := add_node(MomentCard.new("bench_1a", null)) as MomentCard
	expect(card.find_child("Because", true, false) == null, "a card without a cause says nothing")
	expect_equal(card.speaker_name({"say": "pm_mid_warm", "name": "Santosh"}), "Santosh", "and people who aren't in the cast have a name")


func test_it_reaches_the_diary() -> void:
	var profile := _doctor(14)
	Web.chosen(profile, "bench_1a", "chair")
	expect_equal(Web.diary_line(profile, 14), str(Web.card("bench_1a")["diary"]), "that day's page")
	expect_equal(Web.diary_line(profile, 15), "", "and only that day's")


func test_the_book_is_whole() -> void:
	var cast := StoryBook.cast()
	var flags := {}
	var said := {}
	for id: String in Web.pieces():
		var piece := Web.card(id)
		expect(Web.threads().has(piece["thread"]), "%s belongs to a thread" % id)
		for key in ["who", "kicker", "title", "text", "line", "diary", "because"]:
			# Mum's question says itself why it comes.
			if id == Chase.ASK and key == "because":
				continue
			expect(not str(piece.get(key, "")).is_empty(), "%s has a %s" % [id, key])
		expect(cast.has(piece["who"]), "%s: %s is in the cast" % [id, piece["who"]])
		expect((piece["choices"] as Array).size() >= 2, "%s has a choice" % id)
		for before: String in piece.get("needs", []):
			expect(Web.is_piece(before), "%s grows from %s" % [id, before])
		for choice: Dictionary in piece["choices"]:
			if choice.has("flag"):
				flags[choice["flag"]] = true
			for who: String in choice.get("trust", {}):
				expect(cast.has(who), "%s trusts" % who)
	for id: String in Web.pieces():
		var test := str(Web.card(id).get("if", "")).replace("!", "")
		for flag in test.replace("|", "&").split("&", false):
			expect(flags.has(flag) or not flag.begins_with("web_"), "%s waits for %s, which something sets" % [id, flag])
	for line: Dictionary in Web.every_line():
		var text := str(line["text"])
		expect(not said.has(text), "twice: %s" % text)
		said[text] = true
		expect(text.split(" ").size() <= 27, "too long: %s" % text)
		expect(cast.has(line["who"]) or str(line["who"]).begins_with("p"), "%s has a voice" % line["who"])


## Tom works in theatre and is hardly ever on the ward. What happens at the
## gate or in the doctors' room mustn't wait for him to walk in.
func test_a_piece_waits_for_nobody_who_is_only_somewhere_else_in_the_building() -> void:
	var doctor := PlayerProfile.new()
	doctor.name = "Asha Verma"
	doctor.day = 14
	doctor.created = true
	doctor.opening_seen = true
	doctor.total_xp = 900
	doctor.set_count("hospital_seed", 4242)
	doctor.set_flag("gate_said")
	doctor.set_count(Web.FROM + "coat", 5)
	for id: String in Triggered.moments():
		doctor.set_count("moment_" + id, 1)
	var ward := add_node(Ward.new(doctor)) as Ward
	WardFeelings.hold = true
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk" and ward.place == "ward", Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
	WardFeelings.hold = false
	ward._hide("tom")
	expect(not ward.present("tom") and ward.about("tom"), "at work, only not here")
	ward.feelings._tick_triggered(90.0)
	expect_equal(str(ward.feelings.moments[0]["moment"]) if not ward.feelings.moments.is_empty() else "", "coat_1", "the man in the white coat")
	expect(not ward.about("nobody"), "somebody who doesn't exist isn't at work")
	doctor.day = 31
	expect(not ward.about("tom"), "the days Tom is a patient himself")
	doctor.day = 36
	ward._hide("grace")
	expect(not ward.about("grace"), "and Grace after her operation")

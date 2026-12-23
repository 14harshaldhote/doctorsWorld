extends TestCase
## Doors that close (1.29.0): the three biggest answers in the written story
## shut a later scene for good, in the Chief's days.

const CAREFUL := ["Careful", "Kind", "Honest", "Plain", "Help"]
const PAID := ["neha", "nair", "mum", "dad", "anu", "family", "bose", "maria", "peter", "rubina", "boy"]


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Desai"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.set_count("hospital_seed", 777)
	return doctor


## Every flag a story choice can set.
func _story_flags() -> Dictionary:
	var found := {}
	var walk := func(item: Variant, again: Callable) -> void:
		if item is Dictionary:
			var step: Dictionary = item
			if step.has("flag") and step.has("tone"):
				found[str(step["flag"])] = true
			for value: Variant in step.values():
				again.call(value, again)
		elif item is Array:
			for value: Variant in item:
				again.call(value, again)
	for chapter: String in ["surgeon", "hod", "senior", "junior", "ward"]:
		walk.call(StoryBook.chapter(chapter), walk)
	return found


func test_three_doors_each_shut_a_real_scene() -> void:
	var directions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_direction.json"))["lines"]
	expect_equal(Doors.all().size(), 3, "three doors, the three biggest answers")
	var flags := _story_flags()
	for id: String in Doors.all():
		var door: Dictionary = Doors.all()[id]
		var closes := str(door["closes"])
		expect(not StoryBook.conversation("chief", closes).is_empty(), "%s shuts a real Chief's scene (%s)" % [id, closes])
		expect(flags.has(str(door["if"])), "%s opens from a real answer (%s)" % [id, door["if"]])
		var call := closes.trim_prefix("hc_")
		var allowed: Array = ChiefDays.CALL_FLAGS.get(call, [])
		var steps := Doors.steps(id)
		var choose: Dictionary = steps[steps.size() - 1]
		expect(choose.has("choose"), "%s ends in a choice" % id)
		for option: Dictionary in choose.get("choose", []):
			var flag := str(option.get("flag", ""))
			expect(flag in allowed or flag.begins_with("door_"), "%s: %s keeps the call's own flags" % [id, flag])
		expect(not str(door.get("diary", "")).is_empty(), "%s goes in the diary" % id)
	var seen := {}
	for line: Dictionary in Doors.every_line():
		var text := str(line["text"])
		expect(str(line["who"]) not in PAID, "%s has a free voice" % line["who"])
		expect(text.split(" ").size() <= 32 and directions.has(text) and not seen.has(text), "short, directed, once: %s" % text)
		seen[text] = true
	expect(seen.size() >= 15, "a scene each, voiced (%d lines)" % seen.size())


func test_a_door_only_closes_for_the_answer_that_shut_it() -> void:
	var doctor := _doctor(38)
	expect_equal(Doors.swap(doctor, "hc_rao_returns"), "", "told the truth: Dr. Rao still offers to teach")
	doctor.set_flag("candour_hidden")
	doctor.set_flag("candour_late")
	expect_equal(Doors.swap(doctor, "hc_rao_returns"), "", "wrote adhesions, then told her anyway: still open")
	doctor.set_flag("candour_lied")
	expect_equal(Doors.swap(doctor, "hc_rao_returns"), "rao_letter", "lied to her face: shut")
	expect_equal(Doors.swap(doctor, "hc_intern_slip"), "", "another call stays as it was")
	doctor.set_flag("sinha_covered")
	doctor.set_flag("strike_agency")
	expect_equal(Doors.swap(doctor, "hc_intern_slip"), "known_complication", "Mrs. Sinha covered up: Saxena learns to hide")
	expect_equal(Doors.swap(doctor, "hc_grace_cover"), "grace_decided", "the strike broken: Grace decides alone")
	Doors.closed(doctor, "rao_letter")
	Doors.closed(doctor, "rao_letter")
	expect_equal(Record.of_day(doctor, 38, Doors.KIND).size(), 1, "kept once")
	expect(Doors.has_closed(doctor, "rao_letter") and not Doors.has_closed(doctor, "grace_decided"), "the record knows which")
	expect_equal(Doors.diary_line(doctor, 38), str(Doors.all()["rao_letter"]["diary"]), "the diary writes it down")


func test_the_shut_scene_plays_on_the_ward() -> void:
	var doctor := _doctor(38)
	doctor.total_xp = 40000
	doctor.rank_held = Rank.CHIEF
	doctor.set_flag("candour_hidden")
	doctor.set_flag("candour_lied")
	var ward := add_node(Ward.new(doctor)) as Ward
	WardFeelings.hold = true
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
	WardFeelings.hold = false
	ward._talk("hc_rao_returns", "rao")
	expect_equal(ward.conversation, "hc_rao_returns", "still Dr. Rao's call")
	expect(Doors.has_closed(ward.profile, "rao_letter"), "but the door's scene")
	var heard := JSON.stringify(ward.story.runner.history)
	expect(heard.contains("out of habit") or ward.story.is_playing(), "Dr. Rao says why he isn't staying")
	expect(not heard.contains("Teaching. Unpaid."), "and doesn't offer to teach")

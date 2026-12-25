extends TestCase
## The walks through the doctor's own eyes (1.47.0, EyesWalk): the gate on
## the first Monday, three in the morning on the first night, and eleven
## steps to the first family.

const PAID := ["neha", "nair", "mum", "dad", "anu", "family", "bose", "maria", "peter", "rubina", "boy"]


func cleanup() -> void:
	OwnEyes.hold = true
	super()


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Desai"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	return doctor


func _walk(which: String, doctor: PlayerProfile, words: Dictionary = {}) -> EyesWalk:
	var host := Node3D.new()
	add_node(host)
	var walk := EyesWalk.make(which, doctor, words)
	walk.begin(host)
	return walk


## Walks on until the condition holds (or a minute is up).
func _until(walk: EyesWalk, done: Callable) -> bool:
	for frame in 1800:
		if done.call():
			return true
		walk.tick(1.0 / 30.0)
	return done.call()


func test_the_book_hangs_together() -> void:
	var directions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_direction.json"))["lines"]
	var seen := {}
	for entry: Dictionary in EyesWalk.every_line():
		var who := str(entry["say"])
		var text := str(entry["text"])
		expect(StoryBook.cast().has(who) and CastLooks.has(who) and who not in PAID, "%s is somebody with a free voice" % who)
		expect(directions.has(text) and "{" not in text and not seen.has(text), "directed, once: %s" % text)
		expect(text.split(" ").size() <= 24, "short: %s" % text)
		seen[text] = true
	for id: String in EyesWalk.data()["walks"]:
		var last := -1.0
		for beat: Dictionary in EyesWalk.walk(id)["beats"]:
			expect(float(beat["at"]) > last, "%s goes forward" % id)
			last = float(beat["at"])
			for step: Dictionary in beat["steps"]:
				for option: Dictionary in step.get("choose", []):
					expect(option.has("flag") and str(option["text"]).split(" ").size() <= 9, "a short answer that is kept: %s" % option["text"])


func test_the_gate_from_the_stall_to_the_doors() -> void:
	var doctor := _doctor(1)
	var walk := _walk("gate", doctor)
	walk.settle()
	for frame in 60:
		walk.tick(1.0 / 30.0)
	expect_near(walk.at, 0.0, 0.001, "nobody walks without a finger")
	var middle := walk.walk_button.get_global_rect().get_center()
	walk.press(0, middle, true)
	expect(_until(walk, func() -> bool: return not walk.choices.is_empty()), "the chai man stops the doctor")
	var his := walk.find_child("HisChai", true, false) as Node3D
	expect(his != null and his.is_visible_in_tree(), "and he really is holding one out")
	var stopped := walk.at
	for frame in 30:
		walk.tick(1.0 / 30.0)
	expect_near(walk.at, stopped, 0.3, "and they stand there while he waits")
	walk.button("Choice0").pressed.emit()
	expect(doctor.has_flag("gate_chai") and not doctor.has_flag("gate_later"), "the chai is taken")
	expect(_until(walk, func() -> bool: return walk.line.is_empty() and walk.choices.is_empty() and not walk.held()), "he says his piece")
	expect(walk.camera.has_node("HandL"), "a glass in the other hand")
	expect(not his.visible, "one glass, and it's in the doctor's hand now")
	expect(_until(walk, func() -> bool: return not walk.choices.is_empty()), "then the guard")
	expect_equal(str(EyesWalk.walk("gate")["beats"][3]["steps"][1]["text"]).left(8), "Visitors", "who has his own line")
	walk.choose(1)
	expect(_until(walk, func() -> bool: return walk.over), "and in at the doors")
	expect(doctor.has_flag("walk_gate"), "once a career")
	expect(walk.at >= walk.length() - 0.02, "at the glass")
	walk.end()


func test_a_finger_off_the_button_looks_round_and_a_tap_moves_the_talk_on() -> void:
	var walk := _walk("gate", _doctor(1))
	walk.settle()
	var place := Vector2(200, 200)
	walk.press(0, place, true)
	walk.drag(0, Vector2(120, 0))
	walk.tick(0.03)
	var turned := walk.camera.rotation.y
	walk.press(0, place, false)
	walk.press(1, walk.walk_button.get_global_rect().get_center(), true)
	expect(walk.walking(), "the other thumb walks")
	expect(_until(walk, func() -> bool: return not walk.line.is_empty()), "a thought")
	for frame in 20:
		walk.tick(0.03)
	var first := str(walk.line["text"])
	walk.press(2, place, true)
	walk.press(2, place, false)
	expect(walk.line.is_empty() or str(walk.line["text"]) != first, "a tap puts it away")
	expect(absf(turned) < PI + 0.1, "the head has turned")
	walk.press(1, Vector2.ZERO, false)
	expect(not walk.walking(), "and lets go")
	walk.end()


func test_standing_at_the_gate_is_noticed() -> void:
	var walk := _walk("gate", _doctor(1))
	for frame in 420:
		walk.tick(1.0 / 30.0)
	expect(walk.stood >= 12.0, "fourteen seconds of nothing")
	walk._keys = true
	_until(walk, func() -> bool: return not walk.choices.is_empty())
	walk.choose(1)
	var heard := [""]
	_until(walk, func() -> bool:
		if not walk.line.is_empty() and str(walk.line["who"]) == "dagdu" and heard[0].is_empty():
			heard[0] = str(walk.line["text"])
		return not heard[0].is_empty())
	expect(str(heard[0]).begins_with("You've been standing there"), "the guard has seen it: %s" % heard[0])
	walk.end()


func test_three_in_the_morning_the_lights_come_on_as_you_come() -> void:
	var doctor := _doctor(6)
	doctor.minutes = 27 * 60 + 4
	var walk := _walk("night", doctor) as NightWalk
	walk.settle()
	walk.tick(0.5)
	walk.tick(0.5)
	var on := walk.tubes.filter(func(tube: Dictionary) -> bool: return bool(tube["on"])).size()
	expect(on >= 1 and on < walk.tubes.size(), "only the near ones: %d" % on)
	walk._keys = true
	expect(_until(walk, func() -> bool: return not walk.choices.is_empty()), "a woman on a chair")
	walk.choose(0)
	expect(_until(walk, func() -> bool: return walk.sink() < -0.3), "the doctor sits")
	expect(doctor.has_flag("night_sat"), "and it is kept")
	expect(_until(walk, func() -> bool: return walk.over), "the lab takes the tube")
	expect(not walk.camera.has_node("HandR") or (walk.camera.get_node("HandR") as Node).is_queued_for_deletion(), "nothing left to carry")
	expect(not bool(walk.tubes[0]["on"]), "and it is dark behind")
	walk.end()


func test_eleven_steps_and_then_the_family() -> void:
	var doctor := _doctor(6)
	var walk := _walk("family", doctor, {"them": "her"}) as FamilyWalk
	walk._keys = true
	var said := []
	var steps := int(walk.length() / walk.stride)
	expect_equal(steps, 11, "eleven, as it says")
	_until(walk, func() -> bool:
		if not walk.line.is_empty() and str(walk.line["text"]) not in said:
			said.append(str(walk.line["text"]))
		return not walk.choices.is_empty())
	expect(said.any(func(text: String) -> bool: return "about her" in text), "somebody is telling a story about her: %s" % str(said))
	expect(not said.any(func(text: String) -> bool: return "{" in text), "with the words filled in")
	expect_equal(walk.faces[0].mood, AvatarConfig.Mood.HAPPY, "it's still an ordinary evening")
	walk.choose(1)
	expect(_until(walk, func() -> bool: return walk.over), "the door opens")
	expect_equal(walk.faces[0].mood, AvatarConfig.Mood.WORRIED, "and they look up")
	walk.end()


func test_skip_leaves_at_once_and_counts() -> void:
	var doctor := _doctor(1)
	var walk := _walk("gate", doctor)
	walk.button("Skip").pressed.emit()
	expect(_until(walk, func() -> bool: return walk.over), "out")
	expect(doctor.has_flag("walk_gate"), "and not again")
	walk.end()


func test_the_ward_walks_there_and_then_goes_on() -> void:
	OwnEyes.hold = false
	var doctor := _doctor(6)
	var ward := Ward.new(doctor)
	add_node(ward)
	ward.update(0.1)
	var came := [0]
	ward.walk_then("night", {}, func() -> void: came[0] += 1)
	expect(ward.eyes is NightWalk and came[0] == 0, "off down the corridor")
	(ward.eyes as EyesWalk).skip()
	for frame in 40:
		ward.update(0.05)
	expect(ward.eyes == null and came[0] == 1, "and then what comes after")
	ward.walk_then("night", {}, func() -> void: came[0] += 1)
	expect(ward.eyes == null and came[0] == 2, "straight on the second time")
	var night: Array = Ward.DAYS[6]
	expect_equal(night[-1]["walk"], "night", "the last part of the first night")

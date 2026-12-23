extends TestCase
## Room 0 (1.33.0): the keypad on the door with no number, the code in the
## locker pages, and the night Grace shows what she keeps down there.


func _chief(day: int, pages_read: bool = true) -> PlayerProfile:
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
	for page: Dictionary in Diary.locker():
		doctor.day = int(page["found"])
		Diary.morning(doctor)
	if pages_read:
		Diary.read_locker(doctor, Diary.locker().size() - 1)
	doctor.day = day
	return doctor


func _play(doctor: PlayerProfile, steps: Array, tones: Array) -> Array[String]:
	var runner := StoryRunner.new(doctor)
	runner.start(steps)
	var said: Array[String] = []
	for step in 200:
		var event := runner.next()
		match str(event["type"]):
			"line":
				said.append(str(event["text"]))
			"choice":
				var options: Array = event["options"]
				var index := 0
				for number in options.size():
					if str((options[number] as Dictionary).get("tone", "")) in tones:
						index = number
				runner.choose(index)
			"end":
				break
	return said


func test_the_code_is_in_the_pages_and_the_worn_buttons() -> void:
	var pages := " ".join(Diary.locker().map(func(page: Dictionary) -> String: return str(page["text"])))
	expect(pages.contains("Room zero"), "the last page names the room")
	expect(pages.contains("Day 38. Bed 6 died last night."), "and the night Mr. Shetty died, on bed six")
	var door := str(RoomZero.keypad()["door"])
	for digit: String in RoomZero.CODE.split(""):
		expect(door.contains(digit), "button %s is worn" % digit)
	for text: String in [door, str(RoomZero.keypad()["right"]), str(RoomZero.keypad()["inside"])]:
		expect(not text.contains(RoomZero.CODE), "nobody writes the code down")
	var lines := RoomZero.steps().filter(func(step: Dictionary) -> bool: return step.has("say"))
	for line: Dictionary in lines:
		expect(not str(line["text"]).contains("0638") and not str(line["text"]).to_lower().contains("zero six"),
			"Grace never says it either")


func test_the_keypad_lights_for_a_chief_who_read_the_last_page() -> void:
	expect(not RoomZero.lit(_chief(40, false)), "not before the last page is read")
	var early := _chief(48)
	early.rank_held = Rank.HEAD_OF_DEPARTMENT
	early.total_xp = LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[Rank.HEAD_OF_DEPARTMENT]) + 10
	expect(not RoomZero.lit(early), "not before the Chief's chair")
	var chief := _chief(48)
	expect(RoomZero.lit(chief), "lit")
	expect(HospitalPlaces.words(chief, "room0").contains("light is on"), "the map says so")
	expect(not RoomZero.try_code(chief, "6380"), "a wrong order does nothing")
	expect_equal(RoomZero.wrong_line(chief), str(RoomZero.keypad()["wrong"][0]), "but the light blinks")
	RoomZero.try_code(chief, "3860")
	expect_equal(RoomZero.wrong_line(chief), str(RoomZero.keypad()["wrong"][1]), "a new reply each time")
	expect(RoomZero.try_code(chief, RoomZero.CODE), "Room zero, bed six, Day 38")
	expect(RoomZero.is_open(chief), "open")
	expect(not RoomZero.try_code(chief, RoomZero.CODE), "once")
	expect(HospitalPlaces.words(chief, "room0").contains("after your shift"), "Grace said after the shift")


func test_the_phone_keypad_opens_the_door() -> void:
	var chief := _chief(48)
	var phone := add_node(PhonePanel.new(chief)) as PhonePanel
	phone._show("maps")
	expect(phone.find_child("Place_room0", true, false) != null, "Room 0 is on the map")
	phone._go("room0", "")
	expect_equal(phone.page, "room0", "the keypad page")
	for digit: String in ["9", "9"]:
		phone._press_room0_key(digit, phone.page_arg)
	expect_equal(phone.page_arg, "99", "two pressed")
	phone._press_room0_key("C", phone.page_arg)
	expect_equal(phone.page_arg, "", "cleared")
	for digit: String in ["1", "2", "3", "4"]:
		phone._press_room0_key(digit, phone.page_arg)
	expect_equal(phone.page_arg, "!wrong", "a wrong code")
	expect(phone.find_child("Wrong", true, false) != null, "says so")
	for digit: String in RoomZero.CODE.split(""):
		expect(phone.find_child("Key" + digit, true, false) != null, "key %s is there" % digit)
		phone._press_room0_key(digit, "" if phone.page_arg.begins_with("!") else phone.page_arg)
	expect_equal(phone.page_arg, "!right", "the lock clicks")
	expect(RoomZero.is_open(chief), "and stays open")
	expect(phone.find_child("Key0", true, false) == null, "no keypad once it's open")
	phone.back()
	expect_equal(phone.page, "maps", "back to the map")


func test_the_night_in_room_zero() -> void:
	var chief := _chief(48)
	expect(RoomZero.tonight(chief, 48).is_empty(), "nothing while it's locked")
	RoomZero.try_code(chief, RoomZero.CODE)
	var waiting := RoomZero.tonight(chief, 48)
	expect_equal(str(waiting.get("with", "")), "grace", "Grace is waiting")
	expect_equal(str(waiting.get("place", "")), "dark", "in the dark")
	var cast := StoryBook.cast()
	var problems := StoryRunner.validate(RoomZero.steps(), cast, Ward.ACTIONS + StoryPlayer.GENERIC + ["shot"], "room0")
	expect(problems.is_empty(), "%s" % [problems])
	chief.set_count(AfterHours.NEXT, 999)
	var evening := add_node(Evening.new(chief, 48, 19 * 60)) as Evening
	expect_equal(evening.after.get("talk"), RoomZero.TALK, "the evening starts in Room 0")
	var grace := Standing.value(chief, "public")
	expect(Autoplay.until(evening, func() -> bool: return evening.phase == "menu", 0, 0.8, 600.0), "and goes on to the menu")
	expect(RoomZero.visited(chief), "the night happened")
	expect(RoomZero.tonight(chief, 49).is_empty(), "once")
	expect(not RoomZero.choice(chief).is_empty(), "and the Chief decided (%s)" % RoomZero.choice(chief))
	expect(Standing.value(chief, "public") >= grace or RoomZero.choice(chief) != "room0_family", "the town hears")
	expect(HospitalPlaces.words(chief, "room0").contains("kettle"), "the map remembers the kettle")
	expect(not RoomZero.diary_line(chief, 48).is_empty(), "a diary line that night")


func test_each_answer_has_its_text_days_later() -> void:
	for tone: String in ["The family", "The record", "Not yet"]:
		var chief := _chief(50)
		RoomZero.try_code(chief, RoomZero.CODE)
		_play(chief, RoomZero.steps(), [tone, "Bed six"])
		AfterHours.mark_played(chief, RoomZero.TALK, 50)
		var picked := RoomZero.choice(chief)
		expect(not picked.is_empty(), tone)
		var text: Dictionary = RoomZero.data()["texts"][picked]
		chief.day = 50 + int(text["after"]) - 1
		expect(RoomZero.items(chief).is_empty(), "%s: not yet" % tone)
		chief.day = 50 + int(text["after"])
		var items := RoomZero.items(chief)
		expect_equal(items.size(), 1, "%s: the text arrives" % tone)
		if not items.is_empty():
			expect_equal(str(items[0]["from"]), str(text["from"]), "from %s" % text["from"])
		chief.day = 70
		expect(RoomZero.items(chief).is_empty(), "%s: gone from the week's phone" % tone)
	var away := _chief(ChiefDays.ROUNDS_FROM + 1)
	RoomZero.try_code(away, RoomZero.CODE)
	expect(RoomZero.tonight(away, ChiefDays.ROUNDS_FROM + 1).is_empty(), "never while Grace is on leave")

extends TestCase
## The doctor goes down (physics for your doctor, step 3): a fall and the
## getting up, in time and on their own feet again; never with something on
## screen and at most once a day; the rare faint and when it may come; the
## story waiting for the doctor; and what is said about it (once each, and
## only by a nurse who is there).

const STEP := 1.0 / 30.0
const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 900
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	return doctor


func _night(doctor: PlayerProfile, hours: float, ate: bool) -> void:
	doctor.set_count(Life.BED_DAY, doctor.day)
	doctor.set_count(Life.BED, 24 * 60 + int(Life.rule("wake", 390)) - int(hours * 60.0))
	doctor.set_count(Life.ATE, 1 if ate else 0)


## A ward on Day 15 after three hours' sleep, the doctor free to walk.
func _ward(ate: bool = true) -> Ward:
	var doctor := _doctor(15)
	_night(doctor, 3.0, ate)
	var ward := add_node(Ward.new(doctor)) as Ward
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
	if ward.monsoon != null:
		ward.monsoon.slips = 1
	return ward


## Plays until the fall is over; the seconds it took.
func _until_up(ward: Ward) -> float:
	var took := 0.0
	while ward.fall != null and took < 20.0:
		ward.update(STEP)
		took += STEP
	return took


func test_down_then_up_on_their_own_feet_in_time() -> void:
	var ward := _ward()
	var falls_before := ward.profile.count("falls", 0)
	expect(ward._fall("slip", Vector3(1, 0, 0) * Ward.SLIP_FALL), "the feet go")
	expect_equal(ward.mode, "fall", "the doctor is busy falling")
	expect(ward.player.ragdoll != null, "the body goes limp")
	expect(not ward.player.unconscious, "eyes open for a slip: you see the ceiling coming")
	var took := _until_up(ward)
	expect(took <= DoctorFall.longest("slip") + STEP * 1.5, "up in %.2f s" % took)
	expect(took < 3.0, "a slip is over in under three seconds (%.2f s)" % took)
	expect_equal(ward.mode, "walk", "walking again")
	expect(ward.player.ragdoll == null, "the character poses itself again")
	expect(not ward.player.unconscious, "awake")
	var hips := ward.player.joint("Hips").position
	expect_near(hips.y, AvatarRig.HIP_HEIGHT, 0.01, "standing up straight")
	expect(ward.player.joint("Model").rotation.length() < 0.01, "not leaning over")
	expect_near(ward.player.joint("Head").scale.x, ward.player.joint("Head").scale.y, 0.001, "the head is its own shape")
	expect(ward.walk_area.is_walkable(Vector2(ward.player.position.x, ward.player.position.z)),
		"somewhere the doctor can walk from (%s)" % ward.player.position)
	expect_equal(ward.profile.count("falls", 0), falls_before + 1, "counted")
	# And the doctor can walk away from it.
	ward._send("you", Vector3(2.0, 0, 0.3), Ward.WALK_SPEED)
	var frames := 0
	while ward.is_walking("you") and frames < 600:
		ward.update(STEP)
		frames += 1
	expect(not ward.is_walking("you"), "walks off after it")


func test_at_most_once_a_day() -> void:
	var ward := _ward()
	expect(ward._fall("slip", Vector3(60, 0, 0)), "the first fall")
	expect(not ward._fall("slip", Vector3(60, 0, 0)), "not while falling")
	_until_up(ward)
	expect(not ward._fall("slip", Vector3(60, 0, 0)), "not again today")
	expect(not ward._fall("faint", Vector3(0, 0, 25)), "not even a faint")
	ward.profile.day += 1
	expect(ward._fall("faint", Vector3(0, 0, 25)), "another day, another floor")
	expect(ward.player.unconscious, "a faint: out cold")
	_until_up(ward)


func test_never_with_something_on_screen() -> void:
	var ward := _ward()
	for busy: String in ["story", "talk", "task", "code"]:
		ward.mode = busy
		expect(not ward._fall("slip", Vector3(60, 0, 0)), "never in the middle of %s" % busy)
	ward.mode = "walk"
	var place := ward.place
	ward.place = "theatre"
	expect(not ward._fall("slip", Vector3(60, 0, 0)), "only on the ward or in casualty")
	ward.place = place
	ward.hud.open_phone()
	expect(not ward._fall("slip", Vector3(60, 0, 0)), "not with the phone up")
	ward.hud.close_phone()
	expect(ward.fall == null and ward.profile.count("fall_day", -1) != ward.profile.day, "none of that used up today's")
	expect(ward._fall("slip", Vector3(60, 0, 0)), "and with nothing on screen, it can")
	_until_up(ward)


func test_the_story_waits_for_the_doctor_to_get_up() -> void:
	var ward := _ward()
	ward._beat_in = 0.5
	ward._fall("slip", Vector3(60, 0, 0))
	for frame in 30:
		ward.update(STEP)
	expect_near(ward._beat_in, 0.5, 0.0001, "no story beat while on the floor")
	_until_up(ward)
	ward.update(STEP)
	expect(ward._beat_in < 0.5, "then it carries on")


func test_a_new_day_or_stop_hands_the_doctor_back() -> void:
	for at: float in [0.2, 1.8, 2.3]:
		var ward := _ward()
		ward._fall("slip", Vector3(60, 0, 0))
		var clock := 0.0
		while clock < at:
			ward.update(STEP)
			clock += STEP
		var fall := ward.fall
		fall.stop()
		expect(fall.done(), "stopped at %.1f s" % at)
		expect(ward.player.ragdoll == null and not ward.player.unconscious, "on their feet (%.1f s)" % at)
		expect_near(ward.player.joint("Hips").position.y, AvatarRig.HIP_HEIGHT, 0.01, "hips back up (%.1f s)" % at)
		ward.update(STEP)
		expect(ward.fall == null and ward.mode == "walk", "and walking (%.1f s)" % at)


func test_a_faint_only_after_a_terrible_night_with_no_dinner_and_rarely() -> void:
	var ward := _ward(false)
	var doctor := ward.profile
	var fainting := 0
	var days := 0
	for day in range(16, 76):
		doctor.day = day
		_night(doctor, 3.0, false)
		doctor.set_count("faint_day", -100)
		ward._plan_falls()
		days += 1
		if ward.faint_in > 0.0:
			fainting += 1
			expect(ward.faint_in >= Ward.FAINT_AFTER.x and ward.faint_in <= Ward.FAINT_AFTER.y,
				"after some walking (%.0f s)" % ward.faint_in)
	expect(fainting > days / 4 and fainting < days * 3 / 4, "about half such days (%d of %d)" % [fainting, days])
	var never := 0
	for day in range(16, 76):
		doctor.day = day
		doctor.set_count("faint_day", -100)
		_night(doctor, 3.0, true)
		ward._plan_falls()
		never += 1 if ward.faint_in > 0.0 else 0
		_night(doctor, 5.5, false)
		ward._plan_falls()
		never += 1 if ward.faint_in > 0.0 else 0
		_night(doctor, 3.0, false)
		doctor.set_count("faint_day", day - Ward.FAINT_GAP + 1)
		ward._plan_falls()
		never += 1 if ward.faint_in > 0.0 else 0
	expect_equal(never, 0, "never after dinner, after a fair night, or within %d days of the last" % Ward.FAINT_GAP)


func test_the_faint_comes_while_walking() -> void:
	var ward := _ward(false)
	ward.faint_in = 0.3
	ward.update(STEP * 15)
	expect(ward.faint == null and ward.fall == null, "standing still, the clock waits")
	ward._send("you", Vector3(3.0, 0, 0.3), Ward.WALK_SPEED)
	var frames := 0
	while ward.faint == null and frames < 60:
		ward.update(STEP)
		frames += 1
	expect(ward.faint != null and ward.faint.stage == "warn", "first the world goes grey, while walking (1.27.0)")
	while ward.fall == null and frames < 400:
		ward.update(STEP)
		frames += 1
	expect(ward.fall != null and ward.fall.kind == "faint", "then down")
	expect(ward.player.unconscious, "eyes shut")
	expect(not ward.is_walking("you"), "the walk is called off")
	var took := _until_up(ward)
	var most := Faint.BLACK + Faint.EYES + Faint.LYING + DoctorFall.KNEEL_TIME * Faint.GET_UP_SLOW \
		+ DoctorFall.STAND_TIME * Faint.GET_UP_SLOW
	expect(took <= most + STEP * 2.0, "out, coming round, then slowly up (%.1f s)" % took)
	expect(not ward.player.unconscious and ward.mode == "walk", "awake and walking")


func test_sitting_down_and_getting_up() -> void:
	var ward := _ward()
	ward._routes.erase("you")
	ward.mode = "fall"
	ward.fall = DoctorFall.sit(ward.player, ward)
	expect_equal(ward.fall.stage, "sitting", "going down on purpose")
	expect(ward.player.ragdoll == ward.fall, "posed by the sitting")
	for frame in int((DoctorFall.SIT_TIME + 0.1) / STEP):
		ward.fall.tick(STEP)
	expect_equal(ward.fall.stage, "sat", "sat")
	var hips := ward.player.joint("Hips").position.y
	expect(hips < 0.2, "on the floor (%.2f m)" % hips)
	for frame in 30:
		ward.fall.tick(STEP)
	expect_equal(ward.fall.stage, "sat", "and stays sat until told")
	ward.fall.get_up(1.5)
	var took := _until_up(ward)
	expect(took <= (DoctorFall.KNEEL_TIME + DoctorFall.STAND_TIME) * 1.5 + STEP * 2.0, "up slowly (%.2f s)" % took)
	expect_near(ward.player.joint("Hips").position.y, AvatarRig.HIP_HEIGHT, 0.01, "standing")
	expect(ward.player.joint("Model").rotation.length() < 0.01, "not leaning over")
	expect_equal(ward.mode, "walk", "walking again")


func test_what_is_said_once_each_and_only_by_who_is_there() -> void:
	var book: Dictionary = StoryBook.chapter("physics")["falls"]
	for kind: String in ["slip", "faint", "sit"]:
		var doctor := _doctor(15)
		var narrations: Array = book[kind]
		var nurses: Array = book[kind + "_said"]
		var heard := {}
		var nurse_lines := 0
		for index in narrations.size() + 2:
			var who: Array = ["grace", "priya"] if index % 2 == 0 else []
			var text := DoctorFall.told(doctor, kind, who)
			doctor.day += 1
			if index >= narrations.size():
				expect(text.is_empty(), "%s: then the falls go by without a word" % kind)
				continue
			expect(not text.is_empty() and not heard.has(text), "%s %d is new: %s" % [kind, index, text])
			heard[text] = true
			if who.is_empty():
				expect(not text.contains("\""), "%s: nobody there, nobody speaks: %s" % [kind, text])
			elif text.contains("\""):
				nurse_lines += 1
				expect(text.contains("Sister Grace: ") or text.contains("Priya: "), "%s: said by the nurse: %s" % [kind, text])
		expect(nurse_lines > 0, "%s: a nurse who's there has something to say" % kind)
		for entry: Dictionary in nurses:
			expect(str(entry["say"]) in ["grace", "priya"], "a nurse says it: %s" % entry)
			expect(not str(entry["text"]).contains("—"), "no long dashes: %s" % entry["text"])
		var told := DoctorFall.told_with_voice(_doctor(15), kind, ["priya"])
		expect_equal(str(told[1][1]), "priya", "%s: her line is played in her voice" % kind)
		expect(str(told[0]).ends_with("Priya: \"%s\"" % told[1][0]), "%s: the words heard are the words shown" % kind)
		expect((DoctorFall.told_with_voice(_doctor(15), kind, [])[1] as Array).is_empty(), "%s: the narration is text only" % kind)


func test_fall_lines_suit_any_doctor() -> void:
	var book: Dictionary = StoryBook.chapter("physics")["falls"]
	var seen := {}
	for pool: String in book:
		if pool.begins_with("_"):
			continue
		var lines: Array = []
		for line: Variant in book[pool]:
			lines.append(line["text"] if line is Dictionary else line)
		for line: Variant in lines:
			var text := str(line)
			expect(not seen.has(text), "said once in the whole list: %s" % text)
			seen[text] = true
			var lower := " " + text.to_lower() + " "
			for word: String in ["sahib", "saab", " sir", "madam", "bhaiya", "didi", " bhai", " he ", " she ", " his ", " her "]:
				expect(not lower.contains(word), "no man-or-woman word for the doctor in: %s" % text)
			expect(not text.contains("—") and not text.contains("–"), "no long dashes: %s" % text)

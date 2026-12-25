extends TestCase
## A tired doctor knocks things over (stage 29, physics): only on a bad
## night's sleep, at most once a day, a roll each time the doctor comes
## near, and the nurses' lines each said once in a career.

const STEP := 1.0 / 30.0
const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]


func _tired(profile: PlayerProfile, hours: float) -> void:
	profile.set_count(Life.BED_DAY, profile.day)
	profile.set_count(Life.BED, 24 * 60 + int(Life.rule("wake", 390)) - int(hours * 60.0))
	profile.set_count(Life.ATE, 1)


func test_only_a_tired_doctor_spills_and_more_so_the_more_tired() -> void:
	expect_equal(Spills.chance(0.0), 0.0)
	expect_equal(Spills.chance(Spills.TIRED_FROM - 0.01), 0.0, "a decent night: never")
	expect(Spills.chance(0.6) > 0.0 and Spills.chance(1.0) > Spills.chance(0.6), "worse with less sleep")
	expect(Spills.chance(1.0) <= 0.8, "never certain")
	var profile := PlayerProfile.new()
	profile.day = 9
	_tired(profile, 7.5)
	expect_equal(Life.tremor(profile), 0.0, "seven and a half hours is fine")
	_tired(profile, 3.0)
	expect(Life.tremor(profile) >= 0.9, "three hours is not")


func _room() -> Array:
	var room := add_node(Node3D.new()) as Node3D
	var prop := LooseProp.make("chai")
	prop.position = Vector3(0, 1.0, 0)
	room.add_child(prop)
	var spills := Spills.new()
	spills.track(prop, "ward")
	return [spills, prop]


func test_one_roll_each_time_the_doctor_comes_near_and_one_spill_a_day() -> void:
	var made := _room()
	var spills: Spills = made[0]
	var prop: LooseProp = made[1]
	spills.new_day(9, 4242)
	expect(spills.check(0.3, Vector3(0.2, 0, 0.3), "ward") == null, "not when rested")
	# Standing next to it for a long time is one roll, not one a frame.
	var rolls := 0
	var knocked: LooseProp = null
	for pass_number in 40:
		for frame in 10:
			var hit := spills.check(1.0, Vector3(0.2, 0, 0.3), "ward")
			if hit != null:
				knocked = hit
				rolls += 1
		spills.check(1.0, Vector3(5.0, 0, 5.0), "ward")
	expect(knocked == prop, "tired enough, sooner or later it goes over")
	expect_equal(rolls, 1, "once a day at most")
	expect(spills.check(1.0, Vector3(0.2, 0, 0.3), "casualty") == null, "only things in the room the doctor is in")
	var again := Spills.new()
	again.track(prop, "ward")
	again.new_day(9, 4242)
	var first := -1
	for pass_number in 40:
		if again.check(1.0, Vector3(0.2, 0, 0.3), "ward") != null:
			first = pass_number
			break
		again.check(1.0, Vector3(5.0, 0, 5.0), "ward")
	expect(first >= 0, "the same day spills the same way")


func test_the_nurses_say_each_line_once_and_it_always_fits_what_fell() -> void:
	var profile := PlayerProfile.new()
	profile.day = 9
	var heard := {}
	for round_number in 12:
		# One spill a day at most: a line heard on an earlier day isn't said again.
		profile.day += 1
		var told := Spills.told(profile, "chai", "ward", ["grace", "priya"])
		var text := str(told[0])
		expect(text.begins_with(str(Spills.data()["spill_text"]["chai"])), "the narration first: " + text)
		expect(not heard.has(text) or (told[1] as Array).is_empty(), "no nurse's line twice: " + text)
		heard[text] = true
		if not (told[1] as Array).is_empty():
			expect((told[1] as Array)[1] in ["grace", "priya"], "said by a nurse who's here")
	profile.day += 1
	var quiet := Spills.told(profile, "chai", "ward", ["grace", "priya"])
	expect((quiet[1] as Array).is_empty() and str(quiet[0]).ends_with(str(Spills.data()["spill_quiet"])),
		"once they're all used, the spill goes by quietly")
	var grace_away := PlayerProfile.new()
	grace_away.day = 9
	var told := Spills.told(grace_away, "files", "ward", ["priya"])
	expect_equal((told[1] as Array)[1], "priya", "on Grace's day off, Priya")
	# Casualty's nurse only talks about what actually fell.
	var casualty: Dictionary = Spills.data()["casualty"]
	for line: String in casualty["tray"]:
		expect(not line.contains("sorted") and not line.contains("files"), "a tray line: " + line)
	for line: String in casualty["files"]:
		expect(not line.contains("tray"), "a files line: " + line)
	for kind: String in Spills.data()["spills"]:
		for entry: Dictionary in Spills.data()["spills"][kind]:
			var line := str(entry["text"])
			expect(not line.contains("—") and not line.contains("–"), "no dashes: " + line)
			if kind == "chai":
				expect(not line.contains("file"), "a chai line: " + line)
			else:
				expect(not line.contains("chai"), "a files line: " + line)


func _ward(day: int) -> Ward:
	var doctor := PlayerProfile.new()
	doctor.name = "Asha Verma"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	return add_node(Ward.new(doctor)) as Ward


func test_on_the_ward_the_chai_goes_over_and_is_back_next_morning() -> void:
	var ward := _ward(12)
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
	_tired(ward.profile, 3.0)
	var chai: LooseProp = null
	for entry in ward.spills.props:
		if (entry["prop"] as LooseProp).kind == "chai":
			chai = entry["prop"]
	expect(chai != null, "a glass of chai on the counter")
	ward._toasts.clear()
	var spilled := false
	for pass_number in 30:
		# Walk past the end of the counter and away again.
		ward.player.position = Vector3(chai.global_position.x - 0.4, 0, chai.global_position.z + 0.3)
		ward.player.moving = 1.0
		ward.update(STEP)
		if chai.knocked:
			spilled = true
			break
		ward.player.position = Vector3(-6.0, 0, 0.5)
		ward.update(STEP)
	expect(spilled, "a doctor on three hours' sleep knocks it over")
	expect(ward.toasts_waiting().any(func(text: String) -> bool: return text.contains("chai")), "and hears about it")
	expect_equal(ward.profile.count("spills"), 1)
	ward.spills.new_day(13, 4242)
	expect(not chai.knocked and chai.freeze, "back on the counter the next morning")


func test_a_tired_doctor_drinks_the_chai_and_then_there_is_none_to_spill() -> void:
	WardFeelings.hold = true
	var ward := _ward(12)
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
	ward._walk_to_glass()
	Autoplay.until(ward, func() -> bool: return not ward._routes.has("you"), Autoplay.pick_tones(CAREFUL), null, 12.0)
	expect(ward.glass.visible, "a rested doctor leaves it for somebody else")
	_tired(ward.profile, 3.0)
	var shaky := Life.tremor(ward.profile)
	ward._walk_to_glass()
	Autoplay.until(ward, func() -> bool: return Life.glass_today(ward.profile), Autoplay.pick_tones(CAREFUL), null, 12.0)
	expect(Life.glass_today(ward.profile), "walked over and drank it")
	expect_equal(ward.player.held("R"), "glass", "from a glass in the hand")
	expect(not ward.glass.visible, "the one off the counter")
	expect(Life.tremor(ward.profile) < shaky * 0.5, "and the hands are steadier")
	for frame in 90:
		ward.update(1.0 / 30.0)
	expect_equal(ward.player.held("R"), "", "the glass is put down again")
	for step in 200:
		var fell := ward.spills.check(1.0, ward.glass.global_position + Vector3(2.0 * float(step % 2), 0, 0), "ward")
		expect(fell != ward.glass, "nobody knocks over a glass that isn't there")


func test_every_spoken_spill_line_has_a_recording() -> void:
	VoiceBank.reset()
	var missing := []
	for line: Dictionary in Spills.spoken_lines():
		if VoiceBank.find(str(line["who"]), str(line["text"])).is_empty():
			missing.append("%s: %s" % [line["who"], line["text"]])
	expect(Spills.spoken_lines().size() >= 9, "the nurses' lines are listed")
	expect_equal(missing.size(), 0, "every nurse's spill line is recorded; missing e.g. %s" % [missing.slice(0, 3)])

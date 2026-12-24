extends TestCase
## Ward 4's story patients at life size (1.38.0): the bed the story sends the
## doctor to, through their own eyes, on the drawn ward and in the player's
## own room through a pretend phone. The talk goes on at the bed, a history
## is taken face to face, leaning in examines, sitting down is noticed, and
## nobody ever stands in the doctor's place.

const STEP := 1.0 / 30.0

var _said_hold := GameSettings.current.bedside


func cleanup() -> void:
	TableView.link_override = null
	GameSettings.current.bedside = _said_hold
	RoomGuard.agreed = false
	RoomGuard.outside = false
	RoomGuard.sitting = false
	RoomGuard.on_feet = 0.0
	Speech.come_from(0.0, true)
	super()


func _no_camera() -> void:
	var none := FakeTableLink.new()
	none.said = "unsupported"
	TableView.link_override = none


func _phone(outside: bool = false) -> FakeTableLink:
	RoomGuard.agreed = true
	RoomGuard.outside = outside
	RoomGuard.on_feet = 0.0
	var phone := FakeTableLink.new()
	phone.flat = Rect2(-4, -4, 8, 8)
	phone.said = "seeing"
	phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), false)
	TableView.link_override = phone
	return phone


func _with_a_sofa(phone: FakeTableLink) -> void:
	phone.things = [AABB(Vector3(0.3, 0, -2.4), Vector3(1.7, 0.85, 0.25))]
	phone.ground = [[Rect2(0.3, -2.15, 1.7, 0.65), 0.45]]


func _run(ward: Ward, seconds: float, phone: FakeTableLink = null) -> void:
	for frame in int(seconds / STEP):
		if phone != null:
			phone.take(false)
		ward.update(STEP)


func _until(ward: Ward, done: Callable, seconds: float = 20.0, phone: FakeTableLink = null) -> bool:
	for frame in int(seconds / STEP):
		if bool(done.call()):
			return true
		if phone != null:
			phone.take(false)
		ward.update(STEP)
	return bool(done.call())


## The ward on a day, the doctor at the bed the story has just sent them to.
func _ward(day: int, beat: String, flags: Array = []) -> Ward:
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won", "casualty_intro", "beds_checked", "rider_treated"] + flags:
		doctor.set_flag(flag)
	if day >= WardStory.FIRST_DAY:
		doctor.set_flag("promoted")
		doctor.set_flag("jump_%d" % WardStory.FIRST_DAY)
	GameSettings.current.bedside = false
	var ward := add_node(Ward.new(doctor)) as Ward
	ward.set_process(false)
	Autoplay.skip_to(ward, beat)
	_run(ward, 0.3)
	expect_equal(str(ward.beat().get("id", "")), beat)
	if ward.mode == "walk":
		ward.player.position = ward.bed(ward._go_place()).mark("side")
		ward.go_to(ward._go_place())
	expect(_until(ward, func() -> bool: return ward.is_talking() and not ward.round_bed().is_empty()), "talking at the bed")
	return ward


## Steps to that bed, and puts it down if there is a pretend phone.
func _at_the_bed(ward: Ward, phone: FakeTableLink = null) -> InsideRound:
	ward.step_to_round()
	var inside := ward.rounds
	expect(inside != null and inside.showing(), "at the bed")
	if phone != null:
		phone.straight_in(inside.view)
		_run(ward, 4.0, phone)
		expect(inside.view.can_place(), "there is floor for a bed")
		inside.tap(Vector2(400, 200))
		expect(inside.view.placed and not inside.view.drawn, "the bed stands on it")
	_run(ward, 1.2, phone)
	return inside


func _go(ward: Ward, phone: FakeTableLink, at: Vector3, look: Vector3) -> void:
	var inside := ward.rounds
	var from := phone.at.origin
	var to := inside.view.in_room(at)
	var frames := maxi(1, int(from.distance_to(to) / 0.6 / STEP))
	for frame in frames:
		phone.hold_at(from.lerp(to, (frame + 1.0) / frames), inside.view.in_room(look), false)
		ward.update(STEP)


## Taps through a talk, taking the first answer each time.
func _through_the_talk(ward: Ward, phone: FakeTableLink = null) -> void:
	for turn in 60:
		if not ward.is_talking():
			return
		if ward.talk_ui.is_choosing():
			ward.story.choose(0)
		else:
			ward.talk_ui.finish_typing()
			ward.talk_ui.tap()
		_run(ward, 0.3, phone)


func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- At the bed ---------------------------------------------------------------------------

func test_a_ward_patient_is_seen_from_the_doctors_own_eyes() -> void:
	_no_camera()
	var ward := _ward(5, "kunal")
	_run(ward, 0.3)
	expect(ward._to_bed.visible, "the way to the bedside, beside the talk")
	var inside := _at_the_bed(ward)
	expect(inside.view.drawn, "no camera, no problem: the ward is drawn")
	expect(not ward._to_bed.visible, "no way to where they are already")
	expect(ward.camera.global_position.distance_to(inside.global_transform * inside.view.eyes().origin) < 0.05, "through their eyes")
	expect_near(ward.camera.global_position.y, InsideView.EYES, 0.06, "standing up")
	expect(not ward.camera.is_position_behind(inside.to_global(inside.face_point())), "looking at the patient")
	expect_equal(inside.patient_id(), "kunal")
	ward.talk_ui.finish_typing()
	_run(ward, 0.2)
	expect(inside.bar.spoken().begins_with("Finally!"), "what they say stands beside them: %s" % inside.bar.spoken())
	expect(ward.is_talking(), "and the talk goes on as it does on the ward")
	ward.talk_ui.tap()
	_run(ward, 0.6)
	expect(not inside.bar.spoken().begins_with("Finally!") or ward.talk_ui.is_choosing(), "a tap goes on with it")


func test_the_bed_stands_on_the_players_own_floor() -> void:
	var phone := _phone()
	var ward := _ward(4, "rohit")
	ward.step_to_round()
	var inside := ward.rounds
	_run(ward, 1.0, phone)
	expect(inside.waits(), "first the floor")
	var line := str(ward.talk_ui.spoken_line()["text"])
	expect(not ward.talk_ui.visible or not ward.talk_ui.is_open() or ward.talk_ui.modulate.a < 0.1 or inside._hushed, "no talk over an empty floor")
	_run(ward, 4.0, phone)
	expect(inside.view.placed, "down it goes, by itself")
	_run(ward, 0.5, phone)
	expect_equal(str(ward.talk_ui.spoken_line()["text"]), line, "nobody talked to the wallpaper meanwhile")
	expect(not inside.waits(), "and now there is a patient to talk to")
	expect(not ward.bed(inside.bed.id).visible, "one bed, not two in one place")
	expect(not inside._walls.visible, "their walls, not the hospital's")


func test_everybody_makes_room_for_the_doctor_and_goes_back() -> void:
	_no_camera()
	var ward := _ward(7, "joseph")
	var before := {}
	for id: String in ["maria", "peter", "joseph"]:
		before[id] = ward.rig_for(id).position
	var inside := _at_the_bed(ward)
	var here := inside.at_the_bed()
	expect("maria" in here and "peter" in here, "the family is at the bed: %s" % [here])
	for id: String in here:
		var at := inside.to_local(ward.rig_for(id).global_position)
		expect(_apart(at, inside._you()) > 0.5, "%s isn't where the doctor stands" % id)
		expect(at.z < 0.0 or absf(at.x) > 1.0, "%s has the other side or the foot: %s" % [id, at])
		for other: String in here:
			if other != id:
				expect(_apart(ward.rig_for(id).global_position, ward.rig_for(other).global_position) > 0.38, "%s and %s apart" % [id, other])
	ward.leave_round()
	_run(ward, 0.3)
	expect(ward.rounds == null, "back on the ward")
	expect(ward.bed("bed6").visible and not ward.bed("bed6").turned, "its bed is back, as it was")
	for id: String in before:
		expect(ward.rig_for(id).position.distance_to(before[id]) < 0.3, "%s is where they were" % id)
	expect(ward.is_talking(), "in the same talk")


func test_it_is_remembered() -> void:
	_no_camera()
	var ward := _ward(5, "kunal")
	_at_the_bed(ward)
	expect(GameSettings.current.bedside, "from now on patients are seen this way")
	ward.leave_round()
	expect(not GameSettings.current.bedside, "or not")


func test_the_story_brings_the_doctor_to_the_bed_by_itself() -> void:
	_no_camera()
	var ward := _ward(4, "rohit")
	_through_the_talk(ward)
	GameSettings.current.bedside = true
	Autoplay.skip_to(ward, "lakshmi")
	_run(ward, 0.3)
	ward.player.position = ward.bed(ward._go_place()).mark("side")
	ward.go_to(ward._go_place())
	expect(_until(ward, func() -> bool: return ward.is_talking()), "a talk")
	expect(ward.rounds != null and ward.rounds.showing(), "and nobody has to ask twice")
	expect_equal(ward.rounds.patient_id(), "lakshmi")


func test_nobody_starts_talking_before_there_is_a_bed() -> void:
	_no_camera()
	var ward := _ward(4, "rohit")
	_through_the_talk(ward)
	var phone := _phone()
	GameSettings.current.bedside = true
	Autoplay.skip_to(ward, "lakshmi")
	_run(ward, 0.3, phone)
	ward.player.position = ward.bed(ward._go_place()).mark("side")
	ward.go_to(ward._go_place())
	expect(_until(ward, func() -> bool: return ward.rounds != null and ward.rounds.waits(), 20.0, phone), "looking for a floor")
	_run(ward, 0.6, phone)
	expect(not ward.story.is_playing(), "Priya holds her line")
	_run(ward, 4.0, phone)
	expect(ward.rounds.view.placed and ward.story.is_playing(), "and says it once there is somebody to say it about")


func test_the_table_and_the_bed_are_not_out_together() -> void:
	_no_camera()
	var ward := _ward(5, "kunal")
	var inside := _at_the_bed(ward)
	expect(not ward.tabletop.on(), "no table")
	expect(inside.showing(), "a bed")
	ward.tabletop.toggle()
	_run(ward, 0.4)
	expect(not (ward.tabletop.on() and ward.rounds != null and ward.rounds.showing()), "one or the other")


# --- History and examination ----------------------------------------------------------------

func test_a_history_is_taken_face_to_face() -> void:
	_no_camera()
	var ward := _ward(4, "lakshmi")
	var inside := _at_the_bed(ward)
	_through_the_talk(ward)
	expect(_until(ward, func() -> bool: return ward.view is HistoryView), "the history")
	_run(ward, 2.5)
	expect(inside.showing(), "still at the bed")
	expect(inside.body() != null and inside.body().sitting, "she sits up for it")
	expect(_apart(inside.view.feet(), InsideRound.BEFORE_THEM) < 0.15, "the doctor stands before her")
	var history := ward.view as HistoryView
	var first := str((history.task as HistoryTask).questions[0]["id"])
	history.ask(first)
	_run(ward, 1.0)
	expect((history.task as HistoryTask).last_answer.begins_with(inside.bar.spoken().left(6)) and not inside.bar.spoken().is_empty(),
		"her answer stands beside her: %s" % inside.bar.spoken())


func test_leaning_in_examines() -> void:
	var phone := _phone()
	var ward := _ward(5, "kunal")
	var inside := _at_the_bed(ward, phone)
	_through_the_talk(ward, phone)
	expect(_until(ward, func() -> bool: return ward.view is ExamView, 20.0, phone), "the examination")
	_run(ward, 1.0, phone)
	expect(inside.bar.saying().contains("Lean in"), "how it's done: %s" % inside.bar.saying())
	var view := ward.view as ExamView
	var exam := view.task as ExamTask
	var id := str(exam.spots[0]["id"])
	var there := inside.to_local(view.spot_point(id) as Vector3)
	_go(ward, phone, Vector3(0.1, 1.6, 1.3), there)
	_run(ward, 1.0, phone)
	expect(not exam.is_examined(id), "looking from where they stand isn't touching")
	_go(ward, phone, there + Vector3(0.05, 0.4, 0.28), there)
	_run(ward, 1.2, phone)
	expect(exam.is_examined(id), "leaning in and staying there is")
	expect(inside._touch.visible or inside._tube.visible, "with a hand on the place")


func test_a_patient_says_their_own_first_words() -> void:
	for id: String in ["lakshmi_exam", "kunal_exam", "joseph_exam", "bansal_exam", "nanda_exam"]:
		var data: Dictionary = _cases()[id]
		expect_equal(str(data.get("opens", "")), "patient", id)
		expect(not VoiceBank.find(str(data["actor"]), str(data["opening"])).is_empty(), "%s in their own voice" % id)


func _cases() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://story/cases.json"))


# --- Sitting down -------------------------------------------------------------------------------

func test_sitting_on_something_real_is_noticed() -> void:
	var phone := _phone()
	var ward := _ward(4, "rohit")
	var inside := _at_the_bed(ward, phone)
	expect(inside.bar.button("sit").visible, "there is a way to sit with them")
	inside.bar.button("sit").pressed.emit()
	expect(inside.bar.saying().contains("something of yours"), "on their own furniture, never the hospital's: %s" % inside.bar.saying())
	expect(not ward.profile.has_flag("sat_with_rohit"), "saying so isn't sitting")
	var trust := ward.profile.trust("rohit")
	_go(ward, phone, Vector3(0.2, 1.62, 0.95), inside.face_point())
	_run(ward, 2.5, phone)
	expect(not ward.profile.has_flag("sat_with_rohit"), "standing beside them isn't either")
	_go(ward, phone, Vector3(0.2, 1.1, 0.95), inside.face_point())
	_run(ward, 2.2, phone)
	expect(ward.profile.has_flag("sat_with_rohit"), "the phone came down, and stayed down")
	expect(inside.bar.saying().contains("Rohit"), inside.bar.saying())
	expect(not inside.bar.button("sit").visible, "once is enough")
	expect(ward.profile.trust("rohit") > trust, "and they trust the doctor a little more")


func test_the_drawn_doctor_has_a_stool() -> void:
	_no_camera()
	var ward := _ward(5, "kunal")
	var inside := _at_the_bed(ward)
	inside.bar.button("sit").pressed.emit()
	_run(ward, 4.0)
	expect(inside._stool.visible and inside.view.sunk > 0.4, "down on the stool")
	expect(ward.camera.global_position.y < InsideView.EYES - 0.35, "and level with them")
	expect(ward.profile.has_flag("sat_with_kunal"), "noticed")
	inside.bar.pad.push = Vector2(1, 0)
	_run(ward, 1.0)
	inside.bar.pad.push = Vector2.ZERO
	_run(ward, 1.0)
	expect(not inside._stool.visible and inside.view.sunk < 0.05, "walking gets them up")


func test_nobody_is_offered_a_chair_that_is_not_there() -> void:
	var phone := _phone()
	var ward := _ward(10, "bansal")
	var inside := _at_the_bed(ward, phone)
	expect(inside.relative == null, "nobody came with him")
	expect(not inside._chair.visible and not inside._stool.visible, "an empty chair in a real room is a fall waiting to happen")


func test_a_relative_takes_the_players_sofa() -> void:
	var phone := _phone()
	_with_a_sofa(phone)
	var ward := _ward(7, "joseph")
	var inside := _at_the_bed(ward, phone)
	expect(_until(ward, func() -> bool: return inside.relative != null and inside._on_seat, 20.0, phone), "Maria finds the sofa")
	expect_equal(inside.relative, ward.rig_for("maria"))
	expect(not inside._chair.visible, "and leaves the hospital's chair to the hospital")
	ward.leave_round()
	expect(_apart(ward.rig_for("maria").position, ward.bed("bed6").mark("chair")) < 0.1 and ward.rig_for("maria").sitting, "until the ward wants her back")


func test_the_dead_are_left_in_peace() -> void:
	_no_camera()
	var ward := _ward(5, "saroja_end")
	var amma := ward.rig_for("saroja")
	expect(amma.at_rest and amma.lying, "Mrs. Raman has died")
	var inside := _at_the_bed(ward)
	expect_equal(inside.body(), amma, "she is still in her bed")
	expect_equal(inside.patient_id(), "venkat", "but it's her son who needs the doctor")
	expect(amma._blinking, "her eyes are closed")
	var still := amma.joint("Head").rotation
	inside.bar.button("sit").pressed.emit()
	_run(ward, 4.0)
	expect(ward.profile.has_flag("sat_with_venkat") and not ward.profile.has_flag("sat_with_saroja"), "sitting is for the living")
	expect(inside.bar.saying().contains("Venkat"), inside.bar.saying())
	expect(amma.joint("Head").rotation.is_equal_approx(still), "nothing about her moves")
	expect(not ward.profile.has_flag("sat_with_somebody"), "and no clever word about sitting, not now")
	ward.put("saroja", "bed6:lie")
	expect(not amma.at_rest, "yesterday she was alive")


func test_every_patient_in_a_bed_has_a_word_of_their_own_for_it() -> void:
	var said: Dictionary = InsideRound.said()["sat"]
	var lines := {}
	for id: String in said:
		expect(not lines.has(said[id]), "%s's line is somebody else's" % id)
		lines[said[id]] = id
	for day: int in WardStory.DAYS:
		for beat: Dictionary in WardStory.DAYS[day]:
			for put: Array in beat.get("put", []):
				if str(put[1]).ends_with(":lie") and not str(put[0]).begins_with("bg"):
					expect(said.has(str(put[0])), "day %d: %s" % [day, put[0]])
	for line: String in lines.keys() + (InsideRound.said()["sat_any"] as Array):
		expect(line.length() < 150, "short enough to read: %s" % line)


# --- Who is there -----------------------------------------------------------------------------

func test_somebody_from_the_desk_comes_over_to_talk() -> void:
	_no_camera()
	var ward := _ward(5, "kunal")
	var iyer := ward.rig_for("iyer")
	var desk := iyer.position
	var inside := _at_the_bed(ward)
	expect(_apart(iyer.global_position, inside.global_position) > InsideRound.AT_IT, "she is at the desk")
	inside.on_line("iyer", "you")
	expect(ward.is_walking("iyer"), "she says it on her way over")
	expect(_until(ward, func() -> bool: return not ward.is_walking("iyer"), 6.0), "and gets here")
	_run(ward, 1.0)
	expect("iyer" in inside.at_the_bed(), "at the bed")
	expect(_apart(inside.to_local(iyer.global_position), inside._you()) > 0.5, "beside the doctor, not in them")
	ward.leave_round()
	expect(iyer.position.distance_to(desk) < 0.05, "and goes back to her desk")


func test_people_come_in_from_the_side_in_a_real_room() -> void:
	var phone := _phone()
	var ward := _ward(5, "kunal")
	var inside := _at_the_bed(ward, phone)
	ward.perform({"do": "arrive", "who": "malhotra", "at": "trolley:foot"})
	var start := inside.to_local(ward.rig_for("malhotra").global_position)
	expect(start.length() < 4.0, "not through the hospital's door, which is in the player's kitchen: %s" % start)
	expect(_until(ward, func() -> bool: return not ward.is_walking("malhotra"), 8.0, phone), "he walks to the bed")
	_run(ward, 1.0, phone)
	expect("malhotra" in inside.at_the_bed(), "and stands at it")
	expect(_apart(inside.to_local(ward.rig_for("malhotra").global_position), inside._you()) > 0.5, "not on the doctor's feet")


func test_the_next_bed_can_come_here() -> void:
	_no_camera()
	var ward := _ward(10, "bansal")
	var inside := _at_the_bed(ward)
	_through_the_talk(ward)
	expect(_until(ward, func() -> bool: return ward.view is ExamView), "the examination")
	_run(ward, 1.0)
	var view := ward.view as ExamView
	view.examine(str((view.task as ExamTask).spots[0]["id"]))
	view.ready_to_decide()
	view.decide(str((view.task as ExamTask).diagnoses[0]["id"]))
	expect(_until(ward, func() -> bool: return ward.view == null or ward.view.result_open()), "the result")
	if ward.view != null:
		ward.view.done_pressed.emit()
	_run(ward, 0.5)
	_through_the_talk(ward)
	expect(_until(ward, func() -> bool: return inside.choosing_next), "who is next?")
	inside.bar.pick("bed2").pressed.emit()
	expect(_until(ward, func() -> bool: return ward.is_talking() and inside.bed.id == "bed2"), "Mrs. Ansari, without a walk")
	_run(ward, 0.5)
	expect(inside.showing(), "at her bed")
	expect_equal(inside.patient_id(), "farida")
	expect(ward.bed("bed3").visible and not ward.bed("bed3").turned, "his bed is the ward's again")


# --- Words and room for them --------------------------------------------------------------

func test_outside_nobody_mentions_the_sofa() -> void:
	for outside: bool in [false, true]:
		RoomGuard.outside = outside
		for hint: String in ["found", "placed", "drawn", "drawn_keys", "denied"]:
			var words := RoomKeeper.hint_words(hint, "round").to_lower()
			expect(not words.is_empty(), hint)
			expect(not words.contains("trolley") and not words.contains("camp") and not words.contains("cubicle"),
				"a ward bed has no trolley of tests: %s" % words)
			if outside:
				expect(not words.contains("sofa"), words)
		for which: String in ["busy", "fast", "far"]:
			expect_equal((RoomKeeper.words(["stops", which], "round") as Array).size(), 2, which)
		expect(not str(RoomKeeper.words(["tight", "lines"], "round")).contains("cubicle"), "the ward comes along, not a cubicle")


func test_a_line_finds_a_free_corner() -> void:
	_no_camera()
	var ward := _ward(5, "kunal")
	var inside := _at_the_bed(ward)
	# As it was on Day 10, outdoors: the card, a long word about sitting, the
	# way to move the bed, the answers and the way out.
	var all := inside.bar.size
	var clear: Array[Rect2] = []
	for part: Rect2 in [Rect2(0.02, 0.03, 0.21, 0.2), Rect2(0.02, 0.4, 0.28, 0.27), Rect2(0.02, 0.72, 0.09, 0.08), Rect2(0.5, 0.12, 0.48, 0.42), Rect2(0.82, 0.03, 0.15, 0.08)]:
		clear.append(Rect2(part.position * all, part.size * all))
	var big := all * Vector2(0.26, 0.16)
	for across in 9:
		for down in 8:
			var at := inside.bar.place(big, all * Vector2(across, down) / Vector2(8, 7), clear)
			for rect in clear:
				expect(not Rect2(at, big).intersects(rect), "wanted %d %d, got %s over %s" % [across, down, at, rect])


func test_the_take_button_never_covers_the_tool() -> void:
	_no_camera()
	var ward := _ward(5, "kunal")
	var inside := _at_the_bed(ward)
	var camera := inside.bar.get_viewport().get_camera_3d()
	var there := camera.global_position - camera.global_transform.basis.z * 2.0
	var tool_at := camera.unproject_position(there)
	# On the longest screens the instructions came right under the tool, and
	# the button went up over it.
	for below: float in [6.0, 20.0, 40.0, 70.0]:
		var clear: Array[Rect2] = [Rect2(0, tool_at.y + below, inside.bar.size.x, inside.bar.size.y)]
		inside.bar.offer("Take the retractor", camera, there, clear)
		var button := inside.bar.button("take").get_rect()
		expect(not button.has_point(tool_at), "%d under it: %s over %s" % [below, button, tool_at])
		expect(not button.intersects(clear[0]), "and off the instructions: %s" % button)
		expect_equal(clear.size(), 1, "the list it was given is left alone")


func test_a_banner_keeps_off_the_patients_card_and_waits_for_answers() -> void:
	_no_camera()
	var ward := _ward(5, "kunal")
	_run(ward, 0.4)
	ward.hud.toast("The canteen has run out of everything except the menu, and the menu is out of date as well.", 3.0)
	ward.hud._process(0.1)
	await tree.process_frame
	ward.hud._process(0.1)
	var card := ward.talk_ui.card().get_global_rect()
	expect(card.size.x > 10.0, "a card about him")
	expect(not ward.hud.toast_rect().intersects(card), "beside it, or under it: %s %s" % [ward.hud.toast_rect(), card])
	_until(ward, func() -> bool:
		if ward.is_talking() and not ward.talk_ui.is_choosing():
			ward.talk_ui.finish_typing()
			ward.talk_ui.tap()
		return ward.talk_ui.is_choosing())
	ward.hud._process(0.5)
	expect(not ward.hud.toast_showing(), "the answers have that part of the screen")
	ward.story.choose(0)
	_run(ward, 0.2)
	ward.hud._process(0.1)
	expect(ward.hud.toast_showing(), "and it hasn't missed its turn")


func test_the_name_card_fits_its_words_when_it_shrinks() -> void:
	# It used to stay as high as the screen when it shrank before the first
	# picture with it was drawn.
	var talk := add_node(ConversationUi.new()) as ConversationUi
	talk.show_line("Maria", "Doctor! Finally.", {"card": {"name": "Mr. Joseph Fernandes", "role": "Bed 4", "mood": -1, "trust": 50}})
	talk.brief = true
	for frame in 200:
		talk.tick(1.0 / 30.0)
	for frame in 3:
		talk.tick(1.0 / 30.0)
		await Engine.get_main_loop().process_frame
	var card := talk.find_child("Card", false, false) as Control
	expect(card.visible and talk._card_small, "a name and the trust are left")
	expect_near(card.size.y, card.get_combined_minimum_size().y, 1.0, "no taller than what is in it")


func test_the_name_card_is_never_drawn_taller_than_its_words() -> void:
	# Somebody else's card in the same moment, before a picture was drawn:
	# their names have no width yet, so they stand on end, letter by letter.
	var talk := add_node(ConversationUi.new()) as ConversationUi
	talk.visible = false
	talk.show_line("Sunita", "Thank God.", {"card": {"name": "Sunita Kulkarni", "role": "Rohit's mother", "mood": 1, "trust": 51}})
	talk.tick(1.0 / 30.0)
	talk.visible = false
	talk.show_line("Fatima", "So you're the new one.", {"card": {"name": "Dr. Fatima Khan", "role": "Anaesthetist", "mood": 2, "trust": 45}})
	talk.tick(1.0 / 30.0)
	var card := talk.card()
	for picture in 4:
		await Engine.get_main_loop().process_frame
		expect(card.size.y < UiKit.px(140), "picture %d: %s" % [picture, card.size])
		if picture == 2:
			talk.tick(1.0 / 30.0)

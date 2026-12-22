extends TestCase
## "Ward 4 on your table" (1.34.0): the model on a drawn desk and on a real
## table through a pretend phone (FakeTableLink), the thoughts and the cat.


func _ward(day: int = 5) -> Ward:
	var doctor := PlayerProfile.new()
	doctor.name = "Meera Pillai"
	doctor.day = day
	doctor.created = true
	doctor.opening_seen = true
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["met_iyer", "beds_checked", "casualty_intro", "op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	WardFeelings.hold = true
	WardTalk.hold = true
	var ward := add_node(Ward.new(doctor)) as Ward
	ward.set_process(false)
	ward.play_until(func() -> bool: return ward.mode == "walk", Ward.pick_tones(["Patient first", "Honest", "Calm"]),
		AutoPlayer.new())
	return ward


## What other tests had these at, put back afterwards.
var _held := [WardFeelings.hold, WardTalk.hold]


func cleanup() -> void:
	TableView.link_override = null
	WardFeelings.hold = _held[0]
	WardTalk.hold = _held[1]
	super()


func _step(ward: Ward, seconds: float) -> void:
	for frame in int(seconds * 20.0):
		ward.update(0.05)


func _phone(ward_day: int = 5) -> Array:
	var phone := FakeTableLink.new()
	phone.screen = Vector2(1688, 780)
	TableView.link_override = phone
	var ward := _ward(ward_day)
	TableView.link_override = null
	return [ward, phone]


func test_the_model_comes_out_and_goes_back() -> void:
	var ward := _ward()
	var before := ward.camera.global_transform
	ward._on_menu_choice("table")
	_step(ward, 1.5)
	var view := ward.tabletop.view
	expect(view.drawn, "no phone camera here: the drawn desk")
	expect_equal(view.blend, 1.0)
	expect(ward.camera.global_position.distance_to(before.origin) > 5.0, "the camera has come out of the room")
	expect(not ward.camera.is_position_behind(Vector3.ZERO), "and looks at the ward")
	expect(ward.hud.table_out and not (ward.hud._hint as Control).visible, "the bar has the hint's place")
	ward._on_menu_choice("table")
	_step(ward, 1.5)
	expect_equal(view.blend, 0.0)
	expect(not view.visible)
	expect(ward.camera.global_position.distance_to(ward.player.position) < 11.0, "back in the room, by the doctor")
	expect_equal(ward.camera.projection, Camera3D.PROJECTION_PERSPECTIVE)
	expect_equal(ward._environment.background_mode, Environment.BG_COLOR)
	expect_equal(ward._environment.background_color, Ward.DAY_SKY)


func test_the_doctor_walks_where_the_model_is_tapped() -> void:
	var ward := _ward()
	ward.tabletop.toggle()
	_step(ward, 1.5)
	var goal := Vector3(-3.0, 0.0, 1.2)
	ward.tap(ward.camera.unproject_position(goal))
	_step(ward, 9.0)
	expect(Vector2(ward.player.position.x - goal.x, ward.player.position.z - goal.z).length() < 0.4,
		"the doctor is where the model was tapped (%s)" % ward.player.position)
	# A talk still gets its close shot, and the model comes back after it.
	ward.go_to(ward._go_place())
	for frame in 600:
		ward.update(0.05)
		if ward.story.is_playing():
			break
	expect(ward.story.is_playing(), "the talk starts")
	_step(ward, 1.0)
	expect_equal(ward.tabletop.view.blend, 0.0)
	expect(not ward.tabletop.bar.visible, "nothing of the model's over a talk")


func test_the_hospital_waits_for_a_table() -> void:
	var made := _phone()
	var ward := made[0] as Ward
	var phone := made[1] as FakeTableLink
	phone.sees_table = false
	ward.tabletop.toggle()
	expect(phone.asked == 1 and phone.wants_table, "the phone is asked to look for a table")
	phone.hold_at(Vector3(0, 0.4, 0.6), Vector3.ZERO, false)
	var minutes := ward.profile.minutes
	_step(ward, 6.0)
	expect_equal(ward.profile.minutes, minutes, "no time passes in the hospital")
	expect(ward.tabletop.waits() and not ward.hud.visible)
	expect_equal(ward.tabletop.view.hint(), "looking")
	ward.tap(Vector2(400, 300))
	expect(ward.tabletop.waits(), "nothing to put it on yet")
	_step(ward, 8.0)
	expect_equal(ward.tabletop.view.hint(), "slow")
	phone.sees_table = true
	phone.take(false)
	_step(ward, 0.1)
	expect_equal(ward.tabletop.view.hint(), "found")
	ward.tap(Vector2(400, 300))
	expect(not ward.tabletop.waits() and not phone.wants_table, "down, and no more looking")
	_step(ward, 6.0)
	expect(ward.hud.visible and ward.profile.minutes > minutes, "the hospital carries on")
	expect(ward.tabletop.bar.move.visible)
	ward.tabletop.view.lift()
	expect(ward.tabletop.waits() and phone.wants_table, "picked up again")


## The model stays put on the real table: a point on its base is drawn over
## the same spot of the table wherever the phone goes.
func test_the_model_stands_still_on_the_table() -> void:
	var made := _phone()
	var ward := made[0] as Ward
	var phone := made[1] as FakeTableLink
	phone.screen = ward.get_viewport().get_visible_rect().size
	phone.shift = Vector2(0.03, -0.02)
	ward.tabletop.toggle()
	phone.hold_at(Vector3(0, 0.5, 0.7), Vector3(0.05, 0, 0.02), false)
	_step(ward, 1.0)
	ward.tap(Vector2(400, 300))
	var view := ward.tabletop.view
	expect_between(view.anchor.x, 0.049, 0.051)
	for eye: Vector3 in [Vector3(-0.4, 0.3, 0.5), Vector3(0.6, 0.5, 0.1), Vector3(0.1, 0.35, -0.6)]:
		phone.hold_at(eye, Vector3(0.05, 0.02, 0.0), false)
		_step(ward, 0.1)
		# The base's front right corner, in the ward and on the table.
		var base := TableView.BASES["ward"] as Rect2
		var corner := Vector3(base.end.x, -0.1 - TableView.BASE_HIGH, base.end.y)
		var out := Vector3(base.size.x / 2.0, 0, base.size.y / 2.0) / TableView.SCALE
		var on_table := view.anchor + Basis(Vector3.UP, view.turn) * out
		var seen := ward.camera.unproject_position(corner)
		var local := phone.at.affine_inverse() * on_table
		var size := phone.screen
		var expected := Vector2((local.x / -local.z * phone.lens[0] - phone.shift.x + 1.0) / 2.0 * size.x,
			(1.0 - (local.y / -local.z * phone.lens[1] - phone.shift.y)) / 2.0 * size.y)
		expect(seen.distance_to(expected) < 2.0, "from %s the corner is drawn at %s, the table has it at %s" % [eye, seen, expected])
	# And a tap on it goes where it looks like it goes.
	var goal := Vector3(-3.0, 0.0, 1.2)
	ward.tap(ward.camera.unproject_position(goal))
	_step(ward, 9.0)
	expect(Vector2(ward.player.position.x - goal.x, ward.player.position.z - goal.z).length() < 0.6,
		"the doctor walked to %s" % ward.player.position)


func test_no_camera_means_a_drawn_desk() -> void:
	var made := _phone()
	var ward := made[0] as Ward
	var phone := made[1] as FakeTableLink
	phone.said = "asking"
	ward.tabletop.toggle()
	_step(ward, 0.2)
	expect_equal(ward.tabletop.view.hint(), "asking")
	phone.said = "denied"
	_step(ward, 1.5)
	expect(ward.tabletop.view.drawn and not phone.running(), "the camera is let go")
	expect(ward.tabletop.bar.saying().begins_with("No camera"), "and it says why")
	expect_equal(ward.tabletop.view.blend, 1.0)


func test_a_slow_phone_gets_smaller_pictures() -> void:
	var made := _phone()
	var ward := made[0] as Ward
	var phone := made[1] as FakeTableLink
	ward.tabletop.toggle()
	phone.hold_at(Vector3(0, 0.5, 0.7), Vector3.ZERO, false)
	for frame in TableView.SLOW_FOR + 5:
		ward.update(0.05)
	expect_equal(phone.asked, 2)


func test_a_broken_picture_is_left_alone() -> void:
	var link := TableLink.new()
	expect(not link.read(PackedByteArray()))
	var bytes := FakeTableLink.new().frame(false)
	expect(link.read(bytes))
	expect(not link.read(bytes.slice(0, bytes.size() - 10)), "half a picture isn't a picture")
	bytes.encode_u32(0, 7)
	expect(not link.read(bytes))


func test_drags_turn_and_pinches_size() -> void:
	var ward := _ward()
	ward.tabletop.toggle()
	_step(ward, 1.5)
	var view := ward.tabletop.view
	var at := ward.player.position
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(800, 500)
	ward._unhandled_input(press)
	var move := InputEventMouseMotion.new()
	move.position = Vector2(1000, 520)
	move.relative = Vector2(200, 20)
	ward._unhandled_input(move)
	var lift := InputEventMouseButton.new()
	lift.button_index = MOUSE_BUTTON_LEFT
	lift.position = Vector2(1000, 520)
	ward._unhandled_input(lift)
	expect(view.turn < -0.3, "the view turned (%.2f)" % view.turn)
	_step(ward, 1.0)
	expect(ward.player.position.distance_to(at) < 0.1, "and nobody walked")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	for click in 40:
		ward._unhandled_input(wheel)
	expect_equal(view.near, TableView.NEAREST)
	expect_equal(view.size, TableView.LARGEST)


func test_leaning_in_overhears_a_thought_once() -> void:
	var ward := _ward()
	ward.tabletop.toggle()
	_step(ward, 1.5)
	expect(ward.tabletop.bar.thinking().is_empty(), "too far away to hear")
	ward.tabletop.view.near = TableView.NEAREST
	var heard := {}
	for frame in 700:
		# Messages end by the clock on the wall, which a test hasn't got.
		ward.hud.hide_toast()
		ward.update(0.05)
		var thought := ward.tabletop.bar.thinking()
		if not thought.is_empty():
			heard[thought] = true
			var box := ward.tabletop.bar.thought_rect()
			if box.size.y > UiKit.px(120) or not ward.tabletop.bar.get_global_rect().encloses(box):
				expect(false, "the thought fits: %s, %s" % [thought, box])
	expect(heard.size() >= 2, "one thought after another (%d)" % heard.size())
	expect_equal(ward.profile.count("thoughts_heard"), heard.size(), "and none twice")
	for thought: String in heard:
		expect(ward.profile.said.has(PlayerProfile.said_key("", thought)))


func test_every_thought_has_a_thinker_and_is_new() -> void:
	var seen := {}
	var cast := StoryBook.cast()
	for who: String in TableView.data()["thoughts"]:
		expect(cast.has(who) or who in ["you", "bed", "bed_grown", "waiting", "waiting_grown", "waiting_man", "waiting_woman",
			"child", "nurse"], who)
		for text: String in TableView.data()["thoughts"][who]:
			expect(not seen.has(text), "said once: " + text)
			seen[text] = true
	for line: String in TableView.data()["cat"]["lines"]:
		expect(not seen.has(line))
		seen[line] = true


func test_people_think_like_themselves() -> void:
	expect_equal(WardTable.lists_for(6, "m"), ["child"])
	expect_equal(WardTable.lists_for(17, "f"), ["waiting"])
	expect_equal(WardTable.lists_for(44, "f")[0], "waiting_woman")
	expect_equal(WardTable.lists_in_bed("dev"), ["bed"], "fifteen")
	expect_equal(WardTable.lists_in_bed("lakshmi"), ["bed_grown", "bed"], "fifty-eight")
	expect_equal(WardTable.lists_in_bed("saroja"), ["saroja"], "nobody else's jokes")
	expect_equal(WardTable.lists_in_bed("nobody"), ["bed"])
	for lists: Array in [WardTable.lists_for(6, "f"), WardTable.lists_for(50, "m"), WardTable.lists_in_bed("bansal")]:
		for list: String in lists:
			expect((TableView.data()["thoughts"] as Dictionary).has(list), list)


func test_the_cat_is_found_once_a_day() -> void:
	var rooms := {}
	for day in range(4, 18):
		var cat := TableCat.make(day, 4242)
		rooms[cat.position] = true
		cat.free()
	expect_equal(rooms.size(), 14, "a new spot every day of a fortnight")
	var ward: Ward = null
	for day in [5, 6, 7, 8]:
		var cat := TableCat.make(day, 4242)
		var here := cat.room == "ward"
		cat.free()
		if here:
			ward = _ward(day)
			break
	ward.tabletop.toggle()
	_step(ward, 1.5)
	var cat := ward.tabletop.cat
	expect(cat != null and cat.visible)
	# Look from the side she's on, so no wall is in the way.
	ward.tabletop.view.tilt = TableView.TILT_MAX
	_step(ward, 0.2)
	var hidden := ward.tabletop._hidden(cat.middle())
	if not hidden:
		ward.tap(ward.camera.unproject_position(cat.middle()))
		expect(cat.found, "found")
		expect_equal(ward.profile.count("table_cats"), 1)
		expect_equal(ward.tabletop.bar.saying(), str(TableView.data()["cat"]["lines"][0]))
		_step(ward, 1.0)
		expect(not cat.visible, "and gone for the day")
	ward.tabletop.toggle()
	_step(ward, 1.5)
	ward.tabletop.cat = null
	ward.tabletop.toggle()
	expect(hidden or ward.tabletop.cat == null, "one a day")


func test_an_older_career_hears_about_the_model_once() -> void:
	var words := str(TableView.data()["hints"]["told"])
	var early := _ward(4)
	WardFeelings.hold = false
	_step(early, 0.2)
	expect(not early.profile.has_flag("table_told"), "Day 4 has Mr. Malhotra's message")
	WardFeelings.hold = true
	var ward := _ward(9)
	ward.hud.hide_toast()
	WardFeelings.hold = false
	ward.tabletop.tick(0.05)
	WardFeelings.hold = true
	expect(ward.hud.toast_showing())
	expect_equal(ward.hud._toast_label.text, words)
	ward.hud.hide_toast()
	WardFeelings.hold = false
	ward.tabletop.tick(0.05)
	WardFeelings.hold = true
	expect(not ward.hud.toast_showing(), "never twice")
	var found := _ward(9)
	found.tabletop.toggle()
	expect(found.profile.has_flag("table_told"), "nor to somebody who found it alone")


func test_a_faint_ends_in_the_doctors_own_eyes() -> void:
	var ward := _ward()
	ward.tabletop.toggle()
	_step(ward, 1.5)
	ward.tabletop.cut()
	expect_equal(ward.tabletop.view.blend, 0.0)
	expect(not ward.tabletop.view.visible)

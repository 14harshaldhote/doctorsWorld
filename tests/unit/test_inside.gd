extends TestCase
## Standing in the operating theatre (1.35.0): the drawn one, a real room
## through a pretend phone (FakeTableLink), the trolley, who may take what,
## and the practice theatre on the first screen.

const STEP := 1.0 / 30.0

var _said_hold := GameSettings.current.inside


func cleanup() -> void:
	TableView.link_override = null
	GameSettings.current.inside = _said_hold
	RoomGuard.agreed = false
	RoomGuard.on_feet = 0.0
	super()


func _doctor(rank: int = Rank.INTERN) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Meera Pillai"
	doctor.created = true
	doctor.opening_seen = true
	doctor.rank_held = rank
	return doctor


func _practice(rank: int = Rank.INTERN, setup: Dictionary = {"complication": "none"}) -> PracticeTheatre:
	var theatre := PracticeTheatre.new(_doctor(rank))
	theatre.next_seed = 3
	theatre.operation_setup = setup
	add_node(theatre)
	theatre.set_process(false)
	if TableView.link_override != null:
		(TableView.link_override as FakeTableLink).straight_in(_inside(theatre).view)
	return theatre


## A pretend phone, whose owner has already said the floor is clear.
func _phone(agreed: bool = true) -> FakeTableLink:
	RoomGuard.agreed = agreed
	var phone := FakeTableLink.new()
	phone.flat = Rect2(-4, -4, 8, 8)
	phone.said = "seeing"
	phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3))
	TableView.link_override = phone
	return phone


func _step(theatre: Theatre, seconds: float) -> void:
	for frame in int(seconds / STEP):
		theatre.update(STEP)


## Holds the phone still for a while, with a new picture every frame.
func _see(theatre: Theatre, phone: FakeTableLink, seconds: float) -> void:
	for frame in int(seconds / STEP):
		phone.take(false)
		theatre.update(STEP)


func _inside(theatre: Theatre) -> InsideTheatre:
	return (theatre.view as OperationView).inside


## Reads the board through, up to the first instrument asked for.
func _to_the_call(theatre: Theatre) -> OperationTask:
	var op := theatre.operation
	var bot := AutoPlayer.new()
	for frame in 1800:
		if op.phase == "call":
			break
		bot.step(theatre.view, STEP)
		theatre.update(STEP)
	expect_equal(op.phase, "call")
	return op


func _play(theatre: Theatre, quality: String = "good") -> AutoPlayer:
	var bot := AutoPlayer.new()
	bot.quality = quality
	bot.strict = true
	for frame in int(300.0 / STEP):
		if theatre.view.result_open():
			break
		bot.step(theatre.view, STEP)
		theatre.update(STEP)
	return bot


func test_the_doctor_stands_at_the_table_with_the_team_round_it() -> void:
	var theatre := _practice()
	_step(theatre, 1.5)
	var inside := _inside(theatre)
	expect(inside != null and inside.view.drawn, "no phone camera here: the drawn theatre")
	expect_equal(inside.view.blend, 1.0)
	var eyes := theatre.camera.global_position
	expect_between(eyes.y, 1.5, 1.75, "as high as a doctor's eyes")
	expect(inside.at_the_table())
	for who: String in ["iyer", "tom"]:
		var face := theatre.rig_for(who).face_point()
		expect(eyes.distance_to(face) < 3.2 and eyes.distance_to(face) > 0.8, "%s is an arm or three away" % who)
	expect(inside.in_view(inside.transform.affine_inverse() * theatre.rig_for("iyer").face_point()), "Dr. Iyer's face is in view")
	expect(inside.in_view(InsideTheatre.WOUND), "and so is the work")
	var view := theatre.view as OperationView
	expect(not view.monitor.visible and not view.ring.visible, "the monitor is on the machine, the tools on the trolley")
	expect(not (view._coach_box as Control).visible, "words are beside whoever says them")
	expect(not inside.bar.spoken().is_empty())


## The time-out is read off a board that somebody holds, not off a panel.
func test_the_nurse_holds_up_the_board() -> void:
	var theatre := _practice()
	_step(theatre, 2.5)
	var inside := _inside(theatre)
	var view := theatre.view as OperationView
	var op := theatre.operation
	expect_equal(op.phase, "timeout")
	expect_equal(inside.board.lifted, 1.0)
	expect_equal(inside._runner.held(), "board")
	expect_equal(inside.board._text.text, str(op.timeout_line()["reads"]))
	expect(view.board_out and not view._choice_text.visible, "it can be read there, so it isn't said on the glass as well")
	var there := inside.board.on_screen(theatre.camera)
	for choice: String in op.timeout_choices():
		var button := view.choice_button(choice)
		expect(button != null and button.is_visible_in_tree(), "the answers are on the glass")
		expect(button.size.y >= UiKit.px(44), "large enough for a thumb")
		expect(not button.get_global_rect().intersects(there), "and not over the board")
	for face in inside.bar.faces(theatre.camera, inside.heads()):
		expect(not face.grow(-UiKit.px(4)).intersects(there), "nobody's face is behind it")
	# Turned away from it, the words come to the glass.
	inside.view.stand(InsideTheatre.YOU, Vector3(0.2, 1.5, 6.0))
	_step(theatre, 0.6)
	expect(not view.board_out and view._choice_text.visible, "with one's back to it the panel is there")
	_to_the_call(theatre)
	_step(theatre, 1.0)
	expect(not inside.board.visible and inside._runner.held().is_empty(), "read through, it is put down")


func test_turning_and_walking() -> void:
	var theatre := _practice()
	_step(theatre, 1.5)
	var inside := _inside(theatre)
	var before := inside.view.yaw
	inside.press(Vector2(20, 200))
	inside.drag(Vector2(200, 0))
	expect(inside.view.yaw < before, "a drag to the right turns the head right")
	inside.view.stand(InsideTheatre.YOU, Vector3(0.2, 1.6, -5))
	var from := inside.view.feet()
	for index in 20:
		inside.view.walk(Vector2(0, -1), 0.05)
	expect(inside.view.feet().z > 0.45, "nobody walks through the patient")
	for index in 40:
		inside.view.walk(Vector2(0, 1), 0.05)
	expect(inside.view.feet().z > from.z + 1.0, "back is back")
	for index in 200:
		inside.view.walk(Vector2(0, 1), 0.05)
	expect(InsideView.ROOM.grow(0.01).has_point(Vector2(inside.view.feet().x, inside.view.feet().z)), "and the walls hold")


func test_an_intern_fetches_and_asks_first() -> void:
	var theatre := _practice()
	var op := _to_the_call(theatre)
	var inside := _inside(theatre)
	expect_equal(op.wanted, "scalpel")
	expect(not inside.reaches("scalpel") and not inside.may_take("scalpel"))
	inside.take("scalpel")
	expect_equal(op.in_hand, "", "it won't float over")
	_step(theatre, 3.0)
	expect(inside.reaches("scalpel"), "the doctor walked to the trolley")
	var wrong := op.wrong_calls
	inside.take("scalpel")
	_step(theatre, 0.5)
	expect(inside.asking and op.phase == "call", "it's above an intern's badge")
	expect(inside.bar.button("ask").visible)
	expect_equal(op.wrong_calls, wrong, "asking costs nothing")
	inside.bar.button("ask").pressed.emit()
	expect(inside.allowed and not inside.asking)
	_step(theatre, 0.2)
	inside.take("scalpel")
	_step(theatre, 1.5)
	expect_equal(op.in_hand, "scalpel")
	expect_equal(inside.hands.held, "scalpel")
	expect(not (inside.trolley._items["scalpel"] as Node3D).visible, "it has left the tray")
	expect(not inside.at_the_table() and inside.bar.button("table").visible, "a sign points back to the patient")
	inside.bar.button("table").pressed.emit()
	_step(theatre, 3.0)
	expect(inside.at_the_table())


func test_nobodys_words_cover_the_tools() -> void:
	var theatre := _practice()
	_to_the_call(theatre)
	var inside := _inside(theatre)
	inside._on_sign("trolley")
	var said := 0
	for step in 60:
		_step(theatre, 0.1)
		if inside.bar.spoken().is_empty() or inside.bar.to_touch.is_empty():
			continue
		if step > 40:
			said += 1
			expect(not inside.bar.bubble_rect().intersects(inside.bar.to_touch[0]), "words over the tools at %d" % step)
	expect(said > 5, "somebody has said what to fetch")


func test_who_may_take_what() -> void:
	expect_equal(Instruments.ALL.filter(func(tool: String) -> bool: return Instruments.may_take(tool, Rank.INTERN)),
		["retractor", "suction", "swab"])
	for tool: String in ["forceps", "clamp", "scissors", "needle_holder"]:
		expect(Instruments.may_take(tool, Rank.JUNIOR_RESIDENT), "%s is a junior's" % tool)
	expect(not Instruments.may_take("scalpel", Rank.JUNIOR_RESIDENT))
	expect(Instruments.may_take("scalpel", Rank.SENIOR_RESIDENT))


func test_a_surgeon_holds_out_a_hand() -> void:
	var theatre := _practice(Rank.SURGEON)
	var op := _to_the_call(theatre)
	var inside := _inside(theatre)
	expect(inside.may_take("scalpel") and inside.reaches("scalpel"))
	expect_equal(op.fetching, 1.0, "no walk, no extra time")
	inside.take("scalpel")
	_step(theatre, 0.3)
	expect_equal(op.in_hand, "scalpel")
	expect(inside.at_the_table(), "without leaving the patient")


func test_whole_operations_from_the_doctors_eyes() -> void:
	for rank: int in [Rank.INTERN, Rank.JUNIOR_RESIDENT, Rank.SURGEON]:
		var theatre := _practice(rank, {})
		var bot := _play(theatre)
		expect(theatre.view.result_open(), "rank %d finishes" % rank)
		expect_equal(theatre.operation.outcome, "won")
		expect(bot.misses.is_empty(), "every touch lands: %s" % [bot.misses])
		theatre.free()
	var clumsy := _practice(Rank.INTERN, {})
	_play(clumsy, "shaky")
	expect(clumsy.view.result_open())


func test_the_theatre_stands_in_a_real_room() -> void:
	var phone := _phone()
	var theatre := _practice()
	var inside := _inside(theatre)
	var op := theatre.operation
	expect(not inside.view.drawn and inside.waits())
	phone.sees_table = false
	phone.take(false)
	_step(theatre, 2.0)
	expect(inside.view.showing, "nobody has to find a floor to see the patient")
	expect_equal(op.phase, "timeout")
	expect_equal(op.call_time, 0.0, "the operation waits for a floor")
	phone.sees_table = true
	phone.hold_at(Vector3(0, 0.4, 0.4), Vector3(0, 0, 0.0))
	_step(theatre, 0.1)
	expect_equal(inside.view.hint(), "raised", "a table isn't a floor")
	phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3))
	_step(theatre, 0.1)
	expect_equal(inside.view.hint(), "found")
	inside.tap(Vector2(300, 300))
	expect(not inside.waits())
	_step(theatre, 1.5)
	# The walls stay in the game: only the table and the team are in the room.
	var left := 0
	for child in theatre.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).visible:
			left += 1
	expect_equal(left, 0, "no walls over the player's own")
	expect(theatre.rig_for("iyer").visible and (theatre.view.station() as Node3D).visible)
	# A real step to the right is a step to the right in the theatre.
	var before := inside.view.eyes().origin
	phone.hold_at(Vector3(0.5, 1.6, 1.4), Vector3(0.5, 0.9, 0.0))
	_step(theatre, 0.1)
	var moved := inside.view.eyes().origin - before
	expect_near(moved.length(), 0.5 * inside.view.smaller(), 0.01, "half a metre of theirs is as much smaller there")
	# And the table stands still while the phone moves.
	var wound := inside.transform * InsideTheatre.WOUND
	var room := inside.view.in_room(InsideTheatre.WOUND)
	for eye: Vector3 in [Vector3(-0.6, 1.5, 1.2), Vector3(0.7, 1.7, 0.9)]:
		phone.hold_at(eye, room)
		_step(theatre, 0.1)
		var ahead := -theatre.camera.global_basis.z
		expect(ahead.angle_to(wound - theatre.camera.global_position) < 0.01, "the phone points at the wound, and there it is")


## A theatre put down on a real floor, and a walk about it: from and to in
## the room's own metres, looking at look, in some seconds.
func _put_down() -> Array:
	var phone := _phone()
	var theatre := _practice()
	phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), false)
	_see(theatre, phone, 1.4)
	_inside(theatre).tap(Vector2(300, 300))
	_step(theatre, 1.0)
	return [theatre, phone]


func _walk(theatre: Theatre, phone: FakeTableLink, to: Vector3, look: Vector3, seconds: float) -> void:
	var from := phone.at.origin
	var frames := maxi(1, int(seconds / STEP))
	for frame in frames:
		phone.hold_at(from.lerp(to, (frame + 1.0) / frames), look, false)
		theatre.update(STEP)


## Two fingers on the glass, from two places to two others, the way a phone
## sends them.
func _pinch(theatre: Theatre, from: Array[Vector2], to: Array[Vector2]) -> void:
	AutoPlayer.push_fingers(theatre.get_viewport(), from, to, 20)


## Like a line in Apple's Measure: they walk all the way round it and look at
## the wall, and it stands where it stood, as large as it was.
func test_what_is_down_stays_down() -> void:
	var made := _put_down()
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var view := _inside(theatre).view
	_see(theatre, phone, 2.0)
	var middle := view.in_room(Vector3.ZERO)
	var corner := view.in_room(Vector3(1, 0, 0))
	for step in 24:
		var angle := (step + 1) * TAU / 24.0
		_walk(theatre, phone, middle + Vector3(sin(angle) * 1.7, 1.45, cos(angle) * 1.7), middle + Vector3(0, 0.8, 0), 1.6)
	_walk(theatre, phone, phone.at.origin, phone.at.origin + Vector3(1, 0, 3), 1.0)
	_see(theatre, phone, 10.0)
	expect(view.placed and view.in_room(Vector3.ZERO).distance_to(middle) < 0.01, "%s, then %s" % [middle, view.in_room(Vector3.ZERO)])
	expect(view.in_room(Vector3(1, 0, 0)).distance_to(corner) < 0.01, "%s, then %s" % [corner, view.in_room(Vector3(1, 0, 0))])


## Two fingers make the operation a model on the floor, and back again as
## large as life, on the same spot. It is no cut, and "Move it" keeps it.
func test_two_fingers_make_it_small_and_large() -> void:
	var made := _put_down()
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var inside := _inside(theatre)
	var view := inside.view
	_see(theatre, phone, 1.0)
	var middle := phone.screen / 2.0
	var near: Array[Vector2] = [middle + Vector2(-60, 60), middle + Vector2(60, 60)]
	var wide: Array[Vector2] = [middle + Vector2(-300, 60), middle + Vector2(300, 60)]
	var stood := view.in_room(Vector3.ZERO)
	var long := view.in_room(Vector3(1, 0, 0)).distance_to(stood)
	expect(long > 0.6, "as large as life at first: %.2f" % long)
	_pinch(theatre, wide, near)
	_see(theatre, phone, 0.5)
	var now := view.in_room(Vector3(1, 0, 0)).distance_to(view.in_room(Vector3.ZERO))
	expect_near(now / long, 0.2, 0.03, "five times smaller")
	expect(absf(view.in_room(Vector3.ZERO).y - stood.y) < 0.01 and view.placed, "still on the floor")
	expect(not theatre.operation.finished and theatre.operation.stability > 99.0, "and nobody was cut")
	_see(theatre, phone, 5.0)
	expect_near(view.in_room(Vector3(1, 0, 0)).distance_to(view.in_room(Vector3.ZERO)), now, 0.002, "it keeps that size")
	view.lift()
	_see(theatre, phone, 3.0)
	expect_near(view.in_room(Vector3(1, 0, 0)).distance_to(view.in_room(Vector3.ZERO)), now, 0.002, "also when it is moved")


func test_the_floor_is_cleared_first() -> void:
	var phone := _phone(false)
	var theatre := _practice()
	var inside := _inside(theatre)
	expect(inside.card != null and inside.waits(), "the first thing is where they are")
	expect_equal(phone.asked, 0, "and the camera isn't on yet")
	_step(theatre, 3.0)
	expect_equal(theatre.operation.phase, "timeout")
	inside.card.button("inside").pressed.emit()
	expect(phone.asked > 0 and inside.card == null and not RoomGuard.outside, "one card, then the camera")
	expect(RoomGuard.agreed, "asked once each time the game is opened")
	var next := _practice()
	expect(_inside(next).card == null)


func test_no_camera_today() -> void:
	var phone := _phone(false)
	var theatre := _practice()
	var inside := _inside(theatre)
	inside.card.button("drawn").pressed.emit()
	expect(inside.view.drawn and not inside.waits() and inside.card == null)
	expect_equal(phone.asked, 0, "the camera never came on")
	expect(not RoomGuard.agreed, "and it asks again next time")
	var bot := _play(theatre)
	expect(theatre.view.result_open() and bot.misses.is_empty(), str(bot.misses))


func test_an_easy_walk_stops_nobody() -> void:
	var made := _put_down()
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var inside := _inside(theatre)
	_walk(theatre, phone, Vector3(1.2, 1.55, 1.3), Vector3(2.0, 0.9, 1.0), 2.0)
	_walk(theatre, phone, Vector3(1.2, 1.2, 1.1), Vector3(1.8, 0.9, 0.8), 1.0)
	expect_equal(inside.view.guard.stopped, "", "to the trolley, and a lean over it")
	_walk(theatre, phone, Vector3(0.1, 1.6, 1.2), Vector3(0.1, 1.0, 0.0), 2.0)
	expect_equal(inside.view.guard.stopped, "")
	expect(inside.view.guard.see_through() < 0.6)
	_step(theatre, 1.0)
	expect_equal(inside.view.guard.see_through(), 0.0, "standing still, the theatre is all there")


func test_turning_round_on_the_spot_is_not_running() -> void:
	var made := _put_down()
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var guard := _inside(theatre).view.guard
	var stand := Vector3(0, 1.6, 1.7)
	for half in 4:
		# Right round in under a second and a half, with the phone held out.
		for frame in 22:
			var way := Vector3.FORWARD.rotated(Vector3.UP, PI * (half + (frame + 1.0) / 22.0))
			phone.hold_at(stand + way * RoomGuard.ARMS, stand + way * 3.0 + Vector3(0, -0.8, 0), false)
			theatre.update(STEP)
		expect_equal(guard.stopped, "", "half turn %d" % (half + 1))
	expect(guard.speed < 0.2, "they've gone nowhere: %.2f" % guard.speed)
	for tilt: float in [-0.2, -0.8, -1.4]:
		var look := Transform3D(Basis.from_euler(Vector3(tilt, 0.7, 0)), stand)
		expect(RoomGuard.facing(look).distance_to(Vector2(-sin(0.7), -cos(0.7))) < 0.01, "looking down still faces forwards")


func test_the_theatre_stops_for_somebody_about_to_get_hurt() -> void:
	for risk: Array in [
			["fast", Vector3(1.6, 1.6, 1.4), Vector3(4, 1.4, 1.4), 0.8],
			["back", Vector3(0, 1.6, 2.3), Vector3(0, 1.0, 0.0), 1.8],
			["far", Vector3(0, 1.6, 4.4), Vector3(0, 1.4, 9.0), 4.0],
			["high", Vector3(0, 2.5, 1.4), Vector3(0, 1.0, 0.0), 2.0],
			["low", Vector3(1.6, 0.8, 1.4), Vector3(4, 0.4, 1.4), 2.0]]:
		var made := _put_down()
		var theatre := made[0] as Theatre
		var phone := made[1] as FakeTableLink
		var inside := _inside(theatre)
		if risk[0] == "back":
			_walk(theatre, phone, Vector3(0, 1.6, 0.9), Vector3(0, 1.0, 0.0), 1.2)
		_walk(theatre, phone, risk[1], risk[2], risk[3])
		expect_equal(inside.view.guard.stopped, risk[0])
		expect(inside.waits() and inside.card != null, "the operation waits while they look up (%s)" % risk[0])
		expect_equal(inside.view.guard.see_through(), 1.0, "with nothing but their own room on the screen")
		var time := theatre.operation.stability
		if risk[0] in ["far", "high"]:
			_step(theatre, 2.0)
			expect(inside.card.button("carry_on").disabled, "not until they're back (%s)" % risk[0])
			_walk(theatre, phone, Vector3(0, 1.6, 1.4), Vector3(0, 1.0, 0.0), 6.0)
		_step(theatre, 2.0)
		expect(not inside.card.button("carry_on").disabled, risk[0])
		inside.card.button("carry_on").pressed.emit()
		_step(theatre, 1.0)
		expect(not inside.waits() and inside.view.guard.stopped.is_empty(), "and on they go (%s), not %s" % [risk[0], inside.view.guard.stopped])
		expect_equal(theatre.operation.stability, time)
		theatre.free()


func test_the_theatre_stands_where_the_floor_was_cleared() -> void:
	var phone := _phone()
	var theatre := _practice()
	var inside := _inside(theatre)
	phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, -3.6), false)
	_step(theatre, 0.2)
	inside.tap(Vector2(300, 300))
	expect(inside.view.placed)
	expect(inside.view.anchor.distance_to(Vector3(0, 0, 1.4)) < InsideView.FAR + 0.1, "not across the room")
	inside.view.lift()
	_see(theatre, phone, 0.3)
	expect_equal(inside.bar.saying(), str(InsideTheatre.data()["hints"]["far"]))
	phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), false)
	_see(theatre, phone, 1.4)
	inside.tap(Vector2(300, 300))
	expect(not inside.view.looking(), "two steps away is fine")


func test_a_phone_that_loses_its_place_shows_the_room() -> void:
	var made := _put_down()
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var inside := _inside(theatre)
	phone.sure = false
	_see(theatre, phone, 2.0)
	expect(not inside.waits() and not inside.view.lost(), "a little unsure is sure enough")
	_see(theatre, phone, 2.0)
	expect(inside.view.drifting() and not inside.waits(), "for longer, their room shows through")
	phone.blind = true
	for frame in 40:
		phone.take(false)
		theatre.update(STEP)
	expect(inside.waits() and inside.view.lost(), "nobody operates on a patient who is drifting about")
	var over := inside.view.find_child("Front", true, false) as CanvasLayer
	expect(over != null and over.visible, "and only the real room shows")
	phone.sure = true
	phone.blind = false
	for frame in 40:
		phone.take(false)
		theatre.update(STEP)
	expect(not inside.waits() and not over.visible, "found again, and on they go")


func test_a_word_before_a_stop() -> void:
	var made := _put_down()
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var inside := _inside(theatre)
	var notes: Dictionary = InsideTheatre.data()["safety"]["notes"]
	_walk(theatre, phone, Vector3(0, 1.6, 2.2), Vector3(0, 1.0, 0.0), 1.4)
	expect_equal(inside.view.guard.stopped, "")
	expect_equal(inside.bar.saying(), str(notes["back"]))
	_step(theatre, 5.0)
	phone.bright = 20.0
	_walk(theatre, phone, phone.at.origin, Vector3(0, 1.0, 0.0), 4.0)
	expect_equal(inside.bar.saying(), str(notes["dark"]))
	expect(not inside.waits())


func test_a_rest_after_a_quarter_of_an_hour() -> void:
	RoomGuard.on_feet = RoomGuard.REST - 1.0
	var theatre := _put_down()[0] as Theatre
	var inside := _inside(theatre)
	_step(theatre, 2.0)
	expect_equal(inside.view.guard.stopped, "rest")
	inside.card.button("carry_on").pressed.emit()
	expect(RoomGuard.on_feet < 1.0, "and the next one is a quarter of an hour away")


func test_nobody_hurries_across_a_real_floor() -> void:
	var made := _put_down()
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var op := theatre.operation
	_walk(theatre, phone, Vector3(1.6, 1.6, 1.6), Vector3(2.0, 0.9, 0.5), 2.0)
	_step(theatre, 0.2)
	expect_equal(op.ease, 0.0, "the patient gets no worse while they walk")
	expect(op.fetching > 10.0, "and nobody hands it over for being slow")


func test_playing_from_the_sofa() -> void:
	var phone := _phone()
	var theatre := _practice()
	phone.hold_at(Vector3(0, 0.95, 1.2), Vector3(0, 0, 0.2))
	_see(theatre, phone, 1.4)
	var inside := _inside(theatre)
	inside.tap(Vector2(300, 300))
	expect(not inside.waits())
	expect_between(inside.view.eyes().origin.y, 0.95 * InsideView.LEAST_LIFE - 0.02, 0.95 * InsideView.LEAST_LIFE + 0.02,
		"sitting down still looks down at the patient")
	expect_near(inside.view.floor_plan().get_scale().x, 1.0 / InsideView.LEAST_LIFE, 0.001, "because everything is that much smaller")


func test_no_camera_no_problem() -> void:
	var phone := _phone()
	phone.said = "denied"
	var theatre := _practice()
	_step(theatre, 0.5)
	var inside := _inside(theatre)
	expect(inside.view.drawn and not inside.waits(), "the theatre brings its own walls")
	expect_equal(inside.bar.saying(), str(InsideTheatre.data()["hints"]["denied"]))
	var bot := _play(theatre)
	expect(theatre.view.result_open() and bot.misses.is_empty(), "and it's the same operation: %s" % [bot.misses])


func test_whole_operation_in_a_real_room() -> void:
	_phone()
	var theatre := _practice()
	_play_in_a_room(theatre)
	expect(theatre.view.result_open(), "finished on the player's own floor")
	expect_equal(theatre.operation.outcome, "won")


## A player who walks and turns the phone to where the work is.
func _play_in_a_room(theatre: Theatre) -> void:
	var phone := TableView.link_override as FakeTableLink
	var bot := AutoPlayer.new()
	var inside := _inside(theatre)
	for frame in int(300.0 / STEP):
		if theatre.view.result_open():
			break
		phone.follow(inside, theatre.operation, false)
		var was := theatre.operation.phase
		theatre.update(STEP)
		if theatre.operation.phase == was:
			bot.step(theatre.view, STEP)


## The quarter of an hour doesn't wait for a good moment. It can end between
## two steps, or with the last stitch, and there is always a way on.
func test_a_rest_at_the_worst_moments() -> void:
	var phone := _phone()
	var theatre := _practice()
	var bot := AutoPlayer.new()
	var inside := _inside(theatre)
	var op := theatre.operation
	var rests := {}
	for frame in int(400.0 / STEP):
		if theatre.view.result_open():
			break
		phone.follow(inside, op, false)
		var moment := "end" if op.finished else "beat" if op.phase == "beat" and op.step_index > 0 else ""
		if not moment.is_empty() and not rests.has(moment) and not inside.waits():
			RoomGuard.on_feet = RoomGuard.REST
			rests[moment] = ""
		theatre.update(STEP)
		for which: String in rests:
			if inside.view.guard.stopped == "rest" and str(rests[which]).is_empty():
				rests[which] = "rest"
		bot.step(theatre.view, STEP)
	expect_equal(rests, {"beat": "rest", "end": "rest"}, "both times they were asked to put the phone down")
	expect(theatre.view.result_open(), "and the operation still ended")
	expect(bot.misses.is_empty(), str(bot.misses))


func test_stepping_out_puts_everything_back() -> void:
	var theatre := _practice()
	var view := theatre.view as OperationView
	view.step_out()
	_step(theatre, 1.0)
	var usual := theatre.camera.global_transform
	var iyer := theatre.rig_for("iyer").transform
	var arm := (view.station().find_child("Monitor", true, false) as Node3D).transform
	expect(view.monitor.visible and view.inside == null)
	view.step_in()
	_step(theatre, 1.5)
	expect(theatre.rig_for("iyer").position.distance_to(iyer.origin) > 0.05)
	view.step_out()
	_step(theatre, 2.0)
	expect(theatre.camera.global_position.distance_to(usual.origin) < 0.05, "the usual shot")
	expect(theatre.rig_for("iyer").transform.is_equal_approx(iyer))
	expect((view.station().find_child("Monitor", true, false) as Node3D).transform.is_equal_approx(arm))
	expect_equal(theatre._environment.background_mode, Environment.BG_COLOR)
	expect(theatre.find_child("InsideTheatre", true, false) == null)
	expect((theatre.find_child("BackTable", true, false) as Node3D).visible)
	expect_equal(theatre.operation.fetching, 1.0)


func test_the_choice_is_remembered() -> void:
	SettingsPanel.save_path = ""
	GameSettings.current.inside = false
	var theatre := add_node(Theatre.new(_doctor())) as Theatre
	theatre.set_process(false)
	Autoplay.skip_to(theatre, "operation", ["rohit_allergy_known"], 90)
	for frame in 60:
		theatre.update(STEP)
		if theatre.view != null:
			break
	var view := theatre.view as OperationView
	_step(theatre, 0.2)
	expect(view.inside == null, "Day 3 opens as it always has")
	view.toggle_inside()
	expect(view.inside != null and GameSettings.current.inside)
	expect(GameSettings.from_dict(GameSettings.current.to_dict()).inside, "and it's in the settings file")
	var next := _practice()
	(next.view as OperationView).step_out()
	expect(GameSettings.current.inside, "only the button changes it")


func test_the_team_notices() -> void:
	var theatre := _practice()
	var inside := _inside(theatre)
	var op := _to_the_call(theatre)
	inside.allowed = true
	op.call_for("scalpel")
	for who: String in ["wander", "stare_iyer"]:
		var heard: int = theatre.profile.said.size()
		inside._since = 99.0
		if who == "wander":
			inside.view.stand(Vector3(3.2, 0, 2.6), Vector3(5, 1.6, 2.6))
		else:
			inside.view.stand(InsideTheatre.YOU, inside.transform.affine_inverse() * theatre.rig_for("iyer").face_point())
		_step(theatre, 8.0)
		expect(theatre.profile.said.size() > heard, "somebody mentions the %s" % who)


func test_practice_counts_for_nothing() -> void:
	var real := _doctor()
	real.total_xp = 120
	var before := real.to_dict()
	before.erase("said")
	var theatre := PracticeTheatre.new(real)
	theatre.next_seed = 5
	add_node(theatre)
	theatre.set_process(false)
	var bot := _play(theatre)
	expect(bot.misses.is_empty(), str(bot.misses))
	expect(theatre.view.result_open())
	var after := real.to_dict()
	after.erase("said")
	expect_equal(JSON.stringify(after), JSON.stringify(before), "no XP, no scores, no trust")
	expect(not real.said.is_empty(), "but nobody will say those lines again")
	var first := theatre.operation
	theatre.view.find_child("TryAgain", true, false).pressed.emit()
	expect(theatre.operation != first and not theatre.view.result_open(), "again, on a new appendix")
	var done := [false]
	theatre.day_finished.connect(func() -> void: done[0] = true)
	theatre.view.find_child("LeavePractice", true, false).pressed.emit()
	expect(done[0], "and out")


func test_the_dummys_jokes_come_once() -> void:
	var real := _doctor()
	var heard := []
	# Three evenings, two operations in each.
	for evening in 3:
		real.day = 4 + evening
		var theatre := PracticeTheatre.new(real)
		theatre.operation_setup = {"complication": "none"}
		add_node(theatre)
		theatre.set_process(false)
		for again in 2:
			heard.append(theatre.operation.told((theatre.operation.procedure["end_lines"] as Dictionary)["won"]))
			theatre._on_retry()
		theatre.free()
	expect(heard[0] != heard[1] and heard[1] != heard[2] and heard[0] != heard[2], str(heard))
	expect_equal(heard.slice(3), ["Clean. Go home.", "Clean. Go home.", "Clean. Go home."], "short once the jokes run out")


func test_the_first_screen_opens_practice() -> void:
	var title := add_node(TitleScreen.new()) as TitleScreen
	var asked := [false]
	title.practice_pressed.connect(func() -> void: asked[0] = true)
	title.practice_button.pressed.emit()
	expect(asked[0])
	expect(not title.practice_button.get_global_rect().intersects(title.settings_button.get_global_rect()), "clear of Settings")


func test_the_theatres_words() -> void:
	var data := InsideTheatre.data()
	var seen := {}
	for list: String in data["lines"]:
		for entry: Variant in data["lines"][list]:
			var text := str(entry["text"]) if entry is Dictionary else str(entry)
			expect(not seen.has(text), "said twice: " + text)
			seen[text] = true
	for key: String in ["asking", "looking", "slow", "raised", "far", "found", "placed", "lost", "drawn", "drawn_keys", "denied"]:
		expect(not str(data["hints"].get(key, "")).is_empty(), "a hint for " + key)

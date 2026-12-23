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
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(["Patient first", "Honest", "Calm"]),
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


## The same with a phone in somebody's hand: there is a new picture every time.
func _see(ward: Ward, phone: FakeTableLink, seconds: float) -> void:
	for frame in int(seconds * 20.0):
		phone.take(false)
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
	ward.tap(ward.camera.unproject_position(ward.tabletop.ring.seen(goal)))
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
	phone.flat = Rect2()
	var minutes := ward.profile.minutes
	ward.tabletop.toggle()
	expect(phone.asked == 1 and phone.wants_table, "the phone is asked to look for a table")
	var view := ward.tabletop.view
	phone.said = "asking"
	_step(ward, 5.0)
	expect(not view.came and view.blend == 0.0 and ward.hud.visible, "the usual ward stays until there is a picture")
	phone.said = "seeing"
	phone.hold_at(Vector3(0, 0.4, 0.6), Vector3.ZERO, false)
	_step(ward, 0.2)
	expect(view.came and view.showing and ward.tabletop.waits(), "then it is on their side of the glass")
	expect(not ward.tabletop.bar.here.visible, "with nothing to press")
	expect_equal(ward.profile.minutes, minutes, "no time passes in the hospital")
	_see(ward, phone, 6.0)
	expect(not view.placed, "it is never left standing in the air")
	phone.sees_table = true
	phone.flat = FakeTableLink.TABLE
	_see(ward, phone, TableView.SETTLES + 0.6)
	expect(view.placed and ward.hud.quiet, "and puts itself down once there is a table")
	phone.sees_table = false
	phone.flat = Rect2()
	view.lift()
	phone.take(false)
	minutes = ward.profile.minutes
	_see(ward, phone, 6.0)
	expect_equal(ward.profile.minutes, minutes, "whoever moves it has all the time in the world")
	expect(ward.tabletop.waits() and not ward.hud.visible)
	expect(ward.tabletop.view.showing and ward.tabletop.bar.here.visible, "but it is there to be seen")
	expect_equal(ward.tabletop.view.hint(), "guessed")
	_see(ward, phone, 8.0)
	expect_equal(ward.tabletop.view.hint(), "slow")
	phone.sees_table = true
	phone.flat = FakeTableLink.TABLE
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
	# No table anywhere, and the phone held level at a wall.
	phone.sees_table = false
	phone.flat = Rect2()
	phone.sure = false
	phone.hold_at(Vector3(0, 1.1, 0), Vector3(1, 1.1, 0), false)
	_step(ward, 0.5)
	var middle := ward.camera.unproject_position(Vector3(1, 1, 0))
	expect(not ward.camera.is_position_behind(Vector3(1, 1, 0)) and ward.get_viewport().get_visible_rect().has_point(middle),
		"Ward 4 hangs in front of them: %s" % middle)
	ward.tabletop.bar.here.pressed.emit()
	expect(not ward.tabletop.waits(), "and that will do")
	_step(ward, 2.0)
	expect(ward.hud.visible)


## On a real table there is no box: no walls, no floor, no wooden base, only
## people, beds and what stands between them.
func test_only_the_ward_and_no_box_on_a_real_table() -> void:
	var made := _phone()
	var ward := made[0] as Ward
	var phone := made[1] as FakeTableLink
	ward.tabletop.toggle()
	phone.hold_at(Vector3(0, 0.5, 0.7), Vector3(0.05, 0, 0.02), false)
	_see(ward, phone, 3.0)
	var view := ward.tabletop.view
	expect(view.placed and not ward.camera.get_cull_mask_value(TableView.SHELL), "the room itself isn't drawn")
	var shell := 0
	for child in ward.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).is_visible_in_tree():
			shell += 1
			expect_equal((child as MeshInstance3D).layers, 1 << (TableView.SHELL - 1), "%s is part of the room" % child.name)
	expect(shell > 0)
	for part: String in ["Bed1", "Bed6", "Desk"]:
		var meshes := ward.get_node(part).find_children("*", "MeshInstance3D", true, false)
		expect(meshes.any(func(mesh: MeshInstance3D) -> bool: return mesh.layers & 1 == 1 and mesh.is_visible_in_tree()),
			"%s stands on the table" % part)
	expect(view.walls().is_empty())
	# It fills the table without hanging over its edge.
	var base := view.footprint.size / TableView.SCALE * view.size
	expect(base.x <= FakeTableLink.TABLE.size.x and base.y <= FakeTableLink.TABLE.size.y, str(base))
	expect(base.x > 0.5, "and is big enough to see: %.2f m" % base.x)
	# The walls are back with the usual view.
	ward.tabletop.toggle()
	_step(ward, 1.0)
	expect(ward.camera.get_cull_mask_value(TableView.SHELL))


## A pocket table: the ward shrinks until nobody's bed hangs over the edge.
func test_a_small_table_gets_a_small_ward() -> void:
	var made := _phone()
	var ward := made[0] as Ward
	var phone := made[1] as FakeTableLink
	phone.flat = Rect2(-0.25, -0.2, 0.5, 0.4)
	ward.tabletop.toggle()
	phone.hold_at(Vector3(0, 0.5, 0.6), Vector3.ZERO, false)
	_see(ward, phone, 3.0)
	var base := ward.tabletop.view.footprint.size / TableView.SCALE * ward.tabletop.view.size
	expect(ward.tabletop.view.placed and base.x <= 0.5 and base.y <= 0.4, str(base))


## Whole, right down to its near corners, which look wider than its middle.
func test_the_whole_ward_is_in_the_picture() -> void:
	for eye: Vector3 in [Vector3(0, 0.42, 0.5), Vector3(0, 0.3, 0.35), Vector3(0, 0.75, 0.9)]:
		var made := _phone()
		var ward := made[0] as Ward
		var phone := made[1] as FakeTableLink
		phone.flat = Rect2(-1.2, -0.8, 2.4, 1.6)
		ward.tabletop.toggle()
		phone.hold_at(eye, Vector3.ZERO, false)
		_see(ward, phone, 4.0)
		var view := ward.tabletop.view
		expect(view.placed, "it stands on the table")
		var base := view.footprint
		var seat := view.phone_seat()
		seat = Transform3D(Basis.IDENTITY, seat.origin).looking_at(view.room_at + Vector3(base.get_center().x, 0, base.get_center().y))
		var most := 0.0
		for corner: Vector2 in [base.position, base.end, Vector2(base.position.x, base.end.y), Vector2(base.end.x, base.position.y)]:
			var at := seat.affine_inverse() * (view.room_at + Vector3(corner.x, 0, corner.y))
			most = maxf(most, absf(at.x) * float(phone.lens[0]) / -at.z)
		expect_between(most, 0.6, 0.95, "its corners, as shares of the picture")
		ward.free()


## After a call the phone may be in another room. The ward comes along.
func test_back_from_a_call_the_ward_comes_along() -> void:
	var made := _phone()
	var ward := made[0] as Ward
	var phone := made[1] as FakeTableLink
	ward.tabletop.toggle()
	phone.hold_at(Vector3(0, 0.5, 0.7), Vector3.ZERO, false)
	_see(ward, phone, 3.0)
	var view := ward.tabletop.view
	expect(view.placed)
	phone.sees_table = false
	phone.hold_at(Vector3(5, 1.2, 5), Vector3(5, 1.1, 0), false)
	view.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	expect(phone.starts_afresh == 1 and not view.placed, "the phone forgets the old room")
	_see(ward, phone, 1.0)
	expect(view.showing and view.anchor.distance_to(phone.at.origin) < TableView.TOO_FAR, "and it stands before them: %s" % view.anchor)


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
		# The front right corner of its floor, in the ward and on the table.
		var base := view.footprint
		var corner := Vector3(base.end.x, 0.0, base.end.y)
		var out := Vector3(base.size.x / 2.0, 0, base.size.y / 2.0) / TableView.SCALE * view.size
		var on_table := view.anchor + Basis(Vector3.UP, view.turn) * out
		var seen := ward.camera.unproject_position(corner)
		var local := phone.at.affine_inverse() * on_table
		var size := phone.screen
		var expected := Vector2((local.x / -local.z * phone.lens[0] - phone.shift.x + 1.0) / 2.0 * size.x,
			(1.0 - (local.y / -local.z * phone.lens[1] - phone.shift.y)) / 2.0 * size.y)
		expect(seen.distance_to(expected) < 2.0, "from %s the corner is drawn at %s, the table has it at %s" % [eye, seen, expected])
	# And a tap on it goes where it looks like it goes.
	var goal := Vector3(0.6, 0.0, 2.7)
	ward.tap(ward.camera.unproject_position(ward.tabletop.ring.seen(goal)))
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
	for frame in CameraPace.SLOW_FOR + 5:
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
	for click in 80:
		ward._unhandled_input(wheel)
	expect_equal(view.near, TableView.NEAREST)
	expect_equal(view.size, TableView.HUGE, "as large as life, if they like")


## Like a line in Apple's Measure: once it is down they walk round it, look at
## other tables and lean in, and it stays where it is, as large as it is,
## facing the way it faces.
func test_what_is_down_stays_down() -> void:
	var made := _phone()
	var ward := made[0] as Ward
	var phone := made[1] as FakeTableLink
	phone.flat = Rect2(-0.5, -0.35, 1.0, 0.7)
	ward.tabletop.toggle()
	phone.hold_at(Vector3(0, 0.5, 0.6), Vector3.ZERO, false)
	_see(ward, phone, 3.0)
	var view := ward.tabletop.view
	expect(view.placed)
	var was := [view.anchor, view.turn, view.size, view.middle]
	# The phone finds out that the table is larger, and that there is another.
	phone.flat = Rect2(-0.9, -0.7, 1.8, 1.4)
	for step in 24:
		var angle := step * TAU / 24.0
		phone.hold_at(Vector3(sin(angle) * 1.6, 0.8, cos(angle) * 1.6), Vector3.ZERO, false)
		_see(ward, phone, 0.4)
	phone.ground.append([Rect2(3.0, -1.0, 2.0, 2.0), 0.0])
	phone.hold_at(Vector3(3.5, 0.5, 0.8), Vector3(4.0, 0.0, 0.0), false)
	_see(ward, phone, 10.0)
	phone.hold_at(Vector3(0.1, 0.2, 0.25), Vector3.ZERO, false)
	_see(ward, phone, 3.0)
	expect(view.placed and view.anchor.distance_to(was[0]) < 0.01, "%s, then %s" % [was[0], view.anchor])
	expect_equal(view.turn, was[1])
	expect_equal(view.size, was[2])
	expect_equal(view.middle, was[3])


## A ward on a real table, seen from a chair.
func _on_a_table() -> Array:
	var made := _phone()
	var ward := made[0] as Ward
	var phone := made[1] as FakeTableLink
	phone.screen = ward.get_viewport().get_visible_rect().size
	phone.flat = Rect2(-1.2, -0.8, 2.4, 1.6)
	ward.tabletop.toggle()
	phone.hold_at(Vector3(0, 0.5, 0.6), Vector3.ZERO, false)
	_see(ward, phone, 3.0)
	return made


## Two fingers as a phone sends them, by so much round the middle.
func _fingers(ward: Ward, from: Array[Vector2], to: Array[Vector2]) -> void:
	var middle := ward.get_viewport().get_visible_rect().size / 2.0
	var first: Array[Vector2] = [middle + from[0], middle + from[1]]
	var last: Array[Vector2] = [middle + to[0], middle + to[1]]
	AutoPlayer.push_fingers(ward.get_viewport(), first, last, 20)


## Apart makes it larger, on the same spot, as nobody pinches quite straight.
func test_two_fingers_make_the_ward_larger_where_it_stands() -> void:
	var made := _on_a_table()
	var ward := made[0] as Ward
	var view := ward.tabletop.view
	var was := [view.anchor, view.turn, view.size]
	_fingers(ward, [Vector2(-120, 30), Vector2(120, -10)], [Vector2(-260, 60), Vector2(240, -50)])
	_see(ward, made[1], 0.5)
	expect(view.size > float(was[2]) * 1.8, "larger: %.2f, then %.2f" % [was[2], view.size])
	expect(view.anchor.distance_to(was[0]) < 0.001 and is_equal_approx(view.turn, was[1]), "and it went nowhere")
	expect(ward.mode == "walk" and not ward.is_walking("you"), "and it was no tap")
	_fingers(ward, [Vector2(-260, 60), Vector2(240, -50)], [Vector2(-120, 30), Vector2(120, -10)])
	_see(ward, made[1], 0.5)
	expect_near(view.size, was[2], 0.1, "and back")


func test_two_fingers_push_and_turn_the_ward() -> void:
	var made := _on_a_table()
	var ward := made[0] as Ward
	var view := ward.tabletop.view
	var was := [view.anchor, view.turn, view.size]
	_fingers(ward, [Vector2(-100, 0), Vector2(100, 0)], [Vector2(100, 0), Vector2(300, 0)])
	_see(ward, made[1], 0.5)
	expect(view.anchor.x > (was[0] as Vector3).x + 0.05, "pushed to the right: %s, then %s" % [was[0], view.anchor])
	expect_near(view.size, was[2], 0.05, "as large as it was")
	var at := view.anchor
	_fingers(ward, [Vector2(-150, 0), Vector2(150, 0)], [Vector2(0, -150), Vector2(0, 150)])
	_see(ward, made[1], 0.5)
	expect(absf(wrapf(view.turn - float(was[1]), -PI, PI)) > 1.0, "turned: %.2f, then %.2f" % [was[1], view.turn])
	expect(view.anchor.distance_to(at) < 0.02, "on the spot")


## On a real phone everything on the screen gets a touch first. None of it
## keeps one of two fingers, and a button under one of them isn't pressed.
func test_no_button_takes_one_of_two_fingers() -> void:
	var made := _on_a_table()
	var ward := made[0] as Ward
	var view := ward.tabletop.view
	var over := Button.new()
	over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pressed := [0]
	over.pressed.connect(func() -> void: pressed[0] += 1)
	var glass := CanvasLayer.new()
	glass.add_child(over)
	add_node(glass)
	var was := view.size
	_fingers(ward, [Vector2(-100, 0), Vector2(100, 0)], [Vector2(-220, 0), Vector2(220, 0)])
	expect(view.size > was * 1.8, "larger: %.2f, then %.2f" % [was, view.size])
	expect_equal(pressed[0], 0, "and nothing pressed")
	var middle := ward.get_viewport().get_visible_rect().size / 2.0
	AutoPlayer.push_mouse(ward.get_viewport(), middle, true)
	AutoPlayer.push_mouse(ward.get_viewport(), middle, false)
	expect_equal(pressed[0], 1, "one finger still presses it")
	# Two fingers up from the bottom edge are no swipe for the phone.
	glass.hide()
	was = view.size
	var low := ward.get_viewport().get_visible_rect().size.y / 2.0 - 20.0
	_fingers(ward, [Vector2(-100, low), Vector2(100, low)], [Vector2(-50, low - 200), Vector2(50, low - 200)])
	expect(not ward.hud.phone_open() and view.size < was, "smaller, and no phone")
	# A menu keeps its fingers.
	was = view.size
	(ward.hud.find_child("Menu", false, false) as Control).show()
	_fingers(ward, [Vector2(-220, 0), Vector2(220, 0)], [Vector2(-100, 0), Vector2(100, 0)])
	expect_equal(view.size, was, "nothing moves behind the menu")


## In one picture everybody is about twice as large as in a row, and nobody
## in the ward has moved for it.
func test_the_beds_gather_round_the_desk() -> void:
	var made := _phone()
	var ward := made[0] as Ward
	var phone := made[1] as FakeTableLink
	phone.flat = Rect2(-1.2, -0.8, 2.4, 1.6)
	var homes := {}
	for index in 6:
		homes["bed%d" % (index + 1)] = ward.bed("bed%d" % (index + 1)).transform
	ward.tabletop.toggle()
	phone.hold_at(Vector3(0, 0.5, 0.6), Vector3.ZERO, false)
	_see(ward, phone, 3.0)
	var ring := ward.tabletop.ring
	expect(ring.bounds.size.x < (TableView.BASES["ward"] as Rect2).size.x * 0.5, "half as wide: %s" % ring.bounds)
	ring.gather()
	var spots: Array[Vector3] = []
	for id: String in homes:
		spots.append(ward.bed(id).position)
		expect(spots[-1].distance_to(ring.seen((homes[id] as Transform3D).origin)) < 0.02, "a tag finds %s" % id)
	for index in 5:
		expect(spots[index].distance_to(spots[index + 1]) > 1.6, "room between two beds")
	ring.scatter()
	for id: String in homes:
		expect_equal(ward.bed(id).transform, homes[id], "%s never moved" % id)
	for at: Vector3 in [Vector3(0.6, 0, 2.7), Vector3(-0.4, 0, -1.4), Vector3(3.2, 0, 0.6)]:
		expect(ring.seen(ring.meant(ring.seen(at))).distance_to(ring.seen(at)) < 0.1, "a tap goes where it points: %s" % at)
	ward.tabletop.toggle()
	_step(ward, 1.5)
	expect_equal(ring.share, 0.0)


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


## Casualty too: its cubicles round the triage desk, on the same spot of the
## table, and everybody where they belong.
func test_casualty_gathers_round_its_desk() -> void:
	var made := _phone()
	var ward := made[0] as Ward
	var phone := made[1] as FakeTableLink
	phone.flat = Rect2(-1.2, -0.8, 2.4, 1.6)
	ward.tabletop.toggle()
	phone.hold_at(Vector3(0, 0.5, 0.6), Vector3.ZERO, false)
	_see(ward, phone, 3.0)
	var view := ward.tabletop.view
	var ring := ward.tabletop.ring
	var spot := view.anchor
	ward.enter_casualty()
	_see(ward, phone, 3.0)
	expect_equal(ring.share, 1.0)
	expect(view.placed and view.anchor.distance_to(spot) < 0.001, "on the same spot")
	expect(ring.bounds.size.x < 10.5, "%s" % ring.bounds)
	var nurse := ward.casualty.nurse
	var home := nurse.position
	var trolley := ward.casualty.trolleys[0].transform
	ring.gather()
	expect(nurse.position.distance_to(WardTable.CASUALTY_DESK + (home - CasualtyRoom.DESK)) < 0.1, "the nurse goes with her desk: %s" % nurse.position)
	expect(absf(ward.player.position.y - Ward.CASUALTY_AT.y) < 0.1, "on casualty's floor")
	expect(view.footprint.has_point(Vector2(ward.player.position.x, ward.player.position.z)), "and on the table: %s" % ward.player.position)
	ring.scatter()
	expect_equal(nurse.position, home)
	expect_equal(ward.casualty.trolleys[0].transform, trolley)

extends TestCase
## The player's real room (1.36.0): the bed stands on floor the phone has
## seen, clear of walls and furniture, and settles as the phone learns where
## the floor is; nothing sharp is held up at a real person; somebody who
## walks in stops the operation; and what falls lands on their floor.

const STEP := 1.0 / 30.0


func cleanup() -> void:
	super.cleanup()
	TableView.link_override = null
	RoomGuard.agreed = false
	RoomGuard.on_feet = 0.0


func _phone() -> FakeTableLink:
	RoomGuard.agreed = true
	RoomGuard.on_feet = 0.0
	var phone := FakeTableLink.new()
	phone.flat = Rect2(-4, -4, 8, 8)
	phone.said = "seeing"
	phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), false)
	TableView.link_override = phone
	return phone


func _theatre(tremor: float = 0.0) -> PracticeTheatre:
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.created = true
	doctor.opening_seen = true
	var theatre := PracticeTheatre.new(doctor)
	theatre.next_seed = 3
	theatre.operation_setup = {"complication": "none"}
	add_node(theatre)
	theatre.set_process(false)
	theatre.operation.tremor = tremor
	return theatre


func _inside(theatre: Theatre) -> InsideTheatre:
	return (theatre.view as OperationView).inside


func _see(theatre: Theatre, phone: FakeTableLink, seconds: float) -> void:
	for frame in int(seconds / STEP):
		phone.take(false)
		theatre.update(STEP)


func _walk(theatre: Theatre, phone: FakeTableLink, to: Vector3, look: Vector3, seconds: float) -> void:
	var from := phone.at.origin
	var frames := maxi(1, int(seconds / STEP))
	for frame in frames:
		phone.hold_at(from.lerp(to, (frame + 1.0) / frames), look, false)
		theatre.update(STEP)


## True when no part of the bed, or of the doctor's strip beside it, stands
## in any of the pretend room's things or beyond its walls.
func _bed_is_clear(inside: InsideTheatre, phone: FakeTableLink) -> bool:
	var plan := inside.view.floor_plan()
	for rect in InsidePlaces.NEEDS:
		for x in 9:
			for y in 5:
				var at := plan * (rect.position + Vector2(x / 8.0, y / 4.0) * rect.size)
				if not phone.flat.has_point(at):
					return false
				for box in phone.things:
					if Rect2(box.position.x, box.position.z, box.size.x, box.size.z).has_point(at):
						return false
	return true


func test_the_bed_never_stands_in_a_wall() -> void:
	# A small room, pointed at from everywhere: the floor ends at its walls.
	for eye: Vector3 in [Vector3(0, 1.6, 1.3), Vector3(-1.2, 1.6, 0.6), Vector3(1.3, 1.5, -0.4), Vector3(0.2, 1.6, -1.3)]:
		for look: Vector3 in [Vector3(0, 0, 0), Vector3(1.2, 0, 0.9), Vector3(-1.3, 0, -1.0)]:
			if Vector2(eye.x - look.x, eye.z - look.z).length() < 0.6:
				continue
			var phone := _phone()
			phone.flat = Rect2(-1.8, -1.6, 3.6, 3.2)
			phone.hold_at(eye, look, false)
			var theatre := _theatre()
			var inside := _inside(theatre)
			_see(theatre, phone, 5.0)
			if inside.view.can_place():
				inside.tap(Vector2(300, 300))
				expect(inside.view.placed and _bed_is_clear(inside, phone), "from %s towards %s: %s" % [eye, look, inside.view.anchor])
			else:
				expect(inside.waits(), "or it isn't put down at all")
			theatre.free()


func test_the_bed_goes_round_the_furniture() -> void:
	var phone := _phone()
	phone.things = [AABB(Vector3(0.5, 0, -0.3), Vector3(0.8, 0.45, 0.6)), AABB(Vector3(-2.6, 0, -2.0), Vector3(0.9, 0.8, 2.4))]
	var theatre := _theatre()
	var inside := _inside(theatre)
	_see(theatre, phone, 5.0)
	expect(inside.view.can_place(), "there is room beside the sofa: %s" % inside.view.hint())
	inside.tap(Vector2(300, 300))
	expect(_bed_is_clear(inside, phone), "and that is where it goes")
	for part: String in ["lead", "anaesthetist", "runner"]:
		var at := inside.view.floor_plan() * Vector2((inside.places[part] as Vector3).x, (inside.places[part] as Vector3).z)
		for box in phone.things:
			expect(not Rect2(box.position.x, box.position.z, box.size.x, box.size.z).has_point(at), "%s isn't in the sofa" % part)


func test_no_room_is_no_room() -> void:
	var phone := _phone()
	phone.flat = Rect2(-0.7, -0.7, 1.4, 1.8)
	var theatre := _theatre()
	var inside := _inside(theatre)
	_see(theatre, phone, 4.0)
	expect(not inside.view.can_place(), "a corridor is no theatre")
	expect_equal(inside.view.hint(), "measuring")
	inside.tap(Vector2(300, 300))
	expect(inside.view.looking())
	_see(theatre, phone, 12.0)
	expect(inside.card != null, "after a while there is another way")
	inside.card.button("seated").pressed.emit()
	expect(inside.view.drawn and inside.view.seated and not inside.waits(), "the theatre comes to the chair")
	# And the phone turns the head in it.
	_see(theatre, phone, 0.3)
	var yaw := inside.view.yaw
	phone.hold_at(phone.at.origin, phone.at.origin + Vector3(1, -0.4, -1), false)
	_see(theatre, phone, 0.2)
	expect(absf(angle_difference(yaw, inside.view.yaw)) > 0.6, "turning the phone turns the head")


func test_the_player_can_say_there_is_room() -> void:
	var phone := _phone()
	phone.flat = Rect2(-0.7, -0.7, 1.4, 1.8)
	var theatre := _theatre()
	var inside := _inside(theatre)
	_see(theatre, phone, 16.0)
	inside.card.button("anyway").pressed.emit()
	_see(theatre, phone, 0.5)
	inside.tap(Vector2(300, 300))
	expect(inside.view.placed)


func test_a_table_top_is_no_floor() -> void:
	var link := FakeTableLink.new()
	link.level_flats = [PackedVector3Array([Vector3(-2, 0, -2), Vector3(2, 0, -2), Vector3(2, 0, 2), Vector3(-2, 0, 2)])]
	expect(RoomMap.is_raised(link, Vector3(0, 0.45, 0)), "a seat has the floor under it")
	expect(not RoomMap.is_raised(link, Vector3(0, 0.05, 0)), "the floor hasn't")


func test_the_bed_settles_onto_the_real_floor() -> void:
	# The phone's first floor is nine centimetres too high, as on the real
	# walks, and it finds out while the player walks round.
	var phone := _phone()
	phone.wrong_floor = 0.09
	var theatre := _theatre()
	var inside := _inside(theatre)
	_see(theatre, phone, 1.6)
	inside.tap(Vector2(300, 300))
	expect(inside.view.placed)
	expect_between(inside.view.anchor.y, 0.08, 0.1)
	_see(theatre, phone, 0.3)
	phone.wrong_floor = 0.0
	var foot := inside.view.anchor
	var seen := phone.at.affine_inverse() * foot
	for frame in 6:
		phone.take(false)
		theatre.update(STEP)
		var now := phone.at.affine_inverse() * inside.view.anchor
		expect(Vector2(now.x / now.z, now.y / now.z).distance_to(Vector2(seen.x / seen.z, seen.y / seen.z)) < 0.001,
			"nobody sees it move: it goes along the line it is looked at")
	_walk(theatre, phone, Vector3(1.0, 1.6, 0.9), Vector3(0, 0.4, 0), 3.0)
	expect_between(inside.view.anchor.y, -0.01, 0.01, "and it stands on the floor")


func test_the_bed_goes_with_the_phones_map() -> void:
	var phone := _phone()
	var theatre := _theatre()
	var inside := _inside(theatre)
	_see(theatre, phone, 1.6)
	inside.tap(Vector2(300, 300))
	_see(theatre, phone, 0.3)
	var before := inside.view.eyes()
	# The phone finds that its whole map was 12 cm and 3 degrees out: it and
	# the bed move together, and nothing is seen to happen.
	phone.moved = Vector3(0.12, 0, -0.05)
	phone.spun = 0.05
	phone.at = Transform3D(Basis(Vector3.UP, 0.05), phone.moved) * phone.at
	_see(theatre, phone, 0.1)
	var after := inside.view.eyes()
	expect(before.origin.distance_to(after.origin) < 0.002, "moved %.3f" % before.origin.distance_to(after.origin))
	expect(before.basis.get_rotation_quaternion().angle_to(after.basis.get_rotation_quaternion()) < 0.002)


func test_a_real_wall_stops_whoever_walks_into_it() -> void:
	var phone := _phone()
	phone.walls = [[Vector2(1.9, -3), Vector2(1.9, 3)]]
	var theatre := _theatre()
	var inside := _inside(theatre)
	_see(theatre, phone, 2.0)
	inside.tap(Vector2(300, 300))
	_see(theatre, phone, 0.5)
	expect(inside.view.placed)
	_walk(theatre, phone, Vector3(1.0, 1.6, 1.2), Vector3(3.0, 1.2, 1.2), 1.6)
	expect_equal(inside.view.guard.stopped, "")
	_walk(theatre, phone, Vector3(2.0, 1.6, 1.2), Vector3(3.0, 1.2, 1.2), 1.6)
	expect_equal(inside.view.guard.stopped, "close")
	expect(RoomGuard.standing(phone.at).x < 1.9, "before they reach it")
	expect(inside.card != null and inside.waits())


## A theatre on a real floor, with something in the doctor's hand, looking
## across it.
func _with(tool: String, tremor: float = 0.0) -> Array:
	var phone := _phone()
	var theatre := _theatre(tremor)
	var inside := _inside(theatre)
	_see(theatre, phone, 1.6)
	inside.tap(Vector2(300, 300))
	_walk(theatre, phone, Vector3(0, 1.6, 1.4), Vector3(0, 1.25, -1.0), 1.5)
	theatre.operation.in_hand = tool
	_see(theatre, phone, 0.2)
	return [theatre, phone, inside]


func test_nothing_sharp_is_held_up_at_a_real_person() -> void:
	for tool: String in ["scalpel", "scissors", "needle_holder"]:
		var made := _with(tool)
		var theatre := made[0] as Theatre
		var phone := made[1] as FakeTableLink
		var inside := made[2] as InsideTheatre
		var up := (inside.hands.get_node("GloveR") as Node3D).position.y
		expect(not inside.sharps_down)
		phone.who = [["person", 0.9, Rect2(0.72, 0.02, 0.09, 0.2)]]
		_see(theatre, phone, 0.1)
		expect(inside.sharps_down, "at once (%s)" % tool)
		expect(inside.waits(), "and it can't be used")
		expect_equal(inside.bar.saying(), str(InsideTheatre.data()["safety"]["notes"]["sharps"]))
		_see(theatre, phone, 0.5)
		expect((inside.hands.get_node("GloveR") as Node3D).position.y < up - 0.2, "the hand is down")
		phone.who = []
		_see(theatre, phone, 1.6)
		expect(not inside.sharps_down and not inside.waits(), "they've gone, and on it goes")
		theatre.free()


func test_a_swab_is_not_a_weapon_but_nobody_real_is_operated_on() -> void:
	var made := _with("swab")
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var inside := made[2] as InsideTheatre
	phone.who = [["person", 0.9, Rect2(0.7, 0.02, 0.1, 0.24)]]
	_see(theatre, phone, 0.6)
	expect(not inside.sharps_down and not inside.waits(), "nothing stops for them")
	expect(inside.press(inside.screen.size * Vector2(0.75, 0.12)), "a touch on them is not a touch on the patient")
	expect(inside.tap(inside.screen.size * Vector2(0.75, 0.12)), "and does nothing")
	expect_equal(inside.bar.saying(), str(InsideTheatre.data()["safety"]["notes"]["person"]))
	var over := inside.view.find_child("Front", true, false) as CanvasLayer
	expect(over.visible, "and they are drawn in front of the theatre")


func test_somebody_who_walks_in_stops_the_operation() -> void:
	var made := _with("swab")
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var inside := made[2] as InsideTheatre
	phone.who = [["person", 0.9, Rect2(0.35, 0.0, 0.3, 0.9)]]
	_see(theatre, phone, 0.8)
	expect_equal(inside.view.guard.stopped, "visitor")
	expect(inside.card != null and inside.card.button("carry_on").disabled, "not while they stand there")
	phone.who = []
	_see(theatre, phone, 1.6)
	expect(not inside.card.button("carry_on").disabled)
	inside.card.button("carry_on").pressed.emit()
	_see(theatre, phone, 0.3)
	expect(not inside.waits())


func test_a_photo_on_the_wall_is_only_a_picture() -> void:
	var made := _with("scalpel")
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var inside := made[2] as InsideTheatre
	phone.who = [["person", 0.9, Rect2(0.8, 0.05, 0.06, 0.12)]]
	_see(theatre, phone, 1.0)
	expect(inside.sharps_down and not inside.bar.picture.visible)
	_see(theatre, phone, 3.0)
	expect(inside.bar.picture.visible, "it hasn't moved: the player may know better")
	inside.bar.picture.pressed.emit()
	_see(theatre, phone, 1.0)
	expect(not inside.sharps_down, "and it is left alone from then on")
	phone.who = [["person", 0.9, Rect2(0.8, 0.05, 0.06, 0.12)], ["person", 0.9, Rect2(0.2, 0.1, 0.2, 0.6)]]
	_see(theatre, phone, 0.3)
	expect(inside.sharps_down, "but a real one still counts")


func test_the_cat_gets_a_word() -> void:
	var made := _with("swab")
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var inside := made[2] as InsideTheatre
	phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.0), false)
	phone.who = [["cat", 0.8, Rect2(0.4, 0.45, 0.16, 0.2)]]
	_see(theatre, phone, 0.8)
	expect_equal(inside.bar.saying(), str(InsideTheatre.data()["safety"]["notes"]["cat"]))
	expect(not inside.waits() and not inside.sharps_down, "a cat stops nothing. It never has")


func test_where_somebody_is_and_back_again() -> void:
	var link := FakeTableLink.new()
	link.shift = Vector2(0.03, -0.02)
	link.who = [["person", 0.9, Rect2(0.55, 0.2, 0.2, 0.5)]]
	link.hold_at(Vector3(0.4, 1.5, 1.0), Vector3(0, 0.8, -1.0), false)
	link.start(link.screen, 1, true)
	link.poll()
	var people := RoomPeople.new()
	people.watch(link, STEP)
	expect_equal(people.there.size(), 1)
	var back := people.shown(link)[0]
	expect(back.get_center().distance_to(Vector2(0.65, 0.45)) < 0.005 and absf(back.size.x - 0.2) < 0.005, str(back))


func test_running_with_scissors() -> void:
	var made := _with("scissors")
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var inside := made[2] as InsideTheatre
	_walk(theatre, phone, Vector3(1.6, 1.6, 1.4), Vector3(4, 1.4, 1.4), 0.8)
	expect_equal(inside.view.guard.stopped, "fast")
	var fallen := inside.find_child("DroppedScissors", false, false) as DroppedTool
	expect(fallen != null, "they're on the floor")
	expect(inside.hands.fumbling(), "and the hand is empty")
	var said := theatre.operation.speaker
	expect(not said.is_empty())


func test_tired_hands_drop_things_once() -> void:
	var dropped := 0
	for day in 12:
		var phone := _phone()
		var theatre := _theatre(0.9)
		theatre.profile.day = day + 1
		var inside := _inside(theatre)
		_see(theatre, phone, 1.6)
		inside.tap(Vector2(300, 300))
		_see(theatre, phone, 1.0)
		_walk(theatre, phone, Vector3(1.9, 1.6, 1.4), Vector3(2.4, 0.9, 0.7), 1.6)
		theatre.operation.in_hand = "swab"
		theatre.operation.phase = "act"
		_see(theatre, phone, 0.1)
		_walk(theatre, phone, Vector3(1.4, 1.6, 1.6), Vector3(0.2, 0.9, 0.2), 1.0)
		dropped += 1 if inside.find_child("DroppedSwab", false, false) != null else 0
		theatre.free()
	expect(dropped > 3 and dropped < 12, "mostly, on four hours' sleep: %d of 12" % dropped)

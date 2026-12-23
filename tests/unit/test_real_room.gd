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
	RoomGuard.outside = false
	RoomGuard.sitting = false
	RoomGuard.on_feet = 0.0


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
	if TableView.link_override != null:
		(TableView.link_override as FakeTableLink).straight_in(_inside(theatre).view)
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
		if not _inside(theatre).view.guard.stopped.is_empty():
			return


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
				inside.tap(Vector2(300, 300))
				expect(not inside.view.troubled() or inside.waits(), "or not where the phone knows better")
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


## Furniture all along both sides of where they point.
func _crowd(phone: FakeTableLink) -> void:
	for x in 4:
		phone.ground.append([Rect2(-3 + x * 1.5, -3, 1.5, 2.7), 0.5])
		phone.ground.append([Rect2(-3 + x * 1.5, 0.35, 1.5, 0.75), 0.5])


func test_no_room_is_no_room() -> void:
	var phone := _phone()
	_crowd(phone)
	var theatre := _theatre()
	var inside := _inside(theatre)
	_see(theatre, phone, 4.0)
	expect(not inside.view.can_place(), "a corridor is no theatre")
	expect_equal(inside.view.hint(), "crowded")
	expect(inside.view.showing, "though they can see one")
	inside.tap(Vector2(300, 300))
	expect(inside.view.looking() and inside.card != null, "and there is another way at once")
	inside.card.button("seated").pressed.emit()
	expect(inside.view.small and not inside.view.drawn, "a small theatre for the table comes instead, still in their room")


func test_the_player_can_say_there_is_room() -> void:
	var phone := _phone()
	_crowd(phone)
	var theatre := _theatre()
	var inside := _inside(theatre)
	_see(theatre, phone, 4.0)
	inside.tap(Vector2(300, 300))
	inside.card.button("anyway").pressed.emit()
	expect(inside.view.placed, "then that's where it is")
	_see(theatre, phone, 12.0)
	expect(inside.card == null and inside.view.placed and not inside.view.small, "and nobody asks again")


func test_a_tight_room_gets_a_smaller_theatre_by_itself() -> void:
	var phone := _phone()
	_crowd(phone)
	var theatre := _theatre()
	var inside := _inside(theatre)
	_see(theatre, phone, 6.0)
	expect(not inside.view.small and inside.view.life > 1.4, "people stand closer first: %.2f" % inside.view.life)
	_see(theatre, phone, 8.0)
	expect(inside.view.small and inside.view.placed and inside.card == null, "and then it is a small one, and nobody was asked anything")


func test_half_a_floor_is_the_players_word() -> void:
	# What the phone hasn't seen yet it can't know: they said it was clear.
	var phone := _phone()
	phone.flat = Rect2(-0.7, -0.7, 1.4, 1.8)
	var theatre := _theatre()
	var inside := _inside(theatre)
	_see(theatre, phone, 4.0)
	expect(not inside.view.can_place())
	expect_equal(inside.view.hint(), "measuring")
	inside.tap(Vector2(300, 300))
	expect(inside.view.placed and not inside.view.guessed)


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
func _with(tool: String, tremor: float = 0.0, outside: bool = false) -> Array:
	var phone := _phone(outside)
	var theatre := _theatre(tremor)
	var inside := _inside(theatre)
	_see(theatre, phone, 3.4 if outside else 1.6)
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
	phone.who = [["person", 0.9, Rect2(0.8, 0.05, 0.08, 0.16)]]
	_see(theatre, phone, 1.0)
	expect(inside.sharps_down and not inside.bar.picture.visible)
	_see(theatre, phone, 3.0)
	expect(inside.bar.picture.visible, "it hasn't moved: the player may know better")
	inside.bar.picture.pressed.emit()
	_see(theatre, phone, 1.0)
	expect(not inside.sharps_down, "and it is left alone from then on")
	phone.who = [["person", 0.9, Rect2(0.8, 0.05, 0.08, 0.16)], ["person", 0.9, Rect2(0.3, 0.1, 0.1, 0.24)]]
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


# --- Outdoors -------------------------------------------------------------------------

func test_the_phone_cannot_tell_so_the_player_is_asked() -> void:
	var phone := _phone()
	RoomGuard.agreed = false
	var inside := _inside(_theatre())
	expect(inside.card != null and inside.waits())
	expect_equal(phone.asked, 0, "the camera isn't on yet")
	inside.card.button("outside").pressed.emit()
	expect(RoomGuard.outside and inside.card != null and phone.asked == 0, "there is a list for outdoors")
	var said := " ".join(RoomKeeper.words(["lines"]))
	for danger: String in ["road", "water", "steps", "drain", "terrace", "shade", "alone"]:
		expect(danger in said.to_lower(), danger)
	inside.card.button("clear").pressed.emit()
	expect(phone.asked > 0 and inside.card == null, "then the camera")


func test_outdoors_nobody_mentions_the_sofa() -> void:
	RoomGuard.outside = true
	var safe: Dictionary = InsideTheatre.data()["safety"]
	var said := []
	for hint: String in InsideTheatre.data()["hints"]:
		if hint not in ["drawn", "drawn_keys", "denied"]:
			said.append(RoomKeeper.hint_words(hint))
	for note: String in safe["notes"]:
		said.append(RoomKeeper.words(["notes", note]))
	for stop: String in safe["stops"]:
		said.append(" ".join(RoomKeeper.words(["stops", stop])))
	for card: String in ["tight", "uneven"]:
		said.append(" ".join(RoomKeeper.words([card, "lines"])))
	for line: String in said:
		for word: String in ["sofa", "laundry", "furniture", "your house", "another room", "of yours", "floor"]:
			expect(word not in line.to_lower() or line.begins_with("Both feet"), "'%s' in: %s" % [word, line])
	for key: String in (safe["outside"]["stops"] as Dictionary).keys():
		expect((safe["stops"] as Dictionary).has(key), key)


func test_a_slope_is_no_place_for_a_table() -> void:
	# The phone's two ideas of one bit of ground, as in the leafy yard.
	for outside: bool in [true, false]:
		var phone := _phone(outside)
		phone.ground = [[Rect2(-3, -3, 6, 6), -0.19]]
		var theatre := _theatre()
		var inside := _inside(theatre)
		_see(theatre, phone, 4.0)
		expect_equal(inside.view.can_place(), not outside, "a floor with a cellar's reflection in it is still a floor")
		if outside:
			expect_equal(inside.view.hint(), "uneven")
			_see(theatre, phone, 12.0)
			expect(inside.card != null)
			inside.card.button("anyway").pressed.emit()
			_see(theatre, phone, 0.5)
			expect(inside.view.placed, "the player may know better")
		theatre.free()


func test_bumps_the_phone_finds_out_about_later() -> void:
	for outside: bool in [true, false]:
		var phone := _phone(outside)
		var theatre := _theatre()
		var inside := _inside(theatre)
		_see(theatre, phone, 3.5)
		inside.tap(Vector2(300, 300))
		_see(theatre, phone, 1.0)
		expect(inside.view.placed and inside.card == null)
		phone.ground = [[Rect2(-3, -3, 6, 6), -0.19]]
		_see(theatre, phone, 1.5)
		expect_equal(inside.card != null, outside, "only the ground outdoors is ever bumpy")
		if outside:
			expect(inside.waits(), "nobody operates on a slope")
			inside.card.button("anyway").pressed.emit()
			_see(theatre, phone, 2.0)
			expect(inside.card == null and inside.view.placed, "said once")
			inside.view.lift()
			_see(theatre, phone, 3.5)
			expect(not inside.view.can_place(), "another place is looked at afresh")
		theatre.free()


func test_the_edge_of_a_kerb_stops_them() -> void:
	for outside: bool in [true, false]:
		var phone := _phone(outside)
		phone.flat = Rect2(-3, -3, 5, 6)
		phone.ground = [[Rect2(1.9, -3, 5, 6), -0.16]]
		var theatre := _theatre()
		var inside := _inside(theatre)
		_see(theatre, phone, 3.5)
		inside.tap(Vector2(300, 300))
		_see(theatre, phone, 0.5)
		expect(inside.view.placed and _bed_is_clear(inside, phone), "the bed keeps off the road")
		_walk(theatre, phone, Vector3(2.4, 1.6, 1.2), Vector3(5.0, 0.6, 1.2), 3.6)
		expect_equal(inside.view.guard.stopped, "edge")
		expect(RoomGuard.standing(phone.at).x < 1.95, "before the kerb")
		theatre.free()


func test_somebody_at_the_far_end_of_the_park() -> void:
	var made := _with("scalpel", 0.0, true)
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var inside := made[2] as InsideTheatre
	phone.who = [["person", 0.9, Rect2(0.7, 0.3, 0.02, 0.06)]]
	_see(theatre, phone, 1.0)
	expect(not inside.sharps_down and not inside.waits(), "is no reason to stop")
	phone.who = [["person", 0.9, Rect2(0.7, 0.1, 0.09, 0.2)]]
	_see(theatre, phone, 0.4)
	expect(inside.sharps_down, "but somebody a few steps away is")


func test_a_place_where_everybody_walks_through() -> void:
	var made := _with("swab", 0.0, true)
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var inside := made[2] as InsideTheatre
	for time in 3:
		phone.who = [["person", 0.9, Rect2(0.35, 0.0, 0.3, 0.9)]]
		_see(theatre, phone, 0.8)
		expect_equal(inside.view.guard.stopped, "visitor" if time < 2 else "busy")
		phone.who = []
		_see(theatre, phone, 1.6)
		if time < 2:
			inside.card.button("carry_on").pressed.emit()
			_see(theatre, phone, 5.0)
	inside.card.button("move").pressed.emit()
	expect(inside.view.looking() and inside.view.guard.stopped.is_empty(), "somewhere quieter, then")


func test_rest_comes_sooner_in_the_sun() -> void:
	for outside: bool in [true, false]:
		var made := _with("swab", 0.0, outside)
		RoomGuard.on_feet = 605.0
		_see(made[0], made[1], 0.2)
		expect_equal((made[2] as InsideTheatre).view.guard.stopped, "rest" if outside else "")
		(made[0] as Theatre).free()


func test_a_phone_that_has_had_enough() -> void:
	var made := _with("swab", 0.0, true)
	var theatre := made[0] as Theatre
	var phone := made[1] as FakeTableLink
	var inside := made[2] as InsideTheatre
	var notes: Dictionary = InsideTheatre.data()["safety"]["notes"]
	inside.bar.say("")
	phone.hot = 1
	_see(theatre, phone, 0.2)
	expect_equal(inside.bar.saying(), str(notes["warm"]))
	_see(theatre, phone, 7.0)
	phone.hot = 2
	_see(theatre, phone, 0.2)
	expect_equal(inside.bar.saying(), str(notes["hot"]))
	expect_equal(phone.asked, TableLink.EASY, "the smallest picture is the least work")
	_see(theatre, phone, 7.0)
	phone.charge = 0.07
	_see(theatre, phone, 0.2)
	expect_equal(inside.bar.saying(), str(notes["battery"]))
	phone.hot = 3
	_see(theatre, phone, 0.3)
	expect(inside.card != null and inside.card.button("carry_on").disabled)
	phone.hot = 2
	_see(theatre, phone, 0.2)
	expect(not inside.card.button("carry_on").disabled)


func test_the_team_has_opinions_about_the_open_air() -> void:
	for outside: bool in [true, false]:
		var made := _with("", 0.0, outside)
		var inside := made[2] as InsideTheatre
		_see(made[0], made[1], 20.0)
		var pool: Array = InsideTheatre.data()["lines"]["outside"]
		var told := pool.filter(func(entry: Dictionary) -> bool: return inside.screen.profile.said.has(PlayerProfile.said_key("", str(entry["text"]))))
		expect_equal(told.size(), 1 if outside else 0, "once an operation")
		(made[0] as Theatre).free()

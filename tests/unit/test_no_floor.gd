extends TestCase
## Nobody has to find a floor before they see anything (1.38.1). The first
## person to try the operating theatre on a real iPhone sat at a desk and
## held it up to a wall, and saw a wall. So: the bed is there from the first
## picture on, wherever the phone points and however unsure it is; it can be
## started from a chair; and it settles, or moves out of the way, once the
## phone has seen the room.

const STEP := 1.0 / 30.0
const DESK := Vector3(0, 1.1, 0)
const SCREEN := Vector2(1334, 750)

var phone: FakeTableLink
var theatre: PracticeTheatre
var inside: InsideTheatre
var view: InsideView


func cleanup() -> void:
	super()
	TableView.link_override = null
	RoomGuard.agreed = false
	RoomGuard.outside = false
	RoomGuard.on_feet = 0.0


## In the theatre with a phone that has seen no floor, and isn't sure of
## anything, held level.
func _at_the_desk(eye: Vector3 = DESK, sure: bool = false) -> void:
	RoomGuard.agreed = true
	RoomGuard.on_feet = 0.0
	RoomGuard.sitting = false
	phone = FakeTableLink.new()
	phone.flat = Rect2()
	phone.sure = sure
	phone.said = "seeing"
	phone.hold_at(eye, eye + Vector3.FORWARD, false)
	TableView.link_override = phone
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.created = true
	doctor.opening_seen = true
	theatre = PracticeTheatre.new(doctor)
	theatre.next_seed = 3
	theatre.operation_setup = {"complication": "none"}
	add_node(theatre)
	theatre.set_process(false)
	inside = (theatre.view as OperationView).inside
	view = inside.view
	phone.straight_in(view)


func _see(seconds: float) -> void:
	for frame in int(seconds / STEP):
		phone.take(false)
		theatre.update(STEP)


func _hold(eye: Vector3, look: Vector3, seconds: float) -> void:
	var from := phone.at
	var to := Transform3D(Basis.IDENTITY, eye).looking_at(look)
	var frames := maxi(1, int(seconds / STEP))
	for frame in frames:
		phone.at = from.interpolate_with(to, (frame + 1.0) / frames)
		phone.take(false)
		theatre.update(STEP)


## Where a place of the theatre is in the picture, as shares of the half
## screen from its middle: within 1 is in it.
func _in_picture(place: Vector3) -> Vector2:
	var seen := view.eyes().affine_inverse() * place
	expect(seen.z < 0.0, "in front of them")
	return Vector2(seen.x * float(phone.lens[0]), seen.y * float(phone.lens[1])) / -seen.z


func _expect_in_picture(place: Vector3, what: String) -> void:
	var at := _in_picture(place)
	expect(absf(at.x) < 0.9 and absf(at.y) < 0.97, "%s is in the picture: %s" % [what, at])


func test_the_patient_is_there_at_once_wherever_the_phone_points() -> void:
	# An iPhone SE, and the longer ones, which see less up and down.
	for size: Vector2i in [Vector2i(1334, 750), Vector2i(1688, 780)]:
		tree.root.size = size
		for look: Vector3 in [Vector3(0, 0, -1), Vector3(1, 0.05, 0.2), Vector3(-0.3, -0.25, 1), Vector3(0.4, -0.6, -1)]:
			for eye: Vector3 in [DESK, Vector3(0.4, 1.55, 2.0)]:
				_at_the_desk(eye)
				phone.hold_at(eye, eye + look, false)
				_see(0.3)
				expect(view.showing and view.guessed == false and view.looking(), "from the first pictures on")
				_expect_in_picture(InsideTheatre.WOUND, "the patient")
				if look.y > -0.4:
					_expect_in_picture((inside.places["lead"] as Vector3) + Vector3(0, 1.3, 0), "the surgeon")
				expect_equal(view.hint(), "guessed")
				expect(inside.bar.here.visible, "and there is a button to start with")
				expect_equal(theatre.camera.cull_mask & 1, 1, "it is really drawn")
				theatre.free()
	tree.root.size = Vector2i(1688, 780)


func test_it_can_all_be_done_from_the_chair() -> void:
	_at_the_desk()
	_see(1.0)
	inside.bar.here.pressed.emit()
	expect(view.placed and view.guessed and view.small and not inside.waits(), "nobody waits for a floor")
	_see(1.0)
	expect(not inside.bar.here.visible)
	expect_equal(view.hint(), "placed_small")
	expect_equal(inside.bar.saying(), "", "how to get about can wait until the board is read")
	expect(not inside.at_the_table())
	inside._on_sign("table")
	expect_equal(inside.bar.saying(), RoomKeeper.hint_words("lean"), "the phone does the walking")
	var wound := view.in_room(InsideTheatre.WOUND)
	_hold(wound + Vector3(0, 0.16, 0.1), wound, 1.0)
	expect(inside.at_the_table(), "leaning in is enough: %.2f m" % view.away_from(InsideTheatre.WOUND))
	_see(20.0)
	expect(not inside.waits() and not view.drifting(), "an unsure phone is sure enough for a chair")
	expect_equal(view.guard.stopped, "")


func test_a_larger_one_is_worked_on_from_further_off() -> void:
	_at_the_desk()
	_see(1.0)
	inside.bar.here.pressed.emit()
	_see(1.0)
	var wound := view.in_room(InsideTheatre.WOUND)
	_hold(wound + Vector3(0, 0.45, 0.35), wound, 1.0)
	expect(not inside.at_the_table(), "too far to see, let alone to cut")
	view._make(view.size / 2.0)
	wound = view.in_room(InsideTheatre.WOUND)
	_hold(wound + Vector3(0, 0.45, 0.35), wound, 1.0)
	expect(inside.at_the_table(), "two fingers made it larger, and that will do: 1:%.1f, %.2f m" % [view.size, view.away_from(InsideTheatre.WOUND)])


func test_it_comes_along_until_it_is_put_down() -> void:
	_at_the_desk()
	_see(0.5)
	var was := view.anchor
	_hold(DESK, DESK + Vector3(0.3, 0, -1), 0.5)
	_see(0.5)
	expect(view.anchor.distance_to(was) < 0.01, "a glance aside moves nothing")
	_hold(DESK, DESK + Vector3(1, 0, 0.3), 0.6)
	_see(1.0)
	expect(view.anchor.x > 1.5, "turned round, it is in front of them again: %s" % view.anchor)
	_expect_in_picture(InsideTheatre.WOUND, "the patient")
	inside.tap(Vector2(300, 300))
	was = view.anchor
	_hold(DESK, DESK + Vector3(0, 0, -1), 0.6)
	_see(1.0)
	expect_equal(view.anchor, was, "and then it stays where it is")


func test_a_surface_seen_later_moves_nothing_anybody_sees() -> void:
	for tall: float in [0.6, 0.8, 0.95]:
		_at_the_desk(Vector3(0, tall, 0), true)
		phone.hold_at(Vector3(0, tall, 0), Vector3(0, tall - 0.5, -0.5), false)
		_see(1.0)
		inside.tap(Vector2(300, 300))
		_see(3.0)
		var before := view.eyes()
		expect(view.placed and view.guessed, "only a guess so far")
		phone.flat = Rect2(-4, -4, 8, 8)
		_see(1.0)
		expect(not view.guessed, "it stands on something real now")
		expect(absf(view.in_room(Vector3.ZERO).y) < 0.02, "on it: %s" % view.in_room(Vector3.ZERO))
		_see(2.0)
		expect(before.origin.distance_to(view.eyes().origin) < 0.05, "from %.2f m: %s, then %s" % [tall, before.origin, view.eyes().origin])
		theatre.free()


## As large as life is only for a floor the phone has seen: on a guess it
## once stood in mid-air, half a metre off, with everybody's head cut off.
func test_as_large_as_life_only_on_a_real_floor() -> void:
	_at_the_desk(Vector3(0, 1.4, 0), true)
	view.by_itself = true
	_see(8.0)
	expect(view.small and view.showing and not view.placed, "small and whole, and it waits for something to stand on")
	phone.flat = Rect2(-4, -4, 8, 8)
	_hold(Vector3(0, 1.4, 0), Vector3(0, 0, -1.2), 0.8)
	_see(4.0)
	expect(view.placed and not view.small and not view.guessed, "there is a floor")
	expect(absf(view.anchor.y) < 0.02, "and it stands on that: %s" % view.anchor)


## Standing, on a bit of floor that the phone has seen.
func _on_a_bit_of_floor() -> void:
	_at_the_desk(Vector3(0, 1.5, 0), true)
	phone.flat = Rect2(-0.7, -2.2, 1.4, 1.5)
	_hold(Vector3(0, 1.5, 0), Vector3(0, 0, -1.4), 0.5)
	phone.straight_in(view)
	_see(1.0)
	inside.tap(Vector2(300, 300))
	_see(0.5)
	expect(view.placed and not view.small, "down on the floor")


func test_it_moves_out_of_what_turns_out_to_be_there() -> void:
	_on_a_bit_of_floor()
	var was := view.anchor
	phone.flat = Rect2(-4, -4, 8, 8)
	phone.things = [AABB(Vector3(-1.2, 0, was.z - 0.75), Vector3(0.8, 0.8, 0.8))]
	phone.hold_at(phone.at.origin, was, false)
	_see(8.0)
	expect(view.anchor.distance_to(was) > 0.1 and inside.card == null, "by itself")
	var plan := view.floor_plan()
	var box := Rect2(-1.2, was.z - 0.75, 0.8, 0.8)
	for x in 9:
		expect(not box.grow(-0.05).has_point(plan * Vector2(-1.1 + x * 0.275, 0.0)), "clear of the cupboard")


func test_nowhere_to_go_is_said_and_never_the_end() -> void:
	for choice: String in ["again", "seated", "anyway"]:
		_on_a_bit_of_floor()
		phone.flat = Rect2(-4, -4, 8, 8)
		for x in 4:
			phone.ground.append([Rect2(-3 + x * 1.5, -3.9, 1.5, 3.2), 0.5])
		_see(12.0)
		expect(inside.card != null and inside.waits(), "the bed stands in a wardrobe, and so it says")
		inside.card.button(choice).pressed.emit()
		_see(0.6)
		match choice:
			"again":
				expect(view.looking() and view.showing, "still there to be seen")
			"seated":
				expect(view.small and view.showing and view.hint() in ["desk", "found"], "it comes small instead, onto what they look at")
			"anyway":
				expect(view.placed and not inside.waits(), "they know their own room")
				_see(12.0)
				expect(inside.card == null, "asked once")
		theatre.free()


## They said the floor was clear, held the phone at the wall, and only then
## looked down at the desk they had been sitting at all along.
func test_it_comes_to_the_desk_of_somebody_who_didnt_say_they_sat() -> void:
	for from: float in [0.5, 1.1]:
		# From 1.1 m up the desk passes for a floor at first.
		_at_the_desk(Vector3(0, from, 0))
		view.by_itself = true
		_see(4.0)
		expect(view.showing and view.small and not view.placed, "it is there, and it hasn't landed on nothing")
		phone.flat = Rect2(-0.6, -0.8, 1.2, 0.65)
		phone.sure = true
		_hold(Vector3(0, 0.42, 0), Vector3(0, 0.05, -0.42), 0.8)
		_see(5.5)
		expect(view.small and view.placed and inside.card == null, "and now it stands on their desk, and nobody had to press anything")
		expect(view.anchor.distance_to(view._pose.origin) / view.size < 0.7, "within reach")
		theatre.free()


func test_too_far_away_can_come_here() -> void:
	_at_the_desk(Vector3(0, 1.6, 0), true)
	phone.flat = Rect2(-9, -9, 18, 18)
	phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), false)
	_see(3.0)
	inside.tap(Vector2(300, 300))
	_hold(Vector3(0, 1.6, 5.2), Vector3(0, 1.4, 9), 5.0)
	expect_equal(view.guard.stopped, "far")
	inside.card.button("move").pressed.emit()
	_see(1.0)
	expect(view.looking() and view.showing and inside.card == null)
	_expect_in_picture(InsideTheatre.WOUND, "the patient")


func test_a_phone_with_no_idea_shows_the_room_and_comes_back() -> void:
	_at_the_desk()
	phone.blind = true
	_see(1.0)
	expect_equal(view.hint(), "looking", "a moment for the camera to wake up")
	_see(3.0)
	expect(view.showing, "and then without")
	phone.blind = false
	_see(0.5)
	inside.tap(Vector2(300, 300))
	_see(0.5)
	phone.blind = true
	_see(1.0)
	expect(view.lost() and inside.waits())
	phone.blind = false
	_see(1.0)
	expect(not view.lost() and not inside.waits())


func test_the_bed_stays_when_the_phone_sees_another_floor_far_below() -> void:
	# On one real walk the phone later took the yard under a step for the floor.
	_at_the_desk(Vector3(0, 1.3, 0.5), true)
	phone.flat = Rect2(-4, -4, 8, 8)
	_see(0.5)
	_hold(Vector3(0, 1.3, 0.5), Vector3(0, 0, -0.9), 0.5)
	inside.tap(Vector2(300, 300))
	_see(1.0)
	expect(view.placed and not view.guessed, "it stands on their floor")
	var stood := view.anchor.y
	phone.flat = Rect2()
	phone.ground = [[Rect2(-4, -4, 8, 8), -0.19]]
	phone._measured_there = false
	_see(4.0)
	expect_near(view.anchor.y, stood, 0.02, "and doesn't sink 19 cm with a floor that isn't theirs")


func test_a_covered_camera_is_said_and_nothing_is_lost() -> void:
	_at_the_desk(DESK, true)
	_see(1.0)
	inside.tap(Vector2(300, 300))
	_see(1.0)
	var stood := view.anchor
	phone.finger = true
	_see(InsideView.COVERED_FOR * 0.5)
	expect(not view.covered(), "a finger passing by is nothing")
	_see(InsideView.COVERED_FOR + 0.5)
	expect(view.covered() and view.hint() == "covered", "a black picture has a reason: %s" % view.hint())
	expect("camera" in inside.bar.saying().to_lower() or "camera" in RoomKeeper.hint_words("covered").to_lower(), "in words")
	phone.finger = false
	_see(1.0)
	expect(not view.covered() and view.placed and view.anchor.distance_to(stood) < 0.05, "and it is all still there: %s, then %s, %s" % [stood, view.anchor, view.hint()])


func test_the_card_in_their_room_says_what_the_usual_screen_says() -> void:
	_at_the_desk(DESK, true)
	phone.flat = Rect2(-4, -4, 8, 8)
	_see(1.0)
	inside.tap(Vector2(300, 300))
	_see(1.0)
	var screen := theatre.view as OperationView
	var op := theatre.operation
	expect(screen._header.visible and screen._state.visible, "one card")
	expect(op.title().to_upper() in screen._header_kicker.text and op.patient_name().to_upper() in screen._header_kicker.text,
		"which operation, and whose: %s" % screen._header_kicker.text)
	expect(not screen._instruction.text.is_empty() and screen._instruction.visible, "what to do now")
	expect(str(op.vitals.hr) in screen._state_numbers.text and "OXYGEN" in screen._state_numbers.text, "how the patient is")
	op.tremor = 1.0
	_see(0.2)
	expect("SHAKING" in screen._header_kicker.text, "and how the doctor's hands are")
	op.tremor = 0.0
	op.stability = 100.0
	_see(OperationView.NEWS_FOR + 1.0)
	expect(not screen._state_numbers.visible and screen._instruction.visible, "with nothing new it keeps to what to do")
	op.stability = 40.0
	_see(0.2)
	expect(screen._state_numbers.visible, "a patient in trouble brings the numbers back")


func test_the_way_out_is_in_the_same_corner_every_time() -> void:
	_at_the_desk(DESK, true)
	phone.flat = Rect2(-4, -4, 8, 8)
	_see(1.0)
	inside.tap(Vector2(300, 300))
	_see(1.0)
	var screen := theatre.view as OperationView
	var first := screen._ways.get_global_rect()
	expect_near(first.end.x, screen._meters.get_global_rect().end.x, 1.5, "in the corner")
	for go in 3:
		screen.step_out()
		var beside := screen._ways.get_global_rect()
		expect(not beside.intersects(screen.monitor.get_global_rect()), "beside the monitor, not under it")
		screen.step_in()
		inside = screen.inside
		view = inside.view
		phone.straight_in(view)
		_see(1.0)
		inside.tap(Vector2(300, 300))
		_see(1.0)
		var now := screen._ways.get_global_rect()
		expect(now.position.distance_to(first.position) < 1.5, "a button that wanders is no way out: %s, then %s" % [first, now])


func test_how_to_get_about_waits_until_the_board_is_read() -> void:
	RoomGuard.sitting = false
	_at_the_desk(Vector3(0, 0.42, 0), true)
	phone.flat = Rect2(-0.6, -0.8, 1.2, 0.65)
	view.sit()
	view.by_itself = true
	_hold(Vector3(0, 0.42, 0), Vector3(0, 0.05, -0.42), 0.5)
	var lean := RoomKeeper.hint_words("placed_desk")
	var said_at := ""
	for frame in int(90.0 / STEP):
		phone.take(false)
		theatre.update(STEP)
		var op := theatre.operation
		if inside.bar.saying() == lean and said_at.is_empty():
			said_at = op.phase
		if op.phase == "timeout" and not op.timeout_choices().is_empty() and frame % 20 == 0:
			op.answer_timeout("confirm" if "confirm" in op.timeout_choices() else op.timeout_choices()[0])
		if op.phase == "call" and not said_at.is_empty():
			break
	expect_equal(said_at, "call", "two things to read at once is one too many")


func test_the_words_say_what_to_do() -> void:
	for outside: bool in [false, true]:
		RoomGuard.outside = outside
		for hint: String in ["guessed", "slow"]:
			var said := RoomKeeper.hint_words(hint)
			expect("tilt the phone down" in said.to_lower() and "start here" in said, said)

extends TestCase
## Hands on things (physics for your doctor, step 4): a hand that reaches,
## stays and comes back on the game's clock; doors pushed open with a palm
## that swing shut behind; a hand on the counter at the nurses' station; a
## bed or the counter grabbed as a slip starts, which sometimes saves a fall.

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


func _night(doctor: PlayerProfile, hours: float) -> void:
	doctor.set_count(Life.BED_DAY, doctor.day)
	doctor.set_count(Life.BED, 24 * 60 + int(Life.rule("wake", 390)) - int(hours * 60.0))
	doctor.set_count(Life.ATE, 1)


func _ward(day: int, hours: float = 8.0) -> Ward:
	var doctor := _doctor(day)
	_night(doctor, hours)
	var ward := add_node(Ward.new(doctor)) as Ward
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
	return ward


## Plays until done (the doctor posed every frame, as on screen); seconds.
func _until(ward: Ward, done: Callable, seconds: float = 20.0) -> float:
	var took := 0.0
	while not bool(done.call()) and took < seconds:
		ward.update(STEP)
		# The test runner draws no frames: the rig's view of the camera is
		# looked at afresh, so it poses whenever it's in shot.
		ward.settle_camera()
		ward.player._frustum_frame = -1
		ward.player._process(STEP)
		took += STEP
	return took


func _drop(ward: Ward) -> void:
	if ward.fall != null:
		ward.fall.stop()
	ward.get_parent().remove_child(ward)
	ward.free()


## A rig on its own, standing at the origin facing +z.
func _rig() -> AvatarRig:
	var rig := AvatarRig.new(AvatarConfig.new())
	add_node(rig)
	return rig


func test_a_hand_goes_out_stays_and_comes_back_on_the_games_clock() -> void:
	var rig := _rig()
	var touched := [0]
	var arm := ArmReach.towards(rig, rig.global_transform * Vector3(0.25, 1.1, 0.4), "", func() -> void: touched[0] += 1)
	expect_equal(arm.side, "R", "the nearer hand (R is at +x)")
	arm.hold = 0.2
	var shares: Array[float] = []
	var time := 0.0
	while arm.tick(rig, STEP) and time < 5.0:
		time += STEP
		shares.append(arm.share())
		if time < arm.rise - STEP * 0.5:
			expect_equal(touched[0], 0, "no touch before the hand gets there (%.2f s)" % time)
	expect_equal(touched[0], 1, "the touch lands once")
	expect(shares.max() >= 0.999, "all the way out")
	expect(shares[-1] < 0.05, "and back")
	expect_near(time, arm.rise + arm.hold + arm.back, STEP * 1.5, "in the time it says")
	var stays := ArmReach.towards(rig, Vector3(-0.3, 1.0, 0.3))
	stays.hold = -1.0
	for frame in 90:
		expect(stays.tick(rig, STEP), "a hold until let go stays out")
	expect_near(stays.share(), 1.0, 0.001, "out")
	stays.let_go()
	var back := 0.0
	while stays.tick(rig, STEP) and back < 2.0:
		back += STEP
	expect(back <= stays.back + STEP * 1.5, "then comes back when let go (%.2f s)" % back)


func test_the_arm_really_lands_on_the_point() -> void:
	var rig := _rig()
	rig._process(STEP)
	for point: Vector3 in [Vector3(0.3, 1.0, 0.35), Vector3(-0.35, 0.95, 0.3), Vector3(0.1, 1.2, 0.45)]:
		var arm := ArmReach.towards(rig, point)
		arm.time = arm.rise
		arm.pose(rig)
		var hand: Vector3 = arm.hand(rig)
		expect(hand.distance_to(point) < 0.02, "the palm lands on %s (off by %.3f m)" % [point, hand.distance_to(point)])


func test_a_pushed_door_swings_open_then_shut_and_lets_go() -> void:
	var room := add_node(Node3D.new()) as Node3D
	var leaf := Node3D.new()
	leaf.position = Vector3(2.0, 0, 1.0)
	room.add_child(leaf)
	var door := SwingDoor.new(leaf)
	var home := leaf.transform
	expect(door.plate().x < 2.0, "the plate faces the side the doctor comes from")
	door.push()
	var opened := -1.0
	var time := 0.0
	var widest := 0.0
	while door.swinging() and time < 6.0:
		door.tick(STEP)
		time += STEP
		widest = maxf(widest, door.open_share())
		if opened < 0.0 and door.open_share() >= Ward.DOOR_THROUGH:
			opened = time
		expect(door.angle >= -0.0001 and door.angle <= SwingDoor.OPEN + 0.0001, "between shut and wide open")
	expect(opened > 0.0 and opened < 0.35, "open enough to go through quickly (%.2f s)" % opened)
	expect(widest > 0.8, "wide open (%.2f)" % widest)
	expect(time < 4.0, "then shut and still (%.1f s)" % time)
	expect(leaf.transform.is_equal_approx(home), "back exactly where it hangs")
	var free_end := leaf.transform * Vector3(0, 0, 0.75)
	door.just_through()
	expect((leaf.transform * Vector3(0, 0, 0.75)).x > free_end.x + 0.5, "it opens away from the doctor")
	expect(leaf.transform * SwingDoor.HINGE == home * SwingDoor.HINGE or
		(leaf.transform * SwingDoor.HINGE).distance_to(home * SwingDoor.HINGE) < 0.001, "on its hinge")
	# Someone else holding the door (the crowd): a still door is left alone.
	door.close()
	leaf.rotation.y = 0.4
	door.tick(STEP)
	expect_near(leaf.rotation.y, 0.4, 0.0001, "a door that isn't swinging isn't touched")


func test_out_through_the_ward_door_with_a_palm_on_the_plate() -> void:
	var ward := _ward(12)
	var plate := ward.ward_door.plate()
	ward._walk_to_door()
	var gap := [9.0]
	var opened_before := [false]
	var took := _until(ward, func() -> bool:
		var hand: Variant = ward.body.weight.hand()
		if ward._door_push != null and ward._door_push.touched and hand != null:
			gap[0] = minf(gap[0], (hand as Vector3).distance_to(plate))
		if ward.place == "casualty":
			# Through on the frame the door got open enough.
			opened_before[0] = ward.ward_door.open_share() >= Ward.DOOR_THROUGH - 0.001
		return ward.place == "casualty")
	expect_equal(ward.place, "casualty", "through the door (%.1f s)" % took)
	expect(gap[0] < 0.25, "the palm got to the plate (%.2f m)" % gap[0])
	expect(opened_before[0], "and the door was open before going through")
	expect(ward.casualty_door.swinging(), "casualty's door swings shut behind")
	expect(ward.body.weight.arms.is_empty(), "no hand left reaching for the other side")
	_until(ward, func() -> bool: return not ward.casualty_door.swinging(), 6.0)
	expect(not ward.casualty_door.swinging(), "and settles shut")
	# And back again the same way.
	ward.heading = "ward"
	ward.mode = "walk"
	ward._send("you", ward.casualty.door_spot(), Ward.WALK_SPEED)
	var touched := [false]
	_until(ward, func() -> bool:
		touched[0] = touched[0] or (ward._door_push != null and ward._door_push.touched)
		return ward.place == "ward")
	expect_equal(ward.place, "ward", "back on the ward")
	expect(touched[0], "pushing casualty's door on the way")
	expect(ward.ward_door.swinging(), "and the ward door swings shut behind")


func test_a_tap_elsewhere_at_the_door_calls_it_off() -> void:
	var ward := _ward(12)
	ward.player.position = Ward.DOOR
	ward._walk_to_door()
	_until(ward, func() -> bool: return ward._door_wait >= 0.0 or ward.place != "ward", 1.0)
	expect(ward._door_wait >= 0.0 and ward.place == "ward", "at the door, waiting for it to open")
	expect(ward._door_push != null, "with a palm on its way to the plate")
	ward.heading = ""
	_until(ward, func() -> bool: return false, 1.5)
	expect_equal(ward.place, "ward", "changed their mind: still on the ward")
	expect_near(ward._door_wait, -1.0, 0.001, "not waiting any more")


func test_a_hand_on_the_counter_until_the_doctor_moves_on() -> void:
	var ward := _ward(12)
	ward.player.position = Ward.DESK + Vector3(-0.35, 0, 0.85)
	ward._face(ward.player, Ward.DESK + Vector3(-0.35, 0, 0))
	ward.player.rotation.y = PI
	ward.settle_camera()
	ward._hand_on_counter()
	expect(ward._counter_hand != null, "a hand goes out to the counter")
	_until(ward, func() -> bool: return false, 1.0)
	var hand: Variant = ward.body.weight.hand()
	expect(hand != null and absf((hand as Vector3).y - Ward.COUNTER_TOP) < 0.06,
		"resting on the counter's top (%s)" % str(hand))
	expect(ward._counter_hand != null, "and stays there")
	ward._send("you", Vector3(-2.0, 0, 0.4), Ward.WALK_SPEED)
	_until(ward, func() -> bool: return ward.body.weight.arms.is_empty(), 2.0)
	expect(ward.body.weight.arms.is_empty(), "off again when the doctor walks on")


func test_what_there_is_to_grab() -> void:
	var ward := _ward(12)
	var bed := ward.bed("bed3")
	var beside := bed.at(Vector3(0.9, 0, 0.3))
	var grab := ward.grab_spot(beside)
	expect_equal(str(grab.get("what", "")), "bed", "beside a bed, the bed")
	if not grab.is_empty():
		var point: Vector3 = grab["at"]
		expect_near(point.y, WardBed.MATTRESS_TOP - 0.02, 0.001, "at the top of the frame")
		expect(Vector2(point.x - beside.x, point.z - beside.z).length() < Ward.GRAB_REACH, "within reach")
	var counter := ward.grab_spot(Ward.DESK + Vector3(0.2, 0, 0.75))
	expect_equal(str(counter.get("what", "")), "counter", "by the nurses' station, the counter")
	expect(ward.grab_spot(Vector3(-3.0, 0, 0.4)).is_empty(), "in the middle of the aisle, nothing")


func test_a_grab_sometimes_saves_a_fall_and_only_where_there_is_something() -> void:
	var saved := 0
	var fell := 0
	var grabbed := 0
	for run in 16:
		var ward := _ward(15, 3.0)
		if ward.monsoon == null:
			expect(false, "Day 15 rains")
			return
		var bed := ward.bed("bed2")
		ward.player.position = bed.at(Vector3(0.9, 0, 0.3))
		ward._fall_rng = SeededRandom.new(1000 + run)
		ward._slipped()
		grabbed += 0 if ward.body.weight.arms.is_empty() and ward.fall == null else 1
		if ward.fall != null:
			fell += 1
		elif ward.profile.count("grab_saves", 0) > 0:
			saved += 1
		_drop(ward)
	expect(grabbed > 0, "a hand goes out to the bed")
	expect(saved > 0, "the bed sometimes saves the fall (%d of 16)" % saved)
	expect(fell > 0, "and sometimes it doesn't (%d of 16)" % fell)
	var open_floor := 0
	for run in 8:
		var ward := _ward(15, 3.0)
		ward.player.position = Vector3(-3.0, 0, 0.4)
		ward._fall_rng = SeededRandom.new(1000 + run)
		ward._slipped()
		open_floor += ward.profile.count("grab_saves", 0)
		_drop(ward)
	expect_equal(open_floor, 0, "nothing to grab, nothing saves you")


func test_saved_lines_once_each_and_fit_what_was_grabbed() -> void:
	var book: Dictionary = StoryBook.chapter("physics")["hands"]
	for what: String in ["bed", "counter"]:
		var doctor := _doctor(15)
		var lines: Array = book["saved_" + what]
		var heard := {}
		for index in lines.size() + 1:
			var text := Ward.saved_line(doctor, what)
			doctor.day += 1
			if index >= lines.size():
				expect(text.is_empty(), "%s: then the rains' own lines" % what)
				continue
			expect(not text.is_empty() and not heard.has(text), "%s %d is new" % [what, index])
			heard[text] = true
			var lower := " " + text.to_lower() + " "
			expect(lower.contains(what) or (what == "counter" and lower.contains("nurses' station")),
				"says what was grabbed: %s" % text)
			for word: String in ["sahib", "saab", " sir", "madam", " he ", " she ", " his ", " her "]:
				expect(not lower.contains(word), "no man-or-woman word for the doctor in: %s" % text)
			expect(not text.contains("—") and not text.contains("–"), "no long dashes: %s" % text)

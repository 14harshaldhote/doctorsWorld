extends TestCase
## The doctor's own body (physics for your doctor, step 1): a capsule in the
## physics that every walk goes through, sliding along what's solid and
## never stuck; shoulders that touch when the doctor squeezes past someone;
## a drip stand walked into; and what people say about a bump (once each,
## at most one a day).

const STEP := 1.0 / 30.0
const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]


## A floor with a wall across it (x 1.0 to 1.2) and a loose thing's space,
## and a doctor with a body.
func _room() -> Dictionary:
	var room := add_node(Node3D.new()) as Node3D
	var area := WalkArea.new(Rect2(-5, -5, 10, 10), 0.28)
	area.add_blocker(Rect2(1.0, -3.0, 0.2, 6.0), 2.5)
	area.add_blocker(Rect2(-3.0, -3.0, 0.4, 0.4), 0.0)
	PhysicsWorld.floor_slab(room, 0.0, Rect2(-5, -5, 10, 10))
	var solids := Node3D.new()
	room.add_child(solids)
	PhysicsWorld.from_walk_area(solids, area)
	var rig := AvatarRig.new(AvatarConfig.new())
	room.add_child(rig)
	var body := DoctorBody.make(rig)
	room.add_child(body)
	return {"room": room, "area": area, "solids": solids, "rig": rig, "body": body}


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	return doctor


func test_every_blocker_with_a_height_is_a_solid_box() -> void:
	var made := _room()
	var solids: Node3D = made["solids"]
	expect_equal(solids.get_child_count(), 1, "the wall is solid; a loose thing's space is not")
	var wall := solids.get_child(0) as StaticBody3D
	expect(wall != null, "a static body")
	if wall == null:
		return
	expect_equal(wall.collision_layer, PhysicsWorld.ROOM)
	var box := (wall.get_child(0) as CollisionShape3D).shape as BoxShape3D
	expect(box.size.is_equal_approx(Vector3(0.2, 2.5, 6.0)), "as big as the blocker and as tall as it was said to be")
	expect_near(wall.position.y, 1.25, 0.001, "standing on the floor")
	var body: DoctorBody = made["body"]
	expect_equal(body.collision_layer, PhysicsWorld.DOCTOR)
	expect_equal(body.collision_mask, PhysicsWorld.ROOM, "the body bumps the room; people and loose things it pushes itself")
	expect((made["rig"] as AvatarRig).body == body, "the character knows its body")


func test_the_body_walks_where_it_is_told_and_slides_along_a_wall() -> void:
	var made := _room()
	var rig: AvatarRig = made["rig"]
	var body: DoctorBody = made["body"]
	var went := body.move(Vector3(0.5, 0, 0), STEP)
	expect(went.is_equal_approx(Vector3(0.5, 0, 0)), "nothing in the way: the whole step (%s)" % went)
	expect(rig.position.is_equal_approx(Vector3(0.5, 0, 0)), "and the character with it")
	# Into the wall at a slant: stopped at the wall, carried along it.
	went = body.move(Vector3(1.0, 0, 0.4), STEP)
	expect(rig.position.x < 1.0 - DoctorBody.RADIUS + 0.02, "stopped at the wall (x %.3f)" % rig.position.x)
	expect(rig.position.x > 0.6, "but got right up to it (x %.3f)" % rig.position.x)
	expect(rig.position.z > 0.25, "and slid along it (z %.3f)" % rig.position.z)
	expect_equal(body.ghosted, 0)
	expect(body.speed > 0.0, "it knows how fast it's going")


func test_the_body_follows_the_character_wherever_a_scene_puts_it() -> void:
	var made := _room()
	var rig: AvatarRig = made["rig"]
	var body: DoctorBody = made["body"]
	body.move(Vector3(0.2, 0, 0), STEP)
	rig.global_position = Vector3(-2.0, 0, 2.0)
	body.move(Vector3(0.1, 0, 0), STEP)
	expect(rig.position.is_equal_approx(Vector3(-1.9, 0, 2.0)), "walks on from where it was put (%s)" % rig.position)
	# Past the wall, as the walk down to casualty is.
	rig.global_position = Vector3(3.0, 0, 0)
	body.move(Vector3(-0.1, 0, 0), STEP)
	expect(rig.position.is_equal_approx(Vector3(2.9, 0, 0)), "a jump is never blocked (%s)" % rig.position)


func test_a_body_that_cannot_get_through_is_let_through_in_the_end() -> void:
	var made := _room()
	var rig: AvatarRig = made["rig"]
	var body: DoctorBody = made["body"]
	rig.global_position = Vector3(0.7, 0, 0)
	var frames := 0
	while rig.position.x < 1.0 and frames < 120:
		body.move(Vector3(0.06, 0, 0), STEP)
		frames += 1
	expect(rig.position.x >= 1.0, "a walk is never stuck behind something for good")
	expect_between(frames * STEP, DoctorBody.STUCK_AFTER - 0.05, DoctorBody.STUCK_AFTER + 0.4,
		"held for a moment first (%.2f s)" % (frames * STEP))
	expect_equal(body.ghosted, 1, "and it counts")


func test_walks_on_the_ward_go_through_the_body_and_never_get_stuck() -> void:
	var ward := add_node(Ward.new(_doctor(12))) as Ward
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
	expect(ward.body != null and ward.player.body == ward.body, "the doctor has a body on the ward")
	var ends: Array[Vector3] = [Vector3(-7.4, 0, -0.9), Vector3(8.4, 0, 1.6), Vector3(0.2, 0, 2.6), Vector3(4.6, 0, 0.3),
		Vector3(-3.0, 0, 3.0), Vector3(6.9, 0, -1.6)]
	# Nobody stops them for a word: only the walking counts here.
	WardFeelings.hold = true
	for end in ends:
		ward._send("you", end, Ward.WALK_SPEED)
		var frames := 0
		while ward.is_walking("you") and frames < 900:
			ward.update(STEP)
			frames += 1
		var goal := ward.walk_area.closest_walkable(Vector2(end.x, end.z))
		expect(Vector2(ward.player.position.x, ward.player.position.z).distance_to(goal) < 0.7,
			"walked to %s (ended at %s)" % [end, ward.player.position])
	WardFeelings.hold = false
	expect_equal(ward.body.ghosted, 0, "the body never had to be let through anything")


func test_shoulders_touch_when_the_doctor_squeezes_past_someone() -> void:
	var made := _room()
	var rig: AvatarRig = made["rig"]
	var body: DoctorBody = made["body"]
	var area: WalkArea = made["area"]
	var nurse := AvatarRig.new(AvatarConfig.new())
	(made["room"] as Node3D).add_child(nurse)
	nurse.global_position = Vector3(-1.0, 0, 0.5)
	nurse.look_at_point(Vector3(-1.0, 1.5, 5.0))
	rig.global_position = Vector3(-4.0, 0, 0)
	var bumped: Array[AvatarRig] = []
	for frame in int(2.0 / STEP):
		body.move(Vector3(1.8 * STEP, 0, 0), STEP)
		bumped.append_array(body.people([rig, nurse], STEP, area))
	expect_equal(bumped.size(), 1, "one bump going past")
	expect(nurse.position.z > 0.52, "they step back (z %.3f)" % nurse.position.z)
	for frame in int(2.0 / STEP):
		body.rest(STEP)
		body.people([rig, nurse], STEP, area)
	expect(nurse.look_target() is Vector3 and (nurse.look_target() as Vector3).z > 4.0,
		"then look back where they were looking")
	expect_near(nurse.twist, 0.0, 0.001, "and turn back")
	# Straight back past them: not the same person again so soon.
	rig.global_position = Vector3(2.0, 0, 0)
	bumped.clear()
	for frame in int(2.5 / STEP):
		body.move(Vector3(-1.8 * STEP, 0, 0), STEP)
		bumped.append_array(body.people([rig, nurse], STEP, area))
	expect(bumped.is_empty(), "the same person isn't bumped twice in a row")


func test_no_bump_when_slow_or_with_someone_sitting() -> void:
	var made := _room()
	var rig: AvatarRig = made["rig"]
	var body: DoctorBody = made["body"]
	var nurse := AvatarRig.new(AvatarConfig.new())
	(made["room"] as Node3D).add_child(nurse)
	nurse.global_position = Vector3(-1.0, 0, 0.45)
	rig.global_position = Vector3(-3.0, 0, 0)
	var bumped: Array[AvatarRig] = []
	for frame in int(5.0 / STEP):
		body.move(Vector3(0.5 * STEP, 0, 0), STEP)
		bumped.append_array(body.people([nurse], STEP))
	expect(bumped.is_empty(), "edging past slowly is no bump")
	nurse.sitting = true
	rig.global_position = Vector3(-3.0, 0, 0)
	for frame in int(3.0 / STEP):
		body.move(Vector3(1.8 * STEP, 0, 0), STEP)
		bumped.append_array(body.people([nurse], STEP))
	expect(bumped.is_empty(), "nobody bumps someone sitting down")


func test_a_loose_thing_on_the_floor_is_pushed_but_not_one_on_a_desk() -> void:
	var made := _room()
	var room: Node3D = made["room"]
	var rig: AvatarRig = made["rig"]
	var body: DoctorBody = made["body"]
	var stand := LooseProp.make("drip")
	stand.position = Vector3(-1.0, stand.size.y / 2.0 + 0.002, 0.45)
	room.add_child(stand)
	var chai := LooseProp.make("chai")
	chai.position = Vector3(-0.5, 1.06, -0.3)
	room.add_child(chai)
	expect(stand.on_floor_near(0.0) and not chai.on_floor_near(0.0), "one stands on the floor, one on a counter")
	expect_near(stand.reach_gap(Vector2(-1.0, 0.0)), 0.45 - stand.size.z / 2.0, 0.001, "the gap to its footprint")
	rig.global_position = Vector3(-3.0, 0, 0)
	var pushed: Array[LooseProp] = []
	for frame in int(2.0 / STEP):
		body.move(Vector3(1.8 * STEP, 0, 0), STEP)
		pushed.append_array(body.props([stand, chai], STEP))
	expect_equal(pushed.size(), 1, "the drip stand, touched once")
	expect(pushed.has(stand), "the one on the floor")
	expect(stand.rocking and not stand.freeze, "it's moving now; the physics decides whether it stands")
	expect(not stand.knocked, "and it isn't down yet")
	expect(chai.freeze, "the chai on the counter is out of a walking body's reach")
	stand.put_back()
	expect(stand.freeze and not stand.rocking, "put back, held still")


func test_the_drip_stands_are_parked_clear_of_where_people_stand() -> void:
	var ward := add_node(Ward.new(_doctor(12))) as Ward
	expect_equal(ward.floor_props.size(), 1, "one drip stand on the ward")
	if ward.floor_props.is_empty():
		return
	var stand := ward.floor_props[0]
	var at := Vector2(stand.position.x, stand.position.z)
	expect(not ward.walk_area.is_walkable(at), "everyone's path goes round it")
	for name_: String in ["desk", "desk:left", "desk:right", "desk:far", "desk:behind", "door", "family:1"]:
		var mark: Vector3 = ward.mark(name_)
		expect(at.distance_to(Vector2(mark.x, mark.z)) > 0.9, "clear of %s" % name_)
	for id: String in Ward.BEDS:
		for how: String in ["side", "other", "foot"]:
			var mark: Variant = ward.bed(id).mark(how)
			if mark is Vector3:
				expect(at.distance_to(Vector2((mark as Vector3).x, (mark as Vector3).z)) > 0.9, "clear of %s:%s" % [id, how])
	expect(stand.on_floor_near(0.0), "standing on the floor")
	# And casualty's, between the middle cubicles.
	var room := ward.casualty
	expect_equal(room.floor_props.size(), 1, "one drip stand in casualty")
	if room.floor_props.is_empty():
		return
	var there := room.floor_props[0]
	var spot := Vector2(there.global_position.x, there.global_position.z)
	expect(not room.walk_area.is_walkable(spot), "paths go round it")
	var clear_of: Array[Vector3] = [room.door_spot(), room.middle_point()]
	for cubicle in room.trolleys.size():
		clear_of.append(room.doctor_spot(cubicle))
	for seat: Vector3 in CasualtyRoom.SEATS:
		clear_of.append(room.world(seat))
	for mark in clear_of:
		expect(spot.distance_to(Vector2(mark.x, mark.z)) > 0.9, "clear of %s" % mark)
	expect(there.on_floor_near(Ward.CASUALTY_AT.y), "standing on casualty's floor")


func test_what_people_say_about_a_bump_once_each_and_one_a_day() -> void:
	var doctor := _doctor(12)
	var first := DoctorBody.bump_line(doctor, "grace")
	expect(first.begins_with("Sister Grace: \""), "Grace says it (%s)" % first)
	expect_equal(DoctorBody.bump_line(doctor, "priya"), "", "one bump line a day")
	var heard := {first: true}
	for day in range(13, 30):
		doctor.day = day
		var line := DoctorBody.bump_line(doctor, "grace")
		if line.is_empty():
			break
		expect(not heard.has(line), "never the same line twice (%s)" % line)
		heard[line] = true
	var book: Dictionary = StoryBook.chapter("physics")["bumps"]
	expect_equal(heard.size(), StoryBook.said_by(book["said"], "grace").size(), "every one of her lines, then quiet")
	expect_equal(DoctorBody.bump_pool("salim"), "patient")
	expect_equal(DoctorBody.bump_pool("khan"), "staff")
	expect_equal(DoctorBody.bump_pool("sunita"), "visitor")
	expect_equal(DoctorBody.bump_pool(""), "visitor", "someone the story has no name for")
	doctor.day = 40
	var patient := DoctorBody.bump_line(doctor, "salim")
	expect(patient.begins_with("A patient: \""), "a patient isn't named (the rider has no name yet): %s" % patient)
	doctor.day = 41
	var staff := DoctorBody.bump_line(doctor, "khan")
	expect(staff.begins_with("Dr. Fatima Khan: \""), "staff by name: %s" % staff)


func test_named_people_say_their_bump_lines_aloud() -> void:
	var doctor := _doctor(12)
	var told := DoctorBody.bump_told(doctor, "priya")
	expect(str(told[0]).begins_with("Priya: \""), "Priya says it (%s)" % told[0])
	expect_equal((told[1] as Array).size(), 2, "and it's played in her voice")
	expect_equal(str(told[1][1]), "priya")
	expect(str(told[0]).contains(str(told[1][0])), "the words heard are the words shown")
	doctor.day = 13
	told = DoctorBody.bump_told(doctor, "khan")
	expect(not str(told[0]).is_empty() and (told[1] as Array).is_empty(), "staff without lines of their own: text only")
	doctor.day = 14
	told = DoctorBody.bump_told(doctor, "salim")
	expect(not str(told[0]).is_empty() and (told[1] as Array).is_empty(), "a patient: text only")
	var book: Dictionary = StoryBook.chapter("physics")["bumps"]
	for who: String in ["grace", "priya", "tom", "iyer", "zoya", "sethi"]:
		expect(not StoryBook.said_by(book["said"], who).is_empty(), "%s has lines of their own" % who)
		expect(book["names"].has(who), "and a name on the toast")


func test_every_voiced_bump_and_fall_line_has_a_recording() -> void:
	VoiceBank.reset()
	GameSettings.current = GameSettings.new()
	var physics := StoryBook.chapter("physics")
	var lines := StoryBook.lines_in(physics["bumps"])
	lines.append_array(StoryBook.lines_in(physics["falls"]))
	var missing := []
	for line: Dictionary in lines:
		if VoiceBank.find(str(line["who"]), str(line["text"])).is_empty():
			missing.append("%s: %s" % [line["who"], line["text"]])
	expect(lines.size() >= 27, "the named people's lines are listed (%d)" % lines.size())
	expect_equal(missing.size(), 0, "every one is recorded; missing e.g. %s" % [missing.slice(0, 3)])


func test_bump_lines_suit_any_doctor_and_are_new_words() -> void:
	var book: Dictionary = StoryBook.chapter("physics")["bumps"]
	var seen := {}
	for pool: String in book:
		if pool.begins_with("_") or pool == "names":
			continue
		for line: Variant in book[pool]:
			var text := str(line["text"]) if line is Dictionary else str(line)
			expect(not seen.has(text), "said once in the whole list: %s" % text)
			seen[text] = true
			var lower := " " + text.to_lower() + " "
			for word: String in ["sahib", "saab", " sir", "madam", "bhaiya", "didi", " bhai", " he ", " she ", " his ", " her "]:
				expect(not lower.contains(word), "no man-or-woman word for the doctor in: %s" % text)
			expect(not text.contains("—"), "no long dashes: %s" % text)
	expect(seen.size() >= 25, "enough to go round (%d)" % seen.size())


func test_the_lobby_and_the_skills_lab_doctor_has_a_body_too() -> void:
	var lobby := add_node(Lobby.new(_doctor(1))) as Lobby
	expect(lobby.body != null and lobby.player.body == lobby.body, "in the lobby")
	var lab := add_node(SkillsLab.new(_doctor(1))) as SkillsLab
	expect(lab.body != null and lab.player.body == lab.body, "in the skills lab")

extends TestCase
## The day's patients at life size (1.37.0): the bedside through the
## doctor's own eyes, in the drawn cubicle and in the player's own room
## through a pretend phone. The bed finds a wall for its head, a relative
## finds the sofa, the light comes from the room, sounds come from where
## things stand, and a heart that stops is a matter for the player's floor.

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


## A sofa across the room, with its back to the far wall.
func _with_a_sofa(phone: FakeTableLink) -> void:
	phone.things = [AABB(Vector3(0.3, 0, -2.4), Vector3(1.7, 0.85, 0.25))]
	phone.ground = [[Rect2(0.3, -2.15, 1.7, 0.65), 0.45]]


func _run(ward: Ward, seconds: float, phone: FakeTableLink = null) -> void:
	for frame in int(seconds / STEP):
		if phone != null:
			phone.take(false)
		ward.update(STEP)


func _until(ward: Ward, done: Callable, seconds: float = 30.0, phone: FakeTableLink = null) -> bool:
	for frame in int(seconds / STEP):
		if bool(done.call()):
			return true
		if phone != null:
			phone.take(false)
		ward.update(STEP)
	return bool(done.call())


func _ward() -> Ward:
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.day = 12
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won", "casualty_intro"]:
		doctor.set_flag(flag)
	GameSettings.current.bedside = false
	var ward := add_node(Ward.new(doctor)) as Ward
	ward.set_process(false)
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(["Ready", "Honest", "Calm", "Patient first"]))
	ward.enter_casualty()
	_run(ward, 1.0)
	ward.shift.collapse_at = -1
	ward.shift.special_at = -1
	return ward


func _somebody(ward: Ward, condition: String, company: bool = false) -> ShiftPatient:
	var made := ward.shift.make_patient(condition)
	made.age = 52
	made.worsens = 0.0
	made.company = {"relation": "sister", "first": "Kamla", "full": "Kamla Devi", "sex": "f", "age": 48, "voice": ""} if company else {}
	ward.shift.patients.append(made)
	return made


## Steps to the bedside of somebody new, and puts the bed down if there is
## a pretend phone to put it down with.
func _at_the_bedside(ward: Ward, phone: FakeTableLink = null, company: bool = false) -> InsideCubicle:
	var patient := _somebody(ward, "renal_colic", company)
	ward.see_patient(patient)
	expect(_until(ward, func() -> bool: return ward.panel != null), "the patient's card")
	ward.panel.button("Bedside").pressed.emit()
	var inside := ward.bedside
	expect(inside != null, "at the bedside")
	if phone != null:
		phone.straight_in(inside.view)
		_run(ward, 4.0, phone)
		expect(inside.view.can_place(), "there is floor for a bed")
		inside.tap(Vector2(400, 200))
		expect(inside.view.placed and not inside.view.drawn, "the bed stands on it")
	_run(ward, 1.5, phone)
	expect_equal(inside.patient, patient)
	return inside


## Holds the pretend phone somewhere of the bed's own, looking at a place of
## it, having walked there.
func _go(ward: Ward, phone: FakeTableLink, at: Vector3, look: Vector3) -> void:
	var inside := ward.bedside
	var from := phone.at.origin
	var to := inside.view.in_room(at)
	var frames := maxi(1, int(from.distance_to(to) / 0.6 / STEP))
	for frame in frames:
		phone.hold_at(from.lerp(to, (frame + 1.0) / frames), inside.view.in_room(look), false)
		ward.update(STEP)


# --- Seeing somebody ------------------------------------------------------------------------

func test_a_patient_is_seen_from_the_doctors_own_eyes() -> void:
	var ward := _ward()
	var phone := FakeTableLink.new()
	phone.said = "unsupported"
	TableView.link_override = phone
	var inside := _at_the_bedside(ward)
	_run(ward, 2.0)
	expect(inside.view.drawn, "no camera, no problem: the cubicle is drawn")
	expect(inside.showing() and not ward.panel.visible, "the bed instead of the card")
	expect(ward.camera.global_position.distance_to(inside.global_transform * inside.view.eyes().origin) < 0.05, "through their eyes")
	expect_near(ward.camera.global_position.y - ward.casualty.floor_y(), InsideView.EYES, 0.05, "standing up")
	var minute := ward.profile.minutes
	inside.bar.button("ask").pressed.emit()
	_run(ward, 1.0)
	expect(inside.bar.choosing(), "what to ask")
	inside.bar.pick("pain").pressed.emit()
	_run(ward, 1.0)
	expect(inside.patient.asked.has("pain"), "asked")
	expect(ward.profile.minutes > minute, "asking takes its minutes, as on the card")
	_run(ward, 12.0)
	inside.bar.button("listen").pressed.emit()
	_run(ward, 14.0)
	expect(inside.patient.examined, "examined")
	inside.order("bloods")
	_run(ward, 6.0)
	expect(inside.patient.ordered.has("bloods"), "bloods sent, from the trolley")
	ward.leave_bedside()
	expect(ward.bedside == null, "stepped out")
	_run(ward, 1.0)
	expect(ward.panel != null and ward.panel.visible, "the card is back")
	expect(ward.casualty.trolleys.all(func(one: Node3D) -> bool: return one.visible), "and so is every trolley")


func test_the_bedside_in_a_real_room() -> void:
	var ward := _ward()
	var phone := _phone()
	var inside := _at_the_bedside(ward, phone)
	expect_equal(ward.camera.cull_mask, 1 << (InsideCubicle.LAYER - 1) | 1 << (FloorPlan.LAYER - 1), "only the bedside is drawn on the player's floor")
	var rig := inside.body()
	expect(rig != null, "somebody lies there")
	var drawn := 0
	for node in rig.find_children("*", "VisualInstance3D", true, false):
		drawn += 1 if (node as VisualInstance3D).layers & 1 << (InsideCubicle.LAYER - 1) else 0
	expect(drawn > 5, "and is drawn there (%d parts)" % drawn)
	# Tucked in: nothing under the waist pokes through the blanket.
	expect(inside.stage.blanket.visible, "under a blanket")
	for side: String in ["HipL", "HipR"]:
		expect(rig.joint(side) == null or not rig.joint(side).visible, side + " is under it")
	var hands := rig.find_children("Hand?", "MeshInstance3D", true, false)
	expect(hands.size() == 2 and hands.all(func(hand: Node3D) -> bool:
		return not hand.visible or inside.to_local(hand.global_position).x < inside.to_local(rig.joint("Hips").global_position).x), "hands too, unless they lie on top")
	# Leaning over the chest is listening.
	expect(not inside.patient.examined)
	var chest := inside.chest_point()
	_go(ward, phone, Vector3(-0.3, 1.5, 0.45), chest)
	expect(_until(ward, func() -> bool: return inside.listening > 0.0 or inside.patient.examined, 3.0, phone), "leaning in is listening")
	_run(ward, 14.0, phone)
	expect(inside.patient.examined, "and finding out")
	# Whoever was there goes back to being the ward's, whole.
	ward.leave_bedside()
	_run(ward, 0.5)
	for node in rig.find_children("*", "VisualInstance3D", true, false):
		expect((node as VisualInstance3D).layers & 1 << (InsideCubicle.LAYER - 1) == 0, "nothing of them left on the player's floor")
	expect(rig.joint("HipL") == null or rig.joint("HipL").visible, "legs and all")
	expect(ward.camera.cull_mask & 1, "casualty is drawn again")


func test_the_next_patient() -> void:
	var ward := _ward()
	var phone := _phone()
	var inside := _at_the_bedside(ward, phone)
	_somebody(ward, "appendicitis")
	inside.bar.other.pressed.emit()
	_run(ward, 1.0, phone)
	expect(ward.panel == null, "nobody's card is open")
	expect(inside.showing(), "and the bed is still there")
	expect(inside.bar.choosing(), "who is next?")
	expect(inside.who_is_next().size() >= 1)
	var next := int(inside.who_is_next()[0][0])
	var pick := inside.bar.pick(str(next))
	expect(pick != null, "the first of them is on the list")
	pick.pressed.emit()
	_run(ward, 1.0, phone)
	expect(inside.patient != null and inside.patient.id == next, "brought to the same bed")
	expect_equal(inside.view.placed, true, "which hasn't moved")


func test_the_next_bed_is_wheeled_in_with_somebody_in_it() -> void:
	var ward := _ward()
	var phone := _phone()
	var inside := _at_the_bedside(ward, phone)
	var next := _somebody(ward, "appendicitis")
	var bed := inside.stage.bed
	expect(not inside.roll.rolling() and is_zero_approx(bed.position.x), "the first one stands there")
	inside.bar.other.pressed.emit()
	_run(ward, 1.0, phone)
	ward.see_patient(next)
	for frame in 300:
		if inside.patient == next:
			break
		_run(ward, 1.0 / 30.0, phone)
	expect_equal(inside.roll.way, "out", "the empty one goes first")
	var rig := inside.body()
	expect(rig.lying and not rig.visible, "nobody walks through the wall, and nobody floats")
	_run(ward, 0.5, phone)
	expect(absf(bed.position.x) > 0.8, "on its way out: %.2f" % bed.position.x)
	expect(not inside.bar.button("ask").visible, "nobody can be asked yet")
	_run(ward, 0.6, phone)
	expect_equal(inside.roll.way, "in")
	expect(rig.visible, "somebody is in this one")
	var lies := inside.to_local(rig.global_position).x - bed.position.x
	expect(absf(bed.position.x) > 0.1, "not there yet")
	_run(ward, 2.0, phone)
	expect(not inside.roll.rolling() and is_zero_approx(bed.position.x), "there")
	expect_near(inside.to_local(rig.global_position).x, lies, 0.001, "they lay in it the whole way")
	expect(inside.bar.button("ask").visible, "and can be asked")


func test_a_bed_on_its_way_stands_when_the_doctor_leaves() -> void:
	var ward := _ward()
	var phone := _phone()
	var inside := _at_the_bedside(ward, phone)
	var next := _somebody(ward, "appendicitis")
	inside.bar.other.pressed.emit()
	_run(ward, 1.0, phone)
	ward.see_patient(next)
	for frame in 300:
		if inside.roll.way == "in":
			break
		_run(ward, 1.0 / 30.0, phone)
	var rig := inside.body()
	var trolley := ward.casualty.trolleys[next.cubicle]
	ward.leave_bedside()
	expect(rig.visible, "they are seen")
	expect(rig.position.distance_to(trolley.position) < 1.3, "on their own trolley: %.2f" % rig.position.distance_to(trolley.position))


func test_with_less_motion_nothing_rolls() -> void:
	var was := GameSettings.current.reduce_motion
	GameSettings.current.reduce_motion = true
	var ward := _ward()
	var phone := _phone()
	var inside := _at_the_bedside(ward, phone)
	var next := _somebody(ward, "appendicitis")
	inside.bar.other.pressed.emit()
	_run(ward, 1.0, phone)
	ward.see_patient(next)
	var there := _until(ward, func() -> bool: return inside.patient == next, 10.0, phone)
	GameSettings.current.reduce_motion = was
	expect(there and not inside.roll.rolling())
	expect(inside.body() != null and inside.body().lying, "in the bed at once")


# --- The room ---------------------------------------------------------------------------------

func test_the_head_of_the_bed_finds_a_wall() -> void:
	var phone := _phone()
	phone.walls = [[Vector2(-2.0, -3.0), Vector2(-2.0, 3.0)]]
	phone.flat = Rect2(-2, -4, 6, 8)
	var ward := _ward()
	var inside := _at_the_bedside(ward, phone)
	expect(inside.view.fit.by_wall, "against a wall")
	var head := inside.view.in_room(Vector3(InsideCubicle.HEAD_END, 0, 0))
	expect_between(head.x, -2.0, -1.7, "the head end at the wall, not in it")
	var foot := inside.view.in_room(Vector3(-InsideCubicle.HEAD_END, 0, 0))
	expect(foot.x > head.x + 1.9 / inside.view.smaller(), "and the foot out in the room")
	expect_equal(inside.places["monitor"], InsideCubicle.MONITOR_BY_WALL, "the monitor steps out of the wall")
	expect(ward.profile.has_flag("bedside_wall_0"), "somebody noticed")


func test_no_wall_no_matter() -> void:
	var phone := _phone()
	var ward := _ward()
	var inside := _at_the_bedside(ward, phone)
	expect(not inside.view.fit.by_wall)
	expect_equal(inside.places["monitor"], InsideCubicle.MONITOR)


func test_the_walls_and_seats_the_phone_knows() -> void:
	var phone := _phone()
	phone.walls = [[Vector2(-2.0, -3.0), Vector2(-2.0, 3.0)], [Vector2(1.0, -3.0), Vector2(1.5, -3.0)]]
	_with_a_sofa(phone)
	phone.start(Vector2(844, 390))
	phone.take(false)
	expect(phone.poll(), "a picture")
	var walls := RoomMap.walls(phone, 0.0)
	expect(walls.any(func(wall: Array) -> bool: return absf((wall[0] as Vector2).x + 2.0) < 0.05 and (wall[2] as Vector2).x > 0.9),
		"the long wall, facing into the room (%s)" % str(walls))
	expect(not walls.any(func(wall: Array) -> bool: return (wall[0] as Vector2).distance_to(wall[1]) < 0.8), "half a metre of it is no wall")
	var seats := RoomMap.seats(phone, 0.0, Vector2(0, 0), 4.0)
	expect_equal(seats.size(), 1, "one sofa")
	if seats.size() == 1:
		var on := seats[0][0] as Vector3
		expect_near(on.y, 0.45, 0.02, "at the height of its seat")
		expect(phone.ground[0][0].has_point(Vector2(on.x, on.z)), "on it")
		expect((seats[0][1] as Vector2).y > 0.5, "facing the bed")
	expect(RoomMap.seats(phone, 0.0, Vector2(0, 0), 1.0).is_empty(), "and none nearer than it is")
	phone.ground = [[Rect2(0.3, -2.15, 1.7, 0.65), 0.75]]
	phone.take(false)
	phone.poll()
	expect(RoomMap.seats(phone, 0.0, Vector2(0, 0), 4.0).is_empty(), "a table is not a chair")


func test_a_relative_takes_the_sofa_and_gives_it_back() -> void:
	var phone := _phone()
	_with_a_sofa(phone)
	var ward := _ward()
	var inside := _at_the_bedside(ward, phone, true)
	var relative := inside.relative
	expect(relative != null, "somebody came along")
	expect(_until(ward, func() -> bool: return relative.sitting, 12.0, phone), "and finds the sofa")
	var on := inside.view.in_room(relative.position)
	expect(phone.ground[0][0].grow(0.05).has_point(Vector2(on.x, on.z)), "sitting on it, not near it (%s)" % str(on))
	expect_near(on.y + CasualtyRoom.SEAT_HIGH * relative.scale.y / inside.view.smaller(), 0.45, 0.03, "at its height")
	expect(ward.profile.has_flag("bedside_sofa_0"), "with a remark")
	# The owner comes to sit down.
	var back := Basis(Vector3.UP, -inside.view.facing) * (Vector3(on.x, 1.5, on.z + 0.35) - inside.view.anchor) * inside.view.smaller()
	_go(ward, phone, back, Vector3(0, 0.8, 0))
	expect(_until(ward, func() -> bool: return not relative.sitting, 3.0, phone), "and gets up for its owner")
	expect(ward.profile.has_flag("bedside_yours_0"), "politely")


func test_nobody_sits_on_nothing() -> void:
	var ward := _ward()
	var phone := _phone()
	var inside := _at_the_bedside(ward, phone, true)
	_run(ward, 4.0, phone)
	expect(not inside.relative.sitting, "no sofa: they stand")


func test_the_light_comes_from_the_room() -> void:
	expect_near(RoomLight.level_for(1000.0), 1.0, 0.001, "an ordinary bright room")
	expect(RoomLight.level_for(60.0) < RoomLight.NIGHT, "a dim one is a night shift")
	expect(RoomLight.level_for(0.0) >= RoomLight.LEAST, "never so dark that nothing shows")
	expect(RoomLight.level_for(50000.0) <= RoomLight.MOST, "or so bright")
	expect(RoomLight.colour_for(2700.0).b < 0.9, "a warm lamp takes the blue out")
	expect(RoomLight.colour_for(9000.0).r < 1.0, "a cold one the red")
	expect_near(RoomLight.colour_for(RoomLight.DAYLIGHT).b, 1.0, 0.001)
	var phone := _phone()
	var ward := _ward()
	var environment := ward.room_environment()
	var before := [environment.ambient_light_energy, environment.ambient_light_color]
	var lamps := ward.find_children("*", "Light3D", true, false).filter(func(light: Light3D) -> bool: return light.is_visible_in_tree())
	var lit := lamps.map(func(light: Light3D) -> Array: return [light.light_energy, light.light_color])
	var inside := _at_the_bedside(ward, phone)
	expect(not inside.view.lamps.night())
	phone.bright = 40.0
	phone.lamp = 2700.0
	_run(ward, 6.0, phone)
	expect(inside.view.lamps.night(), "the lights went down in the room")
	expect(environment.ambient_light_color.b < environment.ambient_light_color.r + 0.2, "and are warm")
	expect(ward.profile.has_flag("bedside_dim_0"), "nights, then")
	ward.leave_bedside()
	_run(ward, 0.5)
	expect_near(environment.ambient_light_energy, before[0], 0.02, "casualty has its own light back")
	expect(environment.ambient_light_color.is_equal_approx(before[1]), "in its own colour")
	for index in lamps.size():
		var light := lamps[index] as Light3D
		expect(light.light_color.is_equal_approx(lit[index][1]), light.name + " is as it was")


func test_sounds_come_from_where_things_stand() -> void:
	var camera := add_node(Camera3D.new()) as Camera3D
	expect(Sfx.ear(camera, Vector3(2, 0, -1)) > 0.7, "on the right")
	expect(Sfx.ear(camera, Vector3(-2, 0, -1)) < -0.7, "on the left")
	expect_near(Sfx.ear(camera, Vector3(0, 0, -2)), 0.0, 0.001, "straight ahead")
	expect(absf(Sfx.ear(camera, Vector3(0.1, 0, -0.1))) < 0.3, "right at the nose is both ears")
	camera.rotation.y = PI
	expect(Sfx.ear(camera, Vector3(2, 0, 1)) < -0.7, "turned round, it is on the left")
	Speech.come_from(1.0, true)
	expect_between(Speech.side(), 0.1, Speech.MOST_TO_ONE_SIDE + 0.001, "a voice from the right, never all of it")
	Speech.come_from(0.0, true)
	expect_near(Speech.side(), 0.0, 0.001, "and back in the middle")
	var ward := _ward()
	var phone := _phone()
	var inside := _at_the_bedside(ward, phone)
	expect(inside.stage._screen.stands != null, "the monitor beeps where it stands")
	expect(is_instance_valid(inside.stage._screen.stands) and inside.is_ancestor_of(inside.stage._screen.stands))
	inside.bar.button("ask").pressed.emit()
	_run(ward, 0.5, phone)
	inside.bar.pick("pain").pressed.emit()
	_run(ward, 1.0, phone)
	ward.leave_bedside()
	expect_near(Speech.side(), 0.0, 0.001, "nobody is left on one side")


func test_the_health_camp_outside() -> void:
	var ward := _ward()
	for condition: String in ["appendicitis", "asthma", "fracture"]:
		_somebody(ward, condition)
	var phone := _phone(true)
	var inside := _at_the_bedside(ward, phone)
	expect(inside.stage.canopy.visible, "a canopy over the bed")
	expect(inside.bar.sunlit, "signs that can be read in the sun")
	ward.leave_bedside()
	RoomGuard.outside = false
	ward.panel.button("Bedside").pressed.emit()
	inside = ward.bedside
	_run(ward, 4.0, phone)
	inside.tap(Vector2(400, 200))
	_run(ward, 1.0, phone)
	expect(not inside.stage.canopy.visible, "and none indoors")


# --- A heart that stops -------------------------------------------------------------------------

func _stop_a_heart(ward: Ward, who: ShiftPatient, phone: FakeTableLink) -> void:
	who.special_arrest = -1
	var events: Array[Dictionary] = []
	ward.shift._arrest(who, false, "nobody", events)
	ward._on_shift_event(events[0])
	expect_equal(ward.mode, "code")
	expect(_until(ward, func() -> bool: return ward.view is CprView, Ward.CODE_SETTLE + 1.0, phone), "the CPR starts")


func test_cpr_is_on_the_players_own_floor() -> void:
	var ward := _ward()
	var phone := _phone()
	var other := _somebody(ward, "heart_attack")
	_until(ward, func() -> bool: return ward.casualty.seat_of(other) >= 0, 20.0)
	var inside := _at_the_bedside(ward, phone)
	var anchor := inside.view.anchor
	_stop_a_heart(ward, other, phone)
	expect(inside.kneeling, "kneeling")
	_run(ward, 2.0, phone)
	expect_equal(inside.view.anchor, anchor, "in the same place of the room")
	expect(not inside.stage.visible, "the bed is out of the way")
	var doll := ward.casualty.ragdoll_of(other)
	var chest := inside.global_transform.affine_inverse() * doll.chest_point()
	expect(chest.y < 0.35, "on the floor (%.2f)" % chest.y)
	expect(Vector2(chest.x, chest.z).length() < 0.6, "where the bed stood: that floor is clear")
	expect(absf(doll.lying_along().dot(inside.global_basis.x)) > 0.98, "lying as somebody in the bed would")
	expect((ward.cpr_spot.global_basis.z).dot(inside.global_basis.z) > 0.98, "with the player on the open side")
	expect(doll.rig.joint("Shadow") == null or not doll.rig.joint("Shadow").visible, "their shadow isn't left behind")
	var here := 1 << (InsideCubicle.LAYER - 1)
	for root: Node in [doll.rig, ward.cpr_spot]:
		var parts := root.find_children("*", "VisualInstance3D", true, false)
		expect(parts.all(func(one: VisualInstance3D) -> bool: return one.layers & here), "all of %s is drawn there" % root.name)
	expect(ward.camera.global_position.distance_to(inside.global_transform * inside.view.eyes().origin) < 0.05, "seen from where the phone is")
	# Getting down there is no reason to stop; a wall still is.
	_go(ward, phone, chest + Vector3(0, 0.9, 0.62), chest)
	_run(ward, 1.0, phone)
	expect(inside.view.guard.stopped.is_empty(), "nobody is told off for kneeling (%s)" % inside.view.guard.stopped)
	expect(not inside.waits() and ward.view.visible)
	expect(inside.bar.saying().is_empty(), "or asked to, once they are")
	inside.view.guard.stopped = "fast"
	_run(ward, 0.2, phone)
	expect(inside.waits() and not ward.view.visible, "a stop covers everything")
	expect(inside.screen.get_index() > ward.view.get_index(), "and is on top of it")
	expect(not inside.bar.ways.visible, "nobody steps out in the middle")
	inside.keeper.card.button("carry_on").pressed.emit()
	_run(ward, 0.3, phone)
	expect(ward.view.visible and not inside.waits(), "carrying on")
	var task := ward.view.task as CprTask
	var bot := AutoPlayer.new()
	bot.pace = 0.2
	for frame in int(600.0 / STEP):
		if task.finished:
			break
		bot.step(ward.view, STEP)
		phone.take(false)
		ward.update(STEP)
	expect(task.finished, "the arrest ends")
	_until(ward, func() -> bool: return ward.view != null and ward.view.result_open(), 3.0, phone)
	ward.view.done_pressed.emit()
	expect(not inside.kneeling, "standing up")
	expect(not inside.view.guard.kneeling)
	_until(ward, func() -> bool: return inside.showing(), 8.0, phone)
	expect(inside.showing() and inside.stage.visible, "and the bed is back")
	expect_equal(inside.view.anchor, anchor, "where it was")
	expect(inside.screen.get_index() < ward.hud.get_index(), "under the rest again")
	for node in ward.cpr_spot.find_children("*", "VisualInstance3D", true, false):
		expect((node as VisualInstance3D).layers & here == 0, "no hands left behind")


func test_a_relative_who_will_not_leave_stands_on_clear_floor() -> void:
	var ward := _ward()
	var phone := _phone()
	var child := _somebody(ward, "asthma", true)
	child.age = 7
	child.special = "child"
	_until(ward, func() -> bool: return ward.casualty.seat_of(child) >= 0, 20.0)
	var inside := _at_the_bedside(ward, phone)
	var spot := inside.places["relative"] as Vector3
	var events: Array[Dictionary] = []
	ward.shift._arrest(child, false, "nobody", events)
	ward._on_shift_event(events[0])
	expect(_until(ward, func() -> bool: return ward.view is CprView or ward.mode == "story", 6.0, phone))
	if ward.mode == "story":
		Autoplay.until(ward, func() -> bool: return ward.view is CprView, Autoplay.pick_tones(["Honest", "Calm", "Let her stay", "Stay"]))
	var watcher := ward._code_watcher
	expect(watcher != null, "somebody won't leave")
	if watcher != null:
		expect(inside.kneeling, "kneeling")
		expect((inside.to_local(watcher.global_position) - spot).length() < 0.05, "where a relative stands")
		var way := watcher.global_basis.z
		var chest := ward.cpr_spot.global_position - watcher.global_position
		expect(way.dot(Vector3(chest.x, 0, chest.z).normalized()) > 0.95, "facing them")


func test_cpr_on_the_bed_they_never_left() -> void:
	var ward := _ward()
	var phone := _phone()
	var inside := _at_the_bedside(ward, phone)
	var patient := inside.patient
	_stop_a_heart(ward, patient, phone)
	_run(ward, 1.5, phone)
	expect(inside.kneeling and inside.stage.visible, "the bed stays: they are on it")
	var chest := inside.global_transform.affine_inverse() * ward.casualty.ragdoll_of(patient).chest_point()
	expect_between(chest.y, 0.6, 1.4, "up on the mattress")
	expect(absf(chest.z) < 0.35 and absf(chest.x) < 0.9, "of the bed that is drawn (%s)" % str(chest))
	expect(not inside.stage.blanket.visible, "with the blanket off")


func test_whoever_wants_the_picture_gets_the_usual_shot() -> void:
	var ward := _ward()
	var phone := _phone()
	var other := _somebody(ward, "heart_attack")
	_until(ward, func() -> bool: return ward.casualty.seat_of(other) >= 0, 20.0)
	var inside := _at_the_bedside(ward, phone)
	_stop_a_heart(ward, other, phone)
	_run(ward, 1.0, phone)
	inside.view.use_drawn()
	_run(ward, 1.0)
	expect(not inside.kneeling and not inside.showing())
	expect(ward.view is CprView and ward.view.visible, "the CPR goes on")
	expect(ward.camera.cull_mask & 1, "with casualty round it")
	var goal: Vector3 = ward.cpr_spot.at(ward.cpr_spot.close_from)
	ward.settle_camera()
	expect(ward.camera.global_position.distance_to(goal) < 0.05, "through the doctor's eyes, as ever")


func test_the_arms_come_from_the_shoulders() -> void:
	var spot := add_node(CprSpot.new()) as CprSpot
	var sleeves := spot._limbs.filter(func(limb: Array) -> bool: return is_equal_approx(limb[3], 1.0)).map(
		func(limb: Array) -> Node3D: return limb[0])
	expect_equal(sleeves.size(), 2)
	for eyes: Vector3 in [Vector3(0, 0.98, 0.78), Vector3(0.2, 1.4, 0.8)]:
		spot.arms_from(Transform3D(Basis.IDENTITY, eyes).looking_at(Vector3.ZERO))
		for sleeve: Node3D in sleeves:
			var top := maxf((sleeve.transform * Vector3(0, 0.5, 0)).y, (sleeve.transform * Vector3(0, -0.5, 0)).y)
			expect_near(top, eyes.y - 0.32, 0.01, "just under the eyes")
			expect(sleeve.visible)
	spot.arms_from(Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 1.0)).looking_at(Vector3(3, 1.2, 1.5)))
	expect(not (sleeves[0] as Node3D).visible, "whoever looks round has taken their hands along")
	spot.arms_from(Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 2.0)).looking_at(Vector3.ZERO))
	expect(not (sleeves[0] as Node3D).visible, "and so has whoever has walked off")
	spot.arms_from(spot.usual_eyes())
	expect((sleeves[0] as Node3D).visible, "kneeling at the chest they are there")


# --- The words ------------------------------------------------------------------------------------

func test_each_remark_is_made_once() -> void:
	var ward := _ward()
	var phone := _phone()
	var inside := _at_the_bedside(ward, phone)
	var heard := []
	for turn in 6:
		inside.bar.say("")
		inside._remark("wall")
		if not inside.bar.saying().is_empty():
			expect(not inside.bar.saying() in heard, "said twice: " + inside.bar.saying())
			heard.append(inside.bar.saying())
	expect_equal(heard.size(), (InsideCubicle.words()["remarks"]["wall"] as Array).size(), "all of them, and then nothing")

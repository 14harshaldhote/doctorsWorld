extends TestCase
## The weight of the doctor's body (physics for your doctor, step 2): legs
## that reach (TwoBone), feet that stay put on the floor while the body
## passes over them (FootPlant), a lean that rocks on starting and stopping
## and sways when tired (Balance), a coat, stethoscope, ID card and braid
## that swing (SpringChain), arms out on a slip, and a tired stumble whose
## hand lands once, on the game's clock.

const STEP := 1.0 / 60.0


## A doctor (braid, coat, stethoscope) with a body, standing at the origin
## facing +Z.
func _doctor() -> Dictionary:
	var room := add_node(Node3D.new()) as Node3D
	var config := AvatarConfig.new()
	config.hair_style = AvatarConfig.HAIR_STYLES.find("Braid")
	config.coat = true
	config.stethoscope = true
	var rig := AvatarRig.new(config)
	room.add_child(rig)
	var body := DoctorBody.make(rig)
	room.add_child(body)
	return {"rig": rig, "body": body, "weight": body.weight}


## One frame of the character: moved by velocity (m/s), then posed.
func _frame(rig: AvatarRig, velocity: Vector3) -> void:
	if velocity.length() > 0.0:
		rig.global_position += velocity * STEP
		rig.rotation.y = atan2(velocity.x, velocity.z)
	rig.moving = 1.0 if velocity.length() > 0.0 else 0.0
	rig._process(STEP)


## Where a foot's sole really is, from the posed leg.
func _sole(rig: AvatarRig, side: String) -> Vector3:
	return rig.joint("Knee" + side).global_transform * Vector3(0, -FootPlant.SHIN, 0)


func test_a_leg_of_two_bones_reaches_where_it_is_sent() -> void:
	var worst := 0.0
	for x: float in [-0.12, 0.0, 0.1]:
		for y: float in [-0.7, -0.62, -0.5]:
			for z: float in [-0.3, -0.1, 0.0, 0.2, 0.35]:
				var target := Vector3(x, y, z)
				if target.length() > 0.7:
					continue
				var turns := TwoBone.solve(target, FootPlant.THIGH, FootPlant.SHIN, 1.0)
				worst = maxf(worst, TwoBone.end_of(turns, FootPlant.THIGH, FootPlant.SHIN).distance_to(target))
	expect(worst < 0.001, "every walking reach lands within a millimetre (worst %.4f m)" % worst)
	var knee := TwoBone.solve(Vector3(0, -0.6, 0.1), FootPlant.THIGH, FootPlant.SHIN, 1.0)
	var bent := Basis.from_euler(Vector3(knee.x, 0, knee.y)) * Vector3(0, -FootPlant.THIGH, 0)
	expect(bent.z > 0.05 and knee.z > 0.0, "a knee bends forward and the shin folds back")
	var elbow := TwoBone.solve(Vector3(0, -0.3, 0.3), 0.3, 0.31, -1.0)
	expect(elbow.z < 0.0, "an elbow folds the other way")
	var far := TwoBone.solve(Vector3(0, -2.0, 0), FootPlant.THIGH, FootPlant.SHIN, 1.0)
	expect(absf(far.z) < 0.1, "out of reach, the leg goes straight towards it")


func test_feet_stay_put_on_the_floor_while_the_body_walks_over_them() -> void:
	var made := _doctor()
	var rig: AvatarRig = made["rig"]
	var weight: DoctorWeight = made["weight"]
	_frame(rig, Vector3.ZERO)
	var drift := 0.0
	var reach_miss := 0.0
	var was := [Vector3.INF, Vector3.INF]
	var lowest := 9.0
	for frame in 150:
		_frame(rig, Vector3(0, 0, 1.8))
		for index in 2:
			var foot: FootPlant.Foot = weight.feet.feet[index]
			if not foot.swinging:
				if was[index] != Vector3.INF:
					drift = maxf(drift, foot.at.distance_to(was[index]))
				was[index] = foot.at
			else:
				was[index] = Vector3.INF
			var sole := _sole(rig, "L" if index == 0 else "R")
			reach_miss = maxf(reach_miss, Vector2(sole.x, sole.z).distance_to(Vector2(foot.at.x, foot.at.z)))
		lowest = minf(lowest, rig.joint("Hips").position.y)
	expect(drift < 0.001, "a foot on the floor never slides (moved %.4f m)" % drift)
	expect(reach_miss < 0.03, "and the leg really reaches it (off by %.3f m)" % reach_miss)
	var covered := rig.global_position.z
	var steps := weight.feet.steps
	expect_between(covered / maxf(1, steps), 0.35, 0.7, "steps of a walking length (%d steps for %.1f m)" % [steps, covered])
	expect_between(lowest, AvatarRig.HIP_HEIGHT - 0.09, AvatarRig.HIP_HEIGHT - 0.005, "the hips dip between steps")
	expect(weight.posed >= 150, "posed every frame")


func test_a_run_takes_longer_steps_than_a_walk() -> void:
	var walk := _doctor()
	var run := _doctor()
	for frame in 120:
		_frame(walk["rig"], Vector3(0, 0, 1.8))
		_frame(run["rig"], Vector3(0, 0, 3.2))
	var walked := (walk["rig"] as AvatarRig).global_position.z / (walk["weight"] as DoctorWeight).feet.steps
	var ran := (run["rig"] as AvatarRig).global_position.z / (run["weight"] as DoctorWeight).feet.steps
	expect(ran > walked * 1.2, "a run strides out (%.2f m a step, a walk %.2f)" % [ran, walked])


func test_stopping_and_turning_on_the_spot_bring_the_feet_back_under_the_hips() -> void:
	var made := _doctor()
	var rig: AvatarRig = made["rig"]
	var weight: DoctorWeight = made["weight"]
	for frame in 50:
		_frame(rig, Vector3(0, 0, 1.8))
	for frame in 60:
		_frame(rig, Vector3.ZERO)
	for foot: FootPlant.Foot in weight.feet.feet:
		expect(not foot.swinging, "both feet down")
		var home := FootPlant.home(rig, foot.side)
		expect(Vector2(foot.at.x, foot.at.z).distance_to(Vector2(home.x, home.z)) <= FootPlant.SETTLE + 0.001,
			"and under the hips")
	var before := weight.feet.steps
	for frame in 30:
		rig.rotation.y += PI / 2.0 / 30.0
		_frame(rig, Vector3.ZERO)
	for frame in 60:
		_frame(rig, Vector3.ZERO)
	expect(weight.feet.steps > before, "turning on the spot takes steps")
	for foot: FootPlant.Foot in weight.feet.feet:
		var home := FootPlant.home(rig, foot.side)
		expect(Vector2(foot.at.x, foot.at.z).distance_to(Vector2(home.x, home.z)) <= FootPlant.SETTLE + 0.001,
			"and ends square")


func test_the_body_leans_into_a_start_rocks_back_on_a_stop_and_stands_up() -> void:
	var made := _doctor()
	var rig: AvatarRig = made["rig"]
	var weight: DoctorWeight = made["weight"]
	_frame(rig, Vector3.ZERO)
	var forward := 0.0
	for frame in 40:
		_frame(rig, Vector3(0, 0, 1.8))
		forward = maxf(forward, weight.balance.lean.x)
	var back := 0.0
	for frame in 40:
		_frame(rig, Vector3.ZERO)
		back = minf(back, weight.balance.lean.x)
	for frame in 80:
		_frame(rig, Vector3.ZERO)
	expect(forward > 0.04, "tips forward into the walk (%.3f rad)" % forward)
	expect(back < -0.02, "rocks back on the stop (%.3f rad)" % back)
	expect(weight.balance.lean.length() < 0.005, "and stands up straight")
	var model := rig.joint("Model")
	expect(absf(model.rotation.x - weight.balance.lean.x) < 0.0001, "the lean is the whole body's, from the ankles")
	# A turn leans into the corner.
	var side := 0.0
	for frame in 90:
		var angle := frame * 0.03
		_frame(rig, Vector3(sin(angle), 0, cos(angle)) * 1.8)
		side = maxf(side, absf(weight.balance.lean.y))
	expect(side > 0.02, "a corner leans the body into it (%.3f rad)" % side)


func test_a_tired_doctor_sways_standing_and_a_rested_one_stands_still() -> void:
	var tired := _doctor()
	var rested := _doctor()
	(tired["weight"] as DoctorWeight).tired = 1.0
	var most := 0.0
	var calm := 0.0
	for frame in 400:
		_frame(tired["rig"], Vector3.ZERO)
		_frame(rested["rig"], Vector3.ZERO)
		most = maxf(most, (tired["weight"] as DoctorWeight).balance.lean.length())
		calm = maxf(calm, (rested["weight"] as DoctorWeight).balance.lean.length())
	expect_between(most, 0.02, Balance.SWAY * 1.6, "after a bad night the body sways (%.3f rad)" % most)
	expect(calm < 0.001, "after a good one it doesn't")
	expect((tired["weight"] as DoctorWeight).balance.reflex < 0.5, "a sway is not a fall: the arms stay down")


func test_a_slip_throws_the_arms_out_and_the_body_comes_back_upright() -> void:
	var made := _doctor()
	var rig: AvatarRig = made["rig"]
	var weight: DoctorWeight = made["weight"]
	for frame in 20:
		_frame(rig, Vector3(0, 0, 1.8))
	weight.slip(Vector3(1, 0, 0))
	var widest := 0.0
	var out := 0.0
	for frame in 20:
		_frame(rig, Vector3(0, 0, 1.2))
		widest = maxf(widest, absf(weight.balance.lean.y))
		out = maxf(out, maxf(absf(rig.joint("ShoulderR").rotation.z), absf(rig.joint("ShoulderL").rotation.z)))
	expect(weight.slipping(), "still wobbling a third of a second in")
	expect(widest > 0.12 and widest <= Balance.MOST.y, "a real lurch to the side (%.2f rad)" % widest)
	expect(out > 0.8, "arms out to catch it")
	for frame in 120:
		_frame(rig, Vector3.ZERO)
	expect(weight.balance.lean.length() < 0.01 and weight.balance.reflex < 0.05, "steady again, arms down")


func test_the_coat_stethoscope_card_and_braid_swing_and_keep_to_their_limits() -> void:
	var made := _doctor()
	var rig: AvatarRig = made["rig"]
	for name: String in ["CoatTail", "StethoSwing", "BadgeSwing", "HairSwing", "HairTip"]:
		expect(rig.joint(name) != null, "%s is a joint" % name)
	var tail := rig.joint("CoatTail")
	var stetho := rig.joint("StethoSwing")
	_frame(rig, Vector3.ZERO)
	var flowed := 0.0
	var worst := 0.0
	for frame in 90:
		_frame(rig, Vector3(0, 0, 1.8))
		flowed = maxf(flowed, tail.rotation.x)
		worst = maxf(worst, stetho.rotation.x)
	expect(flowed > 0.05, "the coat's tails flow back on a walk (%.2f rad)" % flowed)
	expect(worst <= 0.04 + 0.0001, "the stethoscope never swings into the chest")
	var swung := 0.0
	for frame in 30:
		_frame(rig, Vector3.ZERO)
		swung = minf(swung, stetho.rotation.x)
	expect(swung < -0.03, "a stop swings it out off the chest (%.2f rad)" % swung)
	for frame in 240:
		_frame(rig, Vector3.ZERO)
	expect(absf(tail.rotation.x) < 0.01 and absf(stetho.rotation.x) < 0.01, "and everything hangs still again")


func test_sitting_hands_the_body_back_untouched() -> void:
	var made := _doctor()
	var rig: AvatarRig = made["rig"]
	for frame in 20:
		_frame(rig, Vector3(0, 0, 1.8))
	rig.sitting = true
	_frame(rig, Vector3.ZERO)
	var model := rig.joint("Model")
	expect(model.rotation.is_zero_approx(), "no lean while sitting")
	expect(is_zero_approx(rig.joint("HipL").rotation.z), "legs as the chair puts them")
	expect_near(rig.joint("Hips").position.y, 0.48, 0.001, "sat down at chair height")
	rig.sitting = false
	rig.global_position += Vector3(5, 0, 0)
	_frame(rig, Vector3.ZERO)
	_frame(rig, Vector3.ZERO)
	var weight: DoctorWeight = made["weight"]
	for foot: FootPlant.Foot in weight.feet.feet:
		expect(Vector2(foot.at.x, foot.at.z).distance_to(Vector2(rig.global_position.x, rig.global_position.z)) < 0.2,
			"up again somewhere else, feet under the doctor")


func test_a_rebuilt_character_swings_its_new_parts() -> void:
	var made := _doctor()
	var rig: AvatarRig = made["rig"]
	var weight: DoctorWeight = made["weight"]
	_frame(rig, Vector3.ZERO)
	var config := rig.config.copy()
	config.hair_style = AvatarConfig.HAIR_STYLES.find("Ponytail")
	rig.set_config(config)
	for frame in 30:
		_frame(rig, Vector3(0, 0, 1.8))
	var live := weight.swing.links.filter(func(link: SpringChain.Link) -> bool: return is_instance_valid(link.node))
	expect_equal(live.size(), weight.swing.links.size(), "nothing left over from the old character")
	expect(weight.swing.links.any(func(link: SpringChain.Link) -> bool: return link.node.name == "HairSwing"),
		"the ponytail swings")
	expect(not weight.swing.links.any(func(link: SpringChain.Link) -> bool: return link.node.name == "HairTip"),
		"and the braid's end is gone")


func test_a_tired_stumble_lands_its_hand_once_on_the_games_clock() -> void:
	var made := _doctor()
	var rig: AvatarRig = made["rig"]
	var weight: DoctorWeight = made["weight"]
	_frame(rig, Vector3.ZERO)
	var touches := [0]
	var spot := rig.global_position + Vector3(0.35, 1.0, 0.45)
	var hand_gap := [9.0]
	weight.stumble_into(spot, func() -> void:
		touches[0] += 1
		hand_gap[0] = (weight.hand() as Vector3).distance_to(spot))
	expect(weight.balance.rate.length() > 1.0, "the body lurches towards it")
	var at_touch := -1
	for frame in 60:
		weight.tick(STEP)
		_frame(rig, Vector3.ZERO)
		if touches[0] == 1 and at_touch < 0:
			at_touch = frame
	expect_equal(touches[0], 1, "the hand lands once")
	expect_between(at_touch * STEP, DoctorWeight.REACH_TIME - 2 * STEP, DoctorWeight.REACH_TIME + 2 * STEP,
		"a quarter of a second after the stumble")
	expect(hand_gap[0] < 0.15, "and it lands on the spot (%.2f m off)" % hand_gap[0])
	for frame in 40:
		weight.tick(STEP)
	expect(not weight.reaching(), "then the hand comes back")
	var alone := DoctorWeight.new()
	var called := [false]
	alone.stumble_into(Vector3.ZERO, func() -> void: called[0] = true)
	expect(called[0], "with no body to stumble, the touch still happens")

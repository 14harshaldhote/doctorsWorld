extends TestCase
## Physics part 3: skin that dents and springs back, fluid that pools in the
## wound and is pulled up by the suction, stitches pulled tight by a drag,
## instruments with weight, and all of it in a real operation.


func _settle_sheet(sheet: TissueSheet, seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		sheet.tick(1.0 / 60.0)
		left -= 1.0 / 60.0


func test_the_skin_dents_under_a_press_and_springs_back() -> void:
	var sheet := TissueSheet.new()
	var spot := Vector2(10.0, 7.0)
	for frame in 20:
		sheet.press(spot, 1.0)
		sheet.tick(1.0 / 60.0)
	expect(sheet.depth_at(spot) > TissueSheet.MOST * 0.6, "pressed hard, it sinks (%.2f cm)" % sheet.depth_at(spot))
	var edge := sheet.depth_at(spot + Vector2(1.0, 0.0))
	expect(edge > 0.0 and edge < sheet.depth_at(spot), "softer round the edge of the dent (%.2f)" % edge)
	expect(is_zero_approx(sheet.depth_at(Vector2(2.0, 2.0))), "far away, nothing moves")
	_settle_sheet(sheet, 3.0)
	expect(sheet.at_rest(), "lifted, it springs back and settles")
	expect(is_zero_approx(sheet.depth_at(spot)), "flat again")


func test_the_skin_wobbles_back_past_flat_before_it_settles() -> void:
	var sheet := TissueSheet.new()
	var spot := Vector2(10.0, 7.0)
	for frame in 30:
		sheet.press(spot, 1.0)
		sheet.tick(1.0 / 60.0)
	var lowest := 0.0
	for frame in 60:
		sheet.tick(1.0 / 60.0)
		lowest = minf(lowest, sheet.depth_at(spot))
	expect(lowest < -0.005, "it bounces up a little past flat (%.3f cm)" % lowest)


func test_the_drapes_hold_the_edges() -> void:
	var sheet := TissueSheet.new()
	for frame in 30:
		sheet.press(Vector2(0.3, 0.3), 1.0)
		sheet.tick(1.0 / 60.0)
	expect(is_zero_approx(sheet.depth[0]), "the corner under the drape stays put")


func test_fluid_runs_to_the_low_side() -> void:
	var pool := FluidPool.new(Vector2(10.0, 7.0), Vector2(3.0, 1.8), 0.0, "blood")
	pool.fill(0.2)
	var low := pool.centre + Vector2(pool.low.x * pool.radii.x, pool.low.y * pool.radii.y) * 0.8
	var high := pool.centre - Vector2(pool.low.x * pool.radii.x, pool.low.y * pool.radii.y) * 1.6
	expect(pool.level_at(low) > pool.level_at(high), "it collects on the low side (%.3f against %.3f)" % [
		pool.level_at(low), pool.level_at(high)])
	expect_near(pool.volume(), pool.full, pool.full * 0.01, "settling loses nothing")
	expect(pool.level_at(Vector2(1.0, 1.0)) == 0.0, "nothing outside the wound")


func test_suction_pulls_up_what_is_near_it_faster_where_it_is_deep() -> void:
	var deep := FluidPool.new(Vector2(10.0, 7.0), Vector2(3.0, 1.8), 0.4, "pus")
	deep.fill(0.2)
	var dry := FluidPool.new(Vector2(10.0, 7.0), Vector2(3.0, 1.8), 0.4, "pus")
	dry.fill(0.2)
	var shallow := dry.centre - (deep.deepest() - deep.centre) * 1.1
	for frame in 60:
		deep.suck(deep.deepest(), 0.5)
		deep.tick(1.0 / 60.0)
		dry.suck(shallow, 0.5)
		dry.tick(1.0 / 60.0)
	expect(deep.share() < dry.share(), "held where it's deep it clears faster (%.2f left against %.2f)" % [
		deep.share(), dry.share()])
	expect(deep.share() < 0.65, "a second's pull takes about half (%.2f left)" % deep.share())
	expect(dry.share() < 1.0, "even on the shallow side, the fluid runs to the tip")


func test_a_source_refills_it_and_the_team_mops_up_at_the_end() -> void:
	var pool := FluidPool.new(Vector2(10.0, 7.0), Vector2(3.0, 1.8), 0.0, "blood")
	pool.fill(0.15)
	pool.source(Vector2(10.5, 7.2), pool.full * 0.35)
	for frame in 60:
		pool.tick(1.0 / 60.0)
	expect(pool.share() > 1.25, "a bleeding vessel keeps filling it (%.2f)" % pool.share())
	pool.stop_sources()
	for frame in 90:
		pool.mop(1.0 / 60.0)
	expect(pool.share() < 0.15, "mopped, it's nearly gone (%.2f)" % pool.share())


func test_the_same_pool_plays_the_same_every_time() -> void:
	var runs: Array[float] = []
	for run in 2:
		var pool := FluidPool.new(Vector2(12.0, 8.0), Vector2(2.6, 1.5), 0.7, "bile")
		pool.fill(0.2)
		pool.source(Vector2(12.4, 8.1), 0.5)
		for frame in 120:
			pool.suck(Vector2(11.5, 8.3), 0.4)
			pool.tick(1.0 / 60.0)
		runs.append(pool.volume())
	expect_equal(runs[0], runs[1], "no randomness in the fluid")


# --- Stitches --------------------------------------------------------------

func _closing() -> OperationTask:
	var op := OperationTask.new(7)
	op.phase = "act"
	op.action = "stitch"
	op.step = "close"
	return op


func test_a_tap_ties_an_ordinary_stitch() -> void:
	var op := _closing()
	expect(op.place_stitch(op.guide_point(0.2)), "a tap on the cut stitches it")
	expect_near(float(op.stitches[0]["tension"]), OperationTask.TAP_TENSION, 0.001, "at an ordinary tension")
	expect_equal(op.stitch_loose + op.stitch_tears, 0, "nothing wrong with it")


func test_pulling_a_stitch_tight() -> void:
	var op := _closing()
	var spot := op.guide_point(0.3)
	expect(op.pull_begin(spot), "down on the cut, the needle's through")
	op.pull_to(spot + Vector2(0.0, OperationTask.PULL_FULL * 1.0))
	expect_near(float(op.pull["tension"]), 1.0, 0.01, "dragged a full pull, it's taut")
	expect(op.pull_end(), "lifted: it's tied")
	expect_equal(op.stitches.size(), 1, "one stitch in")
	expect_near(float(op.stitches[0]["tension"]), 1.0, 0.01, "at the tension it reached")
	expect(op.stitch_note().begins_with("Snug"), "and a word about it: %s" % op.stitch_note())
	expect(op.instruction().begins_with("Snug"), "shown where the instruction is for a moment")
	op.tick(OperationTask.NOTE_TIME + 0.1)
	expect(op.instruction().begins_with("Tap across the cut"), "then back to the instruction")


func test_too_little_gapes_and_too_much_tears_through() -> void:
	var op := _closing()
	var spot := op.guide_point(0.4)
	op.pull_begin(spot)
	op.pull_to(spot + Vector2(0.0, OperationTask.PULL_FULL * 0.3))
	op.pull_end()
	expect_equal(op.stitch_loose, 1, "a short pull leaves it loose")
	var torn := [0]
	op.torn.connect(func() -> void: torn[0] += 1)
	var stability := op.stability
	op.pull_begin(op.guide_point(0.6))
	op.pull_to(op.guide_point(0.6) + Vector2(0.0, OperationTask.PULL_FULL * (OperationTask.TEAR + 0.05)))
	expect_equal(op.stitch_tears, 1, "too far and it cuts through")
	expect_equal(torn[0], 1, "the view hears it snap")
	expect(op.pull.is_empty(), "the thread's gone: nothing left to pull")
	expect(not op.pull_end(), "lifting after a tear ties nothing")
	expect_equal(op.stitches.size(), 1, "only the loose one is in")
	expect(op.stability < stability, "tearing skin costs the patient a little")
	expect(op.stitch_note().begins_with("Too hard"), "and you're told: %s" % op.stitch_note())


func test_loose_and_torn_stitches_cost_points() -> void:
	var tidy := _closing()
	var messy := _closing()
	for index in 6:
		var spot := tidy.guide_point(0.08 + 0.168 * index)
		tidy.place_stitch(spot)
		messy.place_stitch(spot, 0.3 if index < 2 else OperationTask.TAP_TENSION)
	messy.pull_begin(messy.guide_point(0.5))
	messy.pull_to(messy.guide_point(0.5) + Vector2(0.0, 6.0))
	expect(messy._stitch_score() <= tidy._stitch_score() - 14, "two loose and a tear cost points (%d against %d)" % [
		messy._stitch_score(), tidy._stitch_score()])


func test_a_pull_off_the_cut_still_misses() -> void:
	var op := _closing()
	var away := op.guide_point(0.5) + Vector2(0.0, 3.0)
	op.pull_begin(away)
	op.pull_to(away + Vector2(0.0, 3.0))
	expect(not op.pull_end(), "a stitch beside the cut isn't a stitch, pulled or not")
	expect_equal(op.stitch_misses, 1, "it counts as a miss")


# --- In a real operation ------------------------------------------------------

func _theatre(setup: Dictionary = {}, flags: Array = []) -> Theatre:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = 3
	doctor.opening_seen = true
	var theatre := add_node(Theatre.new(doctor)) as Theatre
	theatre.operation_setup = setup
	Autoplay.skip_to(theatre, "operation", flags, 90)
	return theatre


func _play_until(theatre: Theatre, condition: Callable, seconds: float = 200.0) -> bool:
	var bot := AutoPlayer.new()
	var step := 1.0 / 30.0
	for frame in int(seconds / step):
		if bool(condition.call()):
			return true
		if theatre.view == null or theatre.view.result_open():
			return false
		bot.step(theatre.view, step)
		theatre.update(step)
	return bool(condition.call())


func test_the_scalpel_dents_the_skin_as_it_cuts() -> void:
	var theatre := _theatre()
	var table := theatre.view.station() as OperatingTable
	var deepest := [0.0]
	var reached := _play_until(theatre, func() -> bool:
		var op := theatre.operation
		if op.tracing:
			deepest[0] = maxf(deepest[0], table.physics.sheet.depth_at(table.tip_spot()))
		return "incision" in op.done_steps)
	expect(reached, "the cut is made")
	expect(deepest[0] > 0.1, "the skin gave under the blade (%.2f cm)" % deepest[0])


func test_a_bleeder_fills_the_wound_and_it_is_mopped_once_clamped() -> void:
	var theatre := _theatre({"complication": "bleeding"})
	var table := theatre.view.station() as OperatingTable
	var most := [0.0]
	var reached := _play_until(theatre, func() -> bool:
		var op := theatre.operation
		if table.physics.pool != null:
			most[0] = maxf(most[0], table.physics.pool.share())
		return "bleeding" in op.happened and op.active_complication.is_empty())
	expect(reached, "the bleeding came and was dealt with")
	expect(most[0] > 1.0, "blood pooled while it pumped (%.2f of the start)" % most[0])
	theatre.update(1.0 / 30.0)
	expect(table.physics.pool == null or table.physics._sources_stopped(), "clamped, nothing more runs in")
	for frame in 90:
		theatre.update(1.0 / 30.0)
	expect(table.physics.pool == null, "and the team mopped it up")


func test_the_suction_held_by_a_finger_clears_a_burst() -> void:
	# Waiting lets the appendix burst: the pus has to be sucked out.
	var theatre := _theatre({}, ["rohit_delayed"])
	var table := theatre.view.station() as OperatingTable
	var view := theatre.view as OperationView
	var reached := _play_until(theatre, func() -> bool:
		var op := theatre.operation
		return op.step == "burst" and op.phase == "act" and table.physics.pool != null)
	expect(reached, "the appendix has burst and the suction is in hand")
	if not reached:
		return
	var op := theatre.operation
	expect_equal(op.in_hand, "suction", "the suction is in hand")
	var camera := view.view_camera()
	var at := camera.unproject_position(table.at(OperatingTable.skin_local(table.physics.pool.deepest(), 0.006)))
	view.world_press(at)
	expect(op.holding, "a finger in the pool holds the suction on")
	expect(table.physics.finger != null, "the tip is under the finger")
	expect(op.hold_rate > 1.0, "where it's deepest it pulls up faster (%.2f)" % op.hold_rate)
	var before := table.physics.pool.volume()
	for frame in 20:
		view.world_move(at)
		theatre.update(1.0 / 30.0)
	expect(table.physics.pool == null or table.physics.pool.volume() < before, "the pool goes down")
	for frame in 90:
		if "burst" in op.done_steps:
			break
		view.world_move(at)
		theatre.update(1.0 / 30.0)
	view.world_release(at)
	expect("burst" in op.done_steps, "held long enough, it's clear")


func test_heavy_instruments_trail_a_quick_finger() -> void:
	var lag := {}
	for tool: String in ["scalpel", "drill"]:
		var table := add_node(OperatingTable.new()) as OperatingTable
		table._held_name = tool
		table._move_hand("R", Vector2(5.0, 7.0), 0.01, 0.0)
		var start: Vector3 = (table._hand["R"] as Node3D).position
		for frame in 6:
			table._move_hand("R", Vector2(12.0, 7.0), 0.01, 1.0 / 60.0)
		var moved := ((table._hand["R"] as Node3D).position - start).length()
		lag[tool] = moved
		table.queue_free()
	expect(float(lag["drill"]) < float(lag["scalpel"]) * 0.7, "a drill is slower to get going than a scalpel (%.3f against %.3f m)" % [
		lag["drill"], lag["scalpel"]])


func test_the_robot_can_operate_with_its_fingers() -> void:
	# The device audit's robot pulls every other stitch and holds the suction
	# in the wound: the same moves a player makes.
	var theatre := _theatre({}, ["rohit_delayed"])
	var table := theatre.view.station() as OperatingTable
	var bot := AutoPlayer.new()
	bot.physical = true
	var fingered := [false]
	var step := 1.0 / 30.0
	for frame in int(300.0 / step):
		if theatre.view == null or theatre.view.result_open():
			break
		bot.step(theatre.view, step)
		theatre.update(step)
		if table.physics.finger != null:
			fingered[0] = true
	var op := theatre.operation
	expect(fingered[0], "the suction went where a finger held it")
	expect("burst" in op.done_steps, "and cleared the pus")
	var pulled := op.stitches.filter(func(stitch: Dictionary) -> bool:
		return not is_equal_approx(float(stitch["tension"]), OperationTask.TAP_TENSION))
	expect(pulled.size() >= 2, "stitches pulled tight by a drag (%d)" % pulled.size())
	expect_equal(op.stitch_loose + op.stitch_tears, 0, "a good hand pulls them just right")
	expect_equal(op.outcome, "won", "and Rohit is fine")

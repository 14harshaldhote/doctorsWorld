extends TestCase
## The arrest (stage 29): the chest is a spring that answers how long you
## hold, and the resuscitation runs check, thirty and two, rhythm, shock.

const FRAME := 1.0 / 60.0


func _run(task: CprTask, seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		task.tick(minf(FRAME, left))
		left -= FRAME


## One compression: hold, then let it come back up.
func _push(task: CprTask, hold: float = 0.25, gap: float = 0.3) -> void:
	task.press(true)
	_run(task, hold)
	task.press(false)
	_run(task, gap)


func _set_of_thirty(task: CprTask, hold: float = 0.25, gap: float = 0.3) -> void:
	var guard := 0
	while task.phase == "compress" and guard < 60:
		_push(task, hold, gap)
		guard += 1


func _breaths(task: CprTask) -> void:
	task.breathe()
	_run(task, 1.0)
	task.breathe()
	_run(task, 0.2)


func _chest_push(chest: SpringChest, hold: float, gap: float = 0.4) -> void:
	chest.press(true)
	chest.advance(hold)
	chest.press(false)
	chest.advance(gap)


func test_holding_longer_pushes_deeper() -> void:
	var chest := SpringChest.new()
	_chest_push(chest, 0.1)
	_chest_push(chest, 0.25)
	_chest_push(chest, 0.6)
	expect_equal(chest.compressions.size(), 3)
	expect(float(chest.compressions[0]["peak"]) < SpringChest.GOOD_FROM, "a quick tap is too shallow")
	expect(SpringChest.is_good_depth(float(chest.compressions[1]["peak"])), "a quarter-second hold is right")
	expect(float(chest.compressions[2]["peak"]) > SpringChest.CRACKS_AT, "leaning on it goes too deep")
	expect_equal(chest.cracks, 1)


func test_the_chest_springs_back_and_keeps_time() -> void:
	var chest := SpringChest.new()
	for index in 6:
		_chest_push(chest, 0.25, 0.3)
	expect(chest.depth < SpringChest.RECOILED, "the chest is back up")
	expect_between(chest.rate(), 100.0, 120.0, "a quarter second down, a third up is about 110 a minute")
	for made in chest.compressions:
		expect(not bool(made["leaned"]), "every one came all the way up")


func test_pressing_again_too_soon_is_leaning() -> void:
	var chest := SpringChest.new()
	_chest_push(chest, 0.25, 0.4)
	chest.press(true)
	chest.advance(0.25)
	chest.press(false)
	chest.advance(0.05)
	chest.press(true)
	chest.advance(0.25)
	chest.press(false)
	chest.advance(0.5)
	expect(bool(chest.compressions[chest.compressions.size() - 1]["leaned"]), "it never came back up")


func test_the_same_presses_give_the_same_chest() -> void:
	var a := SpringChest.new()
	var b := SpringChest.new()
	for index in 5:
		_chest_push(a, 0.21 + index * 0.02)
	# The same pushes in different slices of time.
	for index in 5:
		b.press(true)
		for slice in 7:
			b.advance((0.21 + index * 0.02) / 7.0)
		b.press(false)
		b.advance(0.4)
	expect_equal(a.compressions.size(), b.compressions.size())
	for index in a.compressions.size():
		expect_near(float(a.compressions[index]["peak"]), float(b.compressions[index]["peak"]), 0.2)


func test_a_good_resuscitation_scores_well() -> void:
	var task := _find_seed(true, false)
	task.check("shout")
	task.check("help")
	task.check("breathing")
	expect_equal(task.phase, "compress")
	var guard := 0
	while not task.finished and guard < 12:
		guard += 1
		_set_of_thirty(task)
		expect_equal(task.phase, "breaths")
		_breaths(task)
		if task.finished:
			break
		if task.phase == "rhythm":
			task.put_pads()
		if task.finished:
			break
		if task.phase == "decide":
			task.keep_going(false)
			break
		if task.phase == "rhythm":
			task.decide_shock(task.rhythm == CprTask.Rhythm.VF)
			if task.phase == "charging":
				# Keep pushing while it charges, then hands off.
				for index in 6:
					_push(task)
				_run(task, CprTask.CHARGE_TIME)
				expect_equal(task.phase, "clear")
				task.shock()
				expect(task.jolt, "the shock jolts the body")
			if task.shocks >= 2 or task.rhythm == CprTask.Rhythm.ASYSTOLE:
				task.give_adrenaline()
	expect(task.finished, "the arrest ends")
	expect_equal(task.wrong_calls, 0)
	expect(not task.shocked_self)
	expect(task.score() >= 85, "good CPR scores well (got %d)" % task.score())


func test_a_doomed_heart_never_comes_back() -> void:
	var task := CprTask.new(5, true, false, true)
	task.check("help")
	task.check("breathing")
	var guard := 0
	while not task.finished and guard < 12:
		guard += 1
		_set_of_thirty(task)
		_breaths(task)
		if task.phase == "rhythm":
			task.put_pads()
		if task.phase == "decide":
			if task.can_keep_going():
				task.keep_going(true)
				expect_equal(task.phase, "rhythm")
			else:
				task.keep_going(true)
				expect_equal(task.phase, "decide", "no more rounds once the last check is done")
				task.keep_going(false)
				break
		if task.phase == "rhythm":
			task.decide_shock(task.rhythm == CprTask.Rhythm.VF)
			if task.phase == "charging":
				_run(task, CprTask.CHARGE_TIME)
				task.shock()
	expect(task.finished, "it ends")
	expect(not task.survived, "nobody brings back the doomed")
	expect(task.gave_up)
	expect_equal(task.checks, CprTask.MOST_CHECKS)


func test_wrong_calls_and_hands_on() -> void:
	var vf := _find_seed(true, false)
	vf.check("help")
	vf.check("breathing")
	_set_of_thirty(vf)
	_breaths(vf)
	vf.put_pads()
	vf.decide_shock(false)
	expect_equal(vf.wrong_calls, 1, "VF needs the shock")
	_set_of_thirty(vf)
	_breaths(vf)
	if vf.phase == "rhythm" and vf.rhythm == CprTask.Rhythm.VF:
		vf.decide_shock(true)
		_run(vf, CprTask.CHARGE_TIME)
		vf.press(true)
		_run(vf, 0.2)
		vf.shock()
		expect(vf.shocked_self, "hands on the chest stop the shock")
		expect_equal(vf.phase, "clear", "still waiting for hands off")
		vf.press(false)
		_run(vf, 0.5)
		vf.shock()
		expect_equal(vf.shocks, 1)
	var flat := _find_seed(false, false)
	flat.check("help")
	flat.check("breathing")
	_set_of_thirty(flat)
	_breaths(flat)
	flat.put_pads()
	expect_equal(flat.rhythm, CprTask.Rhythm.ASYSTOLE)
	flat.decide_shock(true)
	expect_equal(flat.wrong_calls, 1, "a flat line is never shocked")
	expect_equal(flat.shocks, 0)


func test_nobody_called_means_a_late_trolley() -> void:
	var task := CprTask.new(3)
	task.check("breathing")
	_set_of_thirty(task)
	_breaths(task)
	expect(task.trolley_here, "the nurse goes for it herself")
	expect_equal(task.said, "trolley_late")
	expect_equal(task.phase, "rhythm")


func test_every_line_is_a_fixed_call_out() -> void:
	var seen := {}
	for line in CprTask.all_lines():
		expect(not seen.has(line), "said once in the list: " + line)
		seen[line] = true
		expect(not line.contains("%"), "no blanks to fill: " + line)
		for digit in "0123456789":
			expect(not line.contains(digit), "numbers in words, for the voice: " + line)


## A non-doomed arrest that starts in VF (or a flat line).
func _find_seed(vf: bool, doomed: bool) -> CprTask:
	for seed_value in range(1, 200):
		var task := CprTask.new(seed_value, doomed, false, true)
		if (task.rhythm == CprTask.Rhythm.VF) == vf:
			return task
	return CprTask.new(1, doomed)

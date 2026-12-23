extends TestCase
## The family at the door in the flesh (physics part 3): the crowd's bodies
## (CrowdPush), the crowd reading the crisis card (DoorCrowd), and the ward
## on the crowd crisis day: there, jostling, the moment after the card, and
## gone at the end with the door shut.

const STEP := 1.0 / 30.0
const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]
const SEATED := [Vector2(6.3, 3.05), Vector2(6.9, 3.05), Vector2(7.5, 3.05)]


func _push(with_seed: int) -> CrowdPush:
	var push := CrowdPush.new(DoorCrowd.GOAL, DoorCrowd.EXIT, null, with_seed)
	for at: Vector2 in SEATED:
		push.add(at, 1.0, true)
	for home: Vector2 in DoorCrowd.HOMES:
		push.add(home)
	push.add(DoorCrowd.GUARD_AT, 2.6)
	return push


func _run(push: CrowdPush, seconds: float) -> void:
	for frame in int(seconds / STEP):
		push.tick(STEP)


func _mean_x(push: CrowdPush) -> float:
	var sum := 0.0
	var count := 0
	for body: Dictionary in push.bodies:
		if not body["fixed"]:
			sum += (body["p"] as Vector2).x
			count += 1
	return sum / count


func test_a_waiting_crowd_jostles_but_nobody_stands_inside_anybody() -> void:
	var push := _push(3)
	_run(push, 6.0)
	var worst := 0.0
	for first in push.bodies.size():
		for second in range(first + 1, push.bodies.size()):
			var a: Dictionary = push.bodies[first]
			var b: Dictionary = push.bodies[second]
			var overlap := float(a["r"]) + float(b["r"]) - (a["p"] as Vector2).distance_to(b["p"])
			worst = maxf(worst, overlap)
	expect(worst < 0.1, "bodies barely overlap (worst %.2f m)" % worst)
	for body: Dictionary in push.bodies:
		expect((body["p"] as Vector2).distance_to(body["home"]) < 1.3, "everyone stays near the door")
	for index in SEATED.size():
		expect_equal(push.bodies[index]["p"], SEATED[index], "the family on the bench doesn't move")


func test_pressure_leans_them_in_and_calm_eases_them_back() -> void:
	var tense := _push(5)
	tense.pressure = 0.9
	_run(tense, 6.0)
	var calm := _push(5)
	calm.pressure = 0.1
	_run(calm, 6.0)
	expect(_mean_x(tense) < _mean_x(calm) - 0.5, "angry, they're further in (%.2f against %.2f)" % [_mean_x(tense),
		_mean_x(calm)])


func test_a_broken_line_surges_into_the_ward() -> void:
	var downs := 0
	for with_seed in range(1, 9):
		var push := _push(with_seed)
		_run(push, 2.0)
		var before := _mean_x(push)
		push.break_line()
		_run(push, 4.0)
		expect(_mean_x(push) < before - 1.5, "seed %d: in they come (%.2f to %.2f)" % [with_seed, before, _mean_x(push)])
		downs += push.falls
	expect(downs >= 3, "a surge puts people on the floor (%d in 8)" % downs)


func test_they_leave_one_after_another_and_are_gone() -> void:
	var push := _push(9)
	push.pressure = 0.9
	_run(push, 3.0)
	push.leave()
	_run(push, 2.0)
	expect(not push.all_gone(), "not all at once")
	_run(push, 25.0)
	expect(push.all_gone(), "then all gone through the door")


func test_the_same_seed_plays_out_the_same() -> void:
	var one := _push(11)
	var two := _push(11)
	one.break_line()
	two.break_line()
	_run(one, 3.0)
	_run(two, 3.0)
	for index in one.bodies.size():
		expect_equal(one.bodies[index]["p"], two.bodies[index]["p"], "body %d in the same place" % index)


func _crowd(with_seed: int) -> DoorCrowd:
	var crowd := add_node(DoorCrowd.new(null, null, with_seed)) as DoorCrowd
	crowd.build(null, SEATED)
	return crowd


func test_a_surge_knocks_the_drip_stand_and_the_dustbin_and_calm_knocks_nothing() -> void:
	for with_seed in range(1, 7):
		var surged := _crowd(with_seed)
		for frame in int(2.0 / STEP):
			surged.tick(STEP)
		surged._burst()
		for frame in int(4.0 / STEP):
			surged.tick(STEP)
		expect(surged.knocked >= 1, "seed %d: a surge knocks something over (%d)" % [with_seed, surged.knocked])
		var calm := _crowd(with_seed)
		for frame in int(8.0 / STEP):
			calm.tick(STEP)
		expect_equal(calm.knocked, 0, "seed %d: waiting, nothing falls" % with_seed)


## A crowd card with a weapon step (s4), and its right answers.
func _card() -> CrisisTask:
	for with_seed in range(1, 200):
		var task := CrisisTask.new("crowd", with_seed, "extreme", {})
		if task.steps.any(func(step: Dictionary) -> bool: return str(step.get("id", "")) == "s4"):
			return task
	return null


func _answer(task: CrisisTask, wrong_at: Array) -> void:
	var step := task.current()
	var right := str(CrisisTask.right_answer(step))
	var answer := right
	if str(step.get("id", "")) in wrong_at:
		for option: Dictionary in step.get("options", []):
			if str(option.get("id", "")) != right:
				answer = str(option.get("id", ""))
				break
	task.choose(answer)
	task.confirm()


func test_the_crowd_reads_the_card() -> void:
	var task := _card()
	expect(task != null, "a crowd card with a weapon step")
	if task == null:
		return
	var crowd := _crowd(2)
	var start := crowd.push.pressure
	_answer(task, [])
	crowd.read(task)
	expect(crowd.push.pressure < start, "the right person first: they ease back")
	_answer(task, ["s2"])
	crowd.read(task)
	expect(crowd.push.pressure > start - DoorCrowd.EASE + 0.01, "the corridor: they lean in again")
	while not task.finished:
		_answer(task, [])
	crowd.read(task)
	expect_equal(crowd.outcome, "rough", "not all right: security walks them down")
	var calm_task := _card()
	var calm := _crowd(2)
	while not calm_task.finished:
		_answer(calm_task, [])
	calm.read(calm_task)
	expect_equal(calm.outcome, "calm", "all right: they go down with the forms")
	var burst_task := _card()
	var burst := _crowd(2)
	while not burst_task.finished:
		_answer(burst_task, ["s4"])
		burst.read(burst_task)
	expect(burst.push.surge, "a wrong call at the weapon breaks the line")
	expect_equal(burst.outcome, "burst", "and that's how it went")


func test_the_lines_after_it_are_told_once_each() -> void:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = 24
	for outcome: String in ["calm", "rough", "burst"]:
		var pool: Array = DoorCrowd.lines()[outcome]
		expect(pool.size() >= 3, "%s has lines" % outcome)
		var crowd := DoorCrowd.new(doctor, null, 1)
		crowd.outcome = outcome
		var said := {}
		for index in pool.size() + 1:
			var line := crowd.after_line()
			if index < pool.size():
				expect(not line.is_empty() and not said.has(line), "%s %d is new" % [outcome, index])
				expect(not line.contains("—") and not line.contains("–"), "no dashes: " + line)
				said[line] = true
				doctor.day += 1
			else:
				expect(line.is_empty(), "then nothing")
		crowd.free()


func _doctor(day: int, xp: int = 6000) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = xp
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	return doctor


func test_the_ward_on_the_crowd_day() -> void:
	var ward := add_node(Ward.new(_doctor(24))) as Ward
	Autoplay.until(ward, func() -> bool: return ward.door_crowd != null, Autoplay.pick_tones(CAREFUL))
	var crowd := ward.door_crowd
	expect(crowd != null, "the crowd is at the door")
	if crowd == null:
		return
	expect_equal(crowd.figures.size(), DoorCrowd.EXTRAS + 1, "six of the colony and the guard")
	Autoplay.until(ward, func() -> bool: return ward.view is CrisisView, Autoplay.pick_tones(CAREFUL))
	expect(ward.view is CrisisView, "the card opens")
	Autoplay.until(ward, func() -> bool: return ward._camera_mode == "crowd", Autoplay.pick_tones(CAREFUL))
	expect_equal(ward._camera_mode, "crowd", "after the card the camera looks at the door")
	expect(not crowd.outcome.is_empty(), "and it went one way or the other (%s)" % crowd.outcome)
	Autoplay.until(ward, func() -> bool: return crowd.push.leaving, Autoplay.pick_tones(CAREFUL))
	expect(crowd.push.leaving, "after the talk they leave")
	Autoplay.until(ward, func() -> bool: return crowd.push.all_gone(), Autoplay.pick_tones(CAREFUL), null, 60.0)
	expect(crowd.push.all_gone(), "and are gone")


func test_no_crowd_on_other_days() -> void:
	var ward := add_node(Ward.new(_doctor(23))) as Ward
	Autoplay.until(ward, func() -> bool: return ward.mode == "end", Autoplay.pick_tones(CAREFUL))
	expect(ward.door_crowd == null, "nobody at the door on Day 23")

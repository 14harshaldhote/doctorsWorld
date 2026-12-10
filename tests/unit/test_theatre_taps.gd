extends TestCase
## Taps in theatre always land: numbing "either side of the cut" takes any
## spot along either side, marks can be tapped in any order, and a tap on
## nothing still gets an answer (Day 9's cut hand, Day 11's keyhole).


func _time_out(op: OperationTask) -> void:
	for line in 12:
		var on_show := op.timeout_line()
		if on_show.is_empty():
			return
		op.answer_timeout(str(on_show["right"]))
		var waited := 0.0
		while op.busy() and waited < 10.0:
			op.tick(0.1)
			waited += 0.1


## Plays up to a step's hands-on part, handing over what is asked for.
func _to_act(op: OperationTask, step_id: String) -> bool:
	_time_out(op)
	for tick in 2000:
		if op.step == step_id and op.phase == "act":
			return true
		if op.finished:
			return false
		if op.phase == "call":
			op.call_for(op.wanted)
		elif op.phase == "act":
			op._act_done()
		op.tick(0.1)
	return false


func _wound() -> OperationTask:
	return OperationTask.new(4, {"procedure": "wound", "difficulty": "easy", "tetanus_known": true})


func test_either_side_of_the_cut_numbs_in_either_order() -> void:
	var op := _wound()
	expect(_to_act(op, "numb"), "the numbing step is reached")
	expect(op.numbs_sides(), "it numbs both sides")
	var edge_b: Vector2 = op.targets["edge_b"]
	expect_equal(op.side_of_cut(edge_b), "edge_b")
	op.tap("edge_b")
	expect(op.step == "numb" and op.sequence_left == ["edge_a"], "the far side first counts")
	op.tap("edge_a")
	expect(op.step != "numb" or op.phase != "act", "both sides numb: on to the wash")
	expect_equal(op.tap_misses, 0, "and nothing was a miss")


func test_any_spot_along_a_side_is_that_side() -> void:
	var op := _wound()
	_to_act(op, "numb")
	var a: Vector2 = op.targets["edge_a"]
	var b: Vector2 = op.targets["edge_b"]
	for t: float in [0.1, 0.3, 0.5, 0.7, 0.9]:
		var on_cut := op.guide_point(t)
		var across := op.guide_direction(t).orthogonal()
		var towards_a := signf(across.dot(a - op.guide_point(0.5)))
		for cm: float in [0.5, 1.2, 2.2]:
			expect_equal(op.side_of_cut(on_cut + across * towards_a * cm), "edge_a", "%.1f cm beside the cut at %.1f" % [cm, t])
			expect_equal(op.side_of_cut(on_cut - across * towards_a * cm), "edge_b", "%.1f cm the other side at %.1f" % [cm, t])
		expect_equal(op.side_of_cut(on_cut), "cut", "on the cut itself")
	expect_equal(op.side_of_cut(op.guide_point(0.0) - op.guide_direction(0.0) * 2.0), "", "past the end is not beside it")
	expect_equal(op.side_of_cut(op.guide_point(0.5) + op.guide_direction(0.5).orthogonal() * 6.0), "", "far away is nowhere")
	expect(op.side_of_cut(a) == "edge_a" and op.side_of_cut(b) == "edge_b", "the old spots still count")


func test_a_tap_on_nothing_is_answered_and_costs_nothing() -> void:
	var op := _wound()
	_to_act(op, "numb")
	var before := op.stability
	op.coach = ""
	op.tap_nothing()
	expect(op.coach.contains("either side of the cut"), "the step says where to tap: %s" % op.coach)
	expect_equal(op.stability, before, "the patient is not hurt")
	expect_equal(op.tap_misses, 0, "and it is not counted as a miss")


func test_keyhole_marks_go_in_any_order() -> void:
	var op := OperationTask.new(9, {"procedure": "gallbladder", "difficulty": "easy", "allergy_asked": true,
		"aspirin_known": true})
	expect(_to_act(op, "ports"), "the ports step is reached")
	expect_equal(op.sequence_left, ["port1", "port2", "port3"])
	op.tap("port3")
	op.tap("port1")
	expect(op.step == "ports" and op.sequence_left == ["port2"], "two marks in, one waiting")
	op.tap("port2")
	expect(op.step != "ports" or op.phase != "act", "all three in")
	expect_equal(op.tap_misses, 0, "no tap was a miss")


func test_every_mark_left_can_be_tapped_on_the_table() -> void:
	var op := OperationTask.new(9, {"procedure": "gallbladder", "difficulty": "easy", "allergy_asked": true,
		"aspirin_known": true})
	_to_act(op, "ports")
	var table := OperatingTable.new()
	var shown := table.targets_shown(op)
	for mark: String in ["port1", "port2", "port3"]:
		expect(mark in shown, "%s can be tapped from the start" % mark)
	table.free()

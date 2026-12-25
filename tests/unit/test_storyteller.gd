extends TestCase
## The storyteller: kind when the doctor is losing, pushing when they're
## winning (Storyteller, story/storyteller.json).


## A doctor whose last days went like this: [[seen, right, deaths], ...],
## yesterday last.
func _doctor(day: int, days: Array = []) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.day = day
	for index in days.size():
		var one: Array = days[index]
		Record.note(profile, "day", {"s": one[0], "r": one[1], "x": one[2], "m": 0, "g": 0, "b": 23 * 60}, day - days.size() + index)
	return profile


func _everybody(_who: String) -> bool:
	return true


const GOOD := [[9, 9, 0], [8, 8, 0], [9, 9, 0]]
const BAD := [[8, 4, 1], [7, 3, 1], [8, 4, 2]]
const SO_SO := [[8, 6, 0], [7, 5, 0], [8, 6, 0]]


func test_it_knows_how_it_is_going() -> void:
	expect_equal(Storyteller.lean(_doctor(9)), 0, "nothing known yet")
	expect_equal(Storyteller.side(_doctor(12, GOOD)), "up", "three good days (%d)" % Storyteller.lean(_doctor(12, GOOD)))
	expect_equal(Storyteller.side(_doctor(12, BAD)), "down", "three bad ones (%d)" % Storyteller.lean(_doctor(12, BAD)))
	expect_equal(Storyteller.side(_doctor(12, SO_SO)), "", "ordinary days (%d)" % Storyteller.lean(_doctor(12, SO_SO)))
	var turned := _doctor(12, [BAD[0], GOOD[1], GOOD[2]])
	expect(Storyteller.lean(turned) > Storyteller.lean(_doctor(12, [GOOD[0], GOOD[1], BAD[2]])), "yesterday counts most")
	var saved := _doctor(12, SO_SO)
	Record.note(saved, "code", {"n": "A B", "s": 1}, 11)
	expect(Storyteller.lean(saved) > Storyteller.lean(_doctor(12, SO_SO)), "a heart that started again helps")


func test_the_levels_lean_and_still_add_up() -> void:
	var plain := {"easy": 40, "hard": 40, "extreme": 20}
	var sum := func(weights: Dictionary) -> int: return int(weights["easy"]) + int(weights["hard"]) + int(weights["extreme"])
	var kind := Storyteller.lean_levels(_doctor(12, BAD), plain)
	var push := Storyteller.lean_levels(_doctor(12, GOOD), plain)
	expect(kind["easy"] > 40 and kind["extreme"] < 20, "gentler: %s" % kind)
	expect(push["easy"] < 40 and push["extreme"] > 20, "harder: %s" % push)
	expect(sum.call(kind) == 100 and sum.call(push) == 100, "nothing is lost")
	expect_equal(Storyteller.lean_levels(_doctor(12, SO_SO), plain), plain, "an ordinary week is left alone")
	var none := Storyteller.lean_levels(_doctor(12, GOOD), {"easy": 0, "hard": 70, "extreme": 30})
	expect(int(none["easy"]) == 0 and sum.call(none) == 100, "nothing goes under nothing: %s" % none)


## Whole shifts, with nobody helped by the test: a winning doctor gets more
## ambulances out of nowhere than a losing one.
func test_the_shift_is_paced_the_other_way() -> void:
	var troubles := {"up": 0, "down": 0}
	for side: String in troubles:
		for seed_value in 12:
			var sim := ShiftSim.new(500 + seed_value, 8 * 60, 0.35)
			sim.day = 14
			sim.director = Director.new(seed_value)
			sim.director.side = side
			sim.advance_to(18 * 60)
			troubles[side] += sim.patients.filter(func(patient: ShiftPatient) -> bool: return patient.trouble).size()
	expect(troubles["up"] > troubles["down"], "more trouble when winning: %s" % troubles)


func test_kindness_and_dares_go_to_the_right_doctor() -> void:
	for id: String in Storyteller.cards():
		expect(str(Storyteller.card(id)["side"]) in ["down", "up", "turn"], "%s has a side" % id)
	var low := _doctor(20, BAD)
	var id := Storyteller.due(low, _everybody)
	expect_equal(str(Storyteller.card(id).get("side", "")), "down", "losing: somebody is kind (%s)" % id)
	Storyteller.queued(low)
	expect_equal(Storyteller.due(low, _everybody), "", "one a day")
	low.day = 22
	expect_equal(Storyteller.due(low, _everybody), "", "and not every day")
	var high := _doctor(20, GOOD)
	id = Storyteller.due(high, _everybody)
	expect_equal(str(Storyteller.card(id).get("side", "")), "up", "winning: a dare (%s)" % id)
	expect_equal(Storyteller.due(_doctor(20, SO_SO), _everybody), "", "ordinary: nothing")
	expect_equal(Storyteller.due(_doctor(5, GOOD), _everybody), "", "not in the first week")


func test_it_notices_when_it_turns() -> void:
	var profile := _doctor(20, BAD)
	Storyteller.due(profile, _everybody)
	profile.day = 24
	for index in 3:
		Record.note(profile, "day", {"s": 9, "r": 9, "x": 0}, 21 + index)
	expect_equal(Storyteller.due(profile, _everybody), "turn_up", "Grace hears the feet")
	Feelings.choose(profile, "turn_up", "walk", null)
	Storyteller.chosen(profile, "turn_up", "walk")
	expect_equal(profile.count(Storyteller.LOW), 0, "and it's over")


func _dared(id: String, fields: Dictionary, call: String = "") -> PlayerProfile:
	var profile := _doctor(12)
	Feelings.choose(profile, id, "yes", null)
	Storyteller.chosen(profile, id, "yes")
	Record.note(profile, "day", fields, 12)
	if not call.is_empty():
		Record.note(profile, "call", {"x": call}, 12)
	return profile


func test_a_dare_is_settled_the_next_day() -> void:
	var cases := [
		["dare_sethi", {"s": 5, "r": 5}, "", true], ["dare_sethi", {"s": 7, "r": 6}, "", false], ["dare_sethi", {"s": 3, "r": 3}, "", false],
		["dare_iyer", {"s": 10, "r": 9}, "", true], ["dare_iyer", {"s": 10, "r": 8}, "", false],
		["dare_grace", {"b": 22 * 60 + 20}, "", true], ["dare_grace", {"b": 23 * 60}, "", false], ["dare_grace", {"b": 40}, "", false],
		["dare_priya", {"m": 0, "g": 0}, "", true], ["dare_priya", {"m": 1, "g": 0}, "", false],
		["dare_malhotra", {"s": 8, "r": 4}, "", true], ["dare_malhotra", {"s": 5, "r": 5}, "", false],
		["dare_khan", {"s": 4}, "told", true], ["dare_khan", {"s": 4}, "deflected", false], ["dare_khan", {"s": 4}, "", false]]
	for entry: Array in cases:
		var profile := _dared(entry[0], entry[1], entry[2])
		expect(Storyteller.settle(profile, 500).is_empty(), "not on the same day")
		profile.day = 13
		var card := Storyteller.card(entry[0])
		var message := Storyteller.settle(profile, 500)
		expect_equal(str(message.get("text", "")), str(card["won" if entry[3] else "lost"]), "%s with %s" % [entry[0], entry[1]])
		expect_equal(profile.count("dares_won"), 1 if entry[3] else 0, "counted")
		expect(Storyteller.settle(profile, 510).is_empty(), "once")


func test_no_dare_no_message() -> void:
	var profile := _doctor(12)
	Feelings.choose(profile, "dare_sethi", "no", null)
	Storyteller.chosen(profile, "dare_sethi", "no")
	Record.note(profile, "day", {"s": 9, "r": 9}, 12)
	profile.day = 13
	expect(Storyteller.settle(profile, 500).is_empty(), "nothing was promised")


func test_the_book_is_whole() -> void:
	var cast := StoryBook.cast()
	var said := {}
	for id: String in Storyteller.cards():
		var entry := Storyteller.card(id)
		for key in ["who", "kicker", "title", "text", "line", "diary"]:
			expect(not str(entry.get(key, "")).is_empty(), "%s has a %s" % [id, key])
		var dares := (entry["choices"] as Array).filter(func(choice: Dictionary) -> bool: return choice.get("dare", false)).size()
		expect_equal(dares, 1 if entry["side"] == "up" else 0, "%s dares once" % id)
		if entry["side"] == "up":
			expect(entry.has("check") and entry.has("won") and entry.has("lost"), "%s can be settled" % id)
	for line: Dictionary in Storyteller.every_line():
		expect(cast.has(line["who"]), "%s is in the cast" % line["who"])
		expect(not said.has(line["text"]) and str(line["text"]).split(" ").size() <= 28, "short, and once: %s" % line["text"])
		said[line["text"]] = true

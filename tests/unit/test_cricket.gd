extends TestCase
## Car-park cricket (physics part 2): an evening game after a late shift. A
## taped tennis ball bowled at a dustbin, a flick to hit it, the ball
## flying round the car park, fielders who chase it, and the car park's own
## rules (a car is two, the MS's car four, over a wall is out).

const STEP := 1.0 / 60.0
const CREW := ["bablu", "ganesh", "irfan", "priya"]


func _match(seed_value: int = 3, bowler: String = "tom", day: int = 10) -> CricketMatch:
	return CricketMatch.new(seed_value, bowler, day, CREW)


## The first ball (or later) that can be hit, on a fresh match.
func _hittable(bowler: String = "tom", day: int = 10) -> CricketMatch:
	for seed_value in range(1, 200):
		var innings := _match(seed_value, bowler, day)
		if innings.hittable() and innings.delivery["kind"] != "wide":
			return innings
	return null


## Plays this ball: a swing at timing (seconds from perfect) if given.
func _ball(innings: CricketMatch, angle: float = 0.0, power: float = 0.5, timing: float = 0.0, swing: bool = true) -> Dictionary:
	var swung := false
	var before := innings.history.size()
	for frame in int(30.0 / STEP):
		if innings.history.size() > before:
			break
		if swing and not swung and innings.state in ["runup", "coming"] \
				and innings.since_release() >= innings.ideal - CricketMatch.SWING + timing:
			innings.swing(angle, power)
			swung = true
		innings.tick(STEP)
	return innings.history[innings.history.size() - 1] if innings.history.size() > before else {}


## A ball already hit: from where, how fast, until it's settled.
func _struck(at: Vector3, velocity: Vector3, field: bool = false) -> Dictionary:
	var innings := _match()
	innings.trial = false
	innings.state = "hit"
	innings.ball = at
	innings.ball_v = velocity
	innings.bounces = 0
	innings.contact = {"timing": 0.0, "quality": 1.0}
	if not field:
		for fielder: Dictionary in innings.fielders:
			fielder["at"] = Vector3(0, 0, 3.5)
			fielder["home"] = Vector3(0, 0, 3.5)
			fielder["speed"] = 0.0
	for frame in int(12.0 / STEP):
		if innings.state != "hit":
			break
		innings.tick(STEP)
	return innings.history[innings.history.size() - 1] if not innings.history.is_empty() else {}


func _play(innings: CricketMatch, skill: float) -> void:
	var plans := {}
	for frame in int(240.0 / STEP):
		if innings.is_over():
			return
		if innings.can_swing() and innings.ideal >= 0.0:
			var index := innings.history.size()
			if not plans.has(index):
				plans[index] = Autoplay.cricket_shot(innings, skill, index)
			var shot: Dictionary = plans[index]
			if not shot.is_empty() and innings.since_release() >= float(shot["at"]):
				innings.swing(float(shot["angle"]), float(shot["power"]))
		innings.tick(STEP)


# --- The ball and the bat -------------------------------------------------------------

func test_the_same_touches_play_the_same_match() -> void:
	var one := _match(17, "varun", 12)
	var two := _match(17, "varun", 12)
	_play(one, 0.7)
	_play(two, 0.7)
	expect(one.is_over(), "it ends")
	expect_equal(one.history, two.history, "ball for ball the same")
	expect_equal(one.result, two.result)


func test_every_bowler_bowls_something_that_reaches_the_dustbin() -> void:
	for bowler: String in CricketMatch.BOWLERS:
		var wides := 0
		var hittable := 0
		for seed_value in range(1, 61):
			var innings := _match(seed_value, bowler, 10)
			var kind := str(innings.delivery["kind"])
			expect(innings.ideal > 0.3 and innings.ideal < 1.2, "%s %d: arrives in time to react (%.2f s)" % [bowler, seed_value, innings.ideal])
			if kind == "wide":
				wides += 1
			elif innings.hittable():
				hittable += 1
			var end := innings.path[innings.path.size() - 1]
			expect(end.z > 0.0, "%s %d: the ball gets past the dustbin's line" % [bowler, seed_value])
		expect(wides >= 1 and wides <= 12, "%s: some wides, not many (%d)" % [bowler, wides])
		expect(hittable >= 45, "%s: most balls can be hit (%d of 60)" % [bowler, hittable])
	var spin := _match(5, "bablu").delivery
	expect(absf(float(spin["turn"])) > 0.5, "Bablu turns it")
	var swing := _match(5, "varun").delivery
	expect(absf(float(swing["swing"])) > 0.5, "Varun swings it")


func test_timing_decides_the_shot() -> void:
	var perfect := _hittable()
	_ball(perfect, 0.0, 0.5, 0.0)
	expect(float(perfect.contact.get("quality", 0.0)) > 0.9, "a perfect swing meets it sweetly (%s)" % str(perfect.contact))
	var early := _hittable()
	_ball(early, 0.0, 0.5, -0.3)
	expect(not early.contact.has("timing"), "far too early misses")
	var in_runup := _hittable()
	in_runup.tick(0.5)
	in_runup.swing(0.0, 0.5)
	_ball(in_runup, 0.0, 0.5, 0.0, false)
	expect(not in_runup.contact.has("timing"), "swinging during the run-up misses")
	var a_bit := _hittable()
	_ball(a_bit, 0.0, 0.5, -0.1)
	expect(a_bit.contact.has("timing"), "a little early still connects")
	expect(float(a_bit.contact["quality"]) < 0.6, "but not sweetly")
	expect(float(a_bit.contact["timing"]) < 0.0, "early")


## Which way the ball leaves the bat for a straight swing at a timing.
func _off_the_bat(timing: float) -> float:
	var innings := _hittable()
	for frame in int(10.0 / STEP):
		if innings.state == "hit" or innings.state == "dead":
			break
		if innings.can_swing() and innings.since_release() >= innings.ideal - CricketMatch.SWING + timing:
			innings.swing(0.0, 0.6)
		innings.tick(1.0 / 240.0)
	return atan2(innings.ball_v.x, -innings.ball_v.z) if innings.contact.has("timing") else NAN


func test_early_pulls_it_to_the_leg_side_and_late_pushes_it_to_the_off() -> void:
	var early := _off_the_bat(-0.08)
	var late := _off_the_bat(0.02)
	var sweet := _off_the_bat(0.0)
	expect(not is_nan(early) and not is_nan(late), "both connect")
	expect(early < sweet - 0.1, "early goes to the leg side (%.2f against %.2f)" % [early, sweet])
	expect(late > sweet, "late to the off side (%.2f against %.2f)" % [late, sweet])


func test_leaving_a_straight_one_hits_the_dustbin() -> void:
	var found := false
	for seed_value in range(1, 200):
		var innings := _match(seed_value, "tom", 10)
		var straight := false
		for point in innings.path:
			if Vector2(point.x, point.z).length() < CricketMatch.BIN_R + CricketMatch.BALL_R \
					and point.y < CricketMatch.BIN_TOP:
				straight = true
				break
		if not straight:
			continue
		innings.trial = false
		var what := _ball(innings, 0.0, 0.5, 0.0, false)
		expect_equal(str(what.get("kind", "")), "bowled", "seed %d: bowled" % seed_value)
		expect(innings.out, "out")
		found = true
		break
	expect(found, "some ball is on the stumps")


func test_a_wide_is_a_run_and_bowled_again() -> void:
	for seed_value in range(1, 300):
		var innings := _match(seed_value, "tom", 10)
		if innings.delivery["kind"] != "wide":
			continue
		innings.trial = false
		var what := _ball(innings, 0.0, 0.5, 0.0, false)
		expect_equal(str(what["kind"]), "wide")
		expect_equal(innings.runs, 1, "a run")
		expect_equal(innings.balls, 0, "and the ball doesn't count")
		return
	expect(false, "no wide in 300 balls")


func test_the_first_ball_is_a_trial() -> void:
	var innings := _hittable()
	expect(innings.trial, "it starts on a trial ball")
	expect(innings.score_line().contains("trial"), innings.score_line())
	_ball(innings, 0.0, 0.5)
	for frame in int(3.0 / STEP):
		innings.tick(STEP)
	expect_equal(innings.runs, 0, "the trial ball scores nothing")
	expect_equal(innings.balls, 0, "and isn't counted")
	expect(not innings.out, "nor can it get you out")
	expect(not innings.trial, "then it's real")


# --- The car park's rules ---------------------------------------------------------------

func test_on_a_wall_is_six_after_a_bounce_four_and_over_it_out() -> void:
	expect_equal(str(_struck(Vector3(0, 1.0, -30.0), Vector3(0, 0.5, -14.0))["kind"]), "six", "onto the far wall on the full")
	expect_equal(str(_struck(Vector3(0, 0.8, -20.0), Vector3(0, -5.0, -16.0))["kind"]), "four", "after a bounce")
	expect_equal(str(_struck(Vector3(0, 3.0, -30.0), Vector3(0, 6.0, -14.0))["kind"]), "over_wall", "over it")
	expect_equal(str(_struck(Vector3(-8.0, 3.0, -4.0), Vector3(-14.0, 4.0, 0.0))["kind"]), "over_wall", "over the compound wall")
	var window := _struck(Vector3(8.0, 4.0, -6.0), Vector3(14.0, 2.0, 0.0))
	expect_equal(str(window["kind"]), "window", "Ward 4's window")
	expect(bool(window["out"]), "is out")
	expect_equal(str(_struck(Vector3(8.0, 1.0, -6.0), Vector3(14.0, 0.5, 0.0))["kind"]), "six", "the hospital wall low down")


func test_cars_and_the_ambulance() -> void:
	var car := _struck(Vector3(-8.0, 0.4, -10.0), Vector3(-12.0, 0.0, 0.0))
	expect_equal(str(car["kind"]), "car", "the Maruti")
	expect_equal(int(car["runs"]), 2, "is two")
	var ms := _struck(Vector3(-8.0, 0.4, -19.0), Vector3(-12.0, 0.0, 0.0))
	expect_equal(str(ms["kind"]), "ms_car", "the MS's car")
	expect_equal(int(ms["runs"]), 4, "is four")
	var ambulance := _struck(Vector3(7.0, 0.4, -28.0), Vector3(12.0, 0.0, 0.0))
	expect_equal(str(ambulance["kind"]), "ambulance", "the ambulance")
	expect_equal(int(ambulance["runs"]), 0, "is a dead ball")
	expect(not bool(ambulance["out"]), "and not out")


func test_nothing_behind_counts() -> void:
	var behind := _struck(Vector3(0.3, 0.5, -0.6), Vector3(1.0, 2.0, 9.0))
	expect_equal(str(behind["kind"]), "behind")
	expect_equal(int(behind["runs"]), 0)


func test_runs_for_how_far_it_rolled() -> void:
	expect_equal(int(_struck(Vector3(0, 0.04, -2.0), Vector3(0, 0, -5.0))["runs"]), 0, "a dribble")
	var far := _struck(Vector3(0, 0.04, -2.0), Vector3(-1.0, 0, -12.0))
	expect(int(far["runs"]) >= 1 and int(far["runs"]) <= 3, "further, more (%s)" % str(far))


func test_fielders_catch_what_comes_to_them_and_stop_what_rolls_to_them() -> void:
	var caught := 0
	var stopped := 0
	for index in 12:
		var innings := _match(40 + index)
		innings.trial = false
		var fielder: Dictionary = innings.fielders[1]
		var at: Vector3 = fielder["at"]
		innings.state = "hit"
		innings.contact = {"timing": 0.0, "quality": 1.0}
		innings.ball = Vector3(at.x, 1.4, at.z + 3.0)
		innings.ball_v = Vector3(0, 0.6, -4.5)
		innings.bounces = 0
		for frame in int(6.0 / STEP):
			if innings.state != "hit":
				break
			innings.tick(STEP)
		var what: Dictionary = innings.history[innings.history.size() - 1]
		if str(what["kind"]) == "caught":
			caught += 1
		var rolled := _match(80 + index)
		rolled.trial = false
		rolled.state = "hit"
		rolled.contact = {"timing": 0.0, "quality": 1.0}
		rolled.ball = Vector3(at.x, CricketMatch.BALL_R, at.z + 4.0)
		rolled.ball_v = Vector3(0, 0, -6.0)
		for frame in int(6.0 / STEP):
			if rolled.state != "hit":
				break
			rolled.tick(STEP)
		var on_ground: Dictionary = rolled.history[rolled.history.size() - 1]
		if on_ground.has("by"):
			stopped += 1
	expect(caught >= 8, "most simple catches are held (%d of 12)" % caught)
	expect(caught < 12, "but now and then one goes down")
	expect(stopped >= 9, "most balls rolled to a fielder are stopped (%d of 12)" % stopped)


func test_one_tip_one_hand() -> void:
	var taken := 0
	for index in 30:
		var innings := _match(200 + index)
		innings.trial = false
		var at: Vector3 = innings.fielders[2]["at"]
		innings.state = "hit"
		innings.contact = {"timing": 0.0, "quality": 1.0}
		innings.ball = Vector3(at.x, 0.9, at.z + 0.5)
		innings.ball_v = Vector3(0, 1.0, -0.6)
		innings.bounces = 1
		for frame in int(4.0 / STEP):
			if innings.state != "hit":
				break
			innings.tick(STEP)
		if str(innings.history[innings.history.size() - 1]["kind"]) == "one_tip":
			taken += 1
	expect(taken >= 6 and taken <= 24, "caught off one bounce some of the time (%d of 30)" % taken)


func test_hit_too_hard_it_goes_over_and_just_right_it_is_six() -> void:
	var hard := {}
	for angle: float in [-0.1, 0.0, 0.1]:
		hard[str(_ball(_hittable(), angle, 1.0, 0.0).get("kind", ""))] = true
	expect(hard.has("over_wall"), "everything you've got goes over the wall (%s)" % str(hard.keys()))
	var lofted := {}
	for power: float in [0.82, 0.86, 0.9, 0.94]:
		for angle: float in [-0.9, -0.6, 0.0, 0.6]:
			lofted[str(_ball(_hittable(), angle, power, 0.0).get("kind", ""))] = true
	expect(lofted.has("six"), "something in between is six (%s)" % str(lofted.keys()))


# --- The match -----------------------------------------------------------------------

func test_a_good_batter_wins_more_than_a_poor_one() -> void:
	var good := 0
	var poor := 0
	for seed_value in range(1, 31):
		var a := _match(seed_value, CricketNights.BOWLERS[seed_value % 3], 12)
		_play(a, 0.9)
		good += 1 if a.result == "won" else 0
		var b := _match(seed_value, CricketNights.BOWLERS[seed_value % 3], 12)
		_play(b, 0.3)
		poor += 1 if b.result == "won" else 0
		expect(a.is_over() and b.is_over(), "seed %d: both end" % seed_value)
		expect(a.balls <= CricketMatch.BALLS, "never more than six balls")
	expect(good >= 21, "a good batter wins most (%d of 30)" % good)
	expect(poor <= 15, "a poor one doesn't (%d of 30)" % poor)
	expect(poor >= 1, "but even a poor one gets lucky")


func test_the_chase_gets_harder() -> void:
	expect(_match(1, "tom", 6).target < _match(1, "tom", 40).target, "a bigger total later in the career")
	expect_between(_match(1, "tom", 6).target, 6, 10)


func test_it_ends_when_won_out_or_six_balls() -> void:
	var won := _match()
	won.trial = false
	won.runs = won.target - 4
	won.balls = 2
	won._end_ball({"kind": "four", "runs": 4, "out": false})
	for frame in int(3.0 / STEP):
		won.tick(STEP)
	expect_equal(won.result, "won")
	var out := _match()
	out.trial = false
	out._end_ball({"kind": "caught", "runs": 0, "out": true})
	for frame in int(3.0 / STEP):
		out.tick(STEP)
	expect_equal(out.result, "lost")
	var dots := _match()
	dots.trial = false
	dots.balls = 5
	dots._end_ball({"kind": "dot", "runs": 0, "out": false})
	for frame in int(3.0 / STEP):
		dots.tick(STEP)
	expect_equal(dots.result, "lost", "six balls and short")


# --- Which evenings, and what's said ------------------------------------------------------

func _profile(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	return doctor


func test_cricket_evenings() -> void:
	var doctor := _profile(20)
	expect(not CricketNights.on(doctor, 5), "not before Day 6")
	var first := -1
	for day in range(6, 40):
		if Life.has_evening(day) and Life.party_on(doctor, day).is_empty():
			first = day
			break
	expect(CricketNights.on(doctor, first), "the first evening it can be, it is")
	doctor.set_count(CricketNights.PLAYED, 1)
	var nights := 0
	var evenings := 0
	for day in range(6, 120):
		if not Life.has_evening(day):
			continue
		if not Life.party_on(doctor, day).is_empty():
			expect(not CricketNights.on(doctor, day), "day %d: not on a party night" % day)
			continue
		evenings += 1
		nights += 1 if CricketNights.on(doctor, day) else 0
	expect_between(float(nights) / float(evenings), 0.2, 0.5, "about one evening in three (%d of %d)" % [nights, evenings])
	expect_equal(CricketNights.bowler(doctor, 30), CricketNights.bowler(doctor, 30), "the same bowler for the same night")
	for bowler: String in CricketNights.BOWLERS:
		var fielding := CricketNights.fielders(bowler)
		expect_equal(fielding.size(), 4, "four fielders")
		expect(not bowler in fielding, "%s doesn't field off their own bowling" % bowler)


func test_the_story_lines_are_told_once_and_the_calls_may_come_back() -> void:
	var doctor := _profile(10)
	var seen := {}
	for day in range(10, 40):
		doctor.day = day
		var line := CricketNights.intro(doctor, "tom", 9)
		expect(not line.contains("{"), "filled in: %s" % line)
		if seen.has(line):
			expect_equal(line, CricketNights.fill(str(CricketNights.lines()["intro_again"]), "tom", "", 9),
				"only the plain line comes back")
		seen[line] = true
	expect(seen.size() >= 4, "Tom's three intros, then the plain one")
	var endings := {}
	for day in range(40, 60):
		doctor.day = day
		endings[CricketNights.ending(doctor, true, "bablu")] = true
	expect_equal(endings.size(), (CricketNights.lines()["won"] as Array).size() + 1, "each win told once, then the short line")
	expect_equal(CricketNights.call_out("four", 1, "tom"), CricketNights.call_out("four", 4, "tom"), "calls go round")
	expect(CricketNights.call_out("caught", 0, "tom", "priya").contains("Priya"), "the catcher is named")
	expect(CricketNights.call_out("dropped", 0, "tom", "ganesh").contains("Ganesh"), "so is the one who dropped it")


func test_every_way_a_ball_ends_has_a_call() -> void:
	var calls: Dictionary = CricketNights.lines()["calls"]
	for kind: String in ["trial", "four", "six", "over_wall", "window", "car", "ms_car", "ambulance", "caught", "one_tip",
			"bowled", "dragged_on", "dropped", "misfield", "edge", "dot", "runs1", "runs2", "runs3", "wide", "left", "beaten",
			"behind"]:
		expect(calls.has(kind) and not (calls[kind] as Array).is_empty(), "a call for %s" % kind)
	for kind: String in calls:
		for line: String in calls[kind]:
			expect(not line.contains("—") and not line.contains("–"), "no dashes: %s" % line)
	for words: Array in [CricketNights.lines()["won"], CricketNights.lines()["lost"], CricketNights.lines()["ms_car_morning"]]:
		for line: String in words:
			expect(not line.contains("—"), "no dashes: %s" % line)


func test_the_ms_notices_his_car_the_next_morning_once() -> void:
	var doctor := _profile(12)
	var innings := _match()
	innings.cars_hit.append("ms_car")
	innings.result = "won"
	CricketNights.played(doctor, 12, innings)
	expect_equal(doctor.count(CricketNights.PLAYED), 1)
	expect_equal(doctor.count(CricketNights.WON), 1)
	doctor.day = 13
	var said := Life.morning(doctor)
	expect(said.any(func(line: String) -> bool: return line.contains("MS") or line.contains("Medical Superintendent")),
		"the morning after, it's noticed (%s)" % str(said))
	doctor.day = 14
	expect(CricketNights.morning(doctor).is_empty(), "and not the morning after that")


# --- The evening -------------------------------------------------------------------------

func _cricket_evening() -> Evening:
	var doctor := _profile(20)
	for day in range(6, 60):
		if CricketNights.on(doctor, day):
			doctor.day = day + 1
			return add_node(Evening.new(doctor, day, 18 * 60 + 40)) as Evening
	return null


func test_cricket_on_the_canteens_list_and_a_whole_match() -> void:
	var evening := _cricket_evening()
	expect(evening != null, "a cricket night")
	Autoplay.until(evening, func() -> bool: return evening.phase == "menu", 0, 0.8, 300.0)
	expect("cricket" in Array(evening.panel.row_ids()), "on the list: %s" % str(evening.panel.row_ids()))
	var minutes := evening.minutes
	evening.choose("cricket")
	expect_equal(evening.where, "car_park", "out to the car park")
	expect_equal(evening.phase, "card", "the rules first")
	var park := evening.current_set.car_park
	expect(park != null, "with a pitch")
	expect(Autoplay.until(evening, func() -> bool: return evening.game is CricketGame, 0, 0.8, 30.0), "then the match")
	var cricket := evening.game as CricketGame
	var bowler := cricket.innings.bowler
	for id: String in [bowler] + CricketNights.fielders(bowler):
		expect(park.rigs.has(id), "%s is playing" % id)
	expect(park.rigs.has("you") and (park.rigs["you"] as AvatarRig).held() == "bat", "you have the bat")
	expect(not evening.ui.visible, "nothing else on screen")
	expect(Autoplay.until(evening, func() -> bool: return evening.game == null, 0, 0.8, 400.0), "it's played out")
	expect(Autoplay.until(evening, func() -> bool: return evening.phase == "menu", 0, 0.8, 60.0), "back to the menu")
	expect_equal(evening.where, "canteen", "back in the canteen")
	expect(evening.panel.visible and not evening.ui.visible, "with the menu to tap, not an empty talk box over it")
	expect_equal(evening.minutes, minutes + 45, "forty-five minutes")
	expect(not evening.available("cricket"), "once a night")
	expect_equal(evening.profile.count(CricketNights.PLAYED), 1, "counted")
	var you: AvatarRig = evening.current_set.actors.get("you")
	expect(you != null and you.held().is_empty(), "the bat's put down")


func test_the_screen_turns_a_flick_into_a_shot() -> void:
	var innings := _hittable()
	var game := add_node(CricketGame.new(innings, null, _profile(10))) as CricketGame
	var size := game.get_viewport_rect().size
	expect(game.card.anchor_right == 0.0 and game.card.anchor_bottom == 0.0, "the card is at the top left")
	expect(game.card.offset_right - game.card.offset_left <= size.x * 0.36 + 1.0, "and narrow")
	expect(game.ticker.anchor_top == 1.0 and game.ticker.anchor_right == 0.0, "the calls at the bottom left")
	expect(not game.ticker.get_node("Call").text.is_empty(), "starting with tonight's line")
	while innings.state == "runup":
		innings.tick(STEP)
	var start := Vector2(size.x * 0.6, size.y * 0.7)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = start
	game._on_pad(press)
	expect(innings.swung_at > -50.0, "a touch swings")
	expect(innings.swing_power < CricketMatch.PAT, "a pat, until the finger moves")
	var motion := InputEventMouseMotion.new()
	motion.position = start + Vector2(size.y * 0.05, -size.y * 0.12)
	game._on_pad(motion)
	expect(innings.swing_angle > 0.2, "flicked up and right: the off side (%.2f)" % innings.swing_angle)
	expect(innings.swing_power >= CricketMatch.LOFT_FROM, "long and quick: lofted (%.2f)" % innings.swing_power)
	motion.position = start + Vector2(-size.y * 0.03, -size.y * 0.05)
	game._on_pad(motion)
	expect(innings.swing_angle < 0.0, "changed to the leg side")
	expect(innings.swing_power < CricketMatch.LOFT_FROM, "shorter: along the ground")

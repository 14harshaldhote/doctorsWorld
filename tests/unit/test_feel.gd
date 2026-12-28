extends TestCase
## What the hand feels (1.38.1): taps, cuts, compressions and shocks reach
## an iPhone's haptic engine, with the sound on or off, and never when the
## player has turned it off.

var felt: Array = []
var _voice := true


func _init() -> void:
	_voice = Voice.enabled


func cleanup() -> void:
	super.cleanup()
	Feel.hand = Callable()
	Feel.motor = Callable()
	Feel._last = -1000
	Feel._holding = false
	Voice.enabled = _voice
	GameSettings.current = GameSettings.new()
	OS.unset_environment(Feel.STATE)
	OS.unset_environment(Feel.ORDERS)


func _hand() -> void:
	felt = []
	Feel._last = -1000
	Feel._holding = false
	Feel._held_at = -1000
	Feel.hand = func(moment: String, strength: float) -> void: felt.append([moment, strength])


func _names() -> Array:
	return felt.map(func(one: Array) -> String: return one[0])


func test_nothing_to_move_is_no_trouble() -> void:
	expect(not Feel.here(), "no phone here")
	Feel.play("shock")
	Feel.with_sound("shock")
	Feel.hold(1.0, 0.5)
	Feel.let_go()
	expect(OS.get_environment(Feel.ORDERS).is_empty())
	OS.set_environment(Feel.STATE, "none")
	expect(not Feel.here(), "an iPad says it has none")


func test_the_phone_gets_its_orders() -> void:
	OS.set_environment(Feel.STATE, "engine 0 0")
	Feel._orders.clear()
	Feel.play("stop")
	var said := OS.get_environment(Feel.ORDERS)
	expect_equal(said, "DW1 %d play 0,0,80,90 80,0,80,90" % Feel._number)
	Feel.hold(0.4, 0.35)
	Feel.hold(0.45, 0.35)
	Feel.let_go()
	Feel.let_go()
	said = OS.get_environment(Feel.ORDERS)
	expect(said.ends_with(";%d hold 40 35;%d rest" % [Feel._number - 1, Feel._number]), said)
	for index in 20:
		Feel._last = -1000
		Feel.play("charge")
	said = OS.get_environment(Feel.ORDERS)
	expect_equal(said.count(";"), Feel.KEPT - 1, "only the newest few")
	Feel.turned(false)
	expect(OS.get_environment(Feel.ORDERS).ends_with(" sleep"))


func test_louder_is_harder_and_faint_is_nothing() -> void:
	_hand()
	Feel.with_sound("thud", -2.0)
	Feel._last = -1000
	Feel.with_sound("thud", -16.0)
	Feel._last = -1000
	Feel.with_sound("thud", -40.0)
	for sound: String in ["siren", "rain", "beep", "ringing", "hiss", "cloth"]:
		Feel.with_sound(sound)
	expect_equal(felt.size(), 2, "a siren down the road isn't in the hand: %s" % [felt])
	expect(float(felt[0][1]) > float(felt[1][1]), "%s" % [felt])


func test_every_moment_is_short_and_within_what_a_phone_can_do() -> void:
	for moment: String in Feel.MOMENTS.keys() + ["charge", "applause"]:
		var beats := Feel.beats_of(moment)
		expect(not beats.is_empty() and beats.size() <= 32, "%s: %d beats" % [moment, beats.size()])
		var ends := 0
		var hardest := 0.0
		for beat: Array in beats:
			ends = maxi(ends, int(beat[0]) + int(beat[1]))
			hardest = maxf(hardest, float(beat[2]))
			expect_between(float(beat[2]), 0.05, 1.0, moment)
			expect_between(float(beat[3]), 0.1, 1.0, moment)
		expect(ends <= (3000 if moment == "charge" else 1100), "%s is over soon: %d" % [moment, ends])
		expect(hardest >= 0.4, "%s can be felt" % moment)


func test_metal_is_crisp_and_a_body_is_not() -> void:
	for crisp: String in ["tap", "pick", "snap", "clatter", "limit"]:
		expect(float(Feel.beats_of(crisp)[0][3]) >= 0.75, crisp)
	for dull: String in ["push", "heartbeat", "thud", "bump", "buzz"]:
		expect(float(Feel.beats_of(dull)[0][3]) <= 0.3, dull)


func test_one_at_a_time_unless_the_next_is_harder() -> void:
	_hand()
	Feel.play("pick")
	Feel.with_sound("tap", -8.0)
	expect_equal(_names(), ["pick"], "one thing for one touch")
	Feel.play("shock")
	expect_equal(_names(), ["pick", "shock"], "the shock isn't lost behind a click")


func test_softer_with_reduce_motion() -> void:
	_hand()
	Feel.play("push")
	GameSettings.current = GameSettings.new()
	GameSettings.current.reduce_motion = true
	Feel._last = -1000
	Feel.play("push")
	expect(float(felt[1][1]) < float(felt[0][1]) * 0.8, "%s" % [felt])


func test_a_button_is_felt_with_the_sound_off() -> void:
	_hand()
	Voice.enabled = true
	GameSettings.current = GameSettings.new()
	GameSettings.current.effects = 0.0
	var place := Node.new()
	add_node(place)
	expect(Sfx.play(place, "tap", -14.0) == null, "nothing to hear")
	expect_equal(felt.size(), 1, "something to feel")


func test_the_player_can_turn_it_off() -> void:
	_hand()
	GameSettings.current = GameSettings.new()
	expect(GameSettings.current.vibration, "on to begin with")
	GameSettings.current.vibration = false
	Feel.play("shock")
	Feel.hold(1.0, 1.0)
	expect(felt.is_empty())
	expect(not GameSettings.from_dict(GameSettings.current.to_dict()).vibration, "and it is remembered")
	expect(GameSettings.from_dict({}).vibration, "older settings files have it on")


func test_settings_offers_it_only_where_it_works() -> void:
	SettingsPanel.save_path = ""
	GameSettings.current = GameSettings.new()
	var without := SettingsPanel.new()
	add_node(without)
	expect(without.find_child("Vibration*", true, false) == null and not _says(without, "Vibration"), "nothing on a Mac or an iPad")
	_hand()
	var panel := SettingsPanel.new()
	add_node(panel)
	expect(_says(panel, "Vibration"), "a row on an iPhone")


func _says(node: Node, words: String) -> bool:
	for label: Label in node.find_children("*", "Label", true, false):
		if label.text == words:
			return true
	return false


func _operation() -> PracticeTheatre:
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.created = true
	doctor.opening_seen = true
	var theatre := PracticeTheatre.new(doctor)
	theatre.next_seed = 3
	theatre.operation_setup = {"complication": "none"}
	add_node(theatre)
	theatre.set_process(false)
	return theatre


func _tick(feel: OperationFeel, op: OperationTask, times: int = 1) -> void:
	for index in times:
		Feel._last = -1000
		Feel._held_at = -1000
		feel.tick(op, 1.0 / 60.0)


func test_a_cut_is_felt_as_it_goes_and_when_it_is_done() -> void:
	_hand()
	var op := _operation().operation
	op.phase = "act"
	op.action = "trace"
	op.tracing = true
	op.trace = PackedVector2Array()
	var feel := OperationFeel.new()
	_tick(feel, op)
	felt.clear()
	for point in 12:
		op.trace.append(Vector2(point, 0))
		_tick(feel, op)
	expect_equal(felt[0][0], "cut", "the skin gives way")
	expect_equal(felt[1][0], "hold")
	expect(float(felt[-1][1]) > float(felt[1][1]), "faster is harder: %s" % [felt])
	_tick(feel, op, 12)
	expect_equal(felt[-1][0], "rest", "a finger that rests cuts nothing")
	felt.clear()
	op.phase = "call"
	_tick(feel, op)
	expect_equal(_names(), ["done"])


func test_thread_stitch_suction_and_a_wrong_decision() -> void:
	_hand()
	var op := _operation().operation
	var feel := OperationFeel.new()
	op.phase = "act"
	op.action = "stitch"
	_tick(feel, op)
	felt.clear()
	op.pull = {"spot": Vector2.ZERO, "to": Vector2.ONE, "tension": 0.3}
	_tick(feel, op)
	op.pull["tension"] = 1.2
	_tick(feel, op)
	expect(felt.size() == 2 and float(felt[1][1]) > float(felt[0][1]) + 0.2, "the thread tightens: %s" % [felt])
	op.pull = {}
	op.stitches.append({"t": 0.5, "off": 0.0, "tension": 1.0})
	felt.clear()
	_tick(feel, op)
	expect_equal(_names(), ["snap", "rest"])
	felt.clear()
	op.action = "hold"
	op.in_hand = "suction"
	op.holding = true
	_tick(feel, op, 30)
	var least := 1.0
	var most := 0.0
	for one: Array in felt:
		least = minf(least, float(one[1]))
		most = maxf(most, float(one[1]))
	expect(most - least > 0.2, "it gurgles: %.2f to %.2f" % [least, most])
	op.holding = false
	op.decisions_wrong += 1
	felt.clear()
	_tick(feel, op)
	expect_equal(_names(), ["stop", "rest"])


func test_a_heart_in_trouble_is_felt_a_few_times() -> void:
	_hand()
	var monitor := VitalsMonitor.new()
	monitor.vitals = Vitals.new()
	monitor.beeping = true
	add_node(monitor)
	for index in 5:
		Feel._last = -1000
		monitor.tick(1.0)
	expect(felt.is_empty(), "a steady one only beeps")
	monitor.vitals.hr = 150
	for index in 30:
		Feel._last = -1000
		monitor.tick(0.4)
	expect_equal(_names().count("heartbeat"), VitalsMonitor.FELT_BEATS)


func test_two_fingers_click_every_quarter_turn_and_at_the_end() -> void:
	_hand()
	var fingers := TwoFingers.new()
	for index in 40:
		Feel._last = -1000
		fingers.click(0.1, false)
	expect_equal(_names(), ["quarter", "quarter"], "4 radians are two and a half quarters")
	felt.clear()
	Feel._last = -1000
	fingers.click(0.0, true)
	fingers.click(0.0, true)
	expect_equal(_names(), ["limit"], "once, not all the time")


## An Android phone has a motor and no haptic engine: it gets the beats
## themselves, never too short to be felt, and nothing once it is off.
func test_an_android_phone_buzzes_with_its_motor() -> void:
	var buzzed: Array = []
	Feel.motor = func(how_long: int, strength: float) -> void: buzzed.append([how_long, strength])
	expect(Feel.here(), "there is something to move")
	Feel._last = -1000
	Feel.play("tap")
	expect_equal(buzzed, [[Feel.MOTOR_KNOCK, 0.65]], "one knock, long enough to feel")
	Feel._last = -1000
	Feel.play("ring")
	expect_equal(buzzed.size(), 2, "the second ring comes a little later")
	expect_equal(buzzed[1][0], 350, "a beat that lasts keeps its length")
	Feel._held_at = -1000
	Feel.hold(0.5, 0.5)
	expect_equal(buzzed[2], [Feel.MOTOR_LEAST, 0.5], "something held")
	Feel.let_go()
	expect(OS.get_environment(Feel.ORDERS).is_empty(), "and nobody writes to an iPhone")
	GameSettings.current.vibration = false
	Feel._last = -1000
	Feel.play("shock")
	expect_equal(buzzed.size(), 3, "off is off")

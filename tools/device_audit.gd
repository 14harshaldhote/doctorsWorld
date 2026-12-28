extends SceneTree
## Every touch on every kind of screen. The game is played the way the
## tests play it, but every tap in the 3D scene, every drag and every ring
## button goes in as a real mouse event at its place on the screen, through
## the scene's own input (AutoPlayer.strict). Every half second of play, and
## at every choice, each button showing is checked: inside the screen, clear
## of the notch and the home bar, and not under another panel.
##
##   godot --headless --path . -s res://tools/device_audit.gd -- DEVICE [PARTS] [DAYS]
##
## DEVICE is one of DEVICES below (or "all", one after another). PARTS is a
## comma-separated list of ops (all eight operations at every difficulty),
## lab (the skills lab's stations), codes (a code blue in casualty, from
## the bench and from a trolley), runs (pushing a trolley to the lift with
## no porter, an easy corridor and a busy one), cricket (car-park cricket
## nights), faints (fainting on the ward: a real tap in time sits the doctor
## down, then one all the way through with a tap that skips the waking, and
## one in casualty), table (Ward 4 on your table, on the drawn desk and
## through a pretend phone's camera), inside (the operating theatre through
## the doctor's eyes), beds (casualty's patients at the bedside, drawn, in a
## pretend room and at a health camp, and CPR on its floor) and days (a career played from the title to day DAYS,
## 30 if left out, evenings and parties included). Ends with PASS, or FAIL
## and every problem with where it happened.

const Runner := preload("res://tests/run_tests.gd")
const DIR := "user://device_audit/"

## Each device in landscape: its screen in pixels, the points it has across
## (for the safe area) and its safe-area insets in points (side, top, bottom).
const DEVICES := {
	"se": {"size": Vector2i(1334, 750), "points": 667, "insets": Vector3(0, 0, 0)},
	"iphone": {"size": Vector2i(2532, 1170), "points": 844, "insets": Vector3(47, 0, 21)},
	"promax": {"size": Vector2i(2868, 1320), "points": 956, "insets": Vector3(62, 0, 21)},
	"duo_outer": {"size": Vector2i(2034, 1398), "points": 678, "insets": Vector3(59, 0, 20)},
	"duo_inner": {"size": Vector2i(2670, 1878), "points": 890, "insets": Vector3(44, 0, 20)},
	"ipad": {"size": Vector2i(2048, 1536), "points": 1024, "insets": Vector3(0, 0, 20)},
	"ipad13": {"size": Vector2i(2752, 2064), "points": 1376, "insets": Vector3(0, 0, 20)},
	"mac": {"size": Vector2i(1440, 900), "points": 1440, "insets": Vector3(0, 0, 0)},
	"mac_small": {"size": Vector2i(1024, 640), "points": 1024, "insets": Vector3(0, 0, 0)},
	"mac_square": {"size": Vector2i(1000, 900), "points": 1000, "insets": Vector3(0, 0, 0)},
}

const TONES := {
	Rank.INTERN: ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav",
		"Gentle", "Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"],
	Rank.JUNIOR_RESIDENT: ["Ready", "Calm", "Honest", "Careful", "Plain", "Explain", "Question", "Patient first",
		"Help", "Grateful", "Thorough"],
	Rank.SENIOR_RESIDENT: ["Open door", "Patient first", "Honest", "Explain", "Plain", "Check", "Own it", "Report",
		"Night doctor", "Together", "Call senior", "Ask", "Theatre", "Zoya holds", "Thank", "Truth", "Credit",
		"Grateful"],
	Rank.SURGEON: ["Fresh hands", "Start now", "Patient first", "Plain", "Truth now", "Together", "Truth", "Listen",
		"Promise", "Explain", "Fair fight", "Call in", "Own it", "Credit Priya", "Ready", "Count rule", "Talk"],
	Rank.HEAD_OF_DEPARTMENT: ["Support", "Ask", "Explain", "Together", "Promise", "Refuse", "Tea", "Truth",
		"Credit Grace", "Own it", "Patients", "Sethi", "Families", "Everything"],
}


## The robot. It keeps its press point between a drag's start and end.
class AuditBot extends AutoPlayer:
	func _up(view: TrainingView, point: Vector2) -> void:
		super._up(view, point)
		_last_down = Vector2.ZERO


var _device := ""
var _problems := {}
var _bot: AuditBot
var _main: Main
var _errors: Runner.ErrorCatcher
var _where := ""
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var device := str(args[0]) if args.size() > 0 else "mac"
	var parts := (str(args[1]) if args.size() > 1 else "ops,lab,codes,eyes,runs,cricket,faints,table,inside,beds,rounds,days").split(",")
	var days := int(args[2]) if args.size() > 2 else 30
	Speech.enabled = false
	TouchScroll.watch(self)
	WardFeelings.hold = false
	# At four in the morning a card comes that asks why nobody is in bed: the
	# check is the same at any hour.
	Triggered.hour_override = 12
	_errors = Runner.ErrorCatcher.new()
	OS.add_logger(_errors)
	var names: Array = DEVICES.keys() if device == "all" else [device]
	var failed := false
	for name: String in names:
		if not DEVICES.has(name):
			printerr("No device called %s. Try: %s" % [name, ", ".join(DEVICES.keys())])
			quit(2)
			return
		_problems.clear()
		_checks = 0
		_use_device(name)
		var started := Time.get_ticks_msec()
		if "ops" in parts:
			await _ops()
		if "lab" in parts:
			await _lab()
		if "codes" in parts:
			await _codes()
		if "eyes" in parts:
			await _eyes()
			await _the_glass()
		if "runs" in parts:
			for day: int in [12, 30]:
				await _runs(day)
		if "cricket" in parts:
			for day: int in [10, 30]:
				await _cricket(day)
		if "faints" in parts:
			await _faints()
		if "table" in parts:
			await _table()
		if "inside" in parts:
			await _inside()
			await _safety_page()
		if "beds" in parts:
			await _beds()
		if "rounds" in parts:
			await _rounds()
		if "days" in parts:
			await _days(days)
		for error: String in _errors.take():
			_note("engine", error)
		failed = _report(name, (Time.get_ticks_msec() - started) / 1000.0) or failed
	OS.remove_logger(_errors)
	quit(1 if failed else 0)


func _use_device(name: String) -> void:
	_device = name
	var device: Dictionary = DEVICES[name]
	root.size = device["size"]
	# The insets in canvas units: points times the canvas units in a point.
	var units := 1688.0 / float(device["points"])
	var size: Vector2i = device["size"]
	var aspect := float(size.x) / float(size.y)
	if aspect < 1688.0 / 780.0:
		units = 1688.0 / float(device["points"])
	else:
		units = 780.0 / (float(device["points"]) / aspect)
	var insets: Vector3 = device["insets"]
	UiKit.inset_override = insets * units
	_bot = AuditBot.new()
	_bot.strict = true
	# Pull stitches tight and hold the suction with a finger (physics part 3).
	_bot.physical = true


## Checks every button and list showing, or only those inside top (a modal
## panel such as the phone, whose shade covers the rest on purpose).
func _audit(top: Node = null) -> void:
	_checks += 1
	var inside: Node = top if top != null else root
	for problem: String in AutoPlayer.audit_buttons(inside):
		_note(_where, problem)
	for problem: String in AutoPlayer.audit_scrolls(inside):
		_note(_where, problem)
	for miss: String in _bot.misses:
		_note(_where, miss)
	_bot.misses.clear()


func _note(where: String, text: String) -> void:
	# The same problem at a slightly different spot is the same problem.
	var key := where + " | " + text.get_slice(" at (", 0)
	if not _problems.has(key):
		_problems[key] = {"where": where, "text": text, "count": 0}
	_problems[key]["count"] = int(_problems[key]["count"]) + 1


## Plays a screen (Ward, Theatre) in half-second runs with a real frame
## between, so new panels get laid out the way they are on a phone, and
## checks the screen after each run, at every choice and on every score card.
func _chunked(screen: Node, tones: Array, seconds: float) -> void:
	var picker := Autoplay.pick_tones(tones)
	var holder: WeakRef = weakref(screen)
	var gone := func() -> bool: return holder.get_ref() == null or _main.screen != holder.get_ref()
	var pause := func() -> bool:
		if bool(gone.call()):
			return true
		var at: Node = holder.get_ref()
		if at.story.is_playing() and at.talk_ui.is_choosing():
			return true
		return at.view != null and at.view.result_open()
	var left := seconds
	while left > 0.0 and not bool(gone.call()):
		Autoplay.until(screen, pause, Callable(), _bot, 0.5)
		left -= 0.5
		await process_frame
		await process_frame
		if bool(gone.call()):
			return
		_audit()
		if screen.story.is_playing() and screen.talk_ui.is_choosing():
			screen.story.choose(int(picker.call(screen.story.runner.offered())))
		elif screen.view != null and screen.view.result_open():
			screen.view.done_pressed.emit()


## A task in the lab, the same way.
func _lab_task(lab: SkillsLab, seconds: float = 120.0) -> bool:
	var left := seconds
	while left > 0.0:
		if lab.view == null:
			return false
		if Autoplay.play_task(lab, Callable(), 0.5, _bot):
			await process_frame
			await process_frame
			_audit()
			return true
		left -= 0.5
		await process_frame
		_audit()
	return false


func _settle() -> void:
	for frame in 3:
		await process_frame


# --- Operations -------------------------------------------------------------------

func _ops() -> void:
	for procedure: String in Procedures.ids():
		for level: String in OperationTask.DIFFICULTIES:
			_where = "theatre %s %s" % [procedure, level]
			var doctor := PlayerProfile.new()
			doctor.name = "Kiran Rao"
			doctor.day = 3
			doctor.opening_seen = true
			var theatre := Theatre.new(doctor)
			root.add_child(theatre)
			var lead := str(Procedures.get_procedure(procedure).get("lead", "iyer"))
			theatre.operation_setup = {"procedure": procedure, "difficulty": level, "lead": lead}
			Autoplay.skip_to(theatre, "operation", [], 90)
			await process_frame
			var step := 1.0 / 30.0
			var finished := false
			for frame in int(400.0 / step):
				if theatre.view == null:
					break
				if theatre.view.result_open():
					finished = true
					await _settle()
					_audit()
					break
				_bot.step(theatre.view, step)
				theatre.update(step)
				if frame % 15 == 14:
					await process_frame
					if _bot._last_down == Vector2.ZERO:
						_audit()
			if not finished:
				_note(_where, "the operation never finished")
			_audit()
			theatre.free()
			await process_frame


# --- The skills lab ---------------------------------------------------------------

func _lab() -> void:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = 2
	doctor.created = true
	doctor.opening_seen = true
	var lab := SkillsLab.new(doctor)
	root.add_child(lab)
	await process_frame
	Autoplay.talk_through(lab)
	for id: String in TrainingTask.IDS:
		_where = "lab " + id
		if id == "iv":
			# The IV station opens after a word from Grace.
			for frame in 150:
				lab.update(1.0 / 30.0)
			Autoplay.talk_through(lab)
			for frame in 60:
				lab.update(1.0 / 30.0)
		if not Autoplay.go_to_task(lab, id):
			_note(_where, "couldn't open the station")
			continue
		await _settle()
		_audit()
		if not await _lab_task(lab):
			_note(_where, "the station never finished")
		if lab.view != null:
			lab.view.done_pressed.emit()
		for frame in 30:
			lab.update(1.0 / 30.0)
	lab.free()
	await process_frame


# --- A code blue in casualty (stage 29) ---------------------------------------------

func _codes() -> void:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = 12
	doctor.created = true
	doctor.opening_seen = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	var ward := Ward.new(doctor)
	root.add_child(ward)
	await process_frame
	var step := 1.0 / 30.0
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(TONES[Rank.INTERN]))
	ward._walk_to_door()
	for frame in 900:
		if ward.place == "casualty":
			break
		ward.update(step)
	ward.shift.collapse_at = -1
	ward.shift.special_at = -1
	for where: String in ["bench", "trolley"]:
		_where = "code blue from the " + where
		var patient := ward.shift.make_patient("heart_attack")
		patient.age = 55
		patient.worsens = 0.0
		ward.shift.patients.append(patient)
		if where == "trolley":
			ward.see_patient(patient)
			for frame in 600:
				if ward.panel != null:
					break
				ward.update(step)
		else:
			for frame in 600:
				if ward.casualty.seat_of(patient) >= 0:
					break
				ward.update(step)
		patient.severity = ShiftSim.CRASH_AT - 0.01
		patient.worsens = 60.0
		if ward.panel != null:
			ward.panel.button("Test_ct").pressed.emit()
		for frame in 600:
			if ward.view is CprView:
				break
			ward.update(step)
		if not ward.view is CprView:
			_note(_where, "the CPR screen never opened (mode %s)" % ward.mode)
			continue
		await _settle()
		_audit()
		var finished := false
		var shown := ""
		for frame in int(600.0 / step):
			if ward.view == null:
				break
			if ward.view.result_open():
				finished = true
				await _settle()
				_audit()
				break
			_bot.step(ward.view, step)
			ward.update(step)
			# A real screen lays out again before the next finger lands: let it,
			# whenever a button comes or goes.
			var now := _cpr_buttons(ward.view as CprView)
			if now != shown:
				shown = now
				await process_frame
				await process_frame
			elif frame % 15 == 14:
				await process_frame
				if _bot._last_down == Vector2.ZERO:
					_audit()
		if not finished:
			_note(_where, "the arrest never finished")
		if ward.view != null:
			ward.view.done_pressed.emit()
		await _after_a_code(ward, step)
	ward.free()
	await process_frame


## What a hard one leaves behind, till the doctor is free again: the washroom
## mirror (Heart), the corridor to the family (EyesWalk) and the family.
func _after_a_code(ward: Ward, step: float) -> void:
	var after := _where
	for turn in 6:
		for frame in 60:
			ward.update(step)
		if ward.eyes is MirrorMoment:
			_where = after + ", the mirror"
			await _at_the_mirror(ward.eyes as MirrorMoment, func() -> bool: return ward.eyes == null)
		elif ward.eyes is EyesWalk:
			_where = after + ", the walk"
			await _walk_by_finger(ward.eyes as EyesWalk)
		elif ward.family_card() != null:
			_where = after + ", the family"
			ward.family_card().choose(str(Fates.TELLINGS[0]))
			await _settle()
			_audit()
			ward.family_card().done_button.pressed.emit()
		else:
			break
	_where = after


# --- The doctor's own eyes (1.47.0) --------------------------------------------------

## The three walks and the washroom mirror, by finger: hold to walk, look
## round, answer, try feelings on and keep one.
func _eyes() -> void:
	for id: String in ["gate", "night", "family"]:
		_where = "the walk " + id
		var doctor := PlayerProfile.new()
		doctor.name = "Kiran Rao"
		doctor.day = 1 if id == "gate" else 12
		doctor.created = true
		var screen := WalkScreen.new(doctor, id)
		root.add_child(screen)
		screen.set_process(false)
		await _walk_by_finger(screen.walk)
		await _drop(screen)
	_where = "the washroom mirror"
	var room := Node3D.new()
	root.add_child(room)
	var mirror := MirrorMoment.new("code_lost", PlayerProfile.new())
	mirror.begin(room)
	await _at_the_mirror(mirror, func() -> bool: return mirror.over)
	mirror.end()
	await _drop(room)


func _walk_by_finger(walk: EyesWalk) -> void:
	var step := 1.0 / 30.0
	var asked := 0
	var down := false
	var looked := false
	var ended := false
	for frame in int(300.0 / step):
		ended = not is_instance_valid(walk) or walk.over
		if ended:
			break
		if not walk.choices.is_empty() and walk.offered > 0.8:
			await _settle()
			_audit(walk)
			asked += 1
			var answer := walk.button("Choice%d" % (asked % walk.choices.size()))
			await _real_tap(answer.get_global_rect().get_center())
			if not walk.choices.is_empty():
				_note(_where, "answer %d didn't take a tap" % asked)
				walk.choose(0)
		elif walk.walk_button.visible and not down:
			await _settle()
			_audit(walk)
			if not AutoPlayer.safe_rect(walk.walk_button).encloses(walk.walk_button.get_global_rect()):
				_note(_where, "the walk button is off the screen's safe part")
			AutoPlayer.push_mouse(root, walk.walk_button.get_global_rect().get_center(), true)
			down = true
			await process_frame
			if not walk.walking():
				_note(_where, "holding the button doesn't walk")
				break
		elif walk.held() and down:
			AutoPlayer.push_mouse(root, walk.walk_button.get_global_rect().get_center(), false)
			down = false
			await process_frame
			if not looked:
				looked = true
				var before := walk.camera.global_basis
				var from := walk.glass.size * Vector2(0.4, 0.4)
				AutoPlayer.push_mouse(root, from, true)
				var pull := InputEventMouseMotion.new()
				pull.button_mask = MOUSE_BUTTON_MASK_LEFT
				pull.relative = Vector2(walk.glass.size.x * 0.2, 0)
				pull.position = from + pull.relative
				pull.global_position = pull.position
				root.push_input(pull, true)
				for more in 10:
					walk.tick(step)
				if before.is_equal_approx(walk.camera.global_basis):
					_note(_where, "a finger doesn't turn the head")
				AutoPlayer.push_mouse(root, from + Vector2(walk.glass.size.x * 0.2, 0), false)
		walk.tick(step)
		if frame % 30 == 29:
			await process_frame
	if down:
		AutoPlayer.push_mouse(root, Vector2.ONE, false)
	if not ended:
		_note(_where, "the walk never got to its end")


func _at_the_mirror(mirror: MirrorMoment, gone: Callable) -> void:
	var step := 1.0 / 30.0
	for frame in 60:
		mirror.tick(step)
	await _settle()
	_audit(mirror)
	for which: String in Heart.order():
		await _real_tap(mirror.button("Feel_" + which).get_global_rect().get_center())
		if mirror.trying != which:
			_note(_where, "%s didn't take a tap" % which)
			mirror.try_on(which)
		for frame in 15:
			mirror.tick(step)
		await _settle()
		_audit(mirror)
	for frame in 60:
		mirror.tick(step)
	await _real_tap(mirror.keep_button.get_global_rect().get_center())
	for frame in 300:
		if bool(gone.call()):
			return
		mirror.tick(step)
	_note(_where, "the mirror never closed")


## A doctor on three and a half hours' sleep: the chai's tag shows near the
## counter, and a finger on it gets the chai drunk.
func _the_glass() -> void:
	_where = "chai on the counter"
	WardFeelings.hold = true
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = 12
	doctor.created = true
	doctor.opening_seen = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4254)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	Life.go_to_bed(doctor, 11, 24 * 60 + 150, false)
	var ward := Ward.new(doctor)
	root.add_child(ward)
	await process_frame
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(TONES[Rank.JUNIOR_RESIDENT]))
	ward.set_process(false)
	ward.player.position = Vector3(Ward.DESK.x - 1.6, 0, Ward.DESK.z + 2.0)
	for frame in 40:
		ward.update(1.0 / 30.0)
		if frame % 10 == 9:
			await _settle()
	_audit()
	if not ward.hud.tag_showing("place_glass"):
		_note(_where, "no tag by the counter")
	else:
		await _real_tap(ward.hud.tag_box("place_glass").get_center())
	for frame in 240:
		if Life.glass_today(doctor):
			break
		ward.update(1.0 / 30.0)
	if not Life.glass_today(doctor):
		_note(_where, "a finger on the tag didn't get it drunk")
	WardFeelings.hold = false
	await _drop(ward)


# --- A trolley run with no porter (stage 30) -----------------------------------------

func _runs(day: int) -> void:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = day
	doctor.created = true
	doctor.opening_seen = true
	doctor.total_xp = 800 if day < 28 else 9000
	doctor.set_count("hospital_seed", 4242 + day)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	var ward := Ward.new(doctor)
	root.add_child(ward)
	await process_frame
	var step := 1.0 / 30.0
	var tones: Array = TONES.get(doctor.rank(), TONES[Rank.HEAD_OF_DEPARTMENT])
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(tones))
	ward._walk_to_door()
	for frame in 900:
		if ward.place == "casualty":
			break
		ward.update(step)
	_where = "trolley run, day %d" % day
	if ward.place != "casualty":
		_note(_where, "never got to casualty (%s)" % ward.place)
		ward.free()
		await process_frame
		return
	ward.shift.collapse_at = -1
	ward.shift.special_at = -1
	ward.shift.run_chance = 1.0
	var patient := ward.shift.make_patient("heart_attack")
	patient.age = 56
	patient.worsens = 0.0
	ward.shift.patients.append(patient)
	ward.see_patient(patient)
	for frame in 600:
		if ward.panel != null:
			break
		ward.update(step)
	if ward.panel == null:
		_note(_where, "the card never opened")
		ward.free()
		await process_frame
		return
	for position in patient.plan_order.size():
		if bool(patient.shown_plan(position).get("right", false)):
			ward.panel.button("Plan%d" % (position + 1)).pressed.emit()
	ward.panel.button("Confirm").pressed.emit()
	await _settle()
	_audit()
	if ward.panel.done_button.text != "Push the trolley":
		_note(_where, "no porter run offered (%s)" % ward.panel.done_button.text)
	ward.panel.done_button.pressed.emit()
	if not ward.view is TrolleyView:
		_note(_where, "the run never started (mode %s)" % ward.mode)
		ward.free()
		await process_frame
		return
	await _settle()
	_audit()
	var finished := false
	for frame in int(120.0 / step):
		if ward.view == null:
			break
		if ward.view.result_open():
			finished = true
			await _settle()
			_audit()
			break
		_bot.step(ward.view, step)
		ward.update(step)
		# A finger stays down the whole way here, so check the screen every
		# couple of seconds anyway.
		if frame % 15 == 14:
			await process_frame
			if frame % 60 == 59:
				_audit()
	if not finished:
		_note(_where, "the run never finished")
	var run := (ward.view.task as TrolleyTask) if ward.view != null else null
	if run != null and not run.arrived:
		_note(_where, "never got to the lift")
	if run != null:
		print("  %s: %.1f s, score %d, %s" % [_where, run.elapsed, run.score(), run.outcome()])
	if ward.view != null:
		ward.view.done_pressed.emit()
	for frame in 30:
		ward.update(step)
	await _settle()
	_audit()
	if ward.place != "casualty" or ward.mode != "walk":
		_note(_where, "not back walking in casualty (%s, %s)" % [ward.place, ward.mode])
	ward.free()
	await process_frame


## Car-park cricket on the first cricket night from a day: the canteen's row
## picked with a real tap, the rules card tapped away, every ball met with a
## real press and flick on the pitch (each one must reach the bat), the card
## and ticker kept clear of the notch and of each other, then the result
## card tapped and back to the canteen's list.
func _cricket(from_day: int) -> void:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.created = true
	doctor.opening_seen = true
	doctor.total_xp = 800 if from_day < 28 else 9000
	doctor.set_count("hospital_seed", 4242 + from_day)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	# The first night it's on and not eaten by a long after-hours talk (an
	# evening out can run past the car park's ten o'clock).
	var day := from_day
	var evening: Evening = null
	while day < from_day + 60:
		if CricketNights.on(doctor, day):
			doctor.day = day + 1
			evening = Evening.new(doctor, day, 18 * 60 + 40)
			root.add_child(evening)
			await process_frame
			Autoplay.until(evening, func() -> bool: return evening.phase == "menu", 0, 0.7, 240.0)
			if evening.available("cricket"):
				break
			await _drop(evening)
			evening = null
		day += 1
	_where = "cricket, day %d" % day
	if evening == null:
		_note(_where, "no evening with cricket on in 60 days from day %d" % from_day)
		return
	var step := 1.0 / 60.0
	await _settle()
	_audit()
	var row := evening.panel.find_child("Row_cricket", true, false) as Button
	if row == null:
		_note(_where, "no cricket on the canteen's list (%s)" % ", ".join(evening.panel.row_ids()))
		await _drop(evening)
		return
	_bot._press(row, "the cricket row")
	if evening.where != "car_park":
		_note(_where, "never got to the car park (%s)" % evening.where)
		await _drop(evening)
		return
	await _settle()
	_audit()
	if not await _tap_card(evening, "the rules card"):
		await _drop(evening)
		return
	var game := evening.game as CricketGame
	if game == null:
		_note(_where, "the innings never started (phase %s)" % evening.phase)
		await _drop(evening)
		return
	await _settle()
	_audit()
	var innings := game.innings
	var size := root.get_visible_rect().size
	var swung := -1
	var flicks := [[0.0, -0.5], [-0.35, -0.45], [0.4, -0.4], [0.0, -0.9], [-0.2, -0.6], [0.25, -0.5]]
	for frame in int(90.0 / step):
		if evening.game != game or game.is_over():
			break
		var index := innings.history.size()
		if innings.can_swing() and swung != index and innings.ideal > 0.0 \
				and innings.since_release() >= innings.ideal - CricketMatch.SWING:
			swung = index
			var at := Vector2(size.x * 0.64, size.y * 0.58)
			var problem := AutoPlayer.place_problem(game, at)
			if not problem.is_empty():
				_note(_where, "the swing touch: " + problem)
			var under := AutoPlayer.control_at(root, at)
			if under != game.pad:
				_note(_where, "a press on the pitch lands on %s" % (str(under.get_path()) if under != null else "nothing"))
			var before := innings.swung_at
			AutoPlayer.push_mouse(root, at, true)
			_bot.touches += 1
			if innings.swung_at == before:
				_note(_where, "a press on the pitch didn't swing the bat (ball %d)" % (index + 1))
			var flick: Array = flicks[index % flicks.size()]
			var to := at + Vector2(float(flick[0]), float(flick[1])) * size.y * CricketGame.FULL_FLICK
			for part in 3:
				var point := at.lerp(to, (part + 1) / 3.0)
				var motion := InputEventMouseMotion.new()
				motion.button_mask = MOUSE_BUTTON_MASK_LEFT
				motion.position = point
				motion.global_position = point
				root.push_input(motion, true)
				evening.update(step)
			AutoPlayer.push_mouse(root, to, false)
			if absf(innings.swing_power - CricketGame.PAT_POWER) < 0.001:
				_note(_where, "a flick on the pitch didn't aim the shot (ball %d)" % (index + 1))
		evening.update(step)
		if frame % 30 == 29:
			await process_frame
			_check_cricket(game)
			if frame % 120 == 119:
				_audit()
	if not game.is_over():
		_note(_where, "the over never finished (%d balls)" % innings.balls)
	print("  %s: %s bowling, %d to win, made %d off %d, %s" % [_where, innings.bowler, innings.target, innings.runs,
		innings.balls, innings.result])
	await _settle()
	_audit()
	AutoPlayer.push_mouse(root, Vector2(size.x * 0.64, size.y * 0.58), true)
	AutoPlayer.push_mouse(root, Vector2(size.x * 0.64, size.y * 0.58), false)
	for frame in int(10.0 / step):
		if evening.game == null:
			break
		evening.update(step)
	await _settle()
	_audit()
	if not await _tap_card(evening, "the result card"):
		await _drop(evening)
		return
	if evening.phase != "menu" or evening.where != "canteen":
		_note(_where, "not back at the canteen's list (%s, %s)" % [evening.phase, evening.where])
	await _drop(evening)


## The cricket card and the ticker: inside the safe area, clear of each other.
func _check_cricket(game: CricketGame) -> void:
	var safe := AutoPlayer.safe_rect(game).grow(1.0)
	for part: Control in [game.card, game.ticker]:
		if part == null or not part.is_visible_in_tree():
			continue
		var rect := part.get_global_rect()
		if not safe.encloses(rect):
			_note(_where, "%s runs off the safe area (%s)" % [part.name, rect])
	if game.card.is_visible_in_tree() and game.ticker.is_visible_in_tree() \
			and game.card.get_global_rect().grow(-1.0).intersects(game.ticker.get_global_rect()):
		_note(_where, "the score card and the ticker overlap")


## Waits for the evening's card to take a tap, then taps it like a finger.
func _tap_card(evening: Evening, what: String) -> bool:
	for frame in 600:
		if evening.phase == "card" and evening.overlay._card_t >= StoryOverlay.END_CARD_MIN:
			break
		evening.update(1.0 / 60.0)
	await _settle()
	_audit()
	if evening.phase != "card":
		_note(_where, "%s never came (phase %s)" % [what, evening.phase])
		return false
	var left := evening.overlay.card_left()
	var centre := root.get_visible_rect().size * 0.5
	AutoPlayer.push_mouse(root, centre, true)
	AutoPlayer.push_mouse(root, centre, false)
	_bot.touches += 1
	if evening.overlay.card_left() >= left:
		_note(_where, "%s didn't take a tap%s" % [what, AutoPlayer._covered_by(root, centre)])
		evening.overlay.skip_end_card()
	for frame in 300:
		if evening.phase != "card":
			break
		evening.update(1.0 / 60.0)
	return evening.phase != "card"


## "Ward 4 on your table" (1.34.0), on the drawn desk and through a pretend
## phone's camera: brought out from the menu, tapped, dragged and put away
## with real touches.
func _table() -> void:
	for with_phone: bool in [false, true]:
		var phone: FakeTableLink = FakeTableLink.new() if with_phone else null
		TableView.link_override = phone
		var doctor := PlayerProfile.new()
		doctor.name = "Kiran Rao"
		doctor.day = 12
		doctor.created = true
		doctor.opening_seen = true
		doctor.total_xp = 800
		doctor.set_count("hospital_seed", 4242)
		for flag: String in ["op_rohit_done", "op_rohit_won", "casualty_intro"]:
			doctor.set_flag(flag)
		var ward := Ward.new(doctor)
		root.add_child(ward)
		TableView.link_override = null
		await process_frame
		_where = "the model on %s" % ("a real table" if with_phone else "the drawn desk")
		Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(TONES[Rank.INTERN]))
		await process_frame
		await _press_real(ward.hud, "Menu")
		_audit(ward.hud.find_child("Menu", false, false))
		await _press_real(ward.hud, "Table")
		if not ward.tabletop.on():
			_note(_where, "the menu's button didn't bring the model out")
			await _drop(ward)
			continue
		var screen := root.get_visible_rect().size
		if with_phone:
			phone.hold_at(Vector3(0.0, 0.5, 0.7), Vector3(0.0, 0.6, -1.0), false)
			await _seconds(ward, 1.5)
			_audit()
			phone.hold_at(Vector3(0.0, 0.5, 0.7), Vector3(0.02, 0.0, 0.0), false)
			await _seconds(ward, 0.5)
			_audit()
			await _real_tap(screen / 2.0)
			await _seconds(ward, 0.5)
			if ward.tabletop.waits():
				_note(_where, "a tap didn't put the model down")
			await _seconds(ward, 1.0)
			await _pinch(ward.tabletop.view, func() -> void: await _seconds(ward, 1.0))
		await _seconds(ward, 2.0)
		_audit()
		# The hidden cat, if it can be seen from here.
		var cat := ward.tabletop.cat
		if cat != null and cat.visible and not cat.found and not ward.tabletop._hidden(cat.middle()):
			await _real_tap(ward.camera.unproject_position(cat.middle()))
			if not cat.found:
				_note(_where, "a tap on the cat didn't find it")
			await _seconds(ward, 1.0)
			_audit()
		if not with_phone:
			# Leaning in, until somebody thinks something.
			ward.tabletop.view.near = TableView.NEAREST
			for tries in 8:
				ward.hud.hide_toast()
				await _seconds(ward, 1.0)
				if not ward.tabletop.bar.thinking().is_empty():
					break
			await process_frame
			var thought := ward.tabletop.bar.thought_rect()
			if ward.tabletop.bar.thinking().is_empty():
				_note(_where, "nobody thought anything")
			elif thought.size.y > UiKit.px(120) or not root.get_visible_rect().encloses(thought):
				_note(_where, "a thought doesn't fit: %s" % thought)
			_audit()
			ward.tabletop.view.near = 1.0
			await _seconds(ward, 0.2)
		# A walk, by tapping the model's floor.
		var goal := Vector3(0.4, 0.0, 2.6)
		await _real_tap(ward.camera.unproject_position(goal))
		await _seconds(ward, 8.0)
		if ward.mode == "walk" and Vector2(ward.player.position.x - goal.x, ward.player.position.z - goal.z).length() > 0.7:
			_note(_where, "a tap on the model's floor sent the doctor to %s" % ward.player.position)
		var turned := ward.tabletop.view.turn
		AutoPlayer.push_mouse(root, screen * Vector2(0.45, 0.6), true)
		var move := InputEventMouseMotion.new()
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		move.position = screen * Vector2(0.6, 0.6)
		move.relative = screen * Vector2(0.15, 0.0)
		root.push_input(move, true)
		AutoPlayer.push_mouse(root, move.position, false)
		if ward.mode == "walk" and is_equal_approx(turned, ward.tabletop.view.turn):
			_note(_where, "a drag didn't turn the model")
		await _seconds(ward, 0.5)
		_audit()
		if ward.mode != "walk":
			# Somebody had something to say on the way.
			Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(TONES[Rank.INTERN]))
			await _seconds(ward, 2.0)
		await _press_real(ward.tabletop.bar, "Back")
		await _seconds(ward, 1.5)
		if ward.tabletop.on() or ward.tabletop.view.blend > 0.0:
			_note(_where, "Back inside didn't go back inside")
		_audit()
		await _drop(ward)


# --- The operating theatre from the inside (1.35.0) ----------------------------------

## The practice theatre from the first screen, played by real touches to its
## score card, twice in a row: in the drawn theatre, and on a pretend real
## floor with every card that can stop a player there.
func _inside() -> void:
	for with_phone: bool in [false, true]:
		_where = "inside the theatre, %s" % ("a real floor" if with_phone else "drawn")
		var phone: FakeTableLink = FakeTableLink.new() if with_phone else null
		if with_phone:
			phone.flat = Rect2(-6, -6, 12, 12)
			phone.said = "seeing"
			RoomGuard.agreed = false
		TableView.link_override = phone
		var doctor := PlayerProfile.new()
		doctor.name = "Kiran Rao"
		doctor.opening_seen = true
		var theatre := PracticeTheatre.new(doctor)
		root.add_child(theatre)
		await _settle()
		await _theatre_for(theatre, 1.0)
		_audit()
		if with_phone:
			await _own_room(theatre, phone)
		for again in 2:
			var finished := false
			for frame in int(500.0 * 30.0):
				if theatre.view.result_open():
					finished = true
					break
				if with_phone:
					phone.follow((theatre.view as OperationView).inside, theatre.operation, false)
					theatre.update(0.0)
				_bot.step(theatre.view, 1.0 / 30.0)
				theatre.update(1.0 / 30.0)
				if frame % 15 == 14:
					await process_frame
					if _bot._last_down == Vector2.ZERO:
						_audit()
			await _settle()
			_audit()
			if not finished:
				_note(_where, "the operation never finished")
				break
			if again == 0:
				await _press_real(theatre.view, "TryAgain")
				await _theatre_for(theatre, 1.0)
				if theatre.view.result_open():
					_note(_where, "Operate again didn't")
		var left := [false]
		theatre.day_finished.connect(func() -> void: left[0] = true)
		await _press_real(theatre.view, "Done")
		if not left[0]:
			_note(_where, "Done didn't leave the practice theatre")
		TableView.link_override = null
		await _drop(theatre)


## What the player is asked about their own room, and each reason to stop.
func _own_room(theatre: Theatre, phone: FakeTableLink) -> void:
	var inside := (theatre.view as OperationView).inside
	if inside.card == null:
		_note(_where, "nobody asked if the floor is clear")
		return
	_where = "inside the theatre, outdoors"
	await _press_real(inside.card, "Outside")
	await _theatre_for(theatre, 0.3)
	_audit()
	await _press_real(inside.card, "Clear")
	phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), false)
	for tight: String in ["tight", "uneven"]:
		_where = "inside the theatre, no room (%s)" % tight
		inside.keeper.no_room(tight)
		await _theatre_for(theatre, 0.3)
		_audit()
		await _press_real(inside.card, "Again")
	for picture in 60:
		phone.take(false)
		theatre.update(1.0 / 30.0)
	# As the next picture shows it.
	await process_frame
	_audit()
	await _real_tap(root.get_visible_rect().size / 2.0)
	phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 1.1, -0.2), false)
	await _theatre_for(theatre, 1.0)
	if inside.view.looking():
		_note(_where, "a tap didn't put the theatre down")
	await _pinch(inside.view, func() -> void: await _theatre_for(theatre, 1.0))
	var stops: Array = InsideTheatre.data()["safety"]["stops"].keys()
	for index in stops.size() * 2:
		var why: String = stops[index % stops.size()]
		RoomGuard.outside = index < stops.size()
		_where = "inside the theatre, stopped (%s, %s)" % [why, "outside" if RoomGuard.outside else "inside"]
		inside.view.guard.stopped = why
		await _theatre_for(theatre, 0.5)
		_audit()
		await _press_real(inside.card, "CarryOn")
		await _theatre_for(theatre, 0.5)
		if inside.waits():
			_note(_where, "Carry on didn't carry on")
	_where = "inside the theatre, a real floor"


## Casualty's patients at life size (1.37.0): stepped to from the card,
## asked everything, listened to, sent for tests, read about and changed for
## the next one with real touches, in the drawn cubicle, a pretend room and
## a health camp outside. In the last two a heart stops on that floor.
func _beds() -> void:
	for kind: String in ["drawn", "room", "camp"]:
		_where = "at the bedside, %s" % kind
		var phone: FakeTableLink = FakeTableLink.new() if kind != "drawn" else null
		if phone != null:
			phone.flat = Rect2(-6, -6, 12, 12)
			phone.said = "seeing"
			if kind == "room":
				phone.walls = [[Vector2(-2.0, -3.0), Vector2(-2.0, 3.0)]]
				phone.ground = [[Rect2(0.3, -2.15, 1.7, 0.65), 0.45]]
			RoomGuard.agreed = false
		TableView.link_override = phone
		GameSettings.current.bedside = false
		var doctor := PlayerProfile.new()
		doctor.name = "Kiran Rao"
		doctor.day = 12
		doctor.created = true
		doctor.opening_seen = true
		doctor.total_xp = 800
		doctor.set_count("hospital_seed", 4242)
		for flag: String in ["op_rohit_done", "op_rohit_won", "casualty_intro"]:
			doctor.set_flag(flag)
		var ward := Ward.new(doctor)
		root.add_child(ward)
		ward.set_process(false)
		await process_frame
		Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(TONES[Rank.INTERN]))
		ward.shift.collapse_at = -1
		ward.shift.special_at = -1
		ward.enter_casualty()
		await _seconds(ward, 1.0)
		var made: Array[ShiftPatient] = []
		for condition: String in ["renal_colic", "appendicitis", "heart_attack"]:
			var one := ward.shift.make_patient(condition)
			one.age = 52
			one.worsens = 0.0
			ward.shift.patients.append(one)
			made.append(one)
		ward.see_patient(made[0])
		for frame in 900:
			if ward.panel != null:
				break
			ward.update(1.0 / 30.0)
		await _settle()
		_audit()
		await _press_real(ward.panel, "Bedside")
		var inside := ward.bedside
		if inside == null:
			_note(_where, "At the bedside didn't go there")
			await _drop(ward)
			continue
		if phone != null:
			await _look_at_bed(ward, phone, 0.3)
			_audit()
			await _press_real(inside.keeper.card, "Outside" if kind == "camp" else "Inside")
			if kind == "camp":
				await _look_at_bed(ward, phone, 0.3)
				_audit()
				await _press_real(inside.keeper.card, "Clear")
			phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), false)
			await _look_at_bed(ward, phone, 4.0)
			if inside.view.looking():
				await _real_tap(root.get_visible_rect().size / 2.0)
			if inside.view.looking():
				_note(_where, "a tap didn't put the bed down")
		await _look_at_bed(ward, phone, 1.5)
		_audit()
		if phone != null:
			await _pinch(inside.view, func() -> void: await _look_at_bed(ward, phone, 1.0))
		for turn in 2:
			await _see_one(ward, phone)
			if inside.bar.other.is_visible_in_tree():
				await _real_tap(inside.bar.other.get_global_rect().get_center())
			await _look_at_bed(ward, phone, 0.6)
			_audit()
			if not inside.bar.choosing():
				_note(_where, "nobody is asked who is next")
				break
			var next := inside.who_is_next()
			await _real_tap(inside.bar.pick(str(next[0][0])).get_global_rect().get_center())
			await _look_at_bed(ward, phone, 1.2)
			if inside.patient == null or inside.patient.id != int(next[0][0]):
				_note(_where, "the next patient didn't come")
			_audit()
		if phone != null:
			await _heart_on_the_floor(ward, phone)
		await _press_real(inside.bar, "StepOut")
		await _seconds(ward, 0.5)
		if ward.bedside != null:
			_note(_where, "Step out didn't step out")
		_audit()
		TableView.link_override = null
		RoomGuard.outside = false
		GameSettings.current.bedside = false
		await _drop(ward)


## Everything there is to do for the patient in the bed.
func _see_one(ward: Ward, phone: FakeTableLink) -> void:
	var inside := ward.bedside
	for question in ShiftPatient.QUESTIONS.size():
		if not inside.bar.button("ask").is_visible_in_tree():
			break
		await _real_tap(inside.bar.button("ask").get_global_rect().get_center())
		await _look_at_bed(ward, phone, 1.0)
		_audit()
		if not inside.bar.choosing():
			_note(_where, "Ask didn't offer anything to ask")
			break
		for which: String in ShiftPatient.QUESTIONS:
			var pick := inside.bar.pick(which)
			if pick != null:
				await _real_tap(pick.get_global_rect().get_center())
				break
		await _look_at_bed(ward, phone, 1.0)
		_audit()
		await _look_at_bed(ward, phone, 12.0)
	if inside.bar.button("listen").is_visible_in_tree():
		await _real_tap(inside.bar.button("listen").get_global_rect().get_center())
		if phone != null:
			await _walk_to(ward, phone, Vector3(-0.3, 1.5, 0.45), inside.chest_point())
		await _look_at_bed(ward, phone, 3.0)
		_audit()
		await _look_at_bed(ward, phone, 14.0)
		if inside.patient != null and not inside.patient.examined:
			_note(_where, "leaning in found nothing out")
	if phone != null:
		await _walk_to(ward, phone, (inside.places["at"] as Vector3) + Vector3(0, 1.6, 0), inside.stage.item_point("bloods"))
	elif inside.bar.button("kit").is_visible_in_tree():
		await _real_tap(inside.bar.button("kit").get_global_rect().get_center())
	await _look_at_bed(ward, phone, 3.0)
	_audit()
	if inside.bar.button("notes").is_visible_in_tree():
		await _real_tap(inside.bar.button("notes").get_global_rect().get_center())
		await _look_at_bed(ward, phone, 1.0)
		_audit()
		if ward.panel == null or not ward.panel.visible:
			_note(_where, "Notes and plan didn't open them")
		inside.read(false)
	await _look_at_bed(ward, phone, 0.5)
	_audit()


## Two fingers make what stands in the room larger, then smaller again, on
## the free glass and wherever a panel lies too. wait lets the scene run.
func _pinch(view: Node3D, wait: Callable) -> void:
	var screen := root.get_visible_rect().size
	for at: Vector2 in [Vector2(0.5, 0.5), Vector2(0.3, 0.6), Vector2(0.7, 0.6), Vector2(0.5, 0.35), Vector2(0.5, 0.85)]:
		for wider: bool in [false, true]:
			var middle := screen * at
			var near: Array[Vector2] = [middle - Vector2(screen.x * 0.07, 0), middle + Vector2(screen.x * 0.07, 0)]
			var far: Array[Vector2] = [middle - Vector2(screen.x * 0.14, 0), middle + Vector2(screen.x * 0.14, 0)]
			var was := _scale_of(view)
			AutoPlayer.push_fingers(root, near if wider else far, far if wider else near)
			await wait.call()
			var by := _scale_of(view) / was
			if absf(by - 1.0) < 0.2:
				_note(_where, "two fingers at %s did nothing (%.2f)" % [at, by])


## How large it stands there, life size being 1.
func _scale_of(view: Node3D) -> float:
	return (view as TableView).size / TableView.SCALE if view is TableView else 1.0 / (view as InsideView).scaled_down()


func _look_at_bed(ward: Ward, phone: FakeTableLink, seconds: float) -> void:
	for frame in int(seconds * 30.0):
		if phone != null:
			phone.take(false)
		ward.update(1.0 / 30.0)
		if frame % 10 == 0:
			await process_frame
	await _settle()


## Carries the pretend phone somewhere of the bed's own, at an easy walk.
func _walk_to(ward: Ward, phone: FakeTableLink, at: Vector3, look: Vector3) -> void:
	var inside: InsideBed = ward.rounds if ward.rounds != null else ward.bedside
	var from := phone.at.origin
	var to := inside.view.in_room(at)
	var frames := maxi(1, int(from.distance_to(to) / 0.5 * 30.0))
	for frame in frames:
		phone.hold_at(from.lerp(to, (frame + 1.0) / frames), inside.view.in_room(look), false)
		ward.update(1.0 / 30.0)
		if frame % 10 == 0:
			await process_frame
		if inside.keeper.card != null and inside.keeper.card.button("carry_on") != null:
			_audit()
			for wait in 30:
				phone.take(false)
				ward.update(1.0 / 30.0)
			await _press_real(inside.keeper.card, "CarryOn")
			await _look_at_bed(ward, phone, 0.3)


## Ward 4's story patients at life size (1.38.0), from hello to goodbye with
## real touches: the talk, the history, the examination, sitting down with
## them and the next bed, on the drawn ward, in a pretend room and outside.
func _rounds() -> void:
	for kind: String in ["drawn", "room", "outside"]:
		_where = "at a ward bed, %s" % kind
		var phone: FakeTableLink = FakeTableLink.new() if kind != "drawn" else null
		if phone != null:
			phone.flat = Rect2(-6, -6, 12, 12)
			phone.said = "seeing"
			if kind == "room":
				phone.ground = [[Rect2(0.3, -2.15, 1.7, 0.65), 0.45]]
			RoomGuard.agreed = false
		TableView.link_override = phone
		GameSettings.current.bedside = false
		var doctor := PlayerProfile.new()
		doctor.name = "Kiran Rao"
		doctor.day = {"drawn": 4, "room": 7, "outside": 10}[kind]
		doctor.created = true
		doctor.opening_seen = true
		doctor.total_xp = 800
		doctor.set_count("hospital_seed", 4242)
		for flag: String in ["op_rohit_done", "op_rohit_won", "casualty_intro", "beds_checked", "rider_treated", "promoted", "jump_9"]:
			doctor.set_flag(flag)
		var ward := Ward.new(doctor)
		root.add_child(ward)
		ward.set_process(false)
		await process_frame
		Autoplay.skip_to(ward, {"drawn": "lakshmi", "room": "joseph", "outside": "bansal"}[kind])
		await _seconds(ward, 0.5)
		if ward.mode == "walk":
			ward.player.position = ward.bed(ward._go_place()).mark("side")
			ward.go_to(ward._go_place())
		for frame in 300:
			if ward.is_talking() and not ward.round_bed().is_empty():
				break
			ward.update(1.0 / 30.0)
		await _look_at_bed(ward, phone, 0.5)
		_audit()
		await _press_real(ward, "ToBed")
		var inside := ward.rounds
		if inside == null:
			_note(_where, "At the bedside didn't go there")
			await _drop(ward)
			continue
		if phone != null:
			await _look_at_bed(ward, phone, 0.3)
			_audit()
			await _press_real(inside.keeper.card, "Outside" if kind == "outside" else "Inside")
			if kind == "outside":
				await _look_at_bed(ward, phone, 0.3)
				_audit()
				await _press_real(inside.keeper.card, "Clear")
			phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), false)
			await _look_at_bed(ward, phone, 4.0)
			if inside.view.looking():
				await _real_tap(root.get_visible_rect().size / 2.0)
			if inside.view.looking():
				_note(_where, "a tap didn't put the bed down")
		await _look_at_bed(ward, phone, 1.5)
		_audit()
		if phone != null:
			await _pinch(inside.view, func() -> void: await _look_at_bed(ward, phone, 1.0))
		await _press_real(inside.bar, "SignSit")
		await _look_at_bed(ward, phone, 0.5)
		_audit()
		if phone != null:
			await _walk_to(ward, phone, Vector3(0.15, 1.05, 0.95), inside.face_point())
		await _look_at_bed(ward, phone, 4.0)
		_audit()
		if not ward.profile.has_flag("sat_with_" + inside.patient_id()):
			_note(_where, "sitting down wasn't noticed")
		if phone != null:
			await _walk_to(ward, phone, Vector3(0.28, 1.6, 1.12), inside.face_point())
		for turn in 8:
			if inside.choosing_next or ward.rounds == null or ward.view == null and not ward.is_talking():
				break
			await _bed_talk(ward, phone)
			await _bed_task(ward, phone)
		if inside.choosing_next:
			_audit()
			await _press_real(inside.bar, "Pick_" + ward._go_place())
			await _look_at_bed(ward, phone, 1.5)
			if not ward.is_talking():
				_note(_where, "the next bed didn't come")
			_audit()
		elif kind != "room":
			_note(_where, "nobody is asked who is next")
		if ward.rounds != null and ward.rounds.showing():
			await _press_real(inside.bar, "StepOut")
			await _seconds(ward, 0.5)
			if ward.rounds != null:
				_note(_where, "Step out didn't step out")
		_audit()
		TableView.link_override = null
		RoomGuard.outside = false
		GameSettings.current.bedside = false
		await _drop(ward)


## A talk at the bed, tapped through, the first answer each time.
func _bed_talk(ward: Ward, phone: FakeTableLink) -> void:
	for turn in 80:
		if not ward.is_talking():
			return
		if ward.talk_ui.is_choosing():
			_audit()
			await _press_real(ward.talk_ui, "Reply1")
			if ward.talk_ui.is_choosing():
				_note(_where, "the first answer can't be tapped")
				ward.story.choose(0)
		else:
			# Once for the rest of the line, once for the next.
			await _real_tap(root.get_visible_rect().size * Vector2(0.62, 0.4))
			await _look_at_bed(ward, phone, 0.1)
			await _real_tap(root.get_visible_rect().size * Vector2(0.62, 0.4))
		await _look_at_bed(ward, phone, 0.5)
		if turn % 3 == 0:
			_audit()
	_note(_where, "the talk never ended")


## A history or an examination at the bed, by touch, or by leaning in.
func _bed_task(ward: Ward, phone: FakeTableLink) -> void:
	await _look_at_bed(ward, phone, 1.5)
	if ward.view is HistoryView:
		if phone != null:
			await _walk_to(ward, phone, Vector3(0.12, 1.6, 1.4), ward.rounds.face_point())
		_audit()
		for turn in 2:
			for found in ward.view.find_child("Questions", true, false).find_children("*", "Button", true, false):
				if not (found as Button).disabled and (found as Button).is_visible_in_tree():
					await _real_tap((found as Button).get_global_rect().get_center())
					break
			await _look_at_bed(ward, phone, 2.0)
			_audit()
		var asked := (ward.view.task as HistoryTask).asked.size()
		if asked < 2:
			_note(_where, "tapping questions asked only %d" % asked)
		await _press_real(ward.view, "Done")
	elif ward.view is ExamView:
		var view := ward.view as ExamView
		var exam := view.task as ExamTask
		if phone != null:
			await _walk_to(ward, phone, Vector3(-0.1, 1.6, 0.95), Vector3(-0.2, 0.85, 0))
		_audit()
		for entry in exam.spots.slice(0, 2):
			var id := str(entry["id"])
			if phone != null:
				var there := ward.rounds.to_local(view.spot_point(id) as Vector3)
				await _walk_to(ward, phone, there + Vector3(0.05, 0.42, 0.28), there)
				await _look_at_bed(ward, phone, 1.2)
			else:
				await _real_tap(ward.camera.unproject_position(view.spot_point(id) as Vector3))
				await _look_at_bed(ward, phone, 1.5)
			_audit()
			if not exam.is_examined(id):
				_note(_where, "%s wasn't examined" % id)
				view.examine(id)
		await _look_at_bed(ward, phone, 1.0)
		await _press_real(view, "Decide")
		await _look_at_bed(ward, phone, 0.6)
		_audit()
		await _press_real(view, str(exam.diagnoses[0]["id"]).to_pascal_case())
	else:
		return
	for frame in 400:
		if ward.view == null or ward.view.result_open():
			break
		if phone != null:
			phone.take(false)
		ward.update(1.0 / 30.0)
	await _settle()
	_audit()
	if ward.view != null:
		await _press_real(ward.view.find_child("Result", true, false), "Done")
	await _look_at_bed(ward, phone, 1.0)


## Somebody on the benches collapses: CPR on the player's own floor.
func _heart_on_the_floor(ward: Ward, phone: FakeTableLink) -> void:
	var inside := ward.bedside
	var before := _where
	_where += ", a heart stops"
	var who: ShiftPatient
	for one in ward.shift.waiting():
		if ward.casualty.seat_of(one) >= 0 and ShiftSim.can_code(one):
			who = one
	if who == null:
		who = inside.patient
	var events: Array[Dictionary] = []
	ward.shift._arrest(who, false, "nobody", events)
	ward._on_shift_event(events[0])
	for frame in 200:
		if ward.view is CprView:
			break
		phone.take(false)
		ward.update(1.0 / 30.0)
	if not inside.kneeling:
		_note(_where, "nobody knelt on the floor")
	await _look_at_bed(ward, phone, 1.5)
	_audit()
	var chest := inside.global_transform.affine_inverse() * ward.cpr_spot.global_position
	await _walk_to(ward, phone, chest + Vector3(0, 0.95, 0.62), chest)
	await _look_at_bed(ward, phone, 0.5)
	_audit()
	inside.view.guard.stopped = "close"
	await _look_at_bed(ward, phone, 1.0)
	_audit()
	await _press_real(inside.keeper.card, "CarryOn")
	await _look_at_bed(ward, phone, 0.5)
	var shown := ""
	for frame in 9000:
		if ward.view == null or ward.view.result_open():
			break
		phone.take(false)
		_bot.step(ward.view, 1.0 / 30.0)
		ward.update(1.0 / 30.0)
		var now := _cpr_buttons(ward.view as CprView)
		if now != shown:
			shown = now
			await process_frame
			await process_frame
		elif frame % 15 == 14:
			await process_frame
			if _bot._last_down == Vector2.ZERO:
				_audit()
	await _settle()
	_audit()
	if ward.view == null or not ward.view.result_open():
		_note(_where, "the arrest never finished")
		return
	await _press_real(ward.view, "Done")
	await _look_at_bed(ward, phone, 8.0)
	_audit()
	if inside.kneeling or not inside.showing():
		_note(_where, "the bed didn't come back")
	_where = before


func _theatre_for(theatre: Theatre, seconds: float) -> void:
	for frame in int(seconds * 30.0):
		theatre.update(1.0 / 30.0)
		if frame % 10 == 0:
			await process_frame


## Settings, About, Safety: opened, read to the end and closed, by touch.
func _safety_page() -> void:
	_where = "the safety page"
	var panel := SettingsPanel.new()
	root.add_child(panel)
	await _settle()
	await panel.show_about()
	await _settle()
	_audit()
	await _press_real(panel.about_row, "Safety")
	await _settle()
	if panel.reader == null:
		_note(_where, "the Safety button didn't open it")
	else:
		_audit(panel.reader)
		await _real_tap(panel.reader.done_button.get_global_rect().get_center())
		await _settle()
		if panel.reader != null:
			_note(_where, "Done didn't close it")
	await _drop(panel)


## Lets a ward run, with a real frame now and then.
func _seconds(ward: Ward, seconds: float) -> void:
	for frame in int(seconds * 30.0):
		ward.update(1.0 / 30.0)
		if frame % 10 == 0:
			await process_frame


## A real press on the middle of a button.
func _press_real(inside: Node, button_name: String) -> void:
	for found in inside.find_children(button_name, "Button", true, false):
		var button := found as Button
		if button.is_visible_in_tree():
			await _real_tap(button.get_global_rect().get_center())
			await process_frame
			return
	_note(_where, "no button called %s" % button_name)


# --- Faints (1.27.0) ---------------------------------------------------------------

## A tired doctor faints on Ward 4 three ways, every tap a real one in the
## middle of the screen: tapped in time it sits down and passes; left alone
## it goes all the way, and a tap while coming round skips the waking; and
## once in casualty. The screen is checked through each stage: while the
## eyes go every button still works, and when the doctor is down the
## buttons step aside and come back after.
func _faints() -> void:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = 12
	doctor.created = true
	doctor.opening_seen = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	doctor.set_count(Life.BED_DAY, doctor.day)
	doctor.set_count(Life.BED, 24 * 60 + int(Life.rule("wake", 390)) - 120)
	doctor.set_count(Life.ATE, 0)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	var ward := Ward.new(doctor)
	root.add_child(ward)
	await process_frame
	var step := 1.0 / 30.0
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(TONES[Rank.INTERN]))
	var middle := Vector2(root.size) / 2.0
	for way: String in ["sat", "all the way"]:
		_where = "a faint on the ward, " + way
		Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(TONES[Rank.INTERN]))
		doctor.set_count("fall_day", -1)
		# Down the aisle, clear of the desk.
		ward.player.global_position = Vector3(-6.4, 0, 0.3)
		ward.settle_camera()
		ward._send("you", Vector3(-0.8, 0, 0.3), Ward.WALK_SPEED)
		if not ward.start_faint():
			_note(_where, "the faint never started (mode %s)" % ward.mode)
			continue
		var tapped := false
		var skipped := false
		var seen := {}
		for frame in int(90.0 / step):
			if ward.faint == null:
				break
			var stage := ward.faint.stage
			if way == "sat" and not tapped and stage == "warn" and ward.faint.clock >= 2.4:
				tapped = true
				await _real_tap(middle)
				if ward.faint == null or ward.faint.stage != "sit":
					_note(_where, "a tap in the middle of the screen didn't sit the doctor down")
			if way != "sat" and not skipped and stage == "eyes" and ward.faint.clock >= 2.0:
				skipped = true
				var before := ward.faint.clock
				await _real_tap(middle)
				if ward.faint == null or ward.faint.clock < Faint.EYES_SKIP - 0.01 or ward.faint.clock <= before:
					_note(_where, "a tap while coming round didn't skip the waking")
			if not seen.has(stage) or frame % 30 == 29:
				var first := not seen.has(stage)
				seen[stage] = true
				await _settle()
				_audit()
				if first and stage in ["out", "eyes", "lying"] and not ward.hud.is_talking():
					_note(_where, "the walking buttons stayed out while the doctor was down (%s)" % stage)
				if first and stage == "warn" and ward.hud.is_talking():
					_note(_where, "the buttons stepped aside before the doctor went down")
			ward.update(step)
		if ward.faint != null:
			_note(_where, "the faint never ended (stuck at %s)" % ward.faint.stage)
			continue
		await _settle()
		_audit()
		# What the fall sets off comes first, one card at a time and on screen
		# like any other: the family of a patient who died while the doctor was
		# down, or the ward's moment (Tom's chalk outline). Then the buttons.
		for opened in 6:
			var moment: MomentCard = ward.feelings.moment_card() if ward.feelings != null else null
			if ward.family_card() != null:
				ward.family_card().choose(str(Fates.TELLINGS[0]))
				await _settle()
				_audit()
				ward.family_card().done_button.pressed.emit()
			elif moment != null:
				var choices := moment.find_children("Choose_*", "Button", true, false)
				if choices.is_empty():
					_note(_where, "a moment card with nothing to choose")
					break
				(choices[0] as Button).pressed.emit()
				await _settle()
				_audit()
				moment.done_button.pressed.emit()
			else:
				break
			await _settle()
		var wanted: Array = ["warn", "sit"] if way == "sat" else ["warn", "out", "eyes", "lying", "rising", "after"]
		for stage: String in wanted:
			if not seen.has(stage):
				_note(_where, "never saw the %s stage" % stage)
		if ward.mode != "walk" or ward.hud.is_talking():
			_note(_where, "not back walking with the buttons back (%s%s)" % [ward.mode, ", the wall is open" if ward.wall != null else ""])
	# And in casualty, where the triage nurse comes over.
	_where = "a faint in casualty"
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(TONES[Rank.INTERN]))
	ward._walk_to_door()
	for frame in 900:
		if ward.place == "casualty" and ward.mode == "walk":
			break
		ward.update(step)
	ward.shift.collapse_at = -1
	ward.shift.special_at = -1
	ward._send("you", ward.player.global_position + Vector3(0, 0, -1.2), Ward.WALK_SPEED)
	doctor.set_count("fall_day", -1)
	if ward.place != "casualty" or not ward.start_faint():
		_note(_where, "never fainted in casualty (%s, %s)" % [ward.place, ward.mode])
	else:
		var seen := {}
		for frame in int(90.0 / step):
			if ward.faint == null:
				break
			var stage := ward.faint.stage
			if not seen.has(stage) or frame % 30 == 29:
				seen[stage] = true
				await _settle()
				_audit()
			if stage == "eyes" and str(ward._helper.get("id", "")) != "triage":
				_note(_where, "the triage nurse wasn't the one beside the doctor")
			ward.update(step)
		await _settle()
		_audit()
		if ward.faint != null or ward.mode != "walk":
			_note(_where, "not back walking in casualty (%s)" % ward.mode)
	await _drop(ward)


## A finger down and up at a point on the screen, with a frame for the
## screen to answer.
func _real_tap(at: Vector2) -> void:
	AutoPlayer.push_mouse(root, at, true)
	AutoPlayer.push_mouse(root, at, false)
	_bot.touches += 1
	await process_frame


## Frees a screen, then gives the audio thread a moment to let go of any
## sound it was playing (an applause still going when a run ends).
func _drop(node: Node) -> void:
	node.free()
	var until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < until:
		await process_frame


## Which of the CPR screen's buttons are showing, as one string.
func _cpr_buttons(view: CprView) -> String:
	if view == null:
		return ""
	var keys: Array[String] = []
	for key: String in view._buttons:
		if (view._buttons[key] as Control).visible:
			keys.append(key)
	return ",".join(keys)


# --- A career ---------------------------------------------------------------------

## The first screen with a career on it, by touch: New career only asks,
## keeping the career closes the card, and Continue goes on with it.
func _back_to_the_career() -> void:
	_main.show_title()
	_where = "title with a career"
	await _settle()
	_audit()
	var title := _main.screen as TitleScreen
	await _press_real(title, "NewCareer")
	await _settle()
	if title.leaving == null:
		_note(_where, "New career did not ask before leaving the career")
		return
	_where = "leaving a career"
	_audit(title.leaving)
	await _press_real(title.leaving, "Stay")
	await _settle()
	if _main.screen != title or title.leaving != null:
		_note(_where, "keeping the career did not close the card")
	# A career that was begun without a name is asked for one, and one from
	# an old version is asked about its name and who the doctor is.
	var unnamed := PlayerProfile.new()
	unnamed.name = ""
	unnamed.day = 3
	unnamed.opening_seen = true
	unnamed.claim_unnamed()
	var old := PlayerProfile.new()
	old.created = true
	old.name_checked = false
	old.gender = ""
	for career: PlayerProfile in [unnamed, old]:
		_where = "a career without a name" if career == unnamed else "an old career's name"
		var asked := NameScreen.new(career, true)
		root.add_child(asked)
		await _settle()
		_audit(asked)
		await _drop(asked)
	_where = "leaving a career"
	await _press_real(title, "Continue")
	await _settle()
	if _main.screen == title:
		_note(_where, "Continue did nothing")
		_main.show_hospital()


func _days(last_day: int) -> void:
	_clear()
	_main = Main.new()
	_main.store = SaveStore.new(_dir() + "save.json")
	_main.settings_path = _dir() + "settings.json"
	Legacy.path = _dir() + "legacy.json"
	root.add_child(_main)
	_where = "title"
	await _settle()
	_audit()
	(_main.screen as TitleScreen).new_career_pressed.emit()
	_where = "name"
	await _settle()
	_audit()
	var naming := _main.screen as NameScreen
	naming.name_field.text = "Meera Joshi"
	naming._on_name_changed(naming.name_field.text)
	naming._on_gender_picked("woman")
	naming._on_next()
	_where = "avatar"
	await _settle()
	_audit()
	(_main.screen as AvatarCreator)._on_done()
	_where = "opening"
	await _settle()
	_audit()
	(_main.screen as Opening).skip()
	await _back_to_the_career()
	var stuck := 0
	var evenings := 0
	while _main.profile.day <= last_day:
		for card in _main.find_children("*", "WelcomeCard", false, false):
			_where = "day %d welcome" % _main.profile.day
			await _settle()
			_audit()
			(card as WelcomeCard).close()
		var screen := _main.screen
		var day := _main.profile.day
		_where = "day %d %s" % [day, _name(screen)]
		await _settle()
		_audit()
		if screen is Lobby:
			var lobby := screen as Lobby
			for id: String in ["", "grace", "nair", "iyer"]:
				if _main.screen != lobby:
					break
				if not lobby.story.is_playing() and not id.is_empty():
					lobby._start_talk(id)
				for frame in 4000:
					if not lobby.story.is_playing():
						break
					if lobby.talk_ui.is_choosing():
						await _settle()
						_audit()
						lobby.story.choose(0)
					elif not lobby.story.is_busy():
						lobby.talk_ui.tap()
					lobby._process(1.0 / 30.0)
					if frame % 30 == 29:
						await process_frame
			for frame in 300:
				if _main.screen != lobby:
					break
				lobby._process(1.0 / 30.0)
				if frame % 30 == 29:
					await process_frame
					_audit()
		elif screen is SkillsLab:
			var lab := screen as SkillsLab
			if lab.drill.is_empty():
				Autoplay.talk_through(lab)
				for id: String in TrainingTask.IDS:
					_where = "day %d lab %s" % [day, id]
					if id == "iv":
						for frame in 150:
							lab.update(1.0 / 30.0)
						Autoplay.talk_through(lab)
						for frame in 60:
							lab.update(1.0 / 30.0)
					if Autoplay.go_to_task(lab, id):
						await _settle()
						_audit()
						if await _lab_task(lab):
							lab.view.done_pressed.emit()
					for frame in 15:
						lab.update(1.0 / 30.0)
				Autoplay.talk_through(lab)
				lab.go_home()
				for frame in 900:
					if _main.screen != lab:
						break
					lab.update(1.0 / 30.0)
			else:
				for frame in 150:
					if lab.drill_card != null:
						break
					lab.update(1.0 / 30.0)
				if lab.drill_card != null:
					await _settle()
					_audit()
					lab.drill_card.start_button.pressed.emit()
					if await _lab_task(lab):
						lab.view.done_pressed.emit()
		elif screen is WalkScreen:
			var walk := (screen as WalkScreen).walk
			for piece in 300:
				if _main.screen != screen or not is_instance_valid(walk) or walk.over:
					break
				Autoplay.walk_on(screen as WalkScreen, 0.5)
				await process_frame
				_audit()
				if is_instance_valid(walk) and walk.walk_button.visible and not walk.closing:
					var round_at := walk.walk_button.get_global_rect()
					if not AutoPlayer.safe_rect(walk.walk_button).encloses(round_at):
						_note(_where, "the walk button is off the screen's safe part")
		elif screen is Theatre:
			var theatre := screen as Theatre
			await _chunked(theatre, ["Ask Rohit", "Allergies", "Explain", "Be straight", "Hold firm"], 900.0)
		elif screen is Evening:
			evenings += 1
			await _evening(screen as Evening, evenings)
		elif screen is Ward:
			var ward := screen as Ward
			for frame in 30:
				await process_frame
			_audit()
			if ward.hud != null and ward.hud.phone_allowed():
				ward.hud.open_phone("chats")
				_where = "day %d phone" % day
				await _settle()
				# The phone is modal: its shade dims the walking HUD on purpose
				# (a tap there puts the phone away), so only the phone's own
				# buttons and lists must be reachable while it's up.
				_audit(ward.hud.phone_panel())
				await _files(ward)
				ward.hud.close_phone()
				await _settle()
			_where = "day %d ward" % day
			var tones: Array = TONES.get(_main.profile.rank(), TONES[Rank.HEAD_OF_DEPARTMENT])
			await _chunked(ward, tones, 1800.0)
		elif screen is EndingScreen:
			# The career ended on Day 28 (the page was audited above): that is
			# as far as this career goes.
			break
		else:
			for frame in 30:
				await process_frame
		if _main.screen == screen and _main.profile.day == day:
			stuck += 1
			if stuck >= 3:
				_note(_where, "stuck")
				break
		else:
			stuck = 0
	print("  days: played to day %d" % _main.profile.day)
	_main.queue_free()
	await process_frame
	_clear()


## Evenings take turns: the party when there is one, else cricket when it's
## on, else the canteen, the hostel and a call home, or bed. The screen is checked every two seconds.
## The Files app with real taps: a folder, an answer, and back.
func _files(ward: Ward) -> void:
	var waiting := CaseFiles.unread(_main.profile)
	if waiting.is_empty():
		return
	var at := _where
	_where = at.replace("phone", "files")
	var phone := ward.hud.phone_panel()
	var id := str(waiting[0]["id"])
	phone.open_app("files")
	await _settle()
	_audit(phone)
	await _real_tap((phone.find_child("File_" + id, true, false) as Control).get_global_rect().get_center())
	await _settle()
	if phone.page != "file" or phone.page_arg != id:
		_note(_where, "a tap on the folder didn't open it")
	else:
		_audit(phone)
		await _real_tap((phone.find_child("Answer1", true, false) as Control).get_global_rect().get_center())
		await _settle()
		if not CaseFiles.is_read(_main.profile, id):
			_note(_where, "a tap on an answer did nothing")
		_audit(phone)
	_where = at


func _evening(evening: Evening, count: int) -> void:
	var plan: Array = [["canteen", "bed"], ["hostel", "call", "bed"], ["hostel", "eat", "study", "bed"]][count % 3]
	if evening.available("party"):
		plan = ["party", "bed"]
	elif evening.available("cricket"):
		plan = ["cricket", "bed"]
	# Somebody waiting tonight (AfterHours) plays first, checked as it goes.
	_where = "day %d evening after hours" % _main.profile.day
	for chunk in 400:
		if _main.screen != evening or evening.phase == "menu":
			break
		Autoplay.until(evening, func() -> bool: return _main.screen != evening or evening.phase == "menu", 0, 0.7, 2.0)
		await process_frame
		await process_frame
		_audit()
	for id: String in plan:
		if _main.screen != evening:
			return
		Autoplay.until(evening, func() -> bool: return _main.screen != evening or evening.phase == "menu", 0, 0.7, 120.0)
		if evening.phase != "menu":
			continue
		_where = "day %d evening menu" % _main.profile.day
		await _settle()
		_audit()
		evening.choose(id)
		_where = "day %d evening %s" % [_main.profile.day, id]
		for chunk in 300:
			if _main.screen != evening or evening.phase == "menu":
				break
			Autoplay.until(evening, func() -> bool: return _main.screen != evening or evening.phase == "menu", 0, 0.7, 2.0)
			await process_frame
			await process_frame
			_audit()


## Each device keeps its own saves, so several can run side by side.
func _dir() -> String:
	return DIR + _device + "/"


func _clear() -> void:
	DirAccess.make_dir_recursive_absolute(_dir())
	for file in DirAccess.get_files_at(_dir()):
		DirAccess.remove_absolute(_dir() + file)


func _name(node: Node) -> String:
	if node == null:
		return "none"
	var script := node.get_script() as Script
	return str(script.get_global_name()) if script != null else node.get_class()


func _report(name: String, seconds: float) -> bool:
	var size: Vector2 = root.get_visible_rect().size
	print("\n== %s (%dx%d screen, canvas %dx%d, insets %s) in %.0f s, %d real touches, %d button checks ==" % [name,
		DEVICES[name]["size"].x, DEVICES[name]["size"].y, int(size.x), int(size.y), str(UiKit.inset_override), seconds,
		_bot.touches, _checks])
	if _problems.is_empty():
		print("PASS %s" % name)
		return false
	var keys := _problems.keys()
	keys.sort()
	for key: String in keys:
		var entry: Dictionary = _problems[key]
		print("  %s: %s (x%d)" % [entry["where"], entry["text"], entry["count"]])
	print("FAIL %s: %d problems" % [name, keys.size()])
	return true

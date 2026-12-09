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
## no porter, an easy corridor and a busy one) and days (a career played from the title
## to day DAYS, 30 if left out, evenings and parties included). Ends with
## PASS, or FAIL and every problem with where it happened.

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
	var parts := (str(args[1]) if args.size() > 1 else "ops,lab,codes,runs,days").split(",")
	var days := int(args[2]) if args.size() > 2 else 30
	Speech.enabled = false
	TouchScroll.watch(self)
	WardFeelings.hold = false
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
		if "runs" in parts:
			for day: int in [12, 30]:
				await _runs(day)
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


func _audit(_view: Node = null) -> void:
	_checks += 1
	for problem: String in AutoPlayer.audit_buttons(root):
		_note(_where, problem)
	for problem: String in AutoPlayer.audit_scrolls(root):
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
	var picker := Ward.pick_tones(tones)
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
		screen.play_until(pause, Callable(), _bot, 0.5)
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
		if lab.play_task(Callable(), 0.5, _bot):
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
			theatre.skip_to("operation", [], 90)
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
	lab.talk_through()
	for id: String in TrainingTask.IDS:
		_where = "lab " + id
		if id == "iv":
			# The IV station opens after a word from Grace.
			for frame in 150:
				lab.update(1.0 / 30.0)
			lab.talk_through()
			for frame in 60:
				lab.update(1.0 / 30.0)
		if not lab.go_to_task(id):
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
	ward.play_until(func() -> bool: return ward.mode == "walk", Ward.pick_tones(TONES[Rank.INTERN]))
	ward._walk_to_door()
	for frame in 900:
		if ward.place == "casualty":
			break
		ward.update(step)
	ward.shift.collapse_at = -1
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
		for frame in 30:
			ward.update(step)
		if ward.family_card() != null:
			ward.family_card().choose(str(Fates.TELLINGS[0]))
			await _settle()
			_audit()
			ward.family_card().done_button.pressed.emit()
		for frame in 30:
			ward.update(step)
	ward.free()
	await process_frame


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
	ward.play_until(func() -> bool: return ward.mode == "walk", Ward.pick_tones(tones))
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

func _days(last_day: int) -> void:
	_clear()
	_main = Main.new()
	_main.store = SaveStore.new(_dir() + "save.json")
	_main.settings_path = _dir() + "settings.json"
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
				lab.talk_through()
				for id: String in TrainingTask.IDS:
					_where = "day %d lab %s" % [day, id]
					if id == "iv":
						for frame in 150:
							lab.update(1.0 / 30.0)
						lab.talk_through()
						for frame in 60:
							lab.update(1.0 / 30.0)
					if lab.go_to_task(id):
						await _settle()
						_audit()
						if await _lab_task(lab):
							lab.view.done_pressed.emit()
					for frame in 15:
						lab.update(1.0 / 30.0)
				lab.talk_through()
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
				_audit()
				ward.hud.close_phone()
				await _settle()
			_where = "day %d ward" % day
			var tones: Array = TONES.get(_main.profile.rank(), TONES[Rank.HEAD_OF_DEPARTMENT])
			await _chunked(ward, tones, 1800.0)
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
	_main.queue_free()
	await process_frame
	_clear()


## Evenings take turns: the party when there is one, else the canteen, the
## hostel and a call home, or bed. The screen is checked every two seconds.
func _evening(evening: Evening, count: int) -> void:
	var plan: Array = [["canteen", "bed"], ["hostel", "call", "bed"], ["hostel", "eat", "study", "bed"]][count % 3]
	if evening.available("party"):
		plan = ["party", "bed"]
	# Somebody waiting tonight (AfterHours) plays first, checked as it goes.
	_where = "day %d evening after hours" % _main.profile.day
	for chunk in 400:
		if _main.screen != evening or evening.phase == "menu":
			break
		evening.play_until(func() -> bool: return _main.screen != evening or evening.phase == "menu", 0, 0.7, 2.0)
		await process_frame
		await process_frame
		_audit()
	for id: String in plan:
		if _main.screen != evening:
			return
		evening.play_until(func() -> bool: return _main.screen != evening or evening.phase == "menu", 0, 0.7, 120.0)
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
			evening.play_until(func() -> bool: return _main.screen != evening or evening.phase == "menu", 0, 0.7, 2.0)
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

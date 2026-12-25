extends SceneTree
## A whole career played the way one kind of player would, with a record of
## every day: what took the time (talk, tasks, walking, cards), every choice
## offered and the one picked, every message that popped up, what arrived on
## the phone, what the evening offered and what was done, and what changed
## (counts, story flags, trust, experience). For reading how the game feels
## from Day 1 into the endless days, and which parts of it ever come back.
##
##   godot --headless --path . -s res://tools/playthrough.gd -- PERSONA DAYS OUT.json
##
## PERSONA picks the answers: "good" (the tests' careful doctor), "first"
## (always the first reply, a quiet evening), "last" (always the last reply,
## every party), "random" (anything, seeded).

const Runner := preload("res://tests/run_tests.gd")
const Soak := preload("res://tools/soak.gd")
const DIR := "user://playthrough/"

var _persona := "good"
var _days := 40
var _out := "/tmp/playthrough.json"
var _main: Main
var _rng := RandomNumberGenerator.new()
var _record: Array = []
var _today := {}
var _before := {}
var _errors: Runner.ErrorCatcher
var _last_toast := ""
var _evenings := 0
var _heard_seen := 0
var _beat_seen := -2
var _seen_this_beat := 0
var _quota := 0
var _card_frames := 0
var _wait_frames := 0
## Casualty patient id -> whether this player gets them right.
var _right := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_persona = args[0]
	if args.size() > 1:
		_days = int(args[1])
	if args.size() > 2:
		_out = args[2]
	_rng.seed = hash(_persona)
	Speech.noting = true
	_run.call_deferred()


func _run() -> void:
	_clear()
	_errors = Runner.ErrorCatcher.new()
	OS.add_logger(_errors)
	VoiceBank.warm()
	_main = Main.new()
	var tag := _out.get_file().get_basename()
	_main.store = SaveStore.new(DIR + "save_%s.json" % tag)
	_main.settings_path = DIR + "settings_%s.json" % tag
	Legacy.path = DIR + "legacy_%s.json" % tag
	root.add_child(_main)
	await process_frame
	_new_career()
	_begin_day()
	var stuck := 0
	var started := Time.get_ticks_msec()
	while _main.profile.day <= _days and (Time.get_ticks_msec() - started) < 50 * 60000:
		_close_cards()
		var screen := _main.screen
		var day := _main.profile.day
		await _play(screen)
		# Let the screens that were swapped out go (queue_free waits for a frame).
		for frame in 2:
			await process_frame
		if _main.profile.day != day:
			_end_day(day)
			_begin_day()
		if _main.screen is EndingScreen:
			break
		if _main.screen == screen and _main.profile.day == day:
			stuck += 1
			if stuck >= 4:
				_today["stuck"] = _name(screen)
				break
		else:
			stuck = 0
	_end_day(_main.profile.day)
	OS.remove_logger(_errors)
	var errors := _errors.take()
	_write(errors)
	print("%s: %d days, %d errors" % [_persona, _record.size(), errors.size()])
	_main.queue_free()
	await process_frame
	quit(0)


func _write(errors: Array = []) -> void:
	var file := FileAccess.open(_out, FileAccess.WRITE)
	file.store_string(JSON.stringify({"persona": _persona, "name": _main.profile.name, "gender": _main.profile.gender,
		"errors": errors.slice(0, 20), "days": _record, "diary": _main.profile.diary,
		"nickname": Nickname.current(_main.profile), "grief": _main.profile.count(Life.GRIEF)}, "\t"))
	file.close()


func _new_career() -> void:
	(_main.screen as TitleScreen).new_career_pressed.emit()
	var naming := _main.screen as NameScreen
	var looks := {"good": ["Meera Joshi", "woman"], "first": ["Arjun Mehta", "man"], "last": ["Kavya Nair", "woman"],
		"random": ["Rohan Desai", "man"], "owl": ["Ishaan Rao", "man"]}
	var who: Array = looks.get(_persona, looks["good"])
	naming.name_field.text = str(who[0])
	naming._on_name_changed(naming.name_field.text)
	naming._on_gender_picked(str(who[1]))
	naming._on_next()
	(_main.screen as AvatarCreator)._pick("hair_style", 3)
	(_main.screen as AvatarCreator)._on_done()
	(_main.screen as Opening).skip()


# --- The day's record ------------------------------------------------------------------

func _begin_day() -> void:
	var profile := _main.profile
	Speech.heard.clear()
	_today = {"day": profile.day, "rank": Rank.title(profile.rank()), "screens": [], "time": {}, "talks": {},
		"choices": [], "toasts": [], "evening": {}, "tasks": [], "moments": [], "families": [], "casualty": [], "stuck_cards": []}
	_before = {"counters": profile.counters.duplicate(true), "flags": profile.flags.duplicate(true),
		"trust": profile.relationships.duplicate(true), "xp": profile.total_xp}
	_heard_seen = 0


func _end_day(day: int) -> void:
	if _today.is_empty() or int(_today["day"]) != day:
		return
	var profile := _main.profile
	var counters := {}
	for key: String in profile.counters:
		var was := int(_before["counters"].get(key, 0))
		if int(profile.counters[key]) != was:
			counters[key] = int(profile.counters[key]) - was
	var flags_added: Array = []
	for key: String in profile.flags:
		if bool(profile.flags[key]) and not bool(_before["flags"].get(key, false)):
			flags_added.append(key)
	var trust := {}
	for key: String in profile.relationships:
		var was := int(_before["trust"].get(key, 50))
		if int(profile.relationships[key]) != was:
			trust[key] = [int(profile.relationships[key]) - was, int(profile.relationships[key])]
	var phone: Array = []
	for item: Dictionary in PhoneBook.items(profile):
		if int(item.get("day", 0)) != day or str(item.get("from", "")) == "you":
			continue
		phone.append({"kind": item["kind"], "chat": item.get("chat", ""), "from": item.get("from", ""),
			"text": str(item.get("text", "")).left(160), "replies": (item.get("reply", []) as Array).size(),
			"day": item.get("day", 0)})
	_today["counters"] = counters
	_today["flags_added"] = flags_added
	_today["trust"] = trust
	_today["xp"] = profile.total_xp - int(_before["xp"])
	_today["phone"] = phone
	_today["lines"] = Speech.heard.keys()
	_today["aloud"] = Speech.heard.keys().filter(func(line: String) -> bool: return Speech.heard[line])
	_today["minutes_end"] = profile.minutes
	_today["rank_end"] = Rank.title(profile.rank())
	_record.append(_today)
	_today = {}
	var memory := OS.get_static_memory_usage() / 1048576.0
	print("day %d done (%s) %.0f MB, %d nodes" % [day, _persona, memory, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	if day % 5 == 0:
		_write()


func _add_time(category: String, seconds: float) -> void:
	var time: Dictionary = _today.get("time", {})
	time[category] = float(time.get(category, 0.0)) + seconds


func _note_screen(screen: Node) -> void:
	var screens: Array = _today.get("screens", [])
	var name := _name(screen)
	if screens.is_empty() or screens[-1] != name:
		screens.append(name)


# --- Answers --------------------------------------------------------------------------

## The reply this kind of player picks, noted with what was offered.
func _pick(offered: Array, where: String, talk: String) -> int:
	var index := 0
	match _persona:
		"good":
			var tones: Array = Soak.TONES.get(_main.profile.rank(), Soak.TONES[Rank.HEAD_OF_DEPARTMENT])
			index = int(Autoplay.pick_tones(tones).call(offered))
		"first":
			index = 0
		"last":
			index = offered.size() - 1
		_:
			index = _rng.randi_range(0, maxi(0, offered.size() - 1))
	var tones_offered: Array = []
	for option: Dictionary in offered:
		tones_offered.append(str(option.get("tone", "")))
	var picked: Dictionary = offered[index] if index < offered.size() else {}
	(_today["choices"] as Array).append({"where": where, "talk": talk, "offered": tones_offered, "pick": index,
		"flag": str(picked.get("flag", "")), "trust": picked.get("trust", {}), "text": str(picked.get("text", "")).left(120)})
	return index


func _picker(where: String, talk: Callable) -> Callable:
	return func(offered: Array) -> int: return _pick(offered, where, str(talk.call()))


func _option(count: int) -> int:
	match _persona:
		"first", "good":
			return 0
		"last":
			return count - 1
	return _rng.randi_range(0, maxi(0, count - 1))


# --- Playing --------------------------------------------------------------------------

func _play(screen: Node) -> void:
	_note_screen(screen)
	var started := Time.get_ticks_msec()
	if screen is Lobby:
		var lobby := screen as Lobby
		for id: String in ["", "grace", "nair", "iyer"]:
			_lobby_talk(lobby, id)
		for frame in 300:
			if _main.screen != lobby:
				break
			lobby._process(1.0 / 30.0)
			_add_time("lobby_walk", 1.0 / 30.0)
	elif screen is SkillsLab:
		var lab := screen as SkillsLab
		if lab.drill.is_empty():
			_training_day(lab)
		else:
			_drill(lab)
	elif screen is Theatre:
		var theatre := screen as Theatre
		var frames := [0]
		Autoplay.until(theatre, func() -> bool:
			frames[0] += 1
			return _main.screen != theatre,
			_picker("theatre", func() -> String: return "day3"), AutoPlayer.new(), 900.0)
		_add_time("theatre_day", frames[0] / 30.0)
	elif screen is Evening:
		await _evening(screen as Evening)
	elif screen is WalkScreen:
		Autoplay.walk_on(screen as WalkScreen)
	elif screen is Ward:
		_ward_day(screen as Ward)
	elif screen is EndingScreen:
		_today["ending"] = Endings.chosen(_main.profile)
	else:
		for frame in 30:
			await process_frame
	_add_time("wall_ms_" + _name(screen), Time.get_ticks_msec() - started)


func _lobby_talk(lobby: Lobby, id: String) -> void:
	if not lobby.story.is_playing() and not id.is_empty():
		lobby._start_talk(id)
	for frame in 4000:
		if not lobby.story.is_playing():
			return
		if lobby.talk_ui.is_choosing():
			lobby.story.choose(_pick(lobby.story.runner.offered(), "lobby", id if not id.is_empty() else "arrival"))
		elif not lobby.story.is_busy():
			lobby.talk_ui.tap()
		lobby._process(1.0 / 30.0)
		_add_time("talk", 1.0 / 30.0)
		_add_talk("lobby:" + (id if not id.is_empty() else "arrival"), 1.0 / 30.0)


func _training_day(lab: SkillsLab) -> void:
	Autoplay.talk_through(lab)
	for id: String in TrainingTask.IDS:
		if id == "iv":
			for frame in 150:
				lab.update(1.0 / 30.0)
			Autoplay.talk_through(lab)
			for frame in 60:
				lab.update(1.0 / 30.0)
		if Autoplay.go_to_task(lab, id) and Autoplay.play_task(lab):
			(_today["tasks"] as Array).append({"task": id, "where": "lab"})
			lab.view.done_pressed.emit()
		for frame in 15:
			lab.update(1.0 / 30.0)
	for frame in 150:
		lab.update(1.0 / 30.0)
	Autoplay.talk_through(lab)
	lab.go_home()
	for frame in 900:
		if _main.screen != lab:
			break
		lab.update(1.0 / 30.0)


func _drill(lab: SkillsLab) -> void:
	for frame in 150:
		if lab.drill_card != null:
			break
		lab.update(1.0 / 30.0)
	if lab.drill_card == null:
		return
	var skip := (_persona == "last") or (_persona == "random" and _rng.randf() < 0.5) \
		or (_persona == "good" and _main.profile.day % 3 == 0)
	(_today["tasks"] as Array).append({"task": "drill:" + lab.drill, "where": "drill", "skipped": skip})
	if skip:
		lab.drill_card.skip_button.pressed.emit()
		return
	lab.drill_card.start_button.pressed.emit()
	Autoplay.play_task(lab)
	lab.view.done_pressed.emit()


## The evening, row by row as this kind of player would pick them.
func _evening(evening: Evening) -> void:
	_evenings += 1
	var offered_log: Array = []
	var did: Array = []
	for turn in 12:
		if _main.screen != evening:
			break
		_evening_until_menu(evening)
		if _main.screen != evening or evening.phase != "menu":
			continue
		var rows: Array = []
		for id: String in ["party", "cricket", "canteen", "radio", "hostel", "call", "eat", "study", "scroll"]:
			if evening.available(id):
				rows.append(id)
		offered_log.append(rows)
		var pick := _evening_pick(rows, did)
		did.append(pick)
		evening.choose(pick)
		_evening_until_menu(evening)
		if pick == "bed":
			break
	_today["evening"] = {"offered": offered_log, "did": did}


func _evening_pick(rows: Array, did: Array) -> String:
	match _persona:
		"good":
			var plan: Array = [["bed"], ["canteen", "bed"], ["hostel", "call", "bed"], ["hostel", "eat", "study", "bed"]][_evenings % 4]
			if "party" in rows:
				plan = ["party", "bed"]
			elif "cricket" in rows:
				plan = ["cricket", "bed"]
			for id: String in plan:
				if id == "bed" or id in rows:
					return id
			return "bed"
		"first":
			for id: String in ["hostel", "eat", "study", "call"]:
				if id in rows:
					return id
			return "bed"
		"owl":
			for id: String in ["party", "cricket", "canteen", "radio", "hostel", "call", "study", "scroll"]:
				if id in rows:
					return id
			return "bed"
		"last":
			if did.size() >= 4:
				return "bed"
			for id: String in ["party", "cricket", "canteen", "radio", "scroll", "hostel"]:
				if id in rows:
					return id
			return "bed"
	if did.size() >= 4 or rows.is_empty() or _rng.randf() < 0.2:
		return "bed"
	return str(rows[_rng.randi_range(0, rows.size() - 1)])


func _evening_until_menu(evening: Evening) -> void:
	var step := 1.0 / 30.0
	var reading := evening.ui.auto_advance
	evening.ui.auto_advance = 0.0
	for frame in int(900.0 / step):
		if _main.screen == evening and evening.eyes != null:
			Autoplay.look(evening.eyes, _option(4))
			evening.update(step)
			_add_time("own_eyes", step)
			continue
		if _main.screen != evening or evening.phase == "menu" or evening.phase == "done":
			break
		if evening.ui.is_choosing():
			evening.story.choose(_pick(evening.story.runner.offered(), "evening", evening.where))
		elif evening.game != null:
			Autoplay.game_step(evening.game, 0.7)
		elif evening.phase == "card":
			evening.overlay.skip_end_card()
		evening.update(step)
		_add_time("evening_" + (evening.phase if not evening.phase.is_empty() else "x"), step)
	if is_instance_valid(evening):
		evening.ui.auto_advance = reading


## A day on the ward, frame by frame, noting what each frame was spent on.
func _ward_day(ward: Ward) -> void:
	var step := 1.0 / 30.0
	var bot := AutoPlayer.new()
	var picker := _picker("ward", func() -> String: return _talk_key(ward))
	var last_view: TrainingView = null
	var last_family: FamilyCard = null
	var last_card: MomentCard = null
	for frame in int(1800.0 / step):
		if _main.screen != ward:
			break
		var category := _category(ward)
		_add_time(category, step)
		if category == "talk":
			_add_talk(_talk_key(ward), step)
		else:
			_heard_seen = Speech.heard.size()
		if ward.view != null and ward.view != last_view:
			last_view = ward.view
			(_today["tasks"] as Array).append({"task": _name(ward.view), "where": ward.place, "at": ward.profile.minutes})
		if ward.hud != null:
			var toast := str(ward.hud._toast_label.text)
			if ward.hud._toast.visible and toast != _last_toast and not toast.is_empty():
				(_today["toasts"] as Array).append(toast)
			_last_toast = toast if ward.hud._toast.visible else ""
		if ward.eyes != null:
			Autoplay.look(ward.eyes, _option(4))
		elif ward.story.is_playing():
			if ward.talk_ui.is_choosing():
				ward.story.choose(int(picker.call(ward.story.runner.offered())))
			elif not ward.story.is_busy():
				ward.talk_ui.tap()
		elif ward.view != null:
			if ward.view.result_open():
				ward.view.done_pressed.emit()
			else:
				bot.step(ward.view, step)
		elif ward.family != null:
			if ward.family != last_family:
				last_family = ward.family
			if ward.family.telling.is_empty():
				var telling := str(Fates.TELLINGS[_option(Fates.TELLINGS.size())])
				(_today["families"] as Array).append(telling)
				ward.family.choose(telling)
			else:
				ward.family.done_button.pressed.emit()
		elif ward.feelings != null and ward.feelings.card != null:
			var card := ward.feelings.card
			var options: Array = card.entry.get("choices", [])
			if card != last_card:
				last_card = card
				(_today["moments"] as Array).append({"id": str(card.entry.get("id", "")), "choices": options.size(),
					"text": str(card.entry.get("text", card.entry.get("title", ""))).left(120)})
			if card.choice.is_empty() and not options.is_empty():
				card.choose(str((options[_option(options.size())] as Dictionary).get("id", "")))
			else:
				card.done_button.pressed.emit()
		elif ward.mode == "patient":
			_casualty_card(ward)
		elif ward.mode == "walk" and ward.place == "casualty":
			if ward.heading.is_empty() and not _casualty_walk(ward):
				ward.leave_casualty()
		elif ward.mode == "walk" and not ward._go_place().is_empty():
			if ward.beat_index != _beat_seen:
				_beat_seen = ward.beat_index
				_seen_this_beat = 0
				_quota = _casualty_quota()
			if ward.shift != null and _seen_this_beat < _quota and _casualty_waiting(ward) != null:
				ward.enter_casualty()
			else:
				ward.go_to(ward._go_place())
		ward.update(step)


# --- Casualty, as a player works it ---------------------------------------------------

## How many casualty patients this kind of player sees before answering
## the story's next page: the careful doctor clears the reds, the
## story-first one looks in once, the casualty lover sees everyone.
func _casualty_quota() -> int:
	match _persona:
		"good":
			return 2
		"first":
			return 1
		"last":
			return 4
	return _rng.randi_range(0, 3)


## The sickest patient to see now: in a cubicle with nothing pending, or
## waiting while a cubicle is free. Null if there's nobody.
func _casualty_waiting(ward: Ward) -> ShiftPatient:
	var best: ShiftPatient = null
	var free_cubicle := false
	for cubicle in CasualtyRoom.CUBICLE_X.size():
		if ward.shift.in_cubicle(cubicle) == null:
			free_cubicle = true
	for patient in ward.shift.patients:
		if not patient.is_here() or patient.decided():
			continue
		if patient.state == "seeing" and not patient.pending_tests().is_empty():
			continue
		if patient.state == "waiting" and not free_cubicle:
			continue
		if patient.state not in ["waiting", "seeing"]:
			continue
		if best == null or patient.severity > best.severity:
			best = patient
	return best


func _results_due(ward: Ward) -> bool:
	for patient in ward.shift.patients:
		if patient.state == "seeing" and patient.is_here() and not patient.decided() \
				and not patient.pending_tests().is_empty():
			return true
	return false


## Walks to the next patient; false when there's nobody to see (or enough
## have been seen for now). Waits about (the clock runs) for results due.
func _casualty_walk(ward: Ward) -> bool:
	if _seen_this_beat >= _quota and not ward._go_place().is_empty():
		return false
	var patient := _casualty_waiting(ward)
	if patient != null and ward.see_patient(patient):
		_wait_frames = 0
		return true
	# Wait for results while the clock runs (not once the shift's over, when
	# it stops), and not for ever.
	_wait_frames += 1
	if ward.profile.minutes >= ShiftDay.end_minute(ward.night) or _wait_frames > 900:
		_wait_frames = 0
		return false
	return _results_due(ward)


## The card: corrects a read-back, deals with the lab's call, asks every
## question, examines, sends the key tests and decides when they're back.
func _casualty_card(ward: Ward) -> void:
	var patient := ward.seeing
	_card_frames += 1
	if _card_frames == 600:
		var state := "patient %s state %s decided %s done %s readback %s alert %s pending %s asked %s examined %s" % [
			patient.id if patient != null else -1, patient.state if patient != null else "", patient.decided() if patient != null else false,
			ward.panel.done_button.visible if ward.panel != null else false, ward.shift.readbacks.keys(),
			patient.alert if patient != null else {}, patient.pending_tests() if patient != null else [],
			patient.asked if patient != null else [], patient.examined if patient != null else false]
		print("card stuck: " + state)
		(_today["stuck_cards"] as Array).append(state)
		ward._on_panel("done", "")
		return
	if ward.panel == null or patient == null:
		ward._close_panel()
		ward.mode = "walk"
		return
	if ward.shift.readbacks.has(patient.id):
		if not _right.has(patient.id):
			_right[patient.id] = true
		ward._on_panel("readback", "correct" if bool(_right[patient.id]) else "wrong")
		return
	if patient.decided():
		if ward.panel.done_button.visible:
			ward._on_panel("done", "")
			_card_frames = 0
			_seen_this_beat += 1
			(_today["casualty"] as Array).append({"right": bool(_right.get(patient.id, true)),
				"severity": patient.severity, "condition": str(patient.condition.get("id", patient.condition.get("name", "")))})
		return
	if not _right.has(patient.id):
		var skill: float = {"good": 0.92, "first": 0.82, "last": 0.65}.get(_persona, 0.75)
		_right[patient.id] = _rng.randf() < skill
	var right := bool(_right[patient.id])
	if ward.shift.readbacks.has(patient.id):
		ward._on_panel("readback", "correct" if right else "wrong")
		return
	if patient.alert_open():
		ward._on_panel("repeat" if right and not str(patient.alert.get("error", "")).is_empty() else "treat_alert", "")
		return
	for question: String in ShiftPatient.QUESTIONS:
		if not patient.asked.has(question):
			ward._on_panel("ask", question)
			return
	if not patient.examined:
		ward._on_panel("exam", "")
		return
	for test: String in patient.condition.get("key", []):
		if not patient.ordered.has(test):
			ward._on_panel("order", test)
			return
	if patient.pending_tests().is_empty():
		ward._on_panel("decide", str(ShiftBot.position_of(patient, right)))
	else:
		# The clock stands still while the card is open: put it down and
		# see someone else while the lab works.
		ward._on_panel("close", "")
		_card_frames = 0


func _category(ward: Ward) -> String:
	if ward.eyes != null:
		return "own_eyes"
	if ward.story.is_playing():
		return "talk"
	if ward.view != null:
		return "task"
	if ward.family != null:
		return "family_card"
	if ward.feelings != null and ward.feelings.card != null:
		return "moment_card"
	if ward.mode == "patient":
		return "patient_card"
	if ward.faint != null and ward.faint.stage != "":
		return "faint"
	if ward.mode in ["walk", "approach"]:
		return "walk_" + ward.place
	return "other_" + ward.mode


func _talk_key(ward: Ward) -> String:
	if not ward.conversation.is_empty():
		return ward.conversation
	var current := ward.beat()
	return "beat:" + str(current.get("id", current.get("talk", current.get("scene", "?"))))


func _add_talk(key: String, seconds: float) -> void:
	var talks: Dictionary = _today.get("talks", {})
	var entry: Dictionary = talks.get(key, {"seconds": 0.0, "lines": []})
	entry["seconds"] = float(entry["seconds"]) + seconds
	if Speech.heard.size() > _heard_seen:
		(entry["lines"] as Array).append_array(Speech.heard.keys().slice(_heard_seen))
		_heard_seen = Speech.heard.size()
	talks[key] = entry


func _close_cards() -> void:
	for card in _main.find_children("*", "WelcomeCard", false, false):
		(card as WelcomeCard).close()
	for ask in _main.find_children("*", "ReminderAsk", false, false):
		if ask.has_signal("answered"):
			ask.answered.emit(false)


func _name(node: Node) -> String:
	if node == null:
		return "none"
	var script := node.get_script() as Script
	return str(script.get_global_name()) if script != null else node.get_class()


func _clear() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		if file.contains(_out.get_file().get_basename()):
			DirAccess.remove_absolute(DIR + file)

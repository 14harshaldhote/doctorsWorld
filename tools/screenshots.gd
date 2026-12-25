extends SceneTree
## Renders the store-style screenshots of every screen and story moment.
##
##   godot --path . --resolution 1688x780 -s res://tools/screenshots.gd -- shots iphone
##
## The first argument is the output folder, the second a prefix for the file
## names (for example the device), and an optional third limits the run to
## shots whose name contains it (or any of a comma-separated list).

const FRAMES_TO_SETTLE := 10


## A phone that has allowed reminders, for the reminder shots.
class ShotPhone extends ReminderBackend:
	func supported() -> bool:
		return true

	func status() -> String:
		return "granted"

	func send(_payload: String) -> void:
		pass

var _out := "shots"
var _prefix := "shot"
var _only := ""


func _initialize() -> void:
	# The same pictures at any hour (Triggered notices a player up at three).
	Triggered.hour_override = 12
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_prefix = args[1]
	if args.size() > 2:
		_only = args[2]
	# The safe area of an iPhone with a notch (or an iPad's home bar), in
	# landscape, so the shots match the devices.
	UiKit.inset_override = Vector3(UiKit.px(47), 0, UiKit.px(21)) if _prefix.begins_with("iphone") \
		else Vector3(0, 0, UiKit.px(20))
	DirAccess.make_dir_recursive_absolute(_out)
	# Lists follow a finger the way they do in the game.
	TouchScroll.watch(self)
	# The shots are taken on story time, without waiting for voices.
	Speech.enabled = false
	# And line by line: with quick talk on, one tap leaves a line before it
	# is written out, and a shot waiting for it never comes.
	GameSettings.current.quick_talk = false
	# Nothing of the director's comes round by itself except where a shot
	# asks for it (stage 26's own shots).
	WardFeelings.hold = true
	WardTalk.hold = true
	OwnEyes.hold = true
	_run.call_deferred()


func _run() -> void:
	var doctor := sample_profile()
	await _shot("01-title", TitleScreen.new(doctor))
	await _shot("02-name", NameScreen.new(doctor))
	# A career from before 1.18.1 whose name kept half the sample one.
	var old_save := sample_profile()
	old_save.name = "Neha Verma"
	old_save.created = true
	old_save.name_checked = false
	await _shot("02b-name-check", NameScreen.new(old_save, true))
	for tab_name in AvatarCreator.TABS:
		var creator := AvatarCreator.new(doctor)
		await _shot("03-creator-%s" % tab_name.to_lower(), creator, func() -> void:
			creator.show_tab(tab_name)
			if tab_name == "Face":
				creator.rig.set_mood(AvatarConfig.Mood.HAPPY)
			creator.settle_camera())
	await _shot("04-avatar-range", AvatarSheet.new())
	var lobby := Lobby.new(sample_profile_at_work())
	await _shot("05-lobby", lobby, func() -> void: lobby.stage_for_screenshot("walk"))
	var talking := Lobby.new(sample_profile_at_work())
	await _shot("06-lobby-talk", talking, func() -> void: talking.stage_for_screenshot("talk"))
	await _opening_shot("07-opening-graduation", func(o: Opening) -> bool:
		return o.set_name == "graduation" and o.ui.line_text().begins_with("Congratulations") and not o.ui.is_typing())
	await _opening_shot("08-opening-family", func(o: Opening) -> bool:
		return o.set_name == "graduation" and o.ui.line_text().begins_with("Twenty-two") and not o.ui.is_typing())
	await _opening_shot("09-opening-letter", func(o: Opening) -> bool:
		return o.overlay.letter_open() and o.overlay._letter.modulate.a >= 1.0, -1)
	await _opening_shot("10-opening-choice", func(o: Opening) -> bool:
		return o.set_name == "home" and o.ui.is_choosing(), -1)
	await _opening_shot("11-opening-morning", func(o: Opening) -> bool:
		return o.set_name == "morning" and o.ui.line_text().begins_with("Okay") and not o.ui.is_typing())
	var arriving := Lobby.new(sample_profile(), true)
	await _shot("12-lobby-arrival", arriving, func() -> void: arriving.stage_for_screenshot("arrival"))
	await _lab_shots()
	await _theatre_shots()
	await _ward_shots()
	quit(0)


## Day 2 in the skills lab: the room, a trainer explaining, each task in
## the middle of being played, and a score card.
func _lab_shots() -> void:
	var lab := SkillsLab.new(sample_profile_in_lab())
	await _shot("13-lab", lab, func() -> void:
		lab.player.position = Vector3(-0.4, 0, 1.6)
		lab.player.rotation.y = PI * 0.92
		lab.update(0.1)
		lab.settle_camera())
	var intro := SkillsLab.new(sample_profile_in_lab())
	await _shot("14-lab-intro", intro, func() -> void:
		intro.start_station("history")
		for frame in 900:
			intro.update(1.0 / 30.0)
			if intro.story.is_playing() and intro.talk_ui.line_text().begins_with("I'll be") and not intro.talk_ui.is_typing():
				break
			if intro.story.is_playing() and not intro.story.is_busy() and not intro.talk_ui.is_typing():
				intro.talk_ui.tap()
		intro.settle_camera())
	await _task_shot("15-scrub", "scrub", func(task: TrainingTask) -> bool:
		return (task as ScrubTask).areas_done() >= 3 and float((task as ScrubTask).scrubbed["nails"]) > 0.7)
	await _task_shot("16-monitor", "monitor", func(task: TrainingTask) -> bool:
		var monitor := task as MonitorTask
		return monitor.round_index >= 1 and monitor.revealing and monitor.answer_now() != "none")
	await _task_shot("17-history", "history", func(task: TrainingTask) -> bool:
		return (task as HistoryTask).asked.size() >= 3)
	await _task_shot("18-instruments", "instruments", func(task: TrainingTask) -> bool:
		var tray := task as InstrumentTask
		return tray.part == "call" and tray.round_index == 1 and tray.revealing)
	await _task_shot("19-iv-angle", "iv", func(task: TrainingTask) -> bool:
		return (task as IvTask).phase == "angle" and absf((task as IvTask).angle - 22.0) < 0.5)
	await _task_shot("20-iv-steady", "iv", func(task: TrainingTask) -> bool:
		return (task as IvTask).steady_time > 1.4)
	await _task_shot("21-stitch", "stitch", func(task: TrainingTask) -> bool:
		return (task as StitchTask).stitches.size() >= 7)
	await _task_shot("22-result", "stitch", func(_task: TrainingTask) -> bool: return false)


## Day 3, Rohit's operation: the ward, consent with his mother, the team in
## Theatre 2, each part of the operation, the score card and the talk after.
func _theatre_shots() -> void:
	var careful := Autoplay.pick_tones(["Ask Rohit", "Allergies", "Ask about the exam", "Explain", "Be straight",
		"Hold firm", "Honest", "Polite", "Plain"])
	await _day_shot("23-ward", func(t: Theatre) -> bool:
		return t.mode == "walk" and t.stage == "consent", careful)
	await _day_shot("24-consent", func(t: Theatre) -> bool:
		return t.conversation == "consent" and t.talk_ui.is_choosing() and t.story.runner.offered().size() >= 4, careful)
	await _day_shot("25-team", func(t: Theatre) -> bool:
		return t.conversation == "khan_intro" and t.talk_ui.line_text().begins_with("So you're") \
			and not t.talk_ui.is_typing(), careful)
	await _op_shot("26-timeout", func(op: OperationTask) -> bool:
		return op.phase == "timeout" and op.timeout_index == 2 and not op.busy())
	await _op_shot("27-incision", func(op: OperationTask) -> bool:
		return op.step == "incision" and op.tracing and op.trace.size() >= 18)
	await _op_shot("28-call", func(op: OperationTask) -> bool:
		return op.step == "clamp" and op.phase == "call" and not op.busy())
	await _op_shot("29-complication", func(op: OperationTask) -> bool:
		return op.active_complication == "bleeding" and op.phase == "act" and not op.busy())
	await _op_shot("30-count", func(op: OperationTask) -> bool:
		return op.phase == "count" and not op.busy())
	await _op_shot("31-closing", func(op: OperationTask) -> bool:
		return op.step == "close" and op.stitches.size() >= 4)
	await _op_shot("32-op-result", func(_op: OperationTask) -> bool: return false)
	await _day_shot("33-after", func(t: Theatre) -> bool:
		return t.conversation == "after_won" and t.talk_ui.line_text().begins_with("Thank God") \
			and not t.talk_ui.is_typing(), careful, "good")


## Days 4 to 8 on the surgical ward: the round, examining, the X-ray, the
## bed politics, the night on call, the family meeting and the review.
func _ward_shots() -> void:
	var careful := Autoplay.pick_tones(["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise",
		"To Aarav", "Gentle", "Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"])
	var past := ["beds_checked", "banerjee_room", "rider_treated", "rider_named", "pooja_answered", "joseph_asked",
		"lakshmi_exam_right", "aarav_battery_found", "rohit_honest", "banerjee_sat"]
	await _ward_shot("34-ward", 4, [], "", func(w: Ward) -> bool:
		return w.mode == "walk" and w.beat().get("id", "") == "rohit", careful)
	await _ward_shot("35-round", 4, [], "rohit", func(w: Ward) -> bool:
		return w.conversation == "rohit_round" and w.talk_ui.is_choosing(), careful)
	await _ward_shot("36-history", 4, [], "lakshmi", func(w: Ward) -> bool:
		return w.view is HistoryView and (w.view.task as HistoryTask).asked.size() >= 2, careful)
	await _ward_shot("37-exam", 4, [], "lakshmi", func(w: Ward) -> bool:
		return w.view is ExamView and (w.view.task as ExamTask).examined.size() >= 4, careful)
	await _ward_shot("38-exam-decide", 4, [], "lakshmi", func(w: Ward) -> bool:
		return w.view is ExamView and (w.view.task as ExamTask).phase == "decide", careful)
	await _ward_shot("39-video-call", 4, ["lakshmi_history_medicines", "lakshmi_exam_right"], "arjun", func(w: Ward) -> bool:
		return w.conversation == "arjun_call" and w.talk_ui.is_choosing(), careful)
	await _ward_shot("40-beds", 4, ["lakshmi_exam_right"], "beds", func(w: Ward) -> bool:
		return w.conversation == "malhotra_beds" and w.talk_ui.is_choosing(), careful)
	await _ward_shot("41-wrist", 5, ["beds_checked"], "kunal", func(w: Ward) -> bool:
		return w.view is ExamView and (w.view.task as ExamTask).examined.size() >= 3, careful)
	await _ward_shot("42-side-room", 5, ["beds_checked"], "kunal", func(w: Ward) -> bool:
		return w.conversation == "kunal_room" and w.talk_ui.is_choosing(), careful)
	await _ward_shot("43-xray", 5, ["beds_checked"], "aarav", func(w: Ward) -> bool:
		return w.view is ScanView and (w.view.task as ScanTask).zoomed, careful)
	await _ward_shot("44-xray-side", 5, ["beds_checked"], "aarav", func(w: Ward) -> bool:
		return w.view is ScanView and (w.view.task as ScanTask).view == "side", careful)
	await _ward_shot("45-night", 6, ["beds_checked", "banerjee_room"], "banerjee", func(w: Ward) -> bool:
		return w.mode == "walk", careful)
	await _ward_shot("46-trauma", 6, ["beds_checked", "banerjee_room"], "rider", func(w: Ward) -> bool:
		return w.view is ExamView and (w.view.task as ExamTask).examined.size() >= 2, careful)
	await _ward_shot("47-pooja", 6, ["beds_checked", "banerjee_room"], "rider", func(w: Ward) -> bool:
		return w.conversation == "rider_after" and w.talk_ui.line_text().contains("birthday") and not w.talk_ui.is_typing(),
		careful)
	await _ward_shot("48-family", 7, past, "joseph", func(w: Ward) -> bool:
		return w.conversation == "joseph_family" and w.talk_ui.is_choosing(), careful)
	await _ward_shot("49-rao", 7, past, "rao", func(w: Ward) -> bool:
		return w.conversation == "rao_round" and w.talk_ui.is_choosing(), careful)
	await _ward_shot("50-review", 8, past + ["beds_saved"], "review", func(w: Ward) -> bool:
		return w.conversation == "review" and w.talk_ui.line_text().contains("Junior Resident") and not w.talk_ui.is_typing(),
		careful)
	await _ward_shot("51-promoted", 8, past + ["beds_saved"], "review", func(w: Ward) -> bool:
		return w.mode == "end" and w.overlay.fade_amount() > 0.9, careful)

	# Stage 6: the settings, the largest text and the colour-blind-safe monitor.
	var settings_title := TitleScreen.new(sample_profile())
	await _shot("52-settings", settings_title, func() -> void: settings_title.open_settings())
	var menu := Lobby.new(sample_profile_at_work())
	await _shot("53b-pause-menu", menu, func() -> void:
		menu.stage_for_screenshot("walk")
		menu.hud._on_corner_button("Menu"))
	var paused := Lobby.new(sample_profile_at_work())
	await _shot("53-settings-paused", paused, func() -> void:
		paused.stage_for_screenshot("walk")
		paused.hud.open_settings())
	var text_before := GameSettings.current.text_size
	GameSettings.current.text_size = 2
	var big_text := Lobby.new(sample_profile_at_work())
	await _shot("54-larger-text", big_text, func() -> void: big_text.stage_for_screenshot("talk"))
	GameSettings.current.text_size = text_before
	GameSettings.current.colour_safe = true
	await _ward_shot("55-colour-safe", 6, ["beds_checked", "banerjee_room"], "rider", func(w: Ward) -> bool:
		return w.view is ExamView and (w.view.task as ExamTask).examined.size() >= 2, careful)
	GameSettings.current.colour_safe = false

	# Stage 7: the Junior Resident's week, eight months later.
	var junior := Autoplay.pick_tones(["Ready", "Calm", "Honest", "Careful", "Plain", "Explain", "Question", "Patient first",
		"Help", "Grateful", "Thorough"])
	var year := ["bansal_exam_right", "bansal_sethi_told", "farida_history_medicines", "farida_history_allergy",
		"farida_reassured", "op_deepa_won", "op_farida_won"]
	await _ward_shot("56-time-jump", 9, [], "", func(w: Ward) -> bool:
		return w._day_card_in > 0.0 and w._day_card_in < 2.0, junior)
	await _ward_shot("57-cut-hand", 9, [], "deepa", func(w: Ward) -> bool:
		return w.conversation == "deepa_arrive" and w.talk_ui.is_choosing(), junior)
	await _ward_shot("58-minor-theatre", 9, [], "deepa", func(w: Ward) -> bool:
		return w.conversation == "deepa_brief" and w.story.runner.history.size() >= 3 and not w.talk_ui.is_typing(), junior)
	await _ward_shot("59-wound-repair", 9, [], "deepa", func(w: Ward) -> bool:
		return w.operation != null and w.operation.step == "explore" and w.operation.phase == "act", junior)
	await _ward_shot("60-aneurysm", 10, [], "bansal", func(w: Ward) -> bool:
		return w.view is ExamView and (w.view.task as ExamTask).examined.size() >= 3, junior)
	await _ward_shot("61-keyhole-team", 11, year, "farida", func(w: Ward) -> bool:
		return w.conversation == "farida_brief" and w.story.runner.history.size() >= 2 and not w.talk_ui.is_typing(), junior)
	await _ward_shot("62-keyhole", 11, year, "farida", func(w: Ward) -> bool:
		return w.operation != null and w.operation.step == "find" and w.operation.phase == "act", junior)
	await _ward_shot("63-meeting", 12, year, "meeting", func(w: Ward) -> bool:
		return w.conversation == "meeting" and w.talk_ui.is_choosing(), junior)
	await _ward_shot("64-vip", 12, year, "raju", func(w: Ward) -> bool:
		return w.conversation == "raju_arrive" and w.talk_ui.is_choosing(), junior)
	await _ward_shot("65-bowel", 12, year + ["credit_proof", "raju_first"], "raju_op", func(w: Ward) -> bool:
		return w.operation != null and w.operation.step == "check" and w.operation.phase == "decide", junior)
	# The side room: the talk inside it, and the walk up to its door.
	await _ward_shot("65b-side-room-talk", 12, year + ["mehra_first"], "mehra", func(w: Ward) -> bool:
		return w.conversation in ["mehra_seen", "mehra_waited"] and w.story.runner.history.size() >= 2 and not w.talk_ui.is_typing(), junior)
	await _ward_shot("65c-side-room-walk", 12, year + ["mehra_first"], "mehra", func(w: Ward) -> bool:
		return w.mode == "approach" and Ward.in_side_room(w.player.position), junior)
	var reviewed := year + ["credit_proof", "raju_first", "op_raju_won", "mehra_charmed", "mehra_home"]
	await _ward_shot("66-senior-review", 13, reviewed, "review", func(w: Ward) -> bool:
		return w.conversation == "review_senior" and w.talk_ui.line_text().contains("Senior Resident") and not w.talk_ui.is_typing(),
		junior)
	await _ward_shot("67-senior-promoted", 13, reviewed, "review", func(w: Ward) -> bool:
		return w.mode == "end" and w.overlay.fade_amount() > 0.9, junior)

	# Stage 8: the Senior Resident's week, a year later.
	var senior := Autoplay.pick_tones(["Open door", "Patient first", "Honest", "Explain", "Plain", "Check", "Own it", "Report",
		"Night doctor", "Together", "Call senior", "Ask", "Theatre", "Zoya holds", "Thank", "Truth", "Credit", "Speak up",
		"Grateful", "Her call"])
	var gomes := ["zoya_ask", "gomes_history_done", "gomes_history_medicines", "gomes_history_allergy", "gomes_faced",
		"gomes_own_consent", "francis_explained"]
	await _ward_shot("68-year-later", 14, [], "", func(w: Ward) -> bool:
		return w._day_card_in > 0.0 and w._day_card_in < 2.0, senior)
	await _ward_shot("69-broken-hip", 14, ["zoya_ask"], "gomes", func(w: Ward) -> bool:
		return w.conversation == "gomes_arrive" and w.talk_ui.is_choosing(), senior)
	await _ward_shot("70-her-son", 14, gomes.slice(0, 6), "francis", func(w: Ward) -> bool:
		return w.conversation == "francis_talk" and w.talk_ui.is_choosing(), senior)
	await _ward_shot("71-drug-chart", 15, gomes, "chart", func(w: Ward) -> bool:
		return _chart_at(w, false) and not w.talk_ui.is_typing(), senior)
	await _ward_shot("72-chart-reason", 15, gomes, "chart", func(w: Ward) -> bool:
		return _chart_at(w, true), senior)
	await _ward_shot("73-hip-xray", 15, gomes + ["gomes_chart_done", "chart_kind"], "gomes_op", func(w: Ward) -> bool:
		return w.operation != null and w.operation.step == "xray" and w.operation.phase == "decide", senior)
	await _ward_shot("74-hip-wire", 15, gomes + ["gomes_chart_done", "chart_kind"], "gomes_op", func(w: Ward) -> bool:
		return w.operation != null and w.operation.step == "wire" and w.operation.phase == "act", senior)
	var night := gomes + ["gomes_chart_done", "op_gomes_done", "op_gomes_won"]
	await _ward_shot("75-night-round", 16, night, "nanda", func(w: Ward) -> bool:
		return w.view is ExamView and (w.view.task as ExamTask).examined.size() >= 2, senior)
	await _ward_shot("76-scaffold-fall", 16, night + ["nanda_called"], "imran", func(w: Ward) -> bool:
		return w.view is ExamView and (w.view.task as ExamTask).examined.size() >= 3, senior)
	await _ward_shot("77-spleen-pack", 16, night + ["nanda_called", "imran_allergy_asked"], "imran_op", func(w: Ward) -> bool:
		return w.operation != null and w.operation.step == "pack" and w.operation.phase == "act", senior)
	await _ward_shot("78-spleen-decide", 16, night + ["nanda_called", "imran_allergy_asked"], "imran_op", func(w: Ward) -> bool:
		return w.operation != null and w.operation.step == "look" and w.operation.phase == "decide", senior)
	var week := night + ["nanda_called", "imran_allergy_asked", "op_imran_done", "op_imran_won", "night_round_together"]
	await _ward_shot("79-m-and-m", 17, week, "mm", func(w: Ward) -> bool:
		return w.conversation == "mm" and w.talk_ui.is_choosing(), senior)
	await _ward_shot("80-budget-vote", 17, week + ["mm_credit_zoya"], "vote", func(w: Ward) -> bool:
		return w.conversation == "vote" and w.talk_ui.is_choosing(), senior)
	var year_done := week + ["mm_credit_zoya", "vote_night_doctor", "imran_truth"]
	await _ward_shot("81-surgeon-review", 18, year_done, "review", func(w: Ward) -> bool:
		return w.conversation == "review_surgeon" and w.talk_ui.line_text().contains("Surgeon") and not w.talk_ui.is_typing(),
		senior)
	await _ward_shot("82-surgeon", 18, year_done, "review", func(w: Ward) -> bool:
		return w.mode == "end" and w.overlay.fade_amount() > 0.9, senior)

	# Stage 9: the Surgeon's first months, three months later.
	var surgeon := Autoplay.pick_tones(["Fresh hands", "Start now", "Patient first", "Plain", "Truth now", "Together", "Truth",
		"Listen", "Promise", "Explain", "Fair fight", "Call in", "Own it", "Credit Priya", "Ready", "Count rule", "Talk"])
	var kurup := ["team_neha", "team_bose", "kurup_history_done", "kurup_history_lungs", "kurup_history_surgery",
		"kurup_history_allergy", "kurup_consent_plain"]
	await _ward_shot("83-three-months", 19, [], "", func(w: Ward) -> bool:
		return w._day_card_in > 0.0 and w._day_card_in < 2.0, surgeon)
	await _ward_shot("84-your-team", 19, [], "", func(w: Ward) -> bool:
		return w.conversation == "handover19" and w.talk_ui.is_choosing(), surgeon)
	await _ward_shot("85-blocked-bowel", 19, ["team_neha", "team_bose"], "", func(w: Ward) -> bool:
		return w.view is HistoryView and (w.view.task as HistoryTask).asked.size() >= 2, surgeon)
	await _ward_shot("86-find-the-block", 19, kurup, "", func(w: Ward) -> bool:
		return w.operation != null and w.operation.step == "run" and w.operation.phase == "act", surgeon)
	await _ward_shot("87-old-swab", 19, kurup, "", func(w: Ward) -> bool:
		return w.operation != null and w.operation.step == "look" and w.operation.phase == "decide", surgeon)
	await _ward_shot("88-cut-the-band", 19, kurup, "", func(w: Ward) -> bool:
		return w.operation != null and w.operation.step == "free" and w.operation.phase == "act", surgeon)
	await _ward_shot("89-the-2004-notes", 19, kurup, "", func(w: Ward) -> bool:
		return w.conversation == "kurup_after_op" and w.talk_ui.is_choosing(), surgeon)
	var told := kurup + ["op_kurup_done", "op_kurup_won", "kurup_told_now"]
	await _ward_shot("90-dr-rao", 20, told, "rao", func(w: Ward) -> bool:
		return w.conversation == "rao_swab" and w.talk_ui.is_choosing(), surgeon)
	await _ward_shot("91-side-by-side", 20, told + ["candour_together"], "", func(w: Ward) -> bool:
		return w.conversation == "kurup_truth" and w.talk_ui.is_choosing(), surgeon)
	var listened := told + ["candour_together", "kurup_promise"]
	await _ward_shot("92-rao-retires", 21, listened, "rao", func(w: Ward) -> bool:
		return w.conversation == "rao_retires" and w.talk_ui.is_choosing(), surgeon)
	var crash := listened + ["count_rule", "sethi_fair"]
	await _ward_shot("93-triage", 22, crash, "triage", func(w: Ward) -> bool:
		return w.view is TriageView and (w.view.task as TriageTask).tags.size() >= 2 \
			and (w.view.task as TriageTask).selected.is_empty(), surgeon)
	await _ward_shot("94-triage-checks", 22, crash, "triage", func(w: Ward) -> bool:
		if not w.view is TriageView:
			return false
		var triage := w.view.task as TriageTask
		return triage.tags.size() >= 1 and not triage.selected.is_empty() and triage.checks_done(triage.selected).size() >= 2,
		surgeon)
	await _ward_shot("95-after-the-crash", 22, crash + ["crash_called", "bus_triage_done", "bus_triage_right"], "evening",
		func(w: Ward) -> bool:
			return w.conversation == "crash_evening" and w.talk_ui.is_choosing(), surgeon)
	var months := crash + ["crash_called", "bus_triage_done", "bus_triage_right", "crash_credit_priya"]
	await _ward_shot("96-interview", 23, months, "interview", func(w: Ward) -> bool:
		return w.conversation == "review_hod" and w.talk_ui.is_choosing(), surgeon)
	await _ward_shot("97-head-of-department", 23, months, "interview", func(w: Ward) -> bool:
		return w.mode == "end" and w.overlay.fade_amount() > 0.9, surgeon)

	# Stage 10: Head of Department, six months later, and the last day.
	var head := Autoplay.pick_tones(["Support", "Ask", "Explain", "Together", "Promise", "Refuse", "Tea", "Truth", "Credit Grace",
		"Own it", "Patients", "Sethi", "Families", "Everything"])
	await _ward_shot("98-six-months", 24, [], "", func(w: Ward) -> bool:
		return w._day_card_in > 0.0 and w._day_card_in < 2.0, head)
	await _ward_shot("99-strike-vote", 24, [], "", func(w: Ward) -> bool:
		return w.conversation == "morning24" and w.talk_ui.is_choosing(), head)
	await _ward_shot("100-dr-kapoor", 24, ["strike_backed"], "kapoor", func(w: Ward) -> bool:
		return w.conversation == "kapoor_tour" and w.talk_ui.is_choosing(), head)
	var backed := ["strike_backed", "kapoor_asked"]
	await _ward_shot("101-day-case", 25, backed, "", func(w: Ward) -> bool:
		return w.view is HistoryView and (w.view.task as HistoryTask).asked.size() >= 2, head)
	await _ward_shot("102-find-the-leak", 25, backed, "", func(w: Ward) -> bool:
		return w.operation != null and w.operation.step == "find" and w.operation.phase == "act", head)
	await _ward_shot("103-where-is-it-leaking", 25, backed, "", func(w: Ward) -> bool:
		return w.operation != null and w.operation.step == "look" and w.operation.phase == "decide", head)
	await _ward_shot("104-stop-the-leak", 25, backed, "", func(w: Ward) -> bool:
		return w.operation != null and w.operation.step == "fix" and w.operation.phase == "act", head)
	await _ward_shot("105-dr-sethi-asks", 25, backed, "", func(w: Ward) -> bool:
		return w.conversation == "sethi_leak" and w.talk_ui.is_choosing(), head)
	await _ward_shot("106-the-whole-sentence", 25, backed, "", func(w: Ward) -> bool:
		return w.conversation == "sinha_truth" and w.talk_ui.is_choosing(), head)
	var owned := backed + ["sinha_history_done", "sinha_history_right", "op_sinha_done", "op_sinha_won", "sinha_together",
		"pilot_paused"]
	await _ward_shot("107-strike-cover", 26, owned, "", func(w: Ward) -> bool:
		return w.view is RotaView and (w.view.task as RotaTask).assigned.size() >= 3 \
			and (w.view.task as RotaTask).selected.is_empty(), head)
	await _ward_shot("108-who-takes-them", 26, owned, "", func(w: Ward) -> bool:
		return w.view is RotaView and (w.view.task as RotaTask).assigned.size() >= 2 \
			and not (w.view.task as RotaTask).selected.is_empty(), head)
	var struck := owned + ["strike_rota_done", "strike_rota_right"]
	await _ward_shot("109-agency-nurses", 26, struck, "midday", func(w: Ward) -> bool:
		return w.conversation == "strike_midday" and w.talk_ui.is_choosing(), head)
	await _ward_shot("110-picket-line", 26, struck + ["strike_no_agency"], "picket", func(w: Ward) -> bool:
		return w.conversation == "picket" and w.talk_ui.is_choosing(), head)
	var voted := struck + ["strike_no_agency", "picket_tea"]
	await _ward_shot("111-board-vote", 27, voted, "board", func(w: Ward) -> bool:
		return w.conversation == "board_vote" and w.talk_ui.is_choosing(), head)
	await _ward_shot("112-chief-of-medicine", 27, voted, "board", func(w: Ward) -> bool:
		return w.mode == "end" and w.overlay.fade_amount() > 0.9, head)
	var last := voted + ["promoted"]
	await _ward_shot("113-head-of-surgery", 28, last, "", func(w: Ward) -> bool:
		return w.conversation == "morning28" and w.talk_ui.is_choosing(), head)
	await _ward_shot("114-new-intern", 28, last + ["hos_sethi"], "intern", func(w: Ward) -> bool:
		return w.conversation == "intern_day1" and w.talk_ui.is_choosing(), head)
	await _ward_shot("115-end-of-the-day", 28, last + ["hos_sethi", "lesson_ask"], "ending", func(w: Ward) -> bool:
		return w.conversation == "ending" and w.talk_ui.is_choosing(), head)
	await _ward_shot("116-the-end", 28, last + ["hos_sethi", "lesson_ask"], "ending", func(w: Ward) -> bool:
		return w.mode == "end" and w.overlay.fade_amount() > 0.9, head)

	# Stage 11: the Chief's days, for ever.
	var chief := Autoplay.pick_tones(["Warm", "Patient", "Kind", "Calm", "Listen", "Gentle", "Sorry", "Promote", "Everything",
		"Town", "Staff"])
	var chair := last + ["hos_iyer", "lesson_ask", "strike_backed", "sinha_together"]
	var hooked := func(w: Ward) -> bool:
		return w.mode == "end" and w.overlay.end_card_lines().size() >= 2 and w.overlay.card_left() < 6.5
	await _ward_shot("117-first-morning-as-chief", 29, chair, "", func(w: Ward) -> bool:
		return w.conversation == "cb_banerjee_morning" and w.talk_ui.is_choosing(), chief)
	await _ward_shot("118-mrs-banerjee-is-back", 29, chair, "patient", func(w: Ward) -> bool:
		return w.view is HistoryView and (w.view.task as HistoryTask).asked.size() >= 2, chief)
	await _ward_shot("119-a-hard-call", 29, chair, "call", func(w: Ward) -> bool:
		return w.conversation == "hc_night_nurses" and w.talk_ui.is_choosing(), chief)
	await _ward_shot("120-tomorrow", 29, chair, "call", hooked, chief)
	await _ward_shot("121-mr-malhotras-son", 30, chair, "patient", func(w: Ward) -> bool:
		return w.conversation == "cb_dev_arrive" and w.talk_ui.is_choosing(), chief)
	await _ward_shot("122-tom-on-the-table", 31, chair, "op", func(w: Ward) -> bool:
		return w.operation != null and w.operation.phase == "timeout", chief)
	await _ward_shot("123-tonights-rota", 31, chair, "rota", func(w: Ward) -> bool:
		return w.view is RotaView and (w.view.task as RotaTask).assigned.size() >= 3 \
			and (w.view.task as RotaTask).selected.is_empty(), chief)
	await _ward_shot("124-the-highway-crash", 32, chair, "triage", func(w: Ward) -> bool:
		return w.view is TriageView and (w.view.task as TriageTask).tags.size() >= 2 \
			and (w.view.task as TriageTask).selected.is_empty(), chief)
	await _ward_shot("125-sister-grace", 35, chair, "patient", func(w: Ward) -> bool:
		return w.conversation == "cb_grace_arrive" and w.talk_ui.is_choosing(), chief)
	await _ward_shot("126-board-report", 38, chair, "report", func(w: Ward) -> bool:
		return w.conversation == "board_report" and w.talk_ui.is_choosing(), chief)
	await _ward_shot("127-the-simulator", 47, chair, "sim", func(w: Ward) -> bool:
		return w.operation != null and w.operation.phase == "act", chief)
	var desk := 39
	while ChiefDays.call_for(sample_profile_on_ward(desk), desk) != "family_complaint":
		desk += 1
	await _ward_shot("128-complaints-desk", desk, chair, "call", func(w: Ward) -> bool:
		return w.conversation == "hc_family_complaint" and w.talk_ui.is_choosing(), chief)
	await _ward_shot("129-day-50-tomorrow", 49, chair, "call", hooked, chief)

	# Stage 12: no two weeks the same. Days are found for the sample doctor.
	var sample := sample_profile_on_ward(43, chair)
	var first_day := func(test: Callable) -> int:
		var day := 43
		while not test.call(day):
			day += 1
		return day
	var rains: int = first_day.call(func(d: int) -> bool:
		return ChiefDays.event_starts(sample, d) and ChiefDays.event_for(sample, d) == "monsoon" \
			and ChiefDays.walkin_for(sample, d).is_empty())
	await _ward_shot("130-the-rains-arrive", rains, chair, "", func(w: Ward) -> bool:
		return w.conversation == "rounds_morning" and w.talk_ui.line_text().contains("The rains have come") \
			and not w.talk_ui.is_typing(), chief)
	var fair: int = first_day.call(func(d: int) -> bool:
		return ChiefDays.event_for(sample, d) == "festival" and ChiefDays.rounds_puzzle(sample, d) == "triage" \
			and ChiefDays.walkin_for(sample, d).is_empty() and not ChiefDays.busy_day(sample, d))
	await _ward_shot("131-festival-crash", fair, chair, "triage", func(w: Ward) -> bool:
		return w.view is TriageView and (w.view.task as TriageTask).tags.size() >= 2 \
			and (w.view.task as TriageTask).selected.is_empty(), chief)
	var bug: int = first_day.call(func(d: int) -> bool:
		return ChiefDays.event_for(sample, d) == "outbreak" and ChiefDays.walkin_for(sample, d).is_empty())
	await _ward_shot("132-outbreak-rota", bug, chair, "rota", func(w: Ward) -> bool:
		return w.view is RotaView and (w.view.task as RotaTask).assigned.size() >= 3 \
			and (w.view.task as RotaTask).selected.is_empty(), chief)
	var walkin := ChiefDays.walkin_for(sample, ChiefDays.WALKIN_FROM)
	await _ward_shot("133-a-walk-in", ChiefDays.WALKIN_FROM, chair, "patient", func(w: Ward) -> bool:
		return w.conversation == "cb_%s_arrive" % walkin and w.talk_ui.is_choosing(), chief)
	await _ward_shot("134-walk-in-on-the-table", ChiefDays.WALKIN_FROM, chair, "op", func(w: Ward) -> bool:
		return w.operation != null and w.operation.phase == "timeout", chief)
	var vip: int = first_day.call(func(d: int) -> bool:
		return ChiefDays.call_for(sample, d) == "vip_queue" and ChiefDays.patient_today(sample, d).is_empty())
	await _ward_shot("135-somebody-important", vip, chair, "call", func(w: Ward) -> bool:
		return w.conversation == "hc_vip_queue" and w.talk_ui.is_choosing(), chief)
	var eve: int = first_day.call(func(d: int) -> bool:
		return ChiefDays.event_starts(sample, d + 1) and ChiefDays.walkin_for(sample, d + 1).is_empty() \
			and ChiefDays.walkin_for(sample, d).is_empty() and not ChiefDays.is_report_day(d))
	await _ward_shot("136-next-week", eve, chair, "call", hooked, chief)

	# Stage 13: reminders, the privacy policy and the acknowledgements.
	var backend_before := Reminders.backend
	Reminders.use_backend(ShotPhone.new())
	var asked := Lobby.new(sample_profile_at_work())
	await _shot("137-reminder-ask", asked, func() -> void:
		asked.stage_for_screenshot("walk")
		asked.add_child(ReminderAsk.new()))
	GameSettings.current.reminders = true
	var about_title := TitleScreen.new(sample_profile())
	await _shot("138-settings-reminders", about_title, func() -> void: about_title.open_settings().show_about())
	var privacy_title := TitleScreen.new(sample_profile())
	await _shot("139-privacy", privacy_title, func() -> void: privacy_title.open_settings().open_reader("Privacy"))
	var thanks_title := TitleScreen.new(sample_profile())
	await _shot("140-acknowledgements", thanks_title, func() -> void:
		thanks_title.open_settings().open_reader("Acknowledgements"))
	GameSettings.current.reminders = false
	Reminders.use_backend(backend_before)

	# Stage 14: a drill between days, and a place to go that is off screen.
	var drilling := SkillsLab.new(_drill_profile(12), Drills.before_day(12))
	await _shot("141-drill-card", drilling, func() -> void:
		for frame in 120:
			if drilling.drill_card != null:
				break
			drilling.update(1.0 / 30.0)
		drilling.set_process(false))
	var drilled := SkillsLab.new(_drill_profile(9), Drills.before_day(9))
	await _shot("142-drill-score", drilled, func() -> void:
		for frame in 120:
			if drilled.drill_card != null:
				break
			drilled.update(1.0 / 30.0)
		drilled.drill_card.start_button.pressed.emit()
		Autoplay.play_task(drilled)
		for frame in 90:
			drilled.view._type_coach(1.0 / 30.0)
		drilled.settle_camera()
		drilled.set_process(false))
	await _ward_shot("143-place-off-screen", 6, [], "", func(w: Ward) -> bool:
		return w.mode == "walk" and w.beat().get("id", "") == "rider", careful)

	# Stage 15: XP for a new day, and a history drill with a practice patient.
	var returning := Ward.new(sample_profile_on_ward(5, ["beds_checked"]))
	await _shot("144-welcome-back", returning, func() -> void:
		Autoplay.until(returning, func() -> bool: return returning.mode == "walk", careful, AutoPlayer.new())
		returning.add_child(WelcomeCard.new({"xp": 25, "streak": 4, "next": 30}))
		returning.set_process(false))
	var asking := SkillsLab.new(_drill_profile(6), Drills.before_day(6))
	await _shot("145-history-drill", asking, func() -> void:
		for frame in 120:
			if asking.drill_card != null:
				break
			asking.update(1.0 / 30.0)
		asking.drill_card.start_button.pressed.emit()
		Autoplay.play_task(asking, func() -> bool: return (asking.view.task as HistoryTask).asked.size() >= 2)
		for frame in 90:
			asking.view._type_coach(1.0 / 30.0)
		asking.settle_camera()
		asking.set_process(false))

	# Stage 17: the career map, the race with Varun, and the letters.
	await _career_shots(careful)

	# Stage 18: the eight crises, each in the middle of being solved.
	await _crisis_shots(careful)

	# Stage 19: the 60-second case, the weekly mystery and the badges.
	await _daily_shots()

	# Stage 20: the cold open, a new quick case, the lab's extras, Varun's
	# first message.
	await _hook_shots()

	# Stage 21: the new voice of the later chapters, and the WhatsApp share.
	await _share_shots()

	# Stage 22: casualty through the ward's door.
	await _casualty_shots()

	# Stage 23: the doctor's phone.
	await _phone_shots()

	# Stage 24: patients that never run out.
	await _patient_shots()

	# Stage 25: mistakes, deaths, the family and the wall.
	await _mistake_shots()

	# Stage 26: the director and feelings.
	await _feelings_shots()

	# Stage 27: life outside the wards.
	await _life_shots()


## The career map over the ward: the road and the race, a Chief's road,
## the wall of letters, one letter open, and the end card with the post.
func _career_shots(careful: Callable) -> void:
	var racing := sample_profile_on_ward(6, ["beds_checked", "rider_treated"])
	racing.set_count("rival_from", 4)
	racing.set_count("rival_v", Rival.VERSION)
	racing.set_count("rival_since", 4)
	racing.set_count("casualty_right", 14)
	racing.set_count("casualty_seen", 17)
	var on_map := Ward.new(racing)
	await _shot("146-career-map", on_map, func() -> void:
		Autoplay.until(on_map, func() -> bool: return on_map.mode == "walk", careful, AutoPlayer.new())
		on_map.settle_camera()
		on_map.hud.open_career()
		on_map.set_process(false))
	var chief := sample_profile_on_ward(41, ["rider_treated", "joseph_asked", "aarav_battery_found", "kunal_room",
		"mehra_charmed", "raju_first", "zoya_lead", "crash_credit_priya", "sinha_told"])
	chief.rank_held = Rank.CHIEF
	chief.total_xp = LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[Rank.CHIEF]) + 4200
	chief.set_count("rival_from", 38)
	chief.set_count("rival_v", Rival.VERSION)
	chief.set_count("rival_since", 38)
	chief.set_count("casualty_right", 31)
	chief.set_count("casualty_seen", 36)
	chief.set_count("codes_saved", 2)
	chief.set_count("codes_run", 3)
	chief.set_count("rival_won", 4)
	chief.set_count("rival_lost", 2)
	chief.set_count("op_streak_best", 6)
	var chief_map := CareerMap.new(chief)
	await _shot("147-career-map-chief", chief_map, func() -> void:
		await process_frame
		chief_map.scroll.scroll_vertical = int(chief_map.scroll.get_v_scroll_bar().max_value))
	var wall_doctor := sample_profile_on_ward(14, ["joseph_asked", "aarav_battery_found", "kunal_room", "mehra_charmed",
		"raju_first", "banerjee_room"])
	for slot: Dictionary in Letters.slots().slice(0, 4):
		Letters.mark_read(wall_doctor, slot)
	await _shot("148-letters-wall", CareerMap.new(wall_doctor, "letters"))
	var reading := CareerMap.new(sample_profile_on_ward(9, ["aarav_battery_found"]), "letters")
	await _shot("149-letter-open", reading, func() -> void:
		for slot: Dictionary in Letters.slots():
			if str(slot["id"]) == "aarav":
				reading.open_letter(slot))
	await _ward_shot("150-end-card-post", 8, ["beds_checked", "banerjee_room", "rider_treated", "rider_named",
		"joseph_asked", "beds_saved"], "", func(w: Ward) -> bool:
		return w.mode == "end" and w.overlay.end_card_lines().size() >= 4 and w.overlay.card_left() < 6.5, careful)


## The Today page (a Thursday: four clues open), the 60-second case in
## play, the mystery once guessed, and the wall of badges.
func _daily_shots() -> void:
	DailyReward.today_override = "2026-11-19"
	var fresh := sample_profile_on_ward(12, ["beds_checked", "rider_treated"])
	fresh.set_count("daily_case_date", DailyCase.date_number("2026-11-18"))
	fresh.set_count("daily_case_streak", 4)
	fresh.set_count("daily_case_best", 4)
	var today := CareerMap.new(fresh, "today")
	await _shot("159-today-page", today, func() -> void:
		today.pick_mystery(str(WeeklyMystery.current()["options"][1]["id"])))
	var playing := CareerMap.new(sample_profile_on_ward(12, ["beds_checked"]), "today")
	await _shot("160-daily-case", playing, func() -> void:
		var view := playing.start_daily_case()
		await process_frame
		var task := view.task as CrisisTask
		view.pick(str(CrisisTask.right_answer(task.current())))
		view.confirm()
		view.pick(str(AutoPlayer.crisis_wrong_answer(task.current())))
		view.tick(0.0)
		for frame in 90:
			view._type_coach(1.0 / 30.0)
		task.time_total = 23.0
		view.tick(0.0)
		playing.set_process(false))
	var solved := sample_profile_on_ward(12, ["beds_checked"])
	WeeklyMystery.guess(solved, str(WeeklyMystery.current()["answer"]), "2026-11-18")
	var guessed := CareerMap.new(solved, "today")
	await _shot("161-mystery-solved", guessed, func() -> void:
		await process_frame
		guessed.scroll.scroll_vertical = int(guessed.scroll.get_v_scroll_bar().max_value))
	var proud := sample_profile_on_ward(52, ["beds_checked"])
	proud.set_flag("promoted")
	for counter: Array in [["crises", 6], ["crises_right", 5], ["daily_cases", 9], ["daily_case_best", 7],
			["daily_cases_perfect", 3], ["op_streak_best", 6], ["rival_won", 1]]:
		proud.set_count(str(counter[0]), int(counter[1]))
	await _shot("162-badges", CareerMap.new(proud, "badges"))
	for trust: Array in [["priya", 88], ["iyer", 58], ["malhotra", 22], ["varun", 34], ["grace", 76]]:
		proud.relationships[str(trust[0])] = int(trust[1])
	await _shot("162b-team", CareerMap.new(proud, "team"))
	# Last time at Riverside, on the first open of a new day.
	var back := sample_profile_on_ward(12, ["beds_checked"])
	back.diary = [{"d": 11, "t": "My first keyhole operation. I stared at a screen for an hour and, for once, nobody told me to put it away."}]
	Threads.mark_played(back, "drw_sign", 10)
	await _shot("162o-last-time", WelcomeCard.new({"xp": 25, "streak": 4, "next": 30, "forgiven": true}, Recap.of(back)))
	DailyReward.today_override = ""
	# Ward 4 on a drawn desk, and through a pretend phone over a table.
	for with_phone: bool in [false, true]:
		var name_of := "162d-table-phone" if with_phone else "162c-table"
		if not _wanted(name_of):
			continue
		var phone: FakeTableLink = FakeTableLink.new() if with_phone else null
		if with_phone:
			phone.screen = root.get_visible_rect().size
		TableView.link_override = phone
		var model := Ward.new(sample_profile_on_ward(12, ["beds_checked"]))
		await _shot(name_of, model, func() -> void:
			model.set_process(false)
			Autoplay.until(model, func() -> bool: return model.mode == "walk", Autoplay.pick_tones(["Calm"]))
			model.tabletop.toggle()
			if with_phone:
				phone.hold_at(Vector3(0.0, 0.5, 0.7), Vector3.ZERO)
			for frame in 30:
				model.update(0.05)
			if with_phone:
				model.tap(Vector2(100, 100))
				phone.hold_at(Vector3(-0.4, 0.38, 0.5), Vector3.ZERO)
			for frame in 40:
				model.update(0.05)
			model.hud.hide_toast()
			await process_frame
			model.update(0.05))
	TableView.link_override = null
	await _inside_shots()
	await _bedside_shots()
	await _round_shots()


## The operating theatre from the doctor's own eyes: at the table, at Tom's
## trolley, the first card about where they are, and on a pretend street.
func _inside_shots() -> void:
	for name_of: String in ["162e-inside-table", "162f-inside-trolley", "162g-your-room", "162h-outdoors"]:
		if not _wanted(name_of):
			continue
		var phone := FakeTableLink.new()
		if name_of in ["162g-your-room", "162h-outdoors"]:
			phone.flat = Rect2(-4, -4, 8, 8)
			TableView.link_override = phone
			RoomGuard.agreed = false
		var theatre := PracticeTheatre.new(sample_profile())
		theatre.next_seed = 3
		theatre.operation_setup = {"complication": "none"}
		await _shot(name_of, theatre, func() -> void:
			theatre.set_process(false)
			for frame in 90:
				theatre.update(0.05)
			if name_of == "162f-inside-trolley":
				var view := theatre.view as OperationView
				for frame in 400:
					if theatre.operation.phase == "call":
						break
					if theatre.operation.phase == "timeout" and frame % 40 == 0:
						view.answer(str(theatre.operation.timeout_line()["right"]))
					theatre.update(0.05)
				view.inside._on_sign("trolley")
				for frame in 60:
					theatre.update(0.05)
			if name_of == "162h-outdoors":
				var inside := (theatre.view as OperationView).inside
				inside.card.button("outside").pressed.emit()
				inside.card.button("clear").pressed.emit()
				phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), false)
				for frame in 90:
					phone.take(false)
					theatre.update(0.05)
				inside.view.put_down()
				phone.hold_at(inside.view.in_room(Vector3(1.4, 1.6, 2.0)), inside.view.in_room(Vector3(0.1, 0.7, 0)), true)
				for frame in 10:
					theatre.update(0.05)
			await process_frame
			theatre.update(0.0))
		TableView.link_override = null
		RoomGuard.outside = false


## A casualty patient at life size: in the drawn cubicle, on a pretend floor
## at home, and somebody whose heart has stopped on that floor.
func _bedside_shots() -> void:
	for name_of: String in ["162i-at-the-bedside", "162j-bed-on-your-floor", "162k-cpr-on-your-floor", "162p-across-your-room"]:
		if not _wanted(name_of):
			continue
		var phone := FakeTableLink.new()
		phone.said = "unsupported" if name_of == "162i-at-the-bedside" else "seeing"
		phone.flat = Rect2(-6, -6, 12, 12)
		phone.walls = [[Vector2(-2.0, -3.0), Vector2(-2.0, 3.0)]]
		TableView.link_override = phone
		RoomGuard.agreed = true
		RoomGuard.outside = false
		GameSettings.current.bedside = false
		var ward := Ward.new(sample_profile_on_ward(12, ["beds_checked", "casualty_intro"]))
		await _shot(name_of, ward, func() -> void:
			ward.set_process(false)
			_into_casualty(ward)
			var seen := ward.shift.make_patient("renal_colic")
			var other := ward.shift.make_patient("heart_attack")
			for one: ShiftPatient in [seen, other]:
				one.age = 52
				ward.shift.patients.append(one)
			# Nobody else's heart stops on the way over.
			for one in ward.shift.patients:
				one.worsens = 0.0
			ward.see_patient(seen)
			for frame in 900:
				if ward.panel != null:
					break
				ward.update(1.0 / 30.0)
			ward.step_to_bedside()
			var inside := ward.bedside
			phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), false)
			for frame in 120:
				phone.take(false)
				ward.update(1.0 / 30.0)
			if name_of != "162i-at-the-bedside":
				inside.view.put_down()
				phone.hold_at(inside.view.in_room(Vector3(0.6, 1.6, 1.6)), inside.view.in_room(Vector3(-0.2, 0.75, 0)), true)
			for frame in 150:
				ward.update(1.0 / 30.0)
			if name_of == "162p-across-your-room":
				# A step back: what stands on the floor, and a real arm that is
				# in front of the foot of the bed.
				phone.hold_at(inside.view.in_room(Vector3(0.7, 1.55, 2.0)), inside.view.in_room(Vector3(0.1, 0.2, 0)), true)
				for frame in 60:
					phone.take(true)
					ward.update(1.0 / 30.0)
				phone.outline = Vector2i(256, 192)
				phone.bodies = [[Vector3(0.9, -0.55, -0.7), Vector3(0.34, -0.2, -0.75), 0.05, true],
					[Vector3(0.34, -0.2, -0.75), Vector3(0.24, -0.13, -0.8), 0.035, true]]
				phone.take(true)
				ward.update(1.0 / 30.0)
			if name_of == "162k-cpr-on-your-floor":
				var events: Array[Dictionary] = []
				ward.shift._arrest(other, false, "nobody", events)
				ward._on_shift_event(events[0])
				for frame in 150:
					phone.take(false)
					ward.update(1.0 / 30.0)
				var turned := Basis(Vector3.UP, inside.view.facing)
				var chest := inside.view.in_room(inside.global_transform.affine_inverse() * ward.cpr_spot.global_position)
				phone.hold_at(chest + turned * Vector3(0, 0.95, 0.62), chest + turned * Vector3(-0.12, 0, 0), true)
				for frame in 60:
					ward.update(1.0 / 30.0)
			ward._toasts.clear()
			ward.hud.hide_toast()
			await process_frame
			ward.update(0.0))
		TableView.link_override = null
	RoomGuard.agreed = false
	GameSettings.current.bedside = false


## Ward 4's story patients at life size: Mr. Fernandes and his family on a
## pretend floor at home, Mrs. Pillai examined by leaning in, and sitting
## down with Mrs. Raman on the drawn ward.
func _round_shots() -> void:
	for name_of: String in ["162l-the-family-round-your-floor", "162m-leaning-in", "162n-sitting-with-them"]:
		if not _wanted(name_of):
			continue
		var drawn := name_of == "162n-sitting-with-them"
		var phone := FakeTableLink.new()
		phone.said = "unsupported" if drawn else "seeing"
		phone.flat = Rect2(-6, -6, 12, 12)
		phone.walls = [[Vector2(-2.0, -3.0), Vector2(-2.0, 3.0)]]
		TableView.link_override = phone
		RoomGuard.agreed = true
		RoomGuard.outside = false
		GameSettings.current.bedside = false
		var day: int = {"162l-the-family-round-your-floor": 7, "162m-leaning-in": 4, "162n-sitting-with-them": 5}[name_of]
		var ward := Ward.new(sample_profile_on_ward(day, ["beds_checked", "casualty_intro", "rider_treated"]))
		await _shot(name_of, ward, func() -> void:
			ward.set_process(false)
			Autoplay.skip_to(ward, {4: "lakshmi", 5: "saroja", 7: "joseph"}[day])
			for frame in 10:
				ward.update(1.0 / 30.0)
			if ward.mode == "walk":
				ward.player.position = ward.bed(ward._go_place()).mark("side")
				ward.go_to(ward._go_place())
			for frame in 60:
				ward.update(1.0 / 30.0)
			ward.step_to_round()
			var inside := ward.rounds
			phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), false)
			for frame in 120:
				phone.take(false)
				ward.update(1.0 / 30.0)
			if not drawn:
				inside.view.put_down()
				_hold_by_the_bed(ward, phone, Vector3(0.5, 1.6, 1.75), Vector3(-0.15, 0.95, -0.2))
			for frame in 30:
				ward.update(1.0 / 30.0)
			if drawn:
				inside.sit_down(true)
			if name_of == "162m-leaning-in":
				while ward.is_talking() or ward.view == null or ward.view is HistoryView:
					if ward.view is HistoryView:
						for entry in (ward.view.task as HistoryTask).questions.slice(0, 2):
							(ward.view as HistoryView).ask(str(entry["id"]))
						(ward.view as HistoryView).done_asking()
						for frame in 240:
							ward.update(1.0 / 30.0)
							if ward.view != null and ward.view.result_open():
								break
						ward.view.done_pressed.emit()
					elif ward.is_talking() and ward.talk_ui.is_choosing():
						ward.story.choose(0)
					elif ward.is_talking():
						ward.talk_ui.finish_typing()
						ward.talk_ui.tap()
					for frame in 12:
						ward.update(1.0 / 30.0)
				var exam := ward.view as ExamView
				var there := inside.to_local(exam.spot_point("temp") as Vector3)
				_hold_by_the_bed(ward, phone, there + Vector3(0.22, 0.42, 0.42), there + Vector3(0.12, 0, 0))
				for frame in 12:
					ward.update(1.0 / 30.0)
				exam.examine("temp")
				for frame in 20:
					ward.update(1.0 / 30.0)
			else:
				for frame in 90:
					ward.update(1.0 / 30.0)
				ward.talk_ui.finish_typing()
			ward._toasts.clear()
			ward.hud.hide_toast()
			await process_frame
			ward.update(0.0))
		TableView.link_override = null
	RoomGuard.agreed = false
	GameSettings.current.bedside = false


static func _hold_by_the_bed(ward: Ward, phone: FakeTableLink, at: Vector3, look: Vector3) -> void:
	var view := ward.rounds.view
	phone.hold_at(view.in_room(at), view.in_room(look), true)


## The cold open before convocation, the head-injury case in play, the
## Day 2 board with two extra stations, and Day 1's card with Varun.
func _hook_shots() -> void:
	await _opening_shot("163-cold-open", func(o: Opening) -> bool:
		return o.overlay._card_title.text.begins_with("\u201cDoctor") and o.overlay._card_t >= 0.9)
	var date := "2026-11-19"
	for index in 30:
		if DailyCase.case_for(date) == "quick_head":
			break
		date = Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(date + "T12:00:00") + 86400)
	DailyReward.today_override = date
	var head := CareerMap.new(sample_profile_on_ward(12, ["beds_checked"]), "today")
	await _shot("164-quick-head", head, func() -> void:
		var view := head.start_daily_case()
		await process_frame
		for frame in 90:
			view._type_coach(1.0 / 30.0)
		(view.task as CrisisTask).time_total = 48.0
		view.tick(0.0)
		head.set_process(false))
	DailyReward.today_override = ""
	var keen := sample_profile_in_lab()
	for flag: String in ["trained_history", "trained_instruments", "training_done"]:
		keen.set_flag(flag)
	keen.record_score("history", 81)
	keen.record_score("instruments", 88)
	var lab := SkillsLab.new(keen)
	await _shot("165-lab-extras", lab, func() -> void:
		lab.player.position = Vector3(-0.4, 0, 1.6)
		lab.player.rotation.y = PI * 0.92
		lab.update(0.1)
		lab.settle_camera())
	var first := sample_profile_at_work()
	first.set_flag("met_iyer")
	var evening := Lobby.new(first)
	await _shot("166-day1-card", evening, func() -> void:
		evening.stage_for_screenshot("walk")
		evening._end_day()
		for frame in 60:
			evening.overlay.tick(1.0 / 30.0)
		evening.set_process(false))


func _share_shots() -> void:
	var senior := Autoplay.pick_tones(["Open door", "Patient first", "Honest"])
	await _ward_shot("167-zoya-intro", 14, [], "", func(w: Ward) -> bool:
		return w.conversation == "handover14" and w.talk_ui.line_text().contains("Lowkey") and not w.talk_ui.is_typing(),
		senior)
	DailyReward.today_override = "2026-11-19"
	var player := sample_profile_on_ward(12, ["beds_checked"])
	var played := CareerMap.new(player, "today")
	await _shot("168-share-result", played, func() -> void:
		var view := played.start_daily_case()
		await process_frame
		var task := view.task as CrisisTask
		task.time_total = 34.6
		var guard := 0
		while not task.finished and guard < 10:
			view.pick(str(CrisisTask.right_answer(task.current())))
			view.confirm()
			guard += 1
		for frame in 60:
			view.tick(1.0 / 30.0)
		played.set_process(false))
	var again := CareerMap.new(player, "today")
	await _shot("169-share-today", again)
	DailyReward.today_override = ""


## A ward day played to its first walk, with casualty busy and the doctor
## down there (patients on the benches and in two cubicles).
func _casualty_ward(day: int) -> Ward:
	var ward := Ward.new(sample_profile_on_ward(day, ["beds_checked", "casualty_intro"]))
	ward.profile.set_count("hospital_seed", 2026)
	return ward


static func _into_casualty(ward: Ward) -> void:
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
	# Nobody collapses in these shots: each is of its own scene (the code blue
	# has its own look tool, tools/code_blue_look.gd).
	ward.shift.collapse_at = -1
	ward.shift.special_at = -1
	ward.profile.minutes += 150
	ward._catch_up()
	ward._toasts.clear()
	ward.enter_casualty()
	for frame in 60:
		ward.update(1.0 / 30.0)
	var waiting := ward.shift.waiting()
	for index in mini(2, waiting.size()):
		ward.shift.take(waiting[index])
	for frame in 300:
		ward.update(1.0 / 30.0)
	ward._toasts.clear()


## A patient seen in a cubicle: two questions, the examination, a test sent.
static func _see_one(ward: Ward, condition: String, decide: bool) -> void:
	var patient := ward.shift.make_patient(condition)
	ward.shift.patients.append(patient)
	ward.see_patient(patient)
	for frame in 600:
		if ward.panel != null:
			break
		ward.update(1.0 / 30.0)
	var panel := ward.panel
	if panel == null:
		push_error("The patient card never opened")
		return
	panel.button("Ask_pain").pressed.emit()
	panel.button("Ask_when").pressed.emit()
	panel.button("Examine").pressed.emit()
	for test: String in patient.condition.get("key", []):
		panel.button("Test_" + test).pressed.emit()
	if decide:
		ward.profile.minutes += 40
		ward._catch_up()
		panel.button("Plan%d" % (ShiftBot.position_of(patient, true) + 1)).pressed.emit()
		panel.confirm_button.pressed.emit()
	ward._toasts.clear()
	ward.settle_camera()


## Fails loudly if the patient card spills off the screen.
func _check_card(found: Variant, shot_name: String) -> void:
	# A shot left out by the filter has already freed its ward.
	if not is_instance_valid(found):
		return
	var ward := found as Ward
	if ward == null or ward.panel == null:
		return
	var screen := root.get_viewport().get_visible_rect()
	var sheet := ward.panel.sheet.get_global_rect()
	if not screen.grow(1.0).encloses(sheet):
		push_error("SCRIPT ERROR: %s: the patient card %s spills off the screen %s" % [shot_name, sheet, screen])


func _casualty_shots() -> void:
	var busy := _casualty_ward(12)
	await _shot("170-casualty", busy, func() -> void:
		_into_casualty(busy)
		busy.settle_camera()
		busy.set_process(false))
	var card := _casualty_ward(12)
	await _shot("171-casualty-card", card, func() -> void:
		_into_casualty(card)
		_see_one(card, "renal_colic", false)
		card.set_process(false))
	_check_card(card, "171-casualty-card")
	var result := _casualty_ward(15)
	await _shot("172-casualty-result", result, func() -> void:
		_into_casualty(result)
		_see_one(result, "appendicitis", true)
		result.set_process(false))
	_check_card(result, "172-casualty-result")
	var door := _casualty_ward(12)
	await _shot("173-casualty-door", door, func() -> void:
		Autoplay.until(door, func() -> bool: return door.mode == "walk", Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
		door.profile.minutes += 90
		door._catch_up()
		door._toasts.clear()
		door.player.position = Ward.DOOR + Vector3(-4.2, 0, 0.4)
		door.player.rotation.y = PI / 2
		door._walk_to_door()
		for frame in 30:
			door.update(1.0 / 30.0)
		door.settle_camera()
		door.set_process(false))
	var ending := _casualty_ward(12)
	await _shot("174-casualty-day-end", ending, func() -> void:
		_into_casualty(ending)
		_see_one(ending, "gastro", true)
		ending._on_panel("done", "")
		ending.leave_casualty()
		if not Autoplay.until(ending, func() -> bool: return ending.mode == "end", Autoplay.pick_tones(["Patient first", "Honest", "Calm"]),
				AutoPlayer.new()):
			push_error("The day never ended")
		ending.overlay.tick(1.0)
		ending.set_process(false))


## A ward day at its first walk, the clock moved on to a time, with the
## phone up (show gets the ward and the phone).
func _phone_shot(shot_name: String, day: int, minutes: int, flags: Array, show: Callable) -> void:
	var ward := Ward.new(sample_profile_on_ward(day, ["beds_checked", "casualty_intro"] + flags))
	ward.profile.set_count("hospital_seed", 2026)
	await _shot(shot_name, ward, func() -> void:
		Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
		ward.profile.minutes = maxi(ward.profile.minutes, minutes)
		ward._catch_up()
		ward._toasts.clear()
		ward._refresh_hud()
		PhoneBook.forget()
		var phone := ward.hud.open_phone()
		if phone == null:
			push_error("%s: the phone didn't come up" % shot_name)
			return
		show.call(ward, phone)
		ward.settle_camera()
		ward.set_process(false))


func _phone_shots() -> void:
	# The evening of the review: home screen, then the family going wild.
	await _phone_shot("175-phone-home", 8, 19 * 60 + 35, ["promoted"], func(_w: Ward, _p: PhonePanel) -> void: pass)
	await _phone_shot("176-phone-family", 8, 19 * 60 + 35, ["promoted"], func(_w: Ward, p: PhonePanel) -> void:
		p.open_chat("family"))
	# Venu Kurup's blue tin.
	await _phone_shot("177-phone-tin", 21, 15 * 60 + 40, [], func(_w: Ward, p: PhonePanel) -> void:
		p.open_chat("venu"))
	# Dad rings to say "surgeon" out loud.
	await _phone_shot("178-phone-call", 19, 18 * 60 + 15, [], func(w: Ward, p: PhonePanel) -> void:
		var due := PhoneBook.call_due(w.profile)
		if due.is_empty():
			push_error("178-phone-call: no call due")
			return
		w.hud.ring(due)
		w.hud.answer_ringing()
		p._call_seconds = 6.0
		p._process(0.4))
	await _phone_shot("179-phone-feed", 12, 17 * 60 + 40, [], func(_w: Ward, p: PhonePanel) -> void:
		p.open_app("feed"))
	await _phone_shot("180-phone-photos", 22, 21 * 60 + 10, ["crash_photo"], func(_w: Ward, p: PhonePanel) -> void:
		p.open_app("photos"))
	# The Files app: three folders waiting, and one that has been answered.
	await _phone_shot("182b-phone-files", 12, 9 * 60 + 40, [], func(w: Ward, p: PhonePanel) -> void:
		CaseFiles.deliver(w.profile)
		p.open_app("files"))
	await _phone_shot("182c-phone-file", 12, 9 * 60 + 40, [], func(w: Ward, p: PhonePanel) -> void:
		CaseFiles.deliver(w.profile)
		var id := str(CaseFiles.unread(w.profile)[0]["id"])
		p.open_app("files")
		p._show("file", id)
		CaseFiles.answer(w.profile, id, 1)
		p._show("file", id, false))
	# Casualty's results coming back to the Lab app.
	var lab := _casualty_ward(12)
	await _shot("181-phone-lab", lab, func() -> void:
		_into_casualty(lab)
		_see_one(lab, "renal_colic", false)
		lab._close_panel()
		lab.mode = "walk"
		lab.hud.set_talking(false)
		lab.profile.minutes += 45
		lab._catch_up()
		lab._toasts.clear()
		lab._refresh_hud()
		var phone := lab.hud.open_phone()
		if phone != null:
			phone.open_app("lab")
		lab.settle_camera()
		lab.set_process(false))
	# A message arriving while the doctor walks: the banner and the badge.
	var banner := Ward.new(sample_profile_on_ward(12, ["beds_checked", "casualty_intro", "mehra_complaint"]))
	await _shot("182-phone-banner", banner, func() -> void:
		Autoplay.until(banner, func() -> bool: return banner.mode == "walk", Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
		banner._toasts.clear()
		banner.hud._process(1.0)
		banner.profile.minutes = maxi(banner.profile.minutes, 9 * 60 + 12)
		banner._refresh_hud()
		banner.hud._process(1.0)
		banner.settle_camera()
		banner.set_process(false))


## A made patient seen in a cubicle, with some questions asked.
static func _see_made(ward: Ward, patient: ShiftPatient, questions: Array) -> void:
	ward.shift.patients.append(patient)
	ward.see_patient(patient)
	for frame in 600:
		if ward.panel != null:
			break
		ward.update(1.0 / 30.0)
	if ward.panel == null:
		push_error("The patient card never opened")
		return
	for question: String in questions:
		ward.panel.button("Ask_" + str(question)).pressed.emit()
	Speech.stop()
	ward._toasts.clear()
	ward.settle_camera()


## A patient made until they're the kind wanted (a mix, a hidden twist).
static func _made_until(ward: Ward, condition: String, wanted: Callable) -> ShiftPatient:
	for attempt in 400:
		var patient := ward.shift.make_patient(condition)
		if bool(wanted.call(patient)):
			return patient
	push_error("No %s patient of the kind wanted" % condition)
	return ward.shift.make_patient(condition)


func _patient_shots() -> void:
	# A head injury on warfarin: the mix on the card, in amber, changes the plan.
	var mix := _casualty_ward(15)
	await _shot("183-patient-mix", mix, func() -> void:
		_into_casualty(mix)
		var patient := _made_until(mix, "head_injury", func(made: ShiftPatient) -> bool:
			return made.extra == "warfarin" and not made.extra_hidden and not made.company.is_empty())
		_see_made(mix, patient, ["pain", "other"])
		mix.set_process(false))
	_check_card(mix, "183-patient-mix")
	# A toddler with croup, and the parent who answers for them.
	var child := _casualty_ward(15)
	await _shot("184-patient-child", child, func() -> void:
		_into_casualty(child)
		_see_made(child, child.shift.make_patient("croup"), ["pain", "when"])
		child.set_process(false))
	_check_card(child, "184-patient-child")
	# Someone from Day 9, back because the kidney stone never settled.
	var back := _casualty_ward(16)
	await _shot("185-patient-returning", back, func() -> void:
		_into_casualty(back)
		var entry := {"id": "d9_4", "day": 9, "first": "Prashant", "last": "Jadhav", "full": "Prashant Jadhav",
			"community": "marathi", "sex": "m", "home": "Satara", "age": 46, "look": 4321, "voice": "pm_mid_warm",
			"personality": "chatty", "job": "auto driver", "condition": "renal_colic", "outcome": "back", "back": 0,
			"worse": true}
		_see_made(back, back.shift.make_patient("renal_colic", entry), ["pain"])
		back.set_process(false))
	_check_card(back, "185-patient-returning")
	# The invented outbreak: the card never lets it pass for real.
	var fever := _casualty_ward(10)
	await _shot("186-patient-outbreak", fever, func() -> void:
		_into_casualty(fever)
		_see_made(fever, fever.shift.make_patient(Outbreak.ID), ["pain", "when"])
		fever.set_process(false))
	_check_card(fever, "186-patient-outbreak")
	# And the district's notice on the phone's feed, labelled invented too.
	await _phone_shot("187-outbreak-news", 10, 9 * 60 + 10, [], func(_w: Ward, p: PhonePanel) -> void:
		p.open_app("feed"))


## The mistake rules with some chances changed; returns the rules to put back.
static func _with_chances(changed: Dictionary) -> Variant:
	var before: Variant = StoryBook._cache.get("mistakes")
	var rules: Dictionary = Fates.data().duplicate(true)
	for key: String in changed:
		rules["chances"][key] = changed[key]
	StoryBook._cache["mistakes"] = rules
	return before


static func _put_chances_back(before: Variant) -> void:
	if before == null:
		StoryBook._cache.erase("mistakes")
	else:
		StoryBook._cache["mistakes"] = before


## A patient the doctor saw dies in casualty and the family is waiting.
static func _family_waiting(ward: Ward) -> FamilyCard:
	_into_casualty(ward)
	var patient := _made_until(ward, "heart_attack", func(made: ShiftPatient) -> bool:
		return made.age >= 50 and not made.company.is_empty())
	ward.shift.patients.append(patient)
	patient.asked["pain"] = true
	patient.examined = true
	patient.doomed = true
	patient.fault = "nobody"
	var went := str(Conditions.DESTINATIONS.get(str(patient.condition.get("go", "")), "upstairs"))
	ward._on_shift_event({"kind": "died", "patient": patient, "fault": "nobody",
		"text": "%s, who you sent %s, has died. %s" % [patient.called(), went, Fates.doomed_why("heart_attack")]})
	for frame in 30:
		ward.update(1.0 / 30.0)
	Speech.stop()
	ward._toasts.clear()
	ward.settle_camera()
	if ward.family_card() == null:
		push_error("The family card never opened")
	return ward.family_card()


func _mistake_shots() -> void:
	# The relatives' room: how will the doctor say it?
	var told := _casualty_ward(12)
	await _shot("188-family-room", told, func() -> void:
		_family_waiting(told)
		told.set_process(false))
	# Said plainly, and whose fault it was.
	var after := _casualty_ward(12)
	await _shot("189-family-told", after, func() -> void:
		var card := _family_waiting(after)
		if card != null:
			card.button("Tell_plain").pressed.emit()
		Speech.stop()
		after.set_process(false))
	# The wall by the desk, a few weeks in.
	var wall := _casualty_ward(16)
	await _shot("190-the-wall", wall, func() -> void:
		Autoplay.until(wall, func() -> bool: return wall.mode == "walk", Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
		wall._toasts.clear()
		var saroja: Dictionary = Ward.STORY_DEATH.duplicate()
		saroja["day"] = 5
		Fates.add_to_wall(wall.profile.wall, saroja)
		var deaths := [["heart_attack", 9, "wait"], ["asthma", 12, "you"], ["sepsis", 14, "lab"], ["meningitis", 15, "nobody"]]
		for death: Array in deaths:
			var patient := wall.shift.make_patient(str(death[0]))
			patient.fault = str(death[2])
			Fates.add_to_wall(wall.profile.wall, Fates.wall_entry(patient, int(death[1])))
		wall.open_wall()
		wall.settle_camera()
		wall.set_process(false))
	# The lab rings with a critical result that may not be real.
	var ring := _casualty_ward(15)
	await _shot("191-lab-call", ring, func() -> void:
		var before: Variant = _with_chances({"lab_error": 1.0})
		_into_casualty(ring)
		var patient := ring.shift.make_patient("appendicitis")
		_see_made(ring, patient, ["pain"])
		if ring.panel != null:
			ring.panel.button("Test_bloods").pressed.emit()
			ring.profile.minutes += 30
			ring._catch_up()
			ring.panel.refresh(ring.profile.minutes)
			if ring.panel.button("Repeat") == null:
				push_error("191-lab-call: the lab never rang")
		_put_chances_back(before)
		ring._toasts.clear()
		ring.set_process(false))
	_check_card(ring, "191-lab-call")
	# Sister Priya reads a drug back for the wrong cubicle.
	var back := _casualty_ward(15)
	await _shot("192-read-back", back, func() -> void:
		var before: Variant = _with_chances({"readback_error": 1.0, "lab_error": 0.0})
		_into_casualty(back)
		var patient := back.shift.make_patient("renal_colic")
		_see_made(back, patient, ["pain", "when"])
		if back.panel != null:
			back.panel.button("Examine").pressed.emit()
			back.panel.button("Plan%d" % (ShiftBot.position_of(patient, true) + 1)).pressed.emit()
			back.panel.confirm_button.pressed.emit()
			if back.panel.button("Nod") == null:
				push_error("192-read-back: Priya never read it back")
		_put_chances_back(before)
		back._toasts.clear()
		back.set_process(false))
	_check_card(back, "192-read-back")
	# The phone's map: where you are, and where the story wants you.
	await _phone_shot("193-phone-maps", 12, 10 * 60 + 5, [], func(_w: Ward, p: PhonePanel) -> void:
		p.open_app("maps"))


func _feelings_shots() -> void:
	# An old man in a cubicle with a photo of his wife.
	var photo := _casualty_ward(14)
	await _shot("194-moment", photo, func() -> void:
		_moment_waiting(photo)
		photo.set_process(false))
	# The doctor listens.
	var listened := _casualty_ward(14)
	await _shot("195-moment-listened", listened, func() -> void:
		var card := _moment_waiting(listened)
		if card != null:
			card.button("Choose_listen").pressed.emit()
		listened.set_process(false))
	# Sister Priya walks up on Ward 4 to ask about a course.
	var asks := Ward.new(sample_profile_on_ward(10, ["beds_checked", "casualty_intro"]))
	asks.profile.set_count("hospital_seed", 2026)
	await _shot("196-colleague-asks", asks, func() -> void:
		Autoplay.until(asks, func() -> bool: return asks.mode == "walk" and asks.place == "ward",
			Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
		asks._toasts.clear()
		asks.feelings.start_side("priya_course")
		if not Autoplay.until(asks, func() -> bool: return asks.talk_ui.is_choosing(), Callable(), null, 30.0):
			push_error("196-colleague-asks: Priya never asked")
		asks.settle_camera()
		asks.set_process(false))
	# The canteen's dal jingle at lunch, the words along the bottom.
	var lunch := Ward.new(sample_profile_on_ward(12, ["beds_checked", "casualty_intro"]))
	lunch.profile.set_count("hospital_seed", 2026)
	await _shot("197-song-lyrics", lunch, func() -> void:
		Autoplay.until(lunch, func() -> bool: return lunch.mode == "walk" and lunch.place == "ward",
			Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
		lunch.profile.minutes = 13 * 60
		lunch._catch_up()
		lunch._toasts.clear()
		lunch._refresh_hud()
		WardFeelings.hold = false
		lunch.feelings.play_song("dal")
		WardFeelings.hold = true
		while lunch.feelings.songs.playing() and lunch.feelings.songs.line < 2:
			lunch.feelings.songs.tick(0.1)
		if lunch.feelings.banner == null:
			push_error("197-song-lyrics: no words on screen")
		else:
			lunch.feelings.banner.refresh()
		lunch.settle_camera()
		lunch.set_process(false))
	# The hospital radio on the phone, the roast on air.
	await _phone_shot("198-phone-radio", 12, 16 * 60 + 10, [], func(_w: Ward, p: PhonePanel) -> void:
		p.open_app("radio")
		p.play_radio("roast")
		p.radio.time = Songs.line_start("roast", 1) + 0.2
		p.radio.tick(0.01)
		p._process(0.0))
	await _own_eyes_shots()
	await _your_career_shots()
	await _chai_shots()
	# A goat crossing casualty in the middle of a crash call.
	var goat := _casualty_ward(12)
	await _shot("199-goat", goat, func() -> void:
		_into_casualty(goat)
		var serious := goat.shift.make_patient("heart_attack")
		goat.shift.patients.append(serious)
		WardFeelings.hold = false
		goat.feelings.on_event({"kind": "silly", "silly": "goat", "patient": serious, "text": ""})
		WardFeelings.hold = true
		for frame in 600:
			goat.update(1.0 / 30.0)
			if goat.feelings.goat != null and goat.feelings.goat.pausing_for() > Goat.BITE + 0.8:
				break
		if goat.feelings.goat == null:
			push_error("199-goat: no goat")
		Speech.stop()
		goat.settle_camera()
		goat.set_process(false))


## The evening after a finished day, as Main would open it.
static func _evening_after(finished: int, flags: Array = []) -> Evening:
	var doctor := sample_profile_on_ward(finished + 1, flags)
	doctor.set_count("hospital_seed", 2026)
	return Evening.new(doctor, finished, 18 * 60 + 40)


## Plays an evening on (games played well) until a condition holds, the
## line on screen typed out in full.
static func _evening_until(evening: Evening, shot_name: String, condition: Callable, reply: int = 0) -> void:
	if not Autoplay.until(evening, condition, reply, 0.8, 400.0):
		push_error("%s: the evening never got there" % shot_name)
	if evening.ui.is_typing():
		evening.ui.finish_typing()


## Plays out tonight's after-hours talk, if someone was waiting for the
## doctor (AfterHours), until the evening's menu is up.
static func _past_after(evening: Evening, shot_name: String) -> void:
	if not evening.after.is_empty():
		_evening_until(evening, shot_name, func() -> bool: return evening.phase == "menu")


## A party on its evening, played on to a moment.
func _party_shot(shot_name: String, finished: int, flags: Array, moment: Callable, reply: int = 0) -> void:
	var evening := _evening_after(finished, flags)
	await _shot(shot_name, evening, func() -> void:
		_past_after(evening, shot_name)
		evening.choose("party")
		_evening_until(evening, shot_name, moment.bind(evening), reply)
		evening.set_process(false))


func _life_shots() -> void:
	# The canteen after Day 5: Mani, two colleagues on late, the evening's menu.
	var canteen := _evening_after(5)
	await _shot("200-evening-canteen", canteen, func() -> void:
		canteen.update(0.8)
		canteen.set_process(false))
	# Chai: who to sit with.
	var chai := _evening_after(5)
	await _shot("201-evening-chai", chai, func() -> void:
		chai.choose("canteen")
		_evening_until(chai, "201-evening-chai", func() -> bool: return chai.ui.is_choosing())
		chai.set_process(false))
	# Mani's radio: the roast, the words along the bottom.
	var radio := _evening_after(5)
	await _shot("202-evening-radio", radio, func() -> void:
		radio.choose("radio")
		while radio.songs.playing() and radio.songs.line < 1:
			radio.update(0.1)
		if radio.banner == null:
			push_error("202-evening-radio: no words on screen")
		else:
			radio.banner.refresh()
		radio.set_process(false))
	# The hostel room: dinner, a call home, reading up, scrolling.
	var room := _evening_after(5)
	await _shot("203-evening-hostel", room, func() -> void:
		room.choose("hostel")
		_evening_until(room, "203-evening-hostel", func() -> bool: return room.phase == "menu" and room.where == "hostel_room")
		room.update(0.8)
		room.set_process(false))
	# Home on the laptop: the first call.
	var call := _evening_after(5)
	await _shot("204-evening-call", call, func() -> void:
		call.choose("hostel")
		_evening_until(call, "204-evening-call", func() -> bool: return call.phase == "menu" and call.where == "hostel_room")
		call.choose("call")
		_evening_until(call, "204-evening-call", func() -> bool:
			return call.ui.is_choosing() or (call.story.runner.history.size() >= 2 and not call.ui.is_typing()))
		call.set_process(false))
	# Lights out late, hungry: the card says what that does to the morning.
	var late := _evening_after(5)
	await _shot("205-evening-lights-out", late, func() -> void:
		late.minutes = 25 * 60 + 10
		late.choose("bed")
		for frame in 45:
			late.update(1.0 / 30.0)
		late.set_process(false))
	# Diwali on the terrace.
	await _party_shot("206-party-diwali", 10, [], func(e: Evening) -> bool:
		return e.talking == "party" and e.story.runner.history.size() >= 3 and not e.ui.is_typing())
	# Antakshari against Sister Grace.
	await _party_shot("207-game-antakshari", 10, [], func(e: Evening) -> bool:
		return e.game is AntakshariGame and (e.game as AntakshariGame).round_index >= 2 \
			and (e.game as AntakshariGame).state == "choose")
	# The pager, mid-party: stay or go.
	await _party_shot("208-party-pager", 10, [], func(e: Evening) -> bool:
		return e.pager != null and e.ui.is_choosing())
	# Carrom in the hostel against Varun.
	var carrom := _evening_after(7)
	await _shot("209-game-carrom", carrom, func() -> void:
		carrom.choose("party")
		_evening_until(carrom, "209-game-carrom", func() -> bool: return carrom.game is CarromGame)
		var board := carrom.game as CarromGame
		for frame in 900:
			if board.strikes >= 2 and board.state == "aim" and board.my_turn():
				break
			Autoplay.game_step(board, 0.8)
			board.tick(1.0 / 30.0)
		carrom.set_process(false))
	# Sister Grace's birthday: a toast, a line at a time.
	await _party_shot("210-game-speech", 17, [], func(e: Evening) -> bool:
		return e.game is SpeechGame and (e.game as SpeechGame).state == "choose")
	# Dr. Khan's reception: the dance-off.
	var dance := _evening_after(13)
	dance.profile.set_count(Lives.PREFIX + "khan_wedding", 12)
	await _shot("211-game-dance", dance, func() -> void:
		_past_after(dance, "211-game-dance")
		dance.choose("party")
		_evening_until(dance, "211-game-dance", func() -> bool: return dance.game is DanceGame)
		var floor_game := dance.game as DanceGame
		for frame in 360:
			Autoplay.game_step(floor_game, 0.85)
			dance.update(1.0 / 30.0)
		dance.set_process(false))
	# Dr. Rao's farewell, and Varun walks in with flowers.
	await _party_shot("212-varun-arrives", 23, [], func(e: Evening) -> bool:
		var varun: AvatarRig = e.current_set.actors.get("varun")
		return varun != null and varun.visible and not e.story.is_walking("varun") and e.ui.is_open() \
			and e.ui.line_text().length() > 0 and not e.ui.is_typing())
	# After hours, Day 11: someone is waiting on the terrace when the shift ends.
	var asked := _evening_after(11)
	asked.profile.gender = "man"
	await _shot("212b-after-hours", asked, func() -> void:
		_evening_until(asked, "212b-after-hours", func() -> bool:
			return not asked.after.is_empty() and asked.where != "canteen" and asked.ui.is_open() \
				and asked.ui.line_text().length() > 0 and not asked.ui.is_typing() and asked.story.runner.history.size() >= 2)
		asked.set_process(false))
	# Mum on Ward 4, with a steel dabba.
	var mum := Ward.new(sample_profile_on_ward(10, ["beds_checked", "casualty_intro"]))
	mum.profile.set_count("hospital_seed", 2026)
	Life.go_to_bed(mum.profile, 4, 22 * 60, true)
	await _shot("213-mum-on-ward", mum, func() -> void:
		Autoplay.until(mum, func() -> bool: return mum.mode == "walk" and mum.place == "ward",
			Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
		mum._toasts.clear()
		mum.feelings.start_mum()
		for frame in int((WardFeelings.SIDE_TIMEOUT + 1.0) * 30.0):
			mum.update(1.0 / 30.0)
			if mum.story.is_playing() and mum.talk_ui.line_text().length() > 0:
				break
		Autoplay.until(mum, func() -> bool: return mum.talk_ui.is_choosing(), Callable(), null, 30.0)
		Speech.stop()
		mum.settle_camera()
		mum.set_process(false))
	# The morning after a short night: how long you slept, and the tip from chai.
	var tired := Ward.new(sample_profile_on_ward(12, ["beds_checked", "casualty_intro"]))
	tired.profile.set_count("hospital_seed", 2026)
	Life.go_to_bed(tired.profile, 11, 25 * 60 + 40, false)
	await _shot("214-morning-tired", tired, func() -> void:
		Autoplay.until(tired, func() -> bool: return tired.mode == "walk" and tired.place == "ward",
			Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
		for frame in 60:
			tired.update(1.0 / 30.0)
		tired.settle_camera()
		tired.set_process(false))
	# Mum's texts when home hasn't heard from you.
	await _phone_shot("215-phone-mum", 12, 13 * 60 + 40, [], func(w: Ward, p: PhonePanel) -> void:
		Life.go_to_bed(w.profile, 5, 23 * 60, true)
		# Three mornings without a call: she escalates.
		for day in [7, 8, 9]:
			w.profile.set_count(Life.NAG + str(day), day - 5)
		PhoneBook.forget()
		p.open_chat("mum"))


## 1.47.0: what the doctor sees through their own eyes, and people's moods.
func _own_eyes_shots() -> void:
	# The washroom mirror, trying a feeling on.
	var alone := Node3D.new()
	var mirror := MirrorMoment.new("code_lost", sample_profile_on_ward(12))
	await _shot("262-mirror", alone, func() -> void:
		mirror.begin(alone)
		mirror.settle()
		mirror.try_on("guilty")
		for frame in 30:
			mirror.tick(1.0 / 30.0))
	# The gate on the first morning: a tea, and a question.
	var gate := WalkScreen.new(sample_profile(), "gate")
	await _shot("263-gate", gate, func() -> void: _walk_until(gate.walk, 0))
	# Three in the morning, and somebody on the bench.
	var night_doctor := sample_profile_on_ward(6)
	night_doctor.minutes = 27 * 60 + 4
	var night := WalkScreen.new(night_doctor, "night")
	await _shot("264-night-corridor", night, func() -> void: _walk_until(night.walk, 0))
	# The door with the family behind it.
	var family := WalkScreen.new(sample_profile_on_ward(12), "family")
	await _shot("265-family-door", family, func() -> void: _walk_until(family.walk, 0))
	# Sister Grace is cross, and has done the round alone.
	var cross_doctor := sample_profile_on_ward(12, ["beds_checked"])
	cross_doctor.relationships["grace"] = 8
	var cross := Ward.new(cross_doctor)
	await _shot("266-cross-card", cross, func() -> void:
		Autoplay.until(cross, func() -> bool: return cross.mode == "walk" and cross.place == "ward",
			Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
		cross._toasts.clear()
		cross.feelings._show_card("grace_round", null)
		cross.settle_camera()
		cross.set_process(false))


## A card opened on the ward, as it comes on a given day.
func _card_shot(shot_name: String, doctor: PlayerProfile, id: String, after: Callable = Callable()) -> void:
	var ward := Ward.new(doctor)
	await _shot(shot_name, ward, func() -> void:
		Autoplay.until(ward, func() -> bool: return ward.mode == "walk" and ward.place == "ward",
			Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
		ward._toasts.clear()
		ward.feelings._show_card(id, null)
		if after.is_valid():
			after.call(ward.feelings.moment_card())
		ward.settle_camera()
		ward.set_process(false))


## The career's own part (1.48.0): somebody at the review's door, a piece of
## something the doctor began, a kindness, a dare, Mum's question and the page
## a goal leaves.
## A doctor on three hours' sleep, and the glass of chai on the counter:
## offered, then in the hand.
func _chai_shots() -> void:
	for drunk: bool in [false, true]:
		var doctor := sample_profile_on_ward(12)
		Life.go_to_bed(doctor, 11, 24 * 60 + 150, false)
		var ward := Ward.new(doctor)
		var picture := "274-two-hours" if drunk else "273-chai"
		await _shot(picture, ward, func() -> void:
			WardFeelings.hold = true
			var bot := Autoplay.pick_tones(["Patient first", "Honest", "Calm"])
			Autoplay.until(ward, func() -> bool: return ward.mode == "walk", bot)
			ward.player.position = Vector3(Ward.DESK.x - 1.4, 0, Ward.DESK.z + 2.2)
			if drunk:
				ward._walk_to_glass()
				for frame in 200:
					if not Life.glass_today(doctor):
						ward.update(1.0 / 30.0)
				if not Life.glass_today(doctor):
					push_error("274-two-hours: nobody drank it")
			for frame in 14:
				ward.update(1.0 / 30.0)
			ward.settle_camera()
			ward.set_process(false)
			WardFeelings.hold = false)


func _your_career_shots() -> void:
	var review_doctor := sample_profile_on_ward(13)
	review_doctor.relationships["tom"] = 92
	var review := Ward.new(review_doctor)
	await _shot("267-at-the-door", review, func() -> void:
		var words := str(Spine.data()["guests"]["tom"][0][1]["text"]).left(24)
		if not Autoplay.until(review, func() -> bool: return review.talk_ui.is_typing() and review.talk_ui.line_text().begins_with(words),
				Autoplay.pick_tones(["Patient first", "Honest", "Calm"])):
			push_error("267-at-the-door: nobody came")
		review.talk_ui.finish_typing()
		review.settle_camera()
		review.set_process(false))
	var bench := sample_profile_on_ward(14, ["night_sat"])
	bench.set_count(Web.FROM + "bench", 6)
	await _card_shot("268-because-you-sat", bench, "bench_1a")
	await _card_shot("269-the-other-list", sample_profile_on_ward(12), "kind_list")
	await _card_shot("270-a-small-bet", sample_profile_on_ward(12), "dare_sethi")
	var chief := sample_profile_on_ward(30, ["ending_chief"])
	chief.set_count(Web.FROM + "goal", 29)
	await _card_shot("271-what-do-you-want", chief, Chase.ASK)
	var there := sample_profile_on_ward(68, ["ending_chief", "goal_home"])
	var days := {"goal_ask": 30, "home_1": 33, "home_2": 40, "home_3": 48, "home_4": 58}
	for id: String in days:
		there.set_count("moment_" + id, int(days[id]))
	await _card_shot("272-medium", there, "home_5", func(card: MomentCard) -> void:
		card.choose("road")
		card.done_button.pressed.emit())


## Walks on by itself till the walk's n-th question is on the glass.
func _walk_until(walk: EyesWalk, question: int) -> void:
	walk.settle()
	var asked := 0
	for frame in 9000:
		if not walk.choices.is_empty():
			if asked == question:
				for more in 20:
					walk.tick(1.0 / 30.0)
				return
			asked += 1
			walk.choose(0)
		elif not walk.held():
			walk._keys = true
		walk.tick(1.0 / 30.0)
	push_error("the walk never reached its question")


## An old man in casualty, in a cubicle, and the moment open with him.
static func _moment_waiting(ward: Ward) -> MomentCard:
	_into_casualty(ward)
	var patient := _made_until(ward, "pneumonia", func(made: ShiftPatient) -> bool:
		return made.sex() == "m" and made.age >= 66 and made.triage() != "red")
	ward.shift.patients.append(patient)
	ward.shift.take(patient)
	WardFeelings.hold = false
	ward.feelings.on_event({"kind": "moment", "moment": "photo", "patient": patient, "text": ""})
	WardFeelings.hold = true
	WardTalk.hold = true
	for frame in 30:
		ward.update(1.0 / 30.0)
	Speech.stop()
	ward._toasts.clear()
	ward.settle_camera()
	if ward.feelings.moment_card() == null:
		push_error("The moment never opened")
	return ward.feelings.moment_card()


## The crises on their story days: [shot, day, step on show, answers given].
const CRISIS_SHOTS := [["151-crisis-power-cut", 20, 0, 0], ["152-crisis-ramesh", 10, 1, 0], ["153-crisis-crowd", 24, 2, 0],
	["154-crisis-donors", 17, 0, 2], ["155-crisis-insurance", 14, 0, 2], ["156-crisis-snakebite", 16, 0, 0],
	["157-crisis-dengue", 15, 0, 3], ["158-crisis-inspection", 26, 0, 3]]


func _crisis_shots(careful: Callable) -> void:
	for entry: Array in CRISIS_SHOTS:
		await _ward_shot(str(entry[0]), int(entry[1]), [], "crisis", _crisis_at.bind(int(entry[2]), int(entry[3])), careful)


## A crisis on the given step with that many answers picked so far.
static func _crisis_at(ward: Ward, step: int, given: int) -> bool:
	if not ward.view is CrisisView or ward.view.result_open():
		return false
	var crisis := ward.view.task as CrisisTask
	if crisis.step_index != step:
		return false
	var count := 0
	match crisis.kind():
		"one":
			count = 0 if str(crisis.picked).is_empty() else 1
		_:
			count = (crisis.picked as Dictionary).size() if crisis.picked is Dictionary else (crisis.picked as Array).size()
	return count >= given


## The drug chart with a line already flagged: the list, or the reasons.
static func _chart_at(ward: Ward, picking: bool) -> bool:
	if not ward.view is ChartView:
		return false
	var chart := ward.view.task as ChartTask
	return chart.verdicts.size() >= 1 and chart.selected.is_empty() != picking


## A ward day from a beat (or from the start) played up to a moment.
func _ward_shot(shot_name: String, day: int, flags: Array, from_beat: String, moment: Callable, picker: Callable) -> void:
	var ward := Ward.new(sample_profile_on_ward(day, flags))
	await _shot(shot_name, ward, func() -> void:
		if not from_beat.is_empty():
			Autoplay.skip_to(ward, from_beat)
		if not Autoplay.until(ward, moment.bind(ward), picker, AutoPlayer.new()):
			push_error("The ward never reached %s" % shot_name)
		var step := 1.0 / 30.0
		for frame in 90:
			if ward.view != null:
				ward.view._type_coach(step)
		if ward.mode == "end":
			ward.overlay.tick(1.0)
		ward.settle_camera()
		ward.set_process(false))


## The doctor on the ward: the operation done, some of the week played.
static func sample_profile_on_ward(day: int, flags: Array = []) -> PlayerProfile:
	var doctor := sample_profile_on_theatre_day()
	for flag: String in ["op_rohit_done", "op_rohit_won"] + flags:
		doctor.set_flag(flag)
	doctor.record_score("appendix", 91)
	doctor.day = day
	doctor.minutes = PlayerProfile.DAY_START
	doctor.total_xp = 760 + 260 * (day - 4)
	if day >= WardStory.FIRST_DAY:
		# Eight months on: a Junior Resident with the first week behind them.
		for flag: String in ["promoted", "rohit_honest", "rider_treated", "beds_saved", "jump_%d" % WardStory.FIRST_DAY]:
			doctor.set_flag(flag)
		doctor.rank_held = Rank.JUNIOR_RESIDENT
		doctor.total_xp = 2400 + 250 * (day - WardStory.FIRST_DAY)
	if day >= 14:
		# A year on: a Senior Resident, the Junior year behind them.
		for flag: String in ["op_raju_won", "credit_proof", "sethi_apology", "jump_14"]:
			doctor.set_flag(flag)
		doctor.rank_held = Rank.SENIOR_RESIDENT
		doctor.total_xp = LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[Rank.SENIOR_RESIDENT]) + 300 * (day - 14)
	if day >= 19:
		# Three months on: a Surgeon, the Senior year behind them.
		for flag: String in ["op_gomes_won", "nanda_called", "op_imran_won", "mm_credit_zoya", "vote_night_doctor", "jump_19"]:
			doctor.set_flag(flag)
		doctor.rank_held = Rank.SURGEON
		doctor.total_xp = LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[Rank.SURGEON]) + 400 * (day - 19)
	if day >= 24:
		# Six months on: Head of Department, the Surgeon's months behind them.
		for flag: String in ["op_kurup_won", "kurup_told_now", "candour_together", "kurup_promise", "count_rule", "sethi_fair",
				"bus_triage_right", "hod_talk", "jump_24"]:
			doctor.set_flag(flag)
		doctor.rank_held = Rank.HEAD_OF_DEPARTMENT if day < 28 else Rank.CHIEF
		doctor.total_xp = LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[doctor.rank_held]) + 400 * (day - 24)
	return doctor


## The theatre day played from the start (replies picked by picker, tasks
## by a robot of the given quality) up to a moment.
func _day_shot(shot_name: String, moment: Callable, picker: Callable, quality: String = "good") -> void:
	var theatre := Theatre.new(sample_profile_on_theatre_day())
	theatre.operation_setup = {"complication": "bleeding"}
	await _shot(shot_name, theatre, func() -> void:
		var bot := AutoPlayer.new()
		bot.quality = quality
		if not Autoplay.until(theatre, moment.bind(theatre), picker, bot):
			push_error("The theatre day never reached %s" % shot_name)
		_hold_theatre(theatre))


## The operation played well from the time-out up to a moment (or to its
## score card when the moment never comes), bleeding as the complication.
func _op_shot(shot_name: String, moment: Callable) -> void:
	var theatre := Theatre.new(sample_profile_on_theatre_day())
	theatre.operation_setup = {"complication": "bleeding", "lose_swab": 1}
	await _shot(shot_name, theatre, func() -> void:
		Autoplay.skip_to(theatre, "operation", ["rohit_allergy_known"], 92)
		var bot := AutoPlayer.new()
		var step := 1.0 / 30.0
		for frame in 7200:
			if theatre.view == null or theatre.view.result_open():
				break
			if bool(moment.call(theatre.operation)):
				break
			bot.step(theatre.view, step)
			theatre.update(step)
		_hold_theatre(theatre))


## Lets the coach finish typing, the wound and hands catch up and the camera
## settle, without moving the story or the operation on.
func _hold_theatre(theatre: Theatre) -> void:
	var step := 1.0 / 30.0
	for frame in 90:
		if theatre.view != null:
			theatre.view._type_coach(step)
			var station := theatre.station_for(theatre.active)
			if station != null:
				station.show_task(theatre.view.task, step)
	theatre.settle_camera()
	theatre.set_process(false)


## The doctor on Day 3: training finished, the theatre day ahead.
static func sample_profile_on_theatre_day() -> PlayerProfile:
	var doctor := sample_profile_in_lab()
	for id: String in ["history", "instruments", "iv", "stitch"]:
		doctor.set_flag("trained_" + id)
	doctor.set_flag("training_done")
	doctor.record_score("history", 81)
	doctor.record_score("instruments", 88)
	doctor.record_score("iv", 70)
	doctor.record_score("stitch", 84)
	doctor.day = 3
	doctor.minutes = PlayerProfile.DAY_START
	doctor.total_xp = 610
	return doctor


## A task played well by the robot up to a moment (or to its score card when
## the moment never comes), then held still for the picture.
func _task_shot(shot_name: String, id: String, moment: Callable) -> void:
	var lab := SkillsLab.new(sample_profile_in_lab())
	await _shot(shot_name, lab, func() -> void:
		if not Autoplay.go_to_task(lab, id):
			push_error("The %s station never opened" % id)
			return
		Autoplay.play_task(lab, func() -> bool: return bool(moment.call(lab.view.task)) or lab.view.result_open())
		# Let the camera, the coach's typing and the result card settle.
		for frame in 90:
			if not lab.view.result_open() and lab.view.task.finished:
				lab.update(1.0 / 30.0)
				continue
			lab.view._type_coach(1.0 / 30.0)
		lab.settle_camera()
		lab.set_process(false))


## Between two days: the save has moved on to the next morning and a drill
## waits in the skills lab before it.
static func _drill_profile(day: int) -> PlayerProfile:
	var doctor := sample_profile_on_ward(day)
	doctor.set_flag(Drills.FLAG)
	for id: String in TrainingTask.IDS:
		doctor.record_score(id, 78)
	return doctor


## The doctor on Day 2, welcomed, with the sink and the monitor done.
static func sample_profile_in_lab() -> PlayerProfile:
	var doctor := sample_profile_at_work()
	for flag in ["day1_grace", "day1_patient", "day1_iyer", "lab_welcome", "trained_scrub", "trained_monitor"]:
		doctor.set_flag(flag)
	doctor.day = 2
	doctor.minutes = PlayerProfile.DAY_START + 20
	doctor.total_xp = 240
	doctor.record_score("scrub", 92)
	doctor.record_score("monitor", 74)
	return doctor


static func sample_profile_at_work() -> PlayerProfile:
	var doctor := sample_profile()
	doctor.opening_seen = true
	doctor.set_flag("met_iyer")
	return doctor


## A moment from the opening story: plays forward until the moment, then
## holds still for the picture.
func _opening_shot(shot_name: String, moment: Callable, reply: int = 2) -> void:
	var opening := Opening.new(sample_profile())
	await _shot(shot_name, opening, func() -> void:
		if not Autoplay.until(opening, moment.bind(opening), reply):
			push_error("The opening never reached %s" % shot_name)
		opening.set_process(false))


## The doctor used in every screenshot.
static func sample_profile() -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Asha Verma"
	doctor.address_form = "last"
	doctor.day = 1
	doctor.created = true
	var look := AvatarConfig.new()
	look.skin = 5
	look.hair_style = 7
	look.hair_colour = 1
	look.face = 1
	look.eyes = 1
	look.brows = 4
	look.scrubs = 0
	doctor.avatar = look
	return doctor


func _wanted(shot_name: String) -> bool:
	if _only.is_empty():
		return true
	for part in _only.split(","):
		if not part.is_empty() and shot_name.contains(part):
			return true
	return false


func _shot(shot_name: String, node: Node, prepare: Callable = Callable()) -> void:
	if not _wanted(shot_name):
		node.free()
		return
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()
	root.add_child(node)
	await process_frame
	if prepare.is_valid():
		prepare.call()
	for frame in FRAMES_TO_SETTLE:
		await process_frame
	# Finish any fades and pops in the interface.
	for running in get_processed_tweens():
		running.custom_step(30.0)
	# And the move into somebody's own room (Crossing), or the picture is of
	# the last screen falling away.
	if is_instance_valid(Crossing.now):
		Crossing.now.queue_free()
		Crossing.now = null
		await process_frame
	if OS.has_environment("STORE_PICTURES") and node is Ward:
		# For the App Store: the same scene, without the day's messages over it.
		for part: Control in [node.hud._pager, node.hud._banner]:
			if part != null:
				part.visible = false
	# Hold every character still: eyes open, gestures finished.
	for found in node.find_children("*", "AvatarRig", true, false):
		var rig := found as AvatarRig
		rig.blink_every = 0.0
		# A limp body lies the way it fell.
		if rig.ragdoll == null:
			rig.settle()
	await process_frame
	var path := _out.path_join("%s-%s.png" % [_prefix, shot_name])
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
	# Every list showing must scroll under a finger, a wheel and a trackpad.
	for problem: String in AutoPlayer.audit_scrolls(root):
		print("SCROLL %s: %s" % [shot_name, problem])

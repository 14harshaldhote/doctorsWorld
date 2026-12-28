class_name Main
extends Node
## Runs the game: loads the save, then moves between the title screen, the
## new-career steps (name, look), the opening story and the hospital.

## Set between the opening and the doors: the walk from the gate is next.
const GATE_DUE := "seen_gate_due"

var store := SaveStore.new()
var settings_path := GameSettings.DEFAULT_PATH
var profile: PlayerProfile
## The career being made on the name and look screens, or null. It takes the
## place of the one under way only once it has a name and a face
## (_begin_career), so going back, or closing the game halfway, loses nothing.
var starting: PlayerProfile
var has_save := false
## A line for the title screen about what happened to the save ("" if all
## was well), shown once.
var save_notice := ""
var screen: Node
var music: Music
## A dark curtain that lifts after every change of screen.
var _curtain: ColorRect


func _ready() -> void:
	# Every scrolling list follows a finger, whatever it holds.
	TouchScroll.watch(get_tree())
	VoiceBank.warm()
	var loaded := store.load_or_start()
	profile = loaded["profile"]
	if loaded["outcome"] in [SaveStore.Outcome.LOADED, SaveStore.Outcome.RESTORED]:
		profile.claim_unnamed()
	has_save = loaded["outcome"] in [SaveStore.Outcome.LOADED, SaveStore.Outcome.RESTORED] and profile.created
	save_notice = notice_for(loaded)
	var had_settings := FileAccess.file_exists(settings_path)
	GameSettings.current = GameSettings.load_from(settings_path)
	if not had_settings and has_save and not profile.sound_on:
		# Sound was switched off before there were separate volumes.
		for bus: String in GameSettings.BUSES:
			GameSettings.current.set_volume(bus, 0.0)
	SettingsPanel.save_path = settings_path
	GameSettings.current.apply(get_window())
	_note_play()
	music = Music.new()
	music.name = "Music"
	add_child(music)
	Music.player = music
	Sfx.host = self
	var layer := CanvasLayer.new()
	layer.name = "Curtain"
	layer.layer = 100
	add_child(layer)
	_curtain = ColorRect.new()
	_curtain.color = Color(0.02, 0.07, 0.09, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(UiKit.fill(_curtain))
	show_title()


## What to tell the player about their save, from SaveStore.load_or_start.
static func notice_for(loaded: Dictionary) -> String:
	var reason := str(loaded.get("reason", ""))
	var back: bool = loaded.get("outcome") == SaveStore.Outcome.RESTORED
	match reason:
		"tampered":
			return ("Your save was edited outside the game, so it's been put aside. You're back at your last honest "
				+ "save. Medicine has no cheat codes either.") if back else ("Your save was edited outside the game, "
				+ "so it's been put aside and a new career starts. Medicine has no cheat codes either.")
		"corrupt":
			return "Your save was damaged, so you're back at your last good one." if back \
				else "Your save couldn't be read, so it's been put aside and a new career starts."
		"newer_version":
			return "Your save is from a newer version of the game. Update to carry on; it's been kept safe."
	return ""


## A line being read aloud stops when the game goes to the background, and
## the reminders are brought up to date. Coming back counts as a session.
## While another window is in front the game slows right down (FrameBudget).
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		FrameBudget.set_away(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		FrameBudget.set_away(false)
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		Speech.stop()
		_keep_place()
		if profile != null:
			Reminders.refresh(profile)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		FrameBudget.set_away(false)
		_note_play()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if not go_back():
			get_tree().quit()


## An Android phone's back button, or its swipe from the edge. It closes
## what is open, goes one screen back, or pauses, and never throws a day
## away. False when there is nothing left to go back from: the first screen.
func go_back() -> bool:
	if screen is TitleScreen:
		return (screen as TitleScreen).step_back()
	if screen is NameScreen:
		(screen as NameScreen).back_pressed.emit()
	elif screen is AvatarCreator:
		(screen as AvatarCreator).back_pressed.emit()
	else:
		# In the hospital it is a keyboard's Esc (LobbyHud).
		for down: bool in [true, false]:
			var key := InputEventAction.new()
			key.action = &"ui_cancel"
			key.pressed = down
			Input.parse_input_event(key)
	return true


## Remembers when the player plays (for the reminders' hour) and writes a
## fresh reminder plan, which replaces any still waiting.
func _note_play() -> void:
	if Reminders.supported():
		Reminders.note_play(GameSettings.current)
		GameSettings.current.save_to(settings_path)
	Reminders.refresh(profile)


func _exit_tree() -> void:
	Speech.stop()
	if Music.player == music:
		Music.player = null
	if Sfx.host == self:
		Sfx.host = null


func _swap(next: Node) -> void:
	Speech.stop()
	var changing := screen != null
	if screen != null:
		remove_child(screen)
		screen.queue_free()
	screen = next
	add_child(next)
	if _curtain != null and changing:
		_lift_curtain()


## The new screen fades in from dark, quicker with Reduce motion on.
func _lift_curtain() -> void:
	_curtain.color.a = 1.0
	var lift := _curtain.create_tween()
	lift.tween_property(_curtain, "color:a", 0.0, 0.2 if GameSettings.current.reduce_motion else 0.45) \
		.set_trans(Tween.TRANS_SINE)


func show_title() -> void:
	starting = null
	var title := TitleScreen.new(profile if has_save else null, save_notice)
	save_notice = ""
	title.new_career_pressed.connect(_on_new_career)
	title.continue_pressed.connect(show_hospital)
	title.practice_pressed.connect(show_practice)
	_swap(title)


## The practice theatre, for anybody, with or without a career. A career
## keeps only what was said in it.
func show_practice() -> void:
	var practice := PracticeTheatre.new(profile if has_save else null)
	if has_save:
		practice.save_requested.connect(_save)
	practice.menu_choice.connect(func(_choice: String) -> void: show_title())
	practice.day_finished.connect(show_title)
	_swap(practice)


## A new doctor's name and look come first. The career under way stays
## exactly as it is until they are done.
func _on_new_career() -> void:
	starting = PlayerProfile.new()
	# The name box starts empty, not with the sample doctor's name.
	starting.name = ""
	show_name()


## The new doctor is ready: the career being left keeps its diary for the
## next locker and one last copy of its save, and the new one is saved.
func _begin_career() -> void:
	if starting == null:
		return
	if has_save:
		Legacy.keep_career(profile, Endings.chosen(profile) if Endings.career_over(profile) else "")
		store.keep_previous()
	profile = starting
	starting = null
	profile.set_flag(Legacy.OLD_DIARY, not Legacy.last_career().is_empty())
	profile.created = true
	_save()
	show_hospital()


## editing is true when changing the name of a career under way (the pause
## menu, or a name an old version half filled in): both buttons go back to
## the hospital, and the name counts as looked over either way.
func show_name(editing: bool = false) -> void:
	var naming := NameScreen.new(profile if editing or starting == null else starting, editing)
	if editing:
		naming.back_pressed.connect(show_title if profile.name.is_empty() else _on_name_done)
		naming.next_pressed.connect(_on_name_done)
	else:
		naming.back_pressed.connect(show_title)
		naming.next_pressed.connect(show_creator.bind(false))
	_swap(naming)


func _on_name_done() -> void:
	profile.name_checked = true
	_save()
	show_hospital()


## editing is true when changing the look from the pause menu.
func show_creator(editing: bool) -> void:
	var creator := AvatarCreator.new(profile if editing or starting == null else starting)
	creator.back_pressed.connect(show_hospital if editing else show_name)
	creator.done_pressed.connect(_on_look_done if editing else _begin_career)
	_swap(creator)


func _on_look_done() -> void:
	_save()
	show_hospital()


## Graduation, the letter and the first morning, with the player's own doctor.
func show_opening() -> void:
	var opening := Opening.new(profile)
	opening.finished.connect(_on_opening_finished)
	_swap(opening)


func _on_opening_finished(_skipped: bool) -> void:
	profile.opening_seen = true
	if not OwnEyes.hold:
		profile.set_flag(GATE_DUE)
	_save()
	show_hospital()


## The first Monday through the doctor's own eyes, from the tea stall to the
## doors (EyesWalk), before the hall.
func show_gate() -> void:
	var gate := WalkScreen.new(profile, "gate")
	gate.finished.connect(func() -> void:
		profile.set_flag(GATE_DUE, false)
		_save()
		show_hospital())
	_swap(gate)


## The hospital. A career that has not seen the opening plays it first, and
## Day 1 starts with Dr. Iyer at the door until the player has met her.
## Day 2 is the skills lab, Day 3 is Rohit's operation, and from Day 4 the
## doctor works on the surgical ward: a week of patients, a night on call
## and the review that makes them a Junior Resident, then (Day 9, eight
## months later) the Junior Resident's operations, up to Senior Resident.
func show_hospital() -> void:
	if profile.needs_name_check() or profile.needs_gender():
		# A career from before 1.18.1 whose name kept part of the sample one,
		# or from before 1.23.0, which never said who the doctor is.
		show_name(true)
		return
	if not profile.opening_seen:
		show_opening()
		return
	if profile.has_flag(GATE_DUE) and profile.day == 1:
		show_gate()
		return
	# The first open of a new real-world day pays a little XP, on a card
	# over the day's screen (claimed before the screen takes its morning
	# snapshot, so the XP survives a restart of the day).
	var reward := DailyReward.claim(profile)
	_show_hospital_screen()
	if not reward.is_empty():
		_save()
		welcome_back(reward)


## The card for a new day's XP, over the screen, which waits until it closes.
func welcome_back(reward: Dictionary) -> WelcomeCard:
	var card := WelcomeCard.new(reward, Recap.of(profile))
	var paused := screen
	if paused != null:
		paused.process_mode = Node.PROCESS_MODE_DISABLED
	card.closed.connect(func() -> void:
		if paused != null and is_instance_valid(paused) and paused == screen:
			paused.process_mode = Node.PROCESS_MODE_INHERIT)
	add_child(card)
	return card


func _show_hospital_screen() -> void:
	# A career that has ended (Endings) shows its last page, and nothing else.
	if Endings.career_over(profile):
		show_ending()
		return
	# The evening after a day on the ward comes before anything else.
	if Life.evening_due(profile, profile.day - 1):
		show_evening(profile.day - 1)
		return
	if profile.has_flag(Drills.FLAG):
		if not Drills.planned(profile, profile.day).is_empty():
			show_drill()
			return
		profile.set_flag(Drills.FLAG, false)
	if profile.day == 1 and profile.has_flag("day1_iyer"):
		# Day 1 was finished before the skills lab existed.
		_start_day(2)
		return
	if profile.day == 3 and profile.has_flag("op_rohit_done"):
		# The operation was finished but the day was not.
		_start_day(4)
		return
	if profile.day == 3:
		show_theatre()
		return
	for jump_day: int in WardStory.jump_days():
		if profile.day > jump_day and not profile.has_flag("jump_%d" % jump_day):
			# Saved on a quiet day before these months existed (the Junior
			# Resident's, the Senior Resident's): start them from their first day.
			_start_day(jump_day)
			return
	if profile.day >= Ward.FIRST_DAY:
		show_ward()
		return
	if profile.day >= 2:
		show_skills_lab()
		return
	var lobby := Lobby.new(profile, not profile.has_flag("met_iyer"))
	lobby.save_requested.connect(_save)
	lobby.menu_choice.connect(_on_menu_choice)
	lobby.day_finished.connect(_on_day_finished)
	_swap(lobby)


## The page a career's ending leaves (Endings): from there, a second career
## or the title.
func show_ending() -> void:
	var page := EndingScreen.new(profile)
	page.new_career_pressed.connect(_on_new_career)
	page.title_pressed.connect(show_title)
	_swap(page)


## Day 2: six training stations with Dr. Iyer, Sister Grace and Tom.
func show_skills_lab() -> void:
	var lab := SkillsLab.new(profile)
	lab.save_requested.connect(_save)
	lab.menu_choice.connect(_on_menu_choice)
	lab.day_finished.connect(_on_day_finished)
	_swap(lab)


## Day 3: Rohit's appendectomy, from consent on the ward to his mother after.
func show_theatre() -> void:
	var theatre := Theatre.new(profile)
	theatre.save_requested.connect(_save)
	theatre.menu_choice.connect(_on_menu_choice)
	theatre.day_finished.connect(_on_day_finished)
	_swap(theatre)


## The evening after a day on the ward (stage 27): chai, the hostel, a call
## home, a party; bed decides how the doctor sleeps.
func show_evening(finished: int) -> void:
	var evening := Evening.new(profile, finished, profile.count(Life.LEFT))
	evening.finished.connect(_on_evening_finished)
	_swap(evening)


func _on_evening_finished() -> void:
	_save()
	show_hospital()


## Between two days (Days 3 to 27): one station in the skills lab, a true
## story from medicine and free XP, then the next day. Before every seventh
## day the week's worst case comes back with Dr. Iyer, and from Day 18 Zoya
## asks to be taught (Drills.planned).
func show_drill() -> void:
	var plan := Drills.planned(profile, profile.day)
	var lab := SkillsLab.new(profile, str(plan.get("station", "")), plan)
	lab.save_requested.connect(_save)
	lab.menu_choice.connect(_on_menu_choice)
	lab.drill_finished.connect(_on_drill_finished)
	_swap(lab)


func _on_drill_finished() -> void:
	profile.set_flag(Drills.FLAG, false)
	_save()
	show_hospital()


## Day 4 onwards: the surgical ward.
func show_ward() -> void:
	var ward := Ward.new(profile)
	ward.save_requested.connect(_save)
	ward.menu_choice.connect(_on_menu_choice)
	ward.day_finished.connect(_on_day_finished)
	_swap(ward)


func _on_day_finished() -> void:
	var finished := profile.day
	_close_day(finished)
	if Reminders.should_ask(GameSettings.current, finished):
		ask_about_reminders(finished)
		return
	show_hospital()


## The day is over: the save moves on to the next morning straight away
## (with a drill waiting before it from Day 3 to Day 27), so closing the
## game now never means playing the day again.
func _close_day(finished: int) -> void:
	if profile.day != finished:
		return
	if finished == Endings.DAY and not Endings.chosen(profile).is_empty():
		Legacy.see(Endings.chosen(profile))
	if Endings.career_over(profile):
		# The last day of a career that has ended: its page now (there is no
		# evening), and the diary kept for whoever has the locker next.
		Life.day_closed(profile, finished, profile.minutes)
		Diary.write(profile, finished)
		Legacy.keep_career(profile, Endings.chosen(profile))
		_save()
		return
	Life.day_closed(profile, finished, profile.minutes)
	# A day with no evening after it (the first days, a night shift) has its
	# diary page now; the others get theirs at bedtime.
	if not Life.has_evening(finished):
		Diary.write(profile, finished)
	profile.day = finished + 1
	profile.minutes = PlayerProfile.DAY_START
	Bookmark.clear(profile)
	profile.set_flag(Drills.FLAG, not Drills.planned(profile, profile.day).is_empty())
	_save()


## After the first day (and the first review): would the player like a page
## when patients are waiting? The next day starts once they answer.
func ask_about_reminders(finished: int) -> ReminderAsk:
	var ask := ReminderAsk.new()
	ask.answered.connect(func(yes: bool) -> void:
		Reminders.answer(GameSettings.current, profile, finished, yes)
		GameSettings.current.save_to(settings_path)
		_close_day(finished)
		show_hospital())
	add_child(ask)
	return ask


func _start_day(day: int) -> void:
	profile.day = day
	profile.minutes = PlayerProfile.DAY_START
	_save()
	show_hospital()


## The doctor's place in the middle of a day on the ward is kept as the game
## is closed, goes to the back, or is left for another screen.
func _keep_place() -> void:
	if screen is Ward:
		(screen as Ward).keep_place()


func _on_menu_choice(choice: String) -> void:
	if choice != "save":
		_keep_place()
	match choice:
		"look":
			show_creator(true)
		"name":
			show_name(true)
		"title":
			show_title()
		"save":
			_save()


func _save() -> void:
	if store.save(profile) == OK:
		has_save = true
	Reminders.refresh(profile)

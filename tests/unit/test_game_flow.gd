extends TestCase
## The screens in order: title, name, look, the opening story, the
## hospital, and back again.

const SAVE := "user://test_flow/save.json"


func _main() -> Main:
	_clear()
	var main := Main.new()
	main.store = SaveStore.new(SAVE)
	main.settings_path = "user://test_flow/settings.json"
	add_node(main)
	return main


func _clear() -> void:
	for file: String in ["save.json", "save.json.tmp", "settings.json", "settings.json.tmp", "save.bak1.json", "save.bak2.json", "save.bak3.json",
			"save.previous.json", "legacy.json", ".install"]:
		var path := "user://test_flow/" + file
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func test_a_fresh_install_shows_the_title_without_continue() -> void:
	var main := _main()
	var title := main.screen as TitleScreen
	expect(title != null, "title screen first")
	expect(title.continue_button == null, "nothing to continue yet")


func test_new_career_runs_name_then_look_then_the_opening_then_hospital() -> void:
	var main := _main()
	(main.screen as TitleScreen).new_career_pressed.emit()
	var naming := main.screen as NameScreen
	expect(naming != null, "name screen after New career")
	naming.name_field.text = "  Kiran   Rao "
	naming._on_name_changed(naming.name_field.text)
	naming._on_form_picked("first")
	expect(naming.next_button.disabled, "Next waits for who the doctor is")
	naming._on_gender_picked("man")
	naming._on_next()
	var creator := main.screen as AvatarCreator
	expect(creator != null, "avatar creator after the name")
	expect_equal(main.starting.name, "Kiran Rao", "name tidied")
	creator._pick("hair_style", 4)
	creator._pick("glasses", 2)
	creator._on_done()
	var opening := main.screen as Opening
	expect(opening != null, "the opening story after the look")
	opening.update(0.5)
	opening.skip()
	var lobby := main.screen as Lobby
	expect(lobby != null, "hospital after the opening")
	expect(main.profile.opening_seen, "the opening is not shown twice")
	expect(lobby.arrival and lobby.story.is_playing(), "Dr. Iyer meets the new doctor at the door")
	var saved := SaveStore.new(SAVE).load_or_start()
	expect_equal(saved["outcome"], SaveStore.Outcome.LOADED, "a save was written")
	var profile: PlayerProfile = saved["profile"]
	expect_equal(profile.name, "Kiran Rao")
	expect_equal(profile.address_form, "first")
	expect_equal(profile.avatar.hair_style, 4)
	expect_equal(profile.avatar.glasses, 2)
	expect(profile.created, "the career has started")
	expect(profile.opening_seen, "the save remembers the opening was seen")
	_clear()


func test_a_new_career_starts_with_an_empty_name_box() -> void:
	var main := _main()
	(main.screen as TitleScreen).new_career_pressed.emit()
	var naming := main.screen as NameScreen
	expect_equal(naming.name_field.text, "", "no sample name in the box")
	expect(naming.next_button.disabled, "and nothing to go on with")
	var labels := naming._form_chips.map(func(chip: Button) -> String: return chip.text)
	expect_equal(labels, ["First name", "Last name"], "the choices say what they are")
	for chip: Button in naming._form_chips:
		expect(not chip.button_pressed, "%s is not picked before a name is typed" % chip.text)
	expect_equal(naming._badge_name.text, "Dr. Your Name", "the badge waits for a name")
	naming.name_field.text = "Meera Verma"
	naming._on_name_changed(naming.name_field.text)
	labels = naming._form_chips.map(func(chip: Button) -> String: return chip.text)
	expect_equal(labels, ["Dr. Meera", "Dr. Verma"], "the choices use the typed name")
	expect(naming._form_chips[1].button_pressed and not naming._form_chips[0].button_pressed,
		"last name is picked once a name is typed")
	naming.name_field.text = ""
	naming._on_name_changed("")
	naming._on_form_picked("first")
	expect(naming._form_chips[0].button_pressed, "a tap shows its pick even with the box empty")
	naming.name_field.text = "Meera Verma"
	naming._on_name_changed(naming.name_field.text)
	naming._on_gender_picked("woman")
	naming._on_next()
	expect_equal(main.starting.called(), "Dr. Meera")
	expect(main.starting.name_checked and not main.starting.needs_name_check(),
		"a name typed by the player is never questioned, even one with Verma in it")
	(main.screen as AvatarCreator).back_pressed.emit()
	naming = main.screen as NameScreen
	expect_equal(naming.name_field.text, "Meera Verma", "back from the look keeps what was typed")
	expect(naming._form_chips[0].button_pressed, "and the pick")


func test_an_empty_name_cannot_go_on() -> void:
	var main := _main()
	(main.screen as TitleScreen).new_career_pressed.emit()
	var naming := main.screen as NameScreen
	naming.name_field.text = "   "
	naming._on_name_changed(naming.name_field.text)
	expect(naming.next_button.disabled, "Next is off with no name")
	naming._on_next()
	expect(main.screen == naming, "still on the name screen")


## The game closed and opened again: a new Main on the same files.
func _opened_again() -> Main:
	var main := Main.new()
	main.store = SaveStore.new(SAVE)
	main.settings_path = "user://test_flow/settings.json"
	add_node(main)
	return main


## A career 25 days in, saved the way the game does.
func _long_career() -> Main:
	var main := _main()
	Legacy.path = "user://test_flow/legacy.json"
	main.profile.name = "Kiran Rao"
	main.profile.created = true
	main.profile.opening_seen = true
	main.profile.day = 25
	main.profile.set_flag("met_iyer")
	for jump_day: int in WardStory.jump_days():
		main.profile.set_flag("jump_%d" % jump_day)
	main.profile.diary.append({"d": 24, "t": "The lift worked today. Nobody trusts it."})
	main._save()
	main.show_title()
	return main


func _continue_text(main: Main) -> String:
	var title := main.screen as TitleScreen
	if title == null or title.continue_button == null:
		return ""
	return (title.continue_button.find_child("Detail", true, false) as Label).text


func test_a_new_career_asks_before_the_old_one_is_left() -> void:
	var main := _long_career()
	var title := main.screen as TitleScreen
	expect(title.continue_button.get_index() < title.new_button.get_index(), "Continue comes first")
	title.new_button.pressed.emit()
	expect(main.screen == title and title.leaving != null, "one tap on New career only asks")
	expect((title.leaving.find_child("Headline", true, false) as Label).text.contains("Kiran Rao"), "by name")
	expect((title.leaving.find_child("Body", true, false) as Label).text.contains("Day 25"), "and what is lost")
	title.leaving.stay_button.pressed.emit()
	expect(main.screen == title and title.leaving == null, "keeping it stays on the first screen")
	expect(_continue_text(main).contains("Day 25"))
	title.new_button.pressed.emit()
	title.leaving.leave_button.pressed.emit()
	expect(main.screen is NameScreen, "starting again goes to the name")
	Legacy.path = "user://legacy.json"
	_clear()


func test_going_back_from_a_new_career_keeps_the_old_one() -> void:
	var main := _long_career()
	var before := FileAccess.get_file_as_string(SAVE)
	(main.screen as TitleScreen).new_career_pressed.emit()
	(main.screen as NameScreen).back_pressed.emit()
	expect(_continue_text(main).contains("Kiran Rao"), "back from the name: the old career is still there")
	expect(_continue_text(main).contains("Day 25"))
	(main.screen as TitleScreen).new_career_pressed.emit()
	var naming := main.screen as NameScreen
	naming.name_field.text = "Meera Joshi"
	naming._on_name_changed(naming.name_field.text)
	naming._on_gender_picked("woman")
	naming._on_next()
	expect(main.screen is AvatarCreator)
	# The game is closed on the look screen, and opened again.
	var again := _opened_again()
	expect(_continue_text(again).contains("Kiran Rao"), "closing it halfway loses nothing")
	(main.screen as AvatarCreator).back_pressed.emit()
	(main.screen as NameScreen).back_pressed.emit()
	expect(_continue_text(main).contains("Kiran Rao"), "nor does going back from the look")
	expect_equal(FileAccess.get_file_as_string(SAVE), before, "the save was never touched")
	expect(not FileAccess.file_exists(Legacy.path), "and no diary went into a locker")
	(main.screen as TitleScreen).continue_pressed.emit()
	expect_equal(main.profile.name, "Kiran Rao", "Continue goes on with the old doctor")
	expect_equal(main.profile.day, 25)
	Legacy.path = "user://legacy.json"
	_clear()


func test_a_new_career_takes_over_once_the_doctor_is_ready() -> void:
	var main := _long_career()
	(main.screen as TitleScreen).new_career_pressed.emit()
	var naming := main.screen as NameScreen
	naming.name_field.text = "Meera Joshi"
	naming._on_name_changed(naming.name_field.text)
	naming._on_gender_picked("woman")
	naming._on_next()
	(main.screen as AvatarCreator)._on_done()
	expect(main.screen is Opening, "the new doctor's opening")
	expect_equal(main.profile.name, "Meera Joshi")
	expect(main.profile.has_flag(Legacy.OLD_DIARY), "the old diary is in the locker")
	expect_equal(str(Legacy.last_career().get("name", "")), "Kiran Rao")
	var kept := SaveStore.decode(FileAccess.get_file_as_string(main.store.previous_path()))
	expect_equal((kept["profile"] as PlayerProfile).day, 25, "one last copy of the old career is kept")
	# Closed during the opening, before anything else was saved.
	var again := _opened_again()
	expect(_continue_text(again).contains("Meera Joshi"), "the new career is there when the game opens again")
	Legacy.path = "user://legacy.json"
	_clear()


## Before 1.38.3, New career, Back, Continue played on without a name, and
## the first screen never offered that career again.
func test_a_career_begun_without_a_name_comes_back() -> void:
	var main := _main()
	main.profile.name = ""
	main.profile.opening_seen = true
	main.profile.day = 3
	main.profile.total_xp = 640
	main._save()
	var again := _opened_again()
	expect(_continue_text(again).contains("Day 3"), "it can be continued")
	(again.screen as TitleScreen).continue_pressed.emit()
	var naming := again.screen as NameScreen
	expect(naming != null and naming.find_child("UnnamedNote", true, false) != null, "it asks for the name it missed")
	expect(naming.next_button.disabled)
	naming.back_pressed.emit()
	expect(again.screen is TitleScreen, "back goes to the first screen, not round in a circle")
	(again.screen as TitleScreen).continue_pressed.emit()
	naming = again.screen as NameScreen
	naming.name_field.text = "Kiran Rao"
	naming._on_name_changed(naming.name_field.text)
	naming._on_gender_picked("man")
	naming._on_next()
	expect(again.screen is Theatre, "then on with Day 3")
	expect_equal(again.profile.total_xp >= 640, true, "with everything earned")
	expect(_continue_text(_opened_again()).contains("Kiran Rao"), "and it is there next time")
	_clear()


func test_continue_and_the_pause_menu() -> void:
	var main := _main()
	main.profile.name = "Kiran Rao"
	main.profile.created = true
	main.profile.opening_seen = true
	main.profile.set_flag("met_iyer")
	main._save()
	main.show_title()
	var title := main.screen as TitleScreen
	expect(title.continue_button != null, "continue offered once saved")
	title.continue_pressed.emit()
	expect(main.screen is Lobby, "continue goes to the hospital")
	expect(not (main.screen as Lobby).story.is_playing(), "no second welcome from Dr. Iyer")
	(main.screen as Lobby).menu_choice.emit("look")
	expect(main.screen is AvatarCreator, "change my look opens the creator")
	(main.screen as AvatarCreator).back_pressed.emit()
	expect(main.screen is Lobby, "back from editing returns to the hospital")
	(main.screen as Lobby).menu_choice.emit("name")
	var naming := main.screen as NameScreen
	expect(naming != null and naming.editing, "change my name opens the name box")
	expect_equal(naming.name_field.text, "Kiran Rao", "with the name as it is")
	expect_equal(naming.next_button.text, "Save my name")
	expect(naming.find_child("SampleNote", true, false) == null, "no note about the sample name for a name of one's own")
	naming.name_field.text = "Kiran Mehta"
	naming._on_name_changed(naming.name_field.text)
	naming._on_form_picked("last")
	naming._on_next()
	expect(main.screen is Lobby, "saving the name returns to the hospital")
	expect_equal(main.profile.called(), "Dr. Mehta")
	expect_equal((SaveStore.new(SAVE).load_or_start()["profile"] as PlayerProfile).name, "Kiran Mehta", "and it is saved")
	expect(_texts(main).has("Dr. Kiran Mehta"), "the corner of the screen shows the new name")
	(main.screen as Lobby).menu_choice.emit("name")
	(main.screen as NameScreen).back_pressed.emit()
	expect(main.screen is Lobby and main.profile.name == "Kiran Mehta", "back changes nothing")
	(main.screen as Lobby).menu_choice.emit("title")
	expect(main.screen is TitleScreen, "title screen from the menu")
	_clear()


func _texts(node: Node) -> PackedStringArray:
	var found := PackedStringArray()
	for label in node.find_children("*", "Label", true, false):
		found.append((label as Label).text)
	return found


func _old_career(main: Main, name: String) -> void:
	main.profile.name = name
	main.profile.address_form = "first"
	main.profile.created = true
	main.profile.opening_seen = true
	main.profile.set_flag("met_iyer")
	# As a save from before 1.22.0 loads: not looked over yet.
	main.profile.name_checked = false
	main._save()
	main.show_title()


func test_an_old_career_is_asked_once_who_the_doctor_is() -> void:
	# Saves from before 1.23.0 never said; from Day 9 the story needs it.
	var main := _main()
	_old_career(main, "Kiran Rao")
	main.profile.name_checked = true
	var old := main.profile.to_dict()
	old.erase("gender")
	main.profile = PlayerProfile.from_dict(old)
	main._save()
	main.show_title()
	(main.screen as TitleScreen).continue_pressed.emit()
	var naming := main.screen as NameScreen
	expect(naming != null and naming.editing, "continue first asks")
	expect(naming.find_child("GenderNote", true, false) != null, "with a word on why")
	expect(not (naming.find_child("Back", true, false) as Button).visible, "and no way round it")
	expect(naming.next_button.disabled, "nothing picked for them")
	naming._on_gender_picked("woman")
	naming._on_next()
	expect(main.screen is Lobby, "then the hospital")
	main.show_title()
	(main.screen as TitleScreen).continue_pressed.emit()
	expect(main.screen is Lobby, "asked only once")
	expect_equal((SaveStore.new(SAVE).load_or_start()["profile"] as PlayerProfile).gender, "woman", "and it is saved")
	_clear()


func test_an_old_career_with_half_the_sample_name_is_asked_once() -> void:
	# Before 1.18.1 the box started as "Asha Verma": typing over "Asha" left
	# "Neha Verma", so the badge said Verma though the player typed Neha.
	var main := _main()
	_old_career(main, "Neha Verma")
	(main.screen as TitleScreen).continue_pressed.emit()
	var naming := main.screen as NameScreen
	expect(naming != null and naming.editing, "continue first shows the name to look over")
	expect_equal(naming.name_field.text, "Neha Verma")
	expect(naming.find_child("SampleNote", true, false) != null, "with a word on why")
	naming.name_field.text = "Neha"
	naming._on_name_changed(naming.name_field.text)
	naming._on_next()
	expect(main.screen is Lobby, "then the hospital")
	expect_equal(main.profile.full_title(), "Dr. Neha")
	expect_equal(main.profile.called(), "Dr. Neha")
	expect(not _texts(main).has("Dr. Neha Verma"), "no Verma left on screen")
	main.show_title()
	(main.screen as TitleScreen).continue_pressed.emit()
	expect(main.screen is Lobby, "asked only once")
	var saved: PlayerProfile = SaveStore.new(SAVE).load_or_start()["profile"]
	expect(saved.name == "Neha" and saved.name_checked, "the new name and the mark are saved")
	_clear()


func test_keeping_a_name_with_verma_in_it_is_not_asked_again() -> void:
	var main := _main()
	_old_career(main, "Rohini Verma")
	(main.screen as TitleScreen).continue_pressed.emit()
	var naming := main.screen as NameScreen
	expect(naming != null, "asked")
	expect_equal((naming.find_child("Back", true, false) as Button).text, "Keep it as it is")
	naming.back_pressed.emit()
	expect(main.screen is Lobby, "keeping it goes to the hospital")
	expect_equal(main.profile.name, "Rohini Verma", "the name stays")
	main.show_title()
	(main.screen as TitleScreen).continue_pressed.emit()
	expect(main.screen is Lobby, "and it is not asked again")
	_clear()


func test_an_old_career_with_its_own_name_is_never_asked() -> void:
	var main := _main()
	_old_career(main, "Neha Sharma")
	(main.screen as TitleScreen).continue_pressed.emit()
	expect(main.screen is Lobby, "straight to the hospital")
	_clear()


func test_a_career_that_missed_the_opening_sees_it_on_continue() -> void:
	var main := _main()
	main.profile.name = "Kiran Rao"
	main.profile.created = true
	main._save()
	main.show_title()
	(main.screen as TitleScreen).continue_pressed.emit()
	expect(main.screen is Opening, "the opening plays before the hospital")
	(main.screen as Opening).skip()
	expect(main.screen is Lobby, "then the hospital")
	_clear()


func test_the_end_of_day_one_leads_to_the_skills_lab_on_day_two() -> void:
	var main := _main()
	main.profile.name = "Kiran Rao"
	main.profile.created = true
	main.profile.opening_seen = true
	for flag in ["met_iyer", "day1_grace", "day1_patient"]:
		main.profile.set_flag(flag)
	main.show_hospital()
	var lobby := main.screen as Lobby
	expect(lobby != null, "Day 1 is in the lobby")
	lobby._start_talk("iyer")
	for frame in 4000:
		if not lobby.story.is_playing():
			break
		if lobby.talk_ui.is_choosing():
			lobby.story.choose(0)
		elif not lobby.story.is_busy():
			lobby.talk_ui.tap()
		lobby._process(1.0 / 30.0)
	expect(main.screen == lobby, "a moment to take in the goodbye")
	var hooked := PackedStringArray()
	for frame in 600:
		if main.screen != lobby:
			break
		if lobby.overlay.end_card_open():
			hooked = lobby.overlay.end_card_lines()
			lobby.overlay.skip_end_card()
		lobby._process(1.0 / 30.0)
	expect(" ".join(hooked).contains("Tomorrow: the skills lab"), "the day ends on a card about tomorrow (%s)" % [hooked])
	var lab := main.screen as SkillsLab
	expect(lab != null, "then Day 2 starts in the skills lab")
	expect_equal(main.profile.day, 2)
	expect_equal(main.profile.clock_text(), "07:00", "at seven sharp")
	expect(lab != null and lab.mode == "story", "with a welcome")
	var saved: PlayerProfile = SaveStore.new(SAVE).load_or_start()["profile"]
	expect_equal(saved.day, 2, "the new day is saved")
	main.show_title()
	(main.screen as TitleScreen).continue_pressed.emit()
	expect(main.screen is SkillsLab, "continue returns to the lab")
	_clear()


func test_a_save_that_finished_day_one_before_the_lab_moves_on() -> void:
	var main := _main()
	main.profile.name = "Kiran Rao"
	main.profile.created = true
	main.profile.opening_seen = true
	for flag in ["met_iyer", "day1_grace", "day1_patient", "day1_iyer"]:
		main.profile.set_flag(flag)
	main.show_hospital()
	expect(main.screen is SkillsLab, "straight to Day 2")
	expect_equal(main.profile.day, 2)
	_clear()


func test_going_home_after_training_leads_to_theatre_day_and_then_the_ward() -> void:
	var main := _main()
	main.profile.name = "Kiran Rao"
	main.profile.created = true
	main.profile.opening_seen = true
	main.profile.day = 2
	for flag in ["met_iyer", "day1_iyer", "lab_welcome", "training_done"]:
		main.profile.set_flag(flag)
	main.show_hospital()
	var lab := main.screen as SkillsLab
	expect(lab != null, "Day 2 is the lab")
	expect(lab.can_go_home(), "after training the doctor may go home")
	lab.go_home()
	for frame in 900:
		if main.screen != lab:
			break
		lab.update(1.0 / 30.0)
	var theatre := main.screen as Theatre
	expect(theatre != null, "the next morning is theatre day")
	expect_equal(main.profile.day, 3)
	main.show_title()
	(main.screen as TitleScreen).continue_pressed.emit()
	expect(main.screen is Theatre, "continue returns to theatre day")
	theatre = main.screen as Theatre
	var good := AutoPlayer.new()
	Autoplay.until(theatre, func() -> bool: return main.screen != theatre,
		Autoplay.pick_tones(["Ask Rohit", "Allergies", "Explain", "Be straight", "Hold firm"]), good, 900.0)
	var drill := main.screen as SkillsLab
	expect(drill != null and drill.drill == Drills.before_day(4), "before the ward, a drill in the skills lab")
	expect_equal(main.profile.day, 4, "the save has moved on to Day 4 already")
	main.show_title()
	(main.screen as TitleScreen).continue_pressed.emit()
	expect(main.screen is SkillsLab and (main.screen as SkillsLab).drill == Drills.before_day(4),
		"continue returns to the drill")
	_past_drill(main)
	var after := main.screen as Ward
	expect(after != null, "after the operation the doctor works on the ward")
	expect_equal(main.profile.day, 4)
	expect(main.profile.has_flag("op_rohit_done"), "the operation is remembered")
	expect(after != null and after.bed("bed1").patient == after.rig_for("rohit"), "Rohit is in bed 1")
	main.show_title()
	(main.screen as TitleScreen).continue_pressed.emit()
	expect(main.screen is Ward, "continue returns to the ward")
	_clear()


## Waits for a drill's card between days, then skips it, or plays it well
## and goes on. Returns the XP the drill gave.
func _past_drill(main: Main, play: bool = false) -> int:
	_past_evening(main)
	var lab := main.screen as SkillsLab
	if lab == null or lab.drill.is_empty():
		return 0
	for frame in 150:
		if lab.drill_card != null:
			break
		lab.update(1.0 / 30.0)
	if lab.drill_card == null:
		return 0
	if not play:
		lab.drill_card.skip_button.pressed.emit()
		return 0
	var before := main.profile.total_xp
	lab.drill_card.start_button.pressed.emit()
	Autoplay.play_task(lab)
	var earned := main.profile.total_xp - before
	lab.view.done_pressed.emit()
	return earned


## The evening after a ward day (stage 27), if there is one: straight to bed.
func _past_evening(main: Main) -> void:
	var evening := main.screen as Evening
	if evening == null:
		return
	# Somebody may be waiting first (AfterHours): that plays, then bed.
	Autoplay.until(evening, func() -> bool: return evening.phase == "menu" or main.screen != evening, 0, 0.7, 900.0)
	evening.choose("bed")
	Autoplay.until(evening, func() -> bool: return main.screen != evening, 0, 0.7, 60.0)


## Plays a lobby conversation to its end: the one on show, or a new one
## with id.
func _lobby_talk(lobby: Lobby, id: String) -> void:
	if not lobby.story.is_playing() and not id.is_empty():
		lobby._start_talk(id)
	for frame in 4000:
		if not lobby.story.is_playing():
			return
		if lobby.talk_ui.is_choosing():
			lobby.story.choose(0)
		elif not lobby.story.is_busy():
			lobby.talk_ui.tap()
		lobby._process(1.0 / 30.0)


func test_a_whole_career_from_new_game_to_junior_resident() -> void:
	var main := _main()
	var days_seen := []
	# A new career: a name, a look and the opening.
	(main.screen as TitleScreen).new_career_pressed.emit()
	var naming := main.screen as NameScreen
	naming.name_field.text = "Asha Verma"
	naming._on_name_changed(naming.name_field.text)
	naming._on_gender_picked("woman")
	naming._on_next()
	(main.screen as AvatarCreator)._pick("hair_style", 7)
	(main.screen as AvatarCreator)._on_done()
	(main.screen as Opening).skip()
	# Day 1 in the lobby: Dr. Iyer at the door, Sister Grace, a patient, and
	# back to Dr. Iyer.
	var lobby := main.screen as Lobby
	expect(lobby != null, "Day 1 is in the lobby")
	if lobby == null:
		return
	days_seen.append(main.profile.day)
	for id: String in ["", "grace", "nair", "iyer"]:
		_lobby_talk(lobby, id)
	for frame in 300:
		if main.screen != lobby:
			break
		lobby._process(1.0 / 30.0)
	# Day 2 in the skills lab: all six skills, then home.
	var lab := main.screen as SkillsLab
	expect(lab != null, "Day 2 is in the skills lab")
	if lab == null:
		return
	days_seen.append(main.profile.day)
	Autoplay.talk_through(lab)
	# The four theatre needs, Dr. Iyer's news, then the two extras.
	for id: String in TrainingTask.IDS:
		if id == "iv":
			for frame in 150:
				lab.update(1.0 / 30.0)
			Autoplay.talk_through(lab)
			expect(lab.can_go_home(), "training is done after the four")
			for frame in 60:
				lab.update(1.0 / 30.0)
		expect(Autoplay.go_to_task(lab, id), "%s opens" % id)
		expect(Autoplay.play_task(lab), "%s is played" % id)
		lab.view.done_pressed.emit()
		for frame in 15:
			lab.update(1.0 / 30.0)
	for frame in 150:
		lab.update(1.0 / 30.0)
	Autoplay.talk_through(lab)
	expect(lab.can_go_home(), "training is done")
	lab.go_home()
	for frame in 900:
		if main.screen != lab:
			break
		lab.update(1.0 / 30.0)
	# Day 3 in theatre: Rohit's operation.
	var theatre := main.screen as Theatre
	expect(theatre != null, "Day 3 is theatre day")
	if theatre == null:
		return
	days_seen.append(main.profile.day)
	Autoplay.until(theatre, func() -> bool: return main.screen != theatre,
		Autoplay.pick_tones(["Ask Rohit", "Allergies", "Explain", "Be straight", "Hold firm"]), AutoPlayer.new(), 900.0)
	# Days 4 to 8 on the ward, until the review.
	var careful := Autoplay.pick_tones(["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise",
		"To Aarav", "Gentle", "Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"])
	var drill_xp := 0
	for attempt in 6:
		drill_xp += _past_drill(main, true)
		var ward := main.screen as Ward
		if ward == null or main.profile.has_flag("ward_day%d" % Ward.REVIEW_DAY):
			break
		days_seen.append(main.profile.day)
		Autoplay.until(ward, func() -> bool: return main.screen != ward, careful, AutoPlayer.new(), 1500.0)
	expect_equal(days_seen, [1, 2, 3, 4, 5, 6, 7, 8], "every day is played once, in order")
	expect(drill_xp >= Drills.xp(Rank.INTERN, 0, false) * 5, "with a drill and its free XP between the days (%d XP)" % drill_xp)
	var profile := main.profile
	expect_equal(profile.rank(), Rank.JUNIOR_RESIDENT, "promoted at the review")
	expect(profile.level() >= 4, "with the experience to match")
	for flag: String in ["met_iyer", "day1_iyer", "training_done", "op_rohit_done", "lakshmi_exam_right",
			"aarav_scan_right", "rider_treated", "joseph_exam_right", "promoted"]:
		expect(profile.has_flag(flag), flag)
	expect(main.screen is Ward and profile.day == Ward.REVIEW_DAY + 1, "the next morning is an ordinary day")
	var saved: PlayerProfile = SaveStore.new(SAVE).load_or_start()["profile"]
	expect_equal(saved.rank(), Rank.JUNIOR_RESIDENT, "the promotion is saved")
	print("    career: %d XP, level %d, %s, day %d %s" % [profile.total_xp, profile.level(),
		Rank.title(profile.rank()), profile.day, profile.clock_text()])
	_clear()


func test_an_old_save_past_day_nine_still_sees_the_time_jump() -> void:
	var main := _main()
	main.profile.name = "Kiran Rao"
	main.profile.created = true
	main.profile.opening_seen = true
	main.profile.day = 15
	main.profile.rank_held = Rank.JUNIOR_RESIDENT
	main.profile.total_xp = 2600
	for flag in ["met_iyer", "day1_iyer", "training_done", "op_rohit_done", "promoted", "ward_day8"]:
		main.profile.set_flag(flag)
	main.show_hospital()
	expect(main.screen is Ward, "the ward")
	expect_equal(main.profile.day, WardStory.FIRST_DAY, "back to the first Junior Resident day")
	expect(main.profile.has_flag("jump_9"), "eight months later")
	_clear()


func test_a_junior_resident_year_ends_as_senior_resident() -> void:
	var main := _main()
	main.profile.name = "Asha Verma"
	main.profile.created = true
	main.profile.opening_seen = true
	main.profile.day = Ward.REVIEW_DAY + 1
	main.profile.rank_held = Rank.JUNIOR_RESIDENT
	main.profile.total_xp = 2600
	for flag in ["met_iyer", "day1_iyer", "training_done", "op_rohit_done", "op_rohit_won", "promoted", "beds_saved",
			"rider_treated", "ward_day8"]:
		main.profile.set_flag(flag)
	main.show_hospital()
	var days_seen := []
	var careful := Autoplay.pick_tones(["Ready", "Calm", "Honest", "Careful", "Plain", "Explain", "Question",
		"Patient first", "Help", "Grateful", "Thorough"])
	for attempt in 6:
		_past_drill(main)
		var ward := main.screen as Ward
		if ward == null or main.profile.has_flag("ward_day13"):
			break
		days_seen.append(main.profile.day)
		Autoplay.until(ward, func() -> bool: return main.screen != ward, careful, AutoPlayer.new(), 1500.0)
	expect_equal(days_seen, [9, 10, 11, 12, 13], "every Junior Resident day is played once, in order")
	var profile := main.profile
	expect_equal(profile.rank(), Rank.SENIOR_RESIDENT, "promoted at the second review")
	for flag: String in ["jump_9", "op_deepa_won", "bansal_exam_right", "op_farida_won", "op_raju_won", "raju_first"]:
		expect(profile.has_flag(flag), flag)
	expect(main.screen is Ward and profile.day == 14, "the next morning is a year later")
	var saved: PlayerProfile = SaveStore.new(SAVE).load_or_start()["profile"]
	expect_equal(saved.rank(), Rank.SENIOR_RESIDENT, "the promotion is saved")
	print("    junior year: %d XP, level %d, %s" % [profile.total_xp, profile.level(), Rank.title(profile.rank())])
	_clear()


func test_an_old_save_past_day_fourteen_sees_a_year_later() -> void:
	var main := _main()
	main.profile.name = "Kiran Rao"
	main.profile.created = true
	main.profile.opening_seen = true
	main.profile.day = 16
	main.profile.rank_held = Rank.SENIOR_RESIDENT
	main.profile.total_xp = 6000
	for flag in ["met_iyer", "day1_iyer", "training_done", "op_rohit_done", "promoted", "ward_day8", "jump_9", "ward_day13"]:
		main.profile.set_flag(flag)
	main.show_hospital()
	expect(main.screen is Ward, "the ward")
	expect_equal(main.profile.day, 14, "back to the first Senior Resident day")
	expect(main.profile.has_flag("jump_14"), "a year later")
	_clear()


func test_a_senior_resident_year_ends_as_surgeon() -> void:
	var main := _main()
	main.profile.name = "Asha Verma"
	main.profile.created = true
	main.profile.opening_seen = true
	main.profile.day = 14
	main.profile.rank_held = Rank.SENIOR_RESIDENT
	main.profile.total_xp = LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[Rank.SENIOR_RESIDENT]) + 200
	for flag in ["met_iyer", "day1_iyer", "training_done", "op_rohit_done", "op_rohit_won", "promoted", "beds_saved",
			"rider_treated", "ward_day8", "jump_9", "ward_day13", "op_raju_won", "credit_proof"]:
		main.profile.set_flag(flag)
	main.show_hospital()
	var days_seen := []
	var careful := Autoplay.pick_tones(["Open door", "Patient first", "Honest", "Explain", "Plain", "Check", "Own it", "Report",
		"Night doctor", "Together", "Call senior", "Ask", "Theatre", "Zoya holds", "Thank", "Truth", "Credit", "Grateful"])
	for attempt in 6:
		_past_drill(main)
		var ward := main.screen as Ward
		if ward == null or main.profile.has_flag("ward_day18"):
			break
		days_seen.append(main.profile.day)
		Autoplay.until(ward, func() -> bool: return main.screen != ward, careful, AutoPlayer.new(), 1800.0)
	expect_equal(days_seen, [14, 15, 16, 17, 18], "every Senior Resident day is played once, in order")
	var profile := main.profile
	expect_equal(profile.rank(), Rank.SURGEON, "promoted at the third review")
	for flag: String in ["jump_14", "gomes_own_consent", "gomes_chart_right", "op_gomes_won", "nanda_called", "op_imran_won",
			"mm_credit_zoya", "vote_night_doctor"]:
		expect(profile.has_flag(flag), flag)
	expect(main.screen is Ward and profile.day == 19, "the next morning is three months later")
	var saved: PlayerProfile = SaveStore.new(SAVE).load_or_start()["profile"]
	expect_equal(saved.rank(), Rank.SURGEON, "the promotion is saved")
	print("    senior year: %d XP, level %d, %s" % [profile.total_xp, profile.level(), Rank.title(profile.rank())])
	_clear()


func test_an_old_save_past_day_nineteen_sees_three_months_later() -> void:
	var main := _main()
	main.profile.name = "Kiran Rao"
	main.profile.created = true
	main.profile.opening_seen = true
	main.profile.day = 21
	main.profile.rank_held = Rank.SURGEON
	main.profile.total_xp = LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[Rank.SURGEON]) + 100
	for flag in ["met_iyer", "day1_iyer", "training_done", "op_rohit_done", "promoted", "ward_day8", "jump_9", "ward_day13",
			"jump_14", "ward_day18"]:
		main.profile.set_flag(flag)
	main.show_hospital()
	expect(main.screen is Ward, "the ward")
	expect_equal(main.profile.day, 19, "back to the first Surgeon day")
	expect(main.profile.has_flag("jump_19"), "three months later")
	_clear()


func test_a_surgeon_s_first_months_end_as_head_of_department() -> void:
	var main := _main()
	main.profile.name = "Asha Verma"
	main.profile.created = true
	main.profile.opening_seen = true
	main.profile.day = 19
	main.profile.rank_held = Rank.SURGEON
	main.profile.total_xp = LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[Rank.SURGEON]) + 200
	for flag in ["met_iyer", "day1_iyer", "training_done", "op_rohit_done", "op_rohit_won", "promoted", "beds_saved",
			"rider_treated", "ward_day8", "jump_9", "ward_day13", "op_raju_won", "credit_proof", "jump_14", "ward_day18",
			"op_gomes_won", "nanda_called", "mm_credit_zoya"]:
		main.profile.set_flag(flag)
	main.show_hospital()
	var days_seen := []
	var careful := Autoplay.pick_tones(["Fresh hands", "Start now", "Patient first", "Plain", "Truth now", "Together", "Truth",
		"Listen", "Promise", "Explain", "Fair fight", "Call in", "Own it", "Credit Priya", "Ready", "Count rule", "Talk"])
	for attempt in 6:
		_past_drill(main)
		var ward := main.screen as Ward
		if ward == null or main.profile.has_flag("ward_day23"):
			break
		days_seen.append(main.profile.day)
		Autoplay.until(ward, func() -> bool: return main.screen != ward, careful, AutoPlayer.new(), 1800.0)
	expect_equal(days_seen, [19, 20, 21, 22, 23], "every Surgeon day is played once, in order")
	var profile := main.profile
	expect_equal(profile.rank(), Rank.HEAD_OF_DEPARTMENT, "promoted at the interview")
	for flag: String in ["jump_19", "team_neha", "team_bose", "op_kurup_won", "kurup_told_now", "candour_together",
			"count_rule", "bus_triage_right", "hod_talk"]:
		expect(profile.has_flag(flag), flag)
	expect(main.screen is Ward and profile.day == 24, "the next morning is six months later")
	expect(profile.has_flag("jump_24"), "with the time jump's card")
	var saved: PlayerProfile = SaveStore.new(SAVE).load_or_start()["profile"]
	expect_equal(saved.rank(), Rank.HEAD_OF_DEPARTMENT, "the promotion is saved")
	print("    surgeon months: %d XP, level %d, %s" % [profile.total_xp, profile.level(), Rank.title(profile.rank())])
	_clear()


func test_an_old_save_past_day_twenty_four_sees_six_months_later() -> void:
	var main := _main()
	main.profile.name = "Kiran Rao"
	main.profile.created = true
	main.profile.opening_seen = true
	main.profile.day = 26
	main.profile.rank_held = Rank.HEAD_OF_DEPARTMENT
	main.profile.total_xp = LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[Rank.HEAD_OF_DEPARTMENT]) + 100
	for flag in ["met_iyer", "day1_iyer", "training_done", "op_rohit_done", "promoted", "ward_day8", "jump_9", "ward_day13",
			"jump_14", "ward_day18", "jump_19", "ward_day23"]:
		main.profile.set_flag(flag)
	main.show_hospital()
	expect(main.screen is Ward, "the ward")
	expect_equal(main.profile.day, 24, "back to the first Head of Department day")
	expect(main.profile.has_flag("jump_24"), "six months later")
	_clear()


func test_a_head_of_department_s_months_end_as_chief_of_medicine() -> void:
	var main := _main()
	main.profile.name = "Asha Verma"
	main.profile.created = true
	main.profile.opening_seen = true
	main.profile.day = 24
	main.profile.rank_held = Rank.HEAD_OF_DEPARTMENT
	main.profile.total_xp = LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[Rank.HEAD_OF_DEPARTMENT]) + 200
	for flag in ["met_iyer", "day1_iyer", "training_done", "op_rohit_done", "op_rohit_won", "promoted", "beds_saved",
			"rider_treated", "ward_day8", "jump_9", "ward_day13", "op_raju_won", "credit_proof", "jump_14", "ward_day18",
			"op_gomes_won", "nanda_called", "mm_credit_zoya", "jump_19", "ward_day23", "op_kurup_won", "candour_together",
			"count_rule", "hod_talk"]:
		main.profile.set_flag(flag)
	main.show_hospital()
	var days_seen := []
	var careful := Autoplay.pick_tones(["Support", "Ask", "Explain", "Together", "Promise", "Refuse", "Tea", "Truth",
		"Credit Grace", "Own it", "Patients", "Sethi", "Families", "Everything"])
	for attempt in 6:
		_past_drill(main)
		var ward := main.screen as Ward
		if ward == null or main.profile.has_flag("ward_day28"):
			break
		days_seen.append(main.profile.day)
		Autoplay.until(ward, func() -> bool: return main.screen != ward, careful, AutoPlayer.new(), 1800.0)
	expect_equal(days_seen, [24, 25, 26, 27, 28], "every Head of Department day is played once, in order")
	var profile := main.profile
	expect_equal(profile.rank(), Rank.CHIEF, "promoted at the board's vote")
	for flag: String in ["jump_24", "strike_backed", "op_sinha_won", "sinha_together", "strike_rota_right",
			"strike_no_agency", "hos_sethi", "lesson_ask"]:
		expect(profile.has_flag(flag), flag)
	expect(main.screen is Ward and profile.day == 29, "the next morning is the first of the Chief's days")
	var saved: PlayerProfile = SaveStore.new(SAVE).load_or_start()["profile"]
	expect_equal(saved.rank(), Rank.CHIEF, "the promotion is saved")
	print("    head of department months: %d XP, level %d, %s" % [profile.total_xp, profile.level(), Rank.title(profile.rank())])
	_clear()


## An Android phone's back button goes one step back and only leaves the
## game from its first screen.
func test_the_back_button_goes_one_step_back() -> void:
	var main := _main()
	expect(not main.go_back(), "from the first screen there is nowhere to go")
	var title := main.screen as TitleScreen
	title.open_settings()
	expect(main.go_back(), "it closes the settings first")
	expect(title.settings == null)
	title.new_career_pressed.emit()
	expect(main.screen is NameScreen)
	expect(main.go_back())
	expect(main.screen is TitleScreen, "from the name to the first screen")


func test_the_back_button_pauses_and_closes_in_the_hospital() -> void:
	var hud := LobbyHud.new(PlayerProfile.new())
	add_node(hud)
	var back := InputEventAction.new()
	back.action = &"ui_cancel"
	back.pressed = true
	hud._unhandled_input(back)
	expect(hud.menu_open(), "it pauses")
	hud._on_menu_choice("settings")
	expect(hud.settings_panel() != null)
	hud._unhandled_input(back)
	expect(hud.settings_panel() == null, "it closes the settings")
	expect(hud.menu_open(), "back to the menu")
	hud._unhandled_input(back)
	expect(not hud.menu_open(), "and the game goes on")
	hud.open_career()
	hud._unhandled_input(back)
	expect(not hud.menu_open(), "and the career map")

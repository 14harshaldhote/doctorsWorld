extends TestCase
## Small replies inside long speeches (Asides, 1.32.0): offered from the
## third line in a row, never stopping the speech; the speaker's face and
## sometimes a line of their own answer; trust moves once a day; the diary
## keeps the day's most telling one.

const SPEECH := [
	{"say": "grace", "text": "Test speech one, about the linen cupboard."},
	{"say": "grace", "text": "Test speech two, about who left it open."},
	{"say": "grace", "text": "Test speech three, about the consequences."},
	{"say": "grace", "text": "Test speech four, the moral of the story."},
	{"choose": [{"tone": "Agree", "text": "Never again, Sister."}]},
]


func _setup() -> Array:
	var profile := PlayerProfile.new()
	profile.name = "Asha Verma"
	profile.day = 12
	profile.relationships["grace"] = 50
	var stage := add_node(Node3D.new()) as Node3D
	var ui := add_node(ConversationUi.new()) as ConversationUi
	var story := StoryPlayer.new(StoryRunner.new(profile), ui, stage)
	for id: String in ["you", "grace"]:
		var rig := AvatarRig.new()
		stage.add_child(rig)
		story.actors[id] = rig
	return [profile, ui, story]


func _speech(profile: PlayerProfile, day: int) -> Array:
	profile.day = day
	var steps: Array = []
	for step: Dictionary in SPEECH:
		var copy := step.duplicate(true)
		if copy.has("text"):
			copy["text"] = "%s Day %d." % [copy["text"], day]
		steps.append(copy)
	return steps


func test_offered_from_the_third_line_and_never_stopping_the_speech() -> void:
	var made := _setup()
	var profile: PlayerProfile = made[0]
	var ui: ConversationUi = made[1]
	var story: StoryPlayer = made[2]
	story.play(_speech(profile, 12))
	expect(not ui.asides_open(), "not on the first line")
	ui.finish_typing()
	ui.tap()
	expect(not ui.asides_open(), "nor the second")
	ui.finish_typing()
	ui.tap()
	expect(ui.asides_open(), "from the third line in a row, the small replies")
	expect(ui.line_text().begins_with("Test speech three"), "and the speech goes on")
	var buttons := ui.aside_buttons()
	expect_equal(buttons.size(), 3, "nod, clock, eyebrow")
	var you: AvatarRig = story.actors["you"]
	var grace: AvatarRig = story.actors["grace"]
	var mood_before := grace.mood
	buttons[1].pressed.emit()
	expect(not ui.asides_open(), "one pick, then gone")
	expect_equal(you.head_gesture, "down", "the doctor looks down at the wrist")
	expect_equal(grace.mood, AvatarConfig.Mood.FOCUSED, "Grace's face answers")
	expect_equal(profile.trust("grace"), 49, "a little less trust")
	expect_equal(Record.of_day(profile, 12, "aside").size(), 1, "the record keeps it")
	expect_equal(ui.line_text(), "Test speech three, about the consequences. Day 12.",
		"the line on show is not cut")
	ui.finish_typing()
	ui.tap()
	var answer := ui.line_text()
	expect(answer == str(Asides.book()["lines"]["grace"]["clock"][0]["text"]), "Grace answers it: %s" % answer)
	story.update(2.5)
	expect_equal(grace.mood, AvatarConfig.Mood.FOCUSED, "with the face she made")
	ui.finish_typing()
	ui.tap()
	expect(ui.line_text().begins_with("Test speech four"), "then the speech goes on where it was")
	expect_equal(grace.mood, mood_before, "and her face with it")
	ui.finish_typing()
	ui.tap()
	expect(ui.is_choosing() and not ui.asides_open(), "the replies, without the small ones")


func test_trust_once_a_day_answers_once_a_career_and_the_diary() -> void:
	var made := _setup()
	var profile: PlayerProfile = made[0]
	var ui: ConversationUi = made[1]
	var story: StoryPlayer = made[2]
	var heard: Array[String] = []
	for day in [12, 12, 13, 14, 15]:
		story.play(_speech(profile, day))
		for line in 2:
			ui.finish_typing()
			ui.tap()
		expect(ui.asides_open(), "offered on Day %d" % day)
		ui.aside_buttons()[1].pressed.emit()
		ui.finish_typing()
		ui.tap()
		var said := ui.line_text()
		if not said.begins_with("Test speech four"):
			expect(said not in heard, "never the same answer twice: %s" % said)
			heard.append(said)
		else:
			var face := (story.actors["grace"] as AvatarRig).mood
			story.update(2.5)
			expect(face == AvatarConfig.Mood.FOCUSED and (story.actors["grace"] as AvatarRig).mood != face,
				"with nothing left to say, only her face answers, and comes back")
		story.skip()
	expect_equal(heard.size(), 3, "three answers to the clock, then only her face")
	expect_equal(profile.trust("grace"), 46, "trust moved once a day, four days")
	expect_equal(profile.count("asides_clock"), 5)
	var page := Asides.diary_line(profile, 13)
	expect(page.contains("Grace") and not page.contains("Mathew"), "the diary names her as the doctor would: %s" % page)
	expect(Asides.diary_line(profile, 16).is_empty(), "nothing on a day without one")
	var stranger := PlayerProfile.new()
	stranger.day = 3
	expect_equal(Asides.touch_trust(stranger, "grace", "nod"), 0, "no trust from someone you haven't met")


func test_no_small_replies_in_a_cut_scene_or_from_the_doctor() -> void:
	var made := _setup()
	var profile: PlayerProfile = made[0]
	var ui: ConversationUi = made[1]
	var story: StoryPlayer = made[2]
	ui.mode = ConversationUi.Mode.CINEMA
	story.play(_speech(profile, 12))
	for line in 2:
		ui.finish_typing()
		ui.tap()
	expect(not ui.asides_open(), "a cut scene runs on its own")
	story.skip()
	ui.mode = ConversationUi.Mode.TALK
	story.play([{"say": "you", "text": "Mine one."}, {"say": "you", "text": "Mine two."},
		{"say": "you", "text": "Mine three."}])
	for line in 2:
		ui.finish_typing()
		ui.tap()
	expect(not ui.asides_open(), "the doctor never nods at their own speech")


func test_the_book_hangs_together() -> void:
	var book := Asides.book()
	expect_equal(Asides.run(), 3)
	var cast := StoryBook.chapter("cast")
	for kind: String in Asides.kinds():
		expect(not Asides.label(kind).is_empty(), "%s has a label" % kind)
	for who: String in book["lines"]:
		expect(cast.has(who), "%s is in the cast" % who)
		expect(book["names"].has(who), "the diary knows what to call %s" % who)
		for kind: String in book["lines"][who]:
			expect(kind in Asides.kinds(), "%s is a reply" % kind)
			for step: Dictionary in book["lines"][who][kind]:
				expect_equal(str(step["say"]), who, "said by the right person")
	expect_equal(Asides.diary_name("sethi", "Dr. Kavita Sethi"), "Dr. Sethi")
	expect_equal(Asides.diary_name("grace", "Sister Grace Mathew"), "Grace")
	for kind: String in Asides.DIARY_ORDER:
		expect(((Diary.data()["pools"] as Dictionary).get("aside_" + kind, []) as Array).size() >= 5,
			"the diary has words for %s" % kind)

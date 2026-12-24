extends TestCase
## What is said aloud and what is only written (Aloud): the big scenes from
## start to end, how people open a talk and answer the doctor, short lines,
## warnings and emergencies; never the counting.

const FakeSpeech := preload("res://tests/unit/fake_speech.gd")
const LONG := "That's the third time this week that somebody has moved my chair, and I know exactly who it was."
const STEP := 1.0 / 30.0

var _settings_before: GameSettings = GameSettings.current


func _fake() -> FakeSpeech:
	GameSettings.current = GameSettings.new()
	var fake := FakeSpeech.new()
	Speech.use_stand_in(fake)
	VoiceBank.use({})
	return fake


func cleanup() -> void:
	Speech.use_stand_in(null)
	Speech.noting = false
	Speech.heard.clear()
	VoiceBank.reset()
	super()
	GameSettings.current = _settings_before


func _said(fake: FakeSpeech) -> Array[String]:
	var texts: Array[String] = []
	for line: Dictionary in fake.spoken:
		texts.append(str(line["text"]))
	return texts


## Plays steps to the end, one tap a line, first reply every time.
func _play(steps: Array) -> StoryPlayer:
	var ui := add_node(ConversationUi.new()) as ConversationUi
	var stage := add_node(Node3D.new())
	var player := StoryPlayer.new(StoryRunner.new(PlayerProfile.new()), ui, stage)
	player.play(steps)
	for turn in 40:
		if not player.is_playing():
			break
		if ui.is_choosing():
			player.choose(0)
		else:
			ui.tap()
		player.update(STEP)
	expect(not player.is_playing(), "the talk came to its end")
	return player


func test_a_talk_keeps_its_voice_where_it_counts() -> void:
	var fake := _fake()
	_play([
		{"say": "grace", "text": "One. " + LONG},
		{"say": "grace", "text": "Two. " + LONG},
		{"say": "grace", "text": "It was you."},
		{"say": "priya", "text": "Three. " + LONG},
		{"say": "priya", "text": "Four. " + LONG},
		{"choose": [{"tone": "Dry", "text": "It's a good chair.", "then": [
			{"say": "priya", "text": "Five. " + LONG},
			{"say": "priya", "text": "Six. " + LONG}]}]},
		{"say": "grace", "text": "Seven. " + LONG, "aloud": true},
	])
	expect_equal(_said(fake), ["One. " + LONG, "It was you.", "Three. " + LONG, "Five. " + LONG, "Seven. " + LONG] as Array[String],
		"openings, short lines, the answer to a reply, and what is marked")


func test_the_setting_brings_every_line_back() -> void:
	var fake := _fake()
	GameSettings.current.highlights = false
	_play([{"say": "grace", "text": "One. " + LONG}, {"say": "grace", "text": "Two. " + LONG}])
	expect_equal(fake.spoken.size(), 2, "everything is said")
	GameSettings.current.read_aloud = false
	_play([{"say": "grace", "text": "Three. " + LONG}])
	expect_equal(fake.spoken.size(), 2, "or nothing")


func test_a_written_line_shows_at_once_and_is_still_noted() -> void:
	var fake := _fake()
	Speech.noting = true
	Speech.heard.clear()
	var ui := add_node(ConversationUi.new()) as ConversationUi
	ui.show_line("Grace", LONG, {"voice": "grace", "aloud": false})
	expect(fake.spoken.is_empty(), "nobody says it")
	expect_equal(Speech.heard.get("grace\t" + LONG), false, "the checks know it was there, unsaid")
	for frame in int(ceilf(LONG.length() / Aloud.WRITTEN_SPEED / STEP)) + 2:
		ui.tick(STEP)
	expect(not ui.is_typing(), "a whole line is there in under a second")
	expect(LONG.length() / Aloud.WRITTEN_SPEED < 1.0)
	ui.show_line("Grace", LONG, {"voice": "grace"})
	expect_equal(Speech.heard.get("grace\t" + LONG), true, "said once, it counts as said")


func test_the_big_scenes_are_heard_from_start_to_end() -> void:
	_fake()
	for chapter: String in Aloud.WHOLE:
		var counts := [0, 0]
		_count(StoryBook.chapter(chapter), counts)
		expect(chapter == "threads" or counts[0] > 0, "%s has lines" % chapter)
		expect_equal(counts[0], counts[1], "every line of %s is heard" % chapter)
	var ordinary := [0, 0]
	_count(StoryBook.chapter("ward"), ordinary)
	expect(ordinary[0] > 0 and ordinary[1] < ordinary[0], "an ordinary day on the ward isn't")


func _count(what: Variant, counts: Array) -> void:
	if typeof(what) == TYPE_ARRAY:
		for item: Variant in what:
			_count(item, counts)
	elif typeof(what) == TYPE_DICTIONARY:
		var step := what as Dictionary
		if step.has("say") and typeof(step.get("text")) == TYPE_STRING:
			counts[0] += 1
			counts[1] += int(bool(step.get("aloud", false)))
		for item: Variant in step.values():
			_count(item, counts)


func test_trainers_give_orders_and_never_count_aloud() -> void:
	_fake()
	expect(Aloud.task("Good. Now soap.", false, false), "a short order")
	for line: String in ["2 stitches.", "Palms done. 5 to go.", "Scalpel. Yes: cut through skin.",
			"Four numbers keep your patient alive. Tap each one and I'll tell you what it means."]:
		expect(not Aloud.task(line, false, false), line + " is only written")
	expect(Aloud.task("That's beside the cut, not across it. Aim for the line.", true, false), "a warning")
	expect(Aloud.task("Neat. I'd let you close on my patients.", false, true), "how it went")
	GameSettings.current.highlights = false
	expect(Aloud.task("2 stitches.", false, false), "unless everything is wanted")


func test_patients_and_emergencies_are_people_talking() -> void:
	_fake()
	expect(Aloud.answer(LONG, true) and not Aloud.answer(LONG, false), "the first answer is heard whatever its length")
	expect(Aloud.answer("Penicillin. I came up in a rash once. Big one.", false), "and the short ones")
	expect(Aloud.urgent(LONG, true) and not Aloud.urgent(LONG, false), "an emergency starts aloud")
	expect(Aloud.urgent("Pressure's falling. Sixty over forty. Whatever you're doing, do it now.", false), "and is shouted")


func test_a_task_says_only_what_is_worth_hearing() -> void:
	var fake := _fake()
	var view := add_node(StitchView.new(StitchTask.new())) as StitchView
	view.tick(STEP)
	expect(fake.spoken.is_empty(), "how to stitch is written")
	view.task._say("2 stitches.")
	view.tick(STEP)
	expect(fake.spoken.is_empty(), "so is the counting")
	view.task._say("That's beside the cut, not across it. Aim for the line.", true)
	view.tick(STEP)
	expect_equal(_said(fake), ["That's beside the cut, not across it. Aim for the line."] as Array[String], "a slip is heard")

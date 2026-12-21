extends TestCase
## The story engine: lines, replies, trust and flags, and the story files
## themselves.


func _runner(profile: PlayerProfile = null) -> StoryRunner:
	var player := profile
	if player == null:
		player = PlayerProfile.new()
		player.name = "Asha Verma"
		player.address_form = "last"
	return StoryRunner.new(player)


func test_lines_fill_in_the_players_name() -> void:
	var runner := _runner()
	runner.start([
		{"say": "iyer", "text": "{called}, you're late.", "mood": "focused", "gesture": "fold_arms"},
		{"say": "you", "text": "I'm {title}. {first} for short."},
	])
	var first := runner.next()
	expect_equal(first["type"], "line")
	expect_equal(first["text"], "Dr. Verma, you're late.")
	expect_equal(first["name"], "Dr. Meera Iyer")
	expect_equal(first["mood"], StoryRunner.mood_index("focused"))
	expect_equal(first["gesture"], "fold_arms")
	var second := runner.next()
	expect_equal(second["text"], "I'm Dr. Asha Verma. Asha for short.")
	expect_equal(second["name"], "Dr. Asha Verma")
	expect_equal(runner.next()["type"], "end")
	expect(runner.is_finished())
	expect_equal(runner.history.size(), 2, "every line is remembered")


func test_a_reply_changes_trust_sets_flags_and_runs_its_follow_up() -> void:
	var runner := _runner()
	runner.start([
		{"say": "grace", "text": "Rule one: wash your hands."},
		{"choose": [
			{"tone": "Warm", "text": "Yes, Sister.", "trust": {"grace": 5}, "flag": "warm_to_grace",
				"then": [{"say": "grace", "text": "Good."}]},
			{"tone": "Brisk", "text": "Fine.", "trust": {"grace": -2}},
		]},
		{"say": "grace", "text": "Off you go."},
	])
	runner.next()
	var choice := runner.next()
	expect_equal(choice["type"], "choice")
	expect_equal(choice["about"], "grace", "the reply is about the last person with a trust meter")
	expect_equal((choice["options"] as Array).size(), 2)
	expect(runner.waiting_for_choice())
	var result := runner.choose(0)
	expect_equal(result["said"], "Yes, Sister.")
	expect_equal(result["trust"]["grace"], [5, 50], "45 + 5")
	expect_equal(runner.profile.trust("grace"), 50)
	expect(runner.profile.has_flag("warm_to_grace"))
	var said := runner.next()
	expect_equal([said["speaker"], said["text"]], ["you", "Yes, Sister."], "the player says the reply first")
	expect_equal(runner.next()["text"], "Good.", "then its follow-up runs")
	expect_equal(runner.next()["text"], "Off you go.", "then the conversation carries on")


func test_trust_stays_between_0_and_100() -> void:
	var runner := _runner()
	runner.start([{"trust": {"iyer": 500}}, {"trust": {"grace": -500}}])
	runner.next()
	expect_equal(runner.profile.trust("iyer"), 100)
	expect_equal(runner.profile.trust("grace"), 0)


func test_branches_follow_flags() -> void:
	var runner := _runner()
	runner.profile.set_flag("asked_nair_wait")
	runner.start([
		{"if": "asked_nair_wait", "then": [{"say": "iyer", "text": "You asked. Good."}], "else": [{"say": "iyer", "text": "You didn't ask."}]},
		{"if": "!corrected_iyer", "then": [{"say": "iyer", "text": "And you were polite."}]},
		{"flag": "x", "xp": 10, "minutes": 15},
		{"end": true},
		{"say": "iyer", "text": "Never said."},
	])
	expect_equal(runner.next()["text"], "You asked. Good.")
	expect_equal(runner.next()["text"], "And you were polite.")
	expect_equal(runner.next()["type"], "end", "end stops the conversation")
	expect(runner.profile.has_flag("x"))
	expect_equal(runner.profile.total_xp, 10)
	expect_equal(runner.profile.clock_text(), "07:15")


func test_actions_are_handed_to_the_scene() -> void:
	var runner := _runner()
	runner.start([{"do": "walk", "who": "you", "to": "podium"}])
	var event := runner.next()
	expect_equal(event["type"], "action")
	expect_equal(event["step"]["to"], "podium")


func test_validation_catches_mistakes() -> void:
	var cast := StoryBook.cast()
	var actions := ["walk"]
	var problems := StoryRunner.validate([
		{"say": "ghost", "text": "Boo"},
		{"say": "iyer", "text": ""},
		{"say": "iyer", "text": "Hi", "gesture": "dab"},
		{"choose": [{"tone": "Only one", "text": "x"}]},
		{"choose": [{"tone": "A", "text": "a", "trust": {"aarav": 3}}, {"tone": "B", "text": "b", "colour": "red"}]},
		{"do": "teleport"},
		{"do": "walk", "who": "nobody"},
		{"mystery": 1},
	], cast, actions, "test")
	var text := "\n".join(problems)
	for expected in ["unknown speaker ghost", "a line needs text", "unknown gesture dab", "two to four replies",
			"aarav has no trust meter", "unknown key colour", "unknown action teleport", "unknown actor nobody",
			"unknown key mystery"]:
		expect(text.contains(expected), "reports: %s" % expected)


func test_every_story_file_is_valid() -> void:
	var cast := StoryBook.cast()
	expect(cast.has("iyer") and cast.has("grace"), "the cast loads")
	var actions: Array = Opening.ACTIONS + Lobby.ACTIONS + SkillsLab.ACTIONS + Theatre.ACTIONS + Ward.ACTIONS \
		+ Evening.ACTIONS + StoryPlayer.GENERIC
	var names := StoryBook.chapter_names()
	for expected in ["banter", "cases", "day1", "opening", "theatre", "training", "ward"]:
		expect(names.has(expected), "chapter %s exists" % expected)
	for chapter_name in names:
		# Banter, patient cases, the drills' true stories and the letters are data, not conversations.
		if chapter_name in ["banter", "cases", "facts", "letters", "crisis_lines", "mysteries", "conditions"]:
			continue
		var chapter := StoryBook.chapter(chapter_name)
		expect(not chapter.is_empty(), "%s has conversations" % chapter_name)
		for id: String in chapter:
			var problems := StoryRunner.validate(chapter[id], cast, actions, "%s.%s" % [chapter_name, id])
			expect(problems.is_empty(), "\n".join(problems))


func test_questions_can_be_asked_again_and_hidden_once_answered() -> void:
	var runner := _runner()
	runner.start([
		{"choose": [
			{"tone": "Ask", "text": "When did it start?", "if": "!asked", "again": true, "flag": "asked",
				"then": [{"say": "iyer", "text": "Yesterday."}]},
			{"tone": "Know", "text": "You knew.", "if": "asked", "trust": {"iyer": 2}},
			{"tone": "Go on", "text": "Let's go."},
		]},
		{"say": "iyer", "text": "Theatre, then."},
	])
	var first := runner.next()
	expect_equal(first["type"], "choice")
	var tones: Array = []
	for option: Dictionary in runner.offered():
		tones.append(option["tone"])
	expect_equal(tones, ["Ask", "Go on"], "a reply whose if fails is not offered")
	runner.choose(0)
	expect_equal(runner.next()["text"], "When did it start?")
	expect_equal(runner.next()["text"], "Yesterday.")
	expect_equal(runner.next()["type"], "choice", "again offers the same question once more")
	tones.clear()
	for option: Dictionary in runner.offered():
		tones.append(option["tone"])
	expect_equal(tones, ["Know", "Go on"], "an answered question is gone, a new one appears")
	runner.choose(0)
	expect_equal(runner.next()["text"], "You knew.")
	expect_equal(runner.next()["text"], "Theatre, then.", "a reply without again moves on")
	var problems := StoryRunner.validate([{"choose": [
		{"tone": "A", "text": "a", "again": true},
		{"tone": "B", "text": "b", "if": "x"},
	]}], StoryBook.cast(), [], "test")
	expect("\n".join(problems).contains("a reply that always moves on"), "a choice that could loop forever is caught")


func test_conditions_can_join_flags_with_and_and_or() -> void:
	var player := PlayerProfile.new()
	player.set_flag("told")
	player.set_flag("kind")
	var runner := _runner(player)
	var cases := {"told": true, "!told": false, "missing|told": true, "missing|other": false, "told&kind": true,
		"told&!kind": false, "missing|told&kind": true, "missing&told|other": false, "!missing&told": true}
	for test: String in cases:
		runner.start([{"if": test, "then": [{"say": "iyer", "text": "Yes."}], "else": [{"say": "iyer", "text": "No."}]}])
		expect_equal(runner.next()["text"], "Yes." if cases[test] else "No.", test)


func test_cases_have_patients_and_explained_questions() -> void:
	var cases := StoryBook.chapter("cases")
	expect(cases.has("training_history"), "the training history case exists")
	var cast := StoryBook.cast()
	for case_id: String in cases:
		var data: Dictionary = cases[case_id]
		# Examinations and X-rays are checked in test_exam.
		if str(data.get("kind", "history")) != "history":
			continue
		for key in ["patient", "about", "actor", "limit", "opening", "questions"]:
			expect(data.has(key), "%s has %s" % [case_id, key])
		expect(cast.has(str(data.get("actor", ""))), "%s is played by someone in the cast" % case_id)
		var ids := {}
		var keys := 0
		for entry: Dictionary in data.get("questions", []):
			var question_id := str(entry.get("id", ""))
			expect(not question_id.is_empty() and not ids.has(question_id), "%s: question ids are unique" % case_id)
			ids[question_id] = true
			expect(not str(entry.get("ask", "")).is_empty() and not str(entry.get("answer", "")).is_empty(),
				"%s.%s has a question and an answer" % [case_id, question_id])
			var weight := str(entry.get("weight", ""))
			expect(weight in ["key", "useful", "none"], "%s.%s weight is known" % [case_id, question_id])
			if weight == "key":
				keys += 1
				expect(not str(entry.get("why", "")).is_empty(), "%s.%s explains why it matters" % [case_id, question_id])
		expect(keys >= 2 and keys <= int(data.get("limit", 0)), "%s: the key questions fit in the limit" % case_id)


func test_banter_names_real_people_and_gestures() -> void:
	var cast := StoryBook.cast()
	var sets: Array = StoryBook.chapter("banter").get("lobby", [])
	expect(sets.size() >= 2, "at least two groups chatting")
	for entry: Dictionary in sets:
		var pair: Array = entry.get("between", [])
		expect_equal(pair.size(), 2, "banter is between two people")
		var lines: Array = entry.get("lines", [])
		expect(lines.size() >= 2, "a back-and-forth")
		for line: Array in lines:
			expect(pair.has(line[0]), "%s is one of the pair" % line[0])
			expect(cast.has(str(line[0])), "%s is in the cast" % line[0])
			expect(not str(line[1]).is_empty(), "a line has words")
			if line.size() > 2:
				expect(AvatarRig.GESTURES.has(str(line[2])), "gesture %s exists" % line[2])


func test_no_story_line_uses_the_developers_name() -> void:
	for chapter_name in StoryBook.chapter_names():
		var text := JSON.stringify(StoryBook.chapter(chapter_name)).to_lower()
		expect(not text.contains("harshal"), "%s keeps real names out" % chapter_name)


func test_voices_and_sounds_are_made_in_code() -> void:
	for letter in ["a", "e", "i", "o", "u", "x"]:
		var stream := Voice.syllable(letter)
		expect(stream != null and stream.data.size() > 1000, "a murmur for %s" % letter)
	expect(Voice.syllable("a") == Voice.syllable("a"), "murmurs are cached")
	for sound: String in Sfx.NAMES:
		var stream := Sfx.stream(sound)
		expect(stream != null and stream.data.size() > 1000, "%s has sound" % sound)


func test_sound_off_plays_nothing() -> void:
	var holder := add_node(Node.new())
	Voice.enabled = false
	expect(Sfx.play(holder, "knock") == null, "no sound effects when sound is off")
	var rig := AvatarRig.new()
	holder.add_child(rig)
	rig.say_syllable("a")
	expect(rig.get_node_or_null("Voice") == null, "no voice either")
	Voice.enabled = true
	expect(Sfx.play(holder, "knock") != null, "sound comes back on")


## No emoji anywhere a player could read: the story, the letters, the share
## card, every label in the game's code and the tests' own output. Plain words and the odd
## typographic mark (an arrow, a bullet, the rupee sign) only.
func test_nothing_in_the_game_uses_emoji() -> void:
	var files: Array[String] = []
	_files_under("res://story", ".json", files)
	_files_under("res://game", ".gd", files)
	_files_under("res://game", ".tscn", files)
	_files_under("res://tests", ".gd", files)
	expect(files.size() > 50, "the game's files are found: %d" % files.size())
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		for index in text.length():
			var code := text.unicode_at(index)
			var emoji := (code >= 0x1F000 and code <= 0x1FAFF) or (code >= 0x2600 and code <= 0x27BF) \
				or (code >= 0x2B00 and code <= 0x2BFF) or code == 0xFE0F or code == 0x200D
			if emoji:
				expect(false, "%s has an emoji: %s" % [path, text.substr(index, 1)])
				break



## Every voice direction names a style the acting voice can play
## (tools/act_voice.py STYLES); an unknown one stops the voice maker.
func test_every_voice_direction_is_a_style_the_voice_knows() -> void:
	var styles := ["plain", "lively", "dry", "mock", "soft", "tired"]
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_direction.json"))["lines"]
	expect(lines.size() > 1000, "the directions are read")
	for text: String in lines:
		var style := str((lines[text] as Dictionary).get("style", "plain"))
		expect(style in styles, "%s: unknown style %s" % [text, style])

func _files_under(folder: String, ending: String, into: Array[String]) -> void:
	for file in DirAccess.get_files_at(folder):
		var plain := file.trim_suffix(".remap")
		if plain.ends_with(ending):
			into.append(folder.path_join(plain))
	for sub in DirAccess.get_directories_at(folder):
		_files_under(folder.path_join(sub), ending, into)

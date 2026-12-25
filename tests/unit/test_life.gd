extends TestCase
## Life outside the wards (stage 27): the evenings after a day on Ward 4
## (chai, the radio, the hostel, a call home, food, bed), how bedtime turns
## into steady or shaking hands, Mum turning up when nobody calls, the
## parties with their games and the pager, and how it all reaches the
## morning, the phone and theatre.

const STEP := 1.0 / 30.0


func cleanup() -> void:
	if SongPlayer.active != null and is_instance_valid(SongPlayer.active):
		SongPlayer.active.stop()
	SongPlayer.active = null
	Music.hold_for_song(false)
	PhoneBook.forget()
	super()


func _profile(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Asha Verma"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	return doctor


## The evening after a finished day (the profile already on the next morning,
## as Main leaves it).
func _evening(finished: int, doctor: PlayerProfile = null) -> Evening:
	var profile := doctor if doctor != null else _profile(finished + 1)
	profile.day = finished + 1
	return add_node(Evening.new(profile, finished, 18 * 60 + 40)) as Evening


func _frames(evening: Evening, seconds: float) -> void:
	for frame in int(seconds / STEP):
		evening.update(STEP)


func _back_to_menu(evening: Evening) -> bool:
	return Autoplay.until(evening, func() -> bool: return evening.phase == "menu" or evening.is_done(), 0, 0.8, 400.0)


# --- The rules ---------------------------------------------------------------------

func test_the_evenings_book_hangs_together() -> void:
	expect("life" not in StoryBook.chapter_names(), "the rules aren't a chapter of conversations")
	expect("evenings" in StoryBook.chapter_names(), "the evenings' conversations are")
	for who: String in Life.rule("chai", {}):
		expect(CastLooks.has(who), "%s has a look for the canteen" % who)
		for key: String in Life.rule("chai", {})[who]:
			expect(not StoryBook.conversation("evenings", key).is_empty(), "the chat %s is written" % key)
	for chapter: String in Life.rule("staff", {}):
		for who: String in Life.rule("staff", {})[chapter]:
			expect((Life.rule("chai", {}) as Dictionary).has(who), "%s on late in %s has chats" % [who, chapter])
	for who: String in Life.rule("tips", {}):
		expect(who in Life.TIPPERS, "%s's tips can be remembered overnight" % who)
		var tips: Array = Life.rule("tips", {})[who]
		expect(tips.size() <= 10, "a tipper has at most ten tips (the morning code)")
		for tip: Dictionary in tips:
			expect(str(tip.get("for", "")) in ["ward", "theatre", "night", "review", "meeting", "any"], "a tip's day")
			expect(str((tip["line"] as Dictionary).get("say", "")) == who, "%s says their own tip" % who)
			expect(not str(tip.get("short", "")).is_empty(), "and it has a short form for the morning")
	for call: Dictionary in Life.rule("calls", []):
		expect(not StoryBook.conversation("evenings", str(call["id"])).is_empty(), "the call %s is written" % call["id"])
	expect(not StoryBook.conversation("evenings", "lf_mum_visit").is_empty(), "Mum's visit is written")
	for id: String in Life.parties():
		var party := Life.party(id)
		expect(not StoryBook.conversation("evenings", str(party["talk"])).is_empty(), "%s's conversation" % id)
		expect(str(party["where"]) in EveningSet.PLACES, "%s is somewhere the evening can build" % id)
		expect(str(party["game"]) in ["carrom", "antakshari", "dance", "speech"], "%s has a game" % id)
		for who: String in party.get("guests", []):
			expect(CastLooks.has(who), "%s at %s has a look" % [who, id])
		if party.has("against"):
			expect(CastLooks.has(str(party["against"])), "%s's rival has a look" % id)
		if str(party["game"]) == "speech":
			expect((Life.rule("speeches", {}) as Dictionary).has(str(party["speech"])), "%s's speech is written" % id)
		if party.has("left"):
			expect((Life.rule("left_cards", {}) as Dictionary).has(str(party["left"])), "leaving %s has a card" % id)
			expect((Life.rule("pages", {}) as Dictionary).has(str(party["talk"])), "and a page")
	var songs: Dictionary = Life.rule("antakshari", {})
	var unique := {}
	var count := 0
	for side: String in ["doctors", "nurses"]:
		var book: Array = songs.get(side, [])
		expect(book.size() >= 20, "plenty of our own songs for the %s" % side)
		var letters := {}
		for song: Dictionary in book:
			var song_title := str(song.get("title", ""))
			var words := str(song.get("words", ""))
			unique[song_title] = true
			count += 1
			letters[AntakshariGame.first_letter(song_title)] = true
			expect(words.to_lower().begins_with(song_title.to_lower().split(" ")[0].replace(",", "")),
				"%s is sung from its title" % song_title)
			expect(words.split(" ").size() <= 26, "%s is short enough to sing in one go" % song_title)
		expect(letters.size() >= 18, "the %s's book covers most letters" % side)
	expect_equal(unique.size(), count, "no song twice")
	var jibes: Dictionary = songs.get("lines", {})
	for who: String in ["grace", "priya"]:
		for event: String in ["wrong_letter", "repeat", "time", "doctors_sang"]:
			expect(((jibes.get(who, {}) as Dictionary).get(event, []) as Array).size() >= 3, "%s has jibes for %s" % [who, event])
	for who: String in ["khan", "zoya"]:
		for event: String in ["nurses_blank", "nurses_sang"]:
			expect(((jibes.get(who, {}) as Dictionary).get(event, []) as Array).size() >= 3, "%s has jibes for %s" % [who, event])
	expect(StoryBook.cast().has("varun") and not StoryBook.cast()["varun"].has("trust"), "Varun is in the cast, with no trust meter")


func test_which_days_have_an_evening() -> void:
	for day in [1, 2, 3, 6, 16]:
		expect(not Life.has_evening(day), "no evening after Day %d" % day)
	for day in [4, 5, 7, 15, 17, 30]:
		expect(Life.has_evening(day), "an evening after Day %d" % day)
	var profile := _profile(6)
	expect(not Life.evening_due(profile, 5), "a day closed before evenings existed is owed none")
	Life.day_closed(profile, 5, 18 * 60)
	expect(Life.evening_due(profile, 5), "the evening after Day 5 is still to come")
	expect_equal(Life.start_minutes(profile.count(Life.LEFT)), 19 * 60, "from seven")
	Life.day_closed(profile, 6, 20 * 60)
	expect(not Life.evening_due(profile, 6), "a night shift has no evening")
	expect(Life.evening_due(profile, 5), "and doesn't take Day 5's away")
	Life.go_to_bed(profile, 5, 23 * 60, true)
	expect(not Life.evening_due(profile, 5), "and once it's had, never again")


func test_bedtime_decides_the_sleep_and_the_hands() -> void:
	expect_near(Life.sleep_hours(23 * 60 + 30, true), 7.0, 0.01, "23:30 to 06:30")
	expect_near(Life.sleep_hours(23 * 60 + 30, false), 6.5, 0.01, "hungry costs half an hour")
	expect_near(Life.sleep_hours(24 * 60 + 90, true), 5.0, 0.01, "01:30 is five hours")
	var profile := _profile(8)
	expect_near(Life.slept(profile), -1.0, 0.01, "no evening, no sleep to speak of")
	expect_near(Life.tremor(profile), 0.0, 0.001, "and steady hands")
	Life.go_to_bed(profile, 7, 22 * 60, true)
	expect_near(Life.tremor(profile), 0.0, 0.001, "eight and a half hours: steady")
	Life.go_to_bed(profile, 7, 24 * 60 + 150, false)
	expect_near(Life.slept(profile), 3.5, 0.01, "02:30, hungry: three and a half")
	expect_near(Life.tremor(profile), 1.0, 0.001, "shaking")
	Life.go_to_bed(profile, 7, 24 * 60 + 60, true)
	expect_between(Life.tremor(profile), 0.3, 0.5, "01:00: a little shaky")
	profile.day = 9
	expect_near(Life.slept(profile), -1.0, 0.01, "last night's sleep is for this morning only")
	var lines := Life.morning(_with_bed(8, 24 * 60 + 60))
	expect(not lines.is_empty() and lines[0].begins_with("Slept 5 h 30 min."), "the morning says how it went: %s" % [lines])


func _with_bed(day: int, bed: int) -> PlayerProfile:
	var profile := _profile(day)
	Life.go_to_bed(profile, day - 1, bed, true)
	return profile


func test_the_glass_on_the_counter_helps_for_two_hours_once_a_shift() -> void:
	var profile := PlayerProfile.new()
	profile.day = 9
	profile.minutes = 600
	expect(not Life.glass_waits(profile), "nobody has slept badly yet, so nobody needs it")
	Life.go_to_bed(profile, 8, 24 * 60 + 120, true)
	var shaky := Life.tremor(profile)
	expect(shaky > 0.6, "a night that ended at three")
	expect(Life.glass_waits(profile), "the glass is there")
	var first := Life.drink(profile)
	expect_near(Life.tremor(profile), shaky * (1.0 - Life.GLASS_EASES), 0.001, "steadier at once")
	expect(not Life.glass_waits(profile), "one a shift")
	profile.minutes += 120
	expect_near(Life.tremor(profile), shaky * (1.0 - Life.GLASS_EASES), 0.001, "for two hours")
	profile.minutes += 30
	expect_between(Life.tremor(profile), shaky * 0.5, shaky * 0.9, "then it goes")
	profile.minutes += 30
	expect_near(Life.tremor(profile), shaky, 0.001, "and it's gone")
	var said := [first]
	for day in range(10, 9 + (Life.rule("glass", []) as Array).size()):
		profile.day = day
		var line := Life.drink(profile)
		expect(not line in said and not line.is_empty(), "a sentence of its own: %s" % line)
		said.append(line)
	profile.day += 1
	expect_equal(Life.drink(profile), str(Life.rule("glass_again", "")), "after that it's only chai")


func test_a_tired_hand_shakes_in_theatre_the_same_way_every_time() -> void:
	var steady := OperationTask.new(5, {})
	expect_equal(steady.shaken(Vector2(3, 4)), Vector2(3, 4), "after a good night, exactly where aimed")
	var tired := OperationTask.new(5, {})
	tired.tremor = 1.0
	var again := OperationTask.new(5, {})
	again.tremor = 1.0
	var worst := 0.0
	for index in 30:
		var spot := Vector2(10, 7)
		var a := tired.shaken(spot)
		expect_equal(a, again.shaken(spot), "the same shake every time")
		worst = maxf(worst, a.distance_to(spot))
	expect_between(worst, 0.3, OperationTask.TREMOR_REACH + 0.001, "off by up to half a unit")


# --- Home and Mum ----------------------------------------------------------------------

func test_mum_counts_the_days_and_comes_herself() -> void:
	var profile := _profile(5)
	expect_equal(Life.days_without_home(profile, 12), 0, "before any evening, nobody's counting")
	Life.go_to_bed(profile, 4, 22 * 60, true)
	profile.day = 8
	expect_equal(Life.days_without_home(profile, 8), 4, "four days since the first evening")
	expect(not Life.mum_due(profile), "not yet")
	var lines := Life.morning(profile)
	expect_equal(profile.count(Life.NAG + "8"), 4, "Mum texts that morning")
	PhoneBook.forget()
	var texts := PhoneWriter.items(profile).filter(func(item: Dictionary) -> bool:
		return str(item["id"]).begins_with(Life.NAG) and item["kind"] == "chat")
	expect(not texts.is_empty() and str(texts[texts.size() - 1]["text"]).begins_with("Okay. I'm coming."),
		"and the phone has it: %s" % [texts.map(func(item: Dictionary) -> String: return item["text"])])
	for day in [6, 7, 9]:
		profile.set_count(Life.NAG + str(day), mini(day - 4, 4))
	profile.day = 9
	PhoneBook.forget()
	var said := PhoneWriter.items(profile).filter(func(item: Dictionary) -> bool:
		return str(item["id"]).begins_with(Life.NAG) and item["kind"] == "chat").map(func(item: Dictionary) -> String: return item["text"])
	expect_equal(said.size(), 3, "Mum escalates, one message a day, and never sends the same one twice: %s" % [said])
	var rang := PhoneWriter.items(profile).filter(func(item: Dictionary) -> bool:
		return str(item["id"]).begins_with(Life.NAG) and item["kind"] == "call")
	expect_equal(rang.size(), 3, "and rings before each one (1.31.0)")
	for call: Dictionary in rang:
		expect_equal(str(call["state"]), "missed", "while the doctor is on the ward")
	expect(Life.mum_due(profile), "five days: Mum is on her way")
	Life.mum_came(profile)
	expect(not Life.mum_due(profile), "seeing her counts")
	expect(Life.mum_came_since_call(profile), "and the next call is about her visit")
	expect_equal(str(Life.call_for(profile, 9).get("id", "")), "vc_after_visit", "Anu wants to know everything")
	Life.called_home(profile, 9)
	expect(not Life.mum_came_since_call(profile), "after the call, that's old news")
	profile.day = 12
	expect_equal(Life.days_without_home(profile, 12), 3, "counting from the call")
	expect(lines.is_empty(), "no sleep or tip to report without an evening before")
	# The next stretch has words of its own.
	for day in [20, 21, 22]:
		profile.set_count(Life.NAG + str(day), day - 18)
	profile.day = 22
	PhoneBook.forget()
	var again := PhoneWriter.items(profile).filter(func(item: Dictionary) -> bool:
		return str(item["id"]).begins_with(Life.NAG) and item["kind"] == "chat").map(func(item: Dictionary) -> String: return item["text"])
	expect_equal(again.size(), 3, "three more messages")
	for text: String in again:
		expect(text not in said, "never one she sent before: %s" % text)


func test_the_calls_home_take_turns_and_answer_the_day() -> void:
	var profile := _profile(6)
	Life.go_to_bed(profile, 4, 22 * 60, true)
	expect_equal(str(Life.call_for(profile, 5).get("id", "")), "vc_first", "the first call is the first call")
	Life.called_home(profile, 5)
	var seen := {}
	for index in 6:
		var call := Life.call_for(profile, 6 + index)
		seen[str(call["id"])] = true
		Life.called_home(profile, 6 + index)
	expect(seen.size() >= 4, "the ordinary calls take turns: %s" % [seen.keys()])
	profile.wall.append({"day": 13, "name": "Someone"})
	expect_equal(str(Life.call_for(profile, 13).get("id", "")), "vc_loss", "a patient lost today: Mum just listens")


# --- The canteen ---------------------------------------------------------------------

func test_two_colleagues_on_late_and_a_tip_for_the_morning() -> void:
	var profile := _profile(5)
	var staff := Life.staff_tonight(profile, 5)
	expect_equal(staff.size(), 2, "two colleagues tonight")
	expect(staff[0] != staff[1], "two different ones")
	expect_equal(staff, Life.staff_tonight(profile, 5), "the same two, however often it's asked")
	var pool: Array = (Life.rule("staff", {}) as Dictionary)["ward"]
	expect(staff.all(func(who: String) -> bool: return who in pool), "from the ward's people")
	for day in range(4, 30):
		if "zoya" in Life.staff_tonight(profile, day):
			expect(day >= 14, "Zoya isn't around before she's the intern (Day %d)" % day)
	expect_equal(Life.chai_talk(profile, "priya"), "ch_priya_1", "Priya's first chat")
	Life.had_chai(profile, "priya", 5)
	expect_equal(Life.chai_talk(profile, "priya"), "ch_priya_2", "then her second")
	expect_equal(Life.morning_tip(profile), "", "the tip is for tomorrow")
	expect(Life.morning_tip(_profile(6)).is_empty(), "nobody else's")
	profile.day = 6
	var tip := Life.morning_tip(profile)
	expect(tip.begins_with("Priya's tip: "), "this morning, Priya's tip: %s" % tip)
	expect(Life.short_name("iyer") == "Dr. Iyer" and Life.short_name("grace") == "Sister Grace", "names as the doctor says them")


# --- Parties ---------------------------------------------------------------------------

func test_the_parties_fall_on_their_evenings() -> void:
	var profile := _profile(4)
	var expected := {7: "hostel_night", 10: "diwali", 17: "grace_birthday", 23: "rao_farewell", 31: "carrom_night",
		38: "antakshari_night", 45: "sangeet_night", 52: "carrom_night"}
	for day: int in expected:
		expect_equal(Life.party_on(profile, day), expected[day], "Day %d" % day)
	for day in [4, 5, 8, 9, 11, 24, 30, 32]:
		expect_equal(Life.party_on(profile, day), "", "no party after Day %d" % day)
	expect_equal(Life.party_on(profile, 6), "", "never on a night shift")


func test_dr_khans_reception_follows_her_ask_and_her_message_follows_the_reception() -> void:
	var profile := _profile(12)
	profile.set_count(Lives.PREFIX + "khan_wedding", 12)
	expect_equal(Life.reception_day(profile, "khan_wedding"), 13, "the evening after she asked")
	expect_equal(Life.party_on(profile, 13), "khan_reception", "is her reception")
	expect(Lives.payoff_day(profile, "khan_wedding") >= 14, "her thank-you comes after it")
	profile.set_count(Lives.PREFIX + "khan_wedding", 15)
	expect_equal(Life.reception_day(profile, "khan_wedding"), 18, "not on the night shift or Grace's birthday")
	expect(Lives.payoff_day(profile, "khan_wedding") >= 19, "and the message waits for it")
	profile.set_flag("pt_khan_stayed")
	profile.set_flag("pt_khan_won")
	expect(Lives.payoff_text(profile, "khan_wedding").contains("left the family group"), "she remembers the dance-off")
	profile.set_flag("pt_khan_stayed", false)
	profile.set_flag("pt_khan_left")
	expect(Lives.payoff_text(profile, "khan_wedding").contains("two plates of biryani"), "and leaving for the page")


func test_going_or_skipping_a_party_is_noticed() -> void:
	var profile := _profile(11)
	var before := profile.trust("grace", 45)
	var xp := profile.total_xp
	expect_equal(Life.went(profile, "diwali", 10), int(Life.party("diwali")["bed"]), "bed when the party ends")
	expect(profile.trust("grace", 45) > before, "Grace liked that you came")
	expect_equal(profile.total_xp, xp + int(Life.party("diwali")["xp"]), "and it's worth some XP")
	profile.set_flag("pt_diwali_left")
	expect_equal(Life.went(profile, "diwali", 10), int(Life.party("diwali")["left_bed"]), "leaving for the page changes bedtime")
	var other := _profile(14)
	var khan := other.trust("khan", 45)
	Life.skipped(other, "khan_reception", 13)
	expect(other.trust("khan", 45) < khan, "Dr. Khan noticed you didn't come")
	expect(other.has_flag("pt_khan_missed"), "and saves you a box anyway")
	expect_equal(Life.speech_verdict({"great": 6, "ok": 4}, 6), "great")
	expect_equal(Life.speech_verdict({"great": 6, "ok": 4}, 5), "ok")
	expect_equal(Life.speech_verdict({"great": 6, "ok": 4}, 3), "flop")


# --- The games ---------------------------------------------------------------------------

func test_carrom_pockets_a_coin_struck_straight_and_counts_fouls() -> void:
	var game := add_node(CarromGame.new("varun", 3)) as CarromGame
	for piece: Dictionary in game.pieces:
		if piece != game.striker:
			piece["in"] = false
	var coin: Dictionary = game.pieces[1]
	coin["in"] = true
	coin["p"] = Vector2(0.75, -0.75)
	game.striker["p"] = Vector2(0.45, -0.45)
	game.state = "aim"
	game.shoot(Vector2(1, -1), 0.5)
	for frame in 300:
		game.tick(STEP)
		if game.state != "moving":
			break
	expect(not bool(coin["in"]), "the coin went in")
	expect_equal(game.scores[0], 1, "a point")
	expect(game.state != "moving", "the strike ends when everything stops")
	var foul := add_node(CarromGame.new("varun", 3)) as CarromGame
	for piece: Dictionary in foul.pieces:
		if piece != foul.striker:
			piece["in"] = false
	foul.pieces[1]["in"] = true
	foul.pieces[1]["p"] = Vector2(-0.5, -0.2)
	foul.scores[0] = 2
	foul.striker["p"] = Vector2(0.5, 0.5)
	foul.shoot(Vector2(1, 1), 0.6)
	for frame in 300:
		foul.tick(STEP)
		if foul.state != "moving":
			break
	expect_equal(foul.scores[0], 1, "the striker in a pocket costs a point")


func test_a_whole_game_of_carrom_plays_out_the_same_way_twice() -> void:
	var results := []
	for attempt in 2:
		var game := add_node(CarromGame.new("varun", 21)) as CarromGame
		var said := []
		game.finished.connect(func(result: String) -> void: said.append(result))
		for frame in 4000:
			Autoplay.game_step(game, 0.8)
			game.tick(STEP)
			if not said.is_empty():
				break
		expect_equal(said.size(), 1, "the game finishes")
		if game.coins_left() > 0:
			expect_equal(game.strikes, CarromGame.STRIKES * 2, "three strikes each")
		results.append([game.scores.duplicate(), game.result])
		var mine: int = game.scores[0]
		var theirs: int = game.scores[1]
		expect_equal(game.result, "won" if mine >= theirs else "lost", "ties go to the home board")
	expect_equal(results[0], results[1], "the same seed plays the same game")


func test_antakshari_offers_one_right_song_and_ties_go_to_the_nurses() -> void:
	var data: Dictionary = Life.rule("antakshari", {})
	var game := add_node(AntakshariGame.new("grace", 5, data, ["iyer", "grace", "khan"])) as AntakshariGame
	expect(game.my_turn() and game.state == "choose", "the doctors go first")
	expect_equal(game.singers["doctors"], "khan", "Dr. Khan sings for the doctors at Diwali")
	expect_equal(game.singers["nurses"], "grace", "and Grace for the nurses")
	var right := 0
	for song: Dictionary in game.options:
		var song_title := AntakshariGame.title_of(song)
		if AntakshariGame.first_letter(song_title) == game.letter and song_title not in game.sung:
			right += 1
	expect_equal(right, 1, "one right answer among %s for %s" % [game.options, game.letter])
	expect(game.options.size() >= 2, "and wrong ones beside it")
	expect_equal(game.next_letter("Junior Doctor Panic", "doctors"), "C", "the next song starts with the last letter")
	var said := []
	var sang := []
	game.finished.connect(func(result: String) -> void: said.append(result))
	game.singing.connect(func(who: String) -> void:
		if not who.is_empty():
			sang.append(who))
	for frame in 6000:
		Autoplay.game_step(game, 1.0)
		game.tick(STEP)
		if not said.is_empty():
			break
	expect_equal(said.size(), 1, "eight rounds and done")
	expect_equal(game.scores[0], 4, "a perfect doctor sings every turn")
	expect("khan" in sang, "somebody actually sings: %s" % [sang])
	var mine: int = game.scores[0]
	var theirs: int = game.scores[1]
	expect_equal(game.result, "won" if mine > theirs else "lost", "and a tie is the nurses'")
	var slow := add_node(AntakshariGame.new("grace", 5, data)) as AntakshariGame
	for frame in int((float(data.get("seconds", 8.0)) + 0.5) / STEP):
		slow.tick(STEP)
	expect_equal(slow.scores[0], 0, "too slow, no point")
	expect_equal(slow.state, "react", "and the nurses say something about it")
	expect(not str(slow.current.get("text", "")).is_empty(), "out loud")


func test_antakshari_brings_back_the_songs_heard_longest_ago_last() -> void:
	var data: Dictionary = Life.rule("antakshari", {})
	var first := add_node(AntakshariGame.new("priya", 7, data, ["zoya", "priya"])) as AntakshariGame
	expect_equal(first.singers["doctors"], "zoya", "Zoya sings for the doctors on Antakshari night")
	expect_equal(first.singers["nurses"], "priya", "Priya for the nurses")
	for frame in 6000:
		Autoplay.game_step(first, 1.0)
		first.tick(STEP)
		if first.is_over():
			break
	expect(first.sung.size() >= 6, "most turns get a song")
	var profile := PlayerProfile.new()
	profile.note_heard("songs", first.sung)
	var again := add_node(AntakshariGame.new("priya", 7, data, ["zoya", "priya"], profile.heard_list("songs"))) as AntakshariGame
	for frame in 6000:
		Autoplay.game_step(again, 1.0)
		again.tick(STEP)
		if again.is_over():
			break
	var repeated := again.sung.filter(func(song_title: String) -> bool: return song_title in first.sung)
	expect(repeated.is_empty(), "the next party sings new songs, not %s" % [repeated])
	var saved := PlayerProfile.from_dict(profile.to_dict())
	expect_equal(saved.heard_list("songs"), first.sung, "and the career remembers what it heard")


func test_the_dance_off_rewards_the_beat_and_not_drumming() -> void:
	var game := add_node(DanceGame.new("varun", 9)) as DanceGame
	var said := []
	game.finished.connect(func(result: String) -> void: said.append(result))
	for frame in 2000:
		Autoplay.game_step(game, 1.0)
		game.tick(STEP)
		if not said.is_empty():
			break
	expect_equal(said.size(), 1, "the song ends")
	expect(game.points >= game.most_points() * 3 / 4, "on the beat scores near the most (%d of %d)" % [game.points,
		game.most_points()])
	expect(game.points > game.rival_points and game.result == "won", "and beats Varun")
	var drummer := add_node(DanceGame.new("varun", 9)) as DanceGame
	for frame in 2000:
		drummer.tap()
		drummer.tick(STEP)
		if drummer.is_over():
			break
	expect(drummer.points < game.points / 2, "drumming the screen doesn't win (%d)" % drummer.points)
	var idle := add_node(DanceGame.new("varun", 9)) as DanceGame
	for frame in 2000:
		idle.tick(STEP)
		if idle.is_over():
			break
	expect(idle.points == 0 and idle.result == "lost", "standing still loses")
	expect(idle.notes.all(func(note: Dictionary) -> bool: return note["judged"] == "miss"), "every dot missed")


func test_a_speech_is_judged_by_its_lines() -> void:
	var speeches: Dictionary = Life.rule("speeches", {})
	for id: String in speeches:
		var best := add_node(SpeechGame.new(speeches[id], Life.rule("verdicts", {}))) as SpeechGame
		for frame in 2000:
			Autoplay.game_step(best, 1.0)
			best.tick(STEP)
			if best.is_over():
				break
		expect_equal(best.result, "great", "the best lines make %s great" % id)
		var worst := add_node(SpeechGame.new(speeches[id], Life.rule("verdicts", {}))) as SpeechGame
		for frame in 2000:
			if worst.state == "choose":
				var options: Array = worst.rounds[worst.line_index]
				var low := 0
				for index in options.size():
					if int(options[index]["points"]) < int(options[low]["points"]):
						low = index
				worst.pick(low)
			worst.tick(STEP)
			if worst.is_over():
				break
		expect_equal(worst.result, "flop", "the worst make %s a flop" % id)
		expect_equal(worst.said.size(), (speeches[id]["rounds"] as Array).size(), "every line said")


# --- The evening -------------------------------------------------------------------------

func test_an_ordinary_evening_chai_the_radio_home_a_call_food_and_bed() -> void:
	var evening := _evening(5)
	var profile := evening.profile
	expect_equal(evening.phase, "menu", "it opens on the menu")
	expect_equal(evening.where, "canteen", "in Mani's canteen")
	expect_equal(evening.minutes, 19 * 60, "at seven")
	expect_equal(Array(evening.panel.row_ids()), ["thread", "canteen", "radio", "hostel"], "somebody from the basement, chai, the radio, home")
	expect(evening.current_set.actors.has("mani"), "Mani's behind the counter")
	for who: String in evening.staff:
		expect(evening.current_set.actors.has(who), "%s is having chai" % who)
	evening.choose("canteen")
	expect_equal(evening.phase, "talk", "chai")
	expect(_back_to_menu(evening), "and back")
	expect_equal(evening.chai_with, evening.staff[0], "with the first one picked")
	expect_equal(profile.count(Life.CHAI + evening.chai_with), 1, "a chat had")
	expect_equal(profile.count(Life.TIP_DAY), 6, "and a tip for tomorrow")
	expect_equal(evening.minutes, 19 * 60 + 40, "forty minutes")
	evening.choose("radio")
	expect_equal(evening.phase, "song", "the radio")
	expect(evening.banner != null, "with the words on screen")
	expect(_back_to_menu(evening), "until the song ends")
	expect_equal(evening.minutes, 19 * 60 + 45, "five minutes")
	evening.choose("hostel")
	expect(_back_to_menu(evening), "the walk home")
	expect_equal(evening.where, "hostel_room", "the hostel room")
	expect_equal(Array(evening.panel.row_ids()), ["call", "eat", "study", "scroll"], "home, food, books, phone")
	evening.choose("call")
	expect(evening.call_frame.visible, "a video call")
	expect(evening.current_set.actors.has("mum") and evening.current_set.actors.has("anu"), "with the family")
	expect(_back_to_menu(evening), "and goodbye")
	expect_equal(profile.count(Life.CALLED), 5, "home has been called")
	expect(not evening.call_frame.visible, "the call ends")
	evening.choose("eat")
	expect(_back_to_menu(evening), "dinner")
	expect(evening.ate, "eaten")
	var xp := profile.total_xp
	evening.choose("study")
	expect(_back_to_menu(evening), "an hour with the books")
	expect_equal(profile.total_xp, xp + 15, "a little XP")
	evening.choose("bed")
	expect(Autoplay.until(evening, func() -> bool: return evening.is_done()), "lights out")
	expect_equal(evening.bedtime, 19 * 60 + 40 + 5 + 12 + 30 + 20 + 60, "at the time on the clock")
	expect_equal(profile.count(Life.BED_DAY), 6, "sleep counts for the next morning")
	expect_equal(profile.count(Life.ATE), 1, "fed")
	expect_equal(profile.count(Life.DONE), 5, "and this evening is over")
	# The diary (1.28.0): the day's page is written at lights out, and it
	# knows who the chai was with.
	var page := Diary.page(profile, 5)
	expect(not page.is_empty(), "the day's page is written at bedtime")
	expect(Record.closed(profile, 5), "and the day is closed in the record")
	expect_equal(str(Record.of_day(profile, 5, "day")[0]["n"]), evening.chai_with, "with the chai in it")
	var card := evening.overlay.end_card_lines()
	expect(card.is_empty() or str(card[0]).begins_with("Diary: "), "the lights-out card opens with it: %s" % [card])


func test_nothing_covers_the_menu_after_a_card() -> void:
	# A walk home or a meal is a card over the screen that takes a tap; once
	# it has gone, nothing may be left over the menu catching taps and clicks
	# (the menu froze after the first card).
	var evening := _evening(5)
	for frame in 30:
		evening.update(STEP)
	expect(_covering_the_menu(evening).is_empty(), "nothing over the menu at first")
	for id: String in ["hostel", "eat", "study", "scroll"]:
		evening.choose(id)
		expect_equal(evening.phase, "card" if id != "call" else "talk", "%s starts with a card" % id)
		expect(not _covering_the_menu(evening).is_empty(), "the card takes the taps while it's up (%s)" % id)
		expect(_back_to_menu(evening), "and the menu comes back after %s" % id)
		for frame in 30:
			evening.update(STEP)
		var covering := _covering_the_menu(evening)
		expect(covering.is_empty(), "after %s nothing covers the menu; found %s" % [id, covering])
	expect(not evening.overlay.end_card_open(), "no card is left up")
	# A party night: the party, its game, the walk home.
	for finished in [10, 13, 7]:
		var party := _evening(finished)
		party.choose("party")
		expect(_back_to_menu(party), "the party on day %d ends" % finished)
		if party.is_done():
			continue
		for frame in 30:
			party.update(STEP)
		var covering := _covering_the_menu(party)
		expect(covering.is_empty(), "after the day %d party nothing covers the menu; found %s" % [finished, covering])


func test_a_card_lets_taps_through_once_it_has_gone() -> void:
	var overlay := add_node(StoryOverlay.new()) as StoryOverlay
	overlay.end_card("Back to the hostel", "Twelve minutes of auto-rickshaw horns.", {}, 2.0)
	expect_equal(overlay.mouse_filter, Control.MOUSE_FILTER_STOP, "the card is the button while it's up")
	for frame in 30:
		overlay.tick(STEP)
	expect(overlay.end_card_open(), "still up after a second")
	for frame in 40:
		overlay.tick(STEP)
	expect(not overlay.end_card_open(), "gone after its time")
	expect_equal(overlay.mouse_filter, Control.MOUSE_FILTER_IGNORE, "and the screen under it takes taps again")
	overlay.end_card("Lights out", "", {}, 4.0)
	for frame in 40:
		overlay.tick(STEP)
	expect(overlay.skip_end_card(), "a tap ends a card early")
	for frame in 30:
		overlay.tick(STEP)
	expect_equal(overlay.mouse_filter, Control.MOUSE_FILTER_IGNORE, "and lets taps through after that too")


## The evening's layers drawn over its menu that would catch a tap on it
## (anything visible that takes the mouse and covers the menu's middle).
func _covering_the_menu(evening: Evening) -> Array:
	var found := []
	var layer := evening.panel.get_parent()
	var view := evening.get_viewport().get_visible_rect()
	var point := Vector2(view.size.x * 0.85, view.size.y * 0.5)
	for index in range(evening.panel.get_index() + 1, layer.get_child_count()):
		var top := layer.get_child(index) as Control
		if top == null or not top.visible:
			continue
		for node in [top] + top.find_children("*", "Control", true, false):
			var control := node as Control
			if control.is_visible_in_tree() and control.mouse_filter != Control.MOUSE_FILTER_IGNORE \
					and control.get_global_rect().has_point(point):
				found.append(str(control.name))
	return found


func test_bed_at_once_skips_everything_but_the_walk() -> void:
	var evening := _evening(5)
	evening.choose("bed")
	expect(Autoplay.until(evening, func() -> bool: return evening.is_done()), "straight to bed")
	expect_equal(evening.bedtime, 19 * 60 + 12, "after the walk home")
	expect_equal(evening.profile.count(Life.ATE), 0, "hungry")
	expect_equal(evening.profile.count(Life.CALLED), 0, "no call")


func test_a_party_with_its_game_the_pager_and_a_choice() -> void:
	var evening := _evening(10)
	expect_equal(evening.party, "diwali", "Diwali")
	expect_equal(Array(evening.panel.row_ids())[0], "party", "the party comes first")
	evening.choose("party")
	expect_equal(evening.where, "terrace", "on the terrace")
	expect(evening.current_set.actors.has("grace") and evening.current_set.actors.has("iyer"), "with Ward 4")
	expect(Autoplay.until(evening, func() -> bool: return evening.game != null), "a game of antakshari")
	expect(evening.game is AntakshariGame, "it's antakshari")
	expect(Autoplay.until(evening, func() -> bool: return evening.pager != null), "then the pager goes")
	expect(Autoplay.until(evening, func() -> bool: return evening.is_done(), 0), "the doctor goes (the first reply)")
	var profile := evening.profile
	expect(profile.has_flag("pt_diwali_left"), "and leaves for the page")
	expect_equal(evening.bedtime, int(Life.party("diwali")["left_bed"]), "bed after casualty")
	expect(profile.count(Life.PARTY + "diwali") == 10, "the party is remembered")


func test_skipping_a_party_and_varun_walks_in_late() -> void:
	var skip := _evening(7)
	expect_equal(skip.party, "hostel_night", "hostel night")
	skip.choose("hostel")
	expect(_back_to_menu(skip), "home instead")
	expect(skip.panel.row_ids()[0] == "party", "the party's still on offer from the hostel")
	skip.choose("bed")
	expect(Autoplay.until(skip, func() -> bool: return skip.is_done()), "bed")
	expect_equal(skip.profile.count(Life.PARTY + "hostel_night"), -7, "skipped")
	var doctor := _profile(24)
	var evening := _evening(23, doctor)
	expect_equal(evening.party, "rao_farewell", "Dr. Rao's farewell")
	evening.choose("party")
	var varun: AvatarRig = evening.current_set.actors.get("varun")
	expect(varun != null and not varun.visible, "Varun isn't there yet")
	expect(Autoplay.until(evening, func() -> bool: return evening.game != null), "the speech")
	expect(evening.game is SpeechGame, "is a speech")
	expect(Autoplay.until(evening, func() -> bool: return varun.visible), "then Varun walks in")
	expect(Autoplay.until(evening, func() -> bool: return evening.is_done()), "with flowers, and the night ends")
	expect(doctor.has_flag("pt_rao_great") or doctor.has_flag("pt_rao_ok") or doctor.has_flag("pt_rao_flop"),
		"the speech is remembered")


func test_main_has_the_evening_between_a_ward_day_and_the_next() -> void:
	_clear_saves()
	var main := Main.new()
	main.store = SaveStore.new("user://test_life/save.json")
	main.settings_path = "user://test_life/settings.json"
	add_node(main)
	main.profile = _profile(5)
	main.profile.minutes = 18 * 60 + 50
	main._on_day_finished()
	expect(main.screen is Evening, "the evening after Day 5")
	var evening := main.screen as Evening
	expect_equal(main.profile.day, 6, "the save is already on the next morning")
	expect_equal(evening.minutes, 19 * 60 + 5, "starting a little after the doctor left")
	# The game closes during the evening: continue comes back to it.
	main.show_title()
	(main.screen as TitleScreen).continue_pressed.emit()
	expect(main.screen is Evening, "continue comes back to the evening")
	evening = main.screen as Evening
	expect_equal(evening.minutes, 19 * 60 + 5, "at the same time")
	evening.choose("bed")
	Autoplay.until(evening, func() -> bool: return main.screen != evening, 0, 0.7, 30.0)
	expect(not (main.screen is Evening), "bed, then the next day (or its drill)")
	expect_equal(main.profile.count(Life.DONE), 5, "the evening is saved as had")
	main.show_hospital()
	expect(not (main.screen is Evening), "and never played twice")
	_clear_saves()


func _clear_saves() -> void:
	for file: String in ["save.json", "save.json.tmp", "settings.json", "settings.json.tmp", "save.bak1.json", "save.bak2.json",
			"save.bak3.json", ".install"]:
		var path := "user://test_life/" + file
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func test_mum_walks_onto_the_ward_and_grace_has_a_word() -> void:
	var profile := _profile(10)
	Life.go_to_bed(profile, 4, 22 * 60, true)
	profile.day = 10
	expect(Life.mum_due(profile), "no call since Day 4")
	var ward := add_node(Ward.new(profile)) as Ward
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk" and ward.place == "ward", Autoplay.pick_tones(["Ready"]))
	ward.feelings.start_mum()
	var mum := ward.rig_for("mum")
	expect(mum != null and mum.visible, "Mum comes in")
	expect_equal(ward.mode, "side", "the doctor waits")
	for frame in int((WardFeelings.SIDE_TIMEOUT + 1.0) / STEP):
		ward.update(STEP)
	expect(ward.story.is_playing(), "she talks")
	Autoplay.until(ward, func() -> bool: return not ward.story.is_playing(), Autoplay.pick_tones(["Hug"]))
	expect(profile.has_flag("lf_mum_hugged"), "a hug")
	expect_equal(profile.count(Life.MUM), 10, "Mum's been")
	expect(not Life.mum_due(profile), "so she isn't due again")


## A run of short nights adds up: one late night only shakes the hands a
## little, a week of them brings the spills and the blur, and good nights
## pay it back.
func test_short_nights_add_up_and_good_nights_pay_them_back() -> void:
	var profile := _profile(10)
	var shakes := []
	for night in 7:
		Life.go_to_bed(profile, profile.day - 1, 24 * 60 + 30, true)  # 00:30: six hours
		shakes.append(Life.tremor(profile))
		profile.day += 1
	expect_near(float(shakes[0]), 0.2, 0.01, "one six-hour night: a little shaky")
	for night in range(1, 7):
		expect(float(shakes[night]) > float(shakes[night - 1]) or float(shakes[night]) >= 1.0,
			"night %d is worse than the one before" % (night + 1))
	expect(float(shakes[2]) >= Spills.TIRED_FROM, "by the third short night the chai goes over")
	expect(float(shakes[6]) >= 0.85, "a week of them: barely standing")
	profile.day -= 1
	var said := Life.morning_sleep(profile)
	var warned := false
	for line: String in ((Life.rule("debt_lines", []) as Array)[0] as Array)[1]:
		warned = warned or said.ends_with(line)
	expect(said.begins_with("Slept 6 h 00 min.") and warned, "the morning says the nights are adding up: %s" % said)
	profile.day += 1
	for night in 3:
		Life.go_to_bed(profile, profile.day - 1, 22 * 60, true)  # 22:00: eight and a half
		profile.day += 1
	profile.day -= 1
	expect_near(Life.tremor(profile), 0.0, 0.001, "three good nights and the hands are steady")
	expect(Life.owed(profile) < 1.5, "most of it paid back: %.1f" % Life.owed(profile))


func test_a_careful_doctor_owes_nothing() -> void:
	var profile := _profile(10)
	for night in 20:
		Life.go_to_bed(profile, profile.day - 1, 22 * 60 + 30, true)  # 22:30: eight hours
		expect_near(Life.tremor(profile), 0.0, 0.001, "eight hours a night: always steady")
		profile.day += 1
	expect_near(float(profile.count(Life.DEBT)), 0.0, 0.01, "and nothing owed")


func test_the_same_night_played_again_does_not_add_up_twice() -> void:
	var profile := _profile(10)
	Life.go_to_bed(profile, 9, 24 * 60 + 90, true)
	var first := Life.tremor(profile)
	for again in 5:
		Life.go_to_bed(profile, 9, 24 * 60 + 90, true)
	expect_near(Life.tremor(profile), first, 0.001, "played over, the same night")
	expect_near(float(profile.count(Life.DEBT)), 30.0, 0.01, "three hours owed, once")


func test_morning_sleep_lines_vary() -> void:
	var seen := {}
	var profile := _profile(10)
	for night in 20:
		Life.go_to_bed(profile, profile.day - 1, 22 * 60, true)
		seen[Life.morning_sleep(profile)] = true
		profile.day += 1
	expect(seen.size() >= 3, "a good night isn't described the same way every morning: %d ways" % seen.size())

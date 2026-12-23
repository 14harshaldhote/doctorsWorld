extends TestCase
## The phone talks back (1.31.0): the Ward 4 group talks about the doctor's
## day and puts up polls the doctor's vote decides, and Riverside Confessions
## writes about the doctor, leaves clues to its author and asks for a guess.
## Every line once a career, nobody in the group who isn't there, and the
## confession numbers only ever climb.

const EMOJI_FROM := 0x2600


func cleanup() -> void:
	super.cleanup()
	PhoneBook.forget()


func _doctor(day: int = 5) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Desai"
	doctor.day = day
	doctor.minutes = 8 * 60
	doctor.opening_seen = true
	doctor.created = true
	PhoneBook.forget()
	return doctor


## Starts a day: its morning snapshot, as the game takes it.
func _morning(doctor: PlayerProfile, day: int) -> void:
	doctor.day = day
	doctor.minutes = 8 * 60
	doctor.begin_day()


## Ends a day the way the ward does: the phone notes it, then the evening
## closes it.
func _evening(doctor: PlayerProfile, day: int, evening: Dictionary = {}) -> void:
	doctor.minutes = 18 * 60
	PhoneBook.note_day(doctor, day)
	Record.close_day(doctor, day, evening)


func _group(doctor: PlayerProfile) -> Array:
	return PhoneBook.items(doctor).filter(func(item: Dictionary) -> bool: return item["chat"] == WardGroup.CHAT)


func _posts(doctor: PlayerProfile) -> Array:
	return PhoneBook.items(doctor).filter(func(item: Dictionary) -> bool:
		return item["kind"] == "feed" and item["from"] == Confessions.PAGE)


func _plain(text: String) -> bool:
	for index in text.length():
		if text.unicode_at(index) >= EMOJI_FROM:
			return false
	return not "harshal" in text.to_lower() and not "Asha" in text


# --- Whole lines, said once -------------------------------------------------------------

func test_every_group_and_page_line_is_whole_plain_and_once() -> void:
	var seen := {}
	var group := WardGroup.book()
	for pool: String in group["events"]:
		expect(not (group["events"][pool] as Array).is_empty(), "%s has exchanges" % pool)
		for lines: Array in group["events"][pool]:
			for line: Array in lines:
				expect(WardGroup.PEOPLE.has(str(line[0])), "%s speaks in the group" % line[0])
				var text := str(line[1])
				expect(_plain(text) and text.length() > 10, "plain: %s" % text)
				expect(not (seen.has(text)), "said once: %s" % text)
				seen[text] = true
	for poll: Dictionary in group["polls"]:
		expect(WardGroup.PEOPLE.has(str(poll["who"])), "a poll from the group")
		expect_equal((poll["options"] as Array).size(), 3, "three options: %s" % poll["q"])
		expect_equal((poll["results"] as Array).size(), 3, "a result for each: %s" % poll["q"])
		for text: String in [str(poll["q"])] + (poll["results"] as Array).map(func(line: Array) -> String: return str(line[1])):
			expect(not (seen.has(text)), "said once: %s" % text)
			seen[text] = true
	for line: Array in group["unvoted"]:
		expect(not (seen.has(str(line[1]))), "said once: %s" % line[1])
		seen[str(line[1])] = true
	var page := Confessions.book()
	for pool: String in page["events"]:
		for text: String in page["events"][pool]:
			expect(_plain(text), "plain: %s" % text)
			expect(not (seen.has(text)), "posted once: %s" % text)
			seen[text] = true
	for text: String in page["clues"]:
		expect(not (seen.has(text)), "posted once: %s" % text)
		seen[text] = true
	expect((page["clues"] as Array).size() > Confessions.GUESS_AFTER, "enough clues for the guess and after")
	expect_equal((page["guess"]["reply"] as Array).size(), (page["guess"]["answers"] as Array).size(), "an answer to each guess")


# --- The group ------------------------------------------------------------------------

func test_the_group_talks_about_the_day_after_work() -> void:
	var doctor := _doctor()
	_morning(doctor, 5)
	doctor.add_count("codes_run", 1)
	_evening(doctor, 5)
	var kept := Record.of_day(doctor, 5, WardGroup.KIND)
	expect(not kept.is_empty() and str(kept[0]["w"]).begins_with("code_lost:"), "a lost code is what the ward talks about")
	var said := _group(doctor)
	expect(not said.is_empty(), "the group has messages")
	for item: Dictionary in said:
		expect(int(item["at"]) >= WardGroup.TALK_FROM, "after work: %s" % item["text"])
	var words := str(said[0]["text"])
	_evening(doctor, 5)
	expect_equal(Record.of_day(doctor, 5, WardGroup.KIND).size(), kept.size(), "the day is written once")
	expect_equal(str(_group(doctor)[0]["text"]), words, "and reads the same again")


func test_the_most_newsworthy_thing_comes_first() -> void:
	var doctor := _doctor()
	_morning(doctor, 6)
	doctor.add_count("deaths", 1)
	doctor.add_count("faints", 1)
	doctor.add_count("casualty_seen", 12)
	var wishes := WardGroup.wishes(doctor, 6)
	expect_equal(wishes.slice(0, 3), ["faint", "death", "busy"], "a faint, then the death, then the busy day")
	_morning(doctor, 7)
	expect(WardGroup.wishes(doctor, 7).size() <= 1, "a quiet day has only the ward's small news, or nothing")


func test_nobody_in_the_group_who_isnt_there() -> void:
	var doctor := _doctor(1)
	for day in range(1, 61):
		_morning(doctor, day)
		match day % 5:
			0:
				doctor.add_count("codes_run", 1)
				doctor.add_count("codes_saved", 1)
			1:
				doctor.add_count("deaths", 1)
			2:
				doctor.add_count("casualty_seen", 11)
			3:
				doctor.add_count("spills", 1)
		_evening(doctor, day)
	var checked := 0
	for entry: Dictionary in Record.between(doctor, WardGroup.KIND, 1, 60):
		var day := int(entry["d"])
		var parts := str(entry["w"]).split(":")
		var lines: Array = []
		if parts[0] == "poll":
			var poll: Dictionary = WardGroup.polls()[int(parts[1])]
			lines.append([poll["who"], poll["q"]])
			lines.append_array(poll["results"])
		else:
			lines = WardGroup.pool(parts[0])[int(parts[1])]
		for line: Array in lines:
			checked += 1
			expect(WardGroup.here(str(line[0]), day), "%s is here on Day %d" % [line[0], day])
			for who: String in WardGroup.mentioned(str(line[1])):
				expect(WardGroup.here(who, day), "%s, named on Day %d, is here" % [who, day])
	expect(checked > 40, "the group talked most days (%d lines)" % checked)
	expect(not (WardGroup.here("zoya", 13)), "Zoya only from Day 14")
	expect(not (WardGroup.here("grace", 37)), "Grace is off")
	expect(not (WardGroup.here("tom", 31)), "Tom is a patient")


func test_each_exchange_once_a_career_then_the_pool_goes_quiet() -> void:
	var doctor := _doctor(1)
	var said := {}
	var saved := WardGroup.pool("code_saved").size()
	for day in range(1, 41):
		_morning(doctor, day)
		doctor.add_count("codes_run", 1)
		doctor.add_count("codes_saved", 1)
		_evening(doctor, day)
		for item: Dictionary in _group(doctor):
			if int(item["day"]) == day and item["from"] != "you" and not str(item["id"]).contains("#"):
				expect(not (said.has(item["text"])), "said once: %s" % item["text"])
				said[item["text"]] = true
	var codes := Record.between(doctor, WardGroup.KIND, 1, 40).filter(func(entry: Dictionary) -> bool:
		return str(entry["w"]).begins_with("code_saved:"))
	expect_equal(codes.size(), saved, "every saved-code exchange once, then no more")


func test_a_poll_the_doctor_answers_and_one_that_closes_without_them() -> void:
	var doctor := _doctor(1)
	var day := WardGroup.POLL_FROM_DAY
	while not WardGroup.poll_day(doctor, day):
		day += 1
	_morning(doctor, day)
	_evening(doctor, day)
	var id := WardGroup.poll_id(day)
	var asked := PhoneBook.items(doctor).filter(func(item: Dictionary) -> bool: return item["id"] == id)
	expect_equal(asked.size(), 1, "a poll goes up on Day %d" % day)
	doctor.day = day + 1
	doctor.minutes = 9 * 60
	expect_equal(str(PhoneBook.pending_reply(doctor, WardGroup.CHAT).get("id", "")), id, "the doctor can vote")
	expect(PhoneBook.answer(doctor, id, 1), "votes")
	var result := PhoneBook.items(doctor).filter(func(item: Dictionary) -> bool: return item["id"] == id + "#result")
	var poll: Dictionary = WardGroup.polls()[int(str(Record.between(doctor, WardGroup.KIND, day, day).filter(
		func(entry: Dictionary) -> bool: return str(entry["w"]).begins_with("poll:"))[0]["w"]).split(":")[1])]
	expect_equal(str(result[0]["text"]), str(poll["results"][1][1]), "the doctor's vote decides it")
	expect_equal(int(result[0]["stamp"]), PhoneBook.stamp(day + 1, 9 * 60 + WardGroup.RESULT_AFTER), "half an hour later")
	# The next poll, left alone.
	var next := day + 1
	while not WardGroup.poll_day(doctor, next):
		next += 1
	_morning(doctor, next)
	_evening(doctor, next)
	var other := WardGroup.poll_id(next)
	doctor.day = next + 1
	doctor.minutes = 22 * 60
	expect(not (PhoneBook.answer(doctor, other, 0)), "a closed poll takes no vote")
	expect(PhoneBook.pending_reply(doctor, WardGroup.CHAT).is_empty(), "nothing to answer")
	var closed := PhoneBook.items(doctor).filter(func(item: Dictionary) -> bool:
		return str(item["id"]).begins_with(other + "#"))
	expect(closed.size() >= 1, "the poll closed without the doctor")
	for item: Dictionary in closed:
		expect(int(item["stamp"]) >= PhoneBook.stamp(next + 1, WardGroup.CLOSES_AT), "at the closing time")


# --- The gossip page --------------------------------------------------------------------

func _career(doctor: PlayerProfile, last: int, met_lobo_on: int = 999) -> void:
	for day in range(1, last + 1):
		_morning(doctor, day)
		if day == met_lobo_on:
			doctor.set_flag("played_ah_e_lobo_one")
		if day % 7 == 3:
			doctor.add_count("codes_run", 1)
			doctor.add_count("codes_saved", 1)
		_evening(doctor, day, {"bed": 25 * 60 + 30 if day % 4 == 0 else 23 * 60, "ate": day % 5 != 0})


func test_the_page_posts_from_day_ten_and_on_dialysis_days_later() -> void:
	var doctor := _doctor(1)
	_career(doctor, 80)
	var posts := Record.between(doctor, Confessions.KIND, 1, 80)
	expect(posts.size() > 20, "the page posts often (%d)" % posts.size())
	var last := 0
	for entry: Dictionary in posts:
		var day := int(entry["d"])
		expect(day >= Confessions.FROM_DAY, "from Day 10")
		expect(last == 0 or day - last >= Confessions.GAP, "never two days running")
		if day > DayHooks.LAST_STORY_DAY:
			expect(Rival.weekday(day) in Confessions.DIALYSIS, "a Chief's Day %d is a dialysis day" % day)
		last = day
	var kinds := posts.map(func(entry: Dictionary) -> String: return str(entry["w"]).split(":")[0])
	expect("late" in kinds or "no_dinner" in kinds, "it noticed the nights")
	for index in range(posts.size()):
		var clue := str(posts[index]["w"]).begins_with("clue:")
		if index < Confessions.CLUE_EVERY * (Confessions.clues().size()):
			expect_equal(clue, (index + 1) % Confessions.CLUE_EVERY == 0, "every third post is a clue")


func test_the_guess_comes_once_the_doctor_has_met_mr_lobo_and_is_remembered() -> void:
	var doctor := _doctor(1)
	_career(doctor, 40)
	expect_equal(doctor.count("cf_guess_day"), 0, "no guess before meeting him")
	_career(doctor, 80, 41)
	var asked_on := doctor.count("cf_guess_day")
	expect(asked_on > 41, "the guess comes after meeting him (Day %d)" % asked_on)
	doctor.day = asked_on
	doctor.minutes = 22 * 60
	PhoneBook.forget()
	expect_equal(str(PhoneBook.pending_reply(doctor, Confessions.PAGE).get("id", "")), Confessions.GUESS_ID, "the page asks")
	expect(PhoneBook.answer(doctor, Confessions.GUESS_ID, 0), "the doctor guesses Mr. Lobo")
	expect(doctor.has_flag(Confessions.NAMED), "remembered")
	var back := PhoneBook.items(doctor).filter(func(item: Dictionary) -> bool: return item["id"] == Confessions.GUESS_ID + "#back")
	expect(not (str(back[0]["text"]).to_lower().contains("yes")), "it never says yes")
	var reveal: Array = StoryBook.chapter("after_hours")["ah_e_lobo_two"]
	expect(JSON.stringify(reveal).contains(Confessions.NAMED), "Mr. Lobo remembers the guess")


func test_confession_numbers_only_climb_and_the_page_stops_when_shut() -> void:
	var doctor := _doctor(1)
	doctor.set_flag("ah_spark")
	_career(doctor, 30)
	var last := 0
	var count := 0
	for item: Dictionary in _posts(doctor):
		var text := str(item["text"])
		if str(item["id"]).begins_with("cf_"):
			expect(text.begins_with(Confessions.PREFIX), "numbered: %s" % text)
		if not text.begins_with(Confessions.PREFIX):
			continue
		var number := int(text.substr(Confessions.PREFIX.length(), text.find(":") - Confessions.PREFIX.length()).replace(",", ""))
		expect(number > last, "climbs: %s" % text)
		last = number
		count += 1
	expect(count >= 3, "the page posted (%d)" % count)
	expect_equal(Confessions.grouped(12345), "12,345", "numbers with commas")
	doctor.set_flag("ah_l_shut")
	var before := Record.between(doctor, Confessions.KIND, 1, 200).size()
	for day in range(31, 50):
		_morning(doctor, day)
		_evening(doctor, day)
	expect_equal(Record.between(doctor, Confessions.KIND, 1, 200).size(), before, "nothing after the page is shut")


func test_the_new_spoken_lines_are_directed() -> void:
	var directions: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_direction.json")) as Dictionary)["lines"]
	var reveal: Array = StoryBook.chapter("after_hours")["ah_e_lobo_two"]
	var text := JSON.stringify(reveal)
	for line: String in ["You guessed it in one", "You guessed somebody else"]:
		expect(text.contains(line), "the line is in the reveal")
		var found := false
		for key: String in directions:
			if key.begins_with(line):
				found = true
		expect(found, "directed: %s" % line)


# --- The 2 AM calls -------------------------------------------------------------------

func _night_doctor() -> PlayerProfile:
	var doctor := _doctor(20)
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	return doctor


## The first day from a day that the ward rings in the night after.
func _call_night(doctor: PlayerProfile, from: int) -> int:
	var day := from
	while NightCalls.tonight(doctor, day).is_empty() or not Life.party_on(doctor, day).is_empty() \
			or not AfterHours.tonight(doctor, day).is_empty():
		day += 1
	return day


func test_the_calls_are_whole_once_each_and_from_day_fourteen() -> void:
	var doctor := _night_doctor()
	var seen := {}
	for entry: Dictionary in NightCalls.calls():
		var id := str(entry["id"])
		var steps := NightCalls.steps(id)
		expect(not steps.is_empty(), "%s is written" % id)
		var text := JSON.stringify(steps)
		for suffix: String in entry["minutes"]:
			expect(text.contains("nc_%s_%s" % [id, suffix]), "%s: an answer sets %s" % [id, suffix])
			expect(not str((entry["morning"] as Dictionary).get(suffix, "")).is_empty(), "%s: a morning for %s" % [id, suffix])
		expect(not str(entry["title"]).is_empty() and not str(entry["sub"]).is_empty(), "%s has its card" % id)
		for line: String in (entry["morning"] as Dictionary).values():
			expect(_plain(line) and not seen.has(line), "said once: %s" % line)
			seen[line] = true
	expect(NightCalls.tonight(doctor, 13).is_empty(), "no intern to ring before Day 14")
	var nights := 0
	for day in range(14, 200):
		if not NightCalls.tonight(doctor, day).is_empty():
			nights += 1
			doctor.add_count(NightCalls.TAKEN, 1)
	expect_equal(nights, NightCalls.calls().size(), "every call once, then the nights are quiet")


func test_answering_costs_sleep_and_comes_back_in_the_morning() -> void:
	var doctor := _night_doctor()
	var day := _call_night(doctor, 14)
	doctor.day = day + 1
	var evening := add_node(Evening.new(doctor, day, 18 * 60 + 40)) as Evening
	expect(Autoplay.until(evening, func() -> bool: return evening.phase == "menu"), "the evening")
	evening.choose("bed")
	expect(Autoplay.until(evening, func() -> bool: return evening.talking == "night", 1), "the phone rings in the night")
	expect(Autoplay.until(evening, func() -> bool: return evening.is_done(), 1), "and the night ends")
	var first: Dictionary = NightCalls.calls()[0]
	var kept := Record.of_day(doctor, day, NightCalls.KIND)
	expect(not kept.is_empty() and str(kept[0]["w"]) == str(first["id"]), "the first call, noted")
	var did := str(kept[0]["x"])
	expect(not did.is_empty(), "with what the doctor did (%s)" % did)
	var woken := int(first["minutes"][did])
	expect(doctor.count(Life.LOST) >= woken, "it cost %d minutes of sleep" % woken)
	expect_equal(doctor.count(NightCalls.TAKEN), 1, "one call taken")
	doctor.day = day + 1
	var lines := Life.morning(doctor)
	expect(str(first["morning"][did]) in lines, "the morning knows how it went: %s" % [lines])


func test_a_party_night_or_a_night_with_somebody_waiting_has_no_call() -> void:
	var doctor := _night_doctor()
	var day := 14
	while NightCalls.tonight(doctor, day).is_empty() or Life.party_on(doctor, day).is_empty():
		day += 1
		if day > 400:
			break
	if day <= 400:
		doctor.day = day + 1
		var evening := add_node(Evening.new(doctor, day, 18 * 60 + 40)) as Evening
		expect(Autoplay.until(evening, func() -> bool: return evening.phase == "menu"), "the evening")
		evening.choose("bed")
		expect(Autoplay.until(evening, func() -> bool: return evening.is_done(), 0), "bed")
		expect_equal(doctor.count(NightCalls.TAKEN), 0, "no call on Day %d, a party night" % day)


# --- The phone in bed -----------------------------------------------------------------

func test_scrolling_in_bed_reads_the_real_feed_one_more_at_a_time_and_never_twice() -> void:
	var doctor := _night_doctor()
	doctor.day = 12
	doctor.set_count("hospital_seed", 4242)
	var evening := add_node(Evening.new(doctor, 11, 18 * 60 + 40)) as Evening
	expect(Autoplay.until(evening, func() -> bool: return evening.phase == "menu"), "the evening")
	evening.choose("hostel")
	expect(Autoplay.until(evening, func() -> bool: return evening.phase == "menu"), "home")
	var waiting := evening._new_posts()
	expect(waiting.size() >= 2, "the feed has posts tonight (%d)" % waiting.size())
	var start := evening.minutes
	evening.choose("scroll")
	var first := str(waiting[0]["text"])
	expect(Autoplay.until(evening, func() -> bool: return evening.phase == "menu"), "back to the menu")
	expect_equal(evening.minutes, start + 15, "fifteen minutes")
	expect_equal(Array(evening.panel.row_ids())[0], "more", "one more, first in the list")
	var shown := 1
	while evening.available("more"):
		evening.choose("more")
		expect(Autoplay.until(evening, func() -> bool: return evening.phase == "menu"), "one more")
		shown += 1
	expect_equal(evening.minutes, start + 15 * shown, "fifteen minutes a post (%d)" % shown)
	expect(shown <= Evening.SCROLL_MOST, "it stops somewhere")
	expect(doctor.count(Evening.SCROLL_SEEN) >= int(waiting[0]["stamp"]), "the newest post is seen")
	var later := add_node(Evening.new(doctor, 11, 18 * 60 + 40)) as Evening
	later.minutes = evening.minutes
	for post: Dictionary in later._new_posts():
		expect(str(post["text"]) != first, "a post scrolled past isn't new again")


# --- Evening invitations ---------------------------------------------------------------

## The first day from a day with an invitation to chai.
func _chai_day(doctor: PlayerProfile, from: int) -> int:
	var day := from
	while day < 200:
		doctor.day = day
		Invitations.write(doctor, day)
		if str(Invitations.today(doctor, day).get("kind", "")) == "chai" and AfterHours.tonight(doctor, day).is_empty() \
				and NightCalls.tonight(doctor, day).is_empty():
			return day
		day += 1
	return -1


func test_every_invitation_text_is_whole_and_once() -> void:
	var seen := {}
	var data := Invitations.book()
	for who: String in data["chai"]:
		expect(PhoneBook.contacts().has(who), "%s is on the phone" % who)
		expect(((data["missed"]["chai"] as Dictionary).get(who, []) as Array).size() >= (data["chai"][who] as Array).size(),
			"%s has a text for each chai missed" % who)
		for text: String in data["chai"][who]:
			expect(_plain(text) and not seen.has(text), "once: %s" % text)
			seen[text] = true
	for bowler: String in data["cricket"]:
		expect(bowler in CricketNights.BOWLERS, "%s bowls" % bowler)
		for line: Array in data["cricket"][bowler]:
			expect(PhoneBook.contacts().has(str(line[0])), "%s sends it" % line[0])
			expect(((data["missed"]["cricket"] as Dictionary).get(str(line[0]), []) as Array).size() > 0, "and can text after")
			expect(_plain(str(line[1])) and not seen.has(str(line[1])), "once: %s" % line[1])
			seen[str(line[1])] = true
	for kind: String in data["missed"]:
		for who: String in data["missed"][kind]:
			for text: String in data["missed"][kind][who]:
				expect(_plain(text) and not seen.has(text), "once: %s" % text)
				seen[text] = true


func test_an_invitation_arrives_in_the_afternoon_and_the_evening_says_who_asked() -> void:
	var doctor := _night_doctor()
	var day := _chai_day(doctor, 5)
	expect(day > 0, "a chai invitation comes (Day %d)" % day)
	var asked := Invitations.today(doctor, day)
	doctor.day = day
	doctor.minutes = 18 * 60
	PhoneBook.forget()
	var texts := PhoneBook.items(doctor).filter(func(item: Dictionary) -> bool: return item["id"] == "inv_%d" % day)
	expect_equal(texts.size(), 1, "a text from %s" % asked["who"])
	expect(PhoneBook.has_arrived(doctor, texts[0]), "by the end of the afternoon")
	doctor.day = day + 1
	var trust := doctor.trust(str(asked["who"]), 50)
	var evening := add_node(Evening.new(doctor, day, 18 * 60 + 40)) as Evening
	expect(Autoplay.until(evening, func() -> bool: return evening.phase == "menu"), "the evening")
	var canteen: Dictionary = evening.rows().filter(func(row: Dictionary) -> bool: return row["id"] == "canteen")[0]
	expect(bool(canteen["highlight"]) and str(canteen["sub"]).contains(Life.short_name(str(asked["who"]))),
		"the canteen says who asked: %s" % canteen["sub"])
	evening.choose("bed")
	expect(Autoplay.until(evening, func() -> bool: return evening.is_done(), 0), "straight to bed instead")
	expect(doctor.trust(str(asked["who"]), 50) < trust, "a little trust lost")
	PhoneBook.forget()
	var back := PhoneBook.items(doctor).filter(func(item: Dictionary) -> bool: return item["id"] == "inv_%d_missed" % day)
	expect_equal(back.size(), 1, "and %s texts about it that night" % asked["who"])

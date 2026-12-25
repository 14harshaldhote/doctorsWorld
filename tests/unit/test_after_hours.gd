extends TestCase
## After hours (story/nights.json, story/after_hours.json): written once with
## stand-ins, it must come out whole and sensible for a man's career and a
## woman's: real people, every word filled in, every flag it asks about set
## somewhere, every scene in a real place on a real day, and nothing twice.

const SIDES := ["man", "woman"]
## What the story runner still fills in itself.
const RUNNER_TOKENS := ["called", "name", "first", "last", "title"]
## Flags the talks read that come from the rest of the story.
## Flags set outside the after-hours story: an operation, and the doctor's
## guess at who writes the gossip page (Confessions, 1.31.0).
const OUTSIDE_FLAGS := ["op_farida_failed", "confessions_named", "confessions_missed"]


func _profile(side: String, day: int = 9) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.name = "Kiran Rao"
	profile.gender = side
	profile.day = day
	profile.created = true
	profile.opening_seen = true
	return profile


func _actions() -> Array:
	return Ward.ACTIONS + Evening.ACTIONS + StoryPlayer.GENERIC


func _tokens_left(text: String) -> PackedStringArray:
	var left := PackedStringArray()
	var regex := RegEx.create_from_string("\\{([A-Za-z_]+)\\}")
	for found in regex.search_all(text):
		if found.get_string(1) not in RUNNER_TOKENS:
			left.append(found.get_string(1))
	return left


func test_both_sides_are_valid_conversations_with_real_people() -> void:
	var cast := StoryBook.cast()
	var talks: Dictionary = StoryBook.chapter(AfterHours.TALKS)
	expect(talks.size() >= 16, "the story from Day 9 to Day 27 is there")
	for side: String in SIDES:
		var resolved: Dictionary = AfterHours.resolve(talks, side)
		for id: String in resolved:
			var problems := StoryRunner.validate(resolved[id], cast, _actions(), "%s.%s" % [side, id])
			expect(problems.is_empty(), "\n".join(problems))
			var text := JSON.stringify(resolved[id])
			expect(not text.contains("\"flirt\"") and not text.contains("\"mate\""), "%s.%s names real people" % [side, id])
			var left := _tokens_left(text)
			expect(left.is_empty(), "%s.%s fills in %s" % [side, id, ", ".join(left)])


func test_each_side_meets_its_own_people() -> void:
	var man := _profile("man")
	var woman := _profile("woman")
	expect_equal(AfterHours.cast_id("flirt", "man"), "rhea", "a man is asked out by Rhea")
	expect_equal(AfterHours.cast_id("flirt", "woman"), "aditya", "a woman by Aditya")
	expect_equal(AfterHours.cast_id("mate", "man"), "neil", "a man's night nurse is Neil")
	expect_equal(AfterHours.cast_id("mate", "woman"), "tanya", "a woman's is Tanya")
	expect(AfterHours.in_this_career("rhea", man) and not AfterHours.in_this_career("aditya", man))
	expect(AfterHours.in_this_career("tanya", woman) and not AfterHours.in_this_career("neil", woman))
	expect(AfterHours.in_this_career("grover", man) and AfterHours.in_this_career("grace", woman),
		"everyone else is in every career")
	for id: String in ["rhea", "aditya", "neil", "tanya", "grover"]:
		expect(CastLooks.has(id), "%s has a look" % id)
		expect(StoryBook.cast().has(id), "%s is in the cast" % id)
	var steps := AfterHours.steps("ah_ring", woman)
	var text := JSON.stringify(steps)
	expect(text.contains("Ishita") and text.contains("sherwani") and not text.contains("lehenga"),
		"a woman's flirt marries a woman of their parents' choosing, in a sherwani")
	text = JSON.stringify(AfterHours.steps("ah_mate_night", man))
	expect(text.contains("I like men") and text.contains("Elaine"), "Neil likes men; his mother found him Elaine")


func test_every_flag_the_story_asks_about_is_set_somewhere() -> void:
	var source := JSON.stringify(StoryBook.chapter(AfterHours.TALKS)) + JSON.stringify(AfterHours.rules())
	var set_flags := {}
	var flag_regex := RegEx.create_from_string("\"flag\":\"([a-z0-9_]+)\"")
	for found in flag_regex.search_all(source):
		set_flags[found.get_string(1)] = true
	# Evening and endless scenes mark themselves played.
	for raw: Dictionary in AfterHours.rules()["evenings"] + AfterHours.endless_episodes():
		set_flags[AfterHours.played_flag(str(raw["talk"]))] = true
	var asked := RegEx.create_from_string("\"(?:if|when)\":\"([^\"]+)\"")
	for found in asked.search_all(source):
		for part in found.get_string(1).replace("|", "&").split("&"):
			var flag := part.trim_prefix("!")
			if flag in OUTSIDE_FLAGS or flag.begins_with("r:") or flag.begins_with("rank>="):
				continue
			expect(set_flags.has(flag), "the story sets %s before asking about it" % flag)


## The talk each answer is given in: {flag: talk}.
func _answer_talks() -> Dictionary:
	var found := {}
	var talks: Dictionary = StoryBook.chapter(AfterHours.TALKS)
	var flag_regex := RegEx.create_from_string("\"flag\":\"([a-z0-9_]+)\"")
	for talk: String in talks:
		for hit in flag_regex.search_all(JSON.stringify(talks[talk])):
			found[hit.get_string(1)] = talk
	return found


func test_every_answer_comes_back_in_a_later_scene_or_a_text() -> void:
	var asked := {}
	var condition := RegEx.create_from_string("\"(?:if|when)\":\"([^\"]+)\"")
	var source := JSON.stringify(StoryBook.chapter(AfterHours.TALKS)) + JSON.stringify(AfterHours.rules())
	for found in condition.search_all(source):
		for part in found.get_string(1).replace("|", "&").split("&"):
			asked[part.trim_prefix("!")] = true
	var answers := _answer_talks()
	for flag: String in answers:
		expect(asked.has(flag), "somebody remembers %s" % flag)
	# A text about an answer comes after the scene that asked it: within two
	# days of a scene on a fixed day, or once an endless scene has played.
	var days := {}
	for raw: Dictionary in AfterHours.rules()["ward"] + AfterHours.rules()["evenings"]:
		days[str(raw["talk"])] = int(raw["day"])
	var phone: Dictionary = AfterHours.rules()["phone"]
	var texts := 0
	for entry: Dictionary in (phone["chats"] as Array) + (phone["feed"] as Array):
		if not str(entry["id"]).begins_with("ahcb_") or entry.has("answer_to"):
			continue
		texts += 1
		var flag := str(entry.get("when", "")).split("&")[0]
		expect(answers.has(flag), "%s answers a choice" % entry["id"])
		var talk := str(answers.get(flag, ""))
		if entry.has("after"):
			expect(str(entry["after"]) == talk, "%s comes after %s" % [entry["id"], talk])
			expect(int(entry.get("days_after", 0)) in range(1, 5), "%s comes a few days later" % entry["id"])
		else:
			expect(days.has(talk), "%s follows a scene on a fixed day" % entry["id"])
			var gap := int(entry.get("day", 0)) - int(days.get(talk, -9))
			expect(gap >= 0 and gap <= 2, "%s comes up to two days after %s" % [entry["id"], talk])
		expect(str(entry["text"]).split(" ").size() <= 45, "%s is a text, not a letter" % entry["id"])
	expect(texts >= 60, "the old answers get their texts (%d)" % texts)


func test_ward_scenes_join_real_days_in_real_places() -> void:
	for side: String in SIDES:
		var profile := _profile(side)
		for raw: Dictionary in AfterHours.rules()["ward"]:
			var day := int(raw["day"])
			profile.day = day
			expect(WardStory.DAYS.has(day), "day %d is a ward day" % day)
			var base: Array[Dictionary] = []
			base.assign(WardStory.DAYS[day])
			for key: String in ["after", "before"]:
				if raw.has(key):
					expect(base.any(func(beat: Dictionary) -> bool: return beat.get("id") == raw[key]),
						"day %d has a beat called %s" % [day, raw[key]])
			var beats := AfterHours.with_beats(base.duplicate(), profile, day)
			var mine: Array = beats.filter(func(beat: Dictionary) -> bool: return beat.get("id") == raw["id"])
			expect_equal(mine.size(), 1, "%s joins day %d once" % [raw["id"], day])
			if mine.is_empty():
				continue
			var beat: Dictionary = mine[0]
			expect(AfterHours.is_talk(str(beat["talk"])), "%s's talk exists" % beat["id"])
			expect(StoryBook.cast().has(str(beat["with"])), "%s is with a real person" % beat["id"])
			for spot: Variant in beat.get("put", []) + beat.get("put_end", []):
				var who := str(spot[0])
				expect(who == "you" or CastLooks.has(who), "%s can be put on the ward" % who)
			var left := _tokens_left(JSON.stringify(beat))
			expect(left.is_empty(), "%s fills in %s" % [beat["id"], ", ".join(left)])
	var night := AfterHours.with_beats(_typed(WardStory.DAYS[16]), _profile("man", 16), 16)
	var ids := night.map(func(beat: Dictionary) -> String: return str(beat.get("id")))
	expect(ids.find("ah_mate_night") == ids.find("dawn") - 1, "the side room comes just before dawn")


func _typed(source: Array) -> Array[Dictionary]:
	var made: Array[Dictionary] = []
	made.assign(source.duplicate())
	return made


func test_evenings_happen_once_in_real_places() -> void:
	for side: String in SIDES:
		for raw: Dictionary in AfterHours.rules()["evenings"]:
			var place := str(raw["place"])
			expect(place == "dark" or place in EveningSet.PLACES, "%s is a real place" % place)
			expect(AfterHours.is_talk(str(raw["talk"])), "%s exists" % raw["talk"])
			expect(StoryBook.cast().has(AfterHours.cast_id(str(raw["with"]), side)), "%s is someone" % raw["with"])
	var profile := _profile("man", 12)
	var tonight := AfterHours.tonight(profile, 11)
	expect_equal(tonight.get("talk"), "ah_ask", "Day 11's evening is the ask")
	expect_equal(tonight.get("title"), "Rhea is on the terrace")
	profile.set_flag(AfterHours.played_flag("ah_ask"))
	expect(AfterHours.tonight(profile, 11).is_empty(), "and it never plays twice")
	expect(AfterHours.tonight(profile, 18).is_empty(), "Grover's office only if the doctor said yes")
	profile.set_flag("ah_grover_yes")
	expect_equal(AfterHours.tonight(profile, 18).get("talk"), "ah_grover_room")


func test_the_phone_holds_the_texts_for_this_career_only() -> void:
	var contacts := PhoneBook.contacts()
	for side: String in SIDES:
		var profile := _profile(side)
		var before := AfterHours.phone(profile, "chats") + AfterHours.phone(profile, "feed")
		expect(not before.any(func(entry: Dictionary) -> bool:
				return str(entry["id"]).begins_with("ahe_") and not entry.has("answer_to")),
			"nothing from the endless days arrives before its scene")
		# Every scene played on Day 40: everything after one arrives.
		for raw: Dictionary in AfterHours.endless_episodes():
			AfterHours.mark_played(profile, str(raw["talk"]), 40)
		var chats := AfterHours.phone(profile, "chats")
		var ids := {}
		for entry: Dictionary in chats:
			ids[entry["id"]] = true
		for entry: Dictionary in chats + AfterHours.phone(profile, "feed"):
			for key: String in ["chat", "from"]:
				if entry.has(key):
					expect(contacts.has(str(entry[key])), "%s is in the phone" % entry[key])
			if entry.has("answer_to"):
				expect(ids.has(entry["answer_to"]), "%s answers a real message" % entry["id"])
			var left := _tokens_left(JSON.stringify(entry))
			expect(left.is_empty(), "%s fills in %s" % [entry["id"], ", ".join(left)])
			if str(entry["id"]).begins_with("ahe_") and not entry.has("answer_to"):
				expect(int(entry["day"]) > 40 and not entry.has("after"), "%s arrives after its scene" % entry["id"])
	var woman := _profile("woman", 10)
	PhoneBook.forget()
	var texts := PhoneBook.items(woman).filter(func(item: Dictionary) -> bool: return item.get("chat") == "aditya")
	expect(not texts.is_empty(), "Aditya texts a woman's doctor on Day 9")
	var wrong := PhoneBook.items(woman).filter(func(item: Dictionary) -> bool: return item.get("chat") == "rhea")
	expect(wrong.is_empty(), "Rhea never does")


func test_the_ask_plays_through_and_remembers_the_answer() -> void:
	for side: String in SIDES:
		var profile := _profile(side, 11)
		var runner := StoryRunner.new(profile)
		runner.start(AfterHours.steps("ah_ask", profile))
		var picked := false
		for guard in 200:
			var event := runner.next()
			if event["type"] == "end":
				break
			if event["type"] == "choice":
				var tones: Array = (event["options"] as Array).map(func(option: Dictionary) -> String: return option["tone"])
				runner.choose(maxi(0, tones.find("Yes")))
				picked = true
		expect(picked and profile.has_flag("ah_fling"), "%s: saying yes is remembered" % side)


func test_an_evening_with_someone_waiting_plays_it_first_then_the_menu() -> void:
	var profile := _profile("woman", 12)
	var evening := add_node(Evening.new(profile, 11, 18 * 60 + 40)) as Evening
	expect_equal(evening.after.get("talk"), "ah_ask", "Aditya is waiting on Day 11")
	var start := evening.minutes
	var got_there := Autoplay.until(evening, func() -> bool: return evening.phase == "menu", 1, 0.8, 400.0)
	expect(got_there, "the evening goes on to the menu")
	expect(profile.has_flag(AfterHours.played_flag("ah_ask")), "the talk counts as played")
	expect(evening.minutes >= start + 40, "it took time out of the evening")
	expect_equal(evening.where, "canteen", "and the evening goes on from the canteen")


func test_a_new_career_says_who_the_doctor_is_and_an_old_one_is_asked_once() -> void:
	var fresh := PlayerProfile.new()
	var naming := add_node(NameScreen.new(fresh)) as NameScreen
	naming.name_field.text = "Kiran Rao"
	naming._refresh()
	expect(naming.next_button.disabled, "Next waits until the doctor is a man or a woman")
	(naming.find_child("GenderWoman", true, false) as Button).pressed.emit()
	expect(not naming.next_button.disabled)
	naming._on_next()
	expect_equal(fresh.gender, "woman")
	var old := {"name": "Kiran Rao", "created": true, "day": 6, "name_checked": true}
	var loaded := PlayerProfile.from_dict(old)
	expect(loaded.needs_gender(), "a career from before 1.23.0 is asked")
	loaded.gender = "man"
	expect(not PlayerProfile.from_dict(loaded.to_dict()).needs_gender(), "and the answer is kept")
	loaded.day = 12
	var later := add_node(NameScreen.new(loaded, true)) as NameScreen
	(later.find_child("GenderWoman", true, false) as Button).pressed.emit()
	later._on_next()
	expect_equal(loaded.gender, "man", "after Day 9 the answer stays: people have already asked")


func test_no_line_is_said_twice_and_no_real_names_slip_in() -> void:
	for side: String in SIDES:
		var seen := {}
		var lines: Array[Dictionary] = []
		StoryBook._collect_lines(AfterHours.resolve(StoryBook.chapter(AfterHours.TALKS), side), lines)
		for line: Dictionary in lines:
			if line["who"] == "you":
				continue
			var key := "%s|%s" % [line["who"], line["text"]]
			expect(not seen.has(key), "%s says it once: %s" % [line["who"], line["text"]])
			seen[key] = true
			var lower := str(line["text"]).to_lower()
			expect(not lower.contains("harshal") and not lower.contains("asha"), "no real or sample names")


# --- The endless days ------------------------------------------------------------

## A whole run of endless days for one career: from Day 30 to Day 400, an
## evening every day, any scene waiting played through with choices picked
## by the seed. Returns [[day, talk], ...].
func _endless_run(profile: PlayerProfile, seed_value: int) -> Array:
	var picker := SeededRandom.new(seed_value)
	var played := []
	for day in range(30, 401):
		profile.day = day
		var waiting := AfterHours.tonight(profile, day)
		if waiting.is_empty():
			continue
		var runner := StoryRunner.new(profile)
		runner.start(AfterHours.steps(str(waiting["talk"]), profile))
		for guard in 300:
			var event := runner.next()
			if event["type"] == "end":
				break
			if event["type"] == "choice":
				runner.choose(picker.next_int((event["options"] as Array).size()))
		AfterHours.mark_played(profile, str(waiting["talk"]), day)
		played.append([day, str(waiting["talk"]), waiting])
	return played


## A career's history from Day 9 to Day 28, as flags.
const HISTORIES := [
	["ah_met", "ah_fling", "ah_affair", "ah_stopped", "ah_mate_met", "ah_mate_kiss", "ah_mate_together",
		"ah_grover_met", "ah_grover_recorded", "ah_grover_out"],
	["ah_met", "ah_fling", "ah_affair", "ah_let_go", "ah_mate_met", "ah_mate_friend", "ah_grover_met",
		"ah_grover_moved"],
	["ah_met", "ah_no", "ah_friends", "ah_mate_met", "ah_mate_away", "ah_grover_met", "ah_grover_cleared"],
	[],
]


func test_endless_scenes_come_every_five_to_eight_days_and_never_twice() -> void:
	var seen := {}
	for run in 48:
		var side: String = SIDES[run % 2]
		var profile := _profile(side, 30)
		profile.set_count("hospital_seed", 1000 + run)
		for flag: String in HISTORIES[run % HISTORIES.size()]:
			profile.set_flag(flag)
		var played := _endless_run(profile, run)
		var talks := {}
		var last := -100
		for entry: Array in played:
			var day: int = entry[0]
			var talk: String = entry[1]
			var raw: Dictionary = entry[2]
			expect(not talks.has(talk), "run %d: %s plays once" % [run, talk])
			talks[talk] = true
			seen[talk] = true
			expect(day - last >= 5, "run %d: %s comes at least five days after the last scene" % [run, talk])
			last = day
			var people: Array = [str(raw.get("with", ""))] + Array(raw.get("also", []))
			for who: String in people:
				expect(StoryBook.cast().has(who) and CastLooks.has(who), "%s is a real person with a look" % who)
				expect(AfterHours.in_this_career(who, profile), "run %d: %s belongs in a %s's career" % [run, who, side])
			expect(str(raw["place"]) == "dark" or str(raw["place"]) in EveningSet.PLACES, "%s is in a real place" % talk)
			expect(_tokens_left(JSON.stringify(raw)).is_empty(), "%s's card is filled in" % talk)
			if "grace" in people:
				expect(not ChiefDays.grace_away(day), "Grace isn't on leave for %s" % talk)
		expect(played.size() >= 14, "run %d: a career gets a long story after Day 28 (%d scenes)" % [run, played.size()])
		if HISTORIES[run % HISTORIES.size()].is_empty():
			expect(not talks.has("ah_e_flirt_one") and not talks.has("ah_e_mate_one"),
				"an old career that never met them doesn't get their sequels")
	for raw: Dictionary in AfterHours.endless_episodes():
		expect(seen.has(str(raw["talk"])), "%s can happen in some career" % raw["talk"])


func test_endless_scenes_wait_for_what_comes_before_them() -> void:
	var profile := _profile("man", 30)
	for flag: String in HISTORIES[0]:
		profile.set_flag(flag)
	var order := {}
	for entry: Array in _endless_run(profile, 7):
		order[entry[1]] = entry[0]
	for raw: Dictionary in AfterHours.endless_episodes():
		if not order.has(str(raw["talk"])) or not raw.has("after"):
			continue
		var before: Array = (raw["after"] as Array).filter(func(talk: Variant) -> bool: return order.has(str(talk)))
		expect(not before.is_empty(), "%s follows a scene that played" % raw["talk"])
		for talk: Variant in before:
			expect(int(order[raw["talk"]]) - int(order[str(talk)]) >= int(raw["days"]),
				"%s waits %d days after %s" % [raw["talk"], raw["days"], talk])
	var woman := _profile("woman", 29)
	expect(AfterHours.tonight(woman, 29).is_empty(), "nothing endless before Day 30")
	expect(not AfterHours.tonight(woman, 30).is_empty(), "something on Day 30")


func test_one_side_hears_its_own_version_of_a_scene() -> void:
	var man := JSON.stringify(AfterHours.steps("ah_e_rad_two", _profile("man")))
	var woman := JSON.stringify(AfterHours.steps("ah_e_rad_two", _profile("woman")))
	expect(man.contains("vikas") and man.contains("app") and not man.contains("Manish"), "a man's radiologist is Vikas")
	expect(woman.contains("shalini") and woman.contains("Manish") and not woman.contains("Pallavi"),
		"a woman's is Shalini")
	expect(not man.contains("\"side\"") and not woman.contains("\"side\""), "no side marks are left in")


func test_two_careers_meet_people_in_two_orders() -> void:
	var orders := {}
	for seed_value in 6:
		var profile := _profile("man", 30)
		profile.set_count("hospital_seed", 100 + seed_value)
		for flag: String in HISTORIES[1]:
			profile.set_flag(flag)
		var names := []
		for entry: Array in _endless_run(profile, 7).slice(0, 8):
			names.append(str(entry[1]))
		orders["|".join(names)] = true
	expect(orders.size() >= 4, "%d orders in six careers" % orders.size())


func test_an_endless_scene_for_two_plays_in_the_canteen_then_the_menu() -> void:
	var profile := _profile("woman", 61)
	for raw: Dictionary in AfterHours.endless_episodes():
		if str(raw["talk"]) != "ah_e_tom_two":
			AfterHours.mark_played(profile, str(raw["talk"]), 35)
	profile.set_count(AfterHours.NEXT, 0)
	var evening := add_node(Evening.new(profile, 60, 19 * 60)) as Evening
	expect_equal(evening.after.get("talk"), "ah_e_tom_two", "Priya and Tom are waiting")
	var got_there := Autoplay.until(evening, func() -> bool: return evening.phase == "menu", 1, 0.8, 600.0)
	expect(got_there, "the evening goes on to the menu")
	expect(profile.has_flag(AfterHours.played_flag("ah_e_tom_two")), "the scene counts as played")
	expect_equal(profile.count(AfterHours.PLAYED_ON + "ah_e_tom_two"), 60, "on the day it played")
	var next := profile.count(AfterHours.NEXT)
	expect(next >= 65 and next <= 68, "the next scene waits five to eight days (%d)" % next)


func test_a_dark_endless_scene_plays_over_black_then_the_menu() -> void:
	var profile := _profile("man", 61)
	profile.set_flag("ah_r_dinner")
	for raw: Dictionary in AfterHours.endless_episodes():
		if str(raw["talk"]) != "ah_e_rep_two":
			AfterHours.mark_played(profile, str(raw["talk"]), 35)
	profile.set_count(AfterHours.NEXT, 0)
	var evening := add_node(Evening.new(profile, 60, 19 * 60)) as Evening
	expect_equal(evening.after.get("talk"), "ah_e_rep_two", "dinner with the rep")
	var got_there := Autoplay.until(evening, func() -> bool: return evening.phase == "menu", 1, 0.8, 600.0)
	expect(got_there, "the evening goes on to the menu")
	expect(evening.minutes >= 19 * 60 + 150, "dinner took the evening")

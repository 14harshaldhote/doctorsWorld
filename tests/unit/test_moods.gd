extends TestCase
## People with moods of their own (1.47.0): what puts them in one, how it
## shows on the ward and on the Team page, and what they do about it.

const EVERYONE := ["priya", "grace", "tom", "khan", "iyer", "sethi", "zoya", "malhotra"]


func _doctor(day: int, seed_value: int = 777) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Desai"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.set_count("hospital_seed", seed_value)
	return doctor


func _all_here(_who: String) -> bool:
	return true


func test_the_book_hangs_together() -> void:
	var directions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_direction.json"))["lines"]
	expect(Moods.acts().size() >= 24, "plenty of things people do by themselves (%d)" % Moods.acts().size())
	var said := {}
	for line: Dictionary in Moods.every_line():
		var text := str(line["text"])
		expect(str(line["who"]) in EVERYONE, "%s has moods" % str(line["who"]))
		expect(text.split(" ").size() <= 24, "short enough: %s" % text)
		expect("{" not in text, "nothing filled in: %s" % text)
		expect(directions.has(text), "directed: %s" % text)
		expect(not said.has(text), "said once: %s" % text)
		said[text] = true
	var diaries := {}
	for id: String in Moods.acts():
		var entry := Moods.card(id)
		expect(not Feelings.moments().has(id) and not Triggered.is_triggered(id) and not Firsts.is_first(id), "%s is nobody else's" % id)
		expect(Feelings.moment(id) == entry, "%s plays on the moment card" % id)
		expect((entry["choices"] as Array).size() == 2, "%s has two answers" % id)
		expect(str(entry["line"]["say"]) == str(entry["who"]), "%s speaks for themselves" % id)
		for mood: String in entry["mood"]:
			expect(mood in Moods.ALL, "%s comes from a real mood" % id)
		var diary := str(entry.get("diary", ""))
		expect(not diary.is_empty() and not diaries.has(diary), "%s has its own diary sentence" % id)
		diaries[diary] = true
		var lower := JSON.stringify(entry).to_lower()
		expect(not lower.contains("harshal") and not lower.contains("asha") and not lower.contains("bed 6"), "%s: names and bed 6 left alone" % id)
	for who: String in EVERYONE:
		expect(Moods.has(who), "%s has moods" % who)
		var theirs := Moods.acts().values().filter(func(entry: Dictionary) -> bool: return str(entry["who"]) == who)
		expect(theirs.size() >= 2, "%s acts on them" % who)
		for mood: String in Moods.ALL:
			expect(((Moods.data()["lines"] as Dictionary)[who][mood] as Array).size() == 2, "%s has two lines for %s" % [who, mood])


func test_what_puts_them_in_a_mood() -> void:
	var cold := 0
	var sure := 0
	var after := 0
	for seed_value in 60:
		var doctor := _doctor(20, 100 + seed_value)
		doctor.relationships["grace"] = 12
		cold += 1 if Moods.of(doctor, "grace") == "cross" else 0
		doctor.relationships["grace"] = 92
		sure += 1 if Moods.of(doctor, "grace") == "glad" else 0
		# Three names on the wall yesterday: nobody is glad.
		Record.note(doctor, "code", {"s": 0}, 19)
		Record.note(doctor, "code", {"s": 0}, 19)
		Record.note(doctor, "code", {"s": 0}, 19)
		after += 1 if Moods.of(doctor, "grace") == "low" else 0
	expect(cold >= 50, "somebody who doesn't trust the doctor is mostly cross (%d of 60)" % cold)
	expect(sure >= 50, "somebody who does is mostly glad (%d of 60)" % sure)
	expect(after >= 55, "after three deaths they're low (%d of 60)" % after)


func test_an_answer_stays_with_them() -> void:
	var doctor := _doctor(20)
	var before := float(Moods.pulls(doctor, "priya")["cross"])
	doctor.change_trust("priya", -5)
	var hurt := float(Moods.pulls(doctor, "priya")["cross"])
	expect(hurt - before > 25.0, "a bad answer hurts more than the points it costs")
	doctor.day = 23
	expect_equal(doctor.count("hurt_priya"), 20, "it remembers the day")
	doctor.change_trust("priya", 1)
	expect_equal(doctor.count("warm_priya"), 0, "a small kindness isn't taken home")
	doctor.change_trust("mum", -9)
	expect_equal(doctor.count("hurt_mum"), 0, "only for people on the ward")


func test_a_career_sees_all_sorts_of_days() -> void:
	var seen := {}
	var fine := 0
	var all := 0
	for day in range(5, 45):
		var doctor := _doctor(day)
		for who: String in EVERYONE:
			var mood := Moods.of(doctor, who)
			expect_equal(Moods.of(doctor, who), mood, "the same all day")
			seen[mood] = int(seen.get(mood, 0)) + 1
			all += 1
			fine += 1 if mood == "fine" else 0
			expect(not Moods.line(doctor, who).is_empty(), "something to see on the Team page")
	expect(seen.size() >= 4, "different days (%s)" % str(seen))
	expect_between(float(fine) / all, 0.2, 0.8, "and ordinary ones (%s)" % str(seen))


func test_people_act_without_being_asked() -> void:
	var came := {}
	for seed_value in 12:
		var doctor := _doctor(5, 900 + seed_value)
		for who: String in EVERYONE:
			doctor.relationships[who] = [20, 50, 85][(seed_value + EVERYONE.find(who)) % 3]
		var last := 0
		var by := {}
		for day in range(5, 41):
			doctor.day = day
			doctor.wall = [{"day": day - 1, "full": "Somebody"}] if day % 4 == 0 else []
			if day % 4 == 0:
				Record.note(doctor, "code", {"s": 0}, day - 1)
				Record.note(doctor, "code", {"s": 0}, day - 1)
			var id := Moods.due(doctor, _all_here)
			if id.is_empty():
				continue
			var who := str(Moods.card(id)["who"])
			expect(last == 0 or day - last >= 2, "not every day")
			expect(not by.has(who) or day - int(by[who]) >= 5, "not the same person again at once")
			last = day
			by[who] = day
			Moods.queued(doctor, id)
			expect_equal(Moods.due(doctor, _all_here), "", "one a day")
			expect_equal(Firsts.due(doctor, _all_here, {"place": "ward"}), "", "and it takes the day's first")
			var choice := str(Moods.card(id)["choices"][seed_value % 2]["id"])
			Feelings.choose(doctor, id, choice, null)
			Moods.chosen(doctor, id, choice)
			expect(Moods.seen(doctor, id) and not Moods.ripe(doctor, id), "once a career")
			expect(not Moods.diary_line(doctor, day).is_empty(), "it's in the diary")
			came[id] = int(came.get(id, 0)) + 1
	expect(came.size() >= 22, "nearly all of them can come (%d): missing %s" % [came.size(),
		str(Moods.acts().keys().filter(func(id: String) -> bool: return not came.has(id)))])


func test_nobody_who_isnt_there() -> void:
	var doctor := _doctor(20)
	doctor.relationships["grace"] = 5
	expect_equal(Moods.due(doctor, func(_who: String) -> bool: return false), "", "somebody has to be on the floor")


func test_it_shows_on_the_ward_and_goes_for_a_talk() -> void:
	var doctor := _doctor(12)
	for who: String in EVERYONE:
		doctor.relationships[who] = 5
	var ward := add_node(Ward.new(doctor)) as Ward
	var bodies := WardMoods.new(ward)
	var rig := ward.rig_for("grace")
	rig.visible = true
	expect_equal(Moods.of(ward.profile, "grace"), "cross", "Sister Grace isn't pleased")
	ward.mode = "walk"
	ward.place = "ward"
	ward.player.position = rig.position + Vector3(0, 0, 1.5)
	bodies.tick(0.1)
	expect_equal(rig.mood, AvatarConfig.Mood.ANGRY, "and it shows")
	var eyes: Variant = rig.look_target()
	expect(eyes is Vector3 and ((eyes as Vector3) - rig.face_point()).normalized().dot(
		(ward.player.global_position - rig.global_position).normalized()) < 0.35, "she looks past the doctor")
	var arms := false
	for step in 600:
		bodies.tick(0.1)
		arms = arms or rig.gesture == "fold_arms"
	expect(arms, "with her arms folded, now and then")
	ward.mode = "story"
	bodies.tick(0.1)
	expect_equal(rig.mood, CastLooks.mood("grace"), "in a talk she has her own face")
	expect(rig.gesture.is_empty() and rig.look_target() == null, "and her arms back")

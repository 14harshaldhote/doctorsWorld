extends TestCase
## Pick what you feel (1.47.0, Heart, MirrorMoment): the washroom mirror
## after a hard moment, the four faces, what people say about it days later,
## the grief that comes late, the diary and the feeling that leads.

const FREE := ["grace", "priya", "iyer", "khan", "tom"]


func cleanup() -> void:
	WardFeelings.hold = false
	super()


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Desai"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	return doctor


func test_the_book_hangs_together() -> void:
	var directions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_direction.json"))["lines"]
	expect_equal(Heart.order(), ["guilty", "numb", "angry", "relieved"], "four feelings")
	expect_equal(Heart.moments().size(), 16, "sixteen moments")
	var seen := {}
	for id: String in Heart.moments():
		var entry := Heart.moment(id)
		expect(not str(entry["kicker"]).is_empty() and not str(entry["title"]).is_empty(), "%s has its words" % id)
		expect_equal((entry["feel"] as Dictionary).size(), 4, "%s has all four" % id)
		for which: String in Heart.order():
			var side: Dictionary = entry["feel"][which]
			var line := str(side["notice"]["text"])
			expect(not seen.has(side["thought"]) and not seen.has(line), "%s %s is said once" % [id, which])
			seen[side["thought"]] = true
			seen[line] = true
			expect(str(side["notice"]["say"]) in FREE, "%s %s has a free voice" % [id, which])
			expect(directions.has(line), "directed: %s" % line)
			expect(line.split(" ").size() <= 28 and str(side["thought"]).split(" ").size() <= 28, "short: %s %s" % [id, which])
			var after: Array = side["notice"]["after"]
			expect(int(after[0]) >= 1 and int(after[1]) >= int(after[0]), "%s %s comes later" % [id, which])
			expect(Corridor.callbacks().has("feel_%s_%s" % [id, which]), "the corridor knows %s %s" % [id, which])
	for which: String in Heart.order():
		expect((Heart.data()["diary"][which] as Array).size() >= 4, "the diary has words for %s" % which)


func test_a_talk_leads_to_the_mirror_once_a_career_and_one_a_day() -> void:
	var doctor := _doctor(5)
	expect_equal(Heart.after_talk(doctor, "saroja_wall"), "saroja", "bed six")
	expect_equal(Heart.after_talk(doctor, "chart_talk"), "", "not after every talk")
	Heart.feel(doctor, "saroja", "angry")
	expect_equal(Heart.picked(doctor, "saroja"), "angry", "kept")
	expect_equal(Heart.after_talk(doctor, "saroja_wall"), "", "once")
	expect_equal(Heart.after_family(doctor, ""), "", "one mirror a day")
	doctor.day = 6
	expect_equal(Heart.after_family(doctor, ""), "told", "the first family")
	expect_equal(Heart.after_family(doctor, "you"), "fault", "the doctor's own call first")
	Heart.feel(doctor, "saroja", "numb")
	expect_equal(Heart.picked(doctor, "saroja"), "angry", "and never changed")
	doctor.day = 9
	expect_equal(Heart.after_code(doctor, true), "code_won", "a code won")
	expect_equal(Heart.after_code(doctor, false), "code_lost", "a code lost")
	expect_equal(Heart.after_talk(doctor, "raju_after"), "", "only if it was yours to answer for")


func test_numb_costs_nothing_until_three_days_later() -> void:
	var doctor := _doctor(5)
	var before := doctor.count(Life.GRIEF)
	Heart.feel(doctor, "saroja", "numb")
	expect_equal(doctor.count(Life.GRIEF), before, "nothing tonight")
	doctor.day = 7
	expect_equal(Heart.morning(doctor), "", "nor two days on")
	doctor.day = 8
	expect(not Heart.morning(doctor).is_empty(), "then a line in the morning")
	expect(doctor.count(Life.GRIEF) > before + 5, "and all of it at once")
	expect_equal(Heart.morning(doctor), "", "once")
	var other := _doctor(5)
	other.set_count(Life.GRIEF, 20)
	Heart.feel(other, "saroja", "relieved")
	expect(other.count(Life.GRIEF) < 20, "relief is lighter")
	var third := _doctor(5)
	third.set_count(Life.GRIEF, 20)
	Heart.feel(third, "saroja", "guilty")
	expect(third.count(Life.GRIEF) > 20, "guilt is heavier")


func test_people_mention_it_days_later() -> void:
	var doctor := _doctor(5)
	doctor.morning = {"day": 5, "flags": {}}
	Heart.feel(doctor, "saroja", "angry")
	Record.close_day(doctor, 5)
	doctor.day = 6
	var said := Corridor.callback(doctor, ["priya"])
	expect_equal(said, [Heart.moment("saroja")["feel"]["angry"]["notice"]["text"], "priya"], "Priya noticed the drawer")
	expect_equal(Corridor.callback(doctor, ["grace"]), [], "Grace didn't")


func test_the_feeling_that_leads_is_noticed_and_written_down() -> void:
	var doctor := _doctor(12)
	for id: String in ["saroja", "told"]:
		doctor.day += 1
		Heart.feel(doctor, id, "numb")
	expect_equal(Heart.leaning(doctor), "numb", "numb leads")
	expect_equal(Triggered.holds(doctor, {"t": "feel", "w": "numb", "n": 3}), false, "not three yet")
	doctor.day += 1
	Heart.feel(doctor, "code_lost", "numb")
	expect_equal(Triggered.holds(doctor, {"t": "feel", "w": "numb", "n": 3}), true, "three times: Dr. Khan's chair")
	var line := Heart.diary_line(doctor, doctor.day)
	expect(line in Heart.data()["diary"]["numb"], "the diary has it: %s" % line)
	Heart.feel(doctor, "code_won", "angry")
	expect_equal(Heart.diary_line(doctor, 2), "", "nothing on other days")


func test_the_chief_has_hard_days_too() -> void:
	var doctor := _doctor(33)
	expect_equal(Heart.late(doctor), "", "an ordinary day")
	doctor.set_count(Life.GRIEF, 60)
	var first := Heart.late(doctor)
	expect_equal(int(Heart.moment(first)["late"]), 1, "the first of the late ones")
	Heart.feel(doctor, first, "guilty")
	doctor.day = 35
	expect_equal(Heart.late(doctor), "", "not again so soon")
	doctor.day = 40
	doctor.set_count(Life.GRIEF, 60)
	expect_equal(int(Heart.moment(Heart.late(doctor))["late"]), 2, "the next in turn")


func test_the_mirror_tries_faces_on_and_keeps_one() -> void:
	var doctor := _doctor(6)
	var host := Node3D.new()
	add_node(host)
	var mirror := MirrorMoment.new("told", doctor)
	mirror.begin(host)
	for frame in 40:
		mirror.tick(1.0 / 30.0)
	expect(mirror.keep_button.disabled, "nothing to keep yet")
	mirror.keep()
	expect_equal(mirror.kept, "", "a feeling first")
	mirror.button("Feel_angry").pressed.emit()
	expect_equal(mirror.you.mood, AvatarConfig.Mood.ANGRY, "the face in the mirror")
	mirror.button("Feel_numb").pressed.emit()
	expect(mirror.you.mood != AvatarConfig.Mood.ANGRY, "and another")
	expect(not mirror.keep_button.disabled, "it can be kept")
	expect_equal(Heart.picked(doctor, "told"), "", "trying on isn't choosing")
	mirror.keep_button.pressed.emit()
	expect_equal(Heart.picked(doctor, "told"), "numb", "kept")
	mirror.try_on("angry")
	expect_equal(mirror.trying, "numb", "and that's that")
	var closed := [false]
	mirror.finished.connect(func() -> void: closed[0] = true)
	for frame in 90:
		mirror.tick(1.0 / 30.0)
	expect(closed[0], "it closes by itself")
	mirror.end()


func test_the_ward_waits_for_the_mirror() -> void:
	var doctor := _doctor(6)
	var ward := Ward.new(doctor)
	add_node(ward)
	ward.update(0.1)
	WardFeelings.hold = true
	OwnEyes.hold = false
	ward.want_mirror("told")
	expect_equal(ward.mirror_next, "", "the picture tool isn't sent to the washroom")
	WardFeelings.hold = false
	ward.want_mirror("told")
	ward.mode = "walk"
	var clock := ward.profile.minutes
	ward.update(0.1)
	expect(ward.eyes is MirrorMoment, "the mirror is open")
	for frame in 300:
		ward.update(0.1)
	expect_equal(ward.profile.minutes, clock, "and the hospital waits")
	var mirror := ward.eyes as MirrorMoment
	mirror.try_on("relieved")
	mirror.keep()
	for frame in 30:
		ward.update(0.1)
	expect(ward.eyes == null, "back on the ward")
	expect(ward.hud.is_visible_in_tree(), "with its buttons")
	expect_equal(Heart.picked(doctor, "told"), "relieved", "and the feeling kept")

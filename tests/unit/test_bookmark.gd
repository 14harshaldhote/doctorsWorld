extends TestCase
## The middle of a day (1.39.0): a game closed halfway carries on from where
## the doctor was, with casualty and everybody in their places, and nothing
## counts twice.

const STEP := 1.0 / 30.0
const CAREFUL := ["Careful", "Kind", "Honest", "Plain", "Help"]


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Desai"
	doctor.gender = "woman"
	doctor.name_checked = true
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	return doctor


## The career as the next start of the game reads it: through the text of a
## save, so nothing is shared with the one before.
func _reopened(doctor: PlayerProfile) -> PlayerProfile:
	return PlayerProfile.from_dict(JSON.parse_string(JSON.stringify(doctor.to_dict(), "", true)))


func _close(ward: Ward) -> void:
	ward.get_parent().remove_child(ward)
	ward.free()


func _plays_on(ward: Ward, done: int) -> void:
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk" and ward.done_beats.size() >= done, Autoplay.pick_tones(CAREFUL))


func test_casualty_comes_back_as_it_was_and_goes_on_the_same() -> void:
	var doctor := _doctor(16)
	var sim := ShiftDay.make(doctor, 16, 8 * 60)
	sim.advance_to(11 * 60)
	for patient in sim.patients.duplicate():
		if patient.state == "cubicle" and not patient.decided():
			sim.ask(patient, "pain")
			sim.decide(patient, 1)
			break
	sim.advance_to(12 * 60)
	expect(sim.patients.size() > 3, "a morning's patients")
	var kept := var_to_bytes(ShiftKeeper.freeze(sim))
	var again := ShiftKeeper.thaw(bytes_to_var(kept), _reopened(doctor))
	expect(again != null, "it comes back")
	expect(var_to_bytes(ShiftKeeper.freeze(again)) == kept, "the same in every number")
	var first := sim.advance_to(18 * 60).map(func(event: Dictionary) -> String: return "%s|%s" % [event.get("kind", ""), event.get("at", "")])
	var second := again.advance_to(18 * 60).map(func(event: Dictionary) -> String: return "%s|%s" % [event.get("kind", ""), event.get("at", "")])
	expect_equal(second, first, "and the afternoon is the one it would have been")
	expect(var_to_bytes(ShiftKeeper.freeze(again)) == var_to_bytes(ShiftKeeper.freeze(sim)), "to the last patient")
	expect(ShiftKeeper.thaw({"things": [["Node", {}]]}, doctor) == null, "nothing but casualty is ever made")
	expect(ShiftKeeper.thaw({"things": [["ShiftSim", {"minute": "noon"}]]}, doctor) == null, "and it has to fit")


func test_a_day_closed_halfway_carries_on_from_there() -> void:
	var doctor := _doctor(12)
	var ward := add_node(Ward.new(doctor)) as Ward
	_plays_on(ward, 2)
	expect(WardPlace.quiet(ward), "free, on the way to the next part")
	ward.enter_casualty()
	for frame in 30:
		ward.update(STEP)
	ward._spend(40)
	var seen := ward.shift.patients.filter(func(p: ShiftPatient) -> bool: return p.state == "cubicle" and not p.decided())
	if not seen.is_empty():
		var result := ward.shift.decide(seen[0], 0)
		ShiftDay.record(doctor, result, seen[0])
	ward.keep_place()
	var text := JSON.stringify(doctor.to_dict(), "", true)
	expect(text.length() < 400000, "the save stays small (%d)" % text.length())
	# What happens after the mark isn't there next time.
	doctor.total_xp += 500
	doctor.set_flag("half_a_talk")

	var back := _reopened(doctor)
	var again := add_node(Ward.new(back)) as Ward
	expect_equal(again.done_beats, ward.done_beats, "the same parts are done")
	expect_equal(back.total_xp, doctor.total_xp - 500, "nothing counts twice")
	expect(not back.has_flag("half_a_talk"), "and nothing is half remembered")
	expect_equal(back.minutes, doctor.minutes, "the clock stands where it stood")
	expect_equal(again.shift.patients.size(), ward.shift.patients.size(), "the same people in casualty")
	expect_equal(again.shift.patients.map(func(p: ShiftPatient) -> String: return p.full_name() + p.state + p.outcome),
		ward.shift.patients.map(func(p: ShiftPatient) -> String: return p.full_name() + p.state + p.outcome), "as they were")
	for id: String in ward.people:
		expect_equal(again.present(id), ward.present(id), "%s is where they were" % id)
	expect(Autoplay.until(again, func() -> bool: return again.mode == "walk", Autoplay.pick_tones(CAREFUL)), "and the doctor can walk")
	expect_equal(again.place, "casualty", "still in casualty")
	expect_equal(str(again.beat().get("id", "")), str(ward.beat().get("id", "")), "on the way to the same bed")
	expect(back.minutes - doctor.minutes < 5, "no time was lost")
	again.leave_casualty()
	expect(Autoplay.until(again, func() -> bool: return again.mode == "end", Autoplay.pick_tones(CAREFUL), AutoPlayer.new(), 1200.0),
		"the day plays to its end")
	expect_equal(again.done_beats.size(), _unique(again.done_beats).size(), "no part of it twice")


func _unique(list: Array) -> Array:
	var found := []
	for item: Variant in list:
		if item not in found:
			found.append(item)
	return found


func test_the_middle_of_a_talk_goes_back_to_before_it() -> void:
	var doctor := _doctor(9)
	var ward := add_node(Ward.new(doctor)) as Ward
	_plays_on(ward, 1)
	ward.keep_place()
	var mark := doctor.here.duplicate(true)
	Autoplay.until(ward, func() -> bool: return ward.story.is_playing(), Autoplay.pick_tones(CAREFUL))
	expect(not WardPlace.quiet(ward), "nobody's place is kept in the middle of a talk")
	ward.keep_place()
	expect_equal(doctor.here, mark, "the last mark stays")


func test_a_mark_that_cannot_be_read_is_a_morning() -> void:
	var doctor := _doctor(9)
	var ward := add_node(Ward.new(doctor)) as Ward
	_plays_on(ward, 2)
	ward.keep_place()
	var data := doctor.to_dict()
	for broken: Variant in ["", "nonsense", "12|x|AAAA", "99999999999|x|AAAA", 7, null, str(data["here"]).left(400)]:
		data["here"] = broken
		var back := PlayerProfile.from_dict(JSON.parse_string(JSON.stringify(data)))
		expect(Bookmark.today(back).is_empty(), "no mark: %s" % str(broken).left(12))
	var again := add_node(Ward.new(PlayerProfile.from_dict(JSON.parse_string(JSON.stringify(data))))) as Ward
	expect_equal(again.done_beats.size(), 0, "the day starts from the morning")
	# A mark that reads well and doesn't fit the day: the morning too, whole.
	var odd := _reopened(doctor)
	odd.here["ward"]["plan"] = ["another day"]
	var morning := add_node(Ward.new(odd)) as Ward
	expect_equal(morning.done_beats.size(), 0, "another version's day starts from the morning")
	expect_equal(odd.minutes, int(odd.morning["minutes"]), "at the morning's hour")
	expect(odd.here.is_empty(), "and the mark is gone")
	expect(morning.shift.director.flags == odd.flags, "with a casualty that knows this career")


func test_what_is_earned_outside_the_day_stays() -> void:
	var doctor := _doctor(9)
	doctor.last_played = "2026-12-20"
	doctor.set_count(DailyReward.COUNTER, 3)
	var ward := add_node(Ward.new(doctor)) as Ward
	_plays_on(ward, 2)
	ward.keep_place()
	var before := doctor.total_xp
	var back := _reopened(doctor)
	var reward := DailyReward.claim(back, "2026-12-21")
	expect_equal(int(reward["streak"]), 4, "a day in a row")
	Badges.keep_flag(back, "badge_test")
	back = _reopened(back)
	add_node(Ward.new(back))
	expect_equal(back.total_xp, before + int(reward["xp"]), "the new day's XP is still there")
	expect_equal(back.count(DailyReward.COUNTER), 4, "and the row of days")
	expect(back.has_flag("badge_test"), "and the badge")


func test_the_next_morning_forgets_the_mark() -> void:
	var doctor := _doctor(9)
	var ward := add_node(Ward.new(doctor)) as Ward
	_plays_on(ward, 1)
	ward.keep_place()
	expect(not Bookmark.pack(doctor).is_empty(), "today it is there")
	doctor.day += 1
	expect_equal(Bookmark.pack(doctor), "", "tomorrow it isn't")
	expect(_reopened(doctor).here.is_empty(), "nor in the save")


func test_the_lines_for_coming_back() -> void:
	var doctor := _doctor(9)
	var lines: Array = StoryBook.chapter(WardPlace.BOOK)["carry"]
	var said := {}
	for time in lines.size():
		doctor.minutes += 1
		var line := WardPlace.line(doctor)
		expect(line in lines and not said.has(line), "each once before any again: %s" % line)
		said[line] = true
	expect(not WardPlace.line(doctor).is_empty(), "and then the oldest comes round")


func test_the_theatre_day_carries_on_from_its_last_part() -> void:
	var doctor := _doctor(3)
	doctor.flags.erase("op_rohit_done")
	doctor.flags.erase("op_rohit_won")
	var theatre := add_node(Theatre.new(doctor)) as Theatre
	Autoplay.until(theatre, func() -> bool: return theatre.stage == "scrub" and theatre.mode == "walk", Autoplay.pick_tones(CAREFUL))
	expect_equal(theatre.stage, "scrub", "he said yes")
	var trust := doctor.trust("iyer")
	doctor = _reopened(doctor)
	theatre.get_parent().remove_child(theatre)
	theatre.free()
	theatre = add_node(Theatre.new(doctor)) as Theatre
	expect_equal(theatre.stage, "scrub", "nobody asks him twice")
	Autoplay.until(theatre, func() -> bool: return theatre.mode == "walk", null)
	expect(doctor.has_flag("rohit_consent") and theatre.rig_for("tom").visible, "Tom is at the sink")
	expect_equal(doctor.trust("iyer"), trust, "and nothing counts twice")
	Autoplay.skip_to(theatre, "scrub")
	Autoplay.skip_to(theatre, "operation", [], 88)
	theatre._keep_place("theatre")
	Autoplay.until(theatre, func() -> bool: return theatre.mode == "end", null, AutoPlayer.new(), 900.0)
	var earned := doctor.total_xp
	var how := theatre.outcome
	expect(not how.is_empty(), "the operation is over")
	doctor = _reopened(doctor)
	theatre.get_parent().remove_child(theatre)
	theatre.free()
	theatre = add_node(Theatre.new(doctor)) as Theatre
	expect_equal(theatre.stage, "after", "nobody operates twice")
	expect_equal(theatre.outcome, how, "and it went the way it went")
	Autoplay.until(theatre, func() -> bool: return theatre.mode == "end", null)
	expect_equal(theatre.mode, "end", "his mother hears it")
	expect_equal(doctor.total_xp, earned, "and it counts once")


func test_an_evening_carries_on_at_the_same_hour() -> void:
	var doctor := _doctor(6)
	doctor.set_count(Life.DUE, 5)
	var evening := add_node(Evening.new(doctor, 5, 18 * 60 + 40)) as Evening
	evening.choose("radio")
	Autoplay.until(evening, func() -> bool: return evening.phase == "menu")
	evening.choose("hostel")
	Autoplay.until(evening, func() -> bool: return evening.phase == "menu")
	evening.choose("eat")
	Autoplay.until(evening, func() -> bool: return evening.phase == "menu")
	expect(evening.ate and evening.where == "hostel_room", "home, and fed")
	var hour := evening.minutes
	var things := evening.rows().map(func(row: Dictionary) -> String: return str(row["id"]))
	evening.choose("call")
	evening.update(STEP)
	doctor = _reopened(doctor)
	evening.get_parent().remove_child(evening)
	evening.free()
	evening = add_node(Evening.new(doctor, 5, 18 * 60 + 40)) as Evening
	expect_equal(evening.phase, "menu")
	expect_equal([evening.where, evening.minutes, evening.ate], ["hostel_room", hour, true], "the same room and the same hour")
	expect_equal(evening.rows().map(func(row: Dictionary) -> String: return str(row["id"])), things, "and the call home is still to make")
	evening.choose("bed")
	Autoplay.until(evening, func() -> bool: return evening.is_done())
	expect(evening.is_done(), "and so to bed")
	expect(Bookmark.today(doctor).is_empty(), "the morning starts clean")

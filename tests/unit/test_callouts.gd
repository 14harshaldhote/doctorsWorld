extends TestCase
## Casualty shows rather than tells (1.32): someone looking worse slumps,
## the monitor complains, the triage nurse waves and Priya calls the
## cubicle; and a run of right calls in a row gets noticed.

const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]


func _ward(day: int = 12) -> Ward:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	var ward := add_node(Ward.new(doctor)) as Ward
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
	return ward


func test_every_cubicle_has_a_call_for_him_and_for_her() -> void:
	var seen := {}
	for cubicle in range(-1, ShiftSim.CUBICLES):
		for sex: String in ["m", "f"]:
			var patient := ShiftPatient.new()
			patient.person = {"sex": sex, "first": "Ravi", "last": "Shah"}
			patient.cubicle = cubicle
			var line := Ward.worse_callout(patient)
			expect(not line.is_empty(), "cubicle %d, %s" % [cubicle, sex])
			expect(not seen.has(line), "each call its own: %s" % line)
			seen[line] = true
			if cubicle >= 0:
				expect(line.to_lower().contains(["one", "two", "three", "four"][cubicle]), "says which cubicle: %s" % line)


func test_someone_looking_worse_is_shown_not_told() -> void:
	var ward := _ward()
	ward.enter_casualty()
	var patient := ward.shift.make_patient("gastro")
	patient.state = "seeing"
	patient.cubicle = 1
	ward.shift.patients.append(patient)
	for attempt in 12:
		ward.casualty.sync(ward.shift, 0.0)
	expect(ward.casualty.rig_of(patient) != null, "they're in casualty")
	ward._toasts.clear()
	patient.paged["worse"] = true
	ward._on_shift_event({"kind": "worse", "patient": patient, "text": "%s in cubicle 2 looks worse." % patient.called()})
	var waiting := ward.toasts_waiting()
	expect_equal(waiting.size(), 1, "one thing to hear")
	expect(not waiting.is_empty() and waiting[0] == "Priya: \"%s\"" % Ward.worse_callout(patient),
		"Priya calls the cubicle, not a notice: %s" % str(waiting))
	expect_equal(ward.casualty.rig_of(patient).mood, AvatarConfig.Mood.TIRED, "they look it")
	expect_equal(ward.casualty.rig_of(patient).head_gesture, "down", "slumped")
	expect_equal(ward.casualty.nurse.gesture, "wave", "the triage nurse waves the doctor over")
	expect(Ward.cubicle_tag(1, patient).ends_with("· looks worse"), "and the tag says so")
	ward.casualty.sync(ward.shift, 3.0)
	expect_equal(ward.casualty.nurse.gesture, "", "then the wave stops")
	patient.plan = 0
	expect(not Ward.cubicle_tag(1, patient).contains("worse"), "decided, the tag is plain again")
	ward.leave_casualty()
	ward._toasts.clear()
	var other := ward.shift.make_patient("asthma")
	other.state = "waiting"
	ward._on_shift_event({"kind": "worse", "patient": other, "text": "%s looks worse." % other.called()})
	expect_equal(ward.toasts_waiting(), ["%s looks worse." % other.called()], "away from casualty, still told")


func test_right_calls_in_a_row_get_noticed() -> void:
	var ward := _ward()
	ward._toasts.clear()
	ward._note_call(true)
	ward._note_call(true)
	expect(ward.toasts_waiting().is_empty(), "two is just a good start")
	ward._note_call(true)
	var first := ward.toasts_waiting()
	expect(first.size() == 1 and str(first[0]).begins_with("Priya:"), "three in a row: Priya notices")
	expect_equal(ward.profile.count("best_streak"), 3, "and the best streak is kept")
	ward._note_call(false)
	ward._toasts.clear()
	for call in 3:
		ward._note_call(true)
	var second := ward.toasts_waiting()
	expect(second.size() == 1 and second[0] != first[0], "a new line the next time")
	ward._toasts.clear()
	ward.profile.minutes += Ward.STREAK_GAP + 1
	ward._note_call(true)
	ward._note_call(true)
	expect(ward.toasts_waiting().is_empty(), "too long between calls starts again")
	var doctor := PlayerProfile.new()
	var lines := {}
	for turn in 7:
		lines[Ward.streak_line(doctor, 5)] = true
	expect_equal(lines.size(), 7, "six tellings, then the short call-out")
	expect(lines.has(str(StoryBook.chapter("callouts")["streak_short"]["5"]["text"])), "the short one last")

extends TestCase
## A faint that feels like one (1.27.0): the warning, going out, coming
## round on the floor with a nurse kneeling beside, getting up slowly and
## the haze lifting; a tap in time to sit down instead; never with anything
## on screen that needs the doctor; the story waiting; and everyone handed
## back as they were, whenever it ends.

const STEP := 1.0 / 30.0
const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 900
	doctor.set_count("hospital_seed", 4242)
	doctor.set_count(Life.BED_DAY, day)
	doctor.set_count(Life.BED, 24 * 60 + int(Life.rule("wake", 390)) - 120)
	doctor.set_count(Life.ATE, 0)
	return doctor


## Day 12 on the ward, two hours' sleep and no dinner, walking.
func _ward() -> Ward:
	WardFeelings.hold = true
	var ward := add_node(Ward.new(_doctor(12))) as Ward
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
	ward._toasts.clear()
	ward.player.global_position = Vector3(-6.4, 0, 0.3)
	ward.settle_camera()
	ward._send("you", Vector3(-0.8, 0, 0.3), Ward.WALK_SPEED)
	ward.update(STEP)
	return ward


func _play(ward: Ward, seconds: float) -> void:
	var clock := 0.0
	while clock < seconds:
		ward.update(STEP)
		clock += STEP


func _until(ward: Ward, done: Callable, most: float = 60.0) -> float:
	var clock := 0.0
	while not done.call() and clock < most:
		ward.update(STEP)
		clock += STEP
	return clock


# --- The faint's own clock ----------------------------------------------------------

func test_the_faint_runs_its_course_in_order() -> void:
	var faint := Faint.new()
	var events: Array[String] = []
	var clock := 0.0
	var seen := {}
	while not faint.done() and clock < 120.0:
		if faint.stage == "rising" and clock > Faint.WARN + Faint.BLACK + Faint.EYES + Faint.LYING + 2.0:
			faint.stood()
		events.append_array(faint.tick(STEP))
		seen[faint.stage] = true
		clock += STEP
	expect_equal(events, ["hint", "black", "down", "lay", "helper", "eyes", "line", "lying", "rise", "done"] as Array[String],
		"warning, out, laid on the back, someone there, eyes open, a word, back in the room, up, clear")
	for stage: String in ["warn", "out", "eyes", "lying", "rising", "after"]:
		expect(seen.has(stage), "went through %s" % stage)
	expect(not faint.saved, "nobody sat down")


func test_the_warning_greys_closes_in_and_slows() -> void:
	var faint := Faint.new()
	var before := faint.levels()
	faint.tick(Faint.WARN * 0.5)
	var middle := faint.levels()
	faint.tick(Faint.WARN * 0.45)
	var late := faint.levels()
	for key: String in ["grey", "edge_blur", "tunnel", "muffle", "ringing"]:
		expect(float(middle[key]) >= float(before[key]) and float(late[key]) > float(middle[key]), "%s grows" % key)
	expect(float(late["sparkle"]) > 0.5, "stars at the rim at the end")
	expect(float(late["tunnel"]) < 1.0 and float(late.get("black", 0.0)) == 0.0, "not out yet")
	expect(float(late["heart_rate"]) < float(middle["heart_rate"]), "the heart slows as the faint comes")
	expect(faint.walk_share() < 0.6, "the walk slows right down (%.2f)" % faint.walk_share())
	expect(faint.woozy() > 0.8, "the floor goes soft")


func test_out_cold_is_black_and_silent() -> void:
	var faint := Faint.new()
	faint.tick(Faint.WARN + 0.01)
	expect_equal(faint.stage, "out")
	faint.tick(0.8)
	var levels := faint.levels()
	expect_near(float(levels["black"]), 1.0, 0.001, "black")
	expect_near(float(levels["deaf"]), 1.0, 0.001, "nothing heard")
	faint.tick(0.8)
	expect_near(float(faint.levels()["ringing"]), 0.0, 0.01, "even the ringing goes")


func test_coming_round_the_eyes_open_blink_and_clear() -> void:
	expect_near(Faint.eyelids(0.5), 1.0, 0.001, "shut at first")
	expect(Faint.eyelids(1.9) < 0.8, "a slit of light")
	expect_near(Faint.eyelids(2.4), 1.0, 0.001, "a heavy blink")
	expect(Faint.eyelids(3.55) < 0.4, "open a bit more")
	expect(Faint.eyelids(3.675) > 0.95, "a quick blink")
	expect(Faint.eyelids(Faint.EYES) < 0.001, "open")
	var faint := Faint.new()
	faint.tick(Faint.WARN + 0.01)
	faint.tick(Faint.BLACK + 0.01)
	expect(faint.eyes(), "through the doctor's eyes")
	var early := faint.levels()
	faint.tick(Faint.EYES * 0.9)
	var late := faint.levels()
	for key: String in ["blur", "grey", "muffle", "deaf"]:
		expect(float(late[key]) < float(early[key]), "%s clears" % key)
	expect(float(late["blur"]) > 0.1, "but not all at once")


func test_a_tap_in_time_sits_down_and_it_passes() -> void:
	var faint := Faint.new()
	faint.tick(Faint.SIT_FROM * 0.5)
	expect(not faint.tap(), "too soon: that tap was meant for walking")
	expect_equal(faint.stage, "warn")
	faint.tick(1.5)
	expect(faint.tap(), "in time")
	expect(faint.saved and faint.stage == "sit", "sitting down")
	var events: Array[String] = []
	var clock := 0.0
	while not faint.done() and clock < 60.0:
		if faint.stage == "sit_rising" and clock > Faint.SIT_STAY + 2.0:
			faint.stood()
		events.append_array(faint.tick(STEP))
		clock += STEP
	expect(not events.has("black") and not events.has("down"), "never went out")
	expect(events.has("get_up") and events.has("done"), "up again and clear")
	var late := Faint.new()
	late.tick(Faint.SIT_UNTIL + 0.1)
	expect(late.tap(), "too late, the tap does nothing else")
	expect_equal(late.stage, "warn", "too late to sit")


func test_a_tap_skips_the_waking() -> void:
	var faint := Faint.new()
	faint.tick(Faint.WARN + 0.01)
	faint.tick(Faint.BLACK + 0.01)
	expect(faint.tap(), "taken")
	expect_near(faint.clock, Faint.EYES_SKIP, 0.001, "on to the eyes open")
	expect(faint.tick(STEP).has("line"), "the nurse's word isn't skipped")


func test_a_cancelled_warning_fades() -> void:
	var faint := Faint.new()
	faint.tick(3.0)
	var was := float(faint.levels()["grey"])
	faint.cancel()
	faint.tick(Faint.CANCEL_FADE * 0.5)
	expect(float(faint.levels()["grey"]) < was, "fading")
	var events := faint.tick(Faint.CANCEL_FADE)
	expect(faint.done() and events.has("done"), "gone")
	expect(not events.has("black"), "and never out")


# --- On the ward --------------------------------------------------------------------

func test_on_the_ward_the_whole_faint() -> void:
	var ward := _ward()
	expect(ward.present("grace"), "Grace is on the ward")
	var grace := ward.rig_for("grace")
	var grace_mood := grace.mood
	var home := grace.global_position
	var falls := ward.profile.count("falls", 0)
	ward._beat_in = 0.5
	expect(ward.start_faint(), "it starts")
	expect(not ward.start_faint(), "one at a time")
	var start := ward.player.global_position
	_play(ward, 2.0)
	var walked := ward.player.global_position.distance_to(start)
	expect(walked < Ward.WALK_SPEED * 2.0 * 0.95, "walking slower (%.2f m in 2 s)" % walked)
	expect(ward.body.weight.balance.woozy > 0.1, "swaying")
	expect(ward.senses_view.showing(), "the eyes going")
	expect_near(ward._beat_in, 0.5, 0.0001, "the story waits")
	_until(ward, func() -> bool: return ward.faint.stage == "out")
	expect_equal(ward.mode, "fall", "out")
	expect(not ward.is_walking("you"), "the walk is over")
	expect(ward.hud.is_talking(), "the walking buttons step aside")
	_until(ward, func() -> bool: return ward.faint.eyes())
	expect(ward.fall != null and ward.fall.hold, "down, and staying down")
	expect_equal(ward.profile.count("falls", 0), falls + 1, "counted")
	expect_equal(str(ward._helper.get("id", "")), "grace", "Grace kneels beside")
	var head := ward.fall.doll.head_point()
	expect(Vector2(grace.global_position.x - head.x, grace.global_position.z - head.z).length() < 1.0, "right beside the doctor")
	expect(ward.walk_area.is_walkable(Vector2(grace.global_position.x, grace.global_position.z)), "on open floor")
	expect(grace.poser is KneelBeside, "on her knees")
	expect_equal(grace.mood, AvatarConfig.Mood.WORRIED, "worried, not smiling")
	ward.update(STEP)
	expect(ward.camera.global_position.y < 0.6, "the view from the floor (%.2f m)" % ward.camera.global_position.y)
	expect(-ward.camera.global_basis.z.y > 0.5, "looking up")
	expect(not ward.player.visible, "through the doctor's own eyes")
	# Her pose only moves when the rig is drawn, so pose it by hand.
	for i in 90:
		ward.update(STEP)
		grace._frustum_frame = -1
		grace._process(STEP)
	var crown := grace.joint("Head").global_basis.y.normalized()
	expect(crown.dot(ward.camera.global_basis.y) > 0.5,
		"her face the right way up (%.2f)" % crown.dot(ward.camera.global_basis.y))
	var ceiling := ward._ceilings.get("ward") as Ceiling
	expect(ceiling != null and ceiling.visible, "a ceiling to look up at")
	expect(SensesView.cutoff(&"Voices") < 3000.0, "everything dull and far away")
	_until(ward, func() -> bool: return ward.faint.stage == "lying")
	expect(not ceiling.visible and ward.player.visible, "back in the room")
	_until(ward, func() -> bool: return ward.faint.stage == "after")
	expect_equal(ward.mode, "walk", "up and walking")
	expect(not ward.hud.is_talking(), "the buttons are back")
	expect_near(ward._beat_in, 0.5, 0.0001, "the story waited the whole time")
	_until(ward, func() -> bool: return ward._helper.is_empty(), 30.0)
	expect(grace.poser == null, "Grace is up")
	expect_equal(grace.mood, grace_mood, "and her own face again")
	expect(grace.global_position.distance_to(home) < 0.6, "and back where she was (%.2f m)" % grace.global_position.distance_to(home))
	_until(ward, func() -> bool: return ward.faint == null, 40.0)
	expect(ward.faint == null, "the haze lifts")
	ward.update(STEP)
	expect(SensesView.cutoff(&"Voices") > 19000.0, "hearing back")
	expect(not ward.senses_view.showing(), "eyes clear")
	expect(ward._beat_in < 0.5, "and the story carries on")


func test_sitting_down_in_time_on_the_ward() -> void:
	var ward := _ward()
	expect(ward.start_faint(), "it starts")
	_play(ward, 2.0)
	ward.tap(ward.get_viewport().get_visible_rect().size * 0.5)
	expect(ward.faint.saved, "sat down in time")
	expect(ward.fall != null and ward.fall.kind == "sit", "down to the floor on purpose")
	expect(not ward.is_walking("you"), "not walking on")
	_play(ward, DoctorFall.SIT_TIME + 0.2)
	expect_equal(ward.fall.stage, "sat", "sitting")
	var hips := ward.player.joint("Hips").global_position.y - ward.player.global_position.y
	expect(hips < 0.3, "on the floor (%.2f m)" % hips)
	var head := ward.player.joint("Head").global_position.y - ward.player.global_position.y
	expect(head < 1.0, "head down (%.2f m)" % head)
	_until(ward, func() -> bool: return ward.fall == null, 30.0)
	expect_equal(ward.mode, "walk", "up and walking")
	expect_near(ward.player.joint("Hips").position.y, AvatarRig.HIP_HEIGHT, 0.01, "standing")
	expect(ward.player.ragdoll == null, "posing itself")
	expect_equal(ward.profile.count("falls", 0), 0, "never fell")
	expect_equal(ward.profile.count("faints_sat", 0), 1, "sat it out")
	_until(ward, func() -> bool: return ward.faint == null, 30.0)
	expect(ward.faint == null, "clear again")


func test_never_with_anything_on_screen() -> void:
	var ward := _ward()
	for busy: String in ["story", "talk", "task", "code", "fall"]:
		ward.mode = busy
		expect(not ward.start_faint(), "never in the middle of %s" % busy)
	ward.mode = "walk"
	ward.hud.open_phone()
	expect(not ward.start_faint(), "not with the phone up")
	ward.hud.close_phone()
	expect(ward.start_faint(), "with nothing on screen, it can")
	_play(ward, 1.0)
	ward.hud.open_phone()
	_play(ward, Faint.CANCEL_FADE + 0.2)
	expect(ward.faint == null and ward.fall == null, "the phone came up: the moment passed")
	ward.hud.close_phone()
	expect(not ward.start_faint(), "and that was today's")


func test_a_new_day_hands_everyone_back() -> void:
	for stage: String in ["warn", "out", "eyes", "lying", "rising"]:
		var ward := _ward()
		var grace := ward.rig_for("grace")
		var home := grace.global_position
		ward.start_faint()
		_until(ward, func() -> bool: return ward.faint != null and ward.faint.stage == stage)
		_play(ward, 0.4)
		ward.profile.day += 1
		ward._plan_falls()
		ward.update(STEP)
		expect(ward.faint == null and ward.fall == null, "%s: over" % stage)
		expect(ward.player.visible and ward.player.ragdoll == null, "%s: the doctor on their feet" % stage)
		expect(grace.poser == null and grace.global_position.distance_to(home) < 0.05, "%s: Grace back where she was" % stage)
		expect(not ward.hud.is_talking(), "%s: buttons back" % stage)
		ward.update(STEP)
		expect(SensesView.cutoff(&"Voices") > 19000.0, "%s: hearing back" % stage)
		var ceiling := ward._ceilings.get("ward") as Ceiling
		expect(ceiling == null or not ceiling.visible, "%s: no ceiling" % stage)
		ward.queue_free()


func test_in_casualty_the_triage_nurse() -> void:
	var ward := _ward()
	ward.enter_casualty()
	ward.player.global_position = Vector3(-2.0, Ward.CASUALTY_AT.y, 1.0)
	ward.settle_camera()
	ward._send("you", Vector3(2.0, Ward.CASUALTY_AT.y, 1.0), Ward.WALK_SPEED)
	var nurse := ward.casualty.nurse
	var home := nurse.global_position
	expect(ward.start_faint(), "it starts in casualty")
	_until(ward, func() -> bool: return ward.faint.eyes())
	expect_equal(str(ward._helper.get("id", "")), "triage", "the triage nurse comes")
	expect(nurse.global_position.y < Ward.CASUALTY_AT.y + 0.1, "on casualty's floor")
	var ceiling := ward._ceilings.get("casualty") as Ceiling
	expect(ceiling != null and ceiling.visible, "casualty's own ceiling")
	expect(ward.camera.global_position.y < Ward.CASUALTY_AT.y + 0.6, "the view from casualty's floor")
	_until(ward, func() -> bool: return ward._helper.is_empty(), 60.0)
	expect(nurse.global_position.distance_to(home) < 0.6, "back at her desk (%.2f m)" % nurse.global_position.distance_to(home))


func test_from_the_next_ward_when_nobody_is_about() -> void:
	var ward := _ward()
	for id: String in ["grace", "priya"]:
		ward._hide(id)
	ward.start_faint()
	_until(ward, func() -> bool: return ward.faint.eyes())
	expect_equal(str(ward._helper.get("id", "")), "", "a nurse from the next ward")
	var rig := ward._helper.get("rig") as AvatarRig
	expect(rig != null and rig.poser is KneelBeside, "kneeling beside the doctor")
	_until(ward, func() -> bool: return ward._helper.is_empty(), 60.0)
	ward.update(STEP)
	expect(not is_instance_valid(rig) or rig.is_queued_for_deletion(), "and gone again")
	var left := 0
	for child: Node in ward.get_children():
		if str(child.name).begins_with("StaffNurse") and not child.is_queued_for_deletion():
			left += 1
	expect_equal(left, 0, "nobody left behind")


func test_lying_way_leaves_room() -> void:
	var area := WalkArea.new(Rect2(-3, -2, 6, 4), 0.28)
	area.add_blocker(Rect2(-3, -2, 6, 1.0))
	var spot := Vector2(0, -0.4)
	var way := Ward.lying_way(area, spot, Vector2(0, -1))
	expect(area.is_walkable(spot + way * 0.5) and area.is_walkable(spot - way * 0.9), "head and feet on open floor (%s)" % way)

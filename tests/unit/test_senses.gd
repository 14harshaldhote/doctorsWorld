extends TestCase
## What the doctor's own body does to what they see and hear (1.27.0): a
## tired moment now and then after a short night, a tough moment that
## blurs, throbs and dulls and then eases off, a racing heart running to a
## crash, stars after a knock on the head, and the hands shaking in theatre.
## Whatever the eyes are doing, every panel, button and line of text stays
## sharp, and nothing hides what has to be tapped.

const STEP := 1.0 / 30.0
const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]


func _ward(day: int = 12) -> Ward:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 900
	doctor.set_count("hospital_seed", 4242)
	var ward := add_node(Ward.new(doctor)) as Ward
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
	ward._toasts.clear()
	return ward


func test_a_tough_moment_eases_off() -> void:
	var senses := Senses.new()
	senses.new_day(7, 0.0)
	expect(senses.levels().is_empty(), "a calm doctor sees and hears it all")
	senses.shock(0.8)
	var levels := senses.levels()
	for key: String in ["edge_blur", "grey", "tunnel", "pulse", "muffle", "heart"]:
		expect(float(levels.get(key, 0.0)) > 0.0, "shaken: %s" % key)
	var clock := 0.0
	while clock < Senses.STRESS_HALF:
		senses.tick(STEP, false)
		clock += STEP
	expect_near(senses.stress, 0.4, 0.02, "half as bad after %.0f s" % Senses.STRESS_HALF)
	expect(senses.heart_rate > 80.0, "the heart still up")
	while clock < Senses.STRESS_HALF * 8.0:
		senses.tick(STEP, false)
		clock += STEP
	expect_equal(senses.stress, 0.0, "and then calm")
	expect(senses.levels().is_empty(), "nothing left")
	senses.shock(0.3)
	senses.shock(0.2)
	expect_near(senses.stress, 0.3, 0.0001, "a smaller blow doesn't undo a bigger one")


func test_the_headache_throbs_with_the_heart() -> void:
	var senses := Senses.new()
	senses.new_day(7, 0.0)
	senses.shock(0.9)
	var least := 9.0
	var most := 0.0
	for frame in 60:
		senses.tick(STEP, false)
		var pulse := float(senses.levels()["pulse"])
		least = minf(least, pulse)
		most = maxf(most, pulse)
	expect(most > least * 1.8, "throbbing (%.2f to %.2f)" % [least, most])


func test_tired_moments_come_now_and_then_after_a_short_night() -> void:
	var senses := Senses.new()
	senses.new_day(11, 0.9)
	var lapses := 0
	var was := false
	var clock := 0.0
	while clock < 300.0:
		senses.tick(STEP, true)
		var now := senses.lapse() > 0.0
		if now and not was:
			lapses += 1
		was = now
		clock += STEP
	expect(lapses >= int(300.0 / Senses.LAPSE_EVERY.y) and lapses <= int(300.0 / Senses.LAPSE_EVERY.x) + 1,
		"every so often (%d in five minutes)" % lapses)
	senses.new_day(11, 0.9)
	clock = 0.0
	var busy_lapse := false
	while clock < 120.0:
		senses.tick(STEP, false)
		busy_lapse = busy_lapse or senses.lapse() > 0.0
		clock += STEP
	expect(not busy_lapse, "never with something on screen")
	senses.new_day(11, Senses.LAPSE_FROM - 0.1)
	clock = 0.0
	var any := false
	while clock < 300.0:
		senses.tick(STEP, true)
		any = any or senses.lapse() > 0.0
		clock += STEP
	expect(not any, "never after a fair night")
	senses.new_day(11, 0.9)
	senses.start_lapse()
	for frame in int((Senses.LAPSE_IN + 0.5) / STEP):
		senses.tick(STEP, false)
	var levels := senses.levels()
	expect(float(levels["edge_blur"]) > float(levels["blur"]), "the edges go first")
	expect(float(levels["ghost"]) > 0.0, "doubled, a little")


func test_racing_heart_and_extra_levels() -> void:
	var senses := Senses.new()
	senses.new_day(3, 0.0)
	senses.racing = 1.0
	senses.tick(STEP, false)
	expect(senses.heart_rate > 130.0, "pounding (%.0f)" % senses.heart_rate)
	expect(float(senses.levels()["heart"]) > 0.5, "and heard")
	senses.extra = {"blur": 0.7, "heart": 0.1, "heart_rate": 50.0}
	senses.tick(STEP, false)
	var levels := senses.levels()
	expect_near(float(levels["blur"]), 0.7, 0.0001, "the stronger of each shows")
	expect(float(levels["heart"]) > 0.5, "whichever is stronger")
	expect_near(senses.heart_rate, 50.0, 0.0001, "a faint sets the heart's own rate")
	expect(not levels.has("heart_rate"), "a rate isn't a level")


func test_the_view_shows_levels_and_dulls_the_world() -> void:
	GameSettings.ensure_buses()
	var view := add_node(SensesView.new()) as SensesView
	view.apply({}, STEP)
	expect(not view.showing(), "nothing to show: the picture isn't touched")
	expect(SensesView.cutoff(&"Effects") > 19000.0, "and the sound isn't either")
	view.apply({"blur": 0.5, "muffle": 1.0}, STEP)
	expect(view.showing(), "showing")
	for bus: StringName in [&"Music", &"Effects", &"Voices"]:
		expect(SensesView.cutoff(bus) < 500.0, "%s dull and far away" % bus)
	view.apply({"deaf": 1.0}, STEP)
	var index := AudioServer.get_bus_index(&"Voices")
	var quiet: AudioEffectAmplify = null
	for at in AudioServer.get_bus_effect_count(index):
		var effect := AudioServer.get_bus_effect(index, at)
		if effect is AudioEffectAmplify and effect.resource_name == SensesView.MARK:
			quiet = effect
	expect(quiet != null and quiet.volume_db < -25.0, "out cold: the world goes quiet")
	expect(SensesView.cutoff(&"Master") > 19000.0, "the body's own sounds stay clear")
	view.apply({}, STEP)
	expect(SensesView.cutoff(&"Voices") > 19000.0, "clear again")
	view.apply({"muffle": 1.0}, STEP)
	view.get_parent().remove_child(view)
	expect(SensesView.cutoff(&"Voices") > 19000.0, "gone: the sound is handed back")
	view.free()


func test_music_ignores_the_senses_filters() -> void:
	GameSettings.ensure_buses()
	SensesView.set_hearing(0.5, 0.5)
	var index := AudioServer.get_bus_index(&"Music")
	var found := 0
	for at in AudioServer.get_bus_effect_count(index):
		var effect := AudioServer.get_bus_effect(index, at)
		if effect is AudioEffectAmplify and effect.resource_name != SensesView.MARK:
			found += 1
	SensesView.set_hearing(0.0, 0.0)
	expect(found <= 1, "the music's own volume is still its own")


func test_the_body_sounds_exist() -> void:
	for name: String in ["heartbeat", "ringing"]:
		var stream := Sfx.stream(name) as AudioStreamWAV
		expect(stream != null and stream.data.size() > 1000, "%s is made" % name)
	expect_near((Sfx.stream("ringing") as AudioStreamWAV).get_length(), 2.0, 0.05, "the ringing loops every two seconds")


func test_panels_stay_sharp_above_the_eyes() -> void:
	var ward := _ward()
	var hud_layer := ward.hud.get_parent() as CanvasLayer
	expect(ward.senses_view.layer < hud_layer.layer, "the eyes are drawn under every panel and button")
	ward.senses.shock(0.9)
	ward.update(STEP)
	expect(ward.senses_view.showing(), "shaken, walking about: it shows")
	ward.mode = "task"
	ward.update(STEP)
	expect(not ward.senses_view.showing(), "a task is up: what must be seen and tapped stays clear")
	expect(float(ward.senses_view.levels.get("heart", 0.0)) > 0.0, "the heart can still be heard")
	var work := Ward.for_work({"blur": 1.0, "tunnel": 1.0, "lids": 1.0, "black": 1.0, "heart": 0.4, "muffle": 0.8})
	expect(not work.has("blur") and not work.has("tunnel") and not work.has("lids") and not work.has("black"),
		"nothing over the picture")
	ward.mode = "walk"


func test_tough_moments_shake_the_doctor() -> void:
	var ward := _ward()
	ward._on_family_done("plain")
	expect_near(ward.senses.stress, Ward.SHOCK["family"], 0.0001, "telling a family")
	ward.senses.stress = 0.0
	ward._code_survived = false
	ward._end_code()
	expect_near(ward.senses.stress, Ward.SHOCK["code_lost"], 0.0001, "a code blue lost")
	ward.senses.stress = 0.0
	ward._code_survived = true
	ward._end_code()
	expect_equal(ward.senses.stress, 0.0, "a code blue won isn't a blow")
	for key: String in Ward.SHOCK:
		expect(float(Ward.SHOCK[key]) > 0.0 and float(Ward.SHOCK[key]) <= 1.0, "%s is a blow between 0 and 1" % key)


func test_running_to_a_crash_the_heart_races() -> void:
	var ward := _ward()
	for frame in 90:
		# (No patient really arrested: the run is called off each frame.)
		ward.mode = "code"
		ward.update(STEP)
	expect(ward.senses.racing > 0.8, "pounding (%.2f)" % ward.senses.racing)
	ward.mode = "walk"
	for frame in 90:
		ward.update(STEP)
	expect(ward.senses.racing < 0.8, "settling after")


func test_stars_after_a_knock_on_the_head() -> void:
	var ward := _ward()
	ward._fall_landed("slip")
	ward.update(STEP)
	expect(float(ward.senses_view.levels.get("sparkle", 0.0)) > 0.5, "seeing stars")
	for frame in int((Ward.STARS_TIME + 0.2) / STEP):
		ward.update(STEP)
	expect_equal(float(ward.senses_view.levels.get("sparkle", 0.0)), 0.0, "for a moment")


func test_shaking_hands_in_theatre() -> void:
	var still := add_node(OperatingTable.new()) as OperatingTable
	var hand := still._hand["R"] as Node3D
	var turns := {}
	for frame in 20:
		still._tremble(0.0, STEP)
		turns[str(hand.rotation.snappedf(0.0001))] = true
	expect_equal(turns.size(), 1, "rested: steady hands")
	expect(hand.rotation.is_equal_approx(OperatingTable.HAND_TURN["R"]), "at rest the hand sits as it always did")
	var most := 0.0
	for frame in 20:
		still._tremble(0.95, STEP)
		most = maxf(most, (hand.rotation - OperatingTable.HAND_TURN["R"]).length())
	expect(most > 0.02, "after a terrible night they shake (%.3f rad)" % most)
	expect(most < 0.12, "but they can still work (%.3f rad)" % most)

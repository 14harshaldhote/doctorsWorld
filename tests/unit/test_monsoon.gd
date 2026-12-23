extends TestCase
## The rains (physics part 3): which days, the ward on a rainy day (leaks,
## buckets that fill, puddles, the sign), sliding and slipping on a wet
## floor, the trolley run's wet patch, and lines told once.

const STEP := 1.0 / 30.0
const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]


func _tired(profile: PlayerProfile, hours: float) -> void:
	profile.set_count(Life.BED_DAY, profile.day)
	profile.set_count(Life.BED, 24 * 60 + int(Life.rule("wake", 390)) - int(hours * 60.0))
	profile.set_count(Life.ATE, 1)


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800 if day < 28 else 9000
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	return doctor


func _ward(day: int) -> Ward:
	return add_node(Ward.new(_doctor(day))) as Ward


func test_the_rains_come_on_the_dengue_day_and_in_monsoon_weeks() -> void:
	var doctor := _doctor(15)
	expect(Monsoon.on(doctor, 15), "the dengue day is wet")
	expect(not Monsoon.on(doctor, 14), "the day before is dry")
	var weeks := 0
	for day in range(30, 260):
		if ChiefDays.event_for(doctor, day) == "monsoon":
			weeks += 1
			expect(Monsoon.on(doctor, day), "a monsoon week day %d rains" % day)
	expect(weeks > 0, "a Chief's career has monsoon weeks (%d days)" % weeks)


func test_a_rainy_ward_has_leaks_buckets_puddles_and_a_sign() -> void:
	var ward := _ward(15)
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(CAREFUL))
	var rains := ward.monsoon
	expect(rains != null, "it's raining on the ward")
	if rains == null:
		return
	expect_equal(rains.leaks.size(), 2, "two leaks")
	expect(rains.puddles.size() >= 3, "puddles on the floor (%d)" % rains.puddles.size())
	expect(rains.sign != null, "and the yellow sign")
	var marks: Array = [Ward.DOOR, Ward.DESK, Ward.FAMILY]
	for leak: Dictionary in rains.leaks:
		var bucket: Vector3 = leak["bucket"]
		expect(not ward.walk_area.is_walkable(Vector2(bucket.x, bucket.z)), "nobody walks through a bucket")
		for at: Vector3 in marks:
			expect(Vector2(bucket.x, bucket.z).distance_to(Vector2(at.x, at.z)) > 1.3, "a bucket clear of where people stand")
	var dry := _ward(14)
	expect(dry.monsoon == null, "no rain on a dry day")


func test_drops_fall_and_fill_the_buckets() -> void:
	var rains := add_node(Monsoon.new(_doctor(15), 15, null, 7)) as Monsoon
	rains.build([Vector3(0, 1.85, -3.98)], [Vector2(-2, 0), Vector2(2, 0)], [Vector2(0, 1)])
	var start := float(rains.leaks[0]["level"])
	var fell := false
	for frame in int(20.0 / STEP):
		rains.tick(STEP, null, false)
		if (rains.leaks[0]["drop"] as Node3D).visible:
			fell = true
	expect(fell, "a drop falls")
	expect(float(rains.leaks[0]["level"]) > start + 0.005, "the bucket fills (%.3f to %.3f m)" % [start,
		float(rains.leaks[0]["level"])])


func _walk(rains: Monsoon, rig: Node3D, from: Vector2, to: Vector2, speed: float) -> void:
	rig.position = Vector3(from.x, 0, from.y)
	# Head for the spot again every step (a slip shoves you sideways), and give
	# up after a minute so a wrong shove can't hang the run.
	for step in int(60.0 / STEP):
		var here := Vector2(rig.position.x, rig.position.z)
		if here.distance_to(to) <= speed * STEP:
			return
		var way := (to - here).normalized()
		rig.position += Vector3(way.x, 0, way.y) * speed * STEP
		rains.tick(STEP, rig, true)


func test_stopping_on_a_wet_floor_slides_on() -> void:
	var rains := add_node(Monsoon.new(_doctor(15), 15, null, 7)) as Monsoon
	rains.build([], [], [Vector2(0, 0)])
	var rig := add_node(Node3D.new()) as Node3D
	var puddle: Vector2 = rains.puddles[0]["at"]
	_walk(rains, rig, puddle + Vector2(-2.5, 0), puddle, 1.8)
	var stopped_at := Vector2(rig.position.x, rig.position.z)
	for frame in 30:
		rains.tick(STEP, rig, false)
	var slid := Vector2(rig.position.x, rig.position.z).distance_to(stopped_at)
	expect(slid > 0.08 and slid < 0.6, "the feet carry on a little (%.2f m)" % slid)
	expect_equal(rains.slides, 1, "one slide")
	# The same stop on a dry floor: nothing.
	var dry := add_node(Monsoon.new(_doctor(15), 15, null, 7)) as Monsoon
	dry.build([], [], [Vector2(20, 20)])
	_walk(dry, rig, Vector2(-2.5, 0), Vector2.ZERO, 1.8)
	var dry_stop := Vector2(rig.position.x, rig.position.z)
	for frame in 30:
		dry.tick(STEP, rig, false)
	expect(Vector2(rig.position.x, rig.position.z).distance_to(dry_stop) < 0.001, "on a dry floor you just stop")


func test_a_tired_doctor_can_slip_once_a_day_and_a_rested_one_never() -> void:
	var slipped := 0
	for run in 12:
		var doctor := _doctor(15)
		_tired(doctor, 3.0)
		var rains := add_node(Monsoon.new(doctor, 15, null, 100 + run)) as Monsoon
		rains.build([], [], [Vector2(0, 0), Vector2(3, 0)])
		var rig := add_node(Node3D.new()) as Node3D
		_walk(rains, rig, Vector2(-2.5, 0.0), Vector2(4.5, 0.0), 1.8)
		_walk(rains, rig, Vector2(4.5, 0.0), Vector2(-2.5, 0.0), 1.8)
		expect(rains.slips <= 1, "never more than once a day")
		slipped += rains.slips
		expect(is_zero_approx(rig.rotation.z) or rains._slip_left > 0.0, "steady again after the wobble")
	expect(slipped >= 4, "after three hours' sleep, puddles take your feet often (%d of 12)" % slipped)
	var rested := 0
	for run in 12:
		var doctor := _doctor(15)
		_tired(doctor, 8.0)
		var rains := add_node(Monsoon.new(doctor, 15, null, 100 + run)) as Monsoon
		rains.build([], [], [Vector2(0, 0), Vector2(3, 0)])
		var rig := add_node(Node3D.new()) as Node3D
		_walk(rains, rig, Vector2(-2.5, 0.0), Vector2(4.5, 0.0), 1.8)
		rested += rains.slips
	expect_equal(rested, 0, "after a proper night's sleep, never")


func test_walking_into_the_sign_knocks_it_over() -> void:
	var rains := add_node(Monsoon.new(_doctor(15), 15, null, 7)) as Monsoon
	rains.build([], [], [Vector2(0, 0)])
	var rig := add_node(Node3D.new()) as Node3D
	var sign_at := Vector2(rains.sign.position.x, rains.sign.position.z)
	_walk(rains, rig, sign_at + Vector2(-2.0, 0.0), sign_at + Vector2(1.0, 0.0), 1.6)
	expect(rains.sign.knocked, "over it goes")
	expect(rains.take_sign_knock(), "the ward hears about it")
	expect(not rains.take_sign_knock(), "once")


func test_lines_are_told_once_each() -> void:
	var doctor := _doctor(15)
	var rains := Monsoon.new(doctor, 15)
	for kind: String in ["slips", "mornings", "sign"]:
		var said := {}
		var count := (Monsoon.lines()[kind] as Array).size()
		for index in count + 2:
			var line := rains.slip_line() if kind == "slips" else (rains.morning_line() if kind == "mornings" else rains.sign_line())
			if index < count:
				expect(not line.is_empty() and not said.has(line), "%s %d is new" % [kind, index])
				said[line] = true
				doctor.day += 1
			else:
				expect(line.is_empty(), "then nothing")
		for line: String in said:
			expect(not line.contains("—") and not line.contains("–"), "no dashes: " + line)
	rains.free()


func test_a_trolley_run_in_the_rains_always_has_a_wet_patch() -> void:
	for with_seed in range(1, 30):
		var task := TrolleyTask.new(with_seed, "theatre", false, 1, true)
		expect(not task.wet.is_empty(), "seed %d has water on the floor" % with_seed)
		var signs := task.obstacles.filter(func(thing: Dictionary) -> bool: return str(thing.get("kind", "")) == "sign")
		expect(not signs.is_empty(), "and a sign by it")

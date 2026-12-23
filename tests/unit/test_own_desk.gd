extends TestCase
## The player's own desk and floor (1.38.1): what stands on it is left alone,
## nothing hangs over its edge, nothing is put down by a hand that still
## moves, and a phone that can't keep up is given less to do.

const DESK := Rect2(-0.6, -0.35, 1.2, 0.7)


func cleanup() -> void:
	super.cleanup()
	FrameBudget.reset()
	Crossing.picture_override = null
	if is_instance_valid(Crossing.now):
		Crossing.now.free()
	Crossing.now = null
	GameSettings.current.reduce_motion = false


## A phone over a desk (its surface at height 0), and what stands on it:
## [where, how tall].
func _over(desk: Rect2, eye: Vector3, look: Vector3, things: Array = [], bigger: float = 1.0) -> TableLink:
	var link := TableLink.new()
	link.bigger = bigger
	link.pose = Transform3D(Basis.IDENTITY, eye * bigger).looking_at(look * bigger)
	link.level_flats = [PackedVector3Array([
		Vector3(desk.position.x, 0, desk.position.y) * bigger, Vector3(desk.end.x, 0, desk.position.y) * bigger,
		Vector3(desk.end.x, 0, desk.end.y) * bigger, Vector3(desk.position.x, 0, desk.end.y) * bigger])]
	var points := PackedVector3Array()
	for thing: Array in things:
		for number in 12:
			var round_it := Vector3.RIGHT.rotated(Vector3.UP, number * TAU / 12.0) * 0.03
			points.append(((thing[0] as Vector3) + round_it + Vector3(0, float(thing[1]) * (number % 4 + 1) / 4.0, 0)) * bigger)
	link.points = points
	return link


func test_nothing_lands_while_the_phone_still_moves() -> void:
	var still := HeldStill.new()
	var pose := Transform3D.IDENTITY
	for frame in 30:
		pose = pose.rotated_local(Vector3.RIGHT, 0.03)
		still.tick(pose, 1.0 / 30.0)
		expect(not still.meant(), "tilting to the desk isn't holding still")
	for frame in 9:
		still.tick(pose, 1.0 / 30.0)
	expect(not still.meant(), "a blink of stillness isn't meant")
	for frame in 4:
		still.tick(pose, 1.0 / 30.0)
	expect(still.meant(), "a third of a second is")
	still.tick(pose.translated(Vector3(0.05, 0, 0)), 1.0 / 30.0)
	expect(not still.meant(), "one quick move starts it again")
	still.forget()
	expect_equal(still.seconds, 0.0)


func test_a_hand_that_shakes_a_little_is_still() -> void:
	var still := HeldStill.new()
	for frame in 30:
		var shake := sin(frame * 1.7) * 0.002
		still.tick(Transform3D(Basis(Vector3.UP, shake), Vector3(shake, 0, 0)), 1.0 / 30.0)
	expect(still.meant(), "hands are never quite still")
	# In a room taken to be ten times bigger the same hand moves ten times more.
	still.forget()
	for frame in 30:
		var shake := sin(frame * 1.7) * 0.002
		still.tick(Transform3D(Basis(Vector3.UP, shake), Vector3(shake * 10.0, 0, 0)), 1.0 / 30.0, 10.0)
	expect(still.meant(), "however big the room is taken to be")


func test_the_desk_under_the_phone_is_found() -> void:
	for bigger: float in [1.0, 8.5]:
		var link := _over(DESK, Vector3(0, 0.42, 0.5), Vector3(0, 0, 0.05), [], bigger)
		var desk := DeskTop.under(link)
		expect(not desk.is_empty(), "there is a desk")
		expect_near(float(desk["height"]), 0.0, 0.001)
		expect(absf((desk["at"] as Vector3).z / bigger - 0.05) < 0.06, "where the phone points")
	expect(DeskTop.under(_over(DESK, Vector3(0, 1.6, 0.5), Vector3(0, 0, 0))).is_empty(), "a floor far below isn't a desk")
	expect(not DeskTop.under(_over(DESK, Vector3(0, 1.6, 0.5), Vector3(0, 0, 0)), DeskTop.MOST_STANDING).is_empty(),
		"unless they stand and have only that")
	var tiny := _over(Rect2(-0.05, -0.05, 0.1, 0.1), Vector3(0, 0.42, 0.3), Vector3.ZERO)
	expect(DeskTop.under(tiny).is_empty(), "a coaster is no desk")


func test_it_stands_clear_of_the_laptop() -> void:
	var laptop := [[Vector3(0, 0, 0.0), 0.2], [Vector3(0.06, 0, 0.02), 0.2], [Vector3(-0.06, 0, 0.0), 0.2]]
	for bigger: float in [1.0, 8.5]:
		var link := _over(DESK, Vector3(0, 0.42, 0.42), Vector3(0, 0, 0), laptop, bigger)
		var desk := DeskTop.under(link)
		var clear := DeskTop.clear_spot(link, desk, 0.0)
		var straight := DeskTop.free_round(link, desk, Vector3.ZERO)
		var found := DeskTop.free_round(link, desk, clear)
		expect(found > straight, "the place it finds has more room: %.2f against %.2f" % [found, straight])
		expect_near(clear.y, 0.0, 0.001)


func test_an_empty_desk_gets_it_where_they_look() -> void:
	var link := _over(DESK, Vector3(0, 0.42, 0.45), Vector3(0, 0, 0))
	var clear := DeskTop.clear_spot(link, DeskTop.under(link), 0.0)
	expect(Vector2(clear.x, clear.z).length() < 0.05, "right there, not %s" % clear)
	# The middle of something 14 cm tall is what they look at, so its feet
	# stand nearer to them.
	var tall := DeskTop.clear_spot(link, DeskTop.under(link), 0.07)
	expect(tall.z > clear.z, "a tall thing stands nearer")
	var down := atan2(0.42 - 0.07, 0.45 - tall.z)
	expect(down > DeskTop.LOOKED_DOWN_AT[0] - 0.05 and down < DeskTop.LOOKED_DOWN_AT[1] + 0.05,
		"looked down at from %.0f degrees" % rad_to_deg(down))


func test_nothing_hangs_over_the_edge() -> void:
	for bigger: float in [1.0, 8.5]:
		# They look at the far edge, at a corner, and right past the desk.
		for look: Vector3 in [Vector3(0, 0, -0.33), Vector3(0.55, 0, -0.3), Vector3(0, 0, -0.6)]:
			var link := _over(DESK, Vector3(0, 0.6, 0.3), look, [], bigger)
			var clear := DeskTop.clear_spot(link, DeskTop.under(link), 0.0) / bigger
			var room := minf(DESK.end.x - absf(clear.x), DESK.end.y - absf(clear.z))
			expect(room >= DeskTop.ROUND - 0.03, "%.2f m to the edge, looking at %s" % [room, look])
	# A shelf 24 cm deep: in the middle of it.
	var shelf := Rect2(-0.6, -0.12, 1.2, 0.24)
	var narrow := _over(shelf, Vector3(0, 0.5, 0.4), Vector3(0.1, 0, -0.1))
	expect(absf(DeskTop.clear_spot(narrow, DeskTop.under(narrow), 0.0).z) < 0.05, "in the middle of a shelf")


func test_free_room_ends_at_the_edge_and_at_things() -> void:
	var link := _over(DESK, Vector3(0, 0.42, 0.45), Vector3.ZERO)
	var desk := DeskTop.under(link)
	expect_near(DeskTop.free_round(link, desk, Vector3.ZERO), 0.35, 0.01)
	expect_near(DeskTop.free_round(link, desk, Vector3(0.45, 0, 0)), 0.15, 0.01)
	expect_near(DeskTop.free_round(link, desk, Vector3(0.58, 0, 0)), DeskTop.TIGHTEST, 0.001)
	var cup := _over(DESK, Vector3(0, 0.42, 0.45), Vector3.ZERO, [[Vector3(0.22, 0, 0), 0.1]])
	var free := DeskTop.free_round(cup, DeskTop.under(cup), Vector3.ZERO)
	expect(free > 0.17 and free < 0.22, "as far as the cup, not %.2f" % free)
	# Two stray dots are nothing; a cup is more.
	cup.points = PackedVector3Array([Vector3(0.1, 0.05, 0), Vector3(-0.1, 0.06, 0)])
	expect_near(DeskTop.free_round(cup, DeskTop.under(cup), Vector3.ZERO), 0.35, 0.01)


func test_it_stays_within_reach() -> void:
	var link := _over(Rect2(-3, -6, 6, 7), Vector3(0, 0.5, 0.5), Vector3(0, 0, -4))
	var at := DeskTop.under(link)["at"] as Vector3
	expect(0.5 - at.z <= DeskTop.REACH + 0.01, "not across a long table: %.2f" % (0.5 - at.z))
	var chin := DeskTop.within_reach(link, Vector3(0, 0, 0.5))
	expect(0.5 - chin.z >= DeskTop.NEAREST - 0.01, "and not under their chin")


func test_a_smaller_bed_fits_where_a_whole_one_doesnt() -> void:
	var whole := FloorFit.plan(Vector2(2, 3), 0.0)
	var small := FloorFit.plan(Vector2(2, 3), 0.0, 1.6)
	expect_near((whole * Vector2(1.6, 0)).distance_to(Vector2(2, 3)), 1.6, 0.001)
	expect_near((small * Vector2(1.6, 0)).distance_to(Vector2(2, 3)), 1.0, 0.001)
	var turned := FloorFit.plan(Vector2.ZERO, PI / 2.0, 1.6)
	expect_near((turned * Vector2(1.6, 0)).length(), 1.0, 0.001)


func test_a_small_phone_copies_a_quarter_of_the_picture() -> void:
	var small := CameraPace.new()
	small.begin(Vector2(1334, 750))
	expect_equal(small.amount, TableLink.HALF)
	expect_equal(FrameBudget.target(), 60)
	var large := CameraPace.new()
	large.begin(Vector2(2556, 1179))
	expect_equal(large.amount, TableLink.WHOLE)


func test_a_slow_phone_gets_less_to_do_step_by_step() -> void:
	var pace := CameraPace.new()
	var link := TableLink.new()
	pace.begin(Vector2(2556, 1179))
	var changes := 0
	for frame in CameraPace.SLOW_FOR + 2:
		changes += 1 if pace.tick(0.04, link) else 0
	expect_equal(changes, 1)
	expect_equal(pace.amount, TableLink.HALF)
	expect_equal(FrameBudget.target(), 60)
	for frame in CameraPace.SLOW_FOR + 2:
		pace.tick(0.04, link)
	expect_equal(pace.amount, TableLink.EASY)
	expect_equal(FrameBudget.target(), 30)
	for frame in 400:
		expect(not pace.tick(0.04, link), "there is nothing less than that")
	CameraPace.end()
	expect_equal(FrameBudget.target(), 60, "the rest of the game goes on as before")


func test_one_hiccup_isnt_a_slow_phone() -> void:
	var pace := CameraPace.new()
	var link := TableLink.new()
	pace.begin(Vector2(2556, 1179))
	for frame in 2000:
		pace.tick(0.05 if frame % 4 == 0 else 0.016, link)
	expect_equal(pace.amount, TableLink.WHOLE)


func test_a_hot_phone_is_spared_at_once() -> void:
	var pace := CameraPace.new()
	var link := TableLink.new()
	pace.begin(Vector2(2556, 1179))
	link.heat = CameraPace.HOT
	expect(pace.tick(0.016, link), "less from now on")
	expect_equal(pace.amount, TableLink.EASY)
	expect_equal(FrameBudget.target(), 30)
	link.heat = 0
	pace.tick(0.016, link)
	expect_equal(pace.amount, TableLink.EASY, "and it doesn't swing back and forth")


func test_the_hospital_falls_away_and_leaves_nothing_behind() -> void:
	var over := Control.new()
	add_node(over)
	expect(not Crossing.begin(over), "nothing to copy, nothing to fall")
	Crossing.picture_override = Image.create(64, 36, false, Image.FORMAT_RGB8)
	expect(Crossing.begin(over, Crossing.OUT), "it starts")
	var falling := Crossing.now
	falling.set_process(false)
	expect_near(falling.gone(), 0.0, 0.001)
	falling._process(2.0)
	expect(falling.gone() < 0.1, "a slow first frame doesn't skip it")
	for frame in 40:
		if not falling.is_queued_for_deletion():
			falling._process(1.0 / 30.0)
	expect(falling.is_queued_for_deletion(), "it is over")
	expect(Crossing.now == null, "and gone")
	expect_equal((falling.get_node("Still") as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_a_second_crossing_takes_over_from_the_first() -> void:
	var over := Control.new()
	add_node(over)
	Crossing.picture_override = Image.create(64, 36, false, Image.FORMAT_RGB8)
	Crossing.begin(over)
	var first := Crossing.now
	Crossing.begin(over)
	expect(Crossing.now != first and first.is_queued_for_deletion(), "in and out quickly shows only the last one")


func test_less_movement_means_a_plain_fade() -> void:
	var over := Control.new()
	add_node(over)
	GameSettings.current.reduce_motion = true
	Crossing.picture_override = Image.create(64, 36, false, Image.FORMAT_RGB8)
	Crossing.begin(over, Crossing.IN)
	expect_near(Crossing.now._lasts, Crossing.CALM, 0.001)

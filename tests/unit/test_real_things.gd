extends TestCase
## Real things in front of the scene (1.44.0): a mug on the player's desk
## hides the part of the ward behind it. The pretend phone writes the same
## bytes as addons/dw_table, and tests/ios/things_test.cpp has the sums.

## A mug between the phone and the middle of the desk.
const MUG := AABB(Vector3(-0.04, 0, 0.16), Vector3(0.08, 0.1, 0.08))
const EYE := Vector3(0, 0.35, 0.6)


func cleanup() -> void:
	TableView.link_override = null
	RoomGuard.agreed = false
	super.cleanup()


func _phone() -> FakeTableLink:
	var phone := FakeTableLink.new()
	phone.start(Vector2(1334, 750))
	phone.finds_things = true
	phone.things = [MUG] as Array[AABB]
	return phone


## Where a place in the room is in the picture the things were found in, as
## shares of it.
static func _seen_at(link: TableLink, place: Vector3) -> Vector2:
	var there := link.fronts_from.affine_inverse() * place
	return Vector2(link.fronts_lens.z + there.x / -there.z * link.fronts_lens.x, link.fronts_lens.w - there.y / -there.z * link.fronts_lens.y)


static func _point(link: TableLink, at: Vector2) -> Color:
	var image := link.fronts.get_image()
	return image.get_pixel(int(at.x * image.get_width()), int(at.y * image.get_height()))


func test_a_mug_comes_with_where_it_is() -> void:
	var phone := _phone()
	phone.hold_at(EYE, Vector3.ZERO, false)
	expect(phone.poll() and phone.fronts != null, "the mug is found")
	var at := _seen_at(phone, MUG.get_center() + Vector3(0, 0, MUG.size.z / 2.0))
	expect(Rect2(0, 0, 1, 1).has_point(at), "in the picture, at %s" % at)
	var point := _point(phone, at)
	expect_equal(point.r8, 255, "marked")
	var metres := TableLink.NEAREST * pow(TableLink.FURTHEST / TableLink.NEAREST, (point.g8 - 1.0) / 254.0)
	expect(metres > 0.3 and metres < 0.55, "as far away as it stands: %.2f" % metres)
	expect_equal(_point(phone, Vector2(0.05, 0.05)).r8, 0, "the desk isn't a thing")


func test_it_stays_where_it_was_seen_while_the_phone_moves() -> void:
	var phone := _phone()
	phone.hold_at(EYE, Vector3.ZERO, false)
	phone.poll()
	var from := phone.fronts_from
	var looks := phone.fronts_looks
	phone.finds_things = false
	phone.hold_at(EYE + Vector3(0.1, 0, 0), Vector3.ZERO, false)
	expect(phone.poll(), "a new picture")
	expect_equal(phone.fronts_looks, looks, "but no new look")
	expect(phone.fronts != null and phone.fronts_from.is_equal_approx(from), "so it is where it was")
	var place := Vector3(0, 0.05, 0.2)
	var now := RealThings.since(phone, 1.0) * (from.affine_inverse() * place)
	expect((now - phone.pose.affine_inverse() * place).length() < 0.001, "seen from where the phone is now")
	phone.stop()
	expect(phone.fronts == null, "gone with the camera")


func test_nothing_there_and_broken_files() -> void:
	var phone := _phone()
	phone.things = [] as Array[AABB]
	phone.hold_at(EYE, Vector3.ZERO, false)
	expect(phone.poll() and phone.fronts == null and phone.fronts_looks > 0, "it looked, and there is nothing")
	phone.things = [MUG] as Array[AABB]
	phone.take(false)
	var whole := phone.frame(false)
	var other := FakeTableLink.new()
	other.start(Vector2(1334, 750))
	expect(other.read(whole.slice(0, whole.size() - 100)) and other.fronts == null, "a file that ends too early")
	other = FakeTableLink.new()
	other.start(Vector2(1334, 750))
	whole.encode_u32(236, 90000)
	expect(other.read(whole) and other.fronts == null, "or says something silly")


func test_things_far_behind_dont_count() -> void:
	var phone := _phone()
	phone.hold_at(EYE, Vector3.ZERO, false)
	phone.poll()
	var middle := EYE.length()
	expect_near(RealThings.until(phone, Vector3.ZERO), middle * RealThings.PAST_THE_MIDDLE, 0.001)
	phone.resize(7.0)
	expect_near(RealThings.until(phone, Vector3.ZERO), middle * RealThings.PAST_THE_MIDDLE, 0.001, "the same in a room taken to be bigger")
	expect_equal(RealThings.until(phone, phone.pose.origin), 0.3, "never nearer than an arm")


func test_they_come_and_go_softly() -> void:
	var phone := _phone()
	phone.hold_at(EYE, Vector3.ZERO, true)
	phone.poll()
	var real := add_node(RealThings.new()) as RealThings
	var shader := real.material_override as ShaderMaterial
	real.follow(phone, true, 1.0, 1.0, 0.05)
	expect(real.visible, "it is there")
	expect(float(shader.get_shader_parameter("shown")) < 0.5, "coming in")
	for step in 6:
		real.follow(phone, true, 1.0, 1.0, 0.05)
	expect_near(float(shader.get_shader_parameter("shown")), 1.0, 0.001, "all there")
	phone.things = [] as Array[AABB]
	phone.take(true)
	phone.poll()
	real.follow(phone, true, 1.0, 1.0, 0.05)
	expect(real.visible, "somebody took the mug: it goes softly")
	for step in 6:
		real.follow(phone, true, 1.0, 1.0, 0.05)
	expect(not real.visible, "and is gone")
	phone.things = [MUG] as Array[AABB]
	phone.take(true)
	phone.poll()
	real.follow(phone, true, 1.0, 1.0, 0.05)
	expect(real.visible)
	real.follow(phone, false, 1.0, 1.0, 0.05)
	expect(not real.visible, "nothing while the scene isn't where the camera is")
	# A phone that has stopped looking (it is hot) says nothing new.
	for step in 30:
		real.follow(phone, true, 1.0, 1.0, 0.05)
	expect(not real.visible, "an old answer isn't used")


func test_it_never_hides_what_has_to_be_touched() -> void:
	var screen := Vector2(1334, 750)
	var places := RealThings.shares([Rect2(600, 300, 100, 80), Rect2(-500, 0, 100, 80)] as Array[Rect2], screen)
	expect_equal(places.size(), 1, "one of them is off the screen")
	expect(places[0].encloses(Rect2(Vector2(600, 300) / screen, Vector2(100, 80) / screen)), "with a little room round it")
	var phone := _phone()
	phone.hold_at(EYE, Vector3.ZERO, true)
	phone.poll()
	var real := add_node(RealThings.new()) as RealThings
	real.open = places
	real.follow(phone, true, 1.0, 1.0, 0.05)
	var shader := real.material_override as ShaderMaterial
	expect_equal(int(shader.get_shader_parameter("how_many")), 1)
	var given := (shader.get_shader_parameter("open") as PackedVector4Array)[0]
	expect_near(given.x, places[0].get_center().x, 0.001)
	expect_near(given.z, places[0].size.x / 2.0, 0.001)


## In the theatre: the mug is in the scene once the bed is down, and the
## window of skin is what stays clear.
func test_it_stands_in_the_operating_theatre_too() -> void:
	var phone := FakeTableLink.new()
	phone.flat = Rect2(-4, -4, 8, 8)
	TableView.link_override = phone
	RoomGuard.agreed = true
	var view := add_node(InsideView.new()) as InsideView
	view.open(Vector3(0, 0, 1.2), Vector3(0, 1, 0))
	phone.straight_in(view)
	phone.finds_things = true
	phone.things = [AABB(Vector3(-0.2, 0, 0.5), Vector3(0.4, 0.9, 0.3))] as Array[AABB]
	phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), true)
	for frame in 40:
		phone.take(true)
		view.tick(0.05)
	var real := view._behind._things
	expect(not real.visible, "not before the bed is down")
	expect(view.put_down(), "down it goes")
	view.to_touch = [Rect2(500, 300, 200, 100)] as Array[Rect2]
	phone.take(true)
	view.tick(0.05)
	expect(real.visible, "their chair stands in the scene")
	var shader := real.material_override as ShaderMaterial
	expect_equal(int(shader.get_shader_parameter("how_many")), 1, "with a window for the hands")
	expect_near(float(shader.get_shader_parameter("bigger")), phone.bigger * view.smaller(), 0.001)
	view.shut()
	expect(not real.visible, "gone with the camera")

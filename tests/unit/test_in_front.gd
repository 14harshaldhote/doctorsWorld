extends TestCase
## Real people and the player's own hands stand in the scene (1.40.0): the
## phone's outline of them arrives with each picture, and hides what is
## behind it. The pretend phone writes the same bytes as addons/dw_table.

## An arm from the bottom right corner to the middle of the picture, half a
## metre in front of the phone (measured from the phone).
const ARM := [Vector3(0.3, -0.25, -0.5), Vector3(0.0, 0.0, -0.5), 0.05, true]


func cleanup() -> void:
	TableView.link_override = null
	RoomGuard.agreed = false
	super.cleanup()


func _phone() -> FakeTableLink:
	var phone := FakeTableLink.new()
	phone.start(Vector2(1334, 750))
	return phone


func _point(link: TableLink, across: float, down: float) -> Color:
	var image := link.near.get_image()
	return image.get_pixel(int(across * image.get_width()), int(down * image.get_height()))


static func _metres(point: Color) -> float:
	return TableLink.NEAREST * pow(TableLink.FURTHEST / TableLink.NEAREST, (point.g8 - 1.0) / 254.0)


func test_a_hand_comes_with_its_outline_and_how_far_away_it_is() -> void:
	var phone := _phone()
	phone.hold_at(Vector3(0, 0.6, 0.6), Vector3.ZERO, false)
	expect(phone.poll() and phone.near == null, "nobody there: no outline")
	phone.bodies = [ARM]
	phone.take(false)
	expect(phone.poll() and phone.near != null, "a hand has one")
	expect_equal(phone.near.get_size(), Vector2(64, 48))
	expect_equal(_point(phone, 0.52, 0.52).r8, 255, "the hand is in the middle")
	expect_near(_metres(_point(phone, 0.52, 0.52)), 0.5, 0.02, "half a metre away")
	expect_equal(_point(phone, 0.1, 0.1).r8, 0, "and nowhere else")
	expect_equal(_point(phone, 0.1, 0.1).g8, 0, "so there is no distance either")
	phone.bodies = []
	phone.take(false)
	expect(phone.poll() and phone.near == null, "gone again")


func test_the_second_picture_in_the_file_has_its_own() -> void:
	var phone := _phone()
	phone.bodies = [ARM]
	phone.hold_at(Vector3(0, 0.6, 0.6), Vector3.ZERO, false)
	var one := phone.frame(false)
	var before := TableLink.HEADER + TableLink.ROOM
	# The same picture twice, the first time with nobody in it.
	var both := one.slice(0, before)
	var empty := one.slice(before)
	var outline := one.decode_u32(228)
	for index in range(empty.size() - outline, empty.size()):
		empty[index] = 0
	both.append_array(empty)
	both.append_array(one.slice(before))
	both.encode_u32(208, 1)
	expect(phone.read(both) and phone.near != null)
	expect_equal(_point(phone, 0.52, 0.52).r8, 255, "read from behind the second picture")
	both.encode_u32(208, 0)
	var other := _phone()
	expect(other.read(both))
	expect_equal(_point(other, 0.52, 0.52).r8, 0, "and from behind the first")
	# A file that ends too early is a picture without an outline at worst.
	expect(phone.read(one.slice(0, one.size() - 10)))
	expect(phone.near == null, "half an outline is none")


func test_hands_are_in_the_scene_once_it_stands_in_the_room() -> void:
	var phone := FakeTableLink.new()
	phone.flat = Rect2(-4, -4, 8, 8)
	TableView.link_override = phone
	RoomGuard.agreed = true
	var view := add_node(InsideView.new()) as InsideView
	view.open(Vector3(0, 0, 1.2), Vector3(0, 1, 0))
	phone.straight_in(view)
	phone.bodies = [ARM]
	phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), false)
	for frame in 40:
		phone.take(false)
		view.tick(0.05)
	var real := view._behind._people
	expect(not real.visible, "not before the bed is down")
	expect(view.put_down(), "down it goes")
	phone.take(false)
	view.tick(0.05)
	expect(real.visible, "the hand is in the scene")
	expect_near(float((real.material_override as ShaderMaterial).get_shader_parameter("bigger")), phone.bigger * view.smaller() * InFront.LEANS, 0.001)
	phone.bodies = []
	phone.take(false)
	view.tick(0.05)
	expect(not real.visible, "nobody there, nothing drawn")
	phone.bodies = [ARM]
	phone.take(false)
	view.tick(0.05)
	view.shut()
	expect(not real.visible, "gone with the camera")


func test_people_with_an_outline_need_no_window_but_pets_do() -> void:
	var phone := _phone()
	phone.who = [["person", 0.9, Rect2(0.2, 0.2, 0.3, 0.6)], ["cat", 0.9, Rect2(0.6, 0.5, 0.2, 0.2)]]
	phone.hold_at(Vector3(0, 1.4, 1.4), Vector3(0, 0.6, 0), false)
	phone.poll()
	var people := RoomPeople.new()
	people.watch(phone, 0.1)
	expect_equal(people.shown(phone).size(), 2, "both, when there is no outline")
	expect_equal(people.shown(phone, false).size(), 1, "only the cat, when there is one")
	expect(people.in_picture(phone), "a person in the picture still counts")

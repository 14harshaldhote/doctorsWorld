extends TestCase
## The older things made anew (1.41.0): the board of the time-out in a
## nurse's hands, masks that follow a face, tissue, plants, and the city
## behind a day's card.


func _board(held: bool = true) -> HeldBoard:
	var board: HeldBoard = add_node(HeldBoard.new())
	board.write({"head": "Time-out", "label": "Allergies", "text": "None known", "marks": ["confirm", "stop", "", ""]})
	for step in 40:
		board.follow(Vector3(1.0, 1.5, -0.84), Vector3(0.2, 1.5, 0.84), held, 0.05)
	return board


func _camera(from: Vector3, at: Vector3) -> Camera3D:
	var camera: Camera3D = add_node(Camera3D.new())
	camera.look_at_from_position(from, at)
	camera.fov = 62.0
	return camera


func test_the_board_comes_up_and_goes_down_without_a_jump() -> void:
	var board: HeldBoard = add_node(HeldBoard.new())
	expect(not board.visible, "nobody holds one yet")
	var last := -INF
	for step in 30:
		board.follow(Vector3(1, 1.5, 0), Vector3(0, 1.5, 1), true, 1.0 / 60.0)
		if board.visible and last > -INF:
			expect(absf(board.position.y - last) < 0.06, "it is lifted, not thrown: %.3f" % absf(board.position.y - last))
		last = board.position.y if board.visible else last
	expect_equal(board.lifted, 1.0)
	expect(board.position.y < 1.5 - 0.2, "under the chin of whoever holds it")
	expect(board.global_basis.z.normalized().dot((Vector3(0, 1.5, 1) - board.position).normalized()) > 0.98, "its words face the doctor")
	for step in 60:
		board.follow(Vector3(1, 1.5, 0), Vector3(0, 1.5, 1), false, 1.0 / 60.0)
	expect(not board.visible, "and it is put away again")


func test_the_board_is_read_only_when_it_can_be() -> void:
	var board := _board()
	var glass := Rect2(Vector2.ZERO, tree.root.get_visible_rect().size)
	var near := _camera(Vector3(0.2, 1.55, 0.84), Vector3(0.8, 1.3, -0.4))
	near.make_current()
	for step in 60:
		board.follow(Vector3(1.0, 1.5, -0.84), near.global_position, true, 0.05)
		board.reads(near, glass, 0.05)
	expect(board.reads(near, glass, 0.05), "from the table: letters %.0f of %.0f" % [board.letters_on(near), UiKit.px(HeldBoard.LEAST)])
	expect(board.grown <= HeldBoard.LARGEST, "never larger than somebody can hold")
	var away := _camera(Vector3(0.2, 1.55, 0.84), Vector3(0.2, 1.5, 9.0))
	away.make_current()
	expect(not board.reads(away, glass, 0.05), "not with one's back to it")
	var far := _camera(Vector3(-4.0, 1.55, 8.0), Vector3(1.0, 1.2, -0.84))
	far.make_current()
	expect(not board.reads(far, glass, 0.05), "and not from across the room")


func test_the_board_has_a_box_for_every_line() -> void:
	var board := _board()
	expect_equal(board._boxes.size(), 4)
	expect_equal(board._text.text, "None known")
	expect(board._boxes[0].get_child_count() > board._boxes[3].get_child_count(), "ticked, and not yet ticked")


## Whatever the face, no nose, cheek or moustache comes through the cloth.
func test_every_mask_covers_its_face() -> void:
	for face in AvatarRig.FACE_SCALES.size():
		for nose in AvatarRig.NOSE_STYLES.size():
			var look := AvatarConfig.new()
			look.face = face
			look.nose = nose
			look.facial_hair = (face + nose) % 4
			var rig: AvatarRig = add_node(AvatarRig.new(look))
			var wide := AvatarRig.HEAD_RADIUS * (AvatarRig.FACE_SCALES[face] as Vector3).x * 0.9
			for down in [0.1, 0.3, 0.5, 0.7]:
				for across: float in TheatreWear.ACROSS:
					var point := TheatreWear._point(rig, across, down, wide, 0.0)
					expect(point.z > rig._face_depth(point.x, point.y) + 0.01, "face %d, nose %d: the mask is outside the cheek" % [face, nose])
			var tip := TheatreWear._point(rig, 0.0, 0.16, wide, 0.0)
			expect(tip.z > rig._face_depth(0, 0.115) + (AvatarRig.NOSE_STYLES[nose] as Vector3).z * 1.3, "and over the tip of nose %d" % nose)
			expect(tip.y < 0.14, "but under the eyes")


## Every face of every shape is seen from outside (a wound that faced down
## was invisible).
func test_tissue_faces_out() -> void:
	var line := PackedVector3Array([Vector3.ZERO, Vector3(0.02, 0, 0), Vector3(0.04, 0, 0)])
	for made: MeshInstance3D in [Tissue.tube(line, [0.01, 0.008], Color.WHITE), Tissue.blob(0.02, Vector3.ONE, Color.WHITE),
			Tissue.opening(Vector2(0.06, 0.04))]:
		add_node(made)
		var arrays := made.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
		var top := 0
		var up := 0
		for index in range(0, order.size(), 3):
			var a := points[order[index]]
			var b := points[order[index + 1]]
			var c := points[order[index + 2]]
			if (a.y + b.y + c.y) / 3.0 < 0.002:
				continue
			top += 1
			# The engine's front is clockwise.
			up += 1 if (b - a).cross(c - a).y <= 0.0 else 0
		expect(top > 10 and up > top * 0.8, "%d of %d faces on top are seen from above" % [up, top])


## Merged with everything else that stands still, it keeps its own colour.
func test_tissue_keeps_its_colour_when_things_are_merged() -> void:
	var room: Node3D = add_node(Node3D.new())
	var red := Color("#7A2A26")
	for index in 2:
		LowPoly.put(room, Tissue.blob(0.02, Vector3.ONE, red, index), Vector3(index, 0, 0))
	StaticBatch.optimise(room)
	expect_equal(room.get_child_count(), 1)
	var colours: PackedColorArray = (room.get_child(0) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	for index in range(0, colours.size(), 97):
		expect(colours[index].r > colours[index].g * 1.8, "still a liver, and not a snowball: %s" % colours[index])


func test_every_plant_has_leaves_over_its_pot() -> void:
	for kind: String in PotPlant.KINDS:
		var plant: Node3D = add_node(PotPlant.make(1.0, kind))
		var box := (plant.get_node("Leaves") as MeshInstance3D).mesh.get_aabb()
		expect(box.end.y > 0.6 and box.end.y < 1.3, "%s is %.2f m high" % [kind, box.end.y])
		expect(maxf(box.size.x, box.size.z) < 1.5, "%s doesn't grow into the corridor" % kind)
	expect_equal(PotPlant.kind_at(Vector3(3, 0, 1)), PotPlant.kind_at(Vector3(3, 0, 1)))


## The sky behind a card tells the same hour as its words, and stays dark
## enough to read them on.
func test_the_sky_is_at_the_hour_the_card_tells() -> void:
	expect_equal(CardSky.hour_in("Day 28 · 19:30"), 19.5)
	expect_equal(CardSky.hour_in("Eight months later"), 6.4)
	for hour in 25:
		var tones := CardSky.sky_at(hour)
		for tone in tones:
			expect(tone.get_luminance() < 0.36, "%d o'clock: white words on %s" % [hour, tone])
	expect(CardSky.sky_at(1.0)[0].get_luminance() < CardSky.sky_at(12.0)[0].get_luminance(), "night is darker than noon")


func test_somebodys_words_stand_on_black() -> void:
	var overlay: StoryOverlay = add_node(StoryOverlay.new())
	overlay.card("Day 3 · 07:00", "Theatre day", 2.0)
	overlay.tick(0.6)
	expect(overlay._sky.visible and overlay._sky.modulate.a > 0.9, "a day's card has its city")
	overlay.card("“Doctor, he's going off.”", "", 2.0)
	overlay.tick(0.6)
	expect(not overlay._sky.visible, "and a voice in the dark has only the dark")

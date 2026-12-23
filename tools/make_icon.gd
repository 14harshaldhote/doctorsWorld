extends SceneTree
## Draws the app's icon out of the game's own doctor (1.38.1):
##
##   xvfb-run -a godot --path . -s res://tools/make_icon.gd
##
## The picture goes right to the edges: iOS rounds the corners itself, and a
## tile drawn inside the picture shows as a box inside a box. The Mac wants
## the rounded tile with air round it, so it has a picture of its own.
##
## assets/icon.png       the project's icon and the iPhone's
## assets/icon_dark.png  for a dark Home Screen
## assets/icon_grey.png  for a tinted one (iOS colours it)
## assets/icon_mac.png   for the Mac

const SIZE := 1024
## Drawn this many times bigger, for clean edges.
const FINER := 2
const DAY := [Color("#FFD75E"), Color("#F58A2A")]
const NIGHT := [Color("#24305E"), Color("#0B1026")]
const CAP := Color("#12868C")
const MASK := Color("#F6FAFB")
const PULSE := Color("#EE2B4B")
## The mask, from its upper edge to the chin: height above the neck joint
## and width, against the head's own.
const FOLDS := [[0.146, 1.045], [0.108, 1.115], [0.07, 1.1], [0.03, 0.98], [-0.004, 0.72]]
## The heartbeat on it (metres).
const BEAT := [Vector2(-0.098, 0), Vector2(-0.042, 0), Vector2(-0.024, 0.026), Vector2(-0.002, -0.036),
	Vector2(0.021, 0.05), Vector2(0.04, 0), Vector2(0.098, 0)]
const BEAT_AT := 0.072

var _view: SubViewport


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var day := await _picture(DAY)
	day.save_png("res://assets/icon.png")
	_for_the_mac(day).save_png("res://assets/icon_mac.png")
	(await _picture(NIGHT)).save_png("res://assets/icon_dark.png")
	var grey := await _picture([Color("#2A2A2A"), Color("#101010")])
	grey.convert(Image.FORMAT_L8)
	grey.save_png("res://assets/icon_grey.png")
	print("ICONS DONE")
	quit()


func _picture(behind: Array) -> Image:
	if _view != null:
		_view.queue_free()
	_view = SubViewport.new()
	_view.size = Vector2i(SIZE * FINER, SIZE * FINER)
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_light(behind)
	var doctor := _doctor()
	var head := doctor.joint("Head").global_position
	doctor.rotation.y = -0.2
	var camera := Camera3D.new()
	_view.add_child(camera)
	camera.fov = 22.5
	camera.look_at_from_position(head + Vector3(0, 0.12, 1.25), head + Vector3(0, 0.098, 0))
	camera.current = true
	for frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := _view.get_texture().get_image()
	picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	picture.convert(Image.FORMAT_RGB8)
	return picture


func _light(behind: Array) -> void:
	var back := CanvasLayer.new()
	back.layer = -10
	_view.add_child(back)
	var fade := Gradient.new()
	fade.set_color(0, behind[0])
	fade.set_color(1, behind[1])
	var paint := GradientTexture2D.new()
	paint.gradient = fade
	paint.width = 512
	paint.height = 512
	paint.fill_from = Vector2(0.3, 0)
	paint.fill_to = Vector2(0.7, 1)
	var sheet := TextureRect.new()
	sheet.texture = paint
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.size = Vector2(_view.size)
	back.add_child(sheet)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CANVAS
	world.environment.background_canvas_max_layer = -1
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#DCE9F2")
	world.environment.ambient_light_energy = 0.62
	_view.add_child(world)
	for lamp: Array in [[Vector3(-0.75, -0.65, 0), 1.0, "#FFF1DC"], [Vector3(-0.2, 2.6, 0), 0.55, "#8FE8FF"]]:
		var light := DirectionalLight3D.new()
		light.rotation = lamp[0]
		light.light_energy = lamp[1]
		light.light_color = Color(str(lamp[2]))
		_view.add_child(light)


## Capped, masked, and not convinced.
func _doctor() -> AvatarRig:
	var looks := AvatarConfig.new()
	looks.skin = 5
	looks.face = 1
	looks.eyes = 4
	looks.brows = 2
	looks.nose = 1
	looks.hair_style = 0
	looks.hair_colour = 0
	var rig := AvatarRig.new(looks)
	rig.blink_every = 0.0
	rig.outfit = "theatre"
	_view.add_child(rig)
	rig.build()
	rig.settle()
	var face := rig.joint("Face")
	(face.get_node("BrowL") as Node3D).position.y += 0.022
	(face.get_node("BrowL") as Node3D).rotation.z = 0.32
	(face.get_node("BrowR") as Node3D).position.y -= 0.028
	(face.get_node("BrowR") as Node3D).rotation.z = 0.16
	var nose := face.get_node_or_null("Nose") as Node3D
	if nose != null:
		nose.visible = false
	var head := rig.joint("Head")
	(head.get_node("Hair") as Node3D).visible = false
	var shape: Vector3 = AvatarRig.FACE_SCALES[looks.face]
	var round_it := AvatarRig.HEAD_RADIUS
	LowPoly.put(head, LowPoly.sphere(round_it * 1.13, CAP, 12, 6, true),
		AvatarRig.HEAD_CENTRE + Vector3(0, 0.045, -0.006), Vector3(-0.2, 0, 0), shape)
	LowPoly.put(head, LowPoly.cylinder(round_it * 1.14, round_it * 1.14, 0.03, 12, CAP.darkened(0.14)),
		AvatarRig.HEAD_CENTRE + Vector3(0, 0.05, -0.006), Vector3(-0.2, 0, 0), shape)
	for index in FOLDS.size() - 1:
		var over: Array = FOLDS[index]
		var under: Array = FOLDS[index + 1]
		LowPoly.put(head, LowPoly.band(round_it * float(over[1]), round_it * float(under[1]),
			float(over[0]) - float(under[0]), -1.25, 1.25, 12, MASK if index % 2 == 0 else MASK.darkened(0.07)),
			Vector3(0, (float(over[0]) + float(under[0])) / 2.0, 0.012), Vector3.ZERO, shape)
	for side: float in [-1.0, 1.0]:
		LowPoly.put(head, LowPoly.box(Vector3(0.006, 0.006, 0.12), MASK),
			Vector3(side * round_it * shape.x * 0.99, 0.128, 0.0), Vector3(0.3, 0, 0))
	for index in BEAT.size() - 1:
		var pieces := 8
		for piece in pieces:
			var from := _on_the_mask((BEAT[index] as Vector2).lerp(BEAT[index + 1], piece / float(pieces)), shape)
			var to := _on_the_mask((BEAT[index] as Vector2).lerp(BEAT[index + 1], (piece + 1) / float(pieces)), shape)
			var bit := LowPoly.cylinder(0.008, 0.008, from.distance_to(to) + 0.005, 6, PULSE)
			bit.material_override = LowPoly.glow(PULSE, 0.35)
			head.add_child(bit)
			bit.position = (from + to) / 2.0
			bit.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
	return rig


func _on_the_mask(at: Vector2, shape: Vector3) -> Vector3:
	var height := BEAT_AT + at.y
	var wide := 1.1
	for index in FOLDS.size() - 1:
		var over: Array = FOLDS[index]
		var under: Array = FOLDS[index + 1]
		if height <= float(over[0]) and height >= float(under[0]):
			wide = remap(height, float(under[0]), float(over[0]), float(under[1]), float(over[1]))
	var out := AvatarRig.HEAD_RADIUS * wide
	return Vector3(at.x, height, 0.015 + shape.z * sqrt(maxf(0.0, out * out - pow(at.x / shape.x, 2.0))))


## The Mac's shape: a rounded tile of 824 in the middle of 1024.
func _for_the_mac(whole: Image) -> Image:
	var tile := whole.duplicate() as Image
	tile.convert(Image.FORMAT_RGBA8)
	tile.resize(824, 824, Image.INTERPOLATE_LANCZOS)
	var corner := 186.0
	for y in 824:
		for x in 824:
			var off := Vector2(maxf(0.0, absf(x + 0.5 - 412.0) - (412.0 - corner)), maxf(0.0, absf(y + 0.5 - 412.0) - (412.0 - corner)))
			if off.x > 0.0 and off.y > 0.0:
				var dot := tile.get_pixel(x, y)
				dot.a = clampf(corner - off.length() + 0.5, 0.0, 1.0)
				tile.set_pixel(x, y, dot)
	var sheet := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	sheet.blit_rect(tile, Rect2i(0, 0, 824, 824), Vector2i(100, 100))
	return sheet

extends TestCase
## The ceiling and front wall that close a room once the camera is down
## among the people (1.42.0).

const ROOM := Rect2(-5, -4, 10, 8)


func _light() -> Environment:
	var light := Environment.new()
	light.background_mode = Environment.BG_COLOR
	light.ambient_light_color = RoomLid.DAY_LIGHT
	light.ambient_light_energy = RoomLid.DAY_ENERGY
	return light


func test_a_room_is_closed_only_for_a_camera_inside_it() -> void:
	var room := add_node(Node3D.new()) as Node3D
	var lid := RoomLid.over(room, ROOM, {"boards": 4})
	var camera := Camera3D.new()
	room.add_child(camera)
	var light := _light()
	var top := lid.get_node("Top") as MeshInstance3D
	var front := lid.get_node("Front") as MeshInstance3D
	camera.position = Vector3(0, 5.6, 6)
	lid.follow(camera, light)
	expect(not top.visible and not front.visible, "nothing over the doctor walking about, seen from above")
	camera.position = Vector3(0, 1.9, 2)
	lid.follow(camera, light)
	expect_equal(lid.shown, 1.0, "closed for a talk")
	expect(top.visible and front.visible, "ceiling and front wall")
	camera.position = Vector3(0, 1.9, 5.5)
	lid.follow(camera, light)
	expect(top.visible and not front.visible, "never a wall in front of a camera standing outside")
	camera.position = Vector3(0, 2.9, 2)
	lid.follow(camera, light)
	expect_between(lid.shown, 0.05, 0.95, "it comes softly on the way down")
	camera.position = Vector3(0, 1.9, 2)
	lid.follow(camera, light, true)
	expect(not top.visible and not front.visible, "gone while another view shows the room its own way")
	light.background_mode = Environment.BG_CAMERA_FEED
	lid.follow(camera, light)
	expect(not top.visible, "no ceiling over a real room")
	light.background_mode = Environment.BG_COLOR
	camera.position = Vector3(0, -18, 2)
	lid.follow(camera, light)
	expect(not top.visible, "a camera in a room far below isn't under this ceiling")


func test_the_ceiling_faces_down_and_the_wall_faces_in() -> void:
	var room := add_node(Node3D.new()) as Node3D
	var lid := RoomLid.over(room, ROOM, {"lamps": false})
	for one: Array in [["Top", Vector3.DOWN], ["Front", Vector3.FORWARD]]:
		var points: PackedVector3Array = (lid.get_node(str(one[0])) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		# Seen from the front, corners go round clockwise.
		var facing := -(points[1] - points[0]).cross(points[2] - points[0]).normalized()
		expect_near(facing.dot(one[1] as Vector3), 1.0, 0.001, "%s is seen from inside" % one[0])


func test_a_bystander_never_fills_the_picture_of_a_talk() -> void:
	var rig := add_node(AvatarRig.new(AvatarConfig.new())) as AvatarRig
	var camera := add_node(Camera3D.new()) as Camera3D
	camera.global_position = Vector3(0.6, 1.9, 0.8)
	var seen := func() -> bool: return rig.find_children("*", "VisualInstance3D", true, false).any(func(part: Node) -> bool: return (part as VisualInstance3D).layers != 0)
	rig.keep_clear(camera, AvatarRig.CLEAR_TALK)
	expect(not seen.call(), "the back of a head right at the camera isn't drawn")
	rig.keep_clear(camera, 0.0)
	expect(seen.call(), "and is back as soon as the talk is over")
	camera.global_position = Vector3(3.0, 1.9, 0.8)
	rig.keep_clear(camera, AvatarRig.CLEAR_TALK)
	expect(seen.call(), "somebody further off stays in the picture")

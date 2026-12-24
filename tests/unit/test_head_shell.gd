extends TestCase
## Hair, beards and theatre caps lie on the head they were made for: on every
## face shape, with nothing poking through and nothing over the mouth.

const CENTRE := AvatarRig.HEAD_CENTRE


func _rig(hair: int, face: int, beard: int) -> AvatarRig:
	var look := AvatarConfig.new()
	look.hair_style = hair
	look.face = face
	look.facial_hair = beard
	return add_node(AvatarRig.new(look)) as AvatarRig


## How far from a point the surface is, going one way; -1 when it isn't there.
func _reach(mesh: Mesh, from: Vector3, way: Vector3) -> float:
	var furthest := -1.0
	var faces := mesh.get_faces()
	for index in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, way, faces[index], faces[index + 1], faces[index + 2])
		if hit != null:
			furthest = maxf(furthest, from.distance_to(hit))
	return furthest


func _mesh(node: Node, path: String) -> Mesh:
	return (node.get_node(path) as MeshInstance3D).mesh


func test_every_cut_covers_the_top_and_back_of_every_head() -> void:
	for face in AvatarRig.FACE_SCALES.size():
		var shape: Vector3 = AvatarRig.FACE_SCALES[face]
		for style in AvatarConfig.HAIR_STYLES.size():
			var cut := HeadShell.hair(AvatarConfig.HAIR_STYLES[style], face, shape)
			expect(cut != null, "%s has a cut" % AvatarConfig.HAIR_STYLES[style])
			for spot: Vector2 in [Vector2(0, 4), Vector2(170, 40), Vector2(170, 85), Vector2(100, 55), Vector2(-100, 55), Vector2(35, 30), Vector2(-35, 30)]:
				var way := HeadShell.on(shape, spot.x, spot.y, 0.0).normalized()
				var skin := HeadShell.on(shape, spot.x, spot.y, 0.0).length()
				expect(_reach(cut, Vector3.ZERO, way) > skin, "%s, face %d: hair over the skin at %s" % [AvatarConfig.HAIR_STYLES[style], face, spot])


func test_the_same_cut_is_made_only_once() -> void:
	expect(_rig(7, 1, 0).joint("Hair").get_node("Cut").mesh == _rig(7, 1, 4).joint("Hair").get_node("Cut").mesh, "two people with one cut share it")


func test_no_beard_or_jaw_ever_covers_the_mouth() -> void:
	for face in AvatarRig.FACE_SCALES.size():
		for beard in 6:
			var rig := _rig(0, face, beard)
			var head := rig.joint("Head")
			var mouth := rig.joint("Face").get_node("Mouth") as Node3D
			var over: Array[Mesh] = []
			if head.has_node("Jaw"):
				over.append(_mesh(head, "Jaw"))
			if head.has_node("FacialHair/Beard"):
				over.append(_mesh(head, "FacialHair/Beard"))
			for mesh in over:
				for x: float in [-0.018, 0.0, 0.018]:
					var from := Vector3(x, mouth.position.y, 0.0) - CENTRE
					var front := _reach(mesh, from, Vector3.BACK)
					expect(front < 0.0 or front < mouth.position.z + 0.002, "face %d, beard %d: the mouth at %.3f is free (%.3f)" % [face, beard, x, front])


func test_a_theatre_cap_covers_whatever_is_worn_under_it() -> void:
	for face in AvatarRig.FACE_SCALES.size():
		for style: int in [AvatarConfig.HAIR_STYLES.find("Headscarf"), AvatarConfig.HAIR_STYLES.find("Turban")]:
			var rig := _rig(style, face, 0)
			var cap := _mesh(add_node(TheatreWear.cap(rig)), "Cloth")
			var worn := _mesh(rig.joint("Hair"), "Cut")
			for turn in range(-180, 180, 24):
				for down: int in [3, 20, 38]:
					var way := HeadShell.on(AvatarRig.FACE_SCALES[face], turn, down, 0.0).normalized()
					expect(_reach(cap, Vector3.ZERO, way) > _reach(worn, Vector3.ZERO, way),
						"%s, face %d: the cap is over it at %d, %d" % [AvatarConfig.HAIR_STYLES[style], face, turn, down])


func test_a_mask_lies_over_beard_and_jaw() -> void:
	for face in AvatarRig.FACE_SCALES.size():
		for beard: int in [0, 1, 4, 5]:
			var rig := _rig(0, face, beard)
			var head := rig.joint("Head")
			var mask := TheatreWear.mask(rig) as MeshInstance3D
			for path: String in ["Jaw", "FacialHair/Beard"]:
				if not head.has_node(path):
					continue
				for x: float in [-0.09, -0.06, 0.0, 0.06, 0.09]:
					var from := Vector3(x, 0.07, 0.0)
					var cloth := _reach(mask.mesh, from, Vector3.BACK)
					if cloth > 0.0:
						expect(cloth > _reach(_mesh(head, path), from - CENTRE, Vector3.BACK) + CENTRE.z - 0.002, "face %d, beard %d: the mask is over it at %.2f" % [face, beard, x])
			mask.free()

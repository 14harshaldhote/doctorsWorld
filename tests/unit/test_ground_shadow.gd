extends TestCase
## The shadows of what stands on the player's own floor (GroundShadow).

const THINGS := ["bed", "monitor", "kit", "trolley", "table", "machine", "lamp", "seat", "stool", "person"]


func test_every_thing_has_its_shadow_with_no_edge_to_be_seen() -> void:
	for what: String in THINGS:
		var made := GroundShadow.under(what)
		var picture := ((made.material_override as StandardMaterial3D).albedo_texture as Texture2D).get_image()
		if picture.is_compressed():
			picture.decompress()
		var darkest := 0.0
		var edge := 0.0
		for row in picture.get_height():
			for column in picture.get_width():
				var shade := picture.get_pixel(column, row).a
				darkest = maxf(darkest, shade)
				if row == 0 or column == 0 or row == picture.get_height() - 1 or column == picture.get_width() - 1:
					edge = maxf(edge, shade)
		expect(darkest > 0.3, "%s: %.2f at its darkest" % [what, darkest])
		expect(edge < 0.01, "%s: a line round it, %.2f" % [what, edge])
		var quad := made.mesh as PlaneMesh
		expect_near(quad.size.x / quad.size.y, float(picture.get_width()) / picture.get_height(), 0.02, what + " is stretched")
		expect(quad.center_offset.y > 0.0 and quad.center_offset.y < 0.006, "on the floor")
		made.free()


func test_the_bed_has_one_that_goes_where_it_goes() -> void:
	var stage := CubicleSet.new()
	tree.root.add_child(stage)
	for part: Node3D in [stage.bed, stage.monitor, stage.kit]:
		expect(part.has_node("GroundShadow"), "%s floats" % part.name)
	var long := (stage.bed.get_node("GroundShadow") as MeshInstance3D).mesh as PlaneMesh
	expect(long.size.x > CubicleSet.LONG + 1.0 and long.size.y > CubicleSet.WIDE + 1.0, "it goes on past the bed")
	expect(long.size.x > long.size.y, "the same way round")
	stage.free()


func test_people_get_theirs_only_on_a_real_floor() -> void:
	var rig := AvatarRig.new(AvatarConfig.new())
	tree.root.add_child(rig)
	expect(not rig.joint("Shadow") is MeshInstance3D, "the usual oval")
	rig.on_real_floor = true
	expect_equal(str((rig.joint("Shadow") as MeshInstance3D).mesh.get_class()), "PlaneMesh")
	expect_equal(rig.joint("Shadow").get_parent().get_children().filter(func(one: Node) -> bool: return str(one.name).contains("Shadow")).size(), 1, "one each")
	# It stays one through a change of clothes, and goes when they lie down.
	rig.build()
	expect(rig.joint("Shadow") is MeshInstance3D)
	rig.lying = true
	rig.set_pose(0.0, 0.0)
	expect(not rig.joint("Shadow").visible)
	rig.on_real_floor = false
	expect(not rig.joint("Shadow") is MeshInstance3D, "and back on the ward")
	rig.free()

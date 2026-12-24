extends TestCase
## Riverside itself (1.42.0): the hospital from the street, and what stands
## in its rooms.


func test_the_locked_room_is_dark_for_the_first_half_minute_and_then_not_for_long() -> void:
	var lit := 0
	for tick in 470:
		var clock := tick / 10.0
		if HospitalFront.odd_light_at(clock):
			lit += 1
			expect(clock > 30.0, "nothing to see at first")
	expect_between(lit, 30, 50, "a few seconds, no more")
	var front := add_node(HospitalFront.new()) as HospitalFront
	expect(not front._odd_light.visible, "and dark when the game opens")
	var morning := add_node(HospitalFront.new(true, false)) as HospitalFront
	expect(morning._odd_light == null, "by day there is nothing in that window")


func test_the_ambulance_drives_in_and_stops_clear_of_the_doors() -> void:
	var front := HospitalFront.new(true, false)
	front.manual_time = true
	add_node(front)
	var took := front.drive_in()
	expect(front.is_driving(), "on its way")
	front.tick(took + 0.1)
	expect(not front.is_driving(), "and there")
	expect(front.ambulance.position.x - 2.4 > 4.5 + 1.9, "nobody has to walk round it to go in")
	expect_near(front.ambulance.position.z, HospitalFront.ROAD_START.z, 0.01, "still on the road")


func test_a_blanket_covers_shoes_and_all() -> void:
	for from: float in [0.02, 0.41]:
		for wide: float in [0.7, 0.95]:
			var cloth := WardBed.cover(wide, from)
			var corners := (cloth.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var feet := 0
			for corner in corners:
				if corner.z > 0.85 and corner.z < 0.99 and absf(corner.x) < 0.15:
					feet += 1
					expect(corner.y + WardBed.MATTRESS_TOP > 0.955, "higher than the toes of a shoe")
			expect(feet > 0, "it reaches the feet")
			cloth.free()


func test_nobodys_hands_come_through_the_blanket() -> void:
	for look: Vector2i in [Vector2i(0, 4), Vector2i(1, 2), Vector2i(2, 0), Vector2i(2, 4)]:
		var bed := add_node(WardBed.new()) as WardBed
		var config := AvatarConfig.new()
		config.body = look.x
		config.height = look.y
		var rig := add_node(AvatarRig.new(config)) as AvatarRig
		rig.outfit = "patient"
		bed.lay_down(rig)
		rig.settle()
		var cloth := bed._blanket_up as MeshInstance3D
		var faces := cloth.mesh.get_faces()
		for side: String in ["L", "R"]:
			var hand := rig.joint("Elbow" + side).get_node("Hand" + side) as MeshInstance3D
			var place := cloth.global_transform.affine_inverse() * hand.global_transform
			for corner in hand.mesh.get_faces():
				var point := place * corner
				var top := -1.0
				for index in range(0, faces.size(), 3):
					var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(point.x, 2, point.z), Vector3.DOWN, faces[index], faces[index + 1], faces[index + 2])
					if hit != null:
						top = maxf(top, (hit as Vector3).y)
				if top > -1.0 and point.y > top - 0.002:
					failures.append("build %d, height %d: a hand comes through at %s" % [look.x, look.y, point])
					break
		rig.free()


func test_a_monitor_shows_only_somebody() -> void:
	var monitor := add_node(HospitalProps.monitor()) as Node3D
	var light := (monitor.get_node("Head/Screen") as MeshInstance3D).material_override as ShaderMaterial
	HospitalProps.watch(monitor, {"pulse": 118, "breaths": 24})
	expect_equal(light.get_shader_parameter("someone"), 1.0)
	expect_equal(light.get_shader_parameter("pulse"), 118.0, "their own heart")
	HospitalProps.watch(monitor, {})
	expect_equal(light.get_shader_parameter("someone"), 0.0, "and nothing once they are gone")

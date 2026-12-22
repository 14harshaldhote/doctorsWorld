extends SceneTree
## Does the phone know what's in the room without a LiDAR scanner? Plays real
## walks (tools/real_walk.gd) into RoomMap and asks two things: is the chair
## or bicycle they walked round known to be there, and is any bit of floor
## they really walked on taken for a thing.
##
##   godot --headless --path . -s res://tools/room_check.gd -- FOLDER


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var found := 0
	var walks := 0
	var trod := 0
	var wrong := 0
	var unseen := 0
	var late := []
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".json"):
			continue
		var walk := RealWalk.from_file(folder.path_join(file))
		var room := RoomMap.new()
		var path := PackedVector2Array()
		var height: Variant = null
		var when := -1.0
		var took := 0
		while walk.next():
			walk.poll()
			if walk.floor_really != null:
				height = walk.floor_really
			elif walk.spot != null and walk.measured and (height == null or (walk.spot as Vector3).y < float(height)):
				height = (walk.spot as Vector3).y
			if height == null:
				continue
			var from := Time.get_ticks_usec()
			room.learn(walk, height)
			took = maxi(took, Time.get_ticks_usec() - from)
			path.append(RoomGuard.standing(walk.pose))
			if when < 0.0 and _there(room, walk.middle):
				when = walk.seconds()
		if height == null:
			print("%-18s no floor" % walk.title)
			continue
		walks += 1
		found += 1 if when >= 0.0 else 0
		if when >= 0.0:
			late.append(when)
		var bad := 0
		var blank := 0
		for at in path:
			bad += 1 if room.what(at) == RoomMap.THING else 0
			blank += 1 if room.what(at) == RoomMap.UNSEEN else 0
		trod += path.size()
		wrong += bad
		unseen += blank
		print("%-18s %s  their own path: %3d%% taken for a thing, %3d%% never seen; %.1f ms at most" % [walk.title,
			"thing in the middle after %4.1f s" % when if when >= 0.0 else "NOTHING in the middle          ",
			roundi(100.0 * bad / path.size()), roundi(100.0 * blank / path.size()), took / 1000.0])
	late.sort()
	print("%d of %d things found, half of them within %.1f s; %.1f%% of the floor they walked on taken for a thing" % [
		found, walks, late[late.size() / 2], 100.0 * wrong / trod])
	quit()


static func _there(room: RoomMap, middle: Vector2) -> bool:
	var hits := 0
	for x in range(-2, 3):
		for y in range(-2, 3):
			hits += 1 if room.what(middle + Vector2(x, y) * RoomMap.CELL) == RoomMap.THING else 0
	return hits >= 5

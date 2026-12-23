extends SceneTree
## Walks round the operating theatre the way real people walked round real
## things, and says two things: how far the table slid over the real floor,
## and when the game would have stopped them and why.
##
##   godot --headless --path . -s res://tools/walk_check.gd -- FOLDER [again=N] [outside]
##
## FOLDER holds the walks (docs/DEVELOPMENT.md says how to make them).
## again=N plays each walk back and forth N times, for a longer operation.
## outside plays them as walks outdoors, where the ground has to be flat.

var _walks: PackedStringArray
var _again := 1


func _initialize() -> void:
	var folder := ""
	for word in OS.get_cmdline_user_args():
		if word.begins_with("again="):
			_again = int(word.trim_prefix("again="))
		elif word == "outside":
			RoomGuard.outside = true
		else:
			folder = word
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".json"):
			_walks.append(folder.path_join(file))
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var slid := []
	var seconds := 0.0
	var walked := 0.0
	var stops := {}
	var notes := {}
	var clear := 0.0
	var never := 0
	for path in _walks:
		var walk := RealWalk.from_file(path)
		TableView.link_override = walk
		RoomGuard.agreed = true
		RoomGuard.on_feet = 0.0
		var view := InsideView.new()
		root.add_child(view)
		view.open(Vector3(0, 0, 1), Vector3.ZERO)
		# It is put down here as soon as there is a floor, not by itself.
		view.by_itself = false
		view.blend = 1.0
		view.not_before = 0.0
		view.arrive_at_once()
		var was := 0.0
		var first: Variant = null
		var from: Variant = null
		var from_old: Variant = null
		var most := 0.0
		var most_old := 0.0
		var off := 0.0
		var said := {}
		var eye: Variant = null
		var put := 0.0
		var waits := {}
		while walk.next():
			var delta := maxf(walk.seconds() - was, 0.001)
			was = walk.seconds()
			view.tick(delta)
			if view.looking():
				view.trusted = false
				if view.uneven():
					waits["uneven"] = int(waits.get("uneven", 0)) + 1
					continue
				# These people walked round a chair or a bike, right where the
				# table goes: they say themselves that there is room.
				view.trust()
				if view.can_place() and view.put_down():
					put = was
					first = view.anchor
				else:
					waits[view.hint()] = int(waits.get(view.hint(), 0)) + 1
				continue
			seconds += delta
			var at := RoomGuard.standing(walk.pose)
			if eye != null:
				walked += at.distance_to(eye)
			eye = at
			if view.guard.see_through() > 0.05:
				clear += delta
			if not view.guard.note.is_empty():
				said[view.guard.note] = true
			if not view.guard.stopped.is_empty():
				stops[view.guard.stopped] = int(stops.get(view.guard.stopped, 0)) + 1
				var what := "STOP " + view.guard.stopped
				if not said.has(what):
					said[what] = true
					print("%s stopped (%s) at %.1f s, %.2f m from it, going %s at %.1f m/s, facing %s" % [walk.title, view.guard.stopped,
						was, view.guard.ahead, view.guard.going().normalized(), view.guard.speed, RoomGuard.facing(walk.pose)])
				view.guard.carry_on()
			if walk.floor_really != null and walk.steady:
				# The bit of real floor the table's foot is drawn on, now and
				# for a table kept where it was first put.
				var here := _on_floor(walk.pose.origin, view.anchor, walk.floor_really)
				var there := _on_floor(walk.pose.origin, first, walk.floor_really)
				if from == null:
					from = here
					from_old = there
				most = maxf(most, here.distance_to(from))
				most_old = maxf(most_old, there.distance_to(from_old))
				off = view.anchor.y - float(walk.floor_really)
		for note: String in said:
			notes[note] = int(notes.get(note, 0)) + 1
		if first == null:
			never += 1
		var line := "%-18s %4.1f s" % [walk.title, walk.length()]
		if first == null:
			line += "  never put down: %s" % waits
		else:
			line += "  put down at %3.1f s" % put
			if walk.floor_really != null:
				slid.append([most_old * 100.0, most * 100.0])
				line += "  floor out by %5.1f cm, then %5.1f  |  slid %5.1f cm as in 1.35, now %5.1f" % [
					((first as Vector3).y - float(walk.floor_really)) * 100.0, off * 100.0, most_old * 100.0, most * 100.0]
		print(line, "  ", ", ".join(said.keys()))
		view.free()
	print("%d walks, %.0f s in the theatre, %.0f m walked, %d never found a floor" % [_walks.size(), seconds, walked, never])
	print("stops: ", stops, "   walks with a note: ", notes, "   room showing through %d%% of the time" % roundi(100.0 * clear / maxf(seconds, 0.1)))
	for which in 2:
		var all := slid.map(func(pair: Array) -> float: return pair[which])
		all.sort()
		if not all.is_empty():
			print("%s: middle one slid %.1f cm, worst %.1f cm" % [["1.35", "now"][which], all[all.size() / 2], all[-1]])
	quit()


static func _on_floor(eye: Vector3, foot: Vector3, height: float) -> Vector2:
	var line := foot - eye
	var at := eye + line * ((height - eye.y) / line.y)
	return Vector2(at.x, at.z)

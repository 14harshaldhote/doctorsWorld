extends SceneTree
## Works out the shadows of what stands on the player's own floor and saves
## them in assets/shadows (GroundShadow):
##   godot --headless --path . -s res://tools/make_shadows.gd [-- bed,person]
## Run it again when one of these things changes its shape.
##
## A room is lit from everywhere, and most from its ceiling. So the shadow of a
## thing is how much of the room it hides from each point of the floor.

## Metres from one point to the next, and how far a shadow goes.
const STEP := 0.022
const MARGIN := 0.85
const RAYS := 240
## Light that comes back off the thing itself and the floor.
const BOUNCES := 0.08
## How much more of a room's light comes from its ceiling than from its
## walls: 1 is the same from everywhere, like a grey sky.
const FROM_ABOVE := 3.4


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := PackedStringArray()
	for argument in OS.get_cmdline_user_args():
		only = argument.split(",")
	var places := {}
	var path := GroundShadow.FOLDER.path_join("places.json")
	if FileAccess.file_exists(path):
		places = JSON.parse_string(FileAccess.get_file_as_string(path))
	var things := _things()
	await process_frame
	await process_frame
	for what: String in things:
		if not only.is_empty() and not what in only:
			continue
		places[what] = _bake(what, things[what])
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(places, "\t") + "\n")
	file.close()
	quit()


## name -> [the thing, what of it to leave out]
func _things() -> Dictionary:
	var set_of := CubicleSet.new()
	root.add_child(set_of)
	var table := OperatingTable.new()
	root.add_child(table)
	var trolley := InstrumentTrolley.new(Instruments.ALL)
	root.add_child(trolley)
	var seat := InsideRound.seat(Color.WHITE, true)
	root.add_child(seat)
	var stool := InsideRound.seat(Color.WHITE, false)
	root.add_child(stool)
	var lamp := InsideTheatre.standing_lamp()
	root.add_child(lamp)
	var person := AvatarRig.new(CastLooks.config("priya"))
	person.outfit = CastLooks.outfit("priya")
	root.add_child(person)
	var out := {"bed": [set_of.bed, []], "monitor": [set_of.monitor, []], "kit": [set_of.kit, []], "trolley": [trolley, []],
		"seat": [seat, []], "stool": [stool, []], "lamp": [lamp, []], "person": [person, []],
		"table": [table, ["Machine", "Screen", "Drip"] + table.lamps]}
	var machine := table.get_node_or_null("Machine")
	if machine != null:
		out["machine"] = [machine, []]
	return out


func _bake(what: String, thing: Array) -> Array:
	var node := thing[0] as Node3D
	var faces := PackedVector3Array()
	var back := node.global_transform.affine_inverse()
	for found in [node] + node.find_children("*", "MeshInstance3D", true, false):
		var part := found as MeshInstance3D
		if part == null or part.mesh == null or not part.is_visible_in_tree() or _left_out(part, node, thing[1]):
			continue
		var way := back * part.global_transform
		for corner in part.mesh.get_faces():
			faces.append(way * corner)
	var shape := TriangleMesh.new()
	shape.create_from_faces(faces)
	var least := Vector2(INF, INF)
	var most := -least
	for corner in faces:
		least = least.min(Vector2(corner.x, corner.z))
		most = most.max(Vector2(corner.x, corner.z))
	least -= Vector2.ONE * MARGIN
	most += Vector2.ONE * MARGIN
	var across := int(ceilf((most.x - least.x) / STEP))
	var down := int(ceilf((most.y - least.y) / STEP))
	var dark: PackedFloat32Array = []
	dark.resize(across * down)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(row: int) -> void:
		for column in across:
			dark[row * across + column] = _hidden(shape, Vector3(least.x + (column + 0.5) * STEP, 0.001, least.y + (row + 0.5) * STEP), row * 7919 + column)
	, down))
	var picture := Image.create(across, down, false, Image.FORMAT_LA8)
	if what == "person":
		# They shift their feet, and the shadow doesn't.
		for time in 3:
			dark = _softer(dark, across, down)
	for row in down:
		for column in across:
			# A little softer than the rays leave it.
			var sum := 0.0
			var weight := 0.0
			for near_row in range(maxi(0, row - 1), mini(down, row + 2)):
				for near_column in range(maxi(0, column - 1), mini(across, column + 2)):
					var share := 1.0 if near_row == row and near_column == column else 0.5 if near_row == row or near_column == column else 0.25
					sum += dark[near_row * across + near_column] * share
					weight += share
			var lit := 1.0 - sum / weight * (1.0 - BOUNCES)
			# Nothing left of it at the edge of the picture, with no corners.
			var place := Vector2((column + 0.5) * STEP, (row + 0.5) * STEP) - (most - least) / 2.0
			var beyond := (place.abs() - (most - least) / 2.0 + Vector2.ONE * MARGIN).max(Vector2.ZERO).length()
			var shade := (1.0 - pow(lit, 1.0 / 2.0)) * (1.0 - smoothstep(MARGIN * 0.3, MARGIN * 0.96, beyond))
			picture.set_pixel(column, row, Color(1, 1, 1, shade))
	picture.save_png(GroundShadow.FOLDER.path_join(what + ".png"))
	var middle := (least + most) / 2.0
	print("%s: %d triangles, %d x %d points, %.2f x %.2f m" % [what, faces.size() / 3, across, down, across * STEP, down * STEP])
	return [snappedf(least.x + across * STEP / 2.0, 0.001), snappedf(least.y + down * STEP / 2.0, 0.001), snappedf(across * STEP, 0.001), snappedf(down * STEP, 0.001)]


func _softer(dark: PackedFloat32Array, across: int, down: int) -> PackedFloat32Array:
	var out := dark.duplicate()
	for row in range(1, down - 1):
		for column in range(1, across - 1):
			var sum := 0.0
			for step: int in [-1, 0, 1]:
				for aside: int in [-1, 0, 1]:
					sum += dark[(row + step) * across + column + aside]
			out[row * across + column] = sum / 9.0
	return out


func _left_out(part: Node, node: Node, out: Array) -> bool:
	var one := part
	while one != null and one != node.get_parent():
		if one in out or str(one.name) in out or str(one.name).contains("Shadow") or one.name == "Under":
			return true
		one = one.get_parent()
	return false


## The share of the room this point of the floor can't see, more for what is
## overhead than for what is low.
func _hidden(shape: TriangleMesh, at: Vector3, seed_of: int) -> float:
	var turned := fposmod(seed_of * 0.754877666, 1.0)
	var blocked := 0
	for ray in RAYS:
		var steep := pow(1.0 - (ray + 0.5) / RAYS, 1.0 / (FROM_ABOVE + 1.0))
		var angle := TAU * fposmod(ray * 0.618033989 + turned, 1.0)
		var out := sqrt(1.0 - steep * steep)
		if not shape.intersect_ray(at, Vector3(cos(angle) * out, steep, sin(angle) * out)).is_empty():
			blocked += 1
	return float(blocked) / RAYS

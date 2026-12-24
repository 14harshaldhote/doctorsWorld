class_name SurgeryPhysics
extends Node3D
## What makes an operation feel physical (physics part 3), drawn over the
## OperatingTable: skin that dents under the scalpel and the needle and
## wobbles back (TissueSheet), blood, pus or bile that pools in the wound,
## runs to the low side and is pulled up by the suction tip (FluidPool),
## the thread of a stitch you pull tight (SutureThread), and parts inside
## that give a little when tapped. Everything is plain code in fixed steps,
## so every phone plays the same operation.
##
## It lives in the table's own space, so skin positions go through
## OperatingTable.skin_local.

const SCALE := OperatingTable.SCALE
const SKIN := OperatingTable.SKIN
const IODINE := OperatingTable.IODINE
const SKIN_TONE := OperatingTable.SKIN_TONE
## Soft patches where the iodine is thinner: [centre, radius in cm].
const PATCHES := [[Vector2(6.0, 4.5), 2.5], [Vector2(4.2, 10.4), 1.75], [Vector2(17.6, 3.6), 1.5]]
## Where the fluid's surface sits above the skin, and how much a centimetre
## of fluid raises it (metres).
const POOL_LIFT := 0.006
const POOL_RISE := 0.02
const FLUIDS := {"blood": Color("#9E1B1B"), "pus": Color("#E3D69A"), "bile": Color("#7C8A2C")}
## Which complication pools what, how much to start with (cm deep on
## average), how fast its source runs (share of the start a second) and
## whether the team mops what's left once it's dealt with.
const POOLS := {"bleeding": ["blood", 0.12, 0.35], "burst": ["pus", 0.24, 0.12], "bile": ["bile", 0.2, 0.1]}
## How long a tap dents the skin, and how long a part jiggles.
const TAP_PRESS := 0.12
const JIGGLE_TIME := 0.6

var table: OperatingTable
var sheet := TissueSheet.new(OperatingTable.SKIN)
var pool: FluidPool
var pool_for := ""
var thread: SutureThread
## A finger holding the suction in the wound (a skin spot), or null.
var finger: Variant = null
var _skin: MeshInstance3D
var _skin_mesh := ArrayMesh.new()
var _colours := PackedColorArray()
var _indices := PackedInt32Array()
var _pool_node: MeshInstance3D
var _pool_mesh := ArrayMesh.new()
var _pool_indices := PackedInt32Array()
var _thread_parts: Array[MeshInstance3D] = []
var _tap_left := 0.0
var _tap_spot := Vector2.ZERO
var _seen_taps := 0
var _jiggles := {}
var _drawn_rest := false


func _init(on_table: OperatingTable = null) -> void:
	table = on_table
	name = "SurgeryPhysics"


func build() -> void:
	_skin = MeshInstance3D.new()
	_skin.name = "Skin"
	_skin.mesh = _skin_mesh
	_skin.material_override = Tissue.wet(Color.WHITE, 0.62)
	add_child(_skin)
	_colours.resize(TissueSheet.COLUMNS * TissueSheet.ROWS)
	for row in TissueSheet.ROWS:
		for column in TissueSheet.COLUMNS:
			var spot := sheet.point(column, row)
			var colour := IODINE
			for patch: Array in PATCHES:
				var near := 1.0 - smoothstep(0.0, float(patch[1]), spot.distance_to(patch[0] as Vector2))
				colour = colour.lerp(SKIN_TONE.lerp(IODINE, 0.6), near)
			_colours[row * TissueSheet.COLUMNS + column] = _painted(spot, colour)
	for row in TissueSheet.ROWS - 1:
		for column in TissueSheet.COLUMNS - 1:
			var a := row * TissueSheet.COLUMNS + column
			_indices.append_array([a, a + 1, a + TissueSheet.COLUMNS, a + 1, a + TissueSheet.COLUMNS + 1, a + TissueSheet.COLUMNS])
	_draw_skin()
	_pool_node = MeshInstance3D.new()
	_pool_node.name = "Pool"
	_pool_node.mesh = _pool_mesh
	_pool_node.visible = false
	add_child(_pool_node)
	for row in FluidPool.ROWS - 1:
		for column in FluidPool.COLUMNS - 1:
			var a := row * FluidPool.COLUMNS + column
			_pool_indices.append_array([a, a + 1, a + FluidPool.COLUMNS, a + 1, a + FluidPool.COLUMNS + 1, a + FluidPool.COLUMNS])
	for index in SutureThread.POINTS - 1:
		var part := LowPoly.box(Vector3(0.0022, 0.0022, 1.0), OperatingTable.SUTURE)
		part.name = "Thread%d" % index
		part.visible = false
		add_child(part)
		_thread_parts.append(part)


## Skin that was painted by hand: iodine in broad strokes, thinner where the
## brush ran dry, and the shade of the drapes along the edge.
static func _painted(spot: Vector2, colour: Color) -> Color:
	var stroke := sin(spot.y * 2.1 + sin(spot.x * 0.35) * 1.6) * 0.5 + sin(spot.y * 5.3 + spot.x * 0.4) * 0.22
	colour = colour.lerp(SKIN_TONE, clampf(0.1 + stroke * 0.2, 0.0, 0.3))
	var edge := minf(minf(spot.x, SKIN.x - spot.x), minf(spot.y, SKIN.y - spot.y))
	# The body rounds away from the light towards the far side.
	return colour.darkened(0.3 * (1.0 - smoothstep(0.0, 1.8, edge)) + 0.07 * (1.0 - smoothstep(0.0, SKIN.y, spot.y)))


## A new operation: flat skin, no pool, no thread.
func reset() -> void:
	sheet = TissueSheet.new(SKIN)
	pool = null
	pool_for = ""
	thread = null
	finger = null
	_seen_taps = 0
	_jiggles.clear()
	if _pool_node != null:
		_pool_node.visible = false
	for part in _thread_parts:
		part.visible = false
	_drawn_rest = false
	if _skin != null:
		_draw_skin()


## Every frame, after the table has shown the operation. tip is where the
## working tip is on the skin now, wound_centre and wound_size where the
## wound is (for the pool), along the cut's direction.
func follow(op: OperationTask, delta: float, tip: Vector2, wound_centre: Vector2, wound_size: Vector2, along: float) -> void:
	_press_skin(op, delta, tip)
	sheet.tick(delta)
	if not sheet.at_rest() or not _drawn_rest:
		_drawn_rest = sheet.at_rest()
		_draw_skin()
	_show_pool(op, delta, tip, wound_centre, wound_size, along)
	_show_thread(op, delta, tip)
	_show_jiggles(op, delta)


# --- Skin ---------------------------------------------------------------------

func _press_skin(op: OperationTask, delta: float, tip: Vector2) -> void:
	if op.tracing:
		sheet.press(tip, 0.85)
	if not op.pull.is_empty():
		sheet.press(op.pull["spot"] as Vector2, 0.35 + 0.4 * clampf(float(op.pull["tension"]), 0.0, 1.0))
	if op.taps != _seen_taps:
		_seen_taps = op.taps
		_tap_left = TAP_PRESS
		_tap_spot = op.targets.get(op.last_tap, tip)
		_jiggle(op.last_tap)
	if _tap_left > 0.0:
		_tap_left -= delta
		sheet.press(_tap_spot, 0.6)


func _draw_skin() -> void:
	var count := TissueSheet.COLUMNS * TissueSheet.ROWS
	var points := PackedVector3Array()
	points.resize(count)
	var normals := PackedVector3Array()
	normals.resize(count)
	var colours := _colours.duplicate()
	for row in TissueSheet.ROWS:
		for column in TissueSheet.COLUMNS:
			var index := row * TissueSheet.COLUMNS + column
			var sunk := sheet.depth[index]
			points[index] = OperatingTable.skin_local(sheet.point(column, row), 0.001 - sunk * SCALE)
			# Pressed skin blanches at the rim and darkens in the dip, so the
			# dent reads from above.
			if sunk > 0.01:
				colours[index] = colours[index].darkened(clampf(sunk / TissueSheet.MOST, 0.0, 1.0) * 0.35)
			elif sunk < -0.01:
				colours[index] = colours[index].lightened(clampf(-sunk / TissueSheet.MOST, 0.0, 1.0) * 0.3)
	var cell := Vector2(SKIN.x / (TissueSheet.COLUMNS - 1), SKIN.y / (TissueSheet.ROWS - 1)) * SCALE
	for row in TissueSheet.ROWS:
		for column in TissueSheet.COLUMNS:
			var index := row * TissueSheet.COLUMNS + column
			var left := points[index - 1].y if column > 0 else points[index].y
			var right := points[index + 1].y if column < TissueSheet.COLUMNS - 1 else points[index].y
			var near := points[index - TissueSheet.COLUMNS].y if row > 0 else points[index].y
			var far := points[index + TissueSheet.COLUMNS].y if row < TissueSheet.ROWS - 1 else points[index].y
			normals[index] = Vector3(-(right - left) / (2.0 * cell.x), 1.0, -(far - near) / (2.0 * cell.y)).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = _indices
	_skin_mesh.clear_surfaces()
	_skin_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


# --- The pool -----------------------------------------------------------------

func _show_pool(op: OperationTask, delta: float, tip: Vector2, centre: Vector2, size: Vector2, along: float) -> void:
	var wanted := ""
	if POOLS.has(op.active_complication):
		wanted = op.active_complication
	if not wanted.is_empty() and wanted != pool_for:
		var spec: Array = POOLS[wanted]
		pool = FluidPool.new(centre, size, along, str(spec[0]))
		pool.fill(float(spec[1]))
		pool_for = wanted
		var from := centre
		if wanted == "bleeding":
			from = op.targets.get("bleeder", centre)
		pool.source(from, pool.full * float(spec[2]))
	if pool == null:
		_pool_node.visible = false
		return
	if wanted.is_empty():
		# Dealt with (or the operation moved on): the team mops up.
		pool.stop_sources()
		pool.mop(delta)
		if pool.volume() <= pool.full * 0.01:
			pool = null
			pool_for = ""
			_pool_node.visible = false
			return
	else:
		# The source never fills it past where it would spill.
		if pool.share() > 1.3:
			pool.stop_sources()
		elif pool.share() < 1.0 and pool_for != "" and _sources_stopped():
			var spec: Array = POOLS[pool_for]
			pool.source(op.targets.get("bleeder", centre) if pool_for == "bleeding" else centre, pool.full * float(spec[2]))
		if op.holding and op.in_hand == "suction":
			var at: Vector2 = finger if finger != null else pool.deepest()
			pool.suck(at, op.hold_rate / maxf(0.5, op.hold_needed()) * 1.15)
	pool.tick(delta)
	_draw_pool()


func _sources_stopped() -> bool:
	return pool != null and pool._sources.is_empty()


func _draw_pool() -> void:
	var count := FluidPool.COLUMNS * FluidPool.ROWS
	var points := PackedVector3Array()
	points.resize(count)
	var wet := false
	for row in FluidPool.ROWS:
		for column in FluidPool.COLUMNS:
			var index := row * FluidPool.COLUMNS + column
			var depth := pool.level[index] if pool.inside[index] == 1 else 0.0
			var lift := POOL_LIFT + depth * POOL_RISE if depth > FluidPool.DRY else -0.002
			wet = wet or depth > FluidPool.DRY
			points[index] = OperatingTable.skin_local(pool.cell_spot(column, row), lift)
	_pool_node.visible = wet
	if not wet:
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = _pool_normals(points)
	arrays[Mesh.ARRAY_INDEX] = _pool_indices
	_pool_mesh.clear_surfaces()
	_pool_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_pool_node.material_override = _fluid_material(pool.kind)


## Which way its surface faces everywhere, so that the lamp shines on it.
static func _pool_normals(points: PackedVector3Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for row in FluidPool.ROWS:
		for column in FluidPool.COLUMNS:
			var index := row * FluidPool.COLUMNS + column
			var along := points[row * FluidPool.COLUMNS + mini(column + 1, FluidPool.COLUMNS - 1)] - points[row * FluidPool.COLUMNS + maxi(column - 1, 0)]
			var across := points[mini(row + 1, FluidPool.ROWS - 1) * FluidPool.COLUMNS + column] - points[maxi(row - 1, 0) * FluidPool.COLUMNS + column]
			var way := along.cross(across).normalized()
			normals[index] = way if way.y > 0.0 else -way
	return normals


static func _fluid_material(kind: String) -> StandardMaterial3D:
	var made := LowPoly.material(FLUIDS.get(kind, FLUIDS["blood"]), 0.18)
	return made


# --- The thread ---------------------------------------------------------------

func _show_thread(op: OperationTask, delta: float, tip: Vector2) -> void:
	if op.pull.is_empty():
		thread = null
		for part in _thread_parts:
			part.visible = false
		return
	var tension := float(op.pull["tension"])
	var from := OperatingTable.skin_local(op.pull["spot"] as Vector2, 0.004)
	var to := OperatingTable.skin_local(tip, 0.01 + 0.012 * clampf(tension, 0.0, 1.5))
	if thread == null:
		thread = SutureThread.new(from, from, OperationTask.PULL_FULL * SCALE * 1.05)
		thread.floor_y = OperatingTable.skin_local(Vector2.ZERO, 0.002).y
	thread.tick(delta, from, to)
	for index in _thread_parts.size():
		var a := thread.points[index]
		var b := thread.points[index + 1]
		var part := _thread_parts[index]
		var gap := b - a
		var far := gap.length()
		part.visible = far > 0.0001
		if not part.visible:
			continue
		var forward := gap / far
		var up := Vector3.UP if absf(forward.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
		var side := up.cross(forward).normalized()
		# The box is a metre long along z: stretch it to this piece's length.
		part.transform = Transform3D(Basis(side, forward.cross(side), forward * far), (a + b) * 0.5)


# --- Parts that give ------------------------------------------------------------

func _jiggle(which: String) -> void:
	var node: Node3D = null
	if table != null:
		node = table.part_for(which)
	if node != null:
		_jiggles[node] = {"t": 0.0, "base": node.scale, "set": node.scale}


func _show_jiggles(_op: OperationTask, delta: float) -> void:
	for node: Node3D in _jiggles.keys():
		if not is_instance_valid(node):
			_jiggles.erase(node)
			continue
		var state: Dictionary = _jiggles[node]
		# The table may have scaled it this frame itself (a pulsing vessel).
		if node.scale != state["set"]:
			state["base"] = node.scale
		state["t"] = float(state["t"]) + delta
		var t := float(state["t"])
		if t >= JIGGLE_TIME:
			node.scale = state["base"]
			_jiggles.erase(node)
			continue
		var give := 0.22 * exp(-t * 7.0) * sin(t * 38.0)
		var squash := Vector3(1.0 + give * 0.6, 1.0 - give, 1.0 + give * 0.6)
		node.scale = (state["base"] as Vector3) * squash
		state["set"] = node.scale

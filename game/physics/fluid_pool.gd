class_name FluidPool
extends RefCounted
## Pooled blood, pus or bile in an open wound (physics part 3): a small grid
## of cells inside the wound's oval, each holding some depth of fluid that
## flows downhill into its neighbours, so it collects in the deepest part
## and creeps back when you stop. A bleeding source keeps adding to it; the
## suction tip pulls up what is near it, faster where it is deep. Plain code
## in fixed steps; OperatingTable draws the surface from it.
##
## Positions are skin centimetres; depths are centimetres of fluid.

const STEP := 1.0 / 60.0
const COLUMNS := 12
const ROWS := 8
## How readily fluid moves to a lower neighbour each step (0..0.25).
const FLOW := 0.2
## How deep the wound's floor dips towards its middle and its low spot (cm).
const BOWL := 0.35
## The suction tip's reach (cm).
const REACH := 1.6
## Below this much fluid, a cell counts as dry.
const DRY := 0.015

var kind := "blood"
var centre := Vector2.ZERO
var radii := Vector2(3.0, 1.8)
var angle := 0.0
## Where the floor is lowest, in the oval's own units (-1..1).
var low := Vector2(0.35, 0.2)
var level := PackedFloat32Array()
var floor_depth := PackedFloat32Array()
var inside := PackedByteArray()
var full := 1.0
var _sources: Array = []
var _tip := Vector2.ZERO
var _sucking := 0.0
var _left := 0.0
## Fluid pulled up so far (cm of depth summed over cells), for the tests.
var pulled := 0.0


func _init(at: Vector2 = Vector2.ZERO, half: Vector2 = Vector2(3.0, 1.8), turn: float = 0.0, what: String = "blood") -> void:
	centre = at
	radii = half
	angle = turn
	kind = what
	level.resize(COLUMNS * ROWS)
	floor_depth.resize(COLUMNS * ROWS)
	inside.resize(COLUMNS * ROWS)
	for row in ROWS:
		for column in COLUMNS:
			var index := row * COLUMNS + column
			var unit := _unit(column, row)
			inside[index] = 1 if unit.length() <= 1.0 else 0
			floor_depth[index] = BOWL * (0.6 * (1.0 - clampf(unit.length(), 0.0, 1.0))
				+ 0.4 * (1.0 - clampf(unit.distance_to(low) / 1.2, 0.0, 1.0)))


## Spreads this much fluid (cm of depth per wet cell, on average) over the
## wound at once, then lets it settle into the low places.
func fill(average: float) -> void:
	var cells := _inside_count()
	for index in level.size():
		level[index] = average if inside[index] == 1 else 0.0
	full = maxf(average * cells, 0.001)
	var keep := _sources
	_sources = []
	for settle in 90:
		_step()
	_sources = keep


## A bleeding point or a burst adding fluid at a spot, so much a second.
func source(spot: Vector2, per_second: float) -> void:
	_sources.append([spot, per_second])


func stop_sources() -> void:
	_sources.clear()


## The suction tip at a spot this frame, pulling up to share of the full
## pool a second. It can only take what is within its reach, so held over a
## dry patch it waits for the fluid to run to it.
func suck(spot: Vector2, share_per_second: float) -> void:
	_tip = spot
	_sucking = maxf(0.0, share_per_second)


func tick(delta: float) -> void:
	_left += minf(delta, 0.1)
	while _left >= STEP:
		_left -= STEP
		_step()
	_sucking = 0.0


func _step() -> void:
	for source_: Array in _sources:
		var index := _cell_at(source_[0] as Vector2)
		if index >= 0:
			level[index] += float(source_[1]) * STEP
	# Flow to lower neighbours: the surface is the floor (deeper is lower)
	# less the fluid on it.
	var change := PackedFloat32Array()
	change.resize(level.size())
	for row in ROWS:
		for column in COLUMNS:
			var index := row * COLUMNS + column
			if inside[index] == 0 or level[index] <= 0.0:
				continue
			var height := -floor_depth[index] + level[index]
			for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var c := column + offset.x
				var r := row + offset.y
				if c < 0 or r < 0 or c >= COLUMNS or r >= ROWS:
					continue
				var other := r * COLUMNS + c
				if inside[other] == 0:
					continue
				var drop := height - (-floor_depth[other] + level[other])
				if drop > 0.0:
					var moved := minf(drop * FLOW * 0.5, level[index] * 0.25)
					change[index] -= moved
					change[other] += moved
	for index in level.size():
		level[index] = maxf(0.0, level[index] + change[index])
	if _sucking > 0.0:
		var want := full * _sucking * STEP
		var weights := PackedFloat32Array()
		weights.resize(level.size())
		var total := 0.0
		for row in ROWS:
			for column in COLUMNS:
				var index := row * COLUMNS + column
				if inside[index] == 0 or level[index] <= 0.0:
					continue
				var gap := cell_spot(column, row).distance_to(_tip)
				if gap < REACH:
					weights[index] = level[index] * (1.0 - gap / REACH)
					total += weights[index]
		if total > 0.0:
			for index in level.size():
				if weights[index] > 0.0:
					var take := minf(level[index], want * weights[index] / total)
					level[index] -= take
					pulled += take


## Drains everything fast (the team mopping up once it's dealt with).
func mop(delta: float, share_per_second: float = 1.5) -> void:
	var keep := 1.0 - clampf(share_per_second * delta, 0.0, 1.0)
	for index in level.size():
		level[index] = level[index] * keep if level[index] > DRY else 0.0


## All the fluid left (cm of depth summed over the cells).
func volume() -> float:
	var total := 0.0
	for index in level.size():
		total += level[index]
	return total


## How much is left compared with when it was filled (can pass 1 while a
## source keeps adding).
func share() -> float:
	return volume() / full


## How deep the fluid is at a spot (cm), 0 outside the wound.
func level_at(spot: Vector2) -> float:
	var index := _cell_at(spot)
	return level[index] if index >= 0 else 0.0


## Where the most fluid is (for the hold button, which puts the tip there).
func deepest() -> Vector2:
	var best := -1
	for index in level.size():
		if inside[index] == 1 and (best < 0 or level[index] > level[best]):
			best = index
	if best < 0:
		return centre
	return cell_spot(best % COLUMNS, best / COLUMNS)


## How much of a pull at spot would find fluid (0 dry .. 1 deep), so suction
## held where it's deep clears it faster.
func wetness_at(spot: Vector2) -> float:
	var near := 0.0
	var count := 0
	for row in ROWS:
		for column in COLUMNS:
			var index := row * COLUMNS + column
			if inside[index] == 1 and cell_spot(column, row).distance_to(spot) < REACH:
				near += level[index]
				count += 1
	if count == 0:
		return 0.0
	var mean_full := full / maxf(1.0, float(_inside_count()))
	return clampf(near / count / maxf(mean_full, 0.001), 0.0, 1.5)


func is_inside(spot: Vector2) -> bool:
	return _cell_at(spot) >= 0


## The middle of a cell as a skin position.
func cell_spot(column: int, row: int) -> Vector2:
	var unit := _unit(column, row)
	var local := Vector2(unit.x * radii.x, unit.y * radii.y)
	return centre + local.rotated(angle)


func _unit(column: int, row: int) -> Vector2:
	return Vector2((column + 0.5) / COLUMNS * 2.0 - 1.0, (row + 0.5) / ROWS * 2.0 - 1.0)


func _cell_at(spot: Vector2) -> int:
	var local := (spot - centre).rotated(-angle)
	var unit := Vector2(local.x / radii.x, local.y / radii.y)
	if unit.length() > 1.0:
		return -1
	var column := clampi(int((unit.x + 1.0) * 0.5 * COLUMNS), 0, COLUMNS - 1)
	var row := clampi(int((unit.y + 1.0) * 0.5 * ROWS), 0, ROWS - 1)
	var index := row * COLUMNS + column
	return index if inside[index] == 1 else -1


func _inside_count() -> int:
	var count := 0
	for index in inside.size():
		count += inside[index]
	return count

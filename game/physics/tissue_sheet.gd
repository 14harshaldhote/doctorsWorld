class_name TissueSheet
extends RefCounted
## Skin that gives (physics part 3): a grid of points over the operating
## window, each on a spring back to rest and tied to its neighbours, so a
## scalpel or a needle pressing in makes a soft dent that spreads a little
## and wobbles back when the tool lifts. Plain code in fixed steps, the
## same on every phone; OperatingTable draws the skin from it.
##
## Positions are skin centimetres (OperationTask.SKIN); depth is how far a
## point has sunk, in centimetres, positive into the body.

const STEP := 1.0 / 60.0
## Grid points across the window (x along the body, y across it).
const COLUMNS := 21
const ROWS := 15
## Spring back to rest, pull towards neighbours, and how fast a wobble dies.
const STIFF := 260.0
const SHARE := 900.0
const DAMP := 14.0
## The deepest any tool can push (cm), and how wide its dent is.
const MOST := 0.55
const RADIUS := 1.3

var size := Vector2(20.0, 14.0)
var depth := PackedFloat32Array()
var speed := PackedFloat32Array()
## Tools pressing now: [spot, how hard 0..1] pairs, set each frame.
var _presses: Array = []
var _left := 0.0
var _resting := true


func _init(window: Vector2 = Vector2(20.0, 14.0)) -> void:
	size = window
	depth.resize(COLUMNS * ROWS)
	speed.resize(COLUMNS * ROWS)


## A tool pressing at spot this frame (call every frame it stays down).
func press(spot: Vector2, how_hard: float) -> void:
	if how_hard <= 0.0:
		return
	_presses.append([spot, clampf(how_hard, 0.0, 1.0)])
	_resting = false


## True while nothing presses and every point is back at rest (nothing to
## draw again).
func at_rest() -> bool:
	return _resting


func tick(delta: float) -> void:
	if _resting:
		return
	_left += minf(delta, 0.1)
	while _left >= STEP:
		_left -= STEP
		_step()
	_presses.clear()


func _step() -> void:
	var cell := Vector2(size.x / (COLUMNS - 1), size.y / (ROWS - 1))
	var moving := 0.0
	var next := depth.duplicate()
	for row in ROWS:
		for column in COLUMNS:
			var index := row * COLUMNS + column
			# The edges are held by the drapes.
			if row == 0 or column == 0 or row == ROWS - 1 or column == COLUMNS - 1:
				next[index] = 0.0
				speed[index] = 0.0
				continue
			var here := depth[index]
			var around := (depth[index - 1] + depth[index + 1] + depth[index - COLUMNS] + depth[index + COLUMNS]) * 0.25
			var force := -STIFF * here + SHARE * (around - here) - DAMP * speed[index]
			speed[index] += force * STEP
			var sunk := here + speed[index] * STEP
			# A tool holds the skin down where it presses.
			var spot := Vector2(column * cell.x, row * cell.y)
			for press: Array in _presses:
				var gap := spot.distance_to(press[0] as Vector2)
				if gap < RADIUS:
					var want := MOST * float(press[1]) * (1.0 - smoothstep(0.0, RADIUS, gap))
					if sunk < want:
						sunk = want
						speed[index] = maxf(speed[index], 0.0)
			next[index] = clampf(sunk, -MOST * 0.5, MOST * 1.2)
			moving = maxf(moving, absf(next[index]) + absf(speed[index]) * 0.05)
	depth = next
	if _presses.is_empty() and moving < 0.002:
		depth.fill(0.0)
		speed.fill(0.0)
		_resting = true


## How far the skin has sunk at a spot (cm), smoothly between grid points.
func depth_at(spot: Vector2) -> float:
	var cell := Vector2(size.x / (COLUMNS - 1), size.y / (ROWS - 1))
	var x := clampf(spot.x / cell.x, 0.0, COLUMNS - 1.001)
	var y := clampf(spot.y / cell.y, 0.0, ROWS - 1.001)
	var column := int(x)
	var row := int(y)
	var fx := x - column
	var fy := y - row
	var a := depth[row * COLUMNS + column]
	var b := depth[row * COLUMNS + column + 1]
	var c := depth[(row + 1) * COLUMNS + column]
	var d := depth[(row + 1) * COLUMNS + column + 1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


## The grid point at (column, row) as a skin position.
func point(column: int, row: int) -> Vector2:
	return Vector2(column * size.x / (COLUMNS - 1), row * size.y / (ROWS - 1))

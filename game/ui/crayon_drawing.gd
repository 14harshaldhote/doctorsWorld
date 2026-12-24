class_name CrayonDrawing
extends Control
## What a six-year-old sent with his letter: a sheet of paper, wax crayons and
## a robot. Drawn in code, stroke by stroke, a little beside where he meant.

const PAPER := Color("#FBF6E9")
const BLUE := Color("#2F6FC0")
const RED := Color("#D8432F")
const GREEN := Color("#3B9A4B")
const YELLOW := Color("#F0B323")
const BLACK := Color("#33302E")
const GREY := Color("#8C939A")
## What each sheet says, in the words he used.
const WORDS := {
	"battery": ["THIS", "IS YOU.", "YOU FOUND", "THE BATERY."],
	"xray": ["THIS IS", "MY XRAY.", "IT IS", "VERY BIG."],
}
const LAST := {"battery": "I AM NOT ALOWED REMOTES NOW.", "xray": "I AM FAMUS IN CLASS."}

var kind := "battery"
var _chance: SeededRandom


static func make(which: String, sheet: Vector2) -> CrayonDrawing:
	var made := CrayonDrawing.new()
	made.name = "Drawing"
	made.kind = which if which in WORDS else "battery"
	made.custom_minimum_size = sheet
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.clip_contents = true
	return made


func _at(x: float, y: float) -> Vector2:
	return Vector2(x, y) * size.y


## One line of wax: several thin ones that don't quite agree.
func _wax(points: Array, colour: Color, thick: float = 0.02) -> void:
	for layer in 5:
		var line := PackedVector2Array()
		for index in points.size():
			var point: Vector2 = points[index]
			if index > 0:
				# Nobody of six draws straight.
				var before: Vector2 = points[index - 1]
				line.append(_at((before.x + point.x) / 2.0 + _off(0.006), (before.y + point.y) / 2.0 + _off(0.006)))
			line.append(_at(point.x + _off(thick * 0.32), point.y + _off(thick * 0.32)))
		draw_polyline(line, Color(colour, 0.42), thick * size.y * 0.55, true)


func _off(most: float) -> float:
	return (_chance.next_float() - 0.5) * 2.0 * most


func _round(x: float, y: float, r: float, colour: Color, thick: float = 0.018) -> void:
	var points := []
	for step in 15:
		var turn := TAU * step / 13.0
		points.append(Vector2(x + cos(turn) * r * 1.03, y + sin(turn) * r))
	_wax(points, colour, thick)


func _square(x: float, y: float, w: float, h: float, colour: Color, thick: float = 0.02) -> void:
	_wax([Vector2(x, y), Vector2(x + w, y + 0.006), Vector2(x + w - 0.006, y + h), Vector2(x + 0.004, y + h - 0.004), Vector2(x, y - 0.008)], colour, thick)


## Coloured in, back and forth, over the edge here and there.
func _scribble(x: float, y: float, w: float, h: float, colour: Color, lines: int = 9) -> void:
	var points := []
	for step in lines * 2:
		var down := y + h * step / (lines * 2.0 - 1.0)
		points.append(Vector2(x + (0.0 if step % 2 == 0 else w) + _off(0.012), down))
	_wax(points, colour, 0.03)


func _say(line: String, x: float, y: float, tall: float, colour: Color) -> void:
	var font := UiKit.font("Fredoka-SemiBold")
	var points := int(tall * size.y)
	var across := x * size.y
	for index in line.length():
		var letter := line[index]
		var turn := _off(0.09)
		var up := _off(0.012) * size.y
		for layer in 3:
			draw_set_transform(Vector2(across + _off(0.003) * size.y, y * size.y + up + _off(0.003) * size.y), turn, Vector2.ONE)
			draw_string(font, Vector2.ZERO, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color(colour, 0.62))
		across += font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x * 1.04
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	_chance = SeededRandom.new(6)
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	# Where it was folded to go into the envelope.
	draw_line(Vector2(0, size.y * 0.5), Vector2(size.x, size.y * 0.5), Color(0, 0, 0, 0.05), size.y * 0.008)
	draw_line(Vector2(size.x * 0.5, 0), Vector2(size.x * 0.5, size.y), Color(0, 0, 0, 0.04), size.y * 0.008)
	var wide := size.x / size.y
	# A sun in the corner and grass along the bottom. There always is.
	_round(wide - 0.05, 0.05, 0.10, YELLOW, 0.03)
	for ray in 4:
		var turn := PI * 0.55 + ray * 0.27
		_wax([Vector2(wide - 0.05 + cos(turn) * 0.13, 0.05 + sin(turn) * 0.13), Vector2(wide - 0.05 + cos(turn) * 0.19, 0.05 + sin(turn) * 0.19)], YELLOW, 0.02)
	var grass := []
	for blade in int(wide * 26.0):
		grass.append(Vector2(blade / 25.0, 0.83 if blade % 2 == 0 else 0.785))
	_wax(grass, GREEN, 0.018)
	if kind == "battery":
		_robot(0.10, true)
	else:
		_robot(0.22, false)
		_film()
	var colours := [RED, BLUE, GREEN, Color("#8A4FB0")]
	var lines: Array = WORDS[kind]
	for index in lines.size():
		_say(str(lines[index]), 0.66 if kind == "battery" else 0.72, 0.36 + index * 0.115, 0.092, colours[index])
	_say(str(LAST[kind]), 0.05, 0.94, 0.068, BLACK)


func _robot(x: float, holds_the_battery: bool) -> void:
	# Head with an aerial, eyes that aren't the same size, all its teeth.
	_scribble(x + 0.09, 0.17, 0.20, 0.15, Color(BLUE, 1.0).lightened(0.45), 5)
	_square(x + 0.08, 0.16, 0.22, 0.17, BLUE)
	_wax([Vector2(x + 0.19, 0.16), Vector2(x + 0.18, 0.09)], BLACK, 0.014)
	_round(x + 0.18, 0.07, 0.020, RED, 0.024)
	_round(x + 0.145, 0.215, 0.026, BLACK, 0.014)
	_round(x + 0.235, 0.215, 0.034, BLACK, 0.014)
	_round(x + 0.148, 0.218, 0.006, BLACK, 0.014)
	_round(x + 0.228, 0.222, 0.006, BLACK, 0.014)
	_square(x + 0.125, 0.268, 0.13, 0.036, RED, 0.012)
	for tooth in 4:
		_wax([Vector2(x + 0.15 + tooth * 0.027, 0.268), Vector2(x + 0.15 + tooth * 0.027, 0.304)], RED, 0.009)
	# Body, coloured in, with two buttons; legs and enormous boots.
	_scribble(x + 0.05, 0.38, 0.27, 0.22, Color(BLUE, 1.0).lightened(0.45), 7)
	_square(x + 0.04, 0.365, 0.30, 0.25, BLUE)
	_round(x + 0.10, 0.55, 0.018, YELLOW, 0.02)
	_round(x + 0.16, 0.555, 0.018, RED, 0.02)
	for side: float in [0.11, 0.26]:
		_wax([Vector2(x + side, 0.62), Vector2(x + side + 0.012, 0.66), Vector2(x + side - 0.012, 0.70), Vector2(x + side, 0.74)], GREY, 0.018)
		_square(x + side - 0.055, 0.735, 0.11, 0.055, BLACK, 0.02)
	# The stethoscope, which is how you know it's a doctor.
	_wax([Vector2(x + 0.12, 0.35), Vector2(x + 0.115, 0.43), Vector2(x + 0.17, 0.49), Vector2(x + 0.235, 0.43), Vector2(x + 0.25, 0.35)], BLACK, 0.015)
	_wax([Vector2(x + 0.17, 0.49), Vector2(x + 0.21, 0.53), Vector2(x + 0.25, 0.525)], BLACK, 0.015)
	_round(x + 0.275, 0.53, 0.022, BLACK, 0.017)
	if holds_the_battery:
		_wax([Vector2(x + 0.04, 0.42), Vector2(x - 0.03, 0.50), Vector2(x - 0.035, 0.58)], GREY, 0.02)
		_wax([Vector2(x - 0.065, 0.63), Vector2(x - 0.06, 0.585), Vector2(x - 0.01, 0.585), Vector2(x - 0.005, 0.63)], GREY, 0.018)
		_wax([Vector2(x + 0.34, 0.43), Vector2(x + 0.40, 0.38), Vector2(x + 0.42, 0.30)], GREY, 0.02)
		_wax([Vector2(x + 0.365, 0.21), Vector2(x + 0.37, 0.28), Vector2(x + 0.42, 0.30), Vector2(x + 0.475, 0.275), Vector2(x + 0.475, 0.205)], GREY, 0.018)
		_scribble(x + 0.385, 0.165, 0.07, 0.075, GREY.lightened(0.3), 4)
		_round(x + 0.42, 0.20, 0.047, BLACK, 0.016)
		_wax([Vector2(x + 0.40, 0.20), Vector2(x + 0.44, 0.20)], RED, 0.012)
		_wax([Vector2(x + 0.42, 0.18), Vector2(x + 0.42, 0.22)], RED, 0.012)
		for shine in 3:
			var turn := -PI * 0.75 + shine * PI * 0.25
			_wax([Vector2(x + 0.42 + cos(turn) * 0.065, 0.20 + sin(turn) * 0.065), Vector2(x + 0.42 + cos(turn) * 0.09, 0.20 + sin(turn) * 0.09)], YELLOW, 0.012)
	else:
		_wax([Vector2(x + 0.04, 0.42), Vector2(x - 0.03, 0.44), Vector2(x - 0.06, 0.42)], GREY, 0.02)
		_wax([Vector2(x + 0.34, 0.43), Vector2(x + 0.40, 0.44), Vector2(x + 0.43, 0.42)], GREY, 0.02)


## The film, nearly as big as the robot: ribs, and the round thing.
func _film() -> void:
	draw_colored_polygon(PackedVector2Array([_at(0.165, 0.365), _at(0.645, 0.355), _at(0.655, 0.725), _at(0.16, 0.735)]), Color("#2A2D33"))
	_scribble(0.17, 0.37, 0.47, 0.35, Color("#1D2024"), 12)
	_square(0.16, 0.36, 0.49, 0.37, BLACK, 0.022)
	var chalk := Color("#F3F6F4")
	_wax([Vector2(0.405, 0.40), Vector2(0.40, 0.55), Vector2(0.405, 0.70)], chalk, 0.018)
	for rib in 4:
		var y := 0.46 + rib * 0.062
		_wax([Vector2(0.40, y), Vector2(0.31, y - 0.015), Vector2(0.255, y + 0.028)], chalk, 0.012)
		_wax([Vector2(0.41, y), Vector2(0.50, y - 0.015), Vector2(0.555, y + 0.028)], chalk, 0.012)
	_scribble(0.385, 0.395, 0.045, 0.045, chalk, 4)
	_round(0.407, 0.42, 0.034, chalk, 0.016)
	_wax([Vector2(0.60, 0.40), Vector2(0.47, 0.42)], RED, 0.014)
	_wax([Vector2(0.50, 0.395), Vector2(0.47, 0.42), Vector2(0.505, 0.44)], RED, 0.014)
	# Its claws, holding on.
	for x: float in [0.155, 0.655]:
		_wax([Vector2(x - 0.015, 0.395), Vector2(x + 0.018, 0.405), Vector2(x - 0.012, 0.425), Vector2(x + 0.018, 0.445)], GREY, 0.02)

class_name CardSky
extends Control
## What is behind the words of a title card (1.41.0): the city at that hour,
## and the hospital at the edge of it with somebody's lights still on. Drawn
## once and then only when a window goes dark, so it costs nothing. A card
## that is only somebody's words ("Doctor, he's going off.") stays black:
## there, nothing is scarier than nothing.

## Hour: the sky over the roofs, the sky above it, the roofs.
const SKIES := [[0.0, Color("#0E1D33"), Color("#050A14"), Color("#03070D")], [5.0, Color("#2B3350"), Color("#0A1224"), Color("#060B14")],
	[6.6, Color("#5F4648"), Color("#1A2942"), Color("#0C1521")], [8.5, Color("#2F6271"), Color("#143645"), Color("#0A1D26")],
	[16.5, Color("#30606C"), Color("#143443"), Color("#0A1C25")], [18.6, Color("#613B3A"), Color("#201F38"), Color("#0D121E")],
	[20.0, Color("#23294A"), Color("#090F1F"), Color("#050912")], [24.0, Color("#0E1D33"), Color("#050A14"), Color("#03070D")]]
const LAMP := Color("#F5C567")
const CROSS := Color("#8FE3D0")
## Seconds until another window goes dark, or lights up.
const BLINK := 1.7

var hour := 6.5
var _dice := RandomNumberGenerator.new()
var _wait := 0.0
var _changed := {}


func _init() -> void:
	name = "Sky"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	modulate.a = 0.0
	resized.connect(queue_redraw)


## title: "Day 28 · 19:33" has its own hour, "A year later" is a morning.
func show_for(title: String) -> void:
	visible = not (title.begins_with("“") or title.begins_with("\""))
	hour = hour_in(title)
	_changed.clear()
	_dice.seed = hash(title)
	_wait = BLINK
	queue_redraw()


static func hour_in(title: String) -> float:
	var clock := RegEx.create_from_string("(\\d{1,2}):(\\d{2})").search(title)
	if clock == null:
		return 6.4
	return clampf(clock.get_string(1).to_float() + clock.get_string(2).to_float() / 60.0, 0.0, 24.0)


func show_at(amount: float, delta: float) -> void:
	modulate.a = amount
	if not visible or amount <= 0.0:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = BLINK * _dice.randf_range(0.7, 1.6)
		var which := _dice.randi_range(0, 199)
		_changed[which] = not bool(_changed.get(which, false))
		queue_redraw()


## [over the roofs, above it, the roofs] at an hour.
static func sky_at(at: float) -> Array[Color]:
	for index in SKIES.size() - 1:
		if at <= float(SKIES[index + 1][0]):
			var t := inverse_lerp(float(SKIES[index][0]), float(SKIES[index + 1][0]), at)
			var out: Array[Color] = []
			for part in 3:
				out.append((SKIES[index][part + 1] as Color).lerp(SKIES[index + 1][part + 1], t))
			return out
	return [SKIES[0][1], SKIES[0][2], SKIES[0][3]]


func _draw() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
	var tones := sky_at(hour)
	var dark := clampf(1.0 - tones[0].get_luminance() * 7.0, 0.0, 1.0)
	var low := size.y * 0.8
	_shade(0.0, low, tones[1], tones[1].lerp(tones[0], 0.75))
	_shade(low, size.y, tones[1].lerp(tones[0], 0.75), tones[0])
	# Stars where it is dark enough, more of them higher up.
	for index in 46:
		var at := Vector2(_share(index, 1) * size.x, pow(_share(index, 2), 1.6) * size.y * 0.66)
		draw_circle(at, UiKit.px(0.5 + 0.7 * _share(index, 3)), Color(1, 1, 1, (0.12 + 0.3 * _share(index, 4)) * dark))
	# Two rows of roofs, the far one paler.
	_roofs(0.15, 0.1, tones[2].lerp(tones[0], 0.4), 0.0, 1)
	_roofs(0.09, 0.08, tones[2].lerp(tones[0], 0.12), 0.38, 2)
	_hospital(tones[2], tones[0])
	draw_rect(Rect2(0, size.y - UiKit.px(10), size.x, UiKit.px(10)), tones[2])


func _shade(from: float, to: float, top: Color, under: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, from), Vector2(size.x, from), Vector2(size.x, to), Vector2(0, to)]),
		PackedColorArray([top, top, under, under]))


func _roofs(least: float, more: float, colour: Color, lit: float, row: int) -> void:
	var x := -UiKit.px(10)
	var index := 0
	while x < size.x:
		var wide := UiKit.px(26 + 44 * _share(index, 10 + row))
		var high := size.y * (least + more * _share(index, 20 + row))
		var top := size.y - high
		draw_rect(Rect2(x, top, wide + 1.0, high), colour)
		# A water tank, as every roof here has.
		if _share(index, 30 + row) > 0.55:
			draw_rect(Rect2(x + wide * 0.25, top - UiKit.px(6), UiKit.px(9), UiKit.px(6)), colour)
		if lit > 0.0:
			_windows(Rect2(x + UiKit.px(5), top + UiKit.px(6), wide - UiKit.px(10), high - UiKit.px(12)), UiKit.px(9), lit, 0.2, index * 17)
		x += wide
		index += 1


## Riverside, at the left edge, where no words are.
func _hospital(colour: Color, behind: Color) -> void:
	var wide := UiKit.px(104)
	var high := size.y * 0.36
	var left := UiKit.px(26)
	var top := size.y - high
	var wall := colour.lerp(behind, 0.24)
	draw_rect(Rect2(left, top, wide, high), wall)
	draw_rect(Rect2(left + wide * 0.32, top - UiKit.px(13), wide * 0.36, UiKit.px(13)), wall)
	draw_rect(Rect2(left - UiKit.px(3), top, wide + UiKit.px(6), UiKit.px(3)), wall.lightened(0.08))
	var middle := Vector2(left + wide * 0.5, top - UiKit.px(6.5))
	draw_rect(Rect2(middle - Vector2(UiKit.px(4.5), UiKit.px(1.5)), Vector2(UiKit.px(9), UiKit.px(3))), CROSS)
	draw_rect(Rect2(middle - Vector2(UiKit.px(1.5), UiKit.px(4.5)), Vector2(UiKit.px(3), UiKit.px(9))), CROSS)
	_windows(Rect2(left + UiKit.px(8), top + UiKit.px(11), wide - UiKit.px(14), high - UiKit.px(34)), UiKit.px(13), 0.55, 0.75, 0)
	# The door of casualty never closes.
	draw_rect(Rect2(left + wide * 0.36, size.y - UiKit.px(24), wide * 0.28, UiKit.px(16)), Color(LAMP, 0.7))


func _windows(area: Rect2, step: float, lit: float, strong: float, from: int) -> void:
	var across := int(area.size.x / step)
	var down := int(area.size.y / step)
	for row in down:
		for column in across:
			var which := from + row * across + column
			var on := _share(which, 40) < lit
			if from == 0 and bool(_changed.get(which, false)):
				on = not on
			var at := area.position + Vector2(column, row) * step
			draw_rect(Rect2(at, Vector2(step * 0.55, step * 0.6)), Color(LAMP, strong) if on else Color(1, 1, 1, 0.045 * strong))


## The same "chance" for the same thing every time, 0 to 1.
static func _share(index: int, salt: int) -> float:
	return fposmod(sin(index * 127.1 + salt * 311.7) * 43758.5453, 1.0)

class_name Mark
extends Button
## A small round mark: on a thing in the world, or in a corner of the glass
## (1.40.0). It shows a picture of what it does, and its words only while
## they are news or while the player looks at it, so that the room and the
## people in it stay in view. InsideBar decides whose words are out.

## What a finger needs, and how much of that is drawn, in points.
const ACROSS := 44.0
const DRAWN := 36.0
## Times bigger in the sun.
const IN_THE_SUN := 1.2
## The room for an arrow beside the words, as a share of its height.
const ARROW := 0.36
## How fast the words come out and go in.
const UNFOLDS := 6.5

## The picture on it (UiIcon). "" for words alone.
var kind := "":
	set(value):
		kind = value
		if _icon != null:
			_icon.kind = value
			_icon.visible = not value.is_empty()
			_icon.queue_redraw()
## What it says. New words are news: they come out by themselves.
var words := "":
	set(value):
		if value == words:
			return
		words = value
		fresh = not value.is_empty()
		accessibility_name = value
		_measure()
## Whether its words go in again when nobody looks at it.
var folds := true
## Its words haven't been read out by themselves yet.
var fresh := false
## Its words are out, or on their way out.
var open := false
## The thing is out of view that way: -1 left, 1 right, 0 in view.
var off := 0:
	set(value):
		if value != off:
			off = value
			_measure()
var sunlit := false:
	set(value):
		if value != sunlit:
			sunlit = value
			_measure()
## Dark glass with a pale rim, for what isn't the next thing to do.
var quiet := false:
	set(value):
		quiet = value
		_measure()

var _icon: UiIcon
var _out := 0.0
var _long := 0.0
var _lettered := 0
var _box: StyleBoxFlat


func _init(picture: String = "", says: String = "", dark: bool = false) -> void:
	focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_icon = UiIcon.make("circle", 20)
	_icon.set_anchors_preset(Control.PRESET_TOP_LEFT)
	add_child(_icon)
	quiet = dark
	kind = picture
	words = says
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	pressed.connect(Feel.play.bind("tap" if dark else "confirm", 0.8))


## How long it is with its words out and in, in pixels.
func _measure() -> void:
	if _icon == null:
		return
	_lettered = _letters()
	_long = _gap() * 2.0 + _before() + UiKit.heading_font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _letters()).x + _after()
	_box = UiKit.box(Color(InsideBar.DARK, 0.9) if quiet else UiKit.AMBER, DRAWN / 2.0, Color(UiKit.MINT, 0.6) if quiet else UiKit.AMBER_EDGE,
		0.0, Vector2.ZERO)
	_box.set_corner_radius_all(int(_tall() / 2.0))
	if quiet:
		_box.set_border_width_all(int(UiKit.px(2)))
	else:
		_box.border_width_bottom = int(UiKit.px(3))
	if sunlit:
		_box.shadow_color = UiKit.INK
		_box.shadow_size = int(UiKit.px(3))
	_icon.colour = UiKit.TEXT if quiet else UiKit.AMBER_TEXT
	_lay()


## How much of it is taken before its words, and after them.
func _before() -> float:
	return _tall() * ((0.4 if kind.is_empty() else 0.92) + (ARROW if off < 0 else 0.0))


func _after() -> float:
	return _tall() * (0.4 + (ARROW if off > 0 else 0.0))


func _tall() -> float:
	return UiKit.px(DRAWN) * (IN_THE_SUN if sunlit else 1.0)


func _gap() -> float:
	return (_folded() - _tall()) / 2.0


func _folded() -> float:
	return maxf(UiKit.px(ACROSS), _tall())


func _letters() -> int:
	return UiKit.scaled_text(17 if sunlit else 14)


## How long it is now, without its words, in pixels.
func least() -> float:
	return _folded()


## Moves its words out or in. Called every frame it shows.
func tick(delta: float) -> void:
	if _lettered != _letters():
		# The Text size setting has changed.
		_measure()
	var goal := 1.0 if open or not folds or kind.is_empty() else 0.0
	var before := _out
	_out = goal if GameSettings.current.reduce_motion or delta <= 0.0 else move_toward(_out, goal, delta * UNFOLDS)
	if _out != before:
		_lay()


func _lay() -> void:
	var eased := smoothstep(0.0, 1.0, _out)
	var wide := lerpf(_folded(), maxf(_long, _folded()), eased)
	custom_minimum_size = Vector2(wide, _folded())
	size = custom_minimum_size
	var across := UiKit.px(20) * (IN_THE_SUN if sunlit else 1.0)
	_icon.custom_minimum_size = Vector2.ONE * across
	_icon.size = _icon.custom_minimum_size
	# Off to the left, the arrow comes before the picture.
	var before := _tall() * ARROW * eased if off < 0 else 0.0
	_icon.position = Vector2(_gap() + before + (_tall() - across) / 2.0, (_folded() - across) / 2.0 - (0.0 if quiet else UiKit.px(1)))
	queue_redraw()


## Whether its words can be read now.
func reads() -> bool:
	return visible and _out > 0.9


func _draw() -> void:
	if _box == null:
		return
	var tall := _tall()
	var gap := _gap()
	var on := Rect2(gap, gap, size.x - gap * 2.0, tall)
	var plain := _box.bg_color
	if button_pressed or get_draw_mode() == DRAW_PRESSED:
		_box.bg_color = Color("#1B5A5E") if quiet else plain.darkened(0.1)
	elif is_hovered():
		_box.bg_color = Color("#12454A") if quiet else plain.lightened(0.12)
	draw_style_box(_box, on)
	_box.bg_color = plain
	var ink := UiKit.TEXT if quiet else UiKit.AMBER_TEXT
	if _out > 0.05:
		var font := UiKit.heading_font()
		var from := on.position.x + _before()
		var room := on.end.x - from - _after()
		var letters := _letters()
		var base := on.get_center().y + (font.get_ascent(letters) - font.get_descent(letters)) / 2.0 - (0.0 if quiet else UiKit.px(1))
		if room > letters:
			draw_string(font, Vector2(from, base), words, HORIZONTAL_ALIGNMENT_LEFT, room + 2.0, letters, Color(ink, clampf(_out * 1.6 - 0.6, 0.0, 1.0)))
	if off != 0:
		_arrow(on, ink)


## Which way to turn: inside it with its words out, on its rim without.
func _arrow(on: Rect2, ink: Color) -> void:
	var big := on.size.y * 0.15
	var inside := on.size.y * 0.38
	var at := on.get_center()
	var shown := ink
	if _out > 0.5:
		at.x = on.end.x - inside if off > 0 else on.position.x + inside
	else:
		at.x = on.end.x + big * 0.7 if off > 0 else on.position.x - big * 0.7
		shown = UiKit.MINT if quiet else UiKit.AMBER
	draw_colored_polygon(PackedVector2Array([at + Vector2(big * off, 0), at + Vector2(-big * 0.7 * off, -big), at + Vector2(-big * 0.7 * off, big)]), shown)

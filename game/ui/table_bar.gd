class_name TableBar
extends Control
## The few words and buttons over the model on the table (1.34.0): what to
## do while a table is looked for, "Move it", "Back inside", and the bubble
## with what somebody is thinking when the player leans in.

signal back_pressed
signal move_pressed
signal here_pressed

var back: Button
var move: Button
## Puts the model down where it hangs, while a table is looked for.
var here: Button
var _hint: PanelContainer
var _hint_text: Label
var _bubble: PanelContainer
var _bubble_text: Label
var _hint_time := 0.0


func _init() -> void:
	name = "TableBar"
	UiKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	# Where the hint about walking usually is: the corner buttons keep theirs.
	var column := UiKit.vbox(8)
	column.name = "Column"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.anchor_top = 1.0
	column.anchor_bottom = 1.0
	column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var insets := UiKit.safe_insets()
	column.offset_left = UiKit.px(14) + insets.x
	column.offset_top = -UiKit.px(12) - insets.z
	column.offset_bottom = column.offset_top
	add_child(column)
	_hint = UiKit.panel(Color(7 / 255.0, 32 / 255.0, 37 / 255.0, 0.9), 14, Vector2(14, 9))
	_hint.name = "Hint"
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_hint)
	_hint_text = UiKit.label("", 14, UiKit.TEXT)
	_hint_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_text.custom_minimum_size = Vector2(UiKit.px(280), 0)
	_hint.add_child(_hint_text)
	_hint.visible = false
	var row := UiKit.hbox(8)
	row.name = "Buttons"
	column.add_child(row)
	here = UiKit.primary_button("Start here", 44, 15)
	here.name = "Here"
	here.focus_mode = Control.FOCUS_NONE
	here.pressed.connect(func() -> void: here_pressed.emit())
	here.visible = false
	row.add_child(here)
	back = UiKit.ghost_button("Back inside", 44, 15)
	back.name = "Back"
	back.pressed.connect(func() -> void: back_pressed.emit())
	row.add_child(back)
	move = UiKit.ghost_button("Move it", 44, 15)
	move.name = "Move"
	move.pressed.connect(func() -> void: move_pressed.emit())
	row.add_child(move)
	_bubble = UiKit.panel(Color(1, 1, 1, 0.96), 16, Vector2(12, 8))
	_bubble.name = "Thought"
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble_text = UiKit.label("", 14, UiKit.INK)
	_bubble_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.add_child(_bubble_text)
	_bubble.visible = false
	add_child(_bubble)


## Shows a line for some seconds (0 for as long as it stays true).
func say(text: String, seconds: float = 0.0) -> void:
	if text == _hint_text.text and _hint.visible and seconds <= 0.0:
		return
	_hint_text.text = text
	_hint.visible = not text.is_empty()
	_hint_time = seconds


func saying() -> String:
	return _hint_text.text if _hint.visible else ""


func thinking() -> String:
	return _bubble_text.text if _bubble.visible else ""


## Where the thought is, for tests.
func thought_rect() -> Rect2:
	return _bubble.get_global_rect()


func tick(delta: float) -> void:
	if _hint_time > 0.0:
		_hint_time -= delta
		if _hint_time <= 0.0:
			_hint.visible = false


## A thought over somebody's head ("" for none), kept on the screen and
## below "under" (a message at the top).
func think(text: String, at: Vector2, under: float = 0.0) -> void:
	_bubble.visible = not text.is_empty()
	if text.is_empty():
		return
	if _bubble_text.text != text:
		_bubble_text.text = text
		# As wide as a short thought needs, and no wider than a long one may be.
		var font := _bubble_text.get_theme_font("font")
		var long := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _bubble_text.get_theme_font_size("font_size")).x
		_bubble_text.custom_minimum_size.x = minf(UiKit.px(230), long + 2.0)
		# Its lines are counted at the width it has now, not the last thought's.
		_bubble_text.size.x = _bubble_text.custom_minimum_size.x
		_bubble_text.update_minimum_size()
	_bubble.reset_size()
	var edge := UiKit.px(10)
	var most := size - _bubble.size - Vector2(edge, edge)
	var wanted := at - Vector2(_bubble.size.x / 2.0, _bubble.size.y + UiKit.px(12))
	_bubble.position = Vector2(clampf(wanted.x, edge, maxf(edge, most.x)), clampf(wanted.y, maxf(edge, under), maxf(maxf(edge, under), most.y)))

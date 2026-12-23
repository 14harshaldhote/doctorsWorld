class_name CubicleBar
extends InsideBar
## What is drawn over a patient's bedside (1.37.0): the theatre's signs and
## bubbles (InsideBar), with who is in the bed at the top left, the ways out
## at the top right, and a short list to choose from: what to ask, or who
## to see next.

signal chosen(which: String)
signal leave_pressed
signal other_pressed

const LIST_WIDE := 286.0

var ways: HBoxContainer
var leave: Button
var other: Button
var _who: PanelContainer
var _who_words: VBoxContainer
var _list: VBoxContainer
var _listed := ""
var _squeezed := false


func _init() -> void:
	super()
	name = "CubicleBar"
	signs = ["ask", "listen", "kit", "notes"]


func _ready() -> void:
	super()
	var insets := UiKit.safe_insets()
	_who = UiKit.panel(DARK, 14, Vector2(14, 8))
	_who.name = "Who"
	_who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_who.position = Vector2(UiKit.px(14) + insets.x, UiKit.px(12) + insets.y)
	_who_words = UiKit.vbox(1)
	_who_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_who.add_child(_who_words)
	_who.visible = false
	add_child(_who)
	ways = UiKit.hbox(8)
	ways.name = "Ways"
	ways.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ways.anchor_left = 1.0
	ways.anchor_right = 1.0
	ways.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ways.offset_right = -UiKit.px(14) - insets.x
	ways.offset_top = UiKit.px(12) + insets.y
	add_child(ways)
	other = UiKit.ghost_button("Someone else", 44, 15)
	other.name = "SomeoneElse"
	other.pressed.connect(func() -> void: other_pressed.emit())
	ways.add_child(other)
	leave = UiKit.ghost_button("Step out", 44, 15)
	leave.name = "StepOut"
	leave.pressed.connect(func() -> void: leave_pressed.emit())
	ways.add_child(leave)
	for button: Button in [other, leave]:
		button.focus_mode = Control.FOCUS_NONE
	_list = UiKit.vbox(7)
	_list.name = "List"
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.anchor_left = 1.0
	_list.anchor_right = 1.0
	_list.anchor_top = 1.0
	_list.anchor_bottom = 1.0
	_list.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_list.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_list.offset_right = -UiKit.px(14) - insets.x
	_list.offset_left = _list.offset_right - UiKit.px(LIST_WIDE)
	_list.offset_bottom = -UiKit.px(14) - insets.z
	_list.offset_top = _list.offset_bottom
	_list.visible = false
	add_child(_list)


## Who is in the bed: lines of [words, size, colour]. Nothing hides it.
func who(lines: Array) -> void:
	for child in _who_words.get_children():
		_who_words.remove_child(child)
		child.queue_free()
	_who.visible = not lines.is_empty()
	var most := minf(UiKit.px(LIST_WIDE), size.x * 0.36)
	for index in lines.size():
		var line: Array = lines[index]
		var words := UiKit.kicker(str(line[0]), line[1]) if index == 0 else UiKit.label(str(line[0]), line[1], line[2], UiKit.heavy_font())
		words.add_theme_color_override("font_color", line[2])
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_who_words.add_child(words)
		# No wider than its words, so that it hides as little as it can.
		var long := words.get_theme_font("font").get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, words.get_theme_font_size("font_size")).x
		if long > most:
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words.custom_minimum_size.x = most
	_squeeze(_squeezed)


## The hospital's own messages come first: who is in the bed goes under one,
## and is only a name until it has gone.
func make_way(message: Rect2) -> void:
	var top := UiKit.px(12) + UiKit.safe_insets().y
	var under := message.size.y > 0.0 and message.position.x < _who.get_global_rect().end.x and message.position.y < top + UiKit.px(60)
	if under != _squeezed:
		_squeeze(under)
	_who.position.y = message.end.y + UiKit.px(6) if under else top


func _squeeze(yes: bool) -> void:
	_squeezed = yes
	var count := _who_words.get_child_count()
	for index in count:
		(_who_words.get_child(index) as Control).visible = not yes or index == mini(1, count - 1)
	_who.reset_size()


## A short list to choose from: [[id, words, note, colour of its dot]].
## Nothing hides it.
func choose(title: String, choices: Array) -> void:
	var as_text := title + str(choices)
	if as_text == _listed:
		return
	_listed = as_text
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_list.visible = not title.is_empty()
	if title.is_empty():
		return
	var top := UiKit.panel(DARK, 12, Vector2(12, 7))
	top.name = "Title"
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := UiKit.label(title, 14, Color.WHITE, UiKit.heavy_font())
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(words)
	_list.add_child(top)
	for choice: Array in choices:
		_list.add_child(_choice(choice))
	_list.offset_top = _list.offset_bottom


func _choice(choice: Array) -> Button:
	var made := Button.new()
	made.name = "Pick_" + str(choice[0])
	made.focus_mode = Control.FOCUS_NONE
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var plain := UiKit.box(Color(DARK, 1.0 if sunlit else 0.94), 12, Color.WHITE if sunlit else UiKit.MINT, 2.0, Vector2(12, 8))
	var down := UiKit.box(Color("#1B5A5E"), 12, Color.WHITE, 2.0, Vector2(12, 8))
	for state in ["normal", "focus", "disabled"]:
		made.add_theme_stylebox_override(state, plain)
	for state in ["hover", "pressed", "hover_pressed"]:
		made.add_theme_stylebox_override(state, down)
	var row := UiKit.hbox(9)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = UiKit.px(12)
	row.offset_right = -UiKit.px(12)
	row.offset_top = UiKit.px(8)
	row.offset_bottom = -UiKit.px(8)
	made.add_child(row)
	if choice.size() > 3 and choice[3] is Color:
		var dot := UiKit.panel(choice[3], 7, Vector2.ZERO)
		dot.custom_minimum_size = Vector2.ONE * UiKit.px(13)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(dot)
	var words := UiKit.label(str(choice[1]), 15, Color.WHITE, UiKit.heavy_font())
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	if choice.size() > 2 and not str(choice[2]).is_empty():
		var note := UiKit.label(str(choice[2]), 12, UiKit.AMBER, UiKit.heavy_font())
		note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(note)
	made.custom_minimum_size.y = UiKit.px(44)
	UiKit.fit_height(made, row, 8)
	UiKit.respond_to_press(made)
	made.pressed.connect(func() -> void: chosen.emit(str(choice[0])))
	return made


func choosing() -> bool:
	return _list.visible


## A choice in the list, by its id.
func pick(which: String) -> Button:
	return _list.get_node_or_null("Pick_" + which) as Button


## The parts of it that a finger is meant for.
func touched() -> Array[Rect2]:
	var found: Array[Rect2] = []
	for part: Control in [ways, _list, pad, move, picture]:
		if part.is_visible_in_tree() and part.size.y > 1.0:
			found.append(part.get_global_rect())
	return found


## The parts of the screen that are taken, which nothing hung on a place at
## the bedside may cover.
func taken() -> Array[Rect2]:
	var found: Array[Rect2] = []
	for part: Control in [_who, ways, _list, pad, move, picture]:
		if part.is_visible_in_tree() and part.size.y > 1.0:
			found.append(part.get_global_rect())
	if not saying().is_empty():
		found.append(_hint.get_global_rect())
	return found

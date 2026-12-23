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
## How long the whole card about whoever is in the bed stays after something
## on it is new. After that it is their name.
const CARD_STAYS := 6.0

var ways: HBoxContainer
var leave: Button
## Who else there is, beside the name of whoever is in the bed.
var other: Mark
var _who: PanelContainer
var _who_words: VBoxContainer
var _list: VBoxContainer
var _listed := ""
var _squeezed := false
## How long the whole card has been there, and what it says, without the time.
var _card_for := 0.0
var _card := ""


func _init() -> void:
	super()
	name = "CubicleBar"
	signs = ["ask", "listen", "kit", "notes"]
	folding = true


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
	other = Mark.new("team", "Someone else", true)
	other.name = "SomeoneElse"
	other.pressed.connect(func() -> void: other_pressed.emit())
	other.visible = false
	add_child(other)
	leave = UiKit.ghost_button("Step out", 44, 15)
	leave.name = "StepOut"
	leave.pressed.connect(func() -> void: leave_pressed.emit())
	ways.add_child(leave)
	leave.focus_mode = Control.FOCUS_NONE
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


func marks() -> Array[Mark]:
	var out := super()
	if other != null:
		out.append(other)
	return out


func tick(delta: float) -> void:
	super(delta)
	if _who.visible:
		_card_for += delta


## Who is in the bed: lines of [words, size, colour], the first with the time
## in it. Nothing hides it. It is only their name once it has been read.
func who(lines: Array) -> void:
	var says := str(lines.slice(1)) + (str(lines[0][2]) if not lines.is_empty() else "")
	if says != _card:
		_card = says
		_card_for = 0.0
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
	if not lines.is_empty():
		# How urgent they are stays when the words have gone.
		var card := UiKit.box(DARK, 14, Color.TRANSPARENT, 0.0, Vector2(14, 8))
		card.border_color = lines[0][2]
		card.border_width_left = int(UiKit.px(5))
		_who.add_theme_stylebox_override("panel", card)
	_squeeze(_squeezed)


## Whoever is in the bed is only a name while there is a message to read, and
## once the card about them has been read.
func fold(message: bool) -> void:
	var small := message or _card_for >= CARD_STAYS and _who_words.get_child_count() > 1
	if small != _squeezed:
		_squeeze(small)


## The hospital's own messages come first: who is in the bed goes under one,
## and is only a name until it has gone.
func make_way(message: Rect2) -> void:
	var top := UiKit.px(12) + UiKit.safe_insets().y
	var under := message.size.y > 0.0 and message.position.x < _who.get_global_rect().end.x and message.position.y < top + UiKit.px(60)
	fold(message.size.y > 0.0)
	_who.position.y = message.end.y + UiKit.px(6) if under else top
	other.position = Vector2(_who.position.x + _who.size.x + UiKit.px(4), _who.position.y + minf(_who.size.y, other.size.y) / 2.0 - other.size.y / 2.0)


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


func _lists() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _list.visible:
		out.append(_list.get_global_rect())
	return out


func choosing() -> bool:
	return _list.visible


## A choice in the list, by its id.
func pick(which: String) -> Button:
	return _list.get_node_or_null("Pick_" + which) as Button


## What is free of the top edge, from the name to the way out (LobbyHud's
## messages go there).
func free_row(from: float = 0.0) -> Vector2:
	var left := from
	if _who.is_visible_in_tree():
		left = maxf(left, _who.get_global_rect().end.x)
	if other.is_visible_in_tree():
		left = maxf(left, other.get_global_rect().position.x + other.least())
	return Vector2(left + UiKit.px(8), ways.get_global_rect().position.x - UiKit.px(8))


## The parts of it that a finger is meant for.
func touched() -> Array[Rect2]:
	var found: Array[Rect2] = []
	for part: Control in [ways, other, _list, pad, move, picture]:
		if part.is_visible_in_tree() and part.size.y > 1.0:
			found.append(part.get_global_rect())
	return found


## The parts of the screen that are taken, which nothing hung on a place at
## the bedside may cover.
func taken() -> Array[Rect2]:
	var found: Array[Rect2] = []
	for part: Control in [_who, ways, other, _list, pad, move, picture]:
		if part.is_visible_in_tree() and part.size.y > 1.0:
			found.append(part.get_global_rect())
	if not saying().is_empty():
		found.append(_hint.get_global_rect())
	return found

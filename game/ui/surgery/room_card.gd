class_name RoomCard
extends Control
## A card about the player's own room, over everything in theatre: what to
## clear before walking about in it, or why the theatre has just stopped.
## The operation waits behind it.

signal chosen(which: String)

const WIDE := 520.0

var _title := ""
var _lines: Array = []
## [[id, words]], the first the main one.
var _choices: Array = []
var _shade := 0.0


func _init(title: String, lines: Array, choices: Array, shade: float) -> void:
	name = "RoomCard"
	_title = title
	_lines = lines
	_choices = choices
	_shade = shade


## Two fingers are the card's while it is up (TwoFingers).
func covers() -> bool:
	return is_visible_in_tree()


func _ready() -> void:
	add_to_group(TwoFingers.COVERS)
	UiKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dark := ColorRect.new()
	dark.color = Color(0.02, 0.08, 0.1, _shade)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.fill(dark))
	var card := UiKit.panel(UiKit.PANEL_DEEP, 20, Vector2(22, 16))
	card.name = "Card"
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.custom_minimum_size = Vector2(UiKit.px(WIDE), 0)
	add_child(card)
	var column := UiKit.vbox(10)
	card.add_child(column)
	column.add_child(UiKit.heading(_title, 22))
	var scroll := ScrollContainer.new()
	scroll.name = "Lines"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := UiKit.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var wide := UiKit.px(WIDE - 44 - 12)
	for line: String in _lines:
		var words := UiKit.label(line, 15, Color("#DCEDEA"), UiKit.heavy_font())
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size = Vector2(wide, 0)
		list.add_child(words)
	var buttons := UiKit.flow(10)
	buttons.name = "Choices"
	column.add_child(buttons)
	for index in _choices.size():
		var choice: Array = _choices[index]
		var button := UiKit.primary_button(str(choice[1]), 44, 16) if index == 0 else UiKit.ghost_button(str(choice[1]), 44, 15)
		button.name = str(choice[0]).to_pascal_case()
		button.pressed.connect(func() -> void: chosen.emit(str(choice[0])))
		buttons.add_child(button)
	_fit.call_deferred(scroll, list, card)


## The lines get the height they need, or whatever the screen has left.
func _fit(scroll: ScrollContainer, list: Control, card: Control) -> void:
	if not is_inside_tree():
		return
	var room := UiKit.safe_insets()
	scroll.custom_minimum_size.y = 0.0
	var left := get_viewport_rect().size.y - UiKit.px(20) - room.y - room.z - card.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = minf(list.get_combined_minimum_size().y, maxf(left, UiKit.px(56)))


## The main button.
func first() -> Button:
	return button(str((_choices[0] as Array)[0]))


func button(which: String) -> Button:
	return find_child(which.to_pascal_case(), true, false) as Button

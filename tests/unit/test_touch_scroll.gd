extends TestCase
## Every scrolling list follows a finger, whatever the drag starts on: a
## button, a card, a strip or rich text lets the press through to the list
## (Godot's lists only scroll under a drag that reaches them), taps still
## land once, and nothing behind the list hears them.

var _taps_behind := 0
var _presses_heard := 0


## A list of the usual things, in front of something that answers taps
## (like the conversation, which moves on at a tap).
func _list() -> Dictionary:
	_taps_behind = 0
	_presses_heard = 0
	var behind := Control.new()
	behind.size = Vector2(600, 600)
	behind.mouse_filter = Control.MOUSE_FILTER_STOP
	behind.gui_input.connect(func(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button != null and button.button_index == MOUSE_BUTTON_LEFT:
			_taps_behind += 1)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(20, 20)
	scroll.size = Vector2(300, 200)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	behind.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var button := Button.new()
	button.text = "Pick me"
	button.custom_minimum_size = Vector2(0, 60)
	column.add_child(button)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 120)
	card.add_child(Label.new())
	column.add_child(card)
	var strip := ColorRect.new()
	strip.custom_minimum_size = Vector2(0, 40)
	column.add_child(strip)
	var words := RichTextLabel.new()
	words.fit_content = true
	words.text = "Some words. ".repeat(40)
	column.add_child(words)
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(0, 40)
	column.add_child(slider)
	column.add_child(Control.new())
	(column.get_child(column.get_child_count() - 1) as Control).custom_minimum_size = Vector2(0, 400)
	tree.root.add_child(behind)
	return {"behind": behind, "scroll": scroll, "button": button, "card": card, "strip": strip, "words": words,
		"slider": slider}


func _settle() -> void:
	for frame in 3:
		await tree.process_frame


func _mouse(at: Vector2, pressed: bool, which := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = which
	event.pressed = pressed
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and which == MOUSE_BUTTON_LEFT else 0
	event.factor = 1.0
	tree.root.push_input(event, true)


func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func test_everything_in_a_list_lets_a_drag_through_except_things_that_drag() -> void:
	var parts := _list()
	await _settle()
	var scroll: ScrollContainer = parts["scroll"]
	# Another test may already have the game look after every new list.
	(parts["card"] as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	expect(AutoPlayer.audit_scrolls(parts["behind"]).size() > 0, "an unfixed list is reported")
	TouchScroll.prepare(parts["behind"])
	for name: String in ["button", "card", "strip", "words"]:
		expect_equal((parts[name] as Control).mouse_filter, Control.MOUSE_FILTER_PASS, name + " lets a drag through")
	expect_equal((parts["slider"] as Control).mouse_filter, Control.MOUSE_FILTER_STOP, "a slider keeps its drag")
	expect_equal(scroll.mouse_filter, Control.MOUSE_FILTER_STOP, "the list stops presses for what's behind it")
	expect(scroll.scroll_deadzone >= 8, "a shaky tap is not a scroll")
	expect_equal(AutoPlayer.audit_scrolls(parts["behind"]), [] as Array[String], "the fixed list passes the audit")
	(parts["behind"] as Node).queue_free()


func test_a_tap_on_a_button_in_a_list_lands_once_and_reaches_the_list() -> void:
	var parts := _list()
	TouchScroll.prepare(parts["behind"])
	await _settle()
	var scroll: ScrollContainer = parts["scroll"]
	scroll.gui_input.connect(func(event: InputEvent) -> void:
		var press := event as InputEventMouseButton
		if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
			_presses_heard += 1)
	var pressed := [0]
	(parts["button"] as Button).pressed.connect(func() -> void: pressed[0] += 1)
	var at := _middle(parts["button"])
	_mouse(at, true)
	_mouse(at, false)
	await _settle()
	expect_equal(int(pressed[0]), 1, "the button answers the tap once")
	expect_equal(_presses_heard, 1, "the list hears the press, so a drag from the button would scroll it")
	expect_equal(_taps_behind, 0, "nothing behind the list hears the tap")
	(parts["behind"] as Node).queue_free()


func test_a_press_on_a_card_or_rich_text_reaches_the_list() -> void:
	var parts := _list()
	TouchScroll.prepare(parts["behind"])
	await _settle()
	var scroll: ScrollContainer = parts["scroll"]
	scroll.gui_input.connect(func(event: InputEvent) -> void:
		var press := event as InputEventMouseButton
		if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
			_presses_heard += 1)
	for name: String in ["card", "strip"]:
		var at := _middle(parts[name])
		if not scroll.get_global_rect().has_point(at):
			continue
		_mouse(at, true)
		_mouse(at, false)
	await _settle()
	expect(_presses_heard >= 1, "a press on a card reaches the list")
	expect_equal(_taps_behind, 0, "and stops there")
	(parts["behind"] as Node).queue_free()


func test_a_wheel_and_a_trackpad_swipe_move_the_list_over_anything() -> void:
	var parts := _list()
	TouchScroll.prepare(parts["behind"])
	await _settle()
	var scroll: ScrollContainer = parts["scroll"]
	var at := _middle(parts["button"])
	_mouse(at, true, MOUSE_BUTTON_WHEEL_DOWN)
	expect(scroll.scroll_vertical > 0, "a wheel over a button scrolls")
	scroll.scroll_vertical = 0
	var swipe := InputEventPanGesture.new()
	swipe.delta = Vector2(0, 2)
	swipe.position = at
	tree.root.push_input(swipe, true)
	expect(scroll.scroll_vertical > 0, "a trackpad swipe over a button scrolls")
	(parts["behind"] as Node).queue_free()


func test_controls_made_later_are_fixed_once_they_join_the_scene() -> void:
	TouchScroll.watch(tree)
	var parts := _list()
	var late := Button.new()
	late.text = "Late"
	(parts["card"] as Node).get_parent().add_child(late)
	await _settle()
	expect_equal(late.mouse_filter, Control.MOUSE_FILTER_PASS, "a button added later lets a drag through")
	expect_equal((parts["scroll"] as ScrollContainer).mouse_filter, Control.MOUSE_FILTER_STOP)
	(parts["behind"] as Node).queue_free()


func test_a_list_inside_a_list_passes_presses_to_the_outer_one() -> void:
	var outer := ScrollContainer.new()
	outer.size = Vector2(300, 200)
	var inner := ScrollContainer.new()
	inner.custom_minimum_size = Vector2(280, 100)
	outer.add_child(inner)
	var button := Button.new()
	inner.add_child(button)
	tree.root.add_child(outer)
	TouchScroll.prepare(outer)
	expect_equal(outer.mouse_filter, Control.MOUSE_FILTER_STOP, "the outer list stops presses")
	expect_equal(inner.mouse_filter, Control.MOUSE_FILTER_PASS, "the inner list passes them on")
	expect_equal(button.mouse_filter, Control.MOUSE_FILTER_PASS)
	outer.queue_free()


func test_a_finger_going_down_a_list_leaves_the_sliders_alone() -> void:
	var parts := _list()
	var slider := UiKit.slider()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(parts["button"] as Control).get_parent().add_child(slider)
	slider.get_parent().move_child(slider, 0)
	slider.value = 80
	TouchScroll.prepare(parts["behind"])
	await _settle()
	var scroll: ScrollContainer = parts["scroll"]
	var touch_before := Input.emulate_touch_from_mouse
	Input.emulate_touch_from_mouse = true
	var at := _middle(slider)
	_mouse(at, true)
	for step in 6:
		_drag(at - Vector2(0, 8.0 * (step + 1)), Vector2(0, -8))
	expect(scroll.scroll_vertical > 0, "a finger starting on a slider scrolls the list")
	_mouse(at - Vector2(0, 48), false)
	expect_equal(slider.value, 80.0, "and changes nothing on its way")
	await _settle()
	scroll.scroll_vertical = 0
	await _settle()
	at = _middle(slider)
	_mouse(at, true)
	expect_equal(slider.value, 80.0, "a press alone changes nothing yet")
	for step in 6:
		_drag(at - Vector2(8.0 * (step + 1), 0), Vector2(-8, 0))
	expect(slider.value < 50.0, "sideways moves the handle")
	var there := slider.value
	expect_equal(scroll.scroll_vertical, 0, "and not the list")
	_mouse(at - Vector2(48, 0), false)
	expect_equal(slider.value, there, "it stays where it was let go")
	_mouse(at, true)
	_mouse(at, false)
	expect_near(slider.value, 50.0, 5.0, "a tap puts the handle there")
	Input.emulate_touch_from_mouse = touch_before
	_mouse(_middle(slider) + Vector2(slider.size.x * 0.25, 0), true)
	expect(slider.value > 60.0, "a mouse moves it at once")
	_mouse(at, false)
	there = slider.value
	_mouse(_middle(slider), true, MOUSE_BUTTON_WHEEL_DOWN)
	expect_equal(slider.value, there, "a wheel on its way down the list doesn't")
	(parts["behind"] as Node).queue_free()


func _drag(at: Vector2, by: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = by
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	tree.root.push_input(event, true)

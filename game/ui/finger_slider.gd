class_name FingerSlider
extends HSlider
## A slider that lets a list scroll.
##
## Godot's own slider takes every press: on a phone a finger going up the
## settings turned the voices down on its way past, and the list stayed
## where it was. This one waits to see where the finger is going. Sideways
## is the slider's, up or down is the list's, and a plain tap puts the
## handle there. A mouse, which never drags a list, moves it at once.

## How far sideways a finger goes before the slider is sure, in design
## pixels: less than a list needs (TouchScroll.DEAD_ZONE).
const SURE := 5.0

var _from := Vector2.INF
var _held := false


func _init() -> void:
	# Its presses are handled here, not by the engine's slider, and a wheel
	# on its way down a list changes nothing.
	editable = false
	scrollable = false
	focus_mode = Control.FOCUS_NONE


func _gui_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press != null and press.button_index == MOUSE_BUTTON_LEFT:
		if press.pressed:
			_from = press.position
			_held = not DisplayServer.is_touchscreen_available()
			if _held:
				_put(press.position.x)
		else:
			# Let go without having gone anywhere: a tap.
			if _from.is_finite() and not _held:
				_put(press.position.x)
			_from = Vector2.INF
			_held = false
		return
	var move := event as InputEventMouseMotion
	if move == null or not _from.is_finite():
		return
	var gone := (move.position - _from).abs()
	if not _held and gone.x > UiKit.px(SURE) and gone.x > gone.y:
		_held = true
	if _held:
		_put(move.position.x)
		accept_event()


func _notification(what: int) -> void:
	# The list has the finger now.
	if what == NOTIFICATION_SCROLL_BEGIN or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		_from = Vector2.INF
		_held = false


func _put(x: float) -> void:
	var handle := float(get_theme_icon("grabber_disabled").get_width())
	ratio = clampf((x - handle / 2.0) / maxf(size.x - handle, 1.0), 0.0, 1.0)

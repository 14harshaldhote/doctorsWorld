class_name InsideBar
extends Control
## What little is drawn over the theatre while the doctor stands in it
## (1.35.0): what the team says, beside whoever says it; the signs to the
## trolley, the patient and whoever has to be asked, which can be tapped to
## go there; the name of the tool in the middle of the view; the round pad
## to walk with; and a line about how to hold the phone.

signal sign_pressed(which: String)
signal take_pressed
signal move_pressed
signal here_pressed
signal picture_pressed

const PAD := 92.0
## How far the "Take" button stays from the tool it names, in points.
const TOOL_CLEAR := 14.0
## The picture on each sign (Mark).
const PICTURES := {"trolley": "trolley", "table": "bed", "ask": "chat", "listen": "listen", "kit": "flask", "notes": "notes", "sit": "seat"}
## What a hint over a place to be touched counts, when all of a face is 1.
const TOUCHED := 10.0
## How long the words of something new stay out, and how near the middle of
## the view a sign has to be to say them again (a share of its height).
const NEWS := 1.8
const LOOKS := 0.3
const DARK := Color(7 / 255.0, 32 / 255.0, 37 / 255.0, 0.97)

var move: Mark
## Puts the bed down where it is, while the player looks for a place.
var here: Button
var picture: Button
var _hint: PanelContainer
var _hint_text: Label
var _hint_time := 0.0
## The buttons at the left of the screen's foot.
var _column: Control
## Which of its places the hint has, -1 when it hasn't been put anywhere yet.
var _hint_at := -1
## Where the faces are on the screen, as they were last asked for.
var _faces: Array[Rect2] = []
## Places on the patient that wait for a finger.
var to_touch: Array[Rect2] = []
## How much of the bottom somebody else's words take: the hint sits on them.
var over := 0.0
var _bubble: PanelContainer
var _bubble_who: Label
var _bubble_text: Label
var _bubble_at := Vector2.INF
var _signs := {}
var _take: Mark
## Where each sign's thing is on the screen, INF when it's out of view.
var _aims := {}
## What still has its words to say, and how long the first has said them.
var _news: Array[Mark] = []
var _news_for := 0.0
var _looked_at: Mark
## The words of what's in the corner wait: somebody else has that room.
var hush := false
var pad: WalkPad
## The signs this place has.
var signs: Array[String] = ["trolley", "table", "ask"]
## Whether a sign is only a picture until it's looked at. In the theatre the
## one sign there is says what comes next.
var folding := false
## In sunlight a phone's screen is mostly a mirror: everything on it is
## bigger, solid and outlined (1.36.0).
var sunlit := false:
	set(value):
		sunlit = value
		if _hint != null:
			_dress()


func _init() -> void:
	name = "InsideBar"
	UiKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_bubble = UiKit.panel(Color(1, 1, 1, 0.96), 16, Vector2(12, 7))
	_bubble.name = "Said"
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := UiKit.vbox(0)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.add_child(words)
	_bubble_who = UiKit.kicker("", 11)
	_bubble_who.add_theme_color_override("font_color", UiKit.TEAL)
	words.add_child(_bubble_who)
	_bubble_text = UiKit.label("", 15, UiKit.INK, UiKit.heavy_font())
	_bubble_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(_bubble_text)
	_bubble.visible = false
	add_child(_bubble)
	for which: String in signs:
		var made := _sign(str(PICTURES.get(which, "")))
		made.name = "Sign" + which.capitalize()
		made.pressed.connect(func() -> void: sign_pressed.emit(which))
		_signs[which] = made
	_take = _sign("")
	_take.name = "Take"
	_take.pressed.connect(func() -> void: take_pressed.emit())
	var insets := UiKit.safe_insets()
	pad = WalkPad.new(UiKit.px(PAD))
	pad.name = "Pad"
	pad.anchor_top = 1.0
	pad.anchor_bottom = 1.0
	pad.offset_left = UiKit.px(16) + insets.x
	pad.offset_right = pad.offset_left + UiKit.px(PAD)
	pad.offset_bottom = -UiKit.px(16) - insets.z
	pad.offset_top = pad.offset_bottom - UiKit.px(PAD)
	add_child(pad)
	var column := UiKit.vbox(8)
	_column = column
	column.name = "Column"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.anchor_top = 1.0
	column.anchor_bottom = 1.0
	column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	column.offset_left = UiKit.px(16) + insets.x
	column.offset_top = -UiKit.px(16) - insets.z
	column.offset_bottom = column.offset_top
	add_child(column)
	_hint = UiKit.panel(DARK, 14, Vector2(14, 9))
	_hint.name = "Hint"
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	_hint_text = UiKit.label("", 15, UiKit.TEXT)
	_hint_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_text.custom_minimum_size = Vector2(UiKit.px(272), 0)
	_hint.add_child(_hint_text)
	_hint.visible = false
	here = UiKit.primary_button("Start here", 48, 16)
	here.name = "Here"
	here.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	here.focus_mode = Control.FOCUS_NONE
	here.pressed.connect(func() -> void: here_pressed.emit())
	here.visible = false
	column.add_child(here)
	move = Mark.new("move", "Move it", true)
	move.name = "Move"
	move.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	move.pressed.connect(func() -> void: move_pressed.emit())
	column.add_child(move)
	picture = UiKit.ghost_button("It's only a picture", 44, 15)
	picture.name = "Picture"
	picture.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	picture.pressed.connect(func() -> void: picture_pressed.emit())
	picture.visible = false
	column.add_child(picture)
	_dress()


func _sign(picture: String) -> Mark:
	var made := Mark.new(picture)
	made.folds = folding
	made.visible = false
	add_child(made)
	return made


## How strongly everything is drawn, for a room or for the sun.
func _dress() -> void:
	_bubble.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 1.0 if sunlit else 0.96), 16, UiKit.INK,
		2.5 if sunlit else 0.0, Vector2(12, 7)))
	UiKit.set_text_size(_bubble_text, 17 if sunlit else 15)
	_hint.add_theme_stylebox_override("panel", UiKit.box(Color(DARK, 1.0) if sunlit else DARK, 14, Color.WHITE,
		2.5 if sunlit else 0.0, Vector2(14, 9)))
	UiKit.set_text_size(_hint_text, 17 if sunlit else 15)
	_hint_text.add_theme_color_override("font_color", Color.WHITE if sunlit else UiKit.TEXT)
	_hint_text.add_theme_font_override("font", UiKit.heavy_font() if sunlit else UiKit.body_font())
	for made: Mark in marks():
		made.sunlit = sunlit


## Every small round mark on the glass.
func marks() -> Array[Mark]:
	var out: Array[Mark] = []
	out.assign(_signs.values())
	out.append_array([_take, move])
	return out


# --- The line about how to hold it --------------------------------------------------

## Shows a line for some seconds (0 for as long as it stays true).
func say(text: String, seconds: float = 0.0) -> void:
	if text != _hint_text.text:
		_hint_at = -1
	_hint_text.text = text
	_hint.visible = not text.is_empty()
	_hint_time = seconds


func saying() -> String:
	return _hint_text.text if _hint.visible else ""


## Where what is said lies on the glass.
func said_at() -> Rect2:
	return _hint.get_global_rect()


func tick(delta: float) -> void:
	if _hint_time > 0.0:
		_hint_time -= delta
		if _hint_time <= 0.0:
			_hint.visible = false
	_tick_words(delta)
	# The hint sits above the pad, not on it.
	var room := UiKit.px(PAD + 10) if pad.visible else 0.0
	_column.offset_top = -UiKit.px(16) - UiKit.safe_insets().z - maxf(room, over)
	_column.offset_bottom = _column.offset_top
	_lay_hint(delta)


## The hint sits over the buttons at the left, or at the foot of the screen
## further along where that would be somebody's face or a place to be
## touched. With no such place left it goes where it hides least. It stays
## where it is while it is read, unless a finger has to go there.
func _lay_hint(delta: float) -> void:
	if not _hint.visible:
		_hint_at = -1
		return
	_hint_text.size.x = _hint_text.custom_minimum_size.x
	_hint.reset_size()
	var buttons := 0.0
	for part in _column.get_children():
		if (part as Control).visible:
			buttons += (part as Control).get_combined_minimum_size().y + UiKit.px(8)
	var foot := size.y + _column.offset_top
	var left := _column.offset_left
	var right := size.x - left - _hint.size.x
	var places: Array[Vector2] = [Vector2(left, foot - buttons - _hint.size.y),
		Vector2(minf(left + UiKit.px(PAD), right), foot - _hint.size.y), Vector2((size.x - _hint.size.x) / 2.0, foot - _hint.size.y),
		Vector2(right, foot - _hint.size.y)]
	var fresh := _hint_at < 0
	var least := INF if fresh else _hides(Rect2(places[_hint_at], _hint.size))
	# Once it's there only a place to be touched moves it.
	if fresh or least >= TOUCHED:
		least -= 0.0 if fresh else TOUCHED / 2.0
		for index in places.size():
			var hides := _hides(Rect2(places[index], _hint.size))
			if hides < least:
				least = hides
				_hint_at = index
	_hint.position = places[_hint_at] if fresh else _hint.position.lerp(places[_hint_at], 1.0 - exp(-10.0 * delta))


## How much of what matters something standing there would hide: what has to
## be touched and the lists count for more than all of a face does.
func _hides(on: Rect2) -> float:
	var air := UiKit.px(12)
	var out := 0.0
	for face in _faces:
		out += face.grow(air).intersection(on).get_area() / on.get_area()
	var hands: Array[Rect2] = _lists()
	hands.append_array(to_touch)
	for place_there in hands:
		if place_there.grow(air).intersects(on):
			out += TOUCHED
	return out


## What else stands at the foot of the screen.
func _lists() -> Array[Rect2]:
	return []


## One sign at a time has its words out: what is new says them once, in
## turn, and after that whatever the player looks at.
func _tick_words(delta: float) -> void:
	var all := marks()
	for mark in all:
		if mark.is_visible_in_tree() and mark.fresh and not (hush and mark == move):
			mark.fresh = false
			if mark.folds and not mark.kind.is_empty() and not mark in _news:
				_news.append(mark)
	while not _news.is_empty() and not _news[0].is_visible_in_tree():
		_news.pop_front()
		_news_for = 0.0
	if not _news.is_empty():
		_news_for += delta
		if _news_for >= NEWS:
			_news.pop_front()
			_news_for = 0.0
	_looked_at = _nearest_to_look()
	var saying_it: Mark = _news[0] if not _news.is_empty() else _looked_at
	for mark in all:
		mark.open = mark == saying_it
		mark.tick(delta)


## The sign the player looks at, if it isn't something on the trolley.
func _nearest_to_look() -> Mark:
	if _take.visible:
		return null
	var best: Mark = null
	var least := size.y * LOOKS
	for which: String in _aims:
		var mark := _signs[which] as Mark
		if not mark.visible:
			continue
		var far := (_aims[which] as Vector2).distance_to(size / 2.0)
		# What's being read stays until the player really looks away.
		if mark == _looked_at:
			far *= 0.7
		if far < least:
			least = far
			best = mark
	return best


# --- What the team says -------------------------------------------------------------

## A line beside whoever says it: at is where their chest is on the screen
## (it may be off it), full the whole line, letters how many show so far,
## and clear what it may not cover. "" hides it.
func speak(who: String, full: String, letters: int, at: Vector2, clear: Array[Rect2], delta: float) -> void:
	_bubble.visible = not full.is_empty()
	if full.is_empty():
		_bubble_at = Vector2.INF
		return
	if _bubble_text.text != full or _bubble_who.text != who.to_upper():
		_bubble_who.text = who.to_upper()
		_bubble_text.text = full
		var font := _bubble_text.get_theme_font("font")
		var long := font.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, _bubble_text.get_theme_font_size("font_size")).x
		_bubble_text.custom_minimum_size.x = minf(UiKit.px(250), long + 4.0)
		_bubble_text.size.x = _bubble_text.custom_minimum_size.x
		_bubble_text.update_minimum_size()
	# A name with nothing said yet is an empty box.
	_bubble.visible = letters > 0
	_bubble_text.visible_characters = letters
	_bubble.reset_size()
	var wanted := place(_bubble.size, at - _bubble.size / 2.0, clear)
	var calm := GameSettings.current.reduce_motion or _bubble_at == Vector2.INF or delta <= 0.0
	_bubble_at = wanted if calm else _bubble_at.lerp(wanted, minf(1.0, delta * 9.0))
	_bubble.position = _bubble_at


func spoken() -> String:
	return _bubble_text.text if _bubble.visible else ""


func bubble_rect() -> Rect2:
	return _bubble.get_global_rect()


## The faces on the screen, for everything else to keep off them. heads:
## where they are; across: how wide a head is.
func faces(camera: Camera3D, heads: Array[Vector3], across: float = 0.4) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for head in heads:
		if camera.is_position_behind(head):
			continue
		var at := camera.unproject_position(head)
		var wide := at.distance_to(camera.unproject_position(head + camera.global_basis.x * across))
		# Nose to nose with somebody, only the middle of the face can be helped.
		if wide < size.y * 1.2 and Rect2(Vector2.ZERO, size).has_point(at):
			wide = minf(wide, size.y * 0.42)
			out.append(Rect2(at - Vector2.ONE * wide / 2.0, Vector2.ONE * wide))
	_faces = out
	return out


## The nearest place to "wanted" for something this big that is on the
## screen and off everything in clear.
func place(big: Vector2, wanted: Vector2, clear: Array[Rect2]) -> Vector2:
	var insets := UiKit.safe_insets()
	var edge := UiKit.px(10)
	var least := Vector2(edge + insets.x, edge + insets.y)
	var most := size - big - Vector2(edge + insets.x, edge + insets.z)
	var at := wanted.clamp(least, most.max(least))
	for round_trip in 4:
		var moved := false
		for rect in clear:
			var mine := Rect2(at, big)
			if not mine.intersects(rect):
				continue
			var best := at
			var nearest := INF
			for way: Vector2 in [Vector2(rect.position.x - big.x - 2.0, at.y), Vector2(rect.end.x + 2.0, at.y),
					Vector2(at.x, rect.position.y - big.y - 2.0), Vector2(at.x, rect.end.y + 2.0)]:
				if way.x < least.x - 0.5 or way.y < least.y - 0.5 or way.x > most.x + 0.5 or way.y > most.y + 0.5:
					continue
				# Out from under one thing and not under the next, if it can be.
				var far := way.distance_to(at)
				for other in clear:
					if Rect2(way, big).intersects(other):
						far += size.x
						break
				if far < nearest:
					nearest = far
					best = way
			if nearest < INF:
				at = best
				moved = true
		if not moved:
			return at
	return _free_corner(big, at, wanted, least, most, clear)


## When going round one thing keeps ending under the next: the nearest place
## along any two edges that is clear of everything, or "at" if there is none.
func _free_corner(big: Vector2, at: Vector2, wanted: Vector2, least: Vector2, most: Vector2, clear: Array[Rect2]) -> Vector2:
	var across: Array[float] = [at.x, least.x, most.x]
	var down: Array[float] = [at.y, least.y, most.y]
	for rect in clear:
		across.append_array([rect.position.x - big.x - 2.0, rect.end.x + 2.0])
		down.append_array([rect.position.y - big.y - 2.0, rect.end.y + 2.0])
	var best := at
	var nearest := INF
	for x in across:
		if x < least.x - 0.5 or x > most.x + 0.5:
			continue
		for y in down:
			var far := Vector2(x, y).distance_to(wanted)
			if y < least.y - 0.5 or y > most.y + 0.5 or far >= nearest:
				continue
			var free := true
			for rect in clear:
				if Rect2(Vector2(x, y), big).intersects(rect):
					free = false
					break
			if free:
				nearest = far
				best = Vector2(x, y)
	return best


# --- Signs -----------------------------------------------------------------------------

## A sign over a place in the theatre, pointing the way from the edge of the
## screen when it is out of view. text "" hides it.
func point(which: String, text: String, camera: Camera3D, there: Vector3, clear: Array[Rect2]) -> void:
	var made := _signs[which] as Mark
	made.visible = not text.is_empty()
	_aims[which] = Vector2.INF
	if text.is_empty():
		return
	var behind := camera.is_position_behind(there)
	var at := camera.unproject_position(there)
	if behind:
		# Behind the doctor: off to whichever side is nearer.
		var side := camera.global_transform.basis.x.dot(there - camera.global_position)
		at = Vector2(size.x * 2.0 if side >= 0.0 else -size.x, size.y / 2.0)
	else:
		_aims[which] = at
	made.words = text
	made.off = 1 if at.x > size.x * 0.96 else -1 if at.x < size.x * 0.04 else 0
	made.position = place(made.size, at - Vector2(made.size.x / 2.0, made.size.y + UiKit.px(3)), clear)


## The tag on the tool in the middle of the view ("" for none).
func offer(text: String, camera: Camera3D, there: Vector3, clear: Array[Rect2]) -> void:
	_take.visible = not text.is_empty()
	if text.is_empty():
		return
	_take.words = text
	_take.tick(0.0)
	# Never over the tool itself: it is looked at, and tapped, as well.
	var tool_at := camera.unproject_position(there)
	var open: Array[Rect2] = clear.duplicate()
	open.append(Rect2(tool_at, Vector2.ZERO).grow(UiKit.px(TOOL_CLEAR)))
	_take.position = place(_take.size, tool_at + Vector2(-_take.size.x / 2.0, UiKit.px(26)), open)


func button(which: String) -> Button:
	return _take if which == "take" else _signs.get(which)


## A round pad to walk with: a thumb on it, away from its middle.
class WalkPad extends Control:
	## Which way the thumb pushes, up to one: up the screen is ahead.
	var push := Vector2.ZERO
	var _across := 0.0

	func _init(across: float) -> void:
		_across = across
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button != null and button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_to(button.position)
			else:
				let_go()
			accept_event()
			return
		var motion := event as InputEventMouseMotion
		if motion != null and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_to(motion.position)
			accept_event()

	func _to(at: Vector2) -> void:
		push = ((at - size / 2.0) / (_across * 0.38)).limit_length(1.0)
		if push.length() < 0.15:
			push = Vector2.ZERO
		queue_redraw()

	func let_go() -> void:
		push = Vector2.ZERO
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree() and push != Vector2.ZERO:
			let_go()

	func _draw() -> void:
		var middle := size / 2.0
		draw_circle(middle, _across / 2.0, Color(7 / 255.0, 32 / 255.0, 37 / 255.0, 0.62))
		draw_arc(middle, _across / 2.0 - 1.5, 0, TAU, 48, Color(UiKit.MINT, 0.6), 3.0, true)
		for quarter in 4:
			var way := Vector2.UP.rotated(quarter * PI / 2.0)
			var tip := middle + way * _across * 0.4
			var side := way.orthogonal() * _across * 0.05
			draw_colored_polygon(PackedVector2Array([tip, tip - way * _across * 0.07 + side, tip - way * _across * 0.07 - side]),
				Color(UiKit.MINT, 0.8))
		draw_circle(middle + push * _across * 0.24, _across * 0.2, Color(UiKit.AMBER, 0.95))

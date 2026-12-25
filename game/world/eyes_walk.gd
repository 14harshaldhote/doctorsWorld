class_name EyesWalk
extends OwnEyes
## A short walk through the doctor's own eyes (1.47.0, story/walks.json):
## hold the button (or W) to walk, drag to look round. The path is laid
## already, so nobody can get lost; what can be chosen is how fast, what to
## look at, and what to say to whoever is there. What the doctor thinks is
## written on the glass; what others say is spoken.
##
##   gate    the first Monday, from the tea stall to the doors (GateWalk)
##   night   three in the morning, a tube of blood to the lab (NightWalk)
##   family  eleven steps to the relatives' room (FamilyWalk)
##
## Each comes once a career (the flag walk_<id>). Skip leaves at any time.
## Subclasses build the place, lay the path and do what happens in it.

const BOOK := "walks"
const FLAG := "walk_"
## Metres a second, and how long a step is.
const PACE := 1.3
const STEP := 0.72
## A thought gives way to the next one after this long.
const THOUGHT_LEAST := 2.6
const EYES := 1.52
## How far the head turns, in radians.
const TURN := 1.5
const NOD := 0.6
## A press this short, without moving, is a tap.
const TAP := 0.24
## The button is this wide (UiKit points).
const ROUND := 104.0

var id := ""
var profile: PlayerProfile
## Words the lines may fill in: {them}.
var words := {}
var path := Curve3D.new()
var at := 0.0
var pace := 0.0
## How fast, and how long a step, on this walk.
var brisk := PACE
var stride := STEP
var walked := false
## Seconds the doctor has stood still when nothing held them.
var stood := 0.0
## People here by cast id, for their mouths and where to look.
var people := {}
## The answers on the glass now.
var choices: Array = []
## How long they have been up.
var offered := 0.0
## The line on the glass: {"who", "text", "voice", "left", "shown"} or {}.
var line := {}
var skipped := false
var walk_button: Panel
var colour_out := Color(0.01, 0.02, 0.03)

var _beats: Array = []
var _next := 0
var _queue: Array = []
var _held := false
var _walk_finger := -2
var _look_finger := -2
var _press_at := Vector2.ZERO
var _press_for := 0.0
var _moved := 0.0
var _keys := false
var _turn := Vector2.ZERO
var _facing := 0.0
var _facing_set := false
var _look_at: Variant = null
var _step_at := 0.0
var _bob := 0.0
var _caption: PanelContainer
var _caption_name: Label
var _caption_text: Label
var _pills: BoxContainer
## Whether something was said just before the answers came up: it stays over
## them, so nobody has to remember the question.
var _asked := false
## Where the line stands when nothing is asked.
var _caption_low := 0.0
var _caption_wide := 0.0
var _hint: Label
var _button_text: Label
var _button_style: StyleBoxFlat
var _hands := {}


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func rule(key: String, fallback: Variant = 0) -> Variant:
	return (data().get("rules", {}) as Dictionary).get(key, fallback)


static func walk(walk_id: String) -> Dictionary:
	return (data().get("walks", {}) as Dictionary).get(walk_id, {})


static func done(profile_: PlayerProfile, walk_id: String) -> bool:
	return profile_.has_flag(FLAG + walk_id)


## The walk with its place, ready to begin().
static func make(walk_id: String, for_profile: PlayerProfile, with_words: Dictionary = {}) -> EyesWalk:
	var made: EyesWalk
	match walk_id:
		"gate":
			made = GateWalk.new()
		"night":
			made = NightWalk.new()
		_:
			made = FamilyWalk.new()
	made.id = walk_id
	made.profile = for_profile
	made.words = with_words
	made._beats = walk(walk_id).get("beats", [])
	return made


## Every spoken line, for the voices and the checks: [{"say", "text"}].
static func every_line() -> Array:
	var found := []
	for walk_id: String in data().get("walks", {}):
		for beat: Dictionary in walk(walk_id).get("beats", []):
			_collect(beat.get("steps", []), found)
	return found


static func _collect(steps: Array, found: Array) -> void:
	for step: Dictionary in steps:
		if step.has("say"):
			found.append({"say": step["say"], "text": step["text"]})
		for option: Dictionary in step.get("choose", []):
			_collect(option.get("steps", []), found)


func _ready() -> void:
	super()
	name = "EyesWalk"
	position = FAR
	camera.designed_fov = 56
	_build_place()
	_build_glass()
	_place_eyes(0.0)


# --- For subclasses ---------------------------------------------------------------

func _build_place() -> void:
	pass


## Something the story asks the place to do.
func _do(_what: String) -> void:
	pass


## The place's own moving parts.
func _place(_delta: float) -> void:
	pass


## The sound of a step here.
func _step_sound() -> void:
	Sfx.play(self, "step", -13.0)


## A person of the cast, standing here.
func person(who: String, where: Vector3, turn: float = 0.0) -> AvatarRig:
	var rig := AvatarRig.new(CastLooks.config(who))
	rig.name = who.capitalize()
	rig.outfit = CastLooks.outfit(who)
	rig.scale = Vector3.ONE * CastLooks.scale(who)
	rig.position = where
	rig.rotation.y = turn
	add_child(rig)
	rig.set_mood(CastLooks.mood(who))
	people[who] = rig
	return rig


## Somebody from the crowd (casualty's patients and their people).
func stranger(sex: String, age: int, look: int, where: Vector3, turn: float = 0.0) -> AvatarRig:
	var made := PatientLook.make({"sex": sex}, age, look)
	var rig := AvatarRig.new(made["config"])
	rig.outfit = str(made["outfit"]) if str(made["outfit"]) != "patient" else "casual"
	rig.position = where
	rig.rotation.y = turn
	add_child(rig)
	return rig


## One of the doctor's own hands low in the picture, holding something.
func hand(side: String, item: Node3D = null) -> Node3D:
	if _hands.has(side):
		(_hands[side] as Node3D).queue_free()
		_hands.erase(side)
	var made := Node3D.new()
	made.name = "Hand" + side
	var out := 1.0 if side == "R" else -1.0
	var skin := profile.avatar.skin_colour()
	var sleeve := Color("#F3F6F6") if profile.avatar.coat else Color("#2E8C87")
	LowPoly.put(made, LowPoly.cylinder(0.052, 0.062, 0.3, 9, sleeve), Vector3(0.035 * out, -0.06, 0.19), Vector3(PI / 2 + 0.3, 0.2 * out, 0))
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.086, 0.05, 0.1), skin, 0.02), Vector3.ZERO)
	for finger in 4:
		LowPoly.put(made, LowPoly.soft_box(Vector3(0.02, 0.055, 0.03), skin.darkened(0.03 * (finger % 2)), 0.008),
			Vector3(-0.034 + finger * 0.0225, 0.03, -0.045), Vector3(0.35, 0, 0))
	LowPoly.put(made, LowPoly.soft_box(Vector3(0.024, 0.062, 0.028), skin, 0.009), Vector3(-0.052 * out, 0.028, 0.0), Vector3(0.1, 0, -0.35 * out))
	if item != null:
		made.add_child(item)
	camera.add_child(made)
	made.scale = Vector3.ONE * 0.92
	made.position = Vector3(0.22 * out, -0.2, -0.54)
	made.set_meta("rest", made.position)
	_hands[side] = made
	return made


func drop_hand(side: String) -> void:
	if _hands.has(side):
		(_hands[side] as Node3D).queue_free()
		_hands.erase(side)


## Turns the doctor's head towards somebody (null: the way ahead).
func look_to(point: Variant) -> void:
	_look_at = point


# --- Walking ----------------------------------------------------------------------

## Whether something keeps the doctor where they are.
func held() -> bool:
	return _held or not choices.is_empty()


func walking() -> bool:
	return _walk_finger != -2 or _keys


func length() -> float:
	return path.get_baked_length()


func _play(delta: float) -> void:
	_place(delta)
	_tick_lines(delta)
	_press_for += delta
	offered = 0.0 if choices.is_empty() else offered + delta
	var goal := brisk if walking() and not held() and not closing else 0.0
	pace = move_toward(pace, goal, delta * (3.2 if goal > pace else 5.0))
	if pace > 0.0:
		at = minf(at + pace * delta, length())
		if at > 0.6:
			walked = true
	elif not held() and not closing:
		stood += delta
	while _next < _beats.size() and at >= float(_beats[_next].get("at", 0.0)):
		var beat: Dictionary = _beats[_next]
		_next += 1
		_queue.append_array(beat.get("steps", []))
		_held = _held or bool(beat.get("stop", false))
	_place_eyes(delta)
	_show_button()
	if at >= length() - 0.01 and _next >= _beats.size() and _quiet() and not closing:
		leave()


func _quiet() -> bool:
	return _queue.is_empty() and line.is_empty() and choices.is_empty()


## The walk is over: the flag is kept and the picture goes.
func leave() -> void:
	profile.set_flag(FLAG + id)
	_stop_voice()
	close(colour_out)


func skip() -> void:
	if closing:
		return
	skipped = true
	_queue.clear()
	_set_line({})
	_clear_choices()
	leave()


func _place_eyes(delta: float) -> void:
	var here := path.sample_baked(at)
	var ahead := path.sample_baked(minf(at + 0.8, length())) - path.sample_baked(maxf(minf(at + 0.8, length()) - 1.0, 0.0))
	var goal := atan2(-ahead.x, -ahead.z)
	var lean := 0.0
	var tall := EYES * float(AvatarRig.HEIGHT_SCALES[profile.avatar.height])
	if _look_at != null:
		var to: Vector3 = (_look_at as Vector3) - (here + Vector3(0, tall + sink(), 0))
		goal = atan2(-to.x, -to.z)
		lean = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -NOD, NOD)
	if not _facing_set:
		_facing = goal
		_facing_set = true
	_facing = lerp_angle(_facing, goal, minf(1.0, delta * 2.6))
	_lean = lerpf(_lean, lean, minf(1.0, delta * 2.6))
	if pace > 0.2 and _look_finger == -2:
		# Walking on, the head comes round to the front by itself.
		_turn = _turn.lerp(Vector2.ZERO, minf(1.0, delta * 1.1))
	var before := _step_at
	_step_at = at / stride
	if int(_step_at) != int(before) and pace > 0.15:
		_step_sound()
	var size := 0.0 if GameSettings.current.reduce_motion else 0.016 * clampf(pace / brisk, 0.0, 1.0)
	_bob = absf(sin(_step_at * PI)) * size
	camera.position = here + Vector3(0, tall + _bob + sink(), 0)
	camera.rotation = Vector3(clampf(_turn.y + _lean, -NOD - 0.2, NOD + 0.2), _facing + _turn.x, sin(_step_at * PI) * size * 0.35)
	for side: String in _hands:
		var held_hand: Node3D = _hands[side]
		var rest: Vector3 = held_hand.get_meta("rest")
		held_hand.position = rest + Vector3(0, _bob * 1.4, 0) + Vector3(0, absf(_turn.y) * -0.02, 0)


var _lean := 0.0


## How far down the eyes are (sitting). 0 standing.
func sink() -> float:
	return 0.0


# --- What is said -------------------------------------------------------------------

func _tick_lines(delta: float) -> void:
	if not choices.is_empty():
		return
	if not line.is_empty():
		line["shown"] = float(line["shown"]) + delta
		line["left"] = float(line["left"]) - delta
		var talking := int(line["voice"]) != 0 and Speech.speaking(int(line["voice"]))
		if str(line["who"]).is_empty() and not _queue.is_empty() and float(line["shown"]) >= THOUGHT_LEAST:
			line["left"] = 0.0
		if not talking and float(line["left"]) <= 0.0:
			_set_line({})
		return
	if _queue.is_empty():
		if _held:
			_held = false
			look_to(null)
		return
	_take(_queue.pop_front())


func _take(step: Dictionary) -> void:
	if step.has("if") and not _holds(str(step["if"])):
		return
	if step.has("say"):
		var who := str(step["say"])
		var text := str(step["text"])
		var rig: AvatarRig = people.get(who)
		if rig != null:
			var face := to_local(rig.face_point())
			look_to(face)
			rig.look_at_point(camera.global_position)
			var side := camera.to_local(rig.face_point())
			Speech.come_from(clampf(side.x / maxf(absf(side.z), 0.6), -1.0, 1.0), true)
		var mouth := func(_word: int = 0) -> void:
			if rig != null and is_instance_valid(rig):
				rig.say_syllable()
		var voice := Speech.say(text, who, Callable(), mouth)
		if voice == 0:
			Speech.written(text, who)
		_set_line({"who": who, "text": text, "voice": voice, "shown": 0.0,
			"left": 0.7 if voice != 0 else LobbyHud.reading_time(text)})
	elif step.has("think"):
		var thought := _filled(str(step["think"]))
		_set_line({"who": "", "text": thought, "voice": 0, "shown": 0.0, "left": LobbyHud.reading_time(thought)})
	elif step.has("choose"):
		_offer(step["choose"])
	elif step.has("do"):
		_do(str(step["do"]))


func _holds(condition: String) -> bool:
	if condition.begins_with("!"):
		return not _holds(condition.substr(1))
	if condition == "waited":
		return stood >= float(rule("waited", 12))
	return profile.has_flag(condition)


func _filled(text: String) -> String:
	for word: String in words:
		text = text.replace("{%s}" % word, str(words[word]))
	return text


func _stop_voice() -> void:
	if not line.is_empty() and int(line["voice"]) != 0:
		Speech.stop_line(int(line["voice"]))
	Speech.come_from(0.0, true)


func _set_line(new_line: Dictionary) -> void:
	_asked = new_line.is_empty() and not line.is_empty()
	line = new_line
	if _caption == null:
		return
	_caption.visible = not line.is_empty()
	if line.is_empty():
		return
	var who := str(line["who"])
	_caption_name.visible = not who.is_empty()
	_caption_name.text = str(StoryBook.cast().get(who, {}).get("name", who.capitalize()))
	_caption_text.text = str(line["text"])
	_caption_text.add_theme_color_override("font_color", UiKit.TEXT if not who.is_empty() else Color("#D7EFEA"))


## A tap moves on to the next line.
func hurry() -> void:
	if line.is_empty() or float(line["shown"]) < 0.35:
		return
	_stop_voice()
	_set_line({})


func _offer(options: Array) -> void:
	choices = options
	_clear_pills()
	for index in options.size():
		var made := UiKit.ghost_button(str(options[index]["text"]), 50, 16)
		made.name = "Choice%d" % index
		made.focus_mode = Control.FOCUS_NONE
		made.pressed.connect(choose.bind(index))
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiKit.respond_to_press(made)
		_pills.add_child(made)
	_lay_answers()


## The answers side by side along the bottom, where they hide nobody; one over
## the other when the letters are too big for that. The question stays above.
func _lay_answers() -> void:
	var gap := UiKit.px(10)
	var room := glass.size.x - UiKit.px(40) - 2.0 * UiKit.safe_insets().x
	var widest := 0.0
	var tall := 0.0
	for pill: Control in _pills.get_children():
		var least := pill.get_combined_minimum_size()
		widest = maxf(widest, least.x)
		tall = maxf(tall, least.y)
	var count := _pills.get_child_count()
	_pills.vertical = widest * count + gap * (count - 1) > room
	if _pills.vertical:
		tall = tall * count + gap * (count - 1)
	# One low line across the screen, so it stays off everybody's face.
	_caption.visible = _asked
	if _caption_name.visible:
		_caption_text.text = "%s: %s" % [_caption_name.text, _caption_text.text]
		_caption_name.visible = false
	_caption.offset_right = _caption.offset_left + room
	_caption.offset_bottom = _caption_low - (tall + gap)
	_caption.offset_top = _caption.offset_bottom


func choose(index: int) -> void:
	if index < 0 or index >= choices.size():
		return
	var option: Dictionary = choices[index]
	_clear_choices()
	if option.has("flag"):
		profile.set_flag(str(option["flag"]))
	Feel.play("confirm")
	_queue = (option.get("steps", []) as Array) + _queue


func _clear_choices() -> void:
	choices = []
	_clear_pills()
	_asked = false
	_caption.visible = false
	_caption.offset_right = _caption.offset_left + _caption_wide
	_caption.offset_bottom = _caption_low
	_caption.offset_top = _caption_low


func _clear_pills() -> void:
	for pill in _pills.get_children():
		_pills.remove_child(pill)
		pill.queue_free()


# --- On the glass --------------------------------------------------------------------

func _build_glass() -> void:
	glass.gui_input.connect(_on_glass)
	var title := UiKit.vbox(0)
	title.name = "Where"
	title.position = Vector2(UiKit.px(20), UiKit.px(16))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(_shadowed(UiKit.kicker(_filled(str(walk(id).get("kicker", ""))), 13)))
	title.add_child(_shadowed(UiKit.heading(str(walk(id).get("title", "")), 22)))
	UiKit.keep_off_edges(title)
	glass.add_child(title)
	var leave_button := UiKit.ghost_button("Skip", 44, 15)
	leave_button.name = "Skip"
	leave_button.focus_mode = Control.FOCUS_NONE
	leave_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	leave_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	leave_button.offset_right = -UiKit.px(18)
	leave_button.offset_left = -UiKit.px(18)
	leave_button.offset_top = UiKit.px(16)
	UiKit.keep_off_edges(leave_button)
	leave_button.pressed.connect(skip)
	glass.add_child(leave_button)
	_build_caption()
	_build_walk_button()
	_pills = BoxContainer.new()
	_pills.add_theme_constant_override("separation", int(UiKit.px(10)))
	_pills.name = "Answers"
	_pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pills.anchor_left = 0.0
	_pills.anchor_right = 1.0
	_pills.anchor_top = 1.0
	_pills.anchor_bottom = 1.0
	_pills.offset_right = -UiKit.px(20)
	_pills.offset_left = UiKit.px(20)
	_pills.offset_bottom = -UiKit.px(22)
	_pills.offset_top = -UiKit.px(22)
	_pills.grow_vertical = Control.GROW_DIRECTION_BEGIN
	UiKit.keep_off_edges(_pills)
	glass.add_child(_pills)


func _shadowed(label: Label) -> Label:
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	label.add_theme_constant_override("shadow_offset_y", int(UiKit.px(1.5)))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _build_caption() -> void:
	_caption = UiKit.panel(Color(7 / 255.0, 26 / 255.0, 31 / 255.0, 0.84), 16, Vector2(18, 12))
	_caption.name = "Caption"
	_caption.visible = false
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wide := minf(glass.get_viewport_rect().size.x * 0.52, UiKit.px(520) * GameSettings.current.text_scale())
	_caption.anchor_top = 1.0
	_caption.anchor_bottom = 1.0
	_caption.offset_left = UiKit.px(20)
	_caption.offset_right = UiKit.px(20) + wide
	_caption.offset_top = -UiKit.px(22)
	_caption.offset_bottom = -UiKit.px(22)
	_caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	UiKit.keep_off_edges(_caption)
	_caption_low = _caption.offset_bottom
	_caption_wide = wide
	glass.add_child(_caption)
	var column := UiKit.vbox(2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.add_child(column)
	_caption_name = UiKit.kicker("", 13)
	column.add_child(_caption_name)
	_caption_text = UiKit.label("", 17)
	_caption_text.name = "Line"
	_caption_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_caption_text)


func _build_walk_button() -> void:
	walk_button = Panel.new()
	walk_button.name = "Walk"
	walk_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_button_style = UiKit.box(Color(8 / 255.0, 40 / 255.0, 44 / 255.0, 0.72), ROUND / 2.0, UiKit.MINT, 3)
	walk_button.add_theme_stylebox_override("panel", _button_style)
	walk_button.anchor_left = 1.0
	walk_button.anchor_right = 1.0
	walk_button.anchor_top = 1.0
	walk_button.anchor_bottom = 1.0
	walk_button.offset_left = -UiKit.px(ROUND + 26)
	walk_button.offset_right = -UiKit.px(26)
	walk_button.offset_top = -UiKit.px(ROUND + 24)
	walk_button.offset_bottom = -UiKit.px(24)
	UiKit.keep_off_edges(walk_button)
	glass.add_child(walk_button)
	_button_text = UiKit.heading("Walk", 20)
	_button_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_button_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.fill(_button_text)
	walk_button.add_child(_button_text)
	var mobile := OS.has_feature("mobile") or UiKit.inset_override != null
	_hint = _shadowed(UiKit.label(str(rule("hint" if mobile else "hint_keys", "")), 15))
	_hint.name = "Hint"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.anchor_left = 1.0
	_hint.anchor_right = 1.0
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_right = -UiKit.px(26)
	_hint.offset_left = -UiKit.px(26)
	_hint.offset_top = -UiKit.px(ROUND + 56)
	_hint.offset_bottom = -UiKit.px(ROUND + 32)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	UiKit.keep_off_edges(_hint)
	glass.add_child(_hint)


func _show_button() -> void:
	var free := not held() and not closing and at < length() - 0.01
	walk_button.visible = free
	_hint.visible = free and not walked
	var pressed := walking()
	_button_style.bg_color = UiKit.MINT if pressed else Color(8 / 255.0, 40 / 255.0, 44 / 255.0, 0.72)
	_button_text.add_theme_color_override("font_color", UiKit.MINT_TEXT if pressed else UiKit.TEXT)


# --- Fingers, a mouse, keys -------------------------------------------------------------

func _on_glass(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var touch := event as InputEventScreenTouch
	if touch != null:
		press(touch.index, touch.position, touch.pressed)
	var pull := event as InputEventScreenDrag
	if pull != null:
		drag(pull.index, pull.relative)
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		press(-1, click.position, click.pressed)
	var move := event as InputEventMouseMotion
	if move != null and move.button_mask & MOUSE_BUTTON_MASK_LEFT:
		drag(-1, move.relative)


## A finger down on the button walks; anywhere else it turns the head, and
## a tap moves on to the next line.
func press(finger: int, where: Vector2, down: bool) -> void:
	if down:
		if walk_button.visible and walk_button.get_global_rect().grow(UiKit.px(14)).has_point(where):
			_walk_finger = finger
			Feel.play("tap", 0.6)
		else:
			_look_finger = finger
			_press_at = where
			_press_for = 0.0
			_moved = 0.0
		return
	if finger == _walk_finger:
		_walk_finger = -2
	elif finger == _look_finger:
		_look_finger = -2
		if _press_for < TAP and _moved < UiKit.px(10):
			hurry()


func drag(finger: int, by: Vector2) -> void:
	if finger != _look_finger:
		return
	_moved += by.length()
	var per := 2.1 / maxf(glass.size.x, 1.0)
	_turn.x = clampf(_turn.x + by.x * per, -TURN, TURN)
	_turn.y = clampf(_turn.y + by.y * per * 0.8, -NOD, NOD)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action(&"loft"):
		_keys = event.is_pressed()
	elif event.is_action_pressed(&"ui_accept"):
		hurry()
	else:
		var picked := -1
		for index in choices.size():
			if event.is_action_pressed(StringName("reply_%d" % (index + 1))):
				picked = index
		if picked < 0:
			return
		choose(picked)
	get_viewport().set_input_as_handled()


## A button by its name, for tests.
func button(which: String) -> Button:
	return glass.find_child(which, true, false) as Button

class_name OperationView
extends TrainingView
## The screen over the operating table in first person: what to do now (top
## left, with a hint under it on easy and hard cases), the patient monitor and
## how the patient is doing (top right), whoever is talking (bottom left),
## and on the right whatever the moment needs: the time-out board, the
## instrument ring, a decision, Tom's count, a hold button (or the gas
## gauge) or the tie-off button. The score card at the end tells the outcome,
## and there is no leaving halfway through an operation.

const MONITOR_SIZE := Vector2(236, 128)
const TIMEOUT_TEXT := {"confirm": "Confirm", "stop": "Stop, that's wrong", "unsure": "Not sure"}

## In their own room the card says it all for this long when something is new
## (seconds).
const NEWS_FOR := 7.0
## The blade is felt every so many points of a cut.

var ring: InstrumentRing
var monitor: VitalsMonitor
var profile: PlayerProfile
var _meters: PanelContainer
var _stability_fill: ColorRect
var _stability_label: Label
var _teamwork_label: Label
var _state: VBoxContainer
var _state_patient: Label
var _state_team: Label
var _state_fill: ColorRect
var _state_numbers: Label
var _state_news := ""
var _state_new_for := 0.0
var _choices: PanelContainer
var _choice_kicker: Label
var _choice_text: Label
var _choice_list: BoxContainer
## Standing in the theatre, somebody holds the board up (HeldBoard): what it
## says is read there, and this screen has only the answers.
var board_out: bool:
	set(value):
		if value != board_out:
			board_out = value
			_dress_choices()
var _choice_key := ""
var _hold: Button
var _hold_fill: ColorRect
var _tie: Button
var _shown_call := ""
var _hint_card: PanelContainer
var _hint_text: Label
var _hint_button: Button
var _hiss_in := 0.0
var _feel := OperationFeel.new()
## The doctor's own eyes on the operation, while they stand in it (1.35.0).
var inside: InsideTheatre
var _step: Button
var _ways: HBoxContainer
## True in the practice theatre: it can be left, and done again.
var practice := false
var _delta := 0.0
var _asked_in := false


func _init(for_task: TrainingTask = null, in_lab: Node = null, for_profile: PlayerProfile = null) -> void:
	super(for_task, in_lab)
	profile = for_profile
	trainer = "iyer"
	add_to_group(TwoFingers.COVERS)
	done_text = "Continue"


func _op() -> OperationTask:
	return task as OperationTask


func _kicker_text() -> String:
	var op := _op()
	if op == null:
		return "Theatre 2 · Rohit Kulkarni"
	var kicker := "%s · %s" % [str(op.procedure.get("theatre", "Theatre 2")), op.patient_name()]
	# A short night shows in the hands (stage 27), and the doctor knows it.
	if op.tremor >= OperationTask.SHAKY:
		kicker += " · Your hands are shaking"
	return kicker


func _build() -> void:
	_leave.visible = false
	if _op() != null and not _op().torn.is_connected(_on_torn):
		_op().torn.connect(_on_torn)
	monitor = VitalsMonitor.new()
	monitor.beeping = true
	monitor.name = "Monitor"
	monitor.anchor_left = 1.0
	monitor.anchor_right = 1.0
	monitor.offset_left = -UiKit.px(12 + MONITOR_SIZE.x)
	monitor.offset_right = -UiKit.px(12)
	monitor.offset_top = UiKit.px(12)
	monitor.offset_bottom = UiKit.px(12 + MONITOR_SIZE.y)
	monitor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(monitor)
	_build_meters()
	_build_state()
	ring = InstrumentRing.new()
	ring.name = "Ring"
	ring.ring_scale = 0.74
	ring.instruments = (_op().procedure.get("tray", Instruments.ALL) as Array).duplicate()
	ring.anchor_left = 1.0
	ring.anchor_right = 1.0
	ring.anchor_top = 1.0
	ring.anchor_bottom = 1.0
	ring.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ring.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ring.offset_right = -UiKit.px(14)
	ring.offset_bottom = -UiKit.px(8)
	ring.picked.connect(call_for)
	add_child(ring)
	_build_choices()
	_hold = UiKit.primary_button("Hold", 64, 18)
	_hold.name = "Hold"
	_hold.clip_contents = true
	_corner(_hold, 210)
	_hold_fill = ColorRect.new()
	_hold_fill.name = "Fill"
	UiKit.fill(_hold_fill)
	_hold_fill.anchor_right = 0.0
	_hold_fill.color = Color(1, 1, 1, 0.35)
	_hold_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold.add_child(_hold_fill)
	_hold.button_down.connect(hold)
	_hold.button_up.connect(release)
	add_child(_hold)
	_tie = UiKit.primary_button("Tie off", 52, 17)
	_tie.name = "TieOff"
	_corner(_tie, 170)
	_tie.pressed.connect(tie_off)
	add_child(_tie)
	_build_hint()
	_build_step()
	_sync()


## Between the header and the monitor: step into the theatre at life size,
## or back out to the usual view. The choice is remembered. A practice
## operation can also be left from here.
func _build_step() -> void:
	_ways = UiKit.hbox(8)
	_ways.name = "Ways"
	_ways.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ways.anchor_left = 1.0
	_ways.anchor_right = 1.0
	_ways.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ways.offset_right = -UiKit.px(20 + MONITOR_SIZE.x)
	_ways.offset_top = UiKit.px(12)
	add_child(_ways)
	_step = UiKit.chip("Step in", false, 40)
	# It stands on white walls and on blue drapes alike.
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := _step.get_theme_stylebox(state) as StyleBoxFlat
		if style != null:
			style.bg_color = Color(12 / 255.0, 30 / 255.0, 36 / 255.0, 0.85)
	_step.name = "StepIn"
	_step.pressed.connect(toggle_inside)
	if practice:
		var out := UiKit.ghost_button("Leave", 40, 15)
		out.name = "LeavePractice"
		out.toggle_mode = false
		out.pressed.connect(func() -> void: leave_pressed.emit())
		_ways.add_child(out)
	# The practice theatre is always stood in: it has one way out, not two.
	_step.visible = not practice
	_ways.add_child(_step)


## Two fingers are the score card's once it is up (TwoFingers).
func covers() -> bool:
	return result_open()


## Stands the doctor in the theatre, or takes them back out.
func toggle_inside() -> void:
	if inside == null:
		step_in()
	else:
		Crossing.begin(self, Crossing.OUT)
		step_out()
	GameSettings.current.inside = inside != null
	if not SettingsPanel.save_path.is_empty():
		GameSettings.current.save_to(SettingsPanel.save_path)


func step_in() -> void:
	if inside != null or station() == null or not (lab is Node3D):
		return
	inside = InsideTheatre.new(self)
	inside.open()
	(station() as OperatingTable).show_hands(false)
	_lay_out()


func step_out() -> void:
	if inside == null:
		return
	inside.shut()
	inside = null
	(station() as OperatingTable).show_hands(true)
	_lay_out()


## What moves or hides while the doctor stands in the theatre: the monitor
## is on the machine, and the words are beside whoever says them.
func _lay_out() -> void:
	var within := inside != null
	monitor.visible = not within
	_step.text = "Step out" if within else "Step in"
	# The real monitor may hang right behind it: two sets of numbers at once.
	(_header.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a = 1.0 if within else UiKit.PANEL.a
	_meters.offset_top = UiKit.px(12 if within else 18 + MONITOR_SIZE.y)
	_meters.reset_size()
	_header.reset_size()
	_put_ways()
	if not within:
		_state.visible = false
		_instruction.visible = true
		if _op() != null:
			_tick_state(_op(), 0.0)
		for part: Control in [_header, _meters, _ways]:
			part.visible = true


## Standing in the theatre the way out sits in the corner, off everybody's
## faces, or under what is there; else it is beside the monitor.
func _put_ways() -> void:
	_ways.offset_top = _meters.offset_top + _meters.get_combined_minimum_size().y + UiKit.px(6) \
		if inside != null and _meters.visible else UiKit.px(12)
	_ways.offset_right = _meters.offset_right if inside != null else -UiKit.px(20 + MONITOR_SIZE.x)
	# Both sides are set: a box that is only told where its right side goes
	# grows to there, and then shrinks to its left.
	_ways.offset_left = _ways.offset_right - _ways.get_combined_minimum_size().x
	_ways.offset_bottom = _ways.offset_top + _ways.get_combined_minimum_size().y


func _exit_tree() -> void:
	super()
	step_out()


## While the floor is looked for, the operation and its screen wait.
func tick(delta: float) -> void:
	_delta = delta
	if not _asked_in:
		_asked_in = true
		if GameSettings.current.inside:
			step_in()
	if inside == null or not inside.waits():
		super(delta)
	if inside == null or _ways == null:
		return
	inside.tick(delta)
	var waiting := inside.waits()
	if waiting:
		for part: Control in [_meters, _choices, _hint_card, _hold, _tie, _coach_box]:
			part.visible = false
		# Whose operation this is can be read while the desk is looked for.
		_header.visible = inside.keeper.card == null
		_state.visible = false
	elif not result_open():
		# Everything the usual screen says is on one card: what this is, what
		# to do now, how the patient and the team are. The monitor beside the
		# bed is easily out of sight.
		_header.visible = true
		_state.visible = true
		_meters.visible = false
	if not result_open():
		_tick_state(_op(), delta)
		_header.reset_size()
	_put_ways()


## True while the theatre is seen through the doctor's own eyes.
func first_person() -> bool:
	return inside != null and inside.view.blend > 0.0


## The scene hands its camera over last thing every frame.
func hold_camera(camera: FitCamera, environment: Environment, sky: Color) -> void:
	if inside == null or environment == null:
		return
	inside.view.hold(camera, environment, sky)
	inside.after_camera(_delta)


## The parts of the screen that are taken, which nothing hung on a place in
## the theatre may cover.
func taken() -> Array[Rect2]:
	var found: Array[Rect2] = []
	for part: Control in [_header, _meters, _choices, _hint_card, _hold, _tie, _ways]:
		if part.is_visible_in_tree():
			found.append(part.get_global_rect())
	return found


func _speaks_elsewhere() -> bool:
	return inside != null


## Under the header: the hint itself on an easy case, or a button that asks
## Dr. Iyer for one on a hard case. Extreme cases have neither.
func _build_hint() -> void:
	_hint_card = UiKit.panel(Color(7 / 255.0, 32 / 255.0, 37 / 255.0, 0.88), 12, Vector2(10, 7))
	_hint_card.name = "Hint"
	_hint_card.custom_minimum_size = Vector2(UiKit.px(300), 0)
	# A tap on the card goes through to the table (the cut can run under it
	# on a phone); only the button on it takes one.
	_hint_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_card)
	var column := UiKit.vbox(4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_card.add_child(column)
	var kicker := UiKit.kicker("HINT" if _op().difficulty == "easy" else "STUCK?", 10)
	kicker.add_theme_color_override("font_color", UiKit.AMBER)
	column.add_child(kicker)
	_hint_text = UiKit.label("", 12, Color("#DCEDEA"))
	_hint_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_text.custom_minimum_size = Vector2(UiKit.px(278), 0)
	column.add_child(_hint_text)
	_hint_button = small_button("Ask %s · costs %d points" % [_op().lead_name(), OperationTask.HINT_COST], 32, 12)
	_hint_button.name = "AskHint"
	_hint_button.pressed.connect(ask_hint)
	column.add_child(_hint_button)
	# The header grows when its text wraps (larger text, iPad), so the hint
	# follows it down rather than sitting on top of it.
	_header.resized.connect(_place_hint)
	_header.item_rect_changed.connect(_place_hint)


func _place_hint() -> void:
	_hint_card.position = Vector2(_header.position.x, _header.position.y + _header.size.y + UiKit.px(8))


## Asks for a hint on a hard case.
func ask_hint() -> void:
	if _op().use_hint().is_empty():
		return
	Sfx.play(self, "tap", -10.0)
	_sync()


func _corner(control: Control, width: float) -> void:
	control.anchor_left = 1.0
	control.anchor_right = 1.0
	control.anchor_top = 1.0
	control.anchor_bottom = 1.0
	control.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	control.grow_vertical = Control.GROW_DIRECTION_BEGIN
	control.offset_right = -UiKit.px(16)
	control.offset_bottom = -UiKit.px(16)
	# Keep the button's own height: a big, easy target for a thumb.
	control.custom_minimum_size = Vector2(UiKit.px(width), control.custom_minimum_size.y)


func _build_meters() -> void:
	_meters = UiKit.panel(Color(7 / 255.0, 32 / 255.0, 37 / 255.0, 0.97), 12, Vector2(10, 7))
	_meters.name = "Meters"
	_meters.anchor_left = 1.0
	_meters.anchor_right = 1.0
	_meters.offset_left = -UiKit.px(12 + MONITOR_SIZE.x)
	_meters.offset_right = -UiKit.px(12)
	_meters.offset_top = UiKit.px(18 + MONITOR_SIZE.y)
	_meters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_meters)
	var column := UiKit.vbox(4)
	_meters.add_child(column)
	var top := UiKit.hbox(6)
	column.add_child(top)
	_stability_label = UiKit.label("%s · STABLE" % _op().patient_first().to_upper(), 11, UiKit.TEXT_KICKER, UiKit.heavy_font())
	_stability_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_stability_label)
	_teamwork_label = UiKit.label("TEAMWORK 100", 11, UiKit.TEXT_KICKER, UiKit.heavy_font())
	top.add_child(_teamwork_label)
	var track := Control.new()
	track.custom_minimum_size = Vector2(0, UiKit.px(6))
	column.add_child(track)
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.14)
	UiKit.fill(back)
	track.add_child(back)
	_stability_fill = ColorRect.new()
	UiKit.fill(_stability_fill)
	_stability_fill.anchor_right = 1.0
	track.add_child(_stability_fill)


## How the patient and the team are, as a line of the card at the top left.
func _build_state() -> void:
	_state = UiKit.vbox(3)
	_state.name = "State"
	_state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.get_child(0).add_child(_state)
	var top := UiKit.hbox(8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state.add_child(top)
	_state_patient = UiKit.label("", 11, UiKit.TEXT_KICKER, UiKit.heavy_font())
	_state_patient.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_state_patient)
	_state_team = UiKit.label("", 11, UiKit.TEXT_KICKER, UiKit.heavy_font())
	top.add_child(_state_team)
	var track := Control.new()
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.custom_minimum_size = Vector2(0, UiKit.px(5))
	_state.add_child(track)
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.14)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.fill(back)
	track.add_child(back)
	_state_fill = ColorRect.new()
	_state_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.fill(_state_fill)
	track.add_child(_state_fill)
	_state_numbers = UiKit.label("", 11, Color("#DCEDEA"), UiKit.heavy_font())
	_state.add_child(_state_numbers)
	_state.visible = false


## The card in their own room says everything at once when something is new,
## and only what to do and how it goes while nothing is, so that it covers as
## little of the room as it can. A patient in trouble keeps it all up.
func _tick_state(op: OperationTask, delta: float) -> void:
	var own_room := _state.visible
	_title.visible = not own_room
	if not own_room:
		_header_kicker.visible = true
		_header_kicker.text = (kicker_override if not kicker_override.is_empty() else _kicker_text()).to_upper()
		_state_news = ""
		return
	var news := "%s %s %s %s" % [op.phase, _instruction.text, _condition_word(op), op.tremor >= OperationTask.SHAKY]
	if news != _state_news:
		_state_news = news
		_state_new_for = NEWS_FOR
	_state_new_for = maxf(0.0, _state_new_for - delta)
	var told := "%s · %s" % [op.title(), op.patient_name()]
	if op.tremor >= OperationTask.SHAKY:
		told += " · Your hands are shaking"
	_header_kicker.text = told.to_upper()
	var calm := _state_new_for <= 0.0 and op.stability >= 70.0
	_header_kicker.visible = not calm
	_state_numbers.visible = not calm
	_state_numbers.text = "PULSE %d   BP %d/%d   OXYGEN %d%%" % [op.vitals.hr, op.vitals.systolic, op.vitals.diastolic, op.vitals.spo2]
	_instruction.visible = not _instruction.text.is_empty()


func _build_choices() -> void:
	_choices = UiKit.panel(Color(7 / 255.0, 32 / 255.0, 37 / 255.0, 0.94), 16, Vector2(14, 12))
	_choices.name = "Choices"
	_choices.anchor_left = 1.0
	_choices.anchor_right = 1.0
	_choices.anchor_top = 1.0
	_choices.anchor_bottom = 1.0
	_choices.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_choices.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_choices.offset_right = -UiKit.px(12)
	_choices.offset_bottom = -UiKit.px(12)
	_choices.custom_minimum_size = Vector2(UiKit.px(252), 0)
	add_child(_choices)
	_choices.item_rect_changed.connect(_make_room)
	_choices.visibility_changed.connect(_make_room)
	var column := UiKit.vbox(6)
	_choices.add_child(column)
	_choice_kicker = UiKit.kicker("", 11)
	column.add_child(_choice_kicker)
	_choice_text = UiKit.label("", 16, UiKit.TEXT, UiKit.heading_font())
	_choice_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_choice_text.custom_minimum_size = Vector2(UiKit.px(224), 0)
	column.add_child(_choice_text)
	_choice_list = BoxContainer.new()
	_choice_list.vertical = true
	_choice_list.add_theme_constant_override("separation", int(UiKit.px(6)))
	column.add_child(_choice_list)


## The panel with its words, or only its buttons side by side.
func _dress_choices() -> void:
	_choice_kicker.visible = not board_out
	_choice_text.visible = not board_out
	_choice_list.vertical = not board_out
	_choices.custom_minimum_size.x = 0.0 if board_out else UiKit.px(252)
	_choices.add_theme_stylebox_override("panel", UiKit.box(Color.TRANSPARENT if board_out
		else Color(7 / 255.0, 32 / 255.0, 37 / 255.0, 0.94), 16, Color.TRANSPARENT, 0, Vector2.ZERO if board_out else Vector2(14, 12)))
	for button: Button in _choice_list.get_children():
		_dress_answer(button)
	# Its size is only what is in it.
	_choices.offset_left = _choices.offset_right
	_choices.offset_top = _choices.offset_bottom


## An answer that stands on its own is dark enough to be read over anything,
## and large enough for a thumb.
func _dress_answer(button: Button) -> void:
	button.custom_minimum_size = Vector2(UiKit.px(116) if board_out else 0.0, UiKit.px(46 if board_out else 38))
	for state in ["normal", "hover", "focus"]:
		var style := button.get_theme_stylebox(state) as StyleBoxFlat
		if style != null:
			style.bg_color.a = 1.0 if board_out else 0.85
			style.content_margin_left = UiKit.px(16 if board_out else 6)
			style.content_margin_right = style.content_margin_left


## What the board says now: {head, label, text, marks} (HeldBoard.write), or
## {} when nobody has to read one.
func board_words() -> Dictionary:
	var op := _op()
	if op == null or op.finished:
		return {}
	var line := op.timeout_line()
	if not line.is_empty():
		return {"head": "Time-out", "label": str(line["label"]), "text": str(line["reads"]),
			"marks": op.timeout_lines.map(func(one: Dictionary) -> String: return str(one.get("answer", "")))}
	if op.phase == "count":
		return {"head": "The count", "label": "Swabs", "text": "%d out\n%d back" % [op.swabs_out, op.swabs_back], "marks": []}
	return {}


# --- What the player does -------------------------------------------------

func call_for(instrument: String) -> void:
	var op := _op()
	if result_open() or op.finished or op.phase != "call":
		return
	var expected := op.wanted
	var helped := op.helps_now(instrument)
	op.call_for(instrument)
	if instrument != expected and not helped:
		ring.mark(instrument, "wrong")
		Feel.play("buzz")
	else:
		Feel.play("pick")
	_sync()


func answer(choice: String) -> void:
	var op := _op()
	if result_open() or op.finished:
		return
	match op.phase:
		"timeout":
			op.answer_timeout(choice)
		"decide":
			op.decide(choice)
		"count":
			op.count(choice)
	_sync()


func hold() -> void:
	_op().hold_start()


func release() -> void:
	_op().hold_stop()


func tie_off() -> void:
	_op().tie_off()


## Moved less than this (screen pixels) between press and lift, a touch is
## a tap (the same as the scenes' own tap test).
const TAP_SLOP := 24.0

var _pressed_at := Vector2.ZERO


func world_drag(relative: Vector2) -> void:
	if inside != null:
		inside.drag(relative)


func world_press(screen_point: Vector2) -> void:
	var op := _op()
	_pressed_at = screen_point
	if inside != null and inside.press(screen_point):
		return
	if op.phase != "act":
		return
	match op.action:
		"stitch":
			# Down on the cut: the needle goes through. Drag away to pull the
			# thread tight, or just lift for an ordinary stitch (the tap).
			var at: Variant = _skin_at(screen_point)
			if at != null:
				op.pull_begin(at as Vector2)
		"hold":
			# The suction held by a finger in the wound instead of the button.
			if op.in_hand == "suction":
				var at: Variant = _skin_at(screen_point)
				if at != null and _physics() != null:
					_suck_at(op, at as Vector2)
					op.hold_start()
		"trace":
			var spot: Variant = _skin_at(screen_point)
			if spot != null:
				op.trace_begin(spot as Vector2)


func world_move(screen_point: Vector2) -> void:
	var op := _op()
	if not op.pull.is_empty():
		var table := station() as OperatingTable
		var camera := view_camera()
		if table != null and camera != null:
			var to: Variant = table.skin_point_free(camera, screen_point)
			if to != null:
				op.pull_to(to as Vector2)
		return
	if _physics() != null and _physics().finger != null:
		var at: Variant = _skin_at(screen_point)
		if at != null:
			_suck_at(op, at as Vector2)
		return
	if not op.tracing:
		return
	var spot: Variant = _skin_at(screen_point)
	if spot != null:
		op.trace_to(spot as Vector2)


func world_release(screen_point: Vector2) -> void:
	var op := _op()
	if not op.pull.is_empty():
		if screen_point.distance_to(_pressed_at) >= TAP_SLOP:
			op.pull_end()
		else:
			# Hardly moved: the tap that follows ties an ordinary stitch.
			op.pull_cancel()
		return
	if _physics() != null and _physics().finger != null:
		_physics().finger = null
		op.hold_stop()
		return
	if op.tracing:
		op.trace_end()


func _physics() -> SurgeryPhysics:
	var table := station() as OperatingTable
	return table.physics if table != null else null


## The suction tip under the finger: it pulls up what's near it, and holding
## it where the pool is deep clears it faster than over a dry patch.
func _suck_at(op: OperationTask, spot: Vector2) -> void:
	var physics := _physics()
	physics.finger = spot
	var wet := physics.pool.wetness_at(spot) if physics.pool != null else 0.5
	op.hold_rate = lerpf(0.6, 1.35, clampf(wet, 0.0, 1.0))


func world_tap(screen_point: Vector2) -> void:
	var op := _op()
	if inside != null and inside.tap(screen_point):
		return
	if op.phase == "act" and op.action == "stitch":
		var spot: Variant = _skin_at(screen_point)
		if spot != null:
			op.place_stitch(spot as Vector2)
		return
	if op.numbs_sides():
		# "Either side of the cut": anywhere along a side counts as that side.
		var skin: Variant = _skin_at(screen_point)
		if skin != null:
			var side := op.side_of_cut(skin as Vector2)
			if side == "edge_a" or side == "edge_b":
				if side in op.sequence_left:
					op.tap(side)
				else:
					# That side is numb already: a click, so the tap is felt.
					Sfx.play(self, "tap", -10.0)
				return
	if op.phase == "search" or (op.phase == "act" and op.action == "tap"):
		var table := station() as OperatingTable
		var camera := view_camera()
		if table == null or camera == null:
			return
		var found := table.target_at(camera, screen_point, op)
		if not found.is_empty():
			op.tap(found)
		else:
			# A tap on nothing still gets an answer, so it never feels lost.
			op.tap_nothing()


func _skin_at(screen_point: Vector2) -> Variant:
	var table := station() as OperatingTable
	var camera := view_camera()
	if table == null or camera == null:
		return null
	return table.skin_point(camera, screen_point)


# --- Every frame ----------------------------------------------------------

func _tick(delta: float) -> void:
	monitor.tick(delta)
	_sync()
	_make_room()
	_hiss(delta)
	_feel.tick(_op(), delta)


## Gas hisses in while the doctor holds to fill the belly.
func _hiss(delta: float) -> void:
	var op := _op()
	var gas := op != null and op.holding and op.phase == "act" and op.action == "fill"
	var suction := op != null and op.holding and op.phase == "act" and op.action == "hold" and op.in_hand == "suction"
	if not gas and not suction:
		_hiss_in = 0.0
		return
	_hiss_in -= delta
	if _hiss_in <= 0.0:
		_hiss_in = 0.4 if gas else 0.36
		Sfx.play(self, "hiss" if gas else "gurgle", -20.0 if gas else -14.0)


func _on_torn() -> void:
	Feel.play("tear")
	Sfx.play(self, "snap", -6.0)


## With big text a tall choice can reach up to the team meter: the monitor
## still shows how Rohit is, so the meter steps aside.
func _make_room() -> void:
	if _result != null or _meters == null:
		return
	_meters.visible = inside == null and not (_choices.visible and _choices.position.y < _meters.position.y + _meters.size.y + UiKit.px(4))


func _coach_line() -> Array:
	var op := _op()
	trainer = op.speaker
	return [op.coach, op.coach_warns]


func _sync() -> void:
	var op := _op()
	if op == null or ring == null:
		return
	monitor.set_vitals(op.vitals)
	monitor.status = op.condition()
	monitor.status_colour = VitalsMonitor.RIGHT if op.condition() == "STABLE" else VitalsMonitor.ALARM
	var steady := op.stability / 100.0
	_stability_fill.anchor_right = clampf(steady, 0.0, 1.0)
	_stability_fill.color = UiKit.MINT if op.stability >= 70.0 else (UiKit.AMBER if op.stability >= 40.0 else UiKit.CORAL)
	_stability_label.text = "%s · %s" % [op.patient_first().to_upper(), _condition_word(op)]
	_teamwork_label.text = "TEAMWORK %d" % op.teamwork()
	if _state.visible:
		_state_patient.text = _stability_label.text
		_state_patient.add_theme_color_override("font_color", UiKit.TEXT_KICKER if op.stability >= 70.0 else _stability_fill.color)
		_state_team.text = _teamwork_label.text
		_state_fill.anchor_right = _stability_fill.anchor_right
		_state_fill.color = _stability_fill.color
	var call_key := "%s%d" % [op.step, op.calls]
	if call_key != _shown_call:
		_shown_call = call_key
		ring.clear_marks()
	var open := not result_open() and not op.finished
	# In the theatre itself the instruments are on the trolley, and hands only
	# work where they can reach.
	var near := inside == null or inside.at_the_table()
	ring.visible = open and op.phase == "call" and inside == null
	_hold.visible = open and near and op.phase == "act" and op.action in ["hold", "fill"]
	if op.action == "fill":
		_hold.text = "%s · %d" % [op.hold_label(), int(op.fill_level)]
		_hold_fill.anchor_right = clampf(op.fill_level / OperationTask.FILL_MAX, 0.0, 1.0)
		var in_band := op.fill_level >= OperationTask.FILL_LOW and op.fill_level <= OperationTask.FILL_HIGH
		_hold_fill.color = Color(UiKit.MINT, 0.6) if in_band else (Color(UiKit.CORAL, 0.6)
			if op.fill_level > OperationTask.FILL_HIGH else Color(1, 1, 1, 0.35))
	else:
		_hold.text = op.hold_label()
		_hold_fill.anchor_right = clampf(op.hold_time / op.hold_needed(), 0.0, 1.0)
		_hold_fill.color = Color(1, 1, 1, 0.35)
	_tie.visible = open and near and op.phase == "act" and op.action == "stitch" and not op.stitches.is_empty()
	_sync_choices(op, open)
	_sync_hint(op, open)


func _sync_hint(op: OperationTask, open: bool) -> void:
	if _hint_card == null:
		return
	var easy := op.difficulty == "easy"
	var text := op.hint_text() if easy else ""
	_hint_card.visible = open and _header.visible and ((easy and not text.is_empty()) or op.can_hint())
	var asking := op.can_hint()
	if _hint_text.text != text or _hint_button.visible != asking:
		_hint_text.text = text
		_hint_text.visible = not text.is_empty()
		_hint_button.visible = asking
		# Shrink to the new hint: a card left at a longer hint's height
		# covers the table for nothing.
		_hint_card.reset_size()
	_place_hint()


func _condition_word(op: OperationTask) -> String:
	if op.takeover:
		return "DR. IYER IN CHARGE"
	if op.stability >= 70.0:
		return "STABLE"
	if op.stability >= 40.0:
		return "UNSTEADY"
	return "CRITICAL"


func _sync_choices(op: OperationTask, open: bool) -> void:
	var key := ""
	var kicker := ""
	var text := ""
	var entries: Array = []
	match op.phase:
		"timeout":
			var line := op.timeout_line()
			if not line.is_empty():
				key = "timeout%d" % op.timeout_index
				kicker = "TIME-OUT BOARD · %s" % str(line["label"]).to_upper()
				text = str(line["reads"])
				for choice: String in op.timeout_choices():
					entries.append([choice, TIMEOUT_TEXT[choice]])
		"decide":
			key = "decide%s%d" % [op.step, op.decisions_wrong]
			kicker = op.step_title(op.step).to_upper()
			text = op.decision_look() if not op.decision_look().is_empty() else "What do you do?"
			for option: Dictionary in op.options:
				entries.append([option["id"], option["text"]])
		"count":
			key = "count%d" % op.recounts
			kicker = "THE COUNT · TOM"
			text = "Swabs: %d out, %d back" % [op.swabs_out, op.swabs_back]
			for option: Dictionary in op.options:
				entries.append([option["id"], option["text"]])
	_choices.visible = open and not key.is_empty()
	if key == _choice_key:
		return
	_choice_key = key
	_choice_kicker.text = kicker
	_choice_text.text = text
	for child in _choice_list.get_children():
		_choice_list.remove_child(child)
		child.queue_free()
	for entry: Array in entries:
		var button := small_button(str(entry[1]), 38, 14)
		button.name = str(entry[0]).to_pascal_case()
		button.pressed.connect(answer.bind(str(entry[0])))
		_choice_list.add_child(button)
		if board_out:
			_dress_answer(button)


## The button for an answer on the right-hand card, for tests.
func choice_button(choice: String) -> Button:
	return _choice_list.get_node_or_null(choice.to_pascal_case()) as Button


func _hide_controls() -> void:
	ring.visible = false
	_choices.visible = false
	_hold.visible = false
	_tie.visible = false
	if _hint_card != null:
		_hint_card.visible = false


# --- The score card -------------------------------------------------------

func show_result(reward: String) -> void:
	var op := _op()
	if _result != null:
		_result.queue_free()
	_result = UiKit.panel(UiKit.PANEL_DEEP, 20, Vector2(22, 16))
	_result.name = "Result"
	_result.mouse_filter = Control.MOUSE_FILTER_STOP
	_result.anchor_left = 0.5
	_result.anchor_right = 0.5
	_result.anchor_top = 0.5
	_result.anchor_bottom = 0.5
	_result.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result.grow_vertical = Control.GROW_DIRECTION_BOTH
	_result.custom_minimum_size = Vector2(UiKit.px(500), 0)
	add_child(_result)
	var column := UiKit.vbox(8)
	_result.add_child(column)
	var top := UiKit.hbox(12)
	column.add_child(top)
	var names := UiKit.vbox(2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	names.add_child(UiKit.kicker("%s · %s%s" % [op.title(), op.patient_name(),
		"" if op.difficulty.is_empty() else " · " + op.difficulty.capitalize()]))
	var headline := UiKit.heading(op.outcome_line(), 21)
	headline.name = "Outcome"
	names.add_child(headline)
	var stars := UiKit.hbox(4)
	stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(stars)
	for index in 3:
		var lit := index < op.stars()
		stars.add_child(UiIcon.make("star" if lit else "star_off", 28, UiKit.AMBER if lit else Color(UiKit.TEXT, 0.35)))
	var score_row := UiKit.hbox(10)
	column.add_child(score_row)
	var score_label := UiKit.label("%d / 100" % op.score(), 18, UiKit.TEXT, UiKit.heading_font())
	score_label.name = "Score"
	score_row.add_child(score_label)
	if not reward.is_empty():
		var reward_label := UiKit.label(reward, 13, UiKit.AMBER, UiKit.heavy_font())
		reward_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		score_row.add_child(reward_label)
	var parts := UiKit.hbox(8)
	column.add_child(parts)
	for entry: Array in [[op.patient_first(), int(round(op.stability))], ["Teamwork", op.teamwork()], ["Technique", op.technique()],
			["Safety", op.safety()]]:
		var cell := UiKit.panel(Color(1, 1, 1, 0.06), 10, Vector2(8, 5))
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parts.add_child(cell)
		var stack := UiKit.vbox(0)
		cell.add_child(stack)
		stack.add_child(UiKit.label(str(entry[0]).to_upper(), 10, UiKit.TEXT_KICKER, UiKit.heavy_font()))
		var value := int(entry[1])
		stack.add_child(UiKit.label(str(value), 17, UiKit.MINT if value >= 70 else (UiKit.AMBER if value >= 40 else UiKit.CORAL),
			UiKit.heading_font()))
	var notes := _note_list(column)
	for note in op.notes().slice(0, 4):
		var row := UiKit.hbox(8)
		notes.add_child(row)
		var ok := bool(note["ok"])
		var icon := UiIcon.make("check" if ok else "cross", 17, UiKit.MINT if ok else UiKit.CORAL)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(icon)
		var text := UiKit.label(str(note["text"]), 12, Color("#DCEDEA"))
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(UiKit.px(440), 0)
		row.add_child(text)
	var buttons := UiKit.hbox(10)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)
	if practice:
		var again := UiKit.ghost_button("Operate again", 42, 15)
		again.name = "TryAgain"
		again.pressed.connect(func() -> void: retry_pressed.emit())
		buttons.add_child(again)
	var done := UiKit.primary_button(done_text, 42, 16)
	done.name = "Done"
	done.pressed.connect(func() -> void: done_pressed.emit())
	buttons.add_child(done)
	_fit_notes(notes, UiKit.px(440), 12)
	_header.visible = false
	_leave.visible = false
	monitor.visible = false
	_meters.visible = false
	_ways.visible = false
	_hide_controls()
	_refresh()

class_name CprView
extends TrainingView
## The arrest, through the doctor's eyes (stage 29, physics). Hold anywhere
## on the scene to push the chest, lift to let it come back up (on a Mac,
## hold the space bar too). The panel on the right changes with the step:
## the first ten seconds, the depth gauge and the count, the bag, the
## monitor with the shock button, and at the end the question nobody wants.
##
## A real arrest can't be left halfway: there's no Leave button.

var _panel: PanelContainer
var _column: VBoxContainer
var _title_label: Label
var _hint: Label
var _gauge: DepthGauge
var _count: Label
var _rate: Label
var _strip: EcgStrip
var _buttons := {}
var _space_down := false
var _shown_phase := ""


## Pressing a chest takes two hands, and those are no pinch (TwoFingers).
func covers() -> bool:
	return is_visible_in_tree()


func _build() -> void:
	add_to_group(TwoFingers.COVERS)
	_leave.visible = false
	_panel = _right_panel(280)
	_panel.name = "Cpr"
	_column = UiKit.vbox(6)
	_panel.add_child(_column)
	_title_label = UiKit.kicker("", 11)
	_column.add_child(_title_label)
	_strip = EcgStrip.new()
	_strip.name = "Monitor"
	_strip.custom_minimum_size = Vector2(0, UiKit.px(52))
	_column.add_child(_strip)
	var readouts := UiKit.hbox(10)
	_column.add_child(readouts)
	_gauge = DepthGauge.new()
	_gauge.name = "Depth"
	_gauge.custom_minimum_size = Vector2(UiKit.px(46), UiKit.px(90))
	readouts.add_child(_gauge)
	var numbers := UiKit.vbox(4)
	numbers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	readouts.add_child(numbers)
	_count = UiKit.label("", 22, UiKit.TEXT, UiKit.heavy_font())
	_count.name = "Count"
	numbers.add_child(_count)
	_rate = UiKit.label("", 14, UiKit.TEXT_SOFT, UiKit.heavy_font())
	_rate.name = "Rate"
	numbers.add_child(_rate)
	_hint = UiKit.label("", 12, UiKit.TEXT_SOFT)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(UiKit.px(240), 0)
	_column.add_child(_hint)
	_add_button("shout", "Shout and shake them", func() -> void: check("shout"))
	_add_button("help", "Call the crash team", func() -> void: check("help"))
	_add_button("breathing", "Look for breathing", func() -> void: check("breathing"))
	_add_button("begin", "Start pushing now", begin, false)
	_add_button("breathe", "Squeeze the bag", breathe)
	_add_button("pads", "Pads on", put_pads)
	_add_button("shock_yes", "Shock", func() -> void: decide(true))
	_add_button("shock_no", "No shock", func() -> void: decide(false), false)
	_add_button("shock", "Shock now", shock)
	_add_button("adrenaline", "Adrenaline, 1 mg", give_adrenaline, false)
	_add_button("keep_going", "Keep going", func() -> void: keep_going(true))
	_add_button("call_it", "Call it", func() -> void: keep_going(false), false)
	_sync()


func _add_button(key: String, text: String, action: Callable, primary: bool = true) -> void:
	var button := UiKit.primary_button(text, 38, 15) if primary else UiKit.ghost_button(text, 38, 15)
	button.name = key.capitalize().replace(" ", "")
	button.pressed.connect(action)
	_column.add_child(button)
	_buttons[key] = button


func _cpr() -> CprTask:
	return task as CprTask


## A button by key ("shout", "help", "breathing", "begin", "breathe", "pads",
## "shock_yes", "shock_no", "shock", "adrenaline", "keep_going", "call_it").
func button(key: String) -> Button:
	return _buttons.get(key)


## Where the chest is on screen (the middle of the scene if there's no
## camera yet), for a finger to hold.
func chest_on_screen() -> Vector2:
	var spot := station()
	var camera := view_camera()
	if spot != null and camera != null and not camera.is_position_behind(spot.global_position):
		return camera.unproject_position(spot.global_position)
	var area := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	return Vector2(area.x * 0.38, area.y * 0.55)


# --- What the doctor does (tests and the auto player call these too) -----------

func check(step: String) -> void:
	if not result_open():
		_cpr().check(step)
		_sync()


func begin() -> void:
	if not result_open():
		_cpr().begin()
		_sync()


func push(down: bool) -> void:
	if not result_open() and task != null:
		_cpr().press(down)
		if down:
			Feel.play("push_good" if _cpr().in_rhythm() else "push")
		_sync()


func breathe() -> void:
	if not result_open():
		_cpr().breathe()
		_sync()


func put_pads() -> void:
	if not result_open():
		_cpr().put_pads()
		_sync()


func decide(shock_it: bool) -> void:
	if not result_open():
		_cpr().decide_shock(shock_it)
		if _cpr().phase == "charging":
			Sfx.play(self, "charge", -8.0)
		_sync()


func shock() -> void:
	if not result_open():
		_cpr().shock()
		_sync()


func give_adrenaline() -> void:
	if not result_open():
		_cpr().give_adrenaline()
		_sync()


func keep_going(go_on: bool) -> void:
	if not result_open():
		_cpr().keep_going(go_on)
		_sync()


# --- Touches -------------------------------------------------------------------

func world_press(_screen_point: Vector2) -> void:
	if _pushing_phase():
		push(true)


func world_release(_screen_point: Vector2) -> void:
	push(false)


func _input(event: InputEvent) -> void:
	if task == null or result_open() or not event.is_action(&"push") or event.is_echo():
		return
	if event.is_pressed() and not _space_down and _pushing_phase():
		_space_down = true
		push(true)
		get_viewport().set_input_as_handled()
	elif not event.is_pressed() and _space_down:
		_space_down = false
		push(false)
		get_viewport().set_input_as_handled()


func _pushing_phase() -> bool:
	return task != null and _cpr().phase in ["check", "compress", "charging", "clear"]


func _tick(_delta: float) -> void:
	_sync()


func _hide_controls() -> void:
	_panel.visible = false


func _sync() -> void:
	var cpr := _cpr()
	if cpr == null or _panel == null:
		return
	var phase := cpr.phase
	var pushing := phase in ["compress", "charging", "clear"]
	_title_label.text = {
		"check": "The first ten seconds", "compress": "Compressions", "breaths": "Two breaths",
		"rhythm": "Rhythm check", "charging": "Charging", "clear": "Stand clear", "decide": "Your call",
	}.get(phase, "Arrest")
	_strip.visible = cpr.pads_on
	_strip.rhythm = cpr.rhythm
	_gauge.visible = pushing
	_gauge.chest = cpr.chest
	_gauge.depth = cpr.chest.depth
	_gauge.last_peak = cpr.chest.last_peak()
	_count.visible = pushing
	_count.text = "%d of %d" % [cpr.in_set, cpr.set_size()] if phase == "compress" else \
		("Hands off!" if phase == "clear" else "Keep pushing")
	var rate := cpr.chest.rate()
	_rate.visible = pushing and rate > 0.0
	_rate.text = "%d a minute" % int(round(rate))
	var good_rate := rate >= CprTask.RATE_FROM and rate <= CprTask.RATE_TO
	_rate.add_theme_color_override("font_color", UiKit.MINT if good_rate else UiKit.AMBER)
	match phase:
		"check":
			_hint.text = "Shout, call for help, look for breathing. Or just hold the screen to start pushing."
		"compress":
			_hint.text = "Hold to push. Lift to let it rise."
		"breaths":
			_hint.text = "One slow squeeze, then another."
		"rhythm":
			_hint.text = "Read the monitor." if cpr.pads_on else "The trolley's here."
		"charging":
			_hint.text = "Keep pushing while it charges."
		"clear":
			_hint.text = "Hands off the chest, then shock."
		"decide":
			_hint.text = "No pulse after every round."
		_:
			_hint.text = ""
	_show("shout", phase == "check" and not cpr.shouted)
	_show("help", phase == "check" and not cpr.called_help)
	_show("breathing", phase == "check")
	_show("begin", phase == "check")
	_show("breathe", phase == "breaths")
	_show("pads", phase == "rhythm" and not cpr.pads_on)
	_show("shock_yes", phase == "rhythm" and cpr.pads_on)
	_show("shock_no", phase == "rhythm" and cpr.pads_on)
	_show("shock", phase in ["charging", "clear"])
	(_buttons["shock"] as Button).disabled = phase != "clear"
	_show("adrenaline", cpr.trolley_here and not cpr.adrenaline_given and phase in ["compress", "rhythm"])
	_show("keep_going", phase == "decide" and cpr.can_keep_going())
	_show("call_it", phase == "decide")
	if phase != _shown_phase:
		_shown_phase = phase
		if phase == "breaths" or phase == "check":
			_space_down = false


func _show(key: String, on: bool) -> void:
	var button: Button = _buttons[key]
	button.visible = on and not task.finished


## The chest's depth: a bar that fills as it goes down, with the 5 to 6 cm
## band marked and the last push's peak as a tick.
class DepthGauge extends Control:
	var depth := 0.0
	var last_peak := 0.0
	## The chest being pushed (its band: a child's is shallower).
	var chest: SpringChest = null
	const MOST := 8.0

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var rect := Rect2(Vector2(size.x * 0.3, 0), Vector2(size.x * 0.4, size.y))
		draw_rect(rect, Color(1, 1, 1, 0.08))
		var good_from := chest.good_from if chest != null else SpringChest.GOOD_FROM
		var good_to := chest.good_to if chest != null else SpringChest.GOOD_TO
		var band_top := rect.position.y + rect.size.y * good_from / MOST
		var band_bottom := rect.position.y + rect.size.y * good_to / MOST
		draw_rect(Rect2(Vector2(0, band_top), Vector2(size.x, band_bottom - band_top)), Color(UiKit.MINT, 0.3))
		var fill := clampf(depth / MOST, 0.0, 1.0) * rect.size.y
		var colour := UiKit.MINT if depth >= good_from and depth <= good_to else (UiKit.CORAL if depth > good_to
			else UiKit.AMBER)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, fill)), colour)
		if last_peak > 0.0:
			var y := rect.position.y + clampf(last_peak / MOST, 0.0, 1.0) * rect.size.y
			draw_line(Vector2(0, y), Vector2(size.x, y), UiKit.TEXT, 2.0)


## The defibrillator's monitor: VF's chaos, a flat line, or a heartbeat.
class EcgStrip extends Control:
	var rhythm: int = CprTask.Rhythm.VF
	var _clock := 0.0

	func _process(delta: float) -> void:
		_clock += delta
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#071E22"))
		var points := PackedVector2Array()
		var middle := size.y * 0.55
		var steps := 90
		for index in steps + 1:
			var x := size.x * index / steps
			var t := _clock * 1.6 + float(index) / steps * 3.0
			var y := middle
			match rhythm:
				CprTask.Rhythm.VF:
					y += (sin(t * 23.0) * 0.5 + sin(t * 37.0 + 1.3) * 0.35 + sin(t * 11.0) * 0.3) * size.y * 0.28
				CprTask.Rhythm.ASYSTOLE:
					y += sin(t * 2.0) * size.y * 0.015
				_:
					var beat := fmod(t, 1.0)
					if beat > 0.18 and beat < 0.22:
						y -= size.y * 0.42 * sin((beat - 0.18) / 0.04 * PI)
					elif beat > 0.4 and beat < 0.55:
						y -= size.y * 0.1 * sin((beat - 0.4) / 0.15 * PI)
			points.append(Vector2(x, y))
		draw_polyline(points, Color("#7FE0C8"), 2.0, true)


func _urgent() -> bool:
	return true

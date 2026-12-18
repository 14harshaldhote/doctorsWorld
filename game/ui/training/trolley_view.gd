class_name TrolleyView
extends TrainingView
## A trolley run on screen (stage 30, physics), through the doctor's eyes
## behind the trolley. Hold anywhere on the corridor to push; while holding,
## slide left or right to steer; pull back towards you (or let go) to dig
## your heels in, still steering while you pull. On a Mac: the space bar
## pushes and the arrow keys (or A and D) steer.
##
## The small panel on the right: the clock against Bablu's time, how fast
## you're going, the patient on the monitor, and what you've bumped. Like
## an arrest, a run can't be left halfway: there's no Leave button.

## How far a finger slides, as a share of the screen's width, for a full turn,
## and how far back it pulls (a share of the height) to slow down.
const STEER_SLIDE := 0.13
const PULL_BACK := 0.07

var _panel: PanelContainer
var _clock: Label
var _par: Label
var _speed: Label
var _pulse: Label
var _bumps: Label
var _wet: Label
var _press_x := -1.0
var _press_y := 0.0
var _keys := {"push": false, "left": false, "right": false}


## How dark the corridor is on a power cut and on a night shift (the run's
## people stay plain to see).
const SHADE := {"dark": 0.58, "night": 0.3}


func _build() -> void:
	_leave.visible = false
	var shade := float(SHADE.get(_run().shape, 0.0))
	if shade > 0.0:
		var dark := ColorRect.new()
		dark.name = "Dark"
		dark.color = Color(0.0, 0.01, 0.04, shade)
		dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiKit.fill(dark)
		add_child(dark)
		move_child(dark, 0)
	_panel = _right_panel(210)
	_panel.name = "Run"
	var column := UiKit.vbox(4)
	_panel.add_child(column)
	column.add_child(UiKit.kicker("Trolley run", 11))
	_clock = UiKit.label("0.0 s", 28, UiKit.TEXT, UiKit.heavy_font())
	_clock.name = "Clock"
	column.add_child(_clock)
	_par = UiKit.label("Bablu's time: %d s" % int(TrolleyTask.PAR), 12, UiKit.TEXT_SOFT)
	column.add_child(_par)
	_speed = UiKit.label("", 15, UiKit.MINT, UiKit.heavy_font())
	_speed.name = "Speed"
	column.add_child(_speed)
	_pulse = UiKit.label("", 14, UiKit.TEXT, UiKit.heavy_font())
	_pulse.name = "Patient"
	column.add_child(_pulse)
	_bumps = UiKit.label("", 13, UiKit.TEXT_SOFT)
	_bumps.name = "Bumps"
	column.add_child(_bumps)
	_wet = UiKit.label("Wet floor: it slides", 13, UiKit.AMBER, UiKit.heavy_font())
	_wet.name = "Wet"
	_wet.visible = false
	column.add_child(_wet)
	_tick(0.0)


func _run() -> TrolleyTask:
	return task as TrolleyTask


func _kicker_text() -> String:
	return kicker_override if not kicker_override.is_empty() else "Casualty · Priya Nambiar"


func _tick(_delta: float) -> void:
	var run := _run()
	if run == null or _clock == null:
		return
	_clock.text = "%.1f s" % run.elapsed
	_clock.add_theme_color_override("font_color", UiKit.TEXT if run.elapsed <= TrolleyTask.PAR else UiKit.AMBER)
	var speed := run.velocity.length()
	_speed.text = "%.1f m/s" % speed if speed >= 0.05 else "Standing still"
	# The patient, getting no better while the trolley stands still.
	var pulse := 118 + int(run.elapsed * 1.2) + run.bumps.size() * 3
	var sats := maxi(84, 93 - int(run.elapsed / 6.0))
	_pulse.text = "Pulse %d · Sats %d%%" % [pulse, sats]
	_pulse.add_theme_color_override("font_color", UiKit.CORAL if sats <= 88 else UiKit.TEXT)
	var people := run.count("person")
	var things := run.count("thing") + run.count("wall") + run.count("rammed")
	if run.bumps.is_empty():
		_bumps.text = "Nothing bumped"
	else:
		var parts: Array[String] = []
		if people > 0:
			parts.append("%d %s" % [people, "person" if people == 1 else "people"])
		if things > 0:
			parts.append("%d %s" % [things, "thing" if things == 1 else "things"])
		_bumps.text = "Bumped: " + ", ".join(parts)
	_wet.visible = run.is_wet() and not run.finished
	_panel.visible = not result_open()


func _hide_controls() -> void:
	_panel.visible = false


# --- The doctor's hands (tests and the auto player call these too) ----------------

func push(on: bool) -> void:
	if task != null and not result_open():
		_run().push(on)


func steer(amount: float) -> void:
	if task != null and not result_open():
		_run().steer(amount)


func world_press(screen_point: Vector2) -> void:
	_press_x = screen_point.x
	_press_y = screen_point.y
	push(true)


func world_move(screen_point: Vector2) -> void:
	if _press_x < 0.0:
		return
	var area := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	steer((screen_point.x - _press_x) / maxf(1.0, area.x * STEER_SLIDE))
	push(screen_point.y - _press_y < area.y * PULL_BACK)


func world_release(_screen_point: Vector2) -> void:
	_press_x = -1.0
	push(false)
	steer(0.0)


func _input(event: InputEvent) -> void:
	if task == null or result_open() or event.is_echo():
		return
	var key := ""
	if event.is_action(&"push"):
		key = "push"
	elif event.is_action(&"steer_left"):
		key = "left"
	elif event.is_action(&"steer_right"):
		key = "right"
	if key.is_empty():
		return
	_keys[key] = event.is_pressed()
	push(bool(_keys["push"]))
	steer((1.0 if _keys["right"] else 0.0) - (1.0 if _keys["left"] else 0.0))
	get_viewport().set_input_as_handled()

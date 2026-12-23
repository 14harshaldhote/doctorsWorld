class_name AutoPlayer
extends RefCounted
## Plays a training task well, through its screen, the way a careful player
## would: in order, unhurried, aiming properly. Things in the 3D station (a
## vein, an instrument on the tray, a spot on the pad) are tapped on screen
## like a real finger would, so the picking is tested too.
##
## Operations can also be played badly on purpose: quality "shaky" is slow
## and makes a few mistakes, "bad" makes every mistake there is.
##
## Used by the tests' play-through of every station and by the screenshot
## tool to reach a moment in the middle of a task.
##
## Strict (the device audit, tools/device_audit.gd): every tap in the 3D
## scene, every drag and every button the robot presses goes in as a real
## mouse event at its place on the screen, through the scene's own input,
## so a target off the screen, under a panel or too close to another shows
## up in misses. The robot then does it directly, so the run goes on.

## Seconds between actions, so a watched run looks like play.
var pace := 0.3
## How many stitches to place along the cut.
var stitch_count := 10
## How well operations are played: "good", "shaky" or "bad".
var quality := "good"
## Physical surgery (physics part 3): every other stitch pulled tight with a
## drag, and the suction held by a finger in the wound, not the button.
var physical := false
var _finger_down := false
## Real mouse events for every touch (see above), and what didn't land.
var strict := false
var misses: Array[String] = []
## Real touches made when strict (taps, presses and buttons).
var touches := 0
var _wait := 0.2
## What the robot has already done in each moment of an operation.
var _done := {}
var _trace_t := -1.0


## One frame of play. Call before the view's tick().
func step(view: TrainingView, delta: float) -> void:
	if view.task == null or view.task.finished or view.result_open():
		var theatre := view as OperationView
		if theatre != null and theatre.inside != null and theatre.inside.waits():
			# A card about the room can come up just as the operation ends.
			_wait -= delta
			_get_about(theatre, theatre.task as OperationTask)
		if _run_down:
			# The run's over: the finger comes off the corridor.
			_run_down = false
			_up(view, _last_down)
		return
	_wait -= delta
	match view.task.id:
		"scrub":
			_scrub(view as ScrubView)
		"monitor":
			_monitor(view as MonitorView)
		"history":
			_history(view as HistoryView)
		"instruments":
			_instruments(view as InstrumentView)
		"iv":
			_iv(view as IvView)
		"stitch":
			_stitch(view as StitchView)
		"exam":
			_exam(view as ExamView)
		"scan":
			_scan(view as ScanView)
		"chart":
			_chart(view as ChartView)
		"triage":
			_triage(view as TriageView)
		"rota":
			_rota(view as RotaView)
		"crisis":
			_crisis(view as CrisisView)
		"cpr":
			_cpr(view as CprView, delta)
		"run":
			_trolley(view as TrolleyView)
		_:
			if view is OperationView:
				_operation(view as OperationView, delta)


# --- Trolley run (stage 30) ------------------------------------------------------

## A finger on the corridor, and where it went down.
var _run_down := false
var _run_from := Vector2.ZERO


## Drives a trolley run through the screen: a finger held on the corridor,
## slid sideways to steer and pulled back to slow down, lifted at the end.
## Badly: pushes flat out, straight, into whatever's there.
func _trolley(view: TrolleyView) -> void:
	var run := view.task as TrolleyTask
	var drive := trolley_drive(run) if quality != "bad" else [true, 0.0]
	var area := view.get_viewport().get_visible_rect().size
	var point := Vector2(area.x * 0.36, area.y * 0.52)
	if not _run_down:
		if not bool(drive[0]) and run.velocity.length() < 0.05 and run.front().y > TrolleyTask.LENGTH - TrolleyTask.STOP_ZONE:
			return
		_down(view, point, "the corridor")
		_run_down = true
		_run_from = point
	var x := _run_from.x + float(drive[1]) * area.x * TrolleyView.STEER_SLIDE * 0.98
	var y := _run_from.y + (0.0 if bool(drive[0]) else area.y * TrolleyView.PULL_BACK * 1.5)
	_drag_to(view, Vector2(x, y))


## What a careful driver does now: [push (bool), steer (-1 to 1)]. Looks
## seven metres ahead for the lane with the most room (crossers where
## they'll be by then, the door gaps), steers for it, eases off when
## everything's blocked (people step aside for a slow trolley) and stops in
## the box at the end.
static func trolley_drive(run: TrolleyTask) -> Array:
	var front := run.front()
	var speed := run.velocity.length()
	var best_x := 0.0
	var best := -INF
	for lane: float in [-0.85, -0.6, -0.3, 0.0, 0.3, 0.6, 0.85]:
		var room := 9.0
		for thing in run.obstacles:
			if not TrolleyTask.solid(thing):
				continue
			var where: Vector2 = thing["at"]
			var ahead := where.y - front.y
			if ahead < -2.2 or ahead > 7.0:
				continue
			var x := where.x
			if thing["state"] == "walk" and thing["kind"] == "crosser":
				x += (thing["v"] as Vector2).x * maxf(0.0, ahead) / maxf(1.0, speed)
			room = minf(room, absf(lane - x) - float(thing["r"]) - TrolleyTask.BODY_R)
		room = minf(room, TrolleyTask.HALF - absf(lane) - TrolleyTask.BODY_R + 0.1)
		for door_y: float in TrolleyTask.DOORS:
			if door_y - front.y > -2.2 and door_y - front.y < 4.0:
				room = minf(room, TrolleyTask.DOOR_HALF - absf(lane) - TrolleyTask.BODY_R + 0.1)
		var score := room - absf(lane - run.at.x) * 0.12
		if score > best:
			best = score
			best_x = lane
	var steer := clampf((atan2(best_x - run.at.x, 3.0) - run.heading) * 2.6, -1.0, 1.0)
	var target := TrolleyTask.TOP if best >= 0.05 else 1.4
	var braking := speed * speed / (2.0 * TrolleyTask.HEELS) + 0.3
	if front.y + braking >= TrolleyTask.LENGTH - TrolleyTask.STOP_ZONE * 0.5:
		target = 0.0
	return [speed < target, steer]


# --- Code blue (stage 29) --------------------------------------------------------

## Holding the chest: whether a finger is down, and the time left in this
## part of the push.
var _cpr_down := false
var _cpr_clock := 0.0
var _cpr_phase := ""


## Runs an arrest: the check, thirty and two at about 110 a minute, the
## pads, the right call at the monitor, hands off to shock, adrenaline when
## it's due, and keeps going when asked. "bad": shallow, slow, no help
## called, the wrong call every time, and calling it at the first chance.
func _cpr(view: CprView, delta: float) -> void:
	var cpr := view.task as CprTask
	var good := quality != "bad"
	var point := view.chest_on_screen()
	if cpr.phase != _cpr_phase:
		# New buttons: give them a moment on screen before a finger goes in.
		_cpr_phase = cpr.phase
		_wait = maxf(_wait, minf(pace, 0.2))
	match cpr.phase:
		"check":
			if not _act():
				return
			if good and not cpr.called_help:
				_press(view.button("help"), "Call the crash team")
			elif good and not cpr.shouted:
				_press(view.button("shout"), "Shout and shake them")
			elif good:
				_press(view.button("breathing"), "Look for breathing")
			else:
				_down(view, point, "the chest")
				_cpr_down = true
				_cpr_clock = _hold_time()
		"compress", "charging":
			if not _cpr_down and cpr.phase == "compress" and good and _adrenaline_now(cpr) \
					and view.button("adrenaline").visible:
				_press(view.button("adrenaline"), "Adrenaline")
				_cpr_clock = 0.2
				return
			_cpr_clock -= delta
			if _cpr_clock > 0.0:
				return
			if _cpr_down:
				_up(view, point)
				_cpr_down = false
				_cpr_clock = 0.27 if good else 0.55
			else:
				_down(view, point, "the chest")
				_cpr_down = true
				_cpr_clock = _hold_time()
		"clear":
			if _cpr_down:
				_up(view, point)
				_cpr_down = false
				_cpr_clock = 0.3
				return
			_cpr_clock -= delta
			if _cpr_clock <= 0.0 and cpr.chest.depth <= SpringChest.COUNTED and _act():
				_press(view.button("shock"), "Shock now")
		"breaths":
			if _cpr_down:
				_up(view, point)
				_cpr_down = false
			if cpr.since_breath > CprTask.BREATH_GAP + 0.15 and _act():
				_press(view.button("breathe"), "Squeeze the bag")
		"rhythm":
			if _cpr_down:
				_up(view, point)
				_cpr_down = false
			if not _act():
				return
			if not cpr.pads_on:
				_press(view.button("pads"), "Pads on")
				return
			var shockable := cpr.rhythm == CprTask.Rhythm.VF
			var shock := shockable if good else not shockable
			_press(view.button("shock_yes" if shock else "shock_no"), "Shock" if shock else "No shock")
		"decide":
			if not _act():
				return
			if good and cpr.can_keep_going():
				_press(view.button("keep_going"), "Keep going")
			else:
				_press(view.button("call_it"), "Call it")


func _hold_time() -> float:
	return 0.25 if quality != "bad" else 0.14


## Adrenaline is due: a flat line from the first round, or VF after the
## second shock.
func _adrenaline_now(cpr: CprTask) -> bool:
	return not cpr.adrenaline_given and cpr.trolley_here and (cpr.rhythm == CprTask.Rhythm.ASYSTOLE or cpr.shocks >= 2)


func _act() -> bool:
	if _wait > 0.0:
		return false
	_wait = pace
	return true


func _scrub(view: ScrubView) -> void:
	var scrub := view.task as ScrubTask
	if scrub.stage == 2:
		var next := scrub.next_expected()
		if next == "rinse":
			if not view.holding.is_empty():
				view.release()
				_wait = pace
			elif _act():
				view.press("rinse")
			return
		if view.holding == next:
			return
		if not view.holding.is_empty():
			view.release()
			_wait = pace * 0.5
			return
		if _act():
			view.hold(next)
		return
	if _act():
		view.press(scrub.next_expected())


func _monitor(view: MonitorView) -> void:
	var monitor := view.task as MonitorTask
	if monitor.phase == "learn":
		if not _act():
			return
		for kind: String in Vitals.KINDS:
			if kind not in monitor.learned:
				view.pick(kind)
				return
		view.show_patients()
	elif monitor.phase == "quiz" and not monitor.revealing:
		# A second to read the screen, then answer.
		if monitor.time_left > MonitorTask.ROUND_TIME - 1.0:
			return
		var right := monitor.answer_now()
		if right == "none":
			view.all_fine()
		else:
			view.pick(right)


func _history(view: HistoryView) -> void:
	if not _act():
		return
	var history := view.task as HistoryTask
	for weight: String in ["key", "useful"]:
		for entry in history.questions:
			var question_id := str(entry.get("id", ""))
			if str(entry.get("weight", "")) == weight and not history.is_asked(question_id):
				view.ask(question_id)
				return
	view.done_asking()


## Checks a drug chart like a careful senior: every wrong line, for the
## right reason, then signs. "shaky" misses the last mistake and doubts one
## right line; "bad" gives a wrong reason for each and signs after two.
func _chart(view: ChartView) -> void:
	if not _act():
		return
	var chart := view.task as ChartTask
	var wrong := chart.mistakes()
	var plan: Array = []
	match quality:
		"shaky":
			plan = wrong.slice(0, wrong.size() - 1)
			for entry in chart.lines:
				if not bool(entry["wrong"]):
					plan.append(str(entry["id"]))
					break
		"bad":
			plan = wrong.slice(0, 2)
		_:
			plan = wrong
	for line_id: String in plan:
		if chart.is_flagged(line_id):
			continue
		if chart.selected != line_id:
			view.pick(line_id)
			return
		var entry := chart.line(line_id)
		var reason := str(entry.get("reason", "dose"))
		if not bool(entry["wrong"]):
			reason = "dose"
		elif quality == "bad":
			var accepted: Array = [reason] + (entry.get("also", []) as Array)
			for other: String in ChartTask.REASONS:
				if other not in accepted:
					reason = other
					break
		view.flag(reason)
		return
	view.sign()


## Sorts casualties by the rules: each check START needs, in order, then the
## right tag, then sends them in. "shaky" checks one sign too many on
## everyone and tags the last casualty a colour too calm; "bad" tags on looks
## alone (loud ones red, quiet ones green) without checking.
func _triage(view: TriageView) -> void:
	if not _act():
		return
	var triage := view.task as TriageTask
	var untagged: Array = []
	for entry in triage.casualties:
		if not triage.tags.has(str(entry["id"])):
			untagged.append(entry)
	if untagged.is_empty():
		view.send()
		return
	var entry: Dictionary = untagged[0]
	var casualty_id := str(entry["id"])
	if triage.selected != casualty_id:
		view.pick(casualty_id)
		return
	if quality != "bad":
		var plan: Array = TriageTask.needed_checks(entry)
		if quality == "shaky":
			for extra: String in TriageTask.CHECKS:
				if extra not in plan and triage.can_check(casualty_id, extra):
					plan = plan + [extra]
					break
		for check: String in plan:
			if triage.can_check(casualty_id, check):
				view.check_sign(check)
				return
	var tag := str(entry["truth"])
	if quality == "bad":
		tag = "green" if bool(entry.get("walk", false)) or str(entry.get("looks", "")).contains("quiet") else "red"
	elif quality == "shaky" and untagged.size() == 1 and tag == "red":
		tag = "yellow"
	view.give_tag(tag)


## Plans strike cover: each patient in turn, most demanding first, with the
## person the rota's own answer gives them, then signs. "shaky" puts one
## patient with the wrong person; "bad" deals patients out in turn, like
## cards, whatever the rules say.
func _rota(view: RotaView) -> void:
	if not _act():
		return
	var rota := view.task as RotaTask
	var waiting: Array = rota.patients.filter(func(p: Dictionary) -> bool: return not rota.assigned.has(str(p["id"])))
	if waiting.is_empty():
		view.sign()
		return
	waiting.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return RotaTask._demand(a) > RotaTask._demand(b) or (RotaTask._demand(a) == RotaTask._demand(b) and str(a["id"]) < str(b["id"])))
	var entry: Dictionary = waiting[0]
	var patient_id := str(entry["id"])
	if rota.selected != patient_id:
		view.pick(patient_id)
		return
	var with := str(rota.solution.get(patient_id, ""))
	if quality == "bad":
		with = str(rota.staff[rota.assigned.size() % rota.staff.size()]["id"])
	elif quality == "shaky" and rota.assigned.size() == 0:
		# The heaviest patient goes to whoever can't take them.
		for member in rota.staff:
			var trial := rota.assigned.duplicate()
			trial[patient_id] = str(member["id"])
			if not RotaTask.breaks(rota.patients, rota.staff, trial).is_empty():
				with = str(member["id"])
				break
	view.give_to(with)


## Answers a crisis one tap at a time: the right answer to every step;
## "shaky" gets the last step wrong, "bad" gets every step wrong.
func _crisis(view: CrisisView) -> void:
	if not _act():
		return
	var crisis := view.task as CrisisTask
	var step := crisis.current()
	var wrong := quality == "bad" or (quality == "shaky" and crisis.step_index == crisis.steps.size() - 1)
	var want: Variant = crisis_wrong_answer(step) if wrong else CrisisTask.right_answer(step)
	match crisis.kind():
		"one":
			if str(crisis.picked) != str(want):
				view.pick(str(want))
				return
		"each":
			for item_id: String in (want as Dictionary):
				if crisis.choice_of(item_id) != str(want[item_id]):
					view.assign(item_id, str(want[item_id]))
					return
		"some":
			for item_id: Variant in (want as Array):
				if not crisis.is_picked(str(item_id)):
					view.toggle(str(item_id))
					return
	view.confirm()


## An answer to a crisis step that is certainly wrong.
static func crisis_wrong_answer(step: Dictionary) -> Variant:
	var right: Variant = CrisisTask.right_answer(step)
	match str(step.get("kind", "one")):
		"one":
			for option: Dictionary in step.get("options", []):
				if str(option["id"]) != str(right):
					return str(option["id"])
		"each":
			var given := {}
			for item_id: String in (right as Dictionary):
				var other := ""
				for choice: Dictionary in step.get("choices", []):
					if str(choice["id"]) != str(right[item_id]) and not choice.has("limit"):
						other = str(choice["id"])
						break
				given[item_id] = other
			return given
		"some":
			if step.has("values"):
				# Only the worst job: the one that costs points.
				var worst := ""
				var lowest := 999
				for item: Dictionary in step.get("items", []):
					var value := int((step["values"] as Dictionary).get(str(item["id"]), 0))
					if value < lowest:
						lowest = value
						worst = str(item["id"])
				return [worst]
			for item: Dictionary in step.get("items", []):
				if str(item["id"]) not in (right as Array):
					return [str(item["id"])]
	return right


## Examines like a careful doctor: a bleed first, then gentle places
## before sore ones, every finding that matters, then the right answer.
## "shaky" presses the sore spot first and skips one finding; "bad" also
## wastes time and picks a wrong answer.
func _exam(view: ExamView) -> void:
	if not _act():
		return
	var exam := view.task as ExamTask
	if exam.phase == "decide":
		var pick := exam.right_diagnosis()
		if quality == "bad":
			for entry in exam.diagnoses:
				if not bool(entry.get("right", false)):
					pick = str(entry.get("id", ""))
					break
		view.decide(pick)
		return
	var order: Array[String] = []
	for entry in exam.spots:
		if str(entry.get("act", "")) == "pressure":
			order.append(str(entry.get("id", "")))
	var sore_first := quality != "good"
	for pass_name: String in ["first", "gentle", "key", "useful", "none"]:
		for entry in exam.spots:
			var spot_id := str(entry.get("id", ""))
			if spot_id in order:
				continue
			var weight := str(entry.get("weight", ""))
			var take := false
			match pass_name:
				"first":
					take = sore_first and bool(entry.get("sore", false))
				"gentle":
					take = bool(entry.get("gentle", false))
				"key":
					take = weight == "key"
				"useful":
					take = weight == "useful" and quality == "good"
				"none":
					take = weight == "none" and quality == "bad"
			if take:
				order.append(spot_id)
	if quality != "good":
		# Misses the last finding that matters.
		for index in range(order.size() - 1, -1, -1):
			if str(exam.spot(order[index]).get("weight", "")) == "key" and str(exam.spot(order[index]).get("act", "")) == "":
				order.remove_at(index)
				break
	for spot_id in order:
		if not exam.is_examined(spot_id):
			# Taps the patient's body where the spot is, like a finger.
			var point: Variant = view.spot_point(spot_id)
			var cam := view.view_camera()
			var dot := view.spot_button(spot_id)
			if strict and dot != null and dot.is_visible_in_tree():
				# A finger goes for the dot.
				_press(dot, "exam spot %s's dot" % spot_id)
			elif point != null and cam != null and view.spot_at(cam.unproject_position(point as Vector3)) == spot_id:
				_click(view, cam.unproject_position(point as Vector3), "exam spot " + spot_id)
			else:
				_miss(view, "exam spot %s can't be tapped on the screen" % spot_id)
				view.examine(spot_id)
			return
	view.ready_to_decide()


## Reads the film: zoom in on the object, the side view, a moment's
## thought, then the answer. "bad" answers from the front view alone.
func _scan(view: ScanView) -> void:
	if not _act():
		return
	var scan := view.task as ScanTask
	if quality == "bad":
		view.answer("coin" if scan.right_answer() != "coin" else "battery")
		return
	if not scan.looked_zoom:
		if scan.view != "front":
			view.show_view("front")
		elif not scan.zoomed:
			view.zoom()
		return
	if not scan.looked_side:
		view.show_view("side")
		return
	if scan.elapsed < 4.5:
		return
	view.answer(scan.right_answer())


func _instruments(view: InstrumentView) -> void:
	var tray := view.task as InstrumentTask
	if tray.revealing:
		# A moment to read the next one.
		_wait = pace * 2.5
		return
	if not _act():
		return
	if tray.part == "call":
		var button := view.ring.button_for(tray.wanted)
		if button != null:
			_press(button, "ring button " + tray.wanted)
			return
	var trolley := view.station() as InstrumentTrolley
	var camera := view.view_camera()
	if trolley != null and camera != null:
		var point := camera.unproject_position(trolley.instrument_point(tray.wanted))
		if trolley.instrument_at(camera, point) == tray.wanted:
			_click(view, point, "instrument " + tray.wanted)
			return
	_miss(view, "instrument %s can't be tapped on the screen" % tray.wanted)
	view.pick(tray.wanted)


func _iv(view: IvView) -> void:
	var iv := view.task as IvTask
	match iv.phase:
		"vein":
			if not _act():
				return
			var arm := view.station() as ArmPad
			var camera := view.view_camera()
			if arm != null and camera != null:
				var point := camera.unproject_position(arm.vein_point("forearm"))
				if arm.vein_at(camera, point) == "forearm":
					_click(view, point, "the vein")
					return
			_miss(view, "the vein can't be tapped on the screen")
			view.pick_vein("forearm")
		"angle":
			if not _act():
				return
			if absf(iv.angle - 22.0) > 0.5:
				view.set_angle(22.0)
			else:
				view.insert()
		"steady":
			# Push back against the wobble every frame.
			view.drag(-iv.offset * UiKit.px(IvView.PIXELS_PER_MM) * 0.5)


func _stitch(view: StitchView) -> void:
	if not _act():
		return
	var stitch := view.task as StitchTask
	if stitch.stitches.size() >= stitch_count:
		view.tie_off()
		return
	var t := 0.05 + 0.9 * stitch.stitches.size() / (stitch_count - 1.0)
	var target := stitch.point_at(t)
	var pad := view.station() as SuturePad
	var camera := view.view_camera()
	if pad != null and camera != null:
		var point := camera.unproject_position(pad.pad_point_world(target))
		var found: Variant = pad.pad_point(camera, point)
		if found != null and (found as Vector2).distance_to(target) < 0.3:
			_click(view, point, "a stitch on the pad")
			return
	_miss(view, "the suture pad can't be tapped there")
	view.place(target)


# --- Operations -----------------------------------------------------------

func _operation(view: OperationView, delta: float) -> void:
	var op := view.task as OperationTask
	_lift_finger(view, op)
	# A card about the room comes first: between two steps it holds up the
	# operation as well.
	if view.inside != null and view.inside.waits():
		_get_about(view, op)
		return
	if op.busy() or _get_about(view, op):
		return
	match op.phase:
		"timeout":
			if _act():
				var line := op.timeout_line()
				view.answer(str(line["right"]) if quality == "good" else "confirm")
		"call":
			_op_call(view, op)
		"act":
			_op_act(view, op, delta)
		"decide":
			if not _act():
				return
			var key := "decide" + op.step
			var tries := int(_done.get(key, 0))
			_done[key] = tries + 1
			var wrong := op.wrong_options()
			var answer := op.right_option()
			if quality == "bad" and not wrong.is_empty():
				answer = str(wrong[mini(1, wrong.size() - 1)])
			elif quality == "shaky" and tries == 0 and not wrong.is_empty():
				answer = str(wrong[0])
			view.answer(answer)
		"count":
			if not _act():
				return
			var tries := int(_done.get("count", 0))
			_done["count"] = tries + 1
			var missing := op.swab_missing and not op.swab_found
			if quality == "bad":
				view.answer("close")
			elif quality == "shaky" and tries == 0:
				view.answer("recount")
			else:
				view.answer("look" if missing else "close")
		"search":
			if _act():
				var tries := int(_done.get("search", 0))
				_done["search"] = tries + 1
				_tap_target(view, op, "bowel" if quality == "bad" and tries < 2 else "swab")


## In the theatre seen from the doctor's own eyes (InsideTheatre): puts it
## down, walks and turns to where the work is. True while there is any of
## that to do.
func _get_about(view: OperationView, op: OperationTask) -> bool:
	var inside := view.inside
	if inside == null:
		return false
	if inside.waits():
		if _act():
			if inside.card != null:
				_press(inside.card.first(), "the card about the room")
			else:
				_click(view, view.size / 2.0, "the floor")
		return true
	if inside.view.blend < 1.0 or inside.view.on_the_way():
		return true
	if op.phase in ["act", "search"] and not (inside.at_the_table() and inside.in_view(InsideTheatre.WOUND)):
		_follow_sign(view, "table")
		return true
	return false


func _follow_sign(view: OperationView, which: String) -> void:
	var button := view.inside.bar.button(which)
	if not button.visible:
		_miss(view, "no sign to the %s" % which)
		view.inside._on_sign(which)
	elif _act():
		_press(button, "the sign \"%s\"" % button.text)


## Fetches an instrument by hand: to the trolley, asking first when it is
## above the doctor's badge, and a tap on the thing itself.
func _fetch(view: OperationView, tool: String) -> void:
	var inside := view.inside
	if inside.asking and not inside.may_take(tool):
		_wait = 0.0
		_follow_sign(view, "ask")
		return
	var there := inside.trolley.instrument_point(tool)
	if not inside.reaches(tool) or not inside.in_view(there):
		_wait = 0.0
		_follow_sign(view, "trolley")
		return
	_click(view, view.view_camera().unproject_position(inside.transform * there), "the %s on the trolley" % tool)


func _op_call(view: OperationView, op: OperationTask) -> void:
	var key := "call%s%d" % [op.step, op.calls]
	# In the theatre itself a pick takes a moment to reach the tray.
	var wrong_picks := int(_done.get(key, 0)) if view.inside == null else op.wrong_this_call
	match quality:
		"shaky":
			if op.call_time < 2.2 or not _act():
				return
		"bad":
			if op.call_time < 1.0 or not _act():
				return
		_:
			if not _act():
				return
	var pick := op.wanted
	if (quality == "shaky" and wrong_picks == 0) or quality == "bad":
		var tray: Array = op.procedure.get("tray", Instruments.ALL)
		var others: Array = tray.filter(func(item: String) -> bool:
			return item != op.wanted and item not in ["suction", "swab"])
		pick = str(others[(wrong_picks + op.calls) % others.size()])
	if view.inside != null:
		_fetch(view, pick)
		return
	_done[key] = wrong_picks + 1
	var button := view.ring.button_for(pick)
	if button != null and view.ring.visible:
		_press(button, "ring button " + pick)
	else:
		_miss(view, "no ring button for %s" % pick)
		view.call_for(pick)


func _op_act(view: OperationView, op: OperationTask, delta: float) -> void:
	var key := "act%s%d" % [op.step, op.calls]
	var tries := int(_done.get(key, 0))
	match op.action:
		"trace":
			_op_trace(view, op, delta)
		"hold":
			if physical and op.in_hand == "suction" and _suction_by_finger(view, op):
				return
			if not op.holding:
				if _act():
					view.hold()
				return
			var early := (quality == "shaky" and tries < 1) or (quality == "bad" and tries < 3)
			if early and op.hold_time >= 0.9:
				_done[key] = tries + 1
				view.release()
		"tap":
			if not _act():
				return
			_done[key] = tries + 1
			var miss := (quality == "shaky" and tries == 0 and op.step == "find") or (quality == "bad" and tries < 4)
			var traps: Dictionary = op._data(op.step).get("traps", {})
			var slip := str(traps.keys()[0]) if not traps.is_empty() else "bowel"
			_tap_target(view, op, slip if miss else op.target)
		"fill":
			var aim := 13.5
			if quality == "bad":
				aim = 18.0
			elif quality == "shaky" and op.fill_tries == 0:
				aim = 9.0
			if not op.holding:
				if _act():
					view.hold()
				return
			if op.fill_level >= aim:
				view.release()
		"stitch":
			if not _act():
				return
			var full := op.stitch_target()
			var wanted := {"good": full, "shaky": maxi(2, full - 2), "bad": maxi(2, full - 3)}
			var count := int(wanted.get(quality, full))
			if op.stitches.size() >= count:
				view.tie_off()
				return
			var t := 0.08 + 0.84 * op.stitches.size() / maxf(1.0, count - 1.0)
			var spot := op.guide_point(t)
			if quality != "good":
				spot += op.guide_direction(t).orthogonal() * (0.45 if op.stitches.size() % 2 == 0 else -0.3)
			if physical and op.stitches.size() % 2 == 1:
				_pull_stitch(view, op, spot, t)
			else:
				_tap_skin(view, op, spot)


## A stitch pulled tight: down on the cut, a drag towards the doctor about a
## full pull (a little short or long on a worse day), then up.
func _pull_stitch(view: OperationView, op: OperationTask, spot: Vector2, _t: float) -> void:
	var from: Variant = _skin_screen(view, spot)
	var reach := {"good": 1.0, "shaky": 0.8, "bad": 0.45}
	var away := spot + Vector2(0.0, OperationTask.PULL_FULL * float(reach.get(quality, 1.0)))
	var table := view.station() as OperatingTable
	var camera := view.view_camera()
	if from == null or table == null or camera == null:
		_miss(view, "a stitch spot is off the skin on screen")
		op.place_stitch(spot)
		return
	var to := camera.unproject_position(table.skin_world(away))
	_down(view, from as Vector2, "a stitch to pull tight")
	_drag_to(view, (from as Vector2).lerp(to, 0.5))
	_drag_to(view, to)
	var before := op.stitches.size()
	_up(view, to)
	if strict and op.stitches.size() == before and op.stitch_tears == 0:
		_miss(view, "a pulled stitch didn't go in (from %s to %s)" % [(from as Vector2).round(), to.round()])


## The suction held by a finger on the pool's deep side and kept there until
## it's clear. False when there's no pool to hold it in (use the button).
func _suction_by_finger(view: OperationView, op: OperationTask) -> bool:
	var table := view.station() as OperatingTable
	var camera := view.view_camera()
	if table == null or camera == null or table.physics == null or table.physics.pool == null:
		return false
	var point := camera.unproject_position(table.skin_world(table.physics.pool.deepest(), 0.006))
	if not _finger_down:
		if not _act():
			return true
		_finger_down = true
		_down(view, point, "the suction held in the wound")
		if strict and not op.holding:
			_miss(view, "a finger in the wound didn't hold the suction on")
			view.hold()
		return true
	_drag_to(view, point)
	return true


## Lifts a finger left down on the wound once its moment is over.
func _lift_finger(view: TrainingView, op: OperationTask) -> void:
	if _finger_down and not (op.phase == "act" and op.action == "hold"):
		_finger_down = false
		_up(view, _last_down)


## Draws the incision over a second or so, wobbling with quality.
func _op_trace(view: OperationView, op: OperationTask, delta: float) -> void:
	var wobble := {"good": 0.12, "shaky": 0.55, "bad": 1.1}
	var reach := 1.0 if quality == "good" else (0.92 if quality == "shaky" else 0.75)
	if not op.tracing:
		if not _act():
			return
		_trace_t = 0.0
		var start := _trace_spot(op, 0.0, float(wobble[quality]))
		var point: Variant = _skin_screen(view, start)
		if point != null:
			_down(view, point as Vector2, "the start of the cut")
		else:
			_miss(view, "the start of the cut is off the skin on screen")
		if not op.tracing:
			if strict and point != null:
				_miss(view, "pressing at the start of the cut didn't start it")
			op.trace_begin(start)
		return
	_trace_t = minf(reach, _trace_t + delta * 1.1)
	var spot := _trace_spot(op, _trace_t, float(wobble[quality]))
	var screen: Variant = _skin_screen(view, spot)
	var before := op.trace.size()
	if screen != null:
		_drag_to(view, screen as Vector2)
	if op.trace.size() == before:
		op.trace_to(spot)
	if _trace_t >= reach:
		_up(view, screen as Vector2 if screen != null else _last_down)
		_wait = pace


func _trace_spot(op: OperationTask, t: float, wobble: float) -> Vector2:
	return op.guide_point(t) + op.guide_direction(t).orthogonal() * wobble * sin(t * 9.0)


func _skin_screen(view: OperationView, spot: Vector2) -> Variant:
	var table := view.station() as OperatingTable
	var camera := view.view_camera()
	if table == null or camera == null:
		return null
	var point := camera.unproject_position(table.skin_world(spot))
	var back: Variant = table.skin_point(camera, point)
	if back == null or (back as Vector2).distance_to(spot) > 0.3:
		return null
	return point


func _tap_skin(view: OperationView, op: OperationTask, spot: Vector2) -> void:
	var point: Variant = _skin_screen(view, spot)
	if point != null:
		_click(view, point, "a stitch on the skin")
	else:
		_miss(view, "a stitch spot is off the skin on screen")
		op.place_stitch(spot)


func _tap_target(view: OperationView, op: OperationTask, which: String) -> void:
	var table := view.station() as OperatingTable
	var camera := view.view_camera()
	if table != null and camera != null:
		var point := camera.unproject_position(table.target_point(which))
		if table.target_at(camera, point, op) == which:
			_click(view, point, "%s (%s)" % [which, op.step])
			return
	_miss(view, "%s (%s) can't be tapped on the screen" % [which, op.step])
	op.tap(which)


# --- Real touches (strict) ---------------------------------------------------------

var _last_down := Vector2.ZERO


## A tap at a point on the screen: through the scene's input when strict.
func _click(view: TrainingView, point: Vector2, what: String) -> void:
	if not strict:
		view.world_tap(point)
		return
	var problem := place_problem(view, point)
	if not problem.is_empty():
		_miss(view, "%s: %s" % [what, problem])
	var heard := view.heard
	var viewport := view.get_viewport()
	touches += 1
	push_mouse(viewport, point, true)
	push_mouse(viewport, point, false)
	if view.heard == heard:
		_miss(view, "%s: a click at %s didn't reach the scene%s" % [what, point.round(), _covered_by(viewport, point)])
		view.world_tap(point)


## The start of a drag.
func _down(view: TrainingView, point: Vector2, what: String) -> void:
	_last_down = point
	if not strict:
		view.world_press(point)
		return
	var problem := place_problem(view, point)
	if not problem.is_empty():
		_miss(view, "%s: %s" % [what, problem])
	var heard := view.heard
	touches += 1
	push_mouse(view.get_viewport(), point, true)
	if view.heard == heard:
		_miss(view, "%s: a press at %s didn't reach the scene%s" % [what, point.round(),
			_covered_by(view.get_viewport(), point)])
		view.world_press(point)


func _drag_to(view: TrainingView, point: Vector2) -> void:
	if not strict:
		view.world_move(point)
		return
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = point
	motion.global_position = point
	motion.relative = point - _last_down
	_last_down = point
	view.get_viewport().push_input(motion, true)


func _up(view: TrainingView, point: Vector2) -> void:
	if not strict:
		view.world_release(point)
		return
	push_mouse(view.get_viewport(), point, false)


## A button pressed the way a finger would, when strict.
func _press(button: BaseButton, what: String) -> void:
	if not strict:
		button.pressed.emit()
		return
	var problem := button_problem(button)
	var fired := [false]
	var note := func() -> void: fired[0] = true
	button.pressed.connect(note)
	var centre := button.get_global_rect().get_center()
	touches += 1
	push_mouse(button.get_viewport(), centre, true)
	push_mouse(button.get_viewport(), centre, false)
	if button.pressed.is_connected(note):
		button.pressed.disconnect(note)
	if not fired[0]:
		_miss(button, "%s didn't take a click%s" % [what, ": " + problem if not problem.is_empty() else ""])
		button.pressed.emit()


func _miss(node: Node, text: String) -> void:
	if not strict:
		return
	var where := ""
	if node is TrainingView and (node as TrainingView).task != null:
		var task := (node as TrainingView).task
		where = task.id
		if task is OperationTask:
			where = "%s %s/%s" % [str((task as OperationTask).procedure.get("id", "op")), (task as OperationTask).step,
				(task as OperationTask).phase]
	var size := node.get_viewport().get_visible_rect().size if node.is_inside_tree() else Vector2.ZERO
	misses.append("[%s @ %dx%d] %s" % [where, int(size.x), int(size.y), text])


static func push_mouse(viewport: Viewport, point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.position = point
	event.global_position = point
	viewport.push_input(event, true)


## Two fingers on the glass from two points to two others, sent the way a
## phone sends them: through the engine's front door, where the first finger
## also becomes a mouse, so whatever lies on top gets its say.
static func push_fingers(viewport: Viewport, from: Array[Vector2], to: Array[Vector2], steps: int = 12) -> void:
	var glass := viewport.get_final_transform()
	for index in 2:
		_push_finger(index, true, glass * from[index])
	for step in steps:
		for index in 2:
			var drag := InputEventScreenDrag.new()
			drag.index = index
			drag.position = glass * from[index].lerp(to[index], (step + 1.0) / steps)
			drag.relative = drag.position - glass * from[index].lerp(to[index], float(step) / steps)
			Input.parse_input_event(drag)
			Input.flush_buffered_events()
	for index in 2:
		_push_finger(index, false, glass * to[index])


static func _push_finger(index: int, down: bool, at: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = down
	touch.position = at
	Input.parse_input_event(touch)
	Input.flush_buffered_events()


## The control a pointer at this point lands on (it moves the pointer there).
static func control_at(viewport: Viewport, point: Vector2) -> Control:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	viewport.push_input(motion, true)
	return viewport.gui_get_hovered_control()


static func _covered_by(viewport: Viewport, point: Vector2) -> String:
	var over := control_at(viewport, point)
	return " (under %s)" % _path(over) if over != null else ""


## What's wrong with a touch at this point: off the screen, in the notch or
## the home bar's strip, or under a panel. "" when it's fine.
static func place_problem(node: Node, point: Vector2) -> String:
	var visible := node.get_viewport().get_visible_rect()
	if not visible.has_point(point):
		return "off the screen at %s" % point.round()
	if not safe_rect(node).has_point(point):
		return "in the notch or home bar strip at %s" % point.round()
	return ""


## The part of the screen clear of the notch and the home bar.
static func safe_rect(node: Node) -> Rect2:
	var visible := node.get_viewport().get_visible_rect()
	var insets := UiKit.safe_insets()
	return Rect2(visible.position + Vector2(insets.x, insets.y),
		visible.size - Vector2(insets.x * 2.0, insets.y + insets.z))


## What's wrong with a button a finger should reach: out of the safe area
## (where nothing scrolls it back) or under another control. "" when fine.
static func button_problem(button: Control) -> String:
	var rect := button.get_global_rect()
	var reach := safe_rect(button).grow(1.0)
	var scroller := _scroller_of(button)
	if scroller != null:
		# In a scrolling list: only the part showing counts, and only it must
		# be clear of the edges.
		rect = rect.intersection(scroller.get_global_rect())
		if rect.size.x < 2.0 or rect.size.y < 2.0:
			return ""
	if not reach.encloses(rect):
		return "outside the safe area (%s, screen %s)" % [_rect_text(rect), _rect_text(reach)]
	var over := control_at(button.get_viewport(), rect.get_center())
	if over == null:
		return "nothing takes a touch at its middle"
	var node: Node = over
	while node != null and node != button:
		if node is Control and (node as Control).mouse_filter == Control.MOUSE_FILTER_STOP and node != over:
			break
		node = node.get_parent()
	if node != button:
		return "covered by %s" % _path(over)
	return ""


## Every button showing under a node that a finger can't reach, with why.
static func audit_buttons(top: Node) -> Array[String]:
	var found: Array[String] = []
	for child in top.find_children("*", "BaseButton", true, false):
		var button := child as BaseButton
		if not button.is_visible_in_tree() or button.disabled or button.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if _fading(button):
			continue
		var problem := button_problem(button)
		if not problem.is_empty():
			found.append("%s \"%s\": %s" % [_path(button), _button_text(button), problem])
	return found


## Every scrolling list showing that has more than fits: a finger drag that
## starts anywhere on it must reach the list (nothing inside stops the press,
## see TouchScroll), and a mouse wheel or a trackpad swipe over it must move
## it. Each check puts the list back where it was.
static func audit_scrolls(top: Node) -> Array[String]:
	var found: Array[String] = []
	for child in top.find_children("*", "ScrollContainer", true, false):
		var scroll := child as ScrollContainer
		if not scroll.is_visible_in_tree() or _fading(scroll) or scroll.get_global_rect().size.y < 4.0:
			continue
		var bar := scroll.get_v_scroll_bar()
		var vertical := scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
		if not vertical or bar.max_value - bar.page <= 2.0:
			continue
		for inner in scroll.find_children("*", "Control", true, false):
			var control := inner as Control
			if control.is_visible_in_tree() and TouchScroll.blocks_drag(control):
				found.append("%s: stops a finger drag in the list %s" % [_path(control), _path(scroll)])
				break
		found.append_array(_wheel_problems(scroll))
	return found


static func _wheel_problems(scroll: ScrollContainer) -> Array[String]:
	var found: Array[String] = []
	var viewport := scroll.get_viewport()
	var rect := scroll.get_global_rect()
	var point := scroll.get_global_transform_with_canvas() * (rect.size / 2.0)
	var reached := [false]
	var hear := func(_event: InputEvent) -> void: reached[0] = true
	scroll.gui_input.connect(hear)
	var start := scroll.scroll_vertical
	scroll.scroll_vertical = 0
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.factor = 1.0
	wheel.position = point
	wheel.global_position = point
	viewport.push_input(wheel)
	# A wheel turn is a press and a release, as from a real mouse: a press
	# left hanging keeps the list holding the mouse, and the next click goes
	# to the list instead of the button under it.
	var lift := wheel.duplicate() as InputEventMouseButton
	lift.pressed = false
	viewport.push_input(lift)
	var after_wheel := scroll.scroll_vertical
	scroll.scroll_vertical = 0
	var swipe := InputEventPanGesture.new()
	swipe.delta = Vector2(0, 2)
	swipe.position = point
	viewport.push_input(swipe)
	var after_swipe := scroll.scroll_vertical
	scroll.scroll_vertical = start
	scroll.gui_input.disconnect(hear)
	# Nothing reached the list at all: something else is in front of it,
	# which the button check reports.
	if not bool(reached[0]) and after_wheel == 0 and after_swipe == 0:
		return found
	if after_wheel <= 0:
		found.append("%s: a mouse wheel doesn't move the list" % _path(scroll))
	if after_swipe <= 0:
		found.append("%s: a trackpad swipe doesn't move the list" % _path(scroll))
	return found


static func _fading(control: Control) -> bool:
	var node: Node = control
	while node is CanvasItem:
		if (node as CanvasItem).modulate.a < 0.6 or (node as CanvasItem).self_modulate.a < 0.05 and node == control:
			return true
		node = node.get_parent()
	return false


static func _scroller_of(control: Control) -> ScrollContainer:
	var node := control.get_parent()
	while node != null:
		if node is ScrollContainer:
			return node as ScrollContainer
		node = node.get_parent()
	return null


static func _button_text(button: BaseButton) -> String:
	if button is Button and not (button as Button).text.is_empty():
		return (button as Button).text.left(40)
	for label in button.find_children("*", "Label", true, false):
		if not (label as Label).text.is_empty():
			return (label as Label).text.left(40)
	return button.name


static func _path(node: Node) -> String:
	if node == null:
		return "nothing"
	var names := PackedStringArray()
	var at := node
	for depth in 4:
		if at == null or at is Window:
			break
		names.insert(0, str(at.name))
		at = at.get_parent()
	return "/".join(names)


static func _rect_text(rect: Rect2) -> String:
	return "%d,%d %dx%d" % [int(rect.position.x), int(rect.position.y), int(rect.size.x), int(rect.size.y)]

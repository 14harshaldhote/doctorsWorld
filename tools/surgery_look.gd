extends SceneTree
## Physical surgery (physics part 3), played in Theatre 2 with real frames:
## Rohit's appendectomy after a delay, so it has burst. The robot plays the
## time-out and the calls; this tool cuts (the skin dents under the blade),
## holds the suction with a finger in the pus and steers it to the deep side,
## and pulls each stitch tight by dragging (one too hard, so it snaps).
## Saves a picture of each moment and checks each one did what it should.
##
##   xvfb-run -a godot --path . --resolution 1688x780 -s res://tools/surgery_look.gd -- OUT_DIR
##
## Without a display (--headless) it runs the checks and skips the pictures.

var _theatre: Theatre
var _out := ""
var _phase := "start"
var _clock := 0.0
var _bot := AutoPlayer.new()
var _failed := 0
var _shots := {}
var _deepest_dent := 0.0
var _most_pool := 0.0
var _pulls := 0
var _pull_from := Vector2.ZERO
var _pull_to := Vector2.ZERO
var _tore := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.day = 3
	doctor.opening_seen = true
	doctor.created = true
	_theatre = Theatre.new(doctor)
	root.add_child(_theatre)


func _expect(ok: bool, what: String) -> void:
	print("%s %s" % ["  ok  " if ok else "  FAIL", what])
	if not ok:
		_failed += 1


func _shot(name: String) -> void:
	if _out.is_empty() or _shots.has(name) or DisplayServer.get_name() == "headless":
		return
	_shots[name] = true
	var path := "%s/%s.png" % [_out, name]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("  saved %s" % path)


func _op() -> OperationTask:
	return _theatre.operation


func _view() -> OperationView:
	return _theatre.view as OperationView


func _table() -> OperatingTable:
	return _view().station() as OperatingTable if _view() != null else null


func _screen(spot: Vector2, lift: float = 0.004) -> Vector2:
	return _view().view_camera().unproject_position(_table().at(OperatingTable.skin_local(spot, lift)))


var _told := 0.0


func _process(delta: float) -> bool:
	_clock += delta
	_told += delta
	if _phase == "start" and _theatre.view == null and _clock > 0.2:
		# The theatre is ready after its first frame.
		Autoplay.skip_to(_theatre, "operation", ["rohit_delayed"], 90)
		return false
	if _told > 3.0 and _view() != null:
		_told = 0.0
		print("  .. %s: step %s, phase %s, action %s, in hand %s" % [_phase, _op().step, _op().phase, _op().action, _op().in_hand])
	if _view() == null:
		return false
	var op := _op()
	var table := _table()
	match _phase:
		"start":
			if op.step == "incision" and op.phase == "act":
				_phase = "cut"
				_clock = 0.0
				_view().world_press(_screen(op.guide_point(0.0)))
				return false
		"cut":
			var t := clampf(_clock / 2.2, 0.0, 1.0)
			_view().world_move(_screen(op.guide_point(t)))
			if op.tracing:
				_deepest_dent = maxf(_deepest_dent, table.physics.sheet.depth_at(table.tip_spot()))
			if t > 0.5:
				_shot("01_cut_dents_the_skin")
			if t >= 1.0:
				_view().world_release(_screen(op.guide_point(1.0)))
				_expect(_deepest_dent > 0.1, "the skin gave under the blade (%.2f cm)" % _deepest_dent)
				_phase = "to_burst"
			return false
		"to_burst":
			if op.step == "burst" and op.phase == "act" and op.in_hand == "suction" and table.physics.pool != null:
				_phase = "pus"
				_clock = 0.0
				return false
		"pus":
			_most_pool = maxf(_most_pool, table.physics.pool.share())
			if _clock > 0.8:
				_shot("02_pus_pooled_in_the_wound")
				_view().world_press(_screen(table.physics.pool.deepest(), 0.008))
				_expect(op.holding, "a finger in the pus holds the suction on")
				_phase = "suck"
				_clock = 0.0
			return false
		"suck":
			if table.physics.pool != null:
				# Follow the deepest part, the way a hand chases it.
				_view().world_move(_screen(table.physics.pool.deepest(), 0.008))
			if _clock > 1.0:
				_shot("03_suction_steered_into_the_deep_side")
			if "burst" in op.done_steps:
				_view().world_release(Vector2.ZERO)
				_expect(true, "held long enough, the pus is cleared")
				_phase = "to_close"
			return false
		"to_close":
			if op.action == "stitch" and op.phase == "act":
				_phase = "pull"
				_clock = 0.0
				_begin_pull()
				return false
		"pull":
			var t := clampf(_clock / 0.7, 0.0, 1.0)
			if not op.pull.is_empty():
				_view().world_move(_screen(_pull_from.lerp(_pull_to, t), 0.004))
				if _pulls == 1 and t > 0.85:
					_shot("04_thread_pulled_tight")
				if _pulls == 2 and t > 0.7 and not op.pull.is_empty():
					_shot("05_too_hard")
				if t < 1.0:
					return false
				_view().world_release(_screen(_pull_to, 0.004))
			# That pull is over: tied, or torn through.
			if _pulls == 2 and not _tore:
				_tore = true
				_expect(op.stitch_tears == 1, "pulled much too far, it cut through")
				_shot("06_snapped")
			if op.stitches.size() >= op.stitch_target():
				_shot("07_stitched")
				_view().tie_off()
				_phase = "end"
				_clock = 0.0
				return false
			_clock = 0.0
			_begin_pull()
			return false
		"end":
			if _view().result_open() or _clock > 20.0:
				_shot("08_done")
				_expect(op.stitch_tears == 1 and op.stitches.size() >= op.stitch_target(),
					"all in: %d stitches, %d torn, %d loose" % [op.stitches.size(), op.stitch_tears, op.stitch_loose])
				_expect(_most_pool > 0.5, "the pus filled the wound first (%.2f)" % _most_pool)
				print("PASS" if _failed == 0 else "FAIL (%d)" % _failed)
				quit(0 if _failed == 0 else 1)
				return true
			return false
	if _phase in ["start", "to_burst", "to_close", "end"]:
		_bot.step(_view(), delta)
	if _clock > 400.0:
		print("FAIL: stuck in %s" % _phase)
		quit(1)
		return true
	return false


## The next stitch: down on the cut, then a drag towards the doctor, a full
## pull, except the second one, which goes much too far.
func _begin_pull() -> void:
	var op := _op()
	_pulls += 1
	var placed := op.stitches.size()
	var t := 0.1 + 0.8 * placed / maxf(1.0, op.stitch_target() - 1.0)
	_pull_from = op.guide_point(clampf(t, 0.05, 0.95))
	var reach := OperationTask.PULL_FULL * (2.0 if _pulls == 2 else 1.0)
	_pull_to = _pull_from + Vector2(0.4, reach)
	_view().world_press(_screen(_pull_from, 0.004))

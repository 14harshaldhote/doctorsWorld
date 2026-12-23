extends SceneTree
## Ward 4's story patients from the doctor's own eyes (1.38.0), in pictures:
## a talk, a history or an examination of the story, stepped to with the
## button, once on the drawn ward and once ("room") with a pretend phone
## camera in a pretend room ("home": with a wall and a sofa, "outside":
## under the canopy).
##
##   xvfb-run -a godot --path . --resolution 1688x780 -s res://tools/round_look.gd -- OUT_DIR DAY:BEAT[,DAY:BEAT...] [room [home] [outside]] [iphone] [all]
##
## "all" goes on through the beat's tasks and its last talk.

const STEP := 1.0 / 30.0
const Screens := preload("res://tools/screenshots.gd")

var _out := ""
var _ward: Ward
var _link: FakeTableLink
var _args: PackedStringArray
var _day := 0
var _beat := ""
var _count := 0


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	_out = _args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	if "iphone" in _args:
		UiKit.inset_override = Vector3(UiKit.px(47), 0, UiKit.px(21))
	SettingsPanel.save_path = ""
	WardFeelings.hold = true
	WardTalk.hold = true
	seed(7)
	_play.call_deferred()


func _pretend_room() -> void:
	_link = FakeTableLink.new()
	_link.flat = Rect2(-6, -6, 12, 12)
	if "home" in _args:
		_link.walls = [[Vector2(-2.0, -3.0), Vector2(-2.0, 3.0)], [Vector2(-2.0, -2.5), Vector2(4.0, -2.5)]]
		_link.things = [AABB(Vector3(0.3, 0, -2.15), Vector3(1.7, 0.45, 0.65)), AABB(Vector3(0.3, 0, -2.4), Vector3(1.7, 0.85, 0.25))]
		_link.ground = [[Rect2(0.3, -2.15, 1.7, 0.65), 0.45]]
	TableView.link_override = _link


func _run(seconds: float) -> void:
	for index in int(seconds / STEP):
		if _link != null:
			_link.take(false)
		_ward.update(STEP)
	if _link != null:
		_link.take(true)
	_ward.update(STEP)
	await process_frame
	_ward.update(0.0)


func _shot(name: String) -> void:
	for index in 3:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%02d_%s_%s.png" % [_out, _count, _beat, name])
	_count += 1
	print("saved ", _beat, " ", name)


func _press(button: Button) -> void:
	if button == null or not button.is_visible_in_tree():
		print("NOT THERE: ", button.name if button != null else "a button")
		return
	button.pressed.emit()


## Stands somewhere of the bed's own and looks at a place of it.
func _go(at: Vector3, look: Vector3, seconds: float = 0.6) -> void:
	var inside := _ward.rounds
	if _link == null:
		inside.view.stand(at, look)
		await _run(seconds)
		return
	var turned := Basis(Vector3.UP, inside.view.facing)
	var from := _link.at.origin
	var to := inside.view.anchor + turned * Vector3(at.x, 1.6 if at.y == 0.0 else at.y, at.z)
	var frames := int(maxf(seconds, from.distance_to(to) / 0.7) / STEP)
	for frame in frames:
		_link.hold_at(from.lerp(to, (frame + 1.0) / frames), inside.view.anchor + turned * look, frame > frames - 3)
		_ward.update(STEP)
	await _run(0.3)
	if inside.keeper.card != null:
		print("STOPPED: ", inside.view.guard.stopped)
		await _run(1.0)
		_press(inside.keeper.card.button("carry_on"))
		await _run(0.3)


func _put_down() -> void:
	var inside := _ward.rounds
	if inside.keeper.card != null:
		await _shot("where")
		_press(inside.keeper.card.button("outside" if "outside" in _args else "inside"))
		await _run(0.2)
		_press(inside.keeper.card.button("clear"))
	_link.said = "seeing"
	for frame in 110:
		_link.hold_at(Vector3(sin(frame * 0.1) * 0.05, 1.6, 1.6), Vector3(0, 0, 0.3), frame > 105)
		_ward.update(STEP)
	await _shot("find_the_floor")
	inside.tap(root.get_visible_rect().size / 2.0)
	await _run(0.5)


## Taps on until the doctor has something to say, or it is over.
func _listen(lines: int) -> void:
	for index in lines:
		if not _ward.is_talking() or _ward.talk_ui.is_choosing():
			return
		_ward.talk_ui.finish_typing()
		_ward.talk_ui.tap()
		await _run(1.2)


func _talk(name: String) -> void:
	var picked := 0
	for index in 40:
		if not _ward.is_talking():
			return
		if _ward.talk_ui.is_choosing():
			_ward.talk_ui.finish_typing()
			await _run(0.3)
			await _shot(name + "_reply")
			_ward.story.choose(0)
			picked += 1
			await _run(1.5)
		else:
			await _listen(1)


func _task() -> void:
	var inside := _ward.rounds
	await _run(2.5)
	if _ward.view is HistoryView:
		await _go(InsideRound.BEFORE_THEM, inside.face_point())
		await _shot("history")
		var history := _ward.view.task as HistoryTask
		for entry in history.questions.slice(0, 2):
			(_ward.view as HistoryView).ask(str(entry["id"]))
			await _run(2.0)
		await _shot("history_answer")
		(_ward.view as HistoryView).done_asking()
	elif _ward.view is ExamView:
		if _link != null:
			await _go(Vector3(0.1, 0, 0.95), Vector3(-0.3, 0.85, 0))
		await _shot("exam")
		var exam := _ward.view.task as ExamTask
		for entry in exam.spots.slice(0, 2):
			var id := str(entry["id"])
			var there := inside.to_local((_ward.view as ExamView).spot_point(id))
			if _link != null:
				await _go(there + Vector3(0.05, 0.42, 0.28), there, 1.2)
				await _run(1.0)
				print("leaned in on ", id, ": ", exam.is_examined(id))
			else:
				(_ward.view as ExamView).examine(id)
				await _run(0.6)
			await _shot("exam_" + id)
		(_ward.view as ExamView).ready_to_decide()
		await _run(0.4)
		await _shot("exam_decide")
		(_ward.view as ExamView).decide(str(exam.diagnoses[0]["id"]))
	await _run(4.0)
	if _ward.view != null and _ward.view.result_open():
		await _shot("result")
		_ward.view.done_pressed.emit()
	await _run(1.0)


func _play_beat() -> void:
	var doctor: PlayerProfile = Screens.sample_profile_on_ward(_day, ["beds_checked", "casualty_intro", "rider_treated"])
	GameSettings.current.bedside = false
	_ward = Ward.new(doctor)
	root.add_child(_ward)
	_ward.set_process(false)
	await process_frame
	_ward.skip_to(_beat)
	await _run(0.3)
	if _ward.mode == "walk":
		_ward.player.position = _ward.bed(_ward._go_place()).mark("side")
		_ward.go_to(_ward._go_place())
	await _run(2.5)
	await _shot("usual")
	if _ward.rounds == null:
		_press(_ward._to_bed)
	var inside := _ward.rounds
	if inside == null:
		print("NO ROUND for ", _beat, " at ", _ward._go_place(), " mode ", _ward.mode)
		return
	if _link != null and inside.view.looking() or inside.keeper.card != null:
		await _put_down()
	await _run(1.0)
	await _shot("first")
	if "quick" not in _args:
		await _go(Vector3(0.75, 0, 1.55), Vector3(-0.2, 0.95, -0.2))
		await _shot("round_the_bed")
		await _go(Vector3(1.6, 0, 1.2), Vector3(-0.5, 0.9, -0.3))
		await _shot("from_the_foot")
	await _go(inside._you(), inside.face_point())
	if _link != null and inside.relative != null:
		await _run(3.0)
		var where := inside.to_local(inside.relative.global_position)
		print("relative at ", where, " sitting ", inside.relative.sitting, " seat ", inside._seat)
		await _go(Vector3(0.2, 0, 1.0) if where.z < 0.0 else Vector3(where.x + 1.7, 0, where.z + 0.4), where + Vector3(0, 0.8, 0))
		await _shot("relative")
		await _go(inside._you(), inside.face_point())
	if _link != null:
		var low := inside._you() + Vector3(0, 1.12, 0)
		await _go(low, inside.face_point(), 1.0)
		await _run(2.2)
	else:
		_press(inside.bar.button("sit"))
		await _run(4.0)
	await _shot("sat_down")
	if _link == null and inside.seated:
		_press(inside.bar.button("sit"))
		inside.sit_down(false)
		inside.view.go_to(inside._you(), inside.face_point())
		await _run(1.0)
	else:
		await _go(inside._you(), inside.face_point())
	await _talk("talk")
	if "all" in _args:
		while _ward.view != null:
			await _task()
		await _run(1.0)
		await _shot("after")
		await _talk("after")
		await _run(1.0)
		await _shot("then")


func _play() -> void:
	if "room" in _args:
		_pretend_room()
	for one in _args[1].split(","):
		_day = int(one.get_slice(":", 0))
		_beat = one.get_slice(":", 1)
		await _play_beat()
		_ward.queue_free()
		await process_frame
		if _link != null:
			_pretend_room()
	quit()

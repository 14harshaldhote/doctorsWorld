extends SceneTree
## A casualty patient seen from the doctor's own eyes (1.37.0), in pictures:
## stepped to from their card, asked, listened to and sent for tests with
## real touches, once in the drawn cubicle and once ("room") with a pretend
## phone camera in a pretend room ("home": with a wall and a sofa,
## "outside": at a health camp).
## "floor": somebody's heart stops, and they lie on the player's own floor.
##
##   xvfb-run -a godot --path . --resolution 1688x780 -s res://tools/cubicle_look.gd -- OUT_DIR [room [home] [outside] [floor]] [iphone]

const STEP := 1.0 / 30.0
const Screens := preload("res://tools/screenshots.gd")

var _out := ""
var _ward: Ward
var _link: FakeTableLink


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	if "iphone" in args:
		UiKit.inset_override = Vector3(UiKit.px(47), 0, UiKit.px(21))
	SettingsPanel.save_path = ""
	WardFeelings.hold = true
	WardTalk.hold = true
	seed(7)
	if "room" in args:
		_link = FakeTableLink.new()
		_link.flat = Rect2(-6, -6, 12, 12)
		if "home" in args:
			# A wall to the left and a sofa across the room.
			_link.walls = [[Vector2(-2.0, -3.0), Vector2(-2.0, 3.0)], [Vector2(-2.0, -2.5), Vector2(4.0, -2.5)]]
			_link.things = [AABB(Vector3(0.3, 0, -2.15), Vector3(1.7, 0.45, 0.65)), AABB(Vector3(0.3, 0, -2.4), Vector3(1.7, 0.85, 0.25))]
			_link.ground = [[Rect2(0.3, -2.15, 1.7, 0.65), 0.45]]
		TableView.link_override = _link
	_play.call_deferred()


func _run(seconds: float) -> void:
	for index in int(seconds / STEP):
		_ward.update(STEP)
	await process_frame
	_ward.update(0.0)


func _shot(name: String) -> void:
	for index in 3:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("saved ", name)


func _wide_shot(name: String) -> void:
	_ward.bedside.screen.visible = false
	_ward.hud.visible = false
	await _shot(name)


func _press(button: Button) -> void:
	if button == null or not button.is_visible_in_tree():
		print("NOT THERE: ", button.name if button != null else "a button")
		return
	button.pressed.emit()


## Stands somewhere of the bed's own and looks at a place of it.
func _go(at: Vector3, look: Vector3, seconds: float = 0.8) -> void:
	var inside := _ward.bedside
	if _link == null:
		inside.view.stand(at, look)
		await _run(seconds)
		return
	var turned := Basis(Vector3.UP, inside.view.facing)
	var from := _link.at.origin
	var to := inside.view.anchor + turned * Vector3(at.x, 1.58 if at.y == 0.0 else at.y, at.z)
	# Nobody hurries across a real floor.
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


## A heart stops on the benches: the fall in casualty, then the floor here.
func _play_code() -> void:
	var inside := _ward.bedside
	var who: ShiftPatient
	for one in _ward.shift.waiting():
		if _ward.casualty.seat_of(one) >= 0 and one.special.is_empty():
			who = one
	who.special_arrest = _ward.shift.minute
	# Time only passes at a bedside when something is done there.
	_press(inside.bar.button("ask"))
	await _run(0.5)
	_press(inside.bar.pick("pain"))
	var fell := 0
	for frame in 1200:
		_link.take(false)
		_ward.update(STEP)
		await physics_frame
		fell += 1 if _ward.code_patient != null else 0
		if fell == 24:
			await _shot("20_the_fall")
		if _ward.view is CprView:
			break
	print("minute ", _ward.shift.minute, " mode ", _ward.mode, " kneeling ", inside.kneeling, " waits ", inside.waits())
	var turned := Basis(Vector3.UP, inside.view.facing)
	var chest := inside.view.anchor + turned * (inside.global_transform.affine_inverse() * _ward.cpr_spot.global_position)
	var out := turned * Vector3(0, 0, 1)
	var head := turned * Vector3(-1, 0, 0)
	for look: Array in [["21_on_your_floor", chest + out * 1.5 + Vector3(0, 1.6, 0), chest - head * 0.2], \
			["22_kneeling", chest + out * 0.62 + Vector3(0, 0.95, 0), chest + head * 0.12],
			["23_from_the_feet", chest + out * 0.9 - head * 1.7 + Vector3(0, 1.5, 0), chest]]:
		var from := _link.at.origin
		var frames := int(maxf(0.6, from.distance_to(look[1]) / 0.6) / STEP)
		for frame in frames:
			_link.hold_at(from.lerp(look[1], (frame + 1.0) / frames), look[2], frame > frames - 3)
			_ward.update(STEP)
		await _run(0.4)
		await _shot(look[0])
		if inside.keeper.card != null:
			print("STOPPED: ", inside.view.guard.stopped)
			await _run(1.0)
			_press(inside.keeper.card.button("carry_on"))
			await _run(0.3)
			await _shot(look[0] + "_again")
	var bot := AutoPlayer.new()
	bot.pace = 0.25
	_link.hold_at(chest + out * 0.62 + Vector3(0, 0.95, 0), chest + head * 0.12)
	var done := {}
	for frame in 9000:
		var seen := _ward.view as CprView
		if seen == null:
			break
		var task := seen.task as CprTask
		_link.take(frame % 20 == 0)
		_ward.update(STEP)
		if not task.finished:
			bot.step(seen, STEP)
		if frame % 15 == 0:
			await process_frame
		if task.phase == "compress" and task.chest.depth > 4.0 and not done.has("push"):
			done["push"] = true
			await _shot("24_pushing")
		if task.pads_on and not done.has("pads"):
			done["pads"] = true
			await _shot("25_the_pads")
		if seen.result_open():
			await _shot("26_the_result")
			seen.done_pressed.emit()
			break
	await _run(2.0)
	print("after: mode ", _ward.mode, " kneeling ", inside.kneeling, " waits ", inside.waits())
	_link.hold_at(chest + out * 1.6 + Vector3(0, 1.6, 0), chest + Vector3(0, 0.8, 0))
	await _run(2.0)
	await _shot("27_after")


func _play() -> void:
	var doctor: PlayerProfile = Screens.sample_profile_on_ward(12, ["beds_checked", "casualty_intro"])
	_ward = Ward.new(doctor)
	root.add_child(_ward)
	_ward.set_process(false)
	await process_frame
	Screens._into_casualty(_ward)
	await _run(1.0)
	while _ward.shift.waiting().size() < 3:
		_ward.shift.patients.append(_ward.shift.make_patient(["renal_colic", "heart_attack", "appendicitis"][_ward.shift.waiting().size()]))
	await _run(1.0)
	var waiting := _ward.shift.waiting()
	var first: ShiftPatient = waiting[0]
	for one in waiting:
		if not one.company.is_empty():
			first = one
	_ward.see_patient(first)
	await _run(6.0)
	await _shot("00_the_card")
	_press(_ward.panel.button("Bedside"))
	var inside := _ward.bedside
	if _link != null:
		inside.keeper.card.button("outside" if "outside" in OS.get_cmdline_user_args() else "inside").pressed.emit()
		await _run(0.2)
		await _shot("00_the_list")
		inside.keeper.card.button("clear").pressed.emit()
		_link.said = "seeing"
		for frame in 110:
			_link.hold_at(Vector3(sin(frame * 0.1) * 0.05, 1.6, 1.6), Vector3(0, 0, 0.3), frame > 105)
			_ward.update(STEP)
		await _shot("00_find_the_floor")
		inside.tap(root.get_visible_rect().size / 2.0)
	await _run(1.2)
	await _go(Vector3(0.25, 0, 1.15), Vector3(-0.35, 0.95, 0))
	await _shot("01_your_patient")
	await _go(Vector3(1.0, 0, 1.9), Vector3(0, 0.8, 0))
	await _shot("02_from_the_foot")
	if "floor" in OS.get_cmdline_user_args():
		await _play_code()
		quit()
		return
	_press(inside.bar.button("ask"))
	await _run(1.0)
	await _go(Vector3(-0.35, 0, 0.95), Vector3(-0.6, 0.95, -0.1))
	await _shot("03_what_to_ask")
	_press(inside.bar.pick("pain"))
	await _run(1.6)
	await _shot("04_the_answer")
	await _run(12.0)
	if _link != null:
		await _go(Vector3(-0.3, 1.5, 0.45), Vector3(-0.35, 0.95, 0.0), 1.2)
		await _run(1.4)
	else:
		_press(inside.bar.button("listen"))
		await _run(1.2)
	await _shot("05_listening")
	await _run(3.0)
	await _shot("06_what_you_find")
	await _run(14.0)
	await _go(InsideCubicle.LAYOUTS[0]["at"], inside.stage.item_point("urine"))
	await _shot("07_the_trolley")
	inside.order("bloods")
	inside.order("ecg")
	await _go(InsideCubicle.LAYOUTS[0]["at"], inside.stage.item_point("ecg"))
	await _shot("08_sent")
	inside.read(true)
	await _run(0.6)
	await _shot("09_the_chart")
	inside.read(false)
	await _run(0.2)
	_press(inside.bar.other)
	await _run(0.6)
	await _go(Vector3(0.2, 0, 1.6), Vector3(0.6, 0.9, 0))
	await _shot("10_who_is_next")
	var next := inside.who_is_next()
	if "home" in OS.get_cmdline_user_args():
		next = next.filter(func(one: Array) -> bool: return not _ward.shift.by_id(int(one[0])).company.is_empty())
	_press(inside.bar.pick(str(next[0][0])))
	await _run(0.5)
	await _go(Vector3(0.25, 0, 1.15), Vector3(-0.35, 0.95, 0))
	await _shot("11_the_next_one")
	if "home" in OS.get_cmdline_user_args():
		await _go(Vector3(-0.2, 0, 1.9), Vector3(1.0, 0.75, -0.9))
		await _run(2.5)
		inside.screen.visible = false
		_ward.hud.visible = false
		await _wide_shot("13_at_home")
		_link.bright = 90.0
		_link.lamp = 2700.0
		await _go(Vector3(1.35, 0, 1.75), Vector3(-0.35, 0.75, -0.9), 4.0)
		await _wide_shot("14_at_night")
	elif _link != null:
		await _go(Vector3(0.9, 0, 1.7), Vector3(2.9, 1.1, -0.35))
		await _run(2.5)
		await _shot("12_the_queue")
	quit()

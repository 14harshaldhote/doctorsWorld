extends SceneTree
## A casualty patient seen from the doctor's own eyes (1.37.0), in pictures:
## stepped to from their card, asked, listened to and sent for tests with
## real touches, once in the drawn cubicle and once ("room") with a pretend
## phone camera in a pretend room ("outside": at a health camp).
##
##   xvfb-run -a godot --path . --resolution 1688x780 -s res://tools/cubicle_look.gd -- OUT_DIR [room [outside]] [iphone]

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


func _play() -> void:
	var doctor: PlayerProfile = Screens.sample_profile_on_ward(12, ["beds_checked", "casualty_intro"])
	_ward = Ward.new(doctor)
	root.add_child(_ward)
	_ward.set_process(false)
	await process_frame
	Screens._into_casualty(_ward)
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
	_press(inside.bar.pick(str(next[0][0])))
	await _run(0.5)
	await _go(Vector3(0.25, 0, 1.15), Vector3(-0.35, 0.95, 0))
	await _shot("11_the_next_one")
	if _link != null:
		await _go(Vector3(0.9, 0, 1.7), Vector3(2.9, 1.1, -0.35))
		await _run(2.5)
		await _shot("12_the_queue")
	quit()

extends SceneTree
## The operating theatre from the doctor's own eyes (1.35.0), in pictures:
## Rohit's appendix as an intern, walked and tapped through with real
## touches, once in the drawn theatre and once ("room") with a pretend
## phone camera in a pretend room.
##
##   xvfb-run -a godot --path . --resolution 1688x780 -s res://tools/inside_look.gd -- OUT_DIR [room] [iphone]
##
## "big" is the largest text size, and "safety" stops after the cards about
## the player's own room.

const STEP := 1.0 / 30.0

var _out := ""
var _theatre: Theatre
var _link: FakeTableLink
var _safety := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	if "iphone" in args:
		UiKit.inset_override = Vector3(UiKit.px(47), 0, UiKit.px(21))
	SettingsPanel.save_path = ""
	_safety = "safety" in args
	if "big" in args:
		GameSettings.current.text_size = GameSettings.TEXT_SIZE_NAMES.size() - 1
	if "room" in args:
		_link = FakeTableLink.new()
		_link.flat = Rect2(-4, -4, 8, 8)
		TableView.link_override = _link
	_play.call_deferred()


func _view() -> OperationView:
	return _theatre.view as OperationView


func _run(seconds: float) -> void:
	for index in int(seconds / STEP):
		_theatre.update(STEP)
	await process_frame
	_theatre.update(0.0)


func _shot(name: String) -> void:
	for index in 3:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("saved ", name)


func _tap(at: Vector2) -> void:
	_theatre.view.world_press(at)
	_theatre.view.world_release(at)
	_theatre.view.world_tap(at)


func _hold_phone(eye: Vector3, look: Vector3) -> void:
	if _link != null:
		_link.hold_at(eye, look)


## Walks with the phone, as somebody would: from where it is to a place.
func _walk(to: Vector3, look: Vector3, seconds: float) -> void:
	var from := _link.at.origin
	var frames := int(seconds / STEP)
	for frame in frames:
		_link.hold_at(from.lerp(to, (frame + 1.0) / frames), look, frame > frames - 3)
		_theatre.update(STEP)
	await process_frame


## The real room showing through as they walk, and each reason to stop.
func _own_room(inside: InsideTheatre) -> void:
	await _walk(Vector3(1.2, 1.6, 1.4), Vector3(4.0, 0.6, 1.0), 1.4)
	await _shot("walking")
	for why: String in InsideTheatre.data()["safety"]["stops"]:
		inside.view.guard.stopped = why
		await _run(0.6)
		await _shot("stop_" + why)
		inside.card.button("carry_on").pressed.emit()
		await _run(0.2)


## The table from a few steps away, from its foot and head, and close by.
func _round_the_table(inside: InsideTheatre) -> void:
	var from := {"far": [Vector3(1.5, 1.6, 2.1), Vector3(0.1, 0.7, 0)], "foot": [Vector3(1.9, 1.5, 0.5), Vector3(0, 0.9, 0)],
		"low": [Vector3(0.6, 1.0, 1.7), Vector3(0.1, 0.7, 0)], "near": [Vector3(0.2, 1.55, 0.85), Vector3(0.2, 1.0, 0.0)],
		"head": [Vector3(-1.0, 1.65, 0.75), Vector3(-0.72, 1.0, 0.0)]}
	for name: String in from:
		if _link != null:
			var turned := Basis(Vector3.UP, inside.view.facing)
			_hold_phone(inside.view.anchor + turned * (from[name][0] as Vector3), inside.view.anchor + turned * (from[name][1] as Vector3))
		else:
			inside.view.stand(from[name][0], from[name][1])
		await _run(0.4)
		await _shot("table_" + name)


func _play() -> void:
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.day = 3
	doctor.opening_seen = true
	doctor.created = true
	_theatre = Theatre.new(doctor)
	root.add_child(_theatre)
	_theatre.set_process(false)
	await process_frame
	_theatre.skip_to("operation", ["rohit_allergy_known"], 90)
	await _run(0.3)
	if _view() == null:
		await _run(1.0)
	# The day's title card has gone by the time anybody operates.
	await _run(3.0)
	_view().step_in()
	var inside := _view().inside
	if _link != null:
		await _shot("00_is_the_floor_clear")
		inside.card.button("outside" if "outside" in OS.get_cmdline_user_args() else "inside").pressed.emit()
		await _run(0.2)
		await _shot("00_the_list")
		inside.card.button("clear").pressed.emit()
		_link.said = "seeing"
		_hold_phone(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3))
		await _run(0.2)
		await _shot("00_find_the_floor")
		await _walk(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3), 1.6)
		_tap(root.get_visible_rect().size / 2.0)
		_hold_phone(Vector3(0.0, 1.62, 1.5), Vector3(0.0, 1.2, -0.2))
	await _run(1.2)
	if "table" in OS.get_cmdline_user_args():
		await _round_the_table(inside)
		quit()
		return
	if _safety:
		await _own_room(inside)
		quit()
		return
	await _shot("01_the_team")
	var op := _view().task as OperationTask
	for index in 12:
		if op.phase == "timeout":
			_view().answer(op.right_timeout() if op.has_method("right_timeout") else "confirm")
		await _run(2.0)
		if op.phase == "call":
			break
	await _shot("02_she_asks")
	inside._on_sign("trolley")
	if _link != null:
		_hold_phone(Vector3(1.2, 1.62, 1.35), Vector3(2.0, 0.95, 1.2))
	await _run(1.6)
	await _shot("03_the_trolley")
	var at := _theatre.camera.unproject_position(inside.transform * inside.trolley.instrument_point(op.wanted))
	_tap(at)
	await _run(1.2)
	await _shot("04_above_your_badge")
	inside.ask()
	await _run(1.5)
	await _shot("05_asked")
	inside.view.go_to(inside.places["at"], inside.trolley.instrument_point(op.wanted))
	await _run(1.2)
	inside.take(op.wanted)
	await _run(0.25)
	await _shot("06_reaching")
	await _run(1.5)
	await _shot("07_in_your_hand")
	inside._on_sign("table")
	if _link != null:
		_hold_phone(Vector3(0.0, 1.5, 0.9), Vector3(0.1, 1.0, 0.3))
	await _run(2.0)
	await _shot("08_back_at_the_table")
	print("phase ", op.phase, " step ", op.step, " near ", inside.at_the_table())
	var table := _view().station() as OperatingTable
	_view().world_press(_theatre.camera.unproject_position(table.at(OperatingTable.skin_local(op.guide_point(0.0), 0.0))))
	for index in 16:
		_view().world_move(_theatre.camera.unproject_position(table.at(OperatingTable.skin_local(op.guide_point(index / 16.0), 0.0))))
		await _run(0.09)
	await _shot("09_the_cut")
	inside.view.stand(InsideTheatre.YOU, Vector3(-0.9, 1.72, -0.35))
	await _run(4.0)
	await _shot("10_the_monitor")
	inside.view.stand(Vector3(0.5, 0, 1.3), Vector3(-3.6, 1.5, 0.3))
	await _run(0.2)
	await _shot("11_the_doors")
	quit()

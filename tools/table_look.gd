extends SceneTree
## Pictures of "Ward 4 on your table" (1.34.0), for one screen:
##
##   godot --path . --resolution 1688x780 -s res://tools/table_look.gd -- shots iphone
##
## The first are on the drawn desk, the last few through a pretend phone
## camera (FakeTableLink): the squares on that table must stay put under
## the model from every side.

var _out := "shots"
var _prefix := "shot"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_prefix = args[1]
	UiKit.inset_override = Vector3(UiKit.px(47), 0, UiKit.px(21)) if _prefix.begins_with("iphone") else Vector3.ZERO
	DirAccess.make_dir_recursive_absolute(_out)
	Speech.enabled = false
	WardFeelings.hold = true
	WardTalk.hold = true
	_run.call_deferred()


func _ward(day: int) -> Ward:
	var doctor := PlayerProfile.new()
	doctor.name = "Meera Pillai"
	doctor.day = day
	doctor.created = true
	doctor.opening_seen = true
	doctor.total_xp = 900
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["met_iyer", "beds_checked", "casualty_intro", "op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	var ward := Ward.new(doctor)
	root.add_child(ward)
	ward.set_process(false)
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(["Patient first", "Honest", "Calm"]),
		AutoPlayer.new())
	ward.hud.toast("", 0.01)
	return ward


func _step(ward: Ward, seconds: float) -> void:
	for frame in int(seconds * 20.0):
		ward.update(0.05)


func _shot(shot_name: String) -> void:
	# Time stands still here: whatever is on its way from room to room is there.
	if is_instance_valid(Crossing.now):
		Crossing.now.free()
	for frame in 4:
		await process_frame
	var path := _out.path_join("%s-%s.png" % [_prefix, shot_name])
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)


func _run() -> void:
	await process_frame
	var ward := _ward(5)
	ward.hud._menu.visible = true
	await _shot("table-0-menu")
	ward.hud._menu.visible = false
	ward.tabletop.toggle()
	_step(ward, 2.0)
	await _shot("table-1-desk")
	var view := ward.tabletop.view
	view.turn = PI * 0.92
	view.tilt = 0.45
	_step(ward, 0.2)
	await _shot("table-2-behind")
	view.turn = -0.5
	view.near = 0.36
	for tries in 60:
		ward.hud.hide_toast()
		_step(ward, 0.2)
		if not ward.tabletop.bar.thinking().is_empty():
			break
	ward.hud.hide_toast()
	await _shot("table-3-lean")
	ward.enter_casualty()
	view.turn = 0.25
	view.near = 0.9
	view.tilt = 0.7
	_step(ward, 3.0)
	await _shot("table-4-casualty")
	root.remove_child(ward)
	ward.free()
	# Through a phone's camera.
	var phone := FakeTableLink.new()
	TableView.link_override = phone
	phone.screen = root.get_visible_rect().size
	ward = _ward(5)
	phone.hold_at(Vector3(0.1, 0.42, 0.75), Vector3(0.05, 0.9, -0.5))
	ward.tabletop.toggle()
	_step(ward, 1.0)
	await _shot("table-5-looking")
	phone.hold_at(Vector3(0.0, 0.5, 0.7), Vector3(0.0, 0.0, 0.0))
	_step(ward, 0.2)
	await _shot("table-6-found")
	ward.tap(Vector2(100, 100))
	_step(ward, 1.0)
	phone.hold_at(Vector3(-0.45, 0.35, 0.45), Vector3(0.0, 0.0, 0.0))
	_step(ward, 0.1)
	await _shot("table-7-placed-left")
	phone.hold_at(Vector3(0.5, 0.45, 0.3), Vector3(0.0, 0.02, 0.0))
	_step(ward, 0.1)
	await _shot("table-8-placed-right")
	phone.hold_at(Vector3(0.05, 0.12, 0.3), Vector3(0.02, 0.02, 0.0))
	_step(ward, 2.0)
	await _shot("table-9-close")
	TableView.link_override = null
	quit()

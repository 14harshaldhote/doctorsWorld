extends Node
## Two minutes on a real phone with its real camera (1.38.1): the ward on
## the table, the operation, a patient in casualty and a bed of Ward 4, one
## after the other, while somebody holds the phone the way they would, walks
## round what stands there and makes it larger with two fingers. Every
## second it writes down how smooth it was, how hot the phone is, how the
## lens sees and what stands where, and it takes a few pictures; all of it
## stays in the app's own folder on the phone (user://tour). Afterwards the
## game is theirs to play, and the log goes on.
##
## Only a build made for trying things has this in it: copy it into game/ and
## add it to [autoload] in that copy's project.godot. See "Trying it on a
## real iPhone" in docs/DEVELOPMENT.md. On an Android phone it also sets a
## reminder for a minute later, and everything it writes goes to the phone's
## log as well.

const EACH := 13.0
const PICTURES_AT := [2.5, 7.0, 12.0]

var _log: FileAccess
var _words: Label
var _panel: PanelContainer
var _part := "start"
var _link: Callable
var _place: Callable
var _spent: PackedFloat32Array = []
var _clock := 0.0
var _since := 0.0
var _saving := -1
var _shooting := false
## A pretend phone (Android's emulator) draws with its processor, and Google's
## room finder starves beside it. So it draws only now and then until the
## finder has its feet, and waits longer for it.
var _pretend := OS.get_model_name().contains("sdk_gphone")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	DirAccess.make_dir_recursive_absolute("user://tour")
	_log = FileAccess.open("user://tour/log.txt", FileAccess.WRITE)
	var layer := CanvasLayer.new()
	layer.layer = 125
	add_child(layer)
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 26)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words = Label.new()
	_words.add_theme_font_size_override("font_size", 34)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_words)
	layer.add_child(_panel)
	_play.call_deferred()


func _note(words: String) -> void:
	_log.store_line("%6.1f  %-9s %s" % [_clock, _part, words])
	_log.flush()
	if PhoneSide.android():
		print("TOUR %6.1f  %-9s %s" % [_clock, _part, words])


func _tell(words: String) -> void:
	_words.text = words
	_panel.visible = not words.is_empty()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _until(there: Callable, seconds: float) -> bool:
	for tries in int(seconds * 5.0):
		if there.call():
			return true
		await _wait(0.2)
	return false


func _find(kind: Script) -> Node:
	var waiting: Array[Node] = [get_tree().root]
	while not waiting.is_empty():
		var node: Node = waiting.pop_back()
		if node.get_script() == kind and not node.is_queued_for_deletion():
			return node
		waiting.append_array(node.get_children())
	return null


## Every frame counts; every second gets a line.
func _process(delta: float) -> void:
	_clock += delta
	_since += delta
	if _pretend and _link.is_valid():
		var link := _link.call() as TableLink
		RenderingServer.render_loop_enabled = _shooting or (link.there and Time.get_ticks_msec() % 1500 < 700) or Time.get_ticks_msec() % 9000 < 300
	elif _pretend:
		RenderingServer.render_loop_enabled = true
	_spent.append(delta)
	if _since < 1.0:
		return
	var worst := 0.0
	var late := 0
	for one in _spent:
		worst = maxf(worst, one)
		late += 1 if one > 0.05 else 0
	var said := "%2d frames, worst %3d ms, %d late, work %.1f ms" % [_spent.size(), int(worst * 1000.0), late,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0]
	_spent.clear()
	_since = 0.0
	if _link.is_valid():
		var link := _link.call() as TableLink
		var at := link.pose.origin / link.bigger
		var down := rad_to_deg(asin(clampf(link.pose.basis.z.y, -1.0, 1.0)))
		said += ", heat %d, battery %.2f, %s, there %s sure %s, phone %.2f %.2f %.2f looking %d down, flats %s, sight %.2f/%.2f" % [link.heat,
			link.battery, link.state(), link.there, link.steady, at.x, at.y, at.z, int(down), _heights(link), link.sight, link.spread]
	said += ", feel %s" % PhoneSide.told(Feel.STATE)
	if _place.is_valid():
		said += ", " + str(_place.call())
	_note(said)


## How high every level thing is that the phone has measured, in metres, and
## how big.
static func _heights(link: TableLink) -> String:
	var out := []
	for flat in link.level_flats:
		var box := AABB(flat[0], Vector3.ZERO)
		for corner in flat:
			box = box.expand(corner)
		out.append("%.2f(%.1fx%.1f)" % [box.get_center().y / link.bigger, box.size.x / link.bigger, box.size.z / link.bigger])
	return "[%s]" % " ".join(out)


func _shot(shot_name: String) -> void:
	_panel.visible = false
	_shooting = true
	await get_tree().process_frame
	await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_shooting = false
	var picture := get_viewport().get_texture().get_image()
	_wait_for_pictures()
	_saving = WorkerThreadPool.add_task(func() -> void: picture.save_jpg("user://tour/%s.jpg" % shot_name, 0.85))
	_panel.visible = not _words.text.is_empty()


## A picture still being written when the app closes takes the app down with
## it (an iPhone did that on 23 December 2026), so each one is waited for.
func _wait_for_pictures() -> void:
	if _saving >= 0:
		WorkerThreadPool.wait_for_task_completion(_saving)
		_saving = -1


func _exit_tree() -> void:
	_wait_for_pictures()


## Something to do for a while, with a picture halfway and one at the end.
func _ask(part: String, words: String, seconds: float) -> void:
	_tell(words)
	_note("ASKED %s" % words.replace("\n", " "))
	await _wait(seconds * 0.5)
	await _shot("%s-a" % part)
	await _wait(seconds * 0.5)
	await _shot("%s-b" % part)


## One scene for a while, with its pictures.
func _hold(part: String) -> void:
	if _pretend:
		_note("waited: there %s" % await _until(func() -> bool: return (_link.call() as TableLink).there, 90.0 if part.begins_with("1") else 45.0))
	var from := _clock
	for index in PICTURES_AT.size():
		await _until(func() -> bool: return _clock - from >= float(PICTURES_AT[index]), 20.0)
		await _shot("%s-%d" % [part, index + 1])
	await _until(func() -> bool: return _clock - from >= EACH, 20.0)


static func _about_bed(view: InsideView) -> String:
	var off := Vector2(view.eyes().origin.x, view.eyes().origin.z).length()
	return "hint %s, placed %s, small %s, 1:%.1f, eyes %.2f up %.2f off, stop %s, picture %d, stands %s" % [view.hint(), view.placed, view.small,
		view.size if view.small else view.life, view.eyes().origin.y, off, view.guard.stopped, view._pace.amount, view.in_room(Vector3.ZERO)]


func _answer(which: String) -> void:
	await _wait(0.6)
	var card := _find(RoomCard) as RoomCard
	if card != null:
		card.chosen.emit(which)


func _doctor(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Meera Pillai"
	doctor.day = day
	doctor.created = true
	doctor.opening_seen = true
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["met_iyer", "beds_checked", "casualty_intro", "rider_treated", "op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	return doctor


func _ward(day: int) -> Ward:
	var began := Time.get_ticks_msec()
	var ward := Ward.new(_doctor(day))
	get_tree().root.add_child(ward)
	_note("a ward opens in %d ms" % (Time.get_ticks_msec() - began))
	return ward


func _put_away(node: Node) -> void:
	_link = Callable()
	_place = Callable()
	await get_tree().process_frame
	node.get_parent().remove_child(node)
	node.free()
	await _wait(0.3)


func _play() -> void:
	SettingsPanel.save_path = ""
	_note("%s, %s, %s, screen %s, debug %s" % [OS.get_name(), OS.get_model_name(), RenderingServer.get_video_adapter_name(),
		DisplayServer.window_get_size(), OS.is_debug_build()])
	await _until(func() -> bool: return _find(TitleScreen) != null, 60.0)
	await _put_away(_find(TitleScreen))
	_tell("Two minutes, four scenes. Hold the phone as if you were playing.\nPoint it at your bed or your desk.")
	await _wait(5.0)
	if PhoneSide.android():
		_remind()
	await _feel()
	await _table()
	await _theatre()
	await _casualty()
	await _bed()
	_part = "free"
	_note("DONE")
	_tell("That was the test, thank you.\nNow play as you like.")
	await _wait(5.0)
	_tell("")


## Each thing a hand can feel, by name, twice.
func _feel() -> void:
	_part = "feel"
	_note("feel: %s" % PhoneSide.told(Feel.STATE))
	for one: Array in [["tap", "a button"], ["snap", "a stitch"], ["heartbeat", "a heart"], ["push", "pushing on a chest"], ["shock", "the shock"],
			["pager", "the pager"], ["place", "a bed put down"]]:
		_tell("Feel it in your hand: %s" % one[1])
		for time in 2:
			await _wait(0.9)
			Feel.play(str(one[0]))
	_tell("Feel it in your hand: a cut")
	for step in 60:
		Feel.hold(0.25 + 0.2 * step / 60.0, 0.35)
		await _wait(0.03)
	Feel.let_go()
	_note("feel: %s" % PhoneSide.told(Feel.STATE))


## One reminder, for the pretend phone to look out for.
func _remind() -> void:
	_part = "reminder"
	var backend := ReminderBackend.new()
	_note("status %s" % backend.status())
	backend.send("DW1\nR\ttour\t%d\tWard 4 misses you\tBed two has asked for you by name. Twice." % (int(Time.get_unix_time_from_system()) + 75))


func _theatre() -> void:
	_part = "theatre"
	_tell("2 of 4: the operation. Point at your bed or desk.")
	var theatre := PracticeTheatre.new(_doctor(5))
	get_tree().root.add_child(theatre)
	await _wait(0.5)
	if (theatre.view as OperationView).inside == null:
		(theatre.view as OperationView).step_in()
	await _answer("inside")
	var view := (theatre.view as OperationView).inside.view
	_link = func() -> TableLink: return view.link
	_place = func() -> String: return _about_bed(view)
	await _until(func() -> bool: return view.link.luma != null or view.link.state() == "unsupported", 60.0)
	_note("lens %s, crop %s" % [view.link.lens, view.link.crop])
	await _hold("2-operation")
	await _ask("2-stretch", "Two fingers: make the patient bigger.", 8.0)
	await _put_away(theatre)


func _casualty() -> void:
	_part = "casualty"
	_tell("3 of 4: a patient in casualty. One moment.")
	await _wait(0.3)
	var ward := _ward(7)
	WardTalk.hold = true
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
	ward.shift.collapse_at = -1
	ward.shift.special_at = -1
	ward.enter_casualty()
	await _wait(1.0)
	var patient := ward.shift.make_patient("renal_colic")
	patient.worsens = 0.0
	ward.shift.patients.append(patient)
	ward.see_patient(patient)
	if not await _until(func() -> bool: return ward.panel != null and ward.panel.button("Bedside") != null, 25.0):
		_note("WRONG no patient card")
		WardTalk.hold = false
		await _put_away(ward)
		return
	ward.panel.button("Bedside").pressed.emit()
	await _bedside(func() -> InsideBed: return ward.bedside, "3-casualty")
	WardTalk.hold = false
	await _put_away(ward)


func _bed() -> void:
	_part = "bed"
	_tell("4 of 4: a bed in Ward 4. One moment.")
	await _wait(0.3)
	WardFeelings.hold = true
	var ward := _ward(7)
	Autoplay.skip_to(ward, "joseph")
	await _wait(0.4)
	if ward.mode == "walk":
		ward.player.position = ward.bed(ward._go_place()).mark("side")
		ward.go_to(ward._go_place())
	await _wait(2.5)
	ward._to_bed.pressed.emit()
	await _bedside(func() -> InsideBed: return ward.rounds, "4-ward-bed")
	WardFeelings.hold = false
	await _put_away(ward)


func _bedside(there: Callable, part: String) -> void:
	await _until(func() -> bool: return there.call() != null, 5.0)
	var inside := there.call() as InsideBed
	if inside == null:
		return _note("WRONG no bed")
	await _answer("inside")
	_tell("Point at your bed or desk.")
	_link = func() -> TableLink: return inside.view.link
	_place = func() -> String: return _about_bed(inside.view)
	await _until(func() -> bool: return inside.view.link.luma != null or inside.view.link.state() == "unsupported", 20.0)
	await _hold(part)


func _table() -> void:
	_part = "table"
	_tell("1 of 4: the whole ward. One moment.")
	await _wait(0.3)
	WardFeelings.hold = true
	var ward := _ward(5)
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
	await _wait(1.5)
	ward.tabletop.toggle()
	_tell("Point at your bed or desk.")
	var table := ward.tabletop.view
	_link = func() -> TableLink: return table.link
	_place = func() -> String: return "hint %s, placed %s, size %.2f, stands %s turned %.3f" % [table.hint(), table.placed, table.size, table.anchor, table.turn]
	await _until(func() -> bool: return table.link.luma != null, 20.0)
	await _hold("1-table")
	await _ask("1-round", "Now walk round it. Look away, and come back.\nIt should stay exactly where it is.", 16.0)
	await _ask("1-stretch", "Put two fingers on it and stretch.\nSmaller, bigger, turn it, push it along.", 14.0)
	WardFeelings.hold = false
	await _put_away(ward)

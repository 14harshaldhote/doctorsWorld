extends SceneTree
## Stage 28: how long the game's own code takes per frame in its busiest
## moments, and what each one draws. Each scene is set up as a player would
## find it, then left to run for a few seconds at full speed while the
## engine's monitors are read every frame.
##
##   xvfb-run -a godot --path . --resolution 1334x750 -s res://tools/profile.gd
##   godot --headless --path . --fixed-fps 60 -s res://tools/profile.gd -- casualty,party
##
## Scenes: lobby, ward, senses (the eyes effect on), faint, casualty, phone,
## theatre, operation (the usual shot), inside (the same operation from the
## doctor's own eyes), room (that in a pretend room through a pretend
## phone), bedside (a casualty patient at life size), home (that in a pretend
## room with a wall and a sofa), round (Ward 4's Mr. Fernandes and his family
## on that floor), evening, party. The operations are played while they're measured.
##
## Prints one line per scene: the game code in each frame's process step
## (mean, 95th percentile and worst, in ms), the physics step's mean, draw
## calls, objects, nodes and memory. Draw calls are 0 when headless.

const Shots := preload("res://tools/screenshots.gd")


## Notes the time when the frame's process (or physics) step reaches it: one
## goes first and one last, so the gap is all the game code that frame.
class Stamp extends Node:
	var at := 0
	var physics_at := 0

	func _init(order: int) -> void:
		process_priority = order
		process_physics_priority = order
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(_delta: float) -> void:
		at = Time.get_ticks_usec()

	func _physics_process(_delta: float) -> void:
		physics_at = Time.get_ticks_usec()

## Frames to let a scene settle before measuring, and frames measured.
const SETTLE := 30
const FRAMES := 300

var _only: Array = []


func _initialize() -> void:
	# As the game does at boot (Main), so no scene pays for it.
	VoiceBank.warm()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_only = (args[0] as String).split(",", false)
	_run.call_deferred()


func _wanted(label: String) -> bool:
	return _only.is_empty() or label in _only


func _run() -> void:
	print("scene        mean   p95   worst  physics  draws  objects  nodes  memory")
	if _wanted("lobby"):
		var doctor := Shots.sample_profile()
		doctor.set_flag("met_iyer")
		await _measure("lobby", Lobby.new(doctor))
	if _wanted("ward"):
		var ward := Ward.new(Shots.sample_profile_on_ward(12, ["beds_checked", "casualty_intro"]))
		ward.profile.set_count("hospital_seed", 2026)
		await _measure("ward", ward, func() -> void:
			Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(["Patient first", "Honest", "Calm"])))
	if _wanted("senses"):
		# 1.27.0: shaken and tired on the ward, the eyes effect on screen.
		var shaken := Ward.new(Shots.sample_profile_on_ward(12, ["beds_checked", "casualty_intro"]))
		shaken.profile.set_count("hospital_seed", 2026)
		await _measure("senses", shaken, func() -> void:
			Autoplay.until(shaken, func() -> bool: return shaken.mode == "walk", Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
			shaken.senses.shock(0.9)
			shaken.senses.tired = 0.9
			shaken.senses.start_lapse())
	if _wanted("faint"):
		# 1.27.0: a faint from the first grey through coming round.
		var fainting := Ward.new(Shots.sample_profile_on_ward(12, ["beds_checked", "casualty_intro"]))
		fainting.profile.set_count("hospital_seed", 2026)
		await _measure("faint", fainting, func() -> void:
			Autoplay.until(fainting, func() -> bool: return fainting.mode == "walk", Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
			fainting._send("you", fainting.player.position + Vector3(3, 0, 0), Ward.WALK_SPEED)
			fainting.start_faint())
	if _wanted("casualty"):
		var busy := Ward.new(Shots.sample_profile_on_ward(20, ["beds_checked", "casualty_intro"]))
		busy.profile.set_count("hospital_seed", 2026)
		await _measure("casualty", busy, func() -> void:
			Shots._into_casualty(busy))
	if _wanted("phone"):
		var phoned := Ward.new(Shots.sample_profile_on_ward(12, ["beds_checked", "casualty_intro"]))
		phoned.profile.set_count("hospital_seed", 2026)
		await _measure("phone", phoned, func() -> void:
			Autoplay.until(phoned, func() -> bool: return phoned.mode == "walk", Autoplay.pick_tones(["Patient first", "Honest", "Calm"]))
			PhoneBook.forget()
			phoned.hud.open_phone("chats"))
	if _wanted("theatre"):
		var theatre := Theatre.new(Shots.sample_profile_on_theatre_day())
		await _measure("theatre", theatre)
	for label: String in ["operation", "inside", "room"]:
		if _wanted(label):
			await _operate(label)
	for label: String in ["bedside", "home", "round"]:
		if _wanted(label):
			await _at_a_bed(label)
	if _wanted("evening"):
		var evening := Shots._evening_after(5)
		await _measure("evening", evening, func() -> void:
			evening.update(0.8))
	if _wanted("party"):
		var party := Shots._evening_after(13, [])
		party.profile.set_count(Lives.PREFIX + "khan_wedding", 12)
		await _measure("party", party, func() -> void:
			party.choose("party")
			Autoplay.until(party, func() -> bool: return party.game is DanceGame, 0, 0.8, 400.0))
	quit()


## An appendix out from start to finish, at the pace of a quick player.
func _operate(label: String) -> void:
	if label == "room":
		var phone := FakeTableLink.new()
		phone.flat = Rect2(-4, -4, 8, 8)
		phone.said = "seeing"
		TableView.link_override = phone
		RoomGuard.agreed = true
	var theatre := PracticeTheatre.new(Shots.sample_profile())
	theatre.next_seed = 3
	theatre.operation_setup = {"complication": "none"}
	TableView.link_override = null if label != "room" else TableView.link_override
	var player := Player.new(theatre)
	await _measure(label, theatre, func() -> void:
		var view := theatre.view as OperationView
		if label == "operation":
			view.step_out()
		elif label == "room":
			(TableView.link_override as FakeTableLink).hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3))
			theatre.update(0.1)
			view.inside.tap(Vector2(300, 300))
			player.phone = TableView.link_override as FakeTableLink
		theatre.add_child(player), 2400 if DisplayServer.get_name() == "headless" else 100)
	TableView.link_override = null


## A patient seen from beside the bed, the phone never quite still.
func _at_a_bed(label: String) -> void:
	var phone := FakeTableLink.new()
	phone.flat = Rect2(-6, -6, 12, 12)
	phone.said = "unsupported" if label == "bedside" else "seeing"
	phone.walls = [[Vector2(-2.0, -3.0), Vector2(-2.0, 3.0)]]
	phone.ground = [[Rect2(0.3, -2.15, 1.7, 0.65), 0.45]]
	TableView.link_override = phone
	RoomGuard.agreed = true
	var ward := Ward.new(Shots.sample_profile_on_ward(7 if label == "round" else 20, ["beds_checked", "casualty_intro"]))
	ward.profile.set_count("hospital_seed", 2026)
	await _measure(label, ward, func() -> void:
		if label == "round":
			Autoplay.skip_to(ward, "joseph")
			for frame in 10:
				ward.update(1.0 / 30.0)
			ward.player.position = ward.bed("bed6").mark("side")
			ward.go_to("bed6")
			for frame in 60:
				ward.update(1.0 / 30.0)
			ward.step_to_round()
			phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3))
			for frame in 120:
				phone.take(false)
				ward.update(1.0 / 30.0)
			ward.rounds.view.put_down()
			ward.add_child(Hand.new(phone))
			return
		Shots._into_casualty(ward)
		ward.see_patient(ward.shift.waiting()[0])
		for frame in 900:
			if ward.panel != null:
				break
			ward.update(1.0 / 30.0)
		ward.step_to_bedside()
		if label == "home":
			phone.hold_at(Vector3(0, 1.6, 1.4), Vector3(0, 0, 0.3))
			for frame in 120:
				phone.take(false)
				ward.update(1.0 / 30.0)
			ward.bedside.view.put_down()
			ward.add_child(Hand.new(phone)), 1200 if DisplayServer.get_name() == "headless" else 100)
	TableView.link_override = null


## A hand that holds a phone, thirty pictures a second.
class Hand extends Node:
	var phone: FakeTableLink
	var clock := 0.0
	var since := 0.0

	func _init(held: FakeTableLink) -> void:
		phone = held

	func _process(delta: float) -> void:
		clock += delta
		since += delta
		if since >= 1.0 / 30.0:
			since = 0.0
			phone.hold_at(Vector3(sin(clock) * 0.2, 1.6, 1.4), Vector3(0, 0.8, 0), false)


## Plays the operation every frame, inside the time that is measured.
class Player extends Node:
	var bot := AutoPlayer.new()
	var theatre: PracticeTheatre
	var phone: FakeTableLink

	func _init(for_theatre: PracticeTheatre) -> void:
		theatre = for_theatre
		bot.pace = 0.15

	func _process(delta: float) -> void:
		if theatre.view != null and not theatre.view.result_open():
			if phone != null:
				phone.follow((theatre.view as OperationView).inside, theatre.operation, false)
			bot.step(theatre.view, delta)


func _measure(label: String, node: Node, prepare: Callable = Callable(), frames: int = FRAMES) -> void:
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()
	await process_frame
	root.add_child(node)
	await process_frame
	if prepare.is_valid():
		prepare.call()
	for frame in SETTLE:
		await process_frame
	var first := Stamp.new(-100000)
	var last := Stamp.new(100000)
	root.add_child(first)
	root.add_child(last)
	await process_frame
	var times: Array[float] = []
	var physics := 0.0
	var draws := 0.0
	for frame in frames:
		await process_frame
		times.append((last.at - first.at) / 1000.0)
		physics += maxf(0.0, (last.physics_at - first.physics_at) / 1000.0)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	root.remove_child(first)
	root.remove_child(last)
	first.free()
	last.free()
	times.sort()
	var mean := 0.0
	for value in times:
		mean += value
	mean /= times.size()
	print("%-11s %5.2f %5.2f %6.2f %8.2f %6d %8d %6d %5d MB" % [label, mean, times[int(times.size() * 0.95)], times[-1],
		physics / FRAMES, int(draws / FRAMES), int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)])

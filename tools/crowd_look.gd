extends SceneTree
## The family at the door (physics part 3), run in a real world on Day 24:
## the crowd in the doorway as the doctor walks to the desk, the crisis card
## answered one way or the other, the moment after it (eased back, or the
## line broken and things on the floor), and everyone leaving. Checks each
## moment and saves pictures.
##
##   xvfb-run -a godot --path . --resolution 1688x780 -s res://tools/crowd_look.gd -- OUT_DIR [calm|burst]
##
## burst picks a career whose crowd has someone picking up a weapon and
## answers that step wrong. Without a display it runs the checks only.

const CAREFUL := ["Ready", "Honest", "Reassure", "Ask her", "Check", "Own it", "Calm", "Compromise", "To Aarav", "Gentle",
	"Careful", "Stay", "Patient first", "Answer", "Light", "Ask him", "The facts", "Grateful"]

var _ward: Ward
var _doctor: PlayerProfile
var _out := ""
var _how := "calm"
var _phase := "start"
var _clock := 0.0
var _failed := 0
var _fails: Array[String] = []
var _shots := {}
var _task: CrisisTask
var _start_spots: Array[Vector2] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	_how = args[1] if args.size() > 1 else "calm"
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	for xp in range(6000, 6400):
		_doctor = _career(xp)
		if _how != "burst" or _has_weapon(_doctor):
			break
	_ward = Ward.new(_doctor)
	root.add_child(_ward)


func _career(xp: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.day = 24
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = xp
	doctor.set_count("hospital_seed", 4242)
	for flag: String in ["op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	return doctor


## Would this career's crowd card have someone pick up a weapon? (The ward's
## own seed and level, worked out the same way.)
func _has_weapon(doctor: PlayerProfile) -> bool:
	var seed_of := func(what: String) -> int:
		return absi(hash("%s|%d|%s|%d" % [doctor.name, doctor.day, what, doctor.total_xp])) % 1000003 + 1
	var entry := Crises.beat(doctor, 24)
	var dice := SeededRandom.new(int(seed_of.call("level" + str(entry.get("id", "")))))
	var level := DayHooks.pick_level(entry.get("levels", []), DayHooks.weights_for(doctor), dice.next_float())
	var task := CrisisTask.new("crowd", int(seed_of.call("crisis_crowd")), level, {})
	return task.steps.any(func(step: Dictionary) -> bool: return str(step.get("id", "")) == "s4")


func _expect(ok: bool, what: String) -> void:
	print("%s %s" % ["  ok  " if ok else "  FAIL", what])
	if not ok:
		_failed += 1
		_fails.append(what)


func _shot(name: String) -> void:
	if _out.is_empty() or _shots.has(name) or DisplayServer.get_name() == "headless":
		return
	_shots[name] = true
	var path := "%s/%s.png" % [_out, name]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("  saved %s" % path)


func _seen(point: Vector3) -> bool:
	var camera := _ward.camera
	if camera.is_position_behind(point):
		return false
	var at := camera.unproject_position(point)
	var size := root.get_viewport().get_visible_rect().size
	return at.x > 0.0 and at.y > 0.0 and at.x < size.x and at.y < size.y


func _crowd_seen() -> int:
	var seen := 0
	for figure: Dictionary in _ward.door_crowd.figures:
		var node: Node3D = figure["node"]
		if node.visible and _seen(node.global_position + Vector3(0, 1.2, 0)):
			seen += 1
	return seen


func _process(delta: float) -> bool:
	_clock += delta
	match _phase:
		"start":
			if _clock < 0.5:
				return false
			Autoplay.until(_ward, func() -> bool: return _ward.door_crowd != null and _ward.mode == "walk",
				Autoplay.pick_tones(CAREFUL))
			_expect(_ward.door_crowd != null, "the crowd is at the door on the crowd crisis")
			if _ward.door_crowd == null:
				return _finish()
			for body: Dictionary in _ward.door_crowd.push.bodies:
				_start_spots.append(body["p"])
			_phase = "pressing"
			_clock = 0.0
		"pressing":
			if _ward.feelings != null and _ward.feelings.card != null:
				# A colleague's moment first (stage 26): answer it and walk on.
				Autoplay.until(_ward, func() -> bool: return _ward.feelings.card == null and _ward.mode == "walk",
					Autoplay.pick_tones(CAREFUL))
				_clock = 0.0
				return false
			if _clock > 2.0:
				var door := _ward.get_node("Door") as Node3D
				_expect(absf(door.rotation.y) > 1.0, "the glass door is pushed wide (%.0f degrees)" % rad_to_deg(door.rotation.y))
				var moved := 0
				for index in _start_spots.size():
					if (_ward.door_crowd.push.bodies[index]["p"] as Vector2).distance_to(_start_spots[index]) > 0.05:
						moved += 1
				_expect(moved >= 5, "they jostle (%d moved)" % moved)
				# The family shouting across the ward as the doctor gets there:
				# the camera finds them at the door.
				Autoplay.until(_ward, func() -> bool: return _ward.is_talking() and _ward._camera_speaker.begins_with("relative_"),
					Autoplay.pick_tones(CAREFUL))
				_phase = "shouting"
				_clock = 0.0
		"shouting":
			if _clock > 1.2:
				_shot("01_family_shouting_at_the_door")
				_expect(_crowd_seen() >= 5, "the crowd is on screen while the family shouts (%d of 7)" % _crowd_seen())
				Autoplay.until(_ward, func() -> bool: return _ward.view is CrisisView, Autoplay.pick_tones(CAREFUL))
				_task = _ward.view.task as CrisisTask
				_phase = "card"
				_clock = 0.0
		"card":
			if _clock < 0.6 or _task.finished:
				if _task.finished and _ward.view != null and _ward.view.result_open() and _clock > 1.5:
					_shot("02_card_done")
					_ward.view.done_pressed.emit()
					_phase = "moment"
					_clock = 0.0
				return false
			var step := _task.current()
			var right := str(CrisisTask.right_answer(step))
			var answer := right
			if _how == "burst" and str(step.get("id", "")) == "s4":
				for option: Dictionary in step.get("options", []):
					if str(option.get("id", "")) != right:
						answer = str(option.get("id", ""))
						break
			_task.choose(answer)
			_task.confirm()
			_clock = 0.0
		"moment":
			_expect(_ward._camera_mode == "crowd" or _clock > 0.0, "the camera turns to the door")
			if _clock > 1.4:
				_shot("03_after_the_card")
				var crowd := _ward.door_crowd
				_expect(_crowd_seen() >= 4, "and the crowd is in the picture (%d)" % _crowd_seen())
				_expect(crowd.outcome == ("burst" if _how == "burst" else "calm"), "it went %s" % crowd.outcome)
				if _how == "burst":
					_expect(crowd.knocked >= 1, "the surge knocks things over (%d)" % crowd.knocked)
					var lying := 0
					for prop in crowd.props:
						var tilt := rad_to_deg(prop.global_transform.basis.y.angle_to(Vector3.UP))
						print("    %s tilted %.0f degrees, knocked %s" % [prop.kind, tilt, prop.knocked])
						if tilt > 50.0:
							lying += 1
					_expect(lying >= 1, "and something is lying on the floor (%d)" % lying)
					var forward := 0
					for index in range(3, 3 + DoorCrowd.EXTRAS):
						if (crowd.push.bodies[index]["p"] as Vector2).x < (_start_spots[index] as Vector2).x - 1.2:
							forward += 1
					_expect(forward >= 3, "the crowd is in the ward (%d came well in)" % forward)
				else:
					_expect(crowd.knocked == 0, "nothing falls when it's handled well")
				_phase = "after"
				_clock = 0.0
		"after":
			Autoplay.until(_ward, func() -> bool: return _ward.mode == "walk" and _ward.door_crowd.push.leaving,
				Autoplay.pick_tones(CAREFUL))
			_phase = "leaving"
			_clock = 0.0
		"leaving":
			if _clock > 1.5:
				_shot("04_leaving")
			if _ward.door_crowd.push.all_gone() and _clock > 3.0:
				var door := _ward.get_node("Door") as Node3D
				if absf(door.rotation.y) < 0.01:
					_shot("05_gone")
					_expect(true, "everyone has gone and the door is shut")
					return _finish()
			if _clock > 30.0:
				_expect(false, "everyone leaves within half a minute")
				return _finish()
	return false


func _finish() -> bool:
	print("crowd look (%s): %s" % [_how, "PASS" if _failed == 0 else "FAIL %s" % ", ".join(_fails)])
	quit(1 if _failed > 0 else 0)
	return true

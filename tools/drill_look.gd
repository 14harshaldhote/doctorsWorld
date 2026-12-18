extends SceneTree
## The 1.32 drills on screen: the week's worst case with Dr. Iyer, a lesson
## for Zoya at the plastic patient, and an odd morning in the lab. Saves a
## picture of each card and each puzzle.
##
##   xvfb-run -a godot --path . --resolution 1688x780 -s res://tools/drill_look.gd -- OUT_DIR

var _out := ""
var _lab: SkillsLab
var _queue: Array = []
var _name := ""
var _phase := ""
var _clock := 0.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else "/tmp"
	DirAccess.make_dir_recursive_absolute(_out)
	_queue = ["review", "teach", "odd"]
	_next()


func _profile(day: int) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.day = day
	doctor.opening_seen = true
	doctor.created = true
	doctor.total_xp = 800
	for flag: String in ["met_iyer", "day1_iyer", "lab_welcome", "training_done", "op_rohit_done", "op_rohit_won"]:
		doctor.set_flag(flag)
	return doctor


func _next() -> void:
	if _lab != null:
		_lab.queue_free()
		_lab = null
	if _queue.is_empty():
		quit(0)
		return
	_name = str(_queue.pop_front())
	var plan := {}
	var doctor: PlayerProfile
	match _name:
		"review":
			doctor = _profile(15)
			var plans: Array = Conditions.get_condition("asthma")["plans"]
			var wrong := 0
			for index in plans.size():
				if not bool((plans[index] as Dictionary).get("right", false)):
					wrong = index
					break
			doctor.patients = [{"id": "d12_3", "day": 12, "first": "Sunil", "last": "Patil", "full": "Sunil Patil",
				"community": "marathi", "sex": "m", "home": "Satara", "age": 54, "look": 3, "voice": "", "personality": "",
				"job": "", "condition": "asthma", "outcome": "back", "back": 0, "plan": wrong}]
			plan = Drills.planned(doctor, 15)
		"teach":
			doctor = _profile(25)
			plan = Drills.planned(doctor, 25)
		_:
			doctor = _profile(19)
			plan = Drills.planned(doctor, 19)
	_lab = SkillsLab.new(doctor, str(plan.get("station", "")), plan)
	root.add_child(_lab)
	_phase = "card"
	_clock = 0.0


func _shot(tag: String) -> void:
	var path := "%s/%s_%s.png" % [_out, _name, tag]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)


func _process(delta: float) -> bool:
	_clock += delta
	match _phase:
		"card":
			if _lab.drill_card != null and _clock > 4.0:
				_shot("card")
				if _name == "odd":
					_next()
					return false
				_lab.drill_card.start_button.pressed.emit()
				_phase = "task"
				_clock = 0.0
		"task":
			if _clock > 3.0:
				_shot("task")
				var task := _lab.view.task as CrisisTask
				task.choose(str(CrisisTask.right_answer(task.current())))
				task.confirm()
				_phase = "second"
				_clock = 0.0
		"second":
			if _clock > 3.0:
				_shot("second")
				_next()
	return false

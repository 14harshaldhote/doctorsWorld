extends SceneTree
## The 1.33 ending page on screen, for each ending that closes a career.
##
##   xvfb-run -a godot --path . --resolution 1334x750 -s res://tools/ending_look.gd -- OUT_DIR

var _out := ""
var _queue: Array = ["careplus", "ward", "door"]
var _page: EndingScreen
var _frame := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else "/tmp"
	DirAccess.make_dir_recursive_absolute(_out)
	Legacy.path = "user://ending_look_legacy.json"
	if FileAccess.file_exists(Legacy.path):
		DirAccess.remove_absolute(Legacy.path)
	Legacy.see("chief")


func _doctor(id: String) -> PlayerProfile:
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.day = 28
	doctor.rank_held = Rank.CHIEF
	doctor.set_flag("ending_" + id)
	doctor.set_count("codes_saved", 14)
	doctor.set_count("casualty_seen", 220)
	doctor.set_count("casualty_right", 151)
	doctor.relationships = {"grace": 81, "iyer": 66, "priya": 58, "tom": 49}
	doctor.wall = [{"full": "Ramesh Kale", "age": 61, "day": 12, "what": "Sepsis", "fault": "you"},
		{"full": "Saroja Raman", "age": 78, "day": 5, "what": "Heart failure", "fault": "nobody"}]
	doctor.set_count("rival_won", 2)
	doctor.set_count("rival_lost", 1)
	return doctor


func _process(_delta: float) -> bool:
	_frame += 1
	if _page == null:
		if _queue.is_empty():
			quit(0)
			return false
		_page = EndingScreen.new(_doctor(str(_queue[0])))
		root.add_child(_page)
		_frame = 0
	elif _frame == 30:
		var size := root.get_viewport().get_visible_rect().size
		var path := "%s/ending_%s_%dx%d.png" % [_out, str(_queue[0]), int(size.x), int(size.y)]
		root.get_viewport().get_texture().get_image().save_png(path)
		print("saved ", path)
		_page.scroll.scroll_vertical = 10000
	elif _frame == 45:
		var size := root.get_viewport().get_visible_rect().size
		var path := "%s/ending_%s_%dx%d_end.png" % [_out, str(_queue[0]), int(size.x), int(size.y)]
		root.get_viewport().get_texture().get_image().save_png(path)
		print("saved ", path)
		Legacy.see(str(_queue[0]))
		_page.queue_free()
		_page = null
		_queue.pop_front()
	return false

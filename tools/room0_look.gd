extends SceneTree
## Screens of Room 0's keypad on the phone (1.33.0), for checking by eye:
##   godot --path . -s res://tools/room0_look.gd -- OUT_DIR

var _out := "user://"
var _frames := 0
var _phone: PhonePanel
var _step := 0


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		_out = argument
	root.size = Vector2i(750, 1334)
	var chief := PlayerProfile.new()
	chief.name = "Kiran Rao"
	chief.created = true
	chief.opening_seen = true
	chief.name_checked = true
	chief.rank_held = Rank.CHIEF
	chief.total_xp = LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[Rank.CHIEF]) + 400
	for page: Dictionary in Diary.locker():
		chief.day = int(page["found"])
		Diary.morning(chief)
	Diary.read_locker(chief, Diary.locker().size() - 1)
	chief.day = 48
	_phone = PhonePanel.new(chief)
	root.add_child(_phone)
	_phone._show("maps")


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames % 10 != 0:
		return false
	match _step:
		0:
			_shot("room0_map")
			_phone._go("room0", "")
		1:
			for digit: String in ["0", "6"]:
				_phone._press_room0_key(digit, _phone.page_arg)
		2:
			_shot("room0_keypad")
			for digit: String in ["8", "3"]:
				_phone._press_room0_key(digit, _phone.page_arg)
		3:
			_shot("room0_wrong")
			for digit: String in RoomZero.CODE.split(""):
				_phone._press_room0_key(digit, "" if _phone.page_arg.begins_with("!") else _phone.page_arg)
		4:
			_shot("room0_open")
			quit()
	_step += 1
	return false


func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("saved ", name)

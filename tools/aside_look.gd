extends SceneTree
## The 1.32 small replies on screen: Grace goes on in the lobby, the
## "Meanwhile, you" replies come up on her third line, the doctor glances at
## the clock and Grace answers it. Saves a picture of each moment.
##
##   xvfb-run -a godot --path . --resolution 1334x750 -s res://tools/aside_look.gd -- OUT_DIR

const SPEECH := [
	{"say": "grace", "text": "The linen cupboard on this ward has one rule, doctor."},
	{"say": "grace", "text": "You close it. Every time. Even at four in the morning."},
	{"say": "grace", "text": "Last month somebody didn't, and the rats held a wedding in the pillowcases."},
	{"say": "grace", "text": "So now you know why I check the door twice."},
]

var _out := ""
var _lobby: Lobby
var _frame := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else "/tmp"
	DirAccess.make_dir_recursive_absolute(_out)
	var doctor := PlayerProfile.new()
	doctor.name = "Kabir Mehta"
	doctor.day = 12
	doctor.opening_seen = true
	doctor.created = true
	doctor.relationships["grace"] = 60
	for flag: String in ["met_iyer", "day1_iyer", "lab_welcome", "training_done"]:
		doctor.set_flag(flag)
	_lobby = Lobby.new(doctor)
	root.add_child(_lobby)


func _shot(tag: String) -> void:
	var size := root.get_viewport().get_visible_rect().size
	var path := "%s/aside_%dx%d_%s.png" % [_out, int(size.x), int(size.y), tag]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)


func _talk_on() -> void:
	_lobby.talk_ui.finish_typing()
	_lobby.talk_ui.tap()


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		200:
			if _lobby.story.is_playing():
				_lobby.story.skip()
			_lobby.story.focus = "grace"
			_lobby._camera_speaker = "grace"
			_lobby._camera_mode = "talk"
			_lobby.talking_with = "grace"
			var grace: AvatarRig = _lobby.people["grace"]["rig"]
			_lobby.player.position = grace.position + Vector3(-1.1, 0, 0.6)
			_lobby.hud.set_talking(true)
			_lobby.story.play(SPEECH.duplicate(true))
		230:
			_talk_on()
		240:
			_talk_on()
		300:
			_shot("offer")
			var buttons := _lobby.talk_ui.aside_buttons()
			if buttons.size() > 1:
				buttons[1].pressed.emit()
		330:
			_shot("clock")
		360:
			_talk_on()
		420:
			_lobby.talk_ui.finish_typing()
			_shot("answer")
		430:
			quit(0)
	return false

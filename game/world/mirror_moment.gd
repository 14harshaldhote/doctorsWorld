class_name MirrorMoment
extends OwnEyes
## The washroom mirror after a hard moment (1.47.0, Heart): the doctor
## looks at themselves, the tap runs, and the player picks what their face
## does. Touching a word tries that feeling on: the face in the mirror
## changes and one dry thought is written under it. "That's the one" keeps
## it. No feeling is right, nothing is scored, and nothing here is spoken:
## the player's doctor has no voice.

const TILE := Color("#CFE0DC")
const TILE_LINE := Color("#B9CEC9")
const FRAME := Color("#5E7278")
const BASIN := Color("#F3F6F4")
const STEEL := Color("#A9B8BB")
const WATER := Color("#CFEAF4", 0.55)
## Where the glass is, how big, and where the doctor stands behind it.
const GLASS := Vector3(0, 1.5, 0)
const GLASS_SIZE := Vector2(1.34, 1.02)
const STAND := Vector3(0, 0, -0.5)

var id := ""
var profile: PlayerProfile
var you: AvatarRig
## The feeling tried on, "" before the first.
var trying := ""
var kept := ""
var keep_button: Button

var _entry := {}
var _buttons := {}
var _thought: Label
var _title: Label
var _hint: Label
var _water: Array[MeshInstance3D] = []
var _clock := 0.0
var _splash := 0.0
var _shut_in := -1.0
var _column: VBoxContainer


func _init(moment_id: String = "", for_profile: PlayerProfile = null) -> void:
	super()
	id = moment_id
	profile = for_profile if for_profile != null else PlayerProfile.new()
	_entry = Heart.moment(id)


func _ready() -> void:
	super()
	name = "MirrorMoment"
	position = FAR
	air.background_color = Color("#8FA5A6")
	air.ambient_light_color = Color("#DCE8E8")
	air.ambient_light_energy = 0.5
	_build_room()
	_build_doctor()
	camera.designed_fov = 38
	camera.position = Vector3(0, 1.53, 1.42)
	camera.h_offset = 0.33
	camera.look_at_from_position(camera.position, Vector3(0, 1.44, 0))
	_build_glass()


# --- The washroom ---------------------------------------------------------------

func _build_room() -> void:
	# The wall the mirror hangs on has a hole where the mirror is: behind it
	# is the same room again, the other way round.
	var half := GLASS_SIZE / 2.0
	var wall := Vector2(6.4, 3.4)
	var middle := GLASS.y
	for side: float in [-1.0, 1.0]:
		var wide := wall.x / 2.0 - half.x
		_tiles(Vector3(side * (half.x + wide / 2.0), wall.y / 2.0, 0), Vector2(wide, wall.y))
	var over_it := wall.y - middle - half.y
	_tiles(Vector3(0, wall.y - over_it / 2.0, 0), Vector2(half.x * 2.0, over_it))
	_tiles(Vector3(0, (middle - half.y) / 2.0, 0), Vector2(half.x * 2.0, middle - half.y))
	# The frame, a steel shelf, and what stands on it.
	for side: float in [-1.0, 1.0]:
		LowPoly.put(self, LowPoly.soft_box(Vector3(0.045, GLASS_SIZE.y + 0.09, 0.05), FRAME), GLASS + Vector3(side * (half.x + 0.02), 0, 0.02))
		LowPoly.put(self, LowPoly.soft_box(Vector3(GLASS_SIZE.x + 0.09, 0.045, 0.05), FRAME), GLASS + Vector3(0, side * (half.y + 0.02), 0.02))
	LowPoly.put(self, LowPoly.box(Vector3(1.24, 0.018, 0.13), STEEL), Vector3(0, 0.955, 0.08))
	LowPoly.put(self, LowPoly.cylinder(0.03, 0.034, 0.12, 8, Color("#E8803A")), Vector3(-0.5, 1.024, 0.08))
	LowPoly.put(self, LowPoly.cylinder(0.01, 0.01, 0.05, 6, Color("#F7F7F2")), Vector3(-0.5, 1.11, 0.08))
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.085, 0.03, 0.055), Color("#8FD0B2"), 0.01), Vector3(-0.34, 0.98, 0.08), Vector3(0, 0.3, 0))
	LowPoly.put(self, LowPoly.cylinder(0.034, 0.028, 0.09, 10, Color("#D9534F")), Vector3(0.49, 1.01, 0.08))
	for turn: float in [-0.25, 0.2]:
		LowPoly.put(self, LowPoly.box(Vector3(0.011, 0.15, 0.011), Color("#5E9FD0") if turn < 0.0 else Color("#F2C230")),
			Vector3(0.49 + turn * 0.05, 1.08, 0.08), Vector3(0, 0, -turn))
	# The basin, its tap, and the water.
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.74, 0.16, 0.5), BASIN, 0.04), Vector3(0, 0.72, 0.29))
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.6, 0.04, 0.36), Color("#D5DEDC"), 0.03), Vector3(0, 0.79, 0.3))
	LowPoly.put(self, LowPoly.cylinder(0.018, 0.02, 0.17, 8, STEEL), Vector3(0, 0.87, 0.1))
	LowPoly.put(self, LowPoly.cylinder(0.015, 0.015, 0.16, 8, STEEL), Vector3(0, 0.945, 0.17), Vector3(PI / 2, 0, 0))
	LowPoly.put(self, LowPoly.box(Vector3(0.09, 0.02, 0.025), STEEL), Vector3(0, 0.975, 0.1))
	for piece in 3:
		var stream := LowPoly.cylinder(0.009, 0.007 + piece * 0.002, 0.055, 6, WATER)
		stream.material_override = _clear(WATER)
		LowPoly.put(self, stream, Vector3(0, 0.915 - piece * 0.052, 0.245))
		_water.append(stream)
	# A notice, a hand dryer nobody has ever got warm air out of, a tube.
	_notice("NOW WASH\nYOUR HANDS", GLASS + Vector3(-0.47, 0.37, 0.002), 15, Color("#127C80"), Vector2(0.27, 0.16))
	_notice("OUT OF ORDER\nSINCE JUNE", Vector3(-1.2, 1.5, 0.2), 22, Color("#B33A3A"), Vector2(0.34, 0.2))
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.36, 0.3, 0.18), Color("#E8EEEE"), 0.03), Vector3(-1.2, 1.5, 0.1))
	var tube := LowPoly.box(Vector3(0.95, 0.05, 0.05), Color("#F4FBFF"))
	tube.material_override = LowPoly.glow(Color("#F4FBFF"), 1.3)
	LowPoly.put(self, tube, Vector3(0, 2.2, 0.08))
	lamp(Vector3(0.25, 2.1, 0.75), Color("#F2F6EE"), 1.0, 4.2)
	# Behind the glass: the wall the doctor has at their back, with a door,
	# a peg with a coat, and a row of pegs with nobody's.
	LowPoly.put(self, LowPoly.box(Vector3(6.4, 3.4, 0.06), Color("#B7CBC7")), Vector3(0, 1.7, -2.5))
	LowPoly.put(self, LowPoly.box(Vector3(6.4, 1.1, 0.02), Color("#8FB3AA")), Vector3(0, 0.55, -2.45))
	LowPoly.put(self, LowPoly.box(Vector3(0.92, 2.1, 0.05), Color("#7E9BA3")), Vector3(-0.86, 1.05, -2.44))
	LowPoly.put(self, LowPoly.box(Vector3(0.3, 0.42, 0.03), Color("#DFF3FA")), Vector3(-0.86, 1.62, -2.41))
	for peg in 4:
		LowPoly.put(self, LowPoly.box(Vector3(0.03, 0.05, 0.07), STEEL), Vector3(0.35 + peg * 0.24, 1.76, -2.42))
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.3, 0.72, 0.1), Color("#E8EEEE"), 0.04), Vector3(0.59, 1.42, -2.38))
	LowPoly.put(self, LowPoly.box(Vector3(6.4, 0.06, 2.6), Color("#DCE6E4")), Vector3(0, 3.0, -1.3))
	LowPoly.put(self, LowPoly.box(Vector3(6.4, 0.06, 2.6), Color("#9DB3AF")), Vector3(0, -0.03, -1.3))
	lamp(Vector3(0.45, 2.05, -0.12), Color("#F6F4EA"), 0.85, 3.4)
	# The glass itself: a faint streak, and the drops nobody wipes.
	var shine := LowPoly.box(Vector3(0.1, 1.5, 0.002), Color(1, 1, 1, 0.07))
	shine.material_override = _clear(Color(1, 1, 1, 0.07))
	LowPoly.put(self, shine, GLASS + Vector3(0.4, 0, 0.004), Vector3(0, 0, -0.5), Vector3(1, 0.62, 1))
	var drops := SeededRandom.new(41)
	for drop in 16:
		LowPoly.put(self, LowPoly.sphere(drops.range_float(0.003, 0.0065), Color(1, 1, 1, 0.45), 6, 4),
			GLASS + Vector3(drops.range_float(-0.6, 0.6), drops.range_float(-0.48, -0.16), 0.004), Vector3.ZERO, Vector3(1, 1.4, 0.4))


func _clear(colour: Color) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	made.albedo_color = colour
	return made


func _tiles(at: Vector3, area: Vector2) -> void:
	LowPoly.put(self, LowPoly.box(Vector3(area.x, area.y, 0.05), TILE_LINE), at + Vector3(0, 0, -0.03))
	var step := 0.2
	var across := maxi(1, int(round(area.x / step)))
	var up := maxi(1, int(round(area.y / step)))
	var each := Vector2(area.x / across, area.y / up)
	var made := LowPoly.tiles(across, up, 1.0, [TILE, TILE.lightened(0.12), TILE.darkened(0.03)], false, 0.05)
	LowPoly.put(self, made, at + Vector3(-area.x / 2.0, -area.y / 2.0, 0.0), Vector3.ZERO, Vector3(each.x, each.y, 1))


func _notice(text: String, at: Vector3, size: int, ink: Color, area: Vector2) -> void:
	LowPoly.put(self, LowPoly.box(Vector3(area.x, area.y, 0.012), Color("#F8F6EE")), at)
	var label := LabStation.label3d(text, size, ink, 0.0026)
	label.position = at + Vector3(0, 0, 0.01)
	add_child(label)


## The doctor in the glass. It is them the other way round, as a mirror is.
func _build_doctor() -> void:
	you = AvatarRig.new(profile.avatar)
	you.name = "You"
	you.outfit = "doctor"
	you.position = STAND
	you.scale = Vector3(-1, 1, 1)
	add_child(you)
	# The mirror hangs at everybody's height: tall or short, the face is in it.
	you.position.y = GLASS.y + 0.02 - 1.5 * float(AvatarRig.HEIGHT_SCALES[profile.avatar.height])
	you.set_mood(AvatarConfig.Mood.CALM)
	you.look_at_point(to_global(Vector3(0.0, 1.5, 1.6)))


# --- On the glass ----------------------------------------------------------------

func _build_glass() -> void:
	var wide := glass.get_viewport_rect().size.x
	var panel := UiKit.panel(Color(8 / 255.0, 22 / 255.0, 27 / 255.0, 0.88), 20, Vector2(20, 16))
	panel.name = "Card"
	var room := clampf(wide * 0.36, UiKit.px(300), UiKit.px(420) * GameSettings.current.text_scale())
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -room - UiKit.px(20)
	panel.offset_right = -UiKit.px(20)
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	UiKit.keep_off_edges(panel)
	glass.add_child(panel)
	_column = UiKit.vbox(9)
	panel.add_child(_column)
	var kicker := UiKit.kicker(str(_entry.get("kicker", "")))
	kicker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_column.add_child(kicker)
	_title = UiKit.heading(str(_entry.get("title", "")), 21)
	_title.name = "Title"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_column.add_child(_title)
	_thought = UiKit.label(str(Heart.data().get("hint", "")), 15, UiKit.TEXT_SOFT)
	_thought.name = "Thought"
	_thought.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_thought.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Room for the longest thought, so the words don't push the buttons about.
	var tallest := 0.0
	for which: String in Heart.order():
		tallest = maxf(tallest, UiKit.wrapped_height(_words(which), room - UiKit.px(44), 15))
	_thought.custom_minimum_size.y = tallest + UiKit.px(4)
	_column.add_child(_thought)
	var pairs := UiKit.grid(2, 8)
	pairs.name = "Feelings"
	_column.add_child(pairs)
	for which: String in Heart.order():
		var made := UiKit.chip(str(Heart.feeling(which).get("name", which)), false, 46)
		made.name = "Feel_" + which
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		made.focus_mode = Control.FOCUS_NONE
		made.pressed.connect(try_on.bind(which))
		pairs.add_child(made)
		_buttons[which] = made
	keep_button = UiKit.primary_button(str(Heart.data().get("keep", "")), 46, 16)
	keep_button.name = "Keep"
	keep_button.focus_mode = Control.FOCUS_NONE
	keep_button.disabled = true
	keep_button.modulate.a = 0.35
	keep_button.pressed.connect(keep)
	UiKit.respond_to_press(keep_button)
	_column.add_child(keep_button)


func _words(which: String) -> String:
	return str(((_entry.get("feel", {}) as Dictionary).get(which, {}) as Dictionary).get("thought", ""))


## How long the doctor has been standing here.
func clock() -> float:
	return _clock


## Tries a feeling on: the face, and what goes with it.
func try_on(which: String) -> void:
	if not kept.is_empty() or not _buttons.has(which):
		return
	trying = which
	for other: String in _buttons:
		UiKit.set_chip(_buttons[other], other == which)
	_thought.text = _words(which)
	_thought.add_theme_color_override("font_color", UiKit.TEXT)
	keep_button.disabled = false
	keep_button.modulate.a = 1.0
	var entry := Heart.feeling(which)
	you.set_mood({"worried": AvatarConfig.Mood.WORRIED, "tired": AvatarConfig.Mood.TIRED, "angry": AvatarConfig.Mood.ANGRY,
		"happy": AvatarConfig.Mood.HAPPY}.get(str(entry.get("mood", "")), AvatarConfig.Mood.CALM))
	you.set_gesture("", str(entry.get("head", "")))
	Feel.play("tap")


## That's the one. The face stays a moment, and the doctor goes back.
func keep() -> void:
	if trying.is_empty() or not kept.is_empty():
		return
	kept = trying
	Heart.feel(profile, id, kept)
	keep_button.disabled = true
	for which: String in _buttons:
		(_buttons[which] as Button).disabled = which != kept
		(_buttons[which] as Button).modulate.a = 1.0 if which == kept else 0.3
	_shut_in = 0.9


func _play(delta: float) -> void:
	_clock += delta
	if _shut_in > 0.0:
		_shut_in -= delta
		if _shut_in <= 0.0:
			close()
	var still := GameSettings.current.reduce_motion
	for piece in _water.size():
		var thin := 1.0 if still else 1.0 + 0.16 * sin(_clock * 17.0 + piece * 2.1)
		_water[piece].scale = Vector3(thin, 1, thin)
	_splash -= delta
	if _splash <= 0.0 and not closing:
		_splash = 0.42
		Sfx.play(self, "water", -17.0)
	if not still:
		camera.position.y = 1.53 + sin(_clock * 0.9) * 0.004


## On a keyboard: 1 to 4 try a feeling on, Enter keeps it.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var number := key.keycode - KEY_1
	if number >= 0 and number < Heart.order().size():
		try_on(str(Heart.order()[number]))
		get_viewport().set_input_as_handled()
	elif key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not trying.is_empty():
		keep()
		get_viewport().set_input_as_handled()


## A button by its name, for tests.
func button(which: String) -> Button:
	return glass.find_child(which, true, false) as Button

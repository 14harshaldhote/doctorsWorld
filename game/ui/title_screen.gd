class_name TitleScreen
extends Control
## The first screen: the hospital at dusk. A doctor who has a career goes on
## with it (the big button); starting again asks first.

signal new_career_pressed
signal continue_pressed
signal practice_pressed

## The saved doctor, or null when there is no save to continue.
var saved: PlayerProfile
## A line about the save (edited, damaged), or "".
var notice := ""

var new_button: Button
var continue_button: Button
var settings_button: Button
var practice_button: Button
var settings: SettingsPanel
## The card that asks before a career is left, or null.
var leaving: LeaveCareerCard


func _init(saved_profile: PlayerProfile = null, save_notice: String = "") -> void:
	saved = saved_profile
	notice = save_notice


## A still screen: the game asks for fewer frames while it shows.
func _enter_tree() -> void:
	FrameBudget.calm(true)


func _exit_tree() -> void:
	FrameBudget.calm(false)


func _ready() -> void:
	theme = UiKit.theme()
	UiKit.fill(self)
	var view := SubViewportContainer.new()
	view.name = "Backdrop"
	view.stretch = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.fill(view)
	add_child(view)
	var viewport := SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_2X
	view.add_child(viewport)
	viewport.add_child(HospitalFront.new())

	# A soft dark wash on the left so the text stays readable over the sky.
	var fade := Gradient.new()
	fade.set_color(0, Color(0.03, 0.12, 0.15, 0.55))
	fade.set_color(1, Color(0.03, 0.12, 0.15, 0.0))
	var fade_texture := GradientTexture2D.new()
	fade_texture.gradient = fade
	fade_texture.width = 64
	fade_texture.height = 4
	var wash := TextureRect.new()
	wash.texture = fade_texture
	wash.stretch_mode = TextureRect.STRETCH_SCALE
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.anchor_bottom = 1.0
	wash.offset_right = UiKit.px(470)
	add_child(wash)

	# Down the left side, centred top to bottom so it fits with or without
	# Continue and at any text size.
	var column := UiKit.vbox(10)
	column.name = "Menu"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.anchor_bottom = 1.0
	column.offset_left = UiKit.px(44)
	column.offset_right = UiKit.px(44 + 380)
	column.offset_top = UiKit.px(16)
	column.offset_bottom = -UiKit.px(16)
	add_child(column)
	column.add_child(UiKit.kicker("A hospital story", 13))
	var title := UiKit.label("Doctors\nWorld", 58, Color.WHITE, UiKit.font("Fredoka-SemiBold"))
	title.add_theme_constant_override("line_spacing", int(UiKit.px(-10)))
	column.add_child(title)
	var tagline := UiKit.label("From your first day as an intern to Chief of Medicine.", 16, Color("#DCEDEA"))
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# As wide as the buttons: any wider and it runs into the hospital.
	tagline.custom_minimum_size = Vector2(UiKit.px(270), 0)
	tagline.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(tagline)

	var buttons := UiKit.vbox(10)
	buttons.custom_minimum_size = Vector2(UiKit.px(270), 0)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(buttons)
	if saved != null:
		continue_button = _continue_button()
		buttons.add_child(continue_button)
	new_button = UiKit.primary_button("New career", 52, 21) if saved == null else UiKit.ghost_button("New career", 44, 16)
	new_button.name = "NewCareer"
	new_button.pressed.connect(_on_new_pressed)
	buttons.add_child(new_button)
	if not notice.is_empty():
		var line := UiKit.label(notice, 14, UiKit.AMBER)
		line.name = "SaveNotice"
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(UiKit.px(340), 0)
		line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		column.add_child(line)
	settings_button = UiKit.ghost_button("Settings", 40, 15)
	settings_button.name = "SettingsButton"
	settings_button.custom_minimum_size.x = UiKit.px(120)
	settings_button.anchor_left = 1.0
	settings_button.anchor_right = 1.0
	settings_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	settings_button.offset_right = -UiKit.px(20)
	settings_button.offset_top = UiKit.px(18)
	settings_button.pressed.connect(open_settings)
	add_child(settings_button)
	practice_button = UiKit.ghost_button(str(InsideTheatre.data()["practice"]["button"]), 40, 15)
	practice_button.name = "PracticeButton"
	practice_button.anchor_left = 1.0
	practice_button.anchor_right = 1.0
	practice_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	practice_button.offset_right = -UiKit.px(20 + 120 + 10)
	practice_button.offset_top = UiKit.px(18)
	practice_button.pressed.connect(func() -> void: practice_pressed.emit())
	add_child(practice_button)
	Music.cue("title")

	var version := UiKit.label("v%s" % ProjectSettings.get_setting("application/config/version", "0"), 11,
		Color(1, 1, 1, 0.45))
	version.anchor_left = 1.0
	version.anchor_right = 1.0
	version.anchor_top = 1.0
	version.anchor_bottom = 1.0
	version.offset_left = -UiKit.px(60)
	version.offset_top = -UiKit.px(26)
	add_child(version)
	UiKit.keep_off_edges(column)
	UiKit.keep_off_edges(version)
	UiKit.keep_off_edges(settings_button)
	UiKit.keep_off_edges(practice_button)


## A career under way isn't left by one tap. One that has ended has nothing
## to lose: its diary is already kept.
func _on_new_pressed() -> void:
	if saved == null or Endings.career_over(saved):
		new_career_pressed.emit()
		return
	if leaving != null:
		return
	leaving = LeaveCareerCard.new(saved)
	leaving.stayed.connect(func() -> void: leaving = null)
	leaving.left.connect(func() -> void:
		leaving = null
		new_career_pressed.emit())
	add_child(leaving)


## Closes the card or the settings in front of the first screen, if one is
## open (Main.go_back).
func step_back() -> bool:
	if settings != null:
		settings.close()
		return true
	if leaving != null:
		leaving.stay_button.pressed.emit()
		return true
	return false


func open_settings() -> SettingsPanel:
	if settings == null:
		settings = SettingsPanel.new()
		settings.closed.connect(func() -> void: settings = null)
		add_child(settings)
	return settings


func _continue_button() -> Button:
	var button := UiKit.primary_button("", 62)
	button.name = "Continue"
	button.pressed.connect(func() -> void: continue_pressed.emit())
	var text := UiKit.vbox(1)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.offset_left = UiKit.px(20)
	text.offset_right = -UiKit.px(14)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	button.add_child(text)
	var heading := UiKit.label("Continue", 21, UiKit.AMBER_TEXT, UiKit.heading_font())
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(heading)
	var detail := UiKit.label("Day %d · %s · %s" % [saved.day, Rank.title(saved.rank()), saved.full_title()], 13,
		UiKit.AMBER_TEXT)
	detail.name = "Detail"
	# A long name ends in dots, never past the button's edge.
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.clip_text = true
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(detail)
	return button

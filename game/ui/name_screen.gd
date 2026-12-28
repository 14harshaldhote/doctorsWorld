class_name NameScreen
extends Control
## Step 1 of a new career: the doctor's name and how people address them,
## with a live preview of the coat badge. Also opened later (editing) to
## change the name from the pause menu, or to look over a name that an old
## version half filled in with the sample name (PlayerProfile.needs_name_check).

signal back_pressed
signal next_pressed

var profile: PlayerProfile
## True when changing the name of a career already under way.
var editing := false

## For the tests: how high the phone's keyboard stands, in the screen's own
## units, or -1 to ask the phone.
static var keyboard_override := -1.0

var name_field: LineEdit
var next_button: Button
var _form_chips: Array[Button] = []
var _gender_chips: Array[Button] = []
## The pick so far: "" until a new career taps one (an old career that was
## never asked starts with nothing picked too).
var _gender := ""
var _badge_name: Label
## True once the player has tapped first or last name, so the pick shows
## even before a name is typed.
var _form_tapped := false
var _card: Control
## How far the card has gone up to keep the name over the keyboard.
var _lift := 0.0


func _init(for_profile: PlayerProfile = null, for_editing: bool = false) -> void:
	profile = for_profile if for_profile != null else PlayerProfile.new()
	editing = for_editing
	# A name already there shows which way people use it.
	_form_tapped = editing
	_gender = profile.gender if editing else ""


func _ready() -> void:
	theme = UiKit.theme()
	UiKit.fill(self)
	add_child(UiKit.fill(PolyBackdrop.graduation_hall()))

	var card := UiKit.panel(Color(12 / 255.0, 30 / 255.0, 36 / 255.0, 0.92), 20, Vector2(28, 22))
	card.name = "Card"
	var card_style := card.get_theme_stylebox("panel") as StyleBoxFlat
	card_style.border_color = Color(UiKit.MINT, 0.3)
	card_style.set_border_width_all(2)
	# Centred, so it fits whatever the text size; the buttons live inside.
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.custom_minimum_size = Vector2(UiKit.px(560), 0)
	add_child(card)
	_card = card
	var row := UiKit.hbox(24)
	card.add_child(row)

	# With something to explain under the question, everything moves closer
	# and the question fits one line, so the card stays clear of a long
	# phone's home bar.
	var explains := editing and (profile.needs_name_check() or profile.needs_gender())
	var form := UiKit.vbox(5 if explains else 7)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(form)
	form.add_child(UiKit.kicker("Your name" if editing else "Step 1 of 2"))
	var unnamed := editing and profile.name.is_empty()
	var question := UiKit.heading("Your name, Doctor?" if explains else "What should everyone call you, Doctor?", 23)
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.custom_minimum_size = Vector2(UiKit.px(300), 0)
	form.add_child(question)
	if unnamed:
		# A career begun without a name (PlayerProfile.claim_unnamed).
		var note := UiKit.label("Riverside has had you on duty without a name on file. Only the salary office noticed. "
			+ "Your career is safe. Sign here.", 13, UiKit.TEXT_SOFT)
		note.name = "UnnamedNote"
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(UiKit.px(300), 0)
		form.add_child(note)
	elif editing and profile.needs_name_check():
		# Saves from before 1.18.1: the box started as "Asha Verma".
		var note := UiKit.label("An old version of the game filled this box in with a sample name, and part of it "
			+ "may still be in yours. Fix it here. If it really is your name, keep it.", 13, UiKit.TEXT_SOFT)
		note.name = "SampleNote"
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(UiKit.px(300), 0)
		form.add_child(note)
	form.add_child(UiKit.label("Your name", 14, UiKit.TEXT_LABEL))
	name_field = LineEdit.new()
	name_field.name = "NameField"
	name_field.text = profile.name
	name_field.placeholder_text = "First and last name"
	name_field.max_length = PlayerProfile.MAX_NAME_LENGTH
	name_field.custom_minimum_size = Vector2(0, UiKit.px(44))
	name_field.add_theme_stylebox_override("normal", UiKit.box(UiKit.INPUT, 12, UiKit.MINT, 2, Vector2(14, 0)))
	name_field.add_theme_stylebox_override("focus", UiKit.box(UiKit.INPUT, 12, UiKit.AMBER, 2, Vector2(14, 0)))
	name_field.add_theme_font_override("font", UiKit.body_font())
	UiKit.set_text_size(name_field, 18)
	name_field.add_theme_color_override("font_color", Color.WHITE)
	name_field.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.4))
	name_field.add_theme_color_override("caret_color", UiKit.AMBER)
	name_field.text_changed.connect(_on_name_changed)
	name_field.text_submitted.connect(func(_text: String) -> void: _on_next())
	form.add_child(name_field)
	form.add_child(UiKit.label("Patients and staff call you", 14, UiKit.TEXT_LABEL))
	var chips := UiKit.hbox(8)
	form.add_child(chips)
	for form_id in ["first", "last"]:
		var chip := UiKit.chip("", profile.address_form == form_id)
		chip.name = "Call" + form_id.capitalize()
		chip.pressed.connect(_on_form_picked.bind(form_id))
		chip.set_meta("form", form_id)
		chips.add_child(chip)
		_form_chips.append(chip)
	form.add_child(UiKit.label("Your doctor is", 14, UiKit.TEXT_LABEL))
	# One note at a time: with the name explained above, the question is enough.
	if editing and profile.needs_gender() and not profile.needs_name_check():
		var asked := UiKit.label("New in the story: from your second year on, the hospital gets personal. "
			+ "It needs to know who it's getting personal with.", 13, UiKit.TEXT_SOFT)
		asked.name = "GenderNote"
		asked.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		asked.custom_minimum_size = Vector2(UiKit.px(300), 0)
		form.add_child(asked)
	var genders := UiKit.hbox(8)
	form.add_child(genders)
	for gender_id: String in PlayerProfile.GENDERS:
		var chip := UiKit.chip("A man" if gender_id == "man" else "A woman", _gender == gender_id)
		chip.name = "Gender" + gender_id.capitalize()
		chip.pressed.connect(_on_gender_picked.bind(gender_id))
		chip.set_meta("gender", gender_id)
		genders.add_child(chip)
		_gender_chips.append(chip)
	if _gender_locked():
		var settled := UiKit.label("Settled since your second year. The hospital has a long memory.", 13,
			UiKit.TEXT_SOFT)
		settled.name = "GenderSettled"
		settled.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		settled.custom_minimum_size = Vector2(UiKit.px(300), 0)
		form.add_child(settled)

	var badge_column := UiKit.vbox(10)
	badge_column.custom_minimum_size = Vector2(UiKit.px(196), 0)
	row.add_child(badge_column)
	var badge_title := UiKit.kicker("Your coat badge")
	badge_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_column.add_child(badge_title)
	var badge := UiKit.panel(Color.WHITE, 12, Vector2(12, 12))
	var badge_style := badge.get_theme_stylebox("panel") as StyleBoxFlat
	badge_style.border_color = Color("#B9C9CC")
	badge_style.border_width_bottom = int(UiKit.px(6))
	badge_column.add_child(badge)
	var badge_lines := UiKit.vbox(4)
	badge.add_child(badge_lines)
	var stripe := ColorRect.new()
	stripe.color = UiKit.TEAL
	stripe.custom_minimum_size = Vector2(0, UiKit.px(6))
	badge_lines.add_child(stripe)
	_badge_name = UiKit.label("", 18, UiKit.INK, UiKit.heading_font())
	_badge_name.name = "BadgeName"
	_badge_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_badge_name.custom_minimum_size = Vector2(UiKit.px(136), 0)
	badge_lines.add_child(_badge_name)
	badge_lines.add_child(UiKit.label("INTERN", 12, UiKit.TEAL, UiKit.heavy_font()))
	badge_lines.add_child(UiKit.label("Riverside City Hospital", 11, Color("#3F5A60")))

	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	badge_column.add_child(gap)
	next_button = UiKit.primary_button("Save my name" if editing else "Next: your look")
	next_button.name = "Next"
	next_button.pressed.connect(_on_next)
	badge_column.add_child(next_button)
	var back := UiKit.ghost_button("Keep it as it is" if editing and profile.needs_name_check() and not profile.needs_gender()
		and not unnamed else "Back")
	back.name = "Back"
	back.pressed.connect(func() -> void: back_pressed.emit())
	# An old career that was never asked has to answer: the story needs it.
	# (One without a name can go back to the first screen.)
	back.visible = unnamed or not (editing and profile.needs_gender())
	badge_column.add_child(back)
	_refresh()


## A phone's own keyboard covers the lower half of the screen, and the name
## with it. The card goes up just far enough for the name to be seen.
func _process(delta: float) -> void:
	var keyboard := keyboard_override
	if keyboard < 0.0:
		if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
			return
		keyboard = DisplayServer.virtual_keyboard_get_height() * size.y / maxf(get_window().size.y, 1.0)
	var needed := 0.0
	if keyboard > 1.0 and name_field.has_focus():
		var foot := name_field.get_global_rect().end.y + _lift
		needed = maxf(foot + UiKit.px(12) - (size.y - keyboard), 0.0)
	if is_equal_approx(needed, _lift):
		return
	_lift = lerpf(_lift, needed, 1.0 - exp(-delta * 14.0)) if absf(needed - _lift) > 1.0 else needed
	_card.offset_top = -_lift
	_card.offset_bottom = -_lift


func _on_name_changed(_text: String) -> void:
	_refresh()


func _on_form_picked(form_id: String) -> void:
	profile.address_form = form_id
	_form_tapped = true
	_refresh()


## Once the second year has begun, people have already asked: the answer
## stays.
func _gender_locked() -> bool:
	return editing and not profile.needs_gender() and profile.day >= AfterHours.FIRST_DAY


func _on_gender_picked(gender_id: String) -> void:
	if _gender_locked():
		return
	_gender = gender_id
	_refresh()


func _on_next() -> void:
	if PlayerProfile.clean_name(name_field.text).is_empty() or _gender not in PlayerProfile.GENDERS:
		return
	profile.name = name_field.text
	profile.name_checked = true
	profile.gender = _gender
	next_pressed.emit()


## Updates the chips, the badge and the Next button from what is typed.
## With nothing typed yet the chips say "First name" and "Last name" and
## neither looks picked, so no made-up name is ever shown as the player's.
func _refresh() -> void:
	var typed := PlayerProfile.clean_name(name_field.text)
	var preview := PlayerProfile.new()
	preview.name = typed
	for chip in _form_chips:
		var form_id: String = chip.get_meta("form")
		if typed.is_empty():
			chip.text = "First name" if form_id == "first" else "Last name"
		else:
			chip.text = "Dr. " + (preview.first_name() if form_id == "first" else preview.last_name())
		UiKit.set_chip(chip, profile.address_form == form_id and (_form_tapped or not typed.is_empty()))
	_badge_name.text = "Dr. " + (typed if not typed.is_empty() else "Your Name")
	for chip in _gender_chips:
		UiKit.set_chip(chip, _gender == str(chip.get_meta("gender")))
		chip.disabled = _gender_locked() and _gender != str(chip.get_meta("gender"))
	next_button.disabled = typed.is_empty() or _gender not in PlayerProfile.GENDERS

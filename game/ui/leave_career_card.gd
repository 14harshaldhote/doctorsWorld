class_name LeaveCareerCard
extends Control
## Asks before a career is left for a new one, over the first screen. The
## big button keeps the career; the other one goes on to the new doctor's
## name, and even then nothing changes until that doctor is ready.

signal stayed
signal left

var profile: PlayerProfile
var stay_button: Button
var leave_button: Button


func _init(for_profile: PlayerProfile = null) -> void:
	profile = for_profile if for_profile != null else PlayerProfile.new()


func _ready() -> void:
	name = "LeaveCareerCard"
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.fill(self)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.08, 0.1, 0.66)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.fill(shade))
	var centre := CenterContainer.new()
	add_child(UiKit.fill(centre))
	var card := UiKit.panel(Color(12 / 255.0, 30 / 255.0, 36 / 255.0, 0.98), 20, Vector2(28, 22))
	card.name = "Card"
	card.custom_minimum_size.x = UiKit.px(460)
	var style := card.get_theme_stylebox("panel") as StyleBoxFlat
	style.border_color = Color(UiKit.CORAL, 0.6)
	style.set_border_width_all(2)
	centre.add_child(card)
	var column := UiKit.vbox(12)
	card.add_child(column)
	column.add_child(UiKit.kicker("Resignation letter"))
	var headline := UiKit.heading("Leave %s behind?" % profile.full_title() if not profile.name.is_empty()
		else "Leave this career behind?", 24)
	headline.name = "Headline"
	headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(headline)
	var body := UiKit.label(_what_goes(), 15, UiKit.TEXT_SOFT)
	body.name = "Body"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(body)
	var buttons := UiKit.hbox(12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)
	leave_button = UiKit.ghost_button("Start again", 46, 16)
	leave_button.name = "Leave"
	leave_button.pressed.connect(func() -> void:
		left.emit()
		queue_free())
	buttons.add_child(leave_button)
	stay_button = UiKit.primary_button("Keep my career", 46, 17)
	stay_button.name = "Stay"
	stay_button.custom_minimum_size.x = UiKit.px(180)
	stay_button.pressed.connect(func() -> void:
		stayed.emit()
		queue_free())
	buttons.add_child(stay_button)
	UiKit.pop_in(card)


## Where the career stands, and what is left of it afterwards.
func _what_goes() -> String:
	var stands := "%s, Day %d. " % [Rank.title(profile.rank()), profile.day]
	if profile.day <= 1:
		return stands + "A new doctor takes this one's place. One day in, HR hasn't even opened the file."
	return stands + "A new doctor takes this one's place and starts from Day 1. No notice period, no farewell samosa. " \
		+ "Only the diary stays, in the new doctor's locker."

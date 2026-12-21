class_name EndingScreen
extends Control
## The last page of a career that has ended (Endings): how it ended, the
## page its record wrote, the endings found so far on this device (the
## others as a hint), and a second career, whose locker keeps this diary.

signal new_career_pressed
signal title_pressed

var profile: PlayerProfile
var new_button: Button
var title_button: Button
var scroll: ScrollContainer


func _init(for_profile: PlayerProfile) -> void:
	profile = for_profile


func _enter_tree() -> void:
	FrameBudget.calm(true)


func _exit_tree() -> void:
	FrameBudget.calm(false)


func _ready() -> void:
	theme = UiKit.theme()
	UiKit.fill(self)
	var back := ColorRect.new()
	back.color = Color("#0B1E22")
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.fill(back)
	add_child(back)
	var id := Endings.chosen(profile)
	scroll = ScrollContainer.new()
	scroll.name = "Page"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiKit.fill(scroll)
	scroll.offset_left = UiKit.px(44)
	scroll.offset_right = -UiKit.px(44)
	scroll.offset_top = UiKit.px(22)
	scroll.offset_bottom = -UiKit.px(22)
	add_child(scroll)
	var column := UiKit.vbox(12)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	column.add_child(UiKit.kicker("How it ended", 13))
	var heading := UiKit.label(Endings.title(id), 34, Color.WHITE, UiKit.font("Fredoka-SemiBold"))
	heading.name = "Heading"
	column.add_child(heading)
	column.add_child(UiKit.label("%s · Day %d · %s" % [profile.full_title(), profile.day, Rank.title(profile.rank())], 13,
		UiKit.TEXT_SOFT))
	for line: String in Endings.epilogue(profile, id):
		column.add_child(_wrapped(line, 16, UiKit.TEXT))
	column.add_child(_found())
	var buttons := UiKit.hbox(12)
	column.add_child(buttons)
	new_button = UiKit.primary_button("Start a second career", 52, 18)
	new_button.name = "NewCareer"
	new_button.pressed.connect(func() -> void: new_career_pressed.emit())
	buttons.add_child(new_button)
	title_button = UiKit.ghost_button("Title", 52, 16)
	title_button.name = "Title"
	title_button.custom_minimum_size.x = UiKit.px(120)
	title_button.pressed.connect(func() -> void: title_pressed.emit())
	buttons.add_child(title_button)
	column.add_child(_wrapped("Your diary goes in the locker. The next doctor will find it.", 12, UiKit.TEXT_KICKER))
	UiKit.keep_children_off_edges(self)
	Music.cue("title")


## The endings found on this device, and a hint for each one still hidden.
func _found() -> Control:
	var box := UiKit.panel(Color(1, 1, 1, 0.05), 14, Vector2(14, 12))
	box.name = "Endings"
	var list := UiKit.vbox(6)
	box.add_child(list)
	var seen := Legacy.endings_seen()
	var mine := Endings.chosen(profile)
	if not mine.is_empty() and mine not in seen:
		seen.append(mine)
	list.add_child(UiKit.label("Endings found · %d of %d" % [seen.size(), Endings.ids().size()], 12, UiKit.MINT,
		UiKit.heavy_font()))
	for id: String in Endings.ids():
		if id in seen:
			list.add_child(_wrapped(Endings.title(id), 14, UiKit.TEXT))
		else:
			list.add_child(_wrapped("Not found yet · " + Endings.hint(id), 13, UiKit.TEXT_SOFT))
	return box


func _wrapped(text: String, size: float, colour: Color) -> Label:
	var line := UiKit.label(text, size, colour)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return line

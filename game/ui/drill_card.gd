class_name DrillCard
extends Control
## The card that opens a drill between days: which station, who runs it, a
## true story from medicine, the free XP on offer and the best to beat.
## "Start drill" plays it; "Skip" goes straight on to the next day. The
## trainer reads the opener and then the story aloud (Speech).
##
## A review of the week's worst case (Dr. Iyer) shows the case instead of a
## story, and a lesson for Zoya shows what she wants to learn; both speak
## once the task opens. From Day 16 some cards note something odd about the
## plastic patient (Lessons.oddity), and never say why.

signal start_pressed
signal skip_pressed

const NAMES := {"iyer": "Dr. Iyer", "grace": "Sister Grace", "tom": "Tom", "zoya": "Dr. Zoya Qureshi"}

var station := ""
var day := 4
var profile: PlayerProfile
## What the drill is (Drills.planned).
var plan := {}
var start_button: Button
var skip_button: Button
var fact_label: Label
## The trainer whose voice reads the card.
var trainer := "iyer"
## The line being read aloud (a Speech id), 0 for none.
var line := 0
var _done := false
var _card: PanelContainer
var _scroll: ScrollContainer
var _body: VBoxContainer
var _fitted := 0


func _init(for_station: String = "monitor", before_day: int = 4, for_profile: PlayerProfile = null,
		drill_plan: Dictionary = {}) -> void:
	station = for_station
	day = before_day
	profile = for_profile if for_profile != null else PlayerProfile.new()
	plan = drill_plan if not drill_plan.is_empty() else {"kind": "station", "station": for_station}


## The drill's name, on the card and the lab's board.
static func title_for(for_station: String, drill_plan: Dictionary) -> String:
	match str(drill_plan.get("kind", "station")):
		"review":
			return "Case review"
		"teach":
			var lesson := Lessons.lesson(str(drill_plan.get("lesson", "")))
			return "Teaching Zoya: %s" % str(lesson.get("title", ""))
	return TrainingTask.title_of(for_station) + " drill"


func _kind() -> String:
	return str(plan.get("kind", "station"))


func _ready() -> void:
	name = "DrillCard"
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.fill(self)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.08, 0.1, 0.62)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.fill(shade))
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.fill(centre))
	var card := UiKit.panel(Color(12 / 255.0, 30 / 255.0, 36 / 255.0, 0.98), 20, Vector2(26, 18))
	card.name = "Card"
	card.custom_minimum_size.x = UiKit.px(600)
	var style := card.get_theme_stylebox("panel") as StyleBoxFlat
	style.border_color = Color(UiKit.MINT, 0.5)
	style.set_border_width_all(2)
	centre.add_child(card)
	_card = card
	var column := UiKit.vbox(8)
	card.add_child(column)
	column.add_child(UiKit.kicker("Between shifts · before Day %d" % day))
	var headline := UiKit.heading(title_for(station, plan), 23)
	headline.name = "Headline"
	column.add_child(headline)
	# The words scroll if big text on a small phone makes the card too tall.
	_scroll = ScrollContainer.new()
	_scroll.name = "Words"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_body = UiKit.vbox(8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_body)
	trainer = str(plan.get("trainer", Drills.trainer_of(station)))
	_body.add_child(UiKit.kicker(str(NAMES.get(trainer, "Dr. Iyer")), 11))
	var said := Drills.opener(station, day) if _kind() == "station" else ""
	var opener := UiKit.label("“%s”" % said, 14, UiKit.TEXT)
	opener.name = "Opener"
	opener.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	opener.custom_minimum_size.x = UiKit.px(530)
	opener.visible = not said.is_empty()
	_body.add_child(opener)
	var fact_box := UiKit.panel(Color(1, 1, 1, 0.06), 14, Vector2(14, 10))
	fact_box.name = "Fact"
	_body.add_child(fact_box)
	var fact_row := UiKit.hbox(10)
	fact_box.add_child(fact_row)
	var icon := UiIcon.make("book", 22, UiKit.AMBER)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	fact_row.add_child(icon)
	var fact_column := UiKit.vbox(2)
	fact_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fact_row.add_child(fact_column)
	fact_column.add_child(UiKit.kicker(_box_title(), 11))
	fact_label = UiKit.label(_box_text(), 14, Color("#F3DDB0"))
	fact_label.name = "FactText"
	fact_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fact_label.custom_minimum_size.x = UiKit.px(470)
	fact_column.add_child(fact_label)
	var odd := Lessons.oddity(day)
	if not odd.is_empty():
		var oddity := UiKit.label(odd, 13, Color(UiKit.TEXT, 0.72))
		oddity.name = "Oddity"
		oddity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		oddity.custom_minimum_size.x = UiKit.px(530)
		_body.add_child(oddity)
	var reward := UiKit.label(_reward_text(), 13, UiKit.AMBER, UiKit.heavy_font())
	reward.name = "Reward"
	reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reward.custom_minimum_size.x = UiKit.px(530)
	_body.add_child(reward)
	var buttons := UiKit.hbox(12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)
	skip_button = UiKit.ghost_button("Skip to Day %d" % day, 46, 15)
	skip_button.name = "Skip"
	skip_button.custom_minimum_size.x = UiKit.px(150)
	skip_button.pressed.connect(_answer.bind(false))
	buttons.add_child(skip_button)
	start_button = UiKit.primary_button("Start drill", 46, 17)
	start_button.name = "Start"
	start_button.custom_minimum_size.x = UiKit.px(170)
	start_button.pressed.connect(_answer.bind(true))
	buttons.add_child(start_button)
	UiKit.pop_in(card)
	_read_aloud()


## What the box on the card is called.
func _box_title() -> String:
	match _kind():
		"review":
			return "The case"
		"teach":
			return "What she wants to learn"
	return "Did you know?"


## What the box says: a true story, the case, or the lesson.
func _box_text() -> String:
	match _kind():
		"review":
			var entry: Dictionary = plan.get("case", {})
			var condition := Conditions.get_condition(str(entry.get("condition", "")))
			var person := {"first": entry.get("first", ""), "last": entry.get("last", ""), "sex": entry.get("sex", "m")}
			return "Day %d. %s, %d: %s. %s" % [int(entry.get("day", 0)), NameMaker.called(person, int(entry.get("age", 40))),
				int(entry.get("age", 40)), _lower_first(str(condition.get("board", ""))), CaseReview.outcome_text(entry)]
		"teach":
			var lesson := Lessons.lesson(str(plan.get("lesson", "")))
			var facts: Array = lesson.get("facts", [])
			return "Lesson %d of %d. %s" % [Lessons.number(str(plan.get("lesson", ""))), Lessons.ids().size(),
				str(facts[0]) if not facts.is_empty() else ""]
	return Drills.fact_for(day)


static func _lower_first(text: String) -> String:
	return text.substr(0, 1).to_lower() + text.substr(1)


## The trainer says the opener, then tells the story. A review or a lesson
## is told once its task opens.
func _read_aloud() -> void:
	if _kind() != "station":
		return
	var said := Drills.opener(station, day)
	if said.is_empty():
		_on_opener_done()
		return
	line = Speech.say(said, trainer, Callable(), Callable(), _on_opener_done)


func _on_opener_done() -> void:
	if _done or not is_inside_tree():
		return
	var told := Drills.fact_for(day)
	if Aloud.brief():
		# It is on the card, and quicker to read.
		Speech.written(told, trainer)
		return
	line = Speech.say(told, trainer)


func _process(_delta: float) -> void:
	# Wrapped text knows its height only once laid out: fit over the first frames.
	if _fitted < 4:
		_fitted += 1
		_fit_words()


## Gives the words the height they need, or what the screen has left once
## the title and buttons are in.
func _fit_words() -> void:
	if not is_inside_tree():
		return
	var needed := _body.get_combined_minimum_size().y
	var room := UiKit.safe_insets()
	var others := _card.get_combined_minimum_size().y - _scroll.custom_minimum_size.y
	var left := get_viewport_rect().size.y - UiKit.px(24) - room.z - others
	_scroll.custom_minimum_size.y = minf(needed, maxf(left, UiKit.px(80)))


## What turning up is worth, and the best to beat.
func _reward_text() -> String:
	var rank := profile.rank()
	var text := "Free XP: +%d just for turning up, +%d a star, +%d for a new best." % [
		Drills.xp(rank, 0, false), Drills.xp(rank, 1, false) - Drills.xp(rank, 0, false),
		Drills.xp(rank, 0, true) - Drills.xp(rank, 0, false)]
	if _kind() != "station":
		return "Free XP: +%d just for turning up, +%d a star." % [Drills.xp(rank, 0, false),
			Drills.xp(rank, 1, false) - Drills.xp(rank, 0, false)]
	var best := profile.best_score(station)
	if best >= 0:
		text += " Your best: %d." % best
	return text


func _answer(start: bool) -> void:
	if _done:
		return
	_done = true
	if line > 0:
		Speech.stop_line(line)
		line = 0
	Sfx.play(get_parent(), "tap", -8.0)
	# Gone at once, so the first tap on the station isn't caught by the card
	# on its way out.
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if start:
		start_pressed.emit()
	else:
		skip_pressed.emit()
	queue_free()

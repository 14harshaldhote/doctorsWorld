class_name WelcomeCard
extends CanvasLayer
## The card on the first open of a new real-world day: where the doctor was
## (Recap), the XP for coming in, how many days in a row, and what tomorrow
## is worth. One button on.

signal closed

var reward := {}
var recap := {}
var go_button: Button
var _done := false


func _init(for_reward: Dictionary = {}, last_time: Dictionary = {}) -> void:
	reward = for_reward
	recap = last_time


func _ready() -> void:
	name = "WelcomeCard"
	layer = 60
	var root := Control.new()
	root.name = "Root"
	root.theme = UiKit.theme()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UiKit.fill(root))
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.08, 0.1, 0.62)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(UiKit.fill(shade))
	var centre := CenterContainer.new()
	root.add_child(UiKit.fill(centre))
	var card := UiKit.panel(Color(12 / 255.0, 30 / 255.0, 36 / 255.0, 0.98), 20, Vector2(28, 22))
	card.name = "Card"
	card.custom_minimum_size.x = UiKit.px(440 if recap.is_empty() else 560)
	var style := card.get_theme_stylebox("panel") as StyleBoxFlat
	style.border_color = Color(UiKit.AMBER, 0.5)
	style.set_border_width_all(2)
	centre.add_child(card)
	var column := UiKit.vbox(10)
	card.add_child(column)
	if recap.is_empty():
		column.add_child(UiKit.kicker("Welcome back"))
		_add_reward(column)
	else:
		_add_recap(column)
	UiKit.pop_in(card)


## A career's first days, before there is anything to remember.
func _add_reward(column: VBoxContainer) -> void:
	var streak := int(reward.get("streak", 1))
	var headline := _wrapped(UiKit.heading(_headline(streak), 24), "Headline")
	column.add_child(headline)
	var row := UiKit.hbox(10)
	column.add_child(row)
	row.add_child(_star())
	var body := _wrapped(UiKit.label("+%d XP for coming in today." % int(reward.get("xp", 0)), 17, UiKit.AMBER, UiKit.heavy_font()), "Body")
	row.add_child(body)
	column.add_child(_wrapped(UiKit.label(_tomorrow_text(streak), 13, UiKit.TEXT_SOFT), "Tomorrow"))
	var buttons := UiKit.hbox(12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)
	buttons.add_child(_go("Start the day"))


## Last time at Riverside: a line from the diary, the question that is still
## open, what is waiting, and the day's XP small at the bottom.
func _add_recap(column: VBoxContainer) -> void:
	column.add_child(UiKit.kicker("Last time at Riverside · Day %d" % int(recap["day"])))
	var page := UiKit.hbox(12)
	page.name = "Diary"
	var edge := ColorRect.new()
	edge.color = Color(UiKit.AMBER, 0.8)
	edge.custom_minimum_size.x = UiKit.px(3)
	page.add_child(edge)
	page.add_child(_wrapped(UiKit.label(str(recap["diary"]), 16, UiKit.TEXT, UiKit.body_font()), "Said"))
	column.add_child(page)
	if not str(recap["question"]).is_empty():
		var open := UiKit.hbox(10)
		open.name = "Open"
		var folder := UiIcon.make("file", 24, UiKit.AMBER)
		folder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		open.add_child(folder)
		var words := UiKit.vbox(0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_child(_wrapped(UiKit.label(str(recap["title"]) + ", still open", 12, UiKit.TEXT_SOFT, UiKit.heavy_font()), "Title"))
		words.add_child(_wrapped(UiKit.label(str(recap["question"]), 15, UiKit.AMBER, UiKit.heavy_font()), "Question"))
		open.add_child(words)
		column.add_child(open)
	column.add_child(_wrapped(UiKit.label(str(recap["now"]), 15, UiKit.TEXT, UiKit.heavy_font()), "Now"))
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.12)
	line.custom_minimum_size.y = maxf(1.0, UiKit.px(1))
	column.add_child(line)
	var foot := UiKit.hbox(10)
	column.add_child(foot)
	foot.add_child(_star())
	var streak := int(reward.get("streak", 1))
	var words := UiKit.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pay := "+%d XP for coming in" % int(reward.get("xp", 0))
	words.add_child(_wrapped(UiKit.label(pay + (", day %d in a row" % streak if streak >= 2 else ""), 14, UiKit.AMBER, UiKit.heavy_font()), "Body"))
	words.add_child(_wrapped(UiKit.label(_tomorrow_text(streak), 12, UiKit.TEXT_SOFT), "Tomorrow"))
	foot.add_child(words)
	foot.add_child(_go("Carry on"))


func _headline(streak: int) -> String:
	return "Day %d in a row" % streak if streak >= 2 else "Good to see you"


func _star() -> Control:
	var icon := UiIcon.make("star", 26, UiKit.AMBER)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return icon


func _go(text: String) -> Button:
	go_button = UiKit.primary_button(text, 46, 17)
	go_button.name = "Go"
	go_button.custom_minimum_size.x = UiKit.px(150)
	go_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	go_button.pressed.connect(close)
	return go_button


func _wrapped(made: Label, called: String) -> Label:
	made.name = called
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made


func _tomorrow_text(streak: int) -> String:
	var next := int(reward.get("next", 0))
	if bool(reward.get("forgiven", false)):
		return "You missed a day, and somebody signed the register for you. That works once a week."
	if streak - 1 >= DailyReward.MAX_STEPS:
		return "Tomorrow is worth +%d XP again. A full week, every day. The ward has noticed." % next
	return "Come back tomorrow for +%d XP. The streak grows every day for a week." % next


func close() -> void:
	if _done:
		return
	_done = true
	Sfx.play(get_parent(), "chime", -10.0)
	closed.emit()
	queue_free()

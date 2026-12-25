class_name CareerMap
extends Control
## The career map, over the paused game: the whole road from Intern to the
## never-ending days with where the doctor stands and what the next stop
## needs, the race against Dr. Varun Khanna, and the wall of letters from
## the people they looked after; today's 60-second case and this week's
## mystery; the team and what they think of the doctor; and the badges. Back
## to work closes it.

signal closed

var profile: PlayerProfile
var page := ""
var close_button: Button
var map_chip: Button
var letters_chip: Button
var today_chip: Button
var team_chip: Button
var badges_chip: Button
## The 60-second case while it's being played, over the card.
var case_view: CrisisView
## The answer picked for the weekly mystery, before the guess is made.
var mystery_pick := ""
var _card: PanelContainer
var body: VBoxContainer
var scroll: ScrollContainer
var reader: ReaderPanel
var _done := false


## The Team page's colours for people's moods (Moods).
const MOOD_COLOURS := {"glad": UiKit.MINT, "tired": UiKit.TEXT_KICKER, "cross": UiKit.CORAL, "low": UiKit.TEXT_LABEL,
	"restless": UiKit.AMBER}
## While the phone's date is earlier than one the career has seen.
const TIME_TRAVEL := "Your phone's date has gone back in time. Today's case and the mystery wait for the real date " \
	+ "to catch up. Time travel is not a medical skill."

func _init(for_profile: PlayerProfile = null, first_page: String = "map") -> void:
	profile = for_profile if for_profile != null else PlayerProfile.new()
	page = first_page


## A still screen: the game asks for fewer frames while it shows.
func _enter_tree() -> void:
	FrameBudget.calm(true)


func _exit_tree() -> void:
	FrameBudget.calm(false)


func _ready() -> void:
	name = "CareerMap"
	theme = UiKit.theme()
	UiKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.08, 0.1, 0.66)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.fill(shade))
	var card := UiKit.panel(Color(10 / 255.0, 26 / 255.0, 31 / 255.0, 0.99), 20, Vector2(22, 16))
	card.name = "Card"
	_card = card
	var style := card.get_theme_stylebox("panel") as StyleBoxFlat
	style.border_color = Color(UiKit.MINT, 0.3)
	style.set_border_width_all(2)
	UiKit.fill(card)
	card.offset_left = UiKit.px(32)
	card.offset_right = -UiKit.px(32)
	card.offset_top = UiKit.px(14)
	card.offset_bottom = -UiKit.px(14)
	UiKit.keep_off_edges(card)
	add_child(card)
	var column := UiKit.vbox(8)
	card.add_child(column)

	var header := UiKit.hbox(12)
	column.add_child(header)
	var titles := UiKit.vbox(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	var kicker := UiKit.kicker("Your career · %s · Day %d" % [Standing.title(profile), profile.day])
	kicker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	kicker.custom_minimum_size.x = UiKit.px(60)
	titles.add_child(kicker)
	var name_line := UiKit.heading(profile.full_title(), 22)
	name_line.name = "Who"
	name_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(name_line)
	close_button = UiKit.primary_button("Back to work", 44, 16)
	close_button.name = "Close"
	close_button.custom_minimum_size.x = UiKit.px(130)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(close)
	header.add_child(close_button)

	# The pages, on a row of their own: five chips and a name don't fit
	# beside each other on a phone.
	var chips := UiKit.hbox(10)
	chips.name = "Pages"
	column.add_child(chips)
	map_chip = UiKit.chip("Map", true, 40)
	map_chip.name = "MapChip"
	map_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	map_chip.pressed.connect(show_page.bind("map"))
	chips.add_child(map_chip)
	letters_chip = UiKit.chip(_letters_chip_text(), false, 40)
	letters_chip.name = "LettersChip"
	letters_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	letters_chip.pressed.connect(show_page.bind("letters"))
	chips.add_child(letters_chip)
	today_chip = UiKit.chip(_today_chip_text(), false, 40)
	today_chip.name = "TodayChip"
	today_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	today_chip.pressed.connect(show_page.bind("today"))
	chips.add_child(today_chip)
	team_chip = UiKit.chip("Team", false, 40)
	team_chip.name = "TeamChip"
	team_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	team_chip.pressed.connect(show_page.bind("team"))
	chips.add_child(team_chip)
	badges_chip = UiKit.chip("Badges", false, 40)
	badges_chip.name = "BadgesChip"
	badges_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badges_chip.pressed.connect(show_page.bind("badges"))
	chips.add_child(badges_chip)

	scroll = ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	body = UiKit.vbox(10)
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var first := page
	page = ""
	show_page(first)
	UiKit.pop_in(card, 0.22)


func _letters_chip_text() -> String:
	var unread := Letters.unread_count(profile)
	return "Letters · %d new" % unread if unread > 0 else "Letters"


## "Today · new" while the day's case or the week's guess is still to do.
func _today_chip_text() -> String:
	return "Today · new" if CareerMap.today_waiting(profile) else "Today"


## True while today's 60-second case or this week's mystery guess is waiting
## (from meeting Dr. Iyer on Day 1: she runs the case).
static func today_waiting(profile: PlayerProfile) -> bool:
	if not CareerMap.today_open(profile) or ClockGuard.rolled_back(profile):
		return false
	return not DailyCase.played_today(profile) or not WeeklyMystery.guessed(profile)


## The Today page opens once Dr. Iyer has met the doctor (Day 1).
static func today_open(profile: PlayerProfile) -> bool:
	return profile.has_flag("met_iyer") or profile.day >= Ward.FIRST_DAY


## "map", "letters", "today", "team" or "badges", as a tap on its chip does.
func show_page(which: String) -> void:
	if which == page:
		return
	page = which
	UiKit.set_chip(map_chip, which == "map")
	UiKit.set_chip(letters_chip, which == "letters")
	UiKit.set_chip(today_chip, which == "today")
	UiKit.set_chip(team_chip, which == "team")
	UiKit.set_chip(badges_chip, which == "badges")
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	match which:
		"letters":
			_build_letters()
		"today":
			_build_today()
		"team":
			_build_team()
		"badges":
			_build_badges()
		_:
			_build_map()
	scroll.scroll_vertical = 0


## Builds the page on show again (after a case, a guess or a letter).
func refresh_page() -> void:
	var keep := page
	page = ""
	show_page(keep)
	today_chip.text = _today_chip_text()
	letters_chip.text = _letters_chip_text()


# --- The map ---------------------------------------------------------------

func _build_map() -> void:
	body.add_child(_race_card())
	var stops := Career.stops(profile)
	for stop: Dictionary in stops:
		body.add_child(_stop_row(stop))
		if int(stop["rank"]) == Rank.SENIOR_RESIDENT:
			body.add_child(_roads_row())
	var endless := {"title": "Never-ending days", "days": "Day 29 onwards", "line": Career.endless_line(profile),
		"state": "here" if profile.day >= DayHooks.LAST_STORY_DAY else "locked", "rank": -1}
	body.add_child(_stop_row(endless))
	body.add_child(_stop_row(Career.endings_stop(profile)))


func _race_card() -> Control:
	var card := UiKit.panel(Color(UiKit.CORAL, 0.1), 16, Vector2(16, 12))
	card.name = "Race"
	var column := UiKit.vbox(6)
	card.add_child(column)
	column.add_child(UiKit.kicker("The race"))
	var title := UiKit.label("%s · %s" % [Rival.NAME, Rival.title(profile)], 17, UiKit.TEXT, UiKit.heavy_font())
	title.name = "RivalName"
	column.add_child(title)
	if not Rival.racing(profile) or profile.count("rival_from") < Rival.FIRST_DAY:
		column.add_child(_wrapped("Your batchmate from graduation. He took the CarePlus job, the CarePlus car and the CarePlus " +
			"hoarding at the highway signal. The race starts when you reach the ward.", 14, UiKit.TEXT_SOFT, "RaceLine"))
		return card
	if profile.count("rival_from") != Rival.stretch_start(profile.day):
		# Between two months (the drill before a new one): the new month
		# starts counting on the ward.
		column.add_child(_wrapped("A new month starts on the ward this morning. Varun has already posted a motivational " +
			"quote about it. Something about eagles, na.", 14, UiKit.TEXT_SOFT, "RaceLine"))
		var settled := Rival.record(profile)
		if not settled.is_empty():
			column.add_child(_wrapped(settled, 13, UiKit.AMBER, "Record"))
		return card
	var start := Rival.stretch_start(profile.day)
	var since := maxi(start, profile.count("rival_since"))
	var through := profile.day - 1
	var yours := Rival.yours(profile)
	var his := Rival.his(profile, through) if through >= since else 0
	var top := maxi(maxi(yours, his), 1)
	column.add_child(_wrapped("Young Doctor of the Month, Days %d to %d. The DMA scores you both on patients, not paperwork." % [
		start, Rival.stretch_end(profile.day)], 13, UiKit.TEXT_SOFT, "Month"))
	var prize := Rival.prize(Rival.prize_for(profile, start))
	column.add_child(_wrapped("The prize: %s." % str(prize.get("name", "")), 13, UiKit.AMBER, "Prize"))
	column.add_child(_race_bar("You", yours, top, UiKit.MINT, "YouBar"))
	column.add_child(_race_bar(Rival.SHORT, his, top, UiKit.CORAL, "HisBar"))
	var parts := PackedStringArray()
	for entry: Array in Rival.breakdown(profile):
		if int(entry[1]) != 0:
			parts.append("%s %+d" % [str(entry[0]), int(entry[1])])
	column.add_child(_wrapped("Yours: " + (" · ".join(parts) if not parts.is_empty() else "nothing yet. The month is young."),
		12, UiKit.TEXT_SOFT, "Breakdown"))
	var said := ""
	if through >= since:
		said = "Yesterday: " + str(Rival.day_entry(through)[1])
	else:
		said = "A new month. Varun has already posted a motivational quote about it."
	column.add_child(_wrapped(said, 13, UiKit.TEXT, "RivalDay"))
	var record := Rival.record(profile)
	if not record.is_empty():
		column.add_child(_wrapped(record, 13, UiKit.AMBER, "Record"))
	return card


func _race_bar(who: String, amount: int, top: int, colour: Color, node_name: String) -> Control:
	var row := UiKit.hbox(10)
	row.name = node_name
	var label := UiKit.label(who, 14, UiKit.TEXT, UiKit.heavy_font())
	label.custom_minimum_size.x = UiKit.px(70)
	row.add_child(label)
	var track := Control.new()
	track.custom_minimum_size = Vector2(0, UiKit.px(14))
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(track)
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.08)
	track.add_child(UiKit.fill(back))
	var fill := ColorRect.new()
	fill.name = "Fill"
	fill.color = colour
	fill.anchor_bottom = 1.0
	fill.anchor_right = clampf(float(amount) / float(top), 0.0, 1.0)
	track.add_child(fill)
	var value := UiKit.label("%d pts" % amount, 14, colour, UiKit.heavy_font())
	value.name = "Value"
	value.custom_minimum_size.x = UiKit.px(90)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	return row


func _stop_row(stop: Dictionary) -> Control:
	var state := str(stop["state"])
	var tint := Color(UiKit.MINT, 0.14) if state == "here" else Color(1, 1, 1, 0.04 if state == "locked" else 0.07)
	var card := UiKit.panel(tint, 16, Vector2(16, 12))
	card.name = "Stop" + str(stop["title"]).replace(" ", "").replace("-", "")
	if state == "here":
		var style := card.get_theme_stylebox("panel") as StyleBoxFlat
		style.border_color = Color(UiKit.MINT, 0.6)
		style.set_border_width_all(2)
	var row := UiKit.hbox(14)
	card.add_child(row)
	var icon_kind := {"done": "check", "here": "dot", "locked": "lock"}.get(state, "circle") as String
	var icon := UiIcon.make(icon_kind, 26, UiKit.MINT if state != "locked" else UiKit.TEXT_SOFT)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var column := UiKit.vbox(4)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	var heading := UiKit.hbox(10)
	column.add_child(heading)
	var title := UiKit.label(str(stop["title"]), 17, UiKit.TEXT if state != "locked" else UiKit.TEXT_SOFT, UiKit.heavy_font())
	title.name = "Title"
	heading.add_child(title)
	var days := UiKit.label(str(stop["days"]), 13, UiKit.TEXT_SOFT)
	days.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(days)
	if state == "here":
		var endless := int(stop["rank"]) < 0
		var you := UiKit.label("Still here. Obviously." if endless else "You are here", 12, UiKit.AMBER, UiKit.heavy_font())
		you.name = "StillHere" if endless else "Here"
		you.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		heading.add_child(you)
	column.add_child(_wrapped(str(stop["line"]), 14, UiKit.TEXT if state != "locked" else UiKit.TEXT_SOFT, "Line"))
	if state == "here" and int(stop["rank"]) >= 0:
		var goals := UiKit.vbox(4)
		goals.name = "Goals"
		column.add_child(goals)
		for goal: Dictionary in Career.goals(profile):
			var goal_row := UiKit.hbox(8)
			var mark := UiIcon.make("check" if bool(goal["done"]) else "circle", 16, UiKit.AMBER)
			mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			goal_row.add_child(mark)
			var text := _wrapped(str(goal["text"]), 13, UiKit.TEXT, "Goal")
			goal_row.add_child(text)
			goals.add_child(goal_row)
	return card


func _roads_row() -> Control:
	var card := UiKit.panel(Color(1, 1, 1, 0.04), 16, Vector2(16, 12))
	card.name = "Roads"
	var column := UiKit.vbox(8)
	card.add_child(column)
	column.add_child(UiKit.kicker("The road splits"))
	var chips := UiKit.flow(8)
	chips.name = "RoadChips"
	column.add_child(chips)
	for road: Dictionary in Career.ROADS:
		var open := bool(road["open"])
		var chip := UiKit.chip(str(road["name"]) + ("" if open else " · coming"), open, 36)
		chip.name = str(road["id"]).capitalize()
		chip.disabled = not open
		chip.focus_mode = Control.FOCUS_NONE
		chips.add_child(chip)
	column.add_child(_wrapped(Career.ROADS_LINE, 13, UiKit.TEXT_SOFT, "RoadsLine"))
	return card


# --- Today: the 60-second case and the weekly mystery -------------------------

func _build_today() -> void:
	body.add_child(_daily_card())
	body.add_child(_mystery_card())


func _daily_card() -> Control:
	var card := UiKit.panel(Color(UiKit.MINT, 0.08), 16, Vector2(16, 12))
	card.name = "DailyCase"
	var column := UiKit.vbox(6)
	card.add_child(column)
	var today := DailyReward.today()
	column.add_child(UiKit.kicker("The 60-second case · %s · %s" % [_day_name(today), DailyCase.level_for(today)]))
	var run := DailyCase.streak(profile)
	if not CareerMap.today_open(profile):
		column.add_child(_wrapped("Casualty opens to you once you've met Dr. Iyer. She'll say, " +
			"\"Sixty seconds is how long you take to find the stethoscope.\"", 14, UiKit.TEXT_SOFT, "DailyLine"))
		return card
	if DailyCase.played_today(profile):
		column.add_child(UiKit.label("Today's case: %d / 100" % profile.count("daily_case_score"), 17, UiKit.TEXT, UiKit.heavy_font()))
		column.add_child(_wrapped("Streak: %d day%s · best %d. A new case at midnight, the same one for every doctor in the country." %
			[run, "" if run == 1 else "s", profile.count("daily_case_best")], 14, UiKit.TEXT_SOFT, "DailyLine"))
		column.add_child(_share_row())
		column.add_child(_check_row())
		return card
	if ClockGuard.rolled_back(profile):
		column.add_child(_wrapped(TIME_TRAVEL, 14, UiKit.TEXT_SOFT, "DailyLine"))
		return card
	column.add_child(UiKit.label("One emergency. One minute. The same case for every doctor today.", 17, UiKit.TEXT,
		UiKit.heavy_font()))
	var line := "Easy Monday to Wednesday, hard on Thursday and Friday, extreme at the weekend, because casualty is."
	if run > 0:
		line = "Streak: %d day%s. Play today or it starts again from one. No pressure. (Pressure.)" % [run, "" if run == 1 else "s"]
	column.add_child(_wrapped(line, 14, UiKit.TEXT_SOFT, "DailyLine"))
	var start := UiKit.primary_button("Start the minute", 44, 16)
	start.name = "StartCase"
	start.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	start.custom_minimum_size.x = UiKit.px(200)
	start.pressed.connect(start_daily_case)
	column.add_child(start)
	return card


## "Share on WhatsApp" and "Copy" for today's result, once it's played.
func _share_row() -> Control:
	var row := UiKit.hbox(8)
	row.name = "ShareRow"
	var text := DailyCase.share_text(profile)
	var whatsapp := UiKit.primary_button("Share on WhatsApp", 40, 15)
	whatsapp.name = "ShareWhatsApp"
	whatsapp.pressed.connect(func() -> void:
		Share.whatsapp(text)
		whatsapp.text = "Shared · copied too")
	row.add_child(whatsapp)
	var copy := UiKit.ghost_button("Copy", 40, 15)
	copy.name = "ShareCopy"
	copy.pressed.connect(func() -> void:
		Share.copy(text)
		copy.text = "Copied")
	row.add_child(copy)
	return row


## "Check a friend's result": reads a pasted result and says whether it adds up.
func _check_row() -> Control:
	var column := UiKit.vbox(4)
	column.name = "CheckRow"
	var button := UiKit.ghost_button("Check a friend's result", 36, 14)
	button.name = "CheckFriend"
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(button)
	var line := _wrapped("Copy their result from WhatsApp, then tap. Edited ones don't add up.", 13, UiKit.TEXT_SOFT, "CheckLine")
	column.add_child(line)
	button.pressed.connect(func() -> void:
		var verdict := DailyCase.check_shared(Share.paste())
		line.text = CareerMap.check_words(verdict)
		line.add_theme_color_override("font_color", UiKit.MINT if bool(verdict.get("ok", false)) else UiKit.TEXT_SOFT))
	return column


static func check_words(verdict: Dictionary) -> String:
	if bool(verdict.get("ok", false)):
		return "That one's real: case #%d, %d of %d right in %ds. Annoying, isn't it?" % [int(verdict["number"]),
			int(verdict["right"]), int(verdict["steps"]), int(verdict["seconds"])]
	if str(verdict.get("why", "")) == "edited":
		return "That doesn't add up. Either WhatsApp mangled it or your friend has been editing. We know where our money is."
	return "Nothing to check. Copy a friend's result from WhatsApp first, then tap here."


static func _day_name(date: String) -> String:
	return str((WeeklyMystery.WEEKDAYS + ["Saturday", "Sunday"])[WeeklyMystery.weekday(date)])


## Plays today's 60-second case over the career map.
func start_daily_case() -> CrisisView:
	if case_view != null or DailyCase.played_today(profile) or not CareerMap.today_open(profile) \
			or ClockGuard.rolled_back(profile):
		return case_view
	var task := DailyCase.make()
	case_view = CrisisView.new(task)
	case_view.name = "DailyCaseView"
	case_view.kicker_override = "60-second case · %s · %s" % [_day_name(DailyReward.today()), task.difficulty]
	case_view.done_text = "Back to the career"
	case_view.can_retry = false
	case_view.task_finished.connect(_on_case_finished)
	case_view.done_pressed.connect(_close_case)
	# Leaving early hands the case in as it stands.
	case_view.leave_pressed.connect(func() -> void:
		if not task.finished:
			task.time_total = 0.001)
	_card.visible = false
	add_child(case_view)
	return case_view


func _on_case_finished(task: TrainingTask) -> void:
	var result := DailyCase.record(profile, task as CrisisTask)
	var new := Badges.check(profile)
	var reward := "+%d XP · streak %d" % [int(result.get("xp", 0)), int(result.get("streak", 0))] if not result.is_empty() else ""
	if not new.is_empty():
		reward += " · " + Badges.toast_text(new)
	case_view.share_text = DailyCase.share_text(profile)
	case_view.show_result(reward)


func _close_case() -> void:
	if case_view == null:
		return
	remove_child(case_view)
	case_view.queue_free()
	case_view = null
	_card.visible = true
	refresh_page()


func _process(delta: float) -> void:
	if case_view != null:
		case_view.tick(delta)


func _mystery_card() -> Control:
	var card := UiKit.panel(Color(UiKit.AMBER, 0.08), 16, Vector2(16, 12))
	card.name = "Mystery"
	var column := UiKit.vbox(6)
	card.add_child(column)
	var mystery := WeeklyMystery.current()
	column.add_child(UiKit.kicker("This week's mystery · a new clue every weekday"))
	column.add_child(UiKit.label(str(mystery.get("title", "")), 17, UiKit.TEXT, UiKit.heavy_font()))
	column.add_child(_wrapped(str(mystery.get("patient", "")), 14, UiKit.TEXT_SOFT, "Patient"))
	var open := WeeklyMystery.clues_open()
	var clues: Array = mystery.get("clues", [])
	for index in clues.size():
		var row := UiKit.hbox(8)
		row.name = "Clue%d" % (index + 1)
		column.add_child(row)
		var number := UiKit.label("%d" % (index + 1), 14, UiKit.AMBER if index < open else UiKit.TEXT_SOFT, UiKit.heavy_font())
		number.custom_minimum_size.x = UiKit.px(18)
		number.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(number)
		if index < open:
			row.add_child(_wrapped(str(clues[index]), 14, UiKit.TEXT, "Text"))
		else:
			row.add_child(_wrapped("Opens on %s." % WeeklyMystery.opens_on(index), 14, UiKit.TEXT_SOFT, "Text"))
	if WeeklyMystery.guessed(profile):
		var right := profile.count("mystery_right") == 1
		var options: Array = mystery.get("options", [])
		var pick := profile.count("mystery_pick")
		var said := str(options[pick]["text"]) if pick < options.size() else ""
		var verdict := ("Right, on %d clue%s. A new mystery on Monday." % [profile.count("mystery_clues"),
			"" if profile.count("mystery_clues") == 1 else "s"]) if right \
			else "You said %s. It wasn't. A new mystery on Monday, and a new chance to be confidently wrong." % said
		column.add_child(_wrapped(verdict, 15, UiKit.MINT if right else UiKit.CORAL, "Verdict"))
		column.add_child(_wrapped(str(mystery.get("explain", "")), 14, UiKit.TEXT, "Explain"))
		return card
	if ClockGuard.rolled_back(profile):
		column.add_child(_wrapped(TIME_TRAVEL, 13, UiKit.TEXT_SOFT, "Rules"))
		return card
	column.add_child(_wrapped("One guess all week. Right on %d clue%s today: +%d XP. Every day you wait, it's worth less, " %
		[open, "" if open == 1 else "s", WeeklyMystery.xp_for(open)] + "and you're surer. Classic medicine.", 13, UiKit.TEXT_SOFT, "Rules"))
	var grid := UiKit.grid(3, 8)
	grid.name = "Options"
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(grid)
	for option: Dictionary in mystery.get("options", []):
		var chip := UiKit.chip(str(option["text"]), mystery_pick == str(option["id"]), 40)
		chip.name = str(option["id"]).to_pascal_case()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.clip_text = true
		chip.pressed.connect(pick_mystery.bind(str(option["id"])))
		grid.add_child(chip)
	var go := UiKit.primary_button("Make my one guess", 44, 16)
	go.name = "Guess"
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	go.custom_minimum_size.x = UiKit.px(220)
	go.disabled = mystery_pick.is_empty()
	go.pressed.connect(guess_mystery)
	column.add_child(go)
	return card


func pick_mystery(option_id: String) -> void:
	mystery_pick = option_id
	refresh_page()


## The week's one guess, with whatever is picked.
func guess_mystery() -> Dictionary:
	if mystery_pick.is_empty():
		return {}
	var result := WeeklyMystery.guess(profile, mystery_pick)
	mystery_pick = ""
	if not result.is_empty():
		var new := Badges.check(profile)
		if not new.is_empty():
			result["badges"] = new
		Sfx.ui("tap", -8.0)
	refresh_page()
	return result


# --- Badges ------------------------------------------------------------------

func _build_badges() -> void:
	Badges.check(profile)
	var earned := Badges.earned(profile).size()
	body.add_child(_wrapped("%d of %d badges" % [earned, Badges.ALL.size()], 15, UiKit.TEXT, "BadgeCount"))
	body.add_child(_wrapped("Badges don't pay XP. They pay in a warm feeling, which the hospital also doesn't pay for.", 13,
		UiKit.TEXT_SOFT, "BadgeHint"))
	var grid := UiKit.grid(3, 10)
	grid.name = "BadgeWall"
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	for badge: Array in Badges.ALL:
		grid.add_child(_badge_card(badge))


func _badge_card(badge: Array) -> Control:
	var won := Badges.has(profile, str(badge[0]))
	var card := UiKit.panel(Color(UiKit.MINT, 0.12) if won else Color(1, 1, 1, 0.04), 14, Vector2(12, 10))
	card.name = "Badge_" + str(badge[0])
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := UiKit.vbox(3)
	card.add_child(column)
	var top := UiKit.hbox(6)
	column.add_child(top)
	top.add_child(UiIcon.make("star" if won else "lock", 16, UiKit.AMBER if won else UiKit.TEXT_SOFT))
	var title := UiKit.label(str(badge[1]), 14, UiKit.TEXT if won else UiKit.TEXT_SOFT, UiKit.heavy_font())
	title.name = "Title"
	top.add_child(title)
	column.add_child(_wrapped(str(badge[2]) if won else str(badge[3]), 12, UiKit.TEXT if won else UiKit.TEXT_SOFT, "Line"))
	return card


# --- The team ----------------------------------------------------------------

func _build_team() -> void:
	body.add_child(_wrapped(str(Team.data()["heading"]), 13, UiKit.TEXT_SOFT, "TeamHint"))
	var grid := UiKit.grid(3, 10)
	grid.name = "TeamWall"
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	for entry: Dictionary in Team.met(profile):
		grid.add_child(_team_card(entry))
	var strangers := Team.unmet_text(profile)
	if not strangers.is_empty():
		body.add_child(_wrapped(strangers, 13, UiKit.TEXT_SOFT, "TeamUnmet"))


func _team_card(entry: Dictionary) -> Control:
	var value := int(entry["trust"])
	var sure := Team.band(value) == 2
	var card := UiKit.panel(Color(UiKit.MINT, 0.12) if sure else Color(1, 1, 1, 0.05), 14, Vector2(12, 10))
	card.name = "Team_" + str(entry["id"])
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := UiKit.vbox(3)
	card.add_child(column)
	column.add_child(_wrapped(str(entry["name"]), 14, UiKit.TEXT, "Name", true))
	column.add_child(_wrapped(str(entry["role"]), 11, UiKit.TEXT_SOFT, "Role", true))
	var row := UiKit.hbox(8)
	row.name = "Trust"
	column.add_child(row)
	var track := ProgressBar.new()
	track.name = "Track"
	track.show_percentage = false
	track.value = value
	track.custom_minimum_size = Vector2(0, UiKit.px(7))
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_theme_stylebox_override("background", UiKit.box(Color(1, 1, 1, 0.16), 4))
	track.add_theme_stylebox_override("fill", UiKit.box(UiKit.CORAL if Team.band(value) == 0 else UiKit.MINT, 4))
	row.add_child(track)
	var number := UiKit.label("Trust %d" % value, 11, UiKit.TEXT, UiKit.heavy_font())
	number.name = "Value"
	row.add_child(number)
	column.add_child(_wrapped(str(entry["line"]), 12, UiKit.TEXT, "Line"))
	# Their mood today (1.47.0), and what gave it away.
	if not str(entry["mood"]).is_empty():
		var mood := UiKit.label(("Today: " + Moods.word(str(entry["mood"]))).to_upper(), 11,
				MOOD_COLOURS.get(str(entry["mood"]), UiKit.TEXT_SOFT), UiKit.heavy_font())
		mood.name = "Mood"
		column.add_child(mood)
		column.add_child(_wrapped(str(entry["today"]), 12, UiKit.TEXT_SOFT, "Today"))
	return card


# --- The letters -------------------------------------------------------------

func _build_letters() -> void:
	var arrived := Letters.arrived(profile).size()
	var unread := Letters.unread_count(profile)
	var count := "%d of %d letters on your wall" % [arrived, Letters.slots().size()]
	if unread > 0:
		count += " · %d new" % unread
	body.add_child(_wrapped(count, 15, UiKit.TEXT, "LetterCount"))
	body.add_child(_wrapped("Which letter comes depends on what you did for them. Some people don't write. " +
		"Some write to complain, which also counts, technically.", 13, UiKit.TEXT_SOFT, "LetterHint"))
	var grid := UiKit.grid(3, 10)
	grid.name = "Wall"
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	for slot: Dictionary in Letters.slots():
		grid.add_child(_letter_card(slot))


func _letter_card(slot: Dictionary) -> Control:
	var state := Letters.state(profile, slot)
	var letter := Letters.letter_for(profile, slot) if state == "arrived" else {}
	var unread := state == "arrived" and not Letters.is_read(profile, slot)
	var button := Button.new()
	button.name = "Letter_" + str(slot.get("id", ""))
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, UiKit.px(92))
	var colour := Color(UiKit.AMBER, 0.16) if unread else Color(1, 1, 1, 0.07 if state == "arrived" else 0.03)
	var border := Color(UiKit.AMBER, 0.7) if unread else Color.TRANSPARENT
	for which in ["normal", "hover", "focus", "disabled"]:
		button.add_theme_stylebox_override(which, UiKit.box(colour, 14, border, 2 if unread else 0))
	button.add_theme_stylebox_override("pressed", UiKit.box(Color(UiKit.MINT, 0.25), 14))
	var inside := UiKit.vbox(3)
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.fill(inside)
	inside.offset_left = UiKit.px(12)
	inside.offset_right = -UiKit.px(12)
	inside.offset_top = UiKit.px(10)
	inside.offset_bottom = -UiKit.px(8)
	button.add_child(inside)
	match state:
		"arrived":
			var kicker := UiKit.label("New letter" if unread else "Read", 11, UiKit.AMBER if unread else UiKit.TEXT_SOFT,
				UiKit.heavy_font())
			inside.add_child(kicker)
			inside.add_child(_wrapped(str(letter.get("title", "")), 14, UiKit.TEXT, "Title", true))
			inside.add_child(_wrapped("From " + str(letter.get("from", "")), 12, UiKit.TEXT_SOFT, "From", true))
			button.pressed.connect(open_letter.bind(slot))
		"none":
			inside.add_child(UiKit.label("Nobody wrote", 11, UiKit.TEXT_SOFT, UiKit.heavy_font()))
			inside.add_child(_wrapped("No letter came this time. Some careers get one here.", 12, UiKit.TEXT_SOFT, "Title", true))
			button.disabled = true
		_:
			var row := UiKit.hbox(6)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			inside.add_child(row)
			row.add_child(UiIcon.make("lock", 14, UiKit.TEXT_SOFT))
			row.add_child(UiKit.label("Sealed", 11, UiKit.TEXT_SOFT, UiKit.heavy_font()))
			inside.add_child(_wrapped("Arrives after Day %d, if somebody has a reason to write." % int(slot.get("after", 0)), 12,
				UiKit.TEXT_SOFT, "Title", true))
			button.disabled = true
	return button


## Opens a letter that has come, and marks it read.
func open_letter(slot: Dictionary) -> ReaderPanel:
	var letter := Letters.letter_for(profile, slot)
	if letter.is_empty() or reader != null:
		return reader
	Letters.mark_read(profile, slot)
	var words := Letters.body(profile, letter)
	if letter.has("drawing"):
		words = Letters.beside_drawing(words)
	var text := "[b]From %s[/b]\n\n%s" % [_escape(str(letter.get("from", ""))), _escape(words)]
	reader = ReaderPanel.new(str(letter.get("title", "A letter")), [["", func() -> String: return text]])
	if letter.has("drawing"):
		var tall := clampf(size.y - UiKit.px(130), UiKit.px(190), UiKit.px(430))
		tall = minf(tall, size.x * 0.44 / 1.3)
		reader.picture = CrayonDrawing.make(str(letter["drawing"]), Vector2(tall * 1.3, tall))
	reader.closed.connect(func() -> void:
		reader = null
		var keep := scroll.scroll_vertical
		refresh_page()
		scroll.set_deferred("scroll_vertical", keep))
	add_child(reader)
	Sfx.play(self, "tap", -8.0)
	return reader


static func _escape(text: String) -> String:
	return text.replace("[", "[lb]")


func _wrapped(text: String, size: float, colour: Color, node_name: String, ignore_mouse: bool = false) -> Label:
	var label := UiKit.label(text, size, colour)
	label.name = node_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if ignore_mouse:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func close() -> void:
	if _done or case_view != null:
		return
	_done = true
	closed.emit()
	queue_free()

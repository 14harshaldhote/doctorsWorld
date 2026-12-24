class_name FilesPages
extends RefCounted
## The Files app's pages on the doctor's phone (CaseFiles, 1.39.0): today's
## files in their folders, one file on its sheet of paper, the drawers, the
## questions still open at Riverside and what is known about the rising sun
## (both from Threads). The phone (PhonePanel) shows them and goes between
## them.

const FOLDER := Color("#E4CF9F")
const FOLDER_EDGE := Color("#B99C5F")
const PAPER := Color("#F5EDDB")
const STRING := Color("#A8322B")
const TYPED := Color("#2A2A26")
const TYPED_SOFT := Color("#6C6552")
const SLIP := Color("#FFFCF4")
const RIGHT := Color("#2F7D54")
const SUN := Color("#E8762C")

var phone: PhonePanel
# The file somebody asked to hear: its ending is read too.
var _listening := ""


func _init(on_phone: PhonePanel) -> void:
	phone = on_phone


func _profile() -> PlayerProfile:
	return phone.profile


func _count_text(have: int, of: int) -> String:
	return "%d of %d" % [have, of]


# --- The first page ----------------------------------------------------------------

func home() -> Control:
	var profile := _profile()
	CaseFiles.deliver(profile)
	var made := phone._page("Files", str(CaseFiles.book().get("sub", "")))
	var list: VBoxContainer = made[1]
	var width := phone._inner_width()
	var waiting := CaseFiles.unread(profile)
	var read := CaseFiles.read_count(profile)
	if read > 0:
		list.add_child(_reader_card(read, width))
	if waiting.is_empty() and read == 0:
		list.add_child(phone._empty(str(CaseFiles.book().get("empty", ""))))
	for entry: Dictionary in waiting:
		list.add_child(_folder(entry, width))
	if waiting.is_empty() and read > 0:
		if CaseFiles.can_have_more(profile):
			var more := UiKit.primary_button(str(CaseFiles.book().get("more", "")), 36, 12)
			more.name = "More"
			more.pressed.connect(_one_more)
			list.add_child(more)
		else:
			var all_read := read >= CaseFiles.all().size()
			list.add_child(phone._empty(str(CaseFiles.book().get("all_read" if all_read else "done_today", ""))))
	var known := Threads.known(profile, profile.day)
	if not known.is_empty():
		list.add_child(UiKit.label("RIVERSIDE", 8, UiKit.TEXT_KICKER, UiKit.heavy_font()))
		var open := known.filter(func(entry: Dictionary) -> bool: return entry["state"] == "open").size()
		var questions := _line_row("Questions", "Open questions", "%d open · %d met" % [open, known.size()], width)
		phone._tappable(questions, phone._go.bind("files_open", ""))
		list.add_child(questions)
		var suns := Threads.suns(profile).size()
		if suns > 0:
			var sun := _line_row("Sun", "The rising sun", "Seen %d %s. Whose is it?" % [suns, "time" if suns == 1 else "times"], width, SUN)
			phone._tappable(sun, phone._go.bind("files_sun", ""))
			list.add_child(sun)
	if read > 0:
		list.add_child(UiKit.label("DRAWERS", 8, UiKit.TEXT_KICKER, UiKit.heavy_font()))
		for drawer: Dictionary in CaseFiles.drawers():
			var have := CaseFiles.read_ones(profile, str(drawer["id"])).size()
			if have > 0:
				list.add_child(_drawer_row(drawer, have, width))
	return made[0]


func _one_more() -> void:
	if CaseFiles.one_more(_profile()):
		phone._show("files", "", false)


## What this reader is called, and how far it is to the next name.
func _reader_card(read: int, width: float) -> Control:
	var profile := _profile()
	var row := phone._row("Reader")
	width -= UiKit.px(16)
	var words := UiKit.vbox(3)
	row.add_child(words)
	var called := CaseFiles.reader(profile)
	words.add_child(phone._wrapped(str(called[0]), 12, UiKit.AMBER, width, UiKit.heading_font()))
	words.add_child(phone._wrapped("%s · %d guessed right" % ["1 file read" if read == 1 else "%d files read" % read,
		CaseFiles.right_count(profile)], 9.5, UiKit.TEXT_LABEL, width))
	if int(called[1]) > 0:
		words.add_child(_bar(float(read) / float(called[1]), width, UiKit.AMBER))
		words.add_child(phone._wrapped("%d more for the next name" % (int(called[1]) - read), 8.5, UiKit.TEXT_SOFT, width))
	return row


func _bar(filled: float, width: float, colour: Color) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(width, UiKit.px(4))
	for part: Array in [[1.0, Color(1, 1, 1, 0.12)], [clampf(filled, 0.0, 1.0), colour]]:
		var strip := ColorRect.new()
		strip.color = part[1]
		strip.anchor_right = part[0]
		strip.anchor_bottom = 1.0
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(strip)
	return holder


func _line_row(row_name: String, title: String, sub: String, width: float, colour: Color = UiKit.MINT) -> PanelContainer:
	var row := phone._row(row_name)
	width -= UiKit.px(16)
	var words := UiKit.vbox(1)
	row.add_child(words)
	words.add_child(phone._wrapped(title, 10.5, colour, width, UiKit.heavy_font()))
	words.add_child(phone._wrapped(sub, 9.5, UiKit.TEXT_SOFT, width))
	return row


## An unread file: a folder tied with red string.
func _folder(entry: Dictionary, width: float) -> Control:
	var holder := UiKit.vbox(0)
	holder.name = "File_" + str(entry["id"])
	var tab := PanelContainer.new()
	tab.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var tab_box := UiKit.box(FOLDER.darkened(0.08), 6, Color.TRANSPARENT, 0, Vector2(8, 2))
	tab_box.corner_radius_bottom_left = 0
	tab_box.corner_radius_bottom_right = 0
	tab.add_theme_stylebox_override("panel", tab_box)
	tab.add_child(UiKit.label(_drawer_title(str(entry["in"])), 8, TYPED_SOFT.darkened(0.25), UiKit.heavy_font()))
	holder.add_child(tab)
	var folder := PanelContainer.new()
	var folder_box := UiKit.box(FOLDER, 8, FOLDER_EDGE, 1, Vector2(9, 9))
	folder_box.corner_radius_top_left = 0
	folder.add_theme_stylebox_override("panel", folder_box)
	holder.add_child(folder)
	var column := UiKit.vbox(5)
	folder.add_child(column)
	column.add_child(phone._wrapped(str(entry["title"]), 12, TYPED, width - UiKit.px(18), UiKit.heading_font()))
	var tied := ColorRect.new()
	tied.color = STRING
	tied.custom_minimum_size = Vector2(0, maxf(1.0, UiKit.px(1.4)))
	column.add_child(tied)
	column.add_child(phone._wrapped("You were there. Read what's behind it." if CaseFiles.was_there(_profile(), str(entry["id"]))
		else "Tied. Not read yet.", 9, TYPED_SOFT.darkened(0.2), width - UiKit.px(18), UiKit.heavy_font()))
	phone._tappable(holder, phone._go.bind("file", str(entry["id"])))
	return holder


func _drawer_title(id: String) -> String:
	for drawer: Dictionary in CaseFiles.drawers():
		if drawer["id"] == id:
			return str(drawer["title"])
	return ""


func _drawer_row(drawer: Dictionary, have: int, width: float) -> Control:
	var of := CaseFiles.all().filter(func(entry: Dictionary) -> bool: return entry["in"] == drawer["id"]).size()
	var row := _line_row("Drawer_" + str(drawer["id"]), str(drawer["title"]), _count_text(have, of), width, UiKit.TEXT)
	(row.get_child(0) as Control).add_child(_bar(float(have) / of, width - UiKit.px(16), UiKit.MINT))
	phone._tappable(row, phone._go.bind("files_drawer", str(drawer["id"])))
	return row


# --- One file ------------------------------------------------------------------------

func file(id: String) -> Control:
	var profile := _profile()
	var entry := CaseFiles.file(id)
	var made := phone._page(_drawer_title(str(entry.get("in", ""))), "Read" if CaseFiles.is_read(profile, id) else "Not read yet")
	var list: VBoxContainer = made[1]
	var sheet := PanelContainer.new()
	sheet.name = "Sheet"
	sheet.add_theme_stylebox_override("panel", UiKit.box(PAPER, 5, Color("#D8CBAA"), 1, Vector2(10, 10)))
	list.add_child(sheet)
	var width := phone._inner_width() - UiKit.px(20)
	var column := UiKit.vbox(6)
	sheet.add_child(column)
	column.add_child(phone._wrapped(str(entry.get("title", "")), 12, TYPED, width, UiKit.heading_font()))
	var read := CaseFiles.is_read(profile, id)
	if not read:
		_add_listen(column, id)
	column.add_child(phone._wrapped(str(entry.get("text", "")), 10.5, TYPED, width))
	column.add_child(phone._wrapped(str(entry.get("ask", "")), 11, STRING, width, UiKit.heavy_font()))
	for option: Array in CaseFiles.answers(id):
		column.add_child(_answer(id, option, read, width))
	if not read:
		return made[0]
	column.add_child(phone._wrapped(CaseFiles.verdict(profile, id), 9.5, RIGHT if CaseFiles.was_right(profile, id) else TYPED_SOFT,
		width, UiKit.heavy_font()))
	var line := ColorRect.new()
	line.color = STRING
	line.custom_minimum_size = Vector2(0, maxf(1.0, UiKit.px(1.2)))
	column.add_child(line)
	_add_listen(column, id)
	var truth := phone._wrapped(str(entry.get("truth", "")), 10.5, TYPED, width)
	truth.name = "Truth"
	column.add_child(truth)
	column.add_child(phone._wrapped(str(CaseFiles.book().get("foot", "")), 8.5, TYPED_SOFT, width))
	var next := CaseFiles.unread(profile)
	if not next.is_empty():
		var on := UiKit.primary_button("Next file", 36, 12)
		on.name = "NextFile"
		on.pressed.connect(phone._show.bind("file", str(next[0]["id"]), false))
		list.add_child(on)
	else:
		var back := UiKit.ghost_button("Back to the files", 36, 12)
		back.name = "BackToFiles"
		back.pressed.connect(phone.back)
		list.add_child(back)
	return made[0]


## One answer, on its own slip. Once one is given, the right one is green
## and a wrong guess is crossed out.
func _answer(id: String, option: Array, read: bool, width: float) -> Control:
	var number := int(option[1])
	var given := _profile().count(CaseFiles.ANSWER + id)
	var right := read and number == 1
	var wrong := read and number == given and number != 1
	var slip := PanelContainer.new()
	slip.name = "Answer%d" % number
	slip.custom_minimum_size = Vector2(width, UiKit.px(32))
	slip.add_theme_stylebox_override("panel", UiKit.box(Color("#DDEFDF") if right else SLIP, 6,
		RIGHT if right else (STRING if wrong else Color("#CDBF9C")), 1.5 if right or wrong else 1.0, Vector2(9, 5)))
	var words := phone._wrapped(str(option[0]), 10.5, RIGHT.darkened(0.25) if right else (TYPED if not read else TYPED_SOFT),
		width - UiKit.px(18), UiKit.heavy_font() if right or not read else null)
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slip.add_child(words)
	if wrong:
		var crossed := ColorRect.new()
		crossed.color = STRING
		crossed.custom_minimum_size = Vector2(0, maxf(1.0, UiKit.px(1.4)))
		crossed.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		crossed.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slip.add_child(crossed)
	if not read:
		phone._tappable(slip, _give.bind(id, number))
	return slip


func _give(id: String, number: int) -> void:
	CaseFiles.answer(_profile(), id, number)
	Sfx.ui("chime" if number == 1 else "tap", -14.0)
	phone.stop_reading()
	phone._show("file", id, false)
	phone.show_down_to("Truth")
	# Whoever was listening hears how it ended.
	if _listening == id:
		_listen(id)


## The small button that has a file read aloud, by the old clerk from the
## records room. It's only there when his recording is, and voices are on.
func _add_listen(column: Control, id: String) -> void:
	if not Speech.allowed() or CaseFiles.aloud(_profile(), id).is_empty():
		return
	var pill := PanelContainer.new()
	pill.name = "Listen"
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.custom_minimum_size = Vector2(0, UiKit.px(32))
	pill.add_theme_stylebox_override("panel", UiKit.box(SLIP, 15, STRING, 1.2, Vector2(10, 6)))
	var row := UiKit.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(row)
	column.add_child(pill)
	_fill_listen(row, id)
	phone._tappable(pill, _listen_pressed.bind(id))
	var refill := func() -> void:
		if is_instance_valid(row):
			_fill_listen(row, id)
	phone.reading_changed.connect(refill)
	pill.tree_exiting.connect(func() -> void:
		if phone.reading_changed.is_connected(refill):
			phone.reading_changed.disconnect(refill))


func _fill_listen(row: Control, id: String) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	var on := phone.reading_file == id
	row.add_child(UiIcon.make("stop" if on else "sound", 13, STRING))
	var label := UiKit.label("Mr. Tawde is reading" if on else "Listen", 9.5, TYPED, UiKit.heavy_font())
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)


func _listen_pressed(id: String) -> void:
	if phone.reading_file == id:
		_listening = ""
		phone.stop_reading()
	else:
		_listen(id)


func _listen(id: String) -> void:
	_listening = id
	phone.read_aloud(id, CaseFiles.aloud(_profile(), id), CaseFiles.READER)
	phone.reading_changed.emit()


# --- A drawer, the open questions, the sun -----------------------------------------------

func drawer(id: String) -> Control:
	var made := phone._page(_drawer_title(id), "The ones you've read")
	var list: VBoxContainer = made[1]
	var width := phone._inner_width()
	for entry: Dictionary in CaseFiles.drawers():
		if entry["id"] == id:
			list.add_child(phone._wrapped(str(entry["line"]), 9.5, UiKit.TEXT_SOFT, width))
	for entry: Dictionary in CaseFiles.read_ones(_profile(), id):
		var right := CaseFiles.was_right(_profile(), str(entry["id"]))
		var row := _line_row("File_" + str(entry["id"]), str(entry["title"]), "Guessed right" if right else "Didn't see it coming", width,
			UiKit.TEXT)
		phone._tappable(row, phone._go.bind("file", str(entry["id"])))
		list.add_child(row)
	return made[0]


func open_questions() -> Control:
	var made := phone._page("Open questions", "What nobody's told you")
	var list: VBoxContainer = made[1]
	var width := phone._inner_width() - UiKit.px(16)
	for entry: Dictionary in Threads.known(_profile(), _profile().day):
		var state := str(entry["state"])
		var row := phone._row("Thread_" + str(entry["id"]))
		var column := UiKit.vbox(3)
		row.add_child(column)
		column.add_child(phone._wrapped(str(entry["title"]), 11, UiKit.AMBER if state == "open" else UiKit.TEXT, width, UiKit.heavy_font()))
		column.add_child(phone._wrapped(str(entry["question"]), 10, UiKit.TEXT_LABEL, width))
		for note: String in entry["notes"]:
			if not note.is_empty():
				column.add_child(phone._wrapped(note, 9.5, UiKit.TEXT_SOFT, width))
		if state == "closed":
			column.add_child(phone._wrapped(str(entry["end"]), 9.5, UiKit.MINT, width, UiKit.heavy_font()))
		elif state == "lost":
			column.add_child(phone._wrapped("It went cold. Some do.", 9.5, UiKit.TEXT_KICKER, width, UiKit.heavy_font()))
		list.add_child(row)
	return made[0]


## The stamp on everything that isn't true: where it was, what is known
## about whoever has it, and who it could be. It never says who it is.
func rising_sun() -> Control:
	var profile := _profile()
	var made := phone._page("The rising sun", "Whose is it?")
	var list: VBoxContainer = made[1]
	var width := phone._inner_width()
	var seen := Threads.suns(profile)
	var stamps := UiKit.flow(2)
	stamps.name = "Stamps"
	for index in (Threads.book().get("suns", []) as Array).size():
		stamps.add_child(UiIcon.make("sun", 17, SUN if index < seen.size() else Color(1, 1, 1, 0.16)))
	list.add_child(stamps)
	_section(list, "SEEN ON", seen, width)
	_section(list, "WHOEVER IT IS", Threads.clues(profile), width)
	var people := Threads.suspects(profile)
	if not people.is_empty():
		list.add_child(UiKit.label("PEOPLE YOU'VE THOUGHT ABOUT", 8, UiKit.TEXT_KICKER, UiKit.heavy_font()))
	for person: Dictionary in people:
		var row := phone._row("Person_" + str(person["id"]))
		var column := UiKit.vbox(2)
		row.add_child(column)
		width = phone._inner_width() - UiKit.px(16)
		column.add_child(phone._wrapped(str((StoryBook.cast().get(person["id"], {}) as Dictionary).get("name", "")), 10.5, UiKit.TEXT,
			width, UiKit.heavy_font()))
		for fact: String in person["facts"]:
			column.add_child(phone._wrapped(fact, 9.5, UiKit.TEXT_SOFT, width))
		list.add_child(row)
	return made[0]


func _section(list: Control, title: String, lines: Array, width: float) -> void:
	if lines.is_empty():
		return
	list.add_child(UiKit.label(title, 8, UiKit.TEXT_KICKER, UiKit.heavy_font()))
	for line: String in lines:
		var row := phone._row(title.capitalize().replace(" ", ""))
		row.add_child(phone._wrapped(line, 10, UiKit.TEXT_LABEL, width - UiKit.px(16)))
		list.add_child(row)

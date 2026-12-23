extends "res://tools/soak.gd"
## Plays a new career as a doctor called only "Neha" (one name, the way a
## player might type it), from the title through the opening and day after
## day, and lists every place the game shows or says a name that is not
## theirs: the sample doctor's ("Asha Verma"), a test doctor's, or a name
## left as a placeholder ("{called}"). It watches every line spoken and
## every piece of text on screen (labels, buttons, the phone, signs in the
## rooms) as the days play.
##
##   godot --headless --path . -s res://tools/name_audit.gd -- 40
##
## The number is the minutes to play. Ends with PASS or FAIL. AUDIT_NAME
## and AUDIT_FORM ("first" or "last") pick another name and how people use
## it; AUDIT_VOICES=off checks the words as written with voices off (by
## default the lines are noted as players hear them with voices on, where a
## voice that can't say the name says "Doctor").

var PLAYER_NAME := OS.get_environment("AUDIT_NAME") if OS.has_environment("AUDIT_NAME") else "Neha"
var PLAYER_FORM := OS.get_environment("AUDIT_FORM") if OS.has_environment("AUDIT_FORM") else "last"
## Names that must never reach the screen or a voice once the player has a
## name of their own, and placeholders that should have been filled.
const WRONG := ["\\bVerma\\b", "\\bAsha\\b", "Dr\\. Doctor", "Doctor Doctor",
	"Dr\\. Dr\\.", "\\{(called|name|first|last|title)\\}", "Dr\\. Your Name"]

var _wrong: Array[RegEx] = []
var _watched := {}
## What was found: the text, where it was seen first.
var _found := {}
var _frames := 0


func _initialize() -> void:
	for pattern: String in WRONG:
		_wrong.append(RegEx.create_from_string(pattern))
	# With two names, "Dr." with the one the player did not pick is wrong
	# too ("Dr. Sharma" for a doctor called by their first name).
	var parts := PLAYER_NAME.split(" ", false)
	if parts.size() > 1:
		var other: String = parts[parts.size() - 1] if PLAYER_FORM == "first" else parts[0]
		var next := "(?! " + parts[parts.size() - 1] + ")" if PLAYER_FORM == "last" else ""
		_wrong.append(RegEx.create_from_string("Dr\\. " + other + "\\b" + next))
	print("Auditing names as \"%s\", called by the %s name, voices %s" % [PLAYER_NAME, PLAYER_FORM,
		"off" if OS.get_environment("AUDIT_VOICES") == "off" else "on"])
	# Every spoken line is noted (Speech.heard): as heard with voices on, or
	# as written (the name, never "Doctor").
	if OS.get_environment("AUDIT_VOICES") == "off":
		Speech.listening = true
	else:
		Speech.noting = true
	node_added.connect(_on_added)
	process_frame.connect(_on_frame)
	super._initialize()


func _new_career() -> void:
	(_main.screen as TitleScreen).new_career_pressed.emit()
	var naming := _main.screen as NameScreen
	naming.name_field.text = PLAYER_NAME
	naming._on_name_changed(naming.name_field.text)
	naming._on_form_picked(PLAYER_FORM)
	naming._on_gender_picked("man")
	naming._on_next()
	(_main.screen as AvatarCreator)._pick("hair_style", 3)
	(_main.screen as AvatarCreator)._on_done()
	# The opening plays in full here (graduation, the letter, the first
	# morning): it says the name more than any other scene.
	var opening := _main.screen as Opening
	Autoplay.until(opening, func() -> bool: return _main.screen != opening, 0, 600.0)
	_scan("opening")
	if _main.screen == opening:
		opening.skip()


func _play(screen: Node) -> void:
	_scan(_where())
	await super._play(screen)
	_scan(_where())
	_heard()


func _report() -> void:
	_scan(_where())
	_heard()
	print("")
	print("Text seen or said with a name that is not the player's: %d" % _found.size())
	var keys := _found.keys()
	keys.sort()
	for text: String in keys:
		print("  [%s] %s" % [_found[text], text])
	if not _found.is_empty():
		_problems.append("%d texts with a wrong name" % _found.size())
	super._report()


func _where() -> String:
	if _main == null or _main.profile == null:
		return "start"
	return "day %d, %s" % [_main.profile.day, _name(_main.screen)]


func _on_added(node: Node) -> void:
	if node is Label or node is RichTextLabel or node is Button or node is LineEdit or node is TextEdit \
			or node is Label3D:
		_watched[node.get_instance_id()] = weakref(node)


func _on_frame() -> void:
	_frames += 1
	if _frames % 10 == 0:
		_scan(_where())


## Reads every watched text that still exists.
func _scan(where: String) -> void:
	for id: int in _watched.keys():
		var node: Object = (_watched[id] as WeakRef).get_ref()
		if node == null or not is_instance_valid(node):
			_watched.erase(id)
			continue
		if _on_name_screen(node as Node):
			continue  # its choices show both halves of the name ("Dr. Neha", "Dr. Sharma")
		var text := ""
		if node is RichTextLabel:
			text = (node as RichTextLabel).get_parsed_text()
		elif node is LineEdit:
			text = (node as LineEdit).text
			text += " " + (node as LineEdit).placeholder_text
		elif "text" in node:
			text = str(node.get("text"))
		var screen := (node as Node).owner if (node as Node).owner != null else (node as Node).get_parent()
		_check(text, "%s, %s %s on %s" % [where, (node as Node).get_class(), (node as Node).name,
			screen.name if screen != null else "nothing"])


func _on_name_screen(node: Node) -> bool:
	while node != null:
		if node is NameScreen:
			return true
		node = node.get_parent()
	return false


## Lines spoken so far, then forgotten so the next check sees only new ones.
func _heard() -> void:
	for key: String in Speech.heard.keys():
		_check(key.replace("\t", ": "), _where() + ", said")
	Speech.heard.clear()


func _check(text: String, where: String) -> void:
	if text.strip_edges().is_empty() or _found.has(text):
		return
	for wrong: RegEx in _wrong:
		if wrong.search(text) != null:
			_found[text] = where
			return

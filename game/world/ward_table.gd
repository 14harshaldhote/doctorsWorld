class_name WardTable
extends RefCounted
## What the player can do with the ward while it stands on the table
## (1.34.0): bring the model out and put it away, find it a table, lean in
## to hear what somebody is thinking, and look for the cat. The model and
## the camera are TableView's; the ward's own rules carry on as ever.

## How close the camera comes (in the ward's metres) before somebody's
## thoughts can be heard, how near the middle of the screen they must be (a
## share of its height), and for how long.
const LEAN := 11.0
const MIDDLE := 0.24
const DWELL := 0.7
const THOUGHT_FOR := 4.6
const QUIET_FOR := 2.5
## The day after Mr. Malhotra's message about the model.
const TOLD_FROM := 5
## Under this, somebody in casualty thinks like a child.
const CHILD := 13
## A finger this far from where it went down is a drag, not a tap.
const DRAG := 12.0

var ward: Ward
var view: TableView
var bar: TableBar
var cat: TableCat

var _last_hint := ""
var _leaning := ""
var _leant := 0.0
var _thought := ""
var _thinker: AvatarRig
var _left := 0.0
var _quiet := 0.0
var _dragging := false


func _init(for_ward: Ward) -> void:
	ward = for_ward
	view = TableView.new()
	ward.add_child(view)
	view.changed.connect(_on_changed)
	ward.hud.can_table = true


func on() -> bool:
	return view.on


## Brings the model out, or puts it away.
func toggle() -> void:
	if view.on:
		view.shut()
	else:
		view.open()


## True while the hospital waits for a table to be found.
func waits() -> bool:
	return view.looking()


## True while the model's own view is up (not a talk's close shot).
func out() -> bool:
	return view.on and view.blend >= 0.5


## The model shows while the doctor walks about; anything with a close shot
## of its own gets it.
func _wanted() -> bool:
	return waits() or (TableView.BASES.has(ward.place) and ward.wide_shot())


func tick(delta: float) -> void:
	if not view.on and view.blend <= 0.0:
		_tell()
		return
	var at := ward.place if TableView.BASES.has(ward.place) else view.room
	var centre := Vector3.ZERO if at == "ward" else Ward.CASUALTY_AT
	view.tick(delta, _wanted(), at, centre, ward.player.position)
	if cat != null:
		cat.visible = view.blend > 0.0 and (cat.visible if cat.found else cat.room == at)
		cat.tick(delta)
	if bar == null:
		return
	bar.visible = view.on and (waits() or out()) and not ward.hud.hint_taken
	ward.hud.visible = not waits()
	_say_hint()
	bar.tick(delta)
	_listen(delta)


## A doctor who has never had the model out (a career from before it came)
## hears where it is, once.
func _tell() -> void:
	if ward.profile.day < TOLD_FROM or ward.profile.has_flag("table_told") or WardFeelings.hold:
		return
	if ward.mode != "walk" or not ward.wide_shot() or ward.hud.toast_showing():
		return
	ward.profile.set_flag("table_told")
	ward.hud.toast(str(TableView.data()["hints"]["told"]), 6.0)


## Straight back into the room (a faint, the doctor's own eyes).
func cut() -> void:
	view.blend = 0.0
	view.visible = false


func _on_changed() -> void:
	ward.hud.table_out = view.on
	if view.on:
		ward.profile.set_flag("table_told")
	if view.on and bar == null:
		bar = TableBar.new()
		ward.hud_layer().add_child(bar)
		bar.back_pressed.connect(view.shut)
		bar.move_pressed.connect(view.lift)
	if view.on and cat == null and ward.profile.count("table_cat_day") != ward.profile.day:
		cat = TableCat.make(ward.profile.day, ward.profile.count("hospital_seed"))
		ward.add_child(cat)
	if bar != null:
		bar.move.visible = not view.drawn and view.placed
	if not view.on:
		ward.hud.visible = true
		_forget()
		if bar != null:
			bar.visible = false
			bar.say("")
	_last_hint = ""


func _say_hint() -> void:
	if not view.reason.is_empty():
		bar.say(str(TableView.data()["hints"][view.reason]), 6.0)
		view.reason = ""
		_last_hint = "drawn"
		return
	var hint := view.hint()
	if hint == _last_hint:
		return
	var was := _last_hint
	_last_hint = hint
	if hint == "placed" and was == "lost":
		bar.say("")
	elif hint in ["placed", "drawn"]:
		# How to hold it, for a few seconds.
		bar.say(str(TableView.data()["hints"][hint]), 6.0)
	elif not hint.is_empty():
		bar.say(str(TableView.data()["hints"][hint]))


# --- Leaning in --------------------------------------------------------------------

func _listen(delta: float) -> void:
	if not out() or waits():
		_forget()
		return
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0 or not is_instance_valid(_thinker) or not _thinker.is_visible_in_tree():
			_forget()
			_quiet = QUIET_FOR
			return
		var head := _thinker.face_point() + Vector3(0, 0.3, 0)
		if ward.camera.is_position_behind(head):
			bar.think("", Vector2.ZERO)
		else:
			bar.think(_thought, ward.camera.unproject_position(head),
				ward.hud.toast_rect().end.y + UiKit.px(6) if ward.hud.toast_showing() else 0.0)
		return
	_quiet = maxf(0.0, _quiet - delta)
	# One thing to read at a time.
	if _quiet > 0.0 or ward.hud.toast_showing():
		return
	var nearest := _in_the_middle()
	if nearest.is_empty():
		_leaning = ""
		_leant = 0.0
		return
	var who := str((nearest["rig"] as AvatarRig).get_instance_id())
	_leant = _leant + delta if who == _leaning else 0.0
	_leaning = who
	if _leant < DWELL:
		return
	_leant = 0.0
	var text := next_thought(ward.profile, nearest["as"])
	if text.is_empty():
		_quiet = QUIET_FOR
		return
	ward.profile.note_said("", text)
	ward.profile.add_count("thoughts_heard", 1)
	_thought = text
	_thinker = nearest["rig"]
	_left = THOUGHT_FOR


func _forget() -> void:
	_left = 0.0
	_thinker = null
	_thought = ""
	if bar != null:
		bar.think("", Vector2.ZERO)


## The first thought this doctor hasn't overheard, going through the lists
## that fit whoever it is, or "".
static func next_thought(profile: PlayerProfile, lists: Array) -> String:
	for list: String in lists:
		for text: String in (TableView.data()["thoughts"] as Dictionary).get(list, []):
			if not profile.said.has(PlayerProfile.said_key("", text)):
				return text
	return ""


## The lists for somebody waiting in casualty.
static func lists_for(age: int, sex: String) -> Array:
	if age < CHILD:
		return ["child"]
	if age < 30:
		return ["waiting"]
	return ["waiting_man" if sex == "m" else "waiting_woman", "waiting_grown", "waiting"]


## The lists for somebody in one of the ward's beds: their own if they have
## one, else by the age on their card in the cast.
static func lists_in_bed(id: String) -> Array:
	if (TableView.data()["thoughts"] as Dictionary).has(id):
		return [id]
	var age := int(str((StoryBook.cast().get(id, {}) as Dictionary).get("role", "")).get_slice("· ", 1).get_slice(",", 0))
	return ["bed_grown", "bed"] if age >= 40 else ["bed"]


## Whoever is close to the camera and nearest the middle of the screen, as
## {rig, as}, or {}.
func _in_the_middle() -> Dictionary:
	var screen := ward.get_viewport().get_visible_rect().size
	var best := {}
	var least := screen.y * MIDDLE
	for entry: Dictionary in ward.faces():
		var head := (entry["rig"] as AvatarRig).face_point()
		if ward.camera.is_position_behind(head) or ward.camera.global_position.distance_to(head) > LEAN:
			continue
		var away := ward.camera.unproject_position(head).distance_to(screen / 2.0)
		if away < least:
			least = away
			best = entry
	return best


# --- Fingers ------------------------------------------------------------------------

## Takes the pinches, wheels and drags meant for the model. True when the
## event has been used.
func input(event: InputEvent, pressed_at: Vector2, pressed: bool) -> bool:
	if not out():
		_dragging = false
		return false
	if view.finger(event):
		_dragging = true
		return true
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
		_dragging = false
	var motion := event as InputEventMouseMotion
	if motion != null and pressed and not waits():
		if _dragging or motion.position.distance_to(pressed_at) > UiKit.px(DRAG):
			_dragging = true
			view.drag(motion.relative, ward.get_viewport().get_visible_rect().size)
			return true
	return false


## A tap on the model that isn't the ward's business: putting it down, or
## the cat. True when it was used.
func tap(point: Vector2) -> bool:
	if waits():
		view.put_down()
		return true
	if not out():
		return false
	if _dragging:
		_dragging = false
		return true
	if cat == null or cat.found or not cat.visible or ward.camera.is_position_behind(cat.middle()):
		return false
	if ward.camera.unproject_position(cat.middle()).distance_to(point) > UiKit.px(22) or _hidden(cat.middle()):
		return false
	_find_cat()
	return true


## True when a wall of the model stands between the camera and a point.
func _hidden(point: Vector3) -> bool:
	var from := ward.camera.global_position
	for wall: AABB in view.walls():
		if wall.grow(-0.02).intersects_segment(from, point):
			return true
	return false


func _find_cat() -> void:
	var profile := ward.profile
	profile.set_count("table_cat_day", profile.day)
	var found := profile.add_count("table_cats", 1)
	var words: Dictionary = TableView.data()["cat"]
	var lines: Array = words["lines"]
	bar.say(str(lines[found - 1]) if found <= lines.size() else str(words["later"]).replace("{n}", str(found)), 5.5)
	Sfx.play(ward, "plink", -4.0)
	cat.leave()
	ward.save_requested.emit()

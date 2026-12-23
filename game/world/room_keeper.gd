class_name RoomKeeper
extends Node
## Looks after the player's own room while a part of the hospital stands in
## it (1.37.0): the cards before the camera and when something has to stop,
## the words about the floor, real people and animals who walk in, a hot
## phone, the sun. The operating theatre (InsideTheatre) and a patient's
## bedside (InsideCubicle) each have one, so the same things are noticed and said
## in both. The words are in story/inside.json under "safety".

## The player gave up on something: how fast they were going (for whatever
## is in their hands).
signal startled(push: Vector2)

## Seconds of standing in something of theirs before the way out is offered.
const NO_ROOM_AFTER := 14.0
## Seconds without their desk in the picture before they're told to look.
const DESK_SAID := 1.2
const PET_EVERY := 90.0
## This many visits within so many seconds is a busy place.
const BUSY := 3
const VISITS_WITHIN := 240.0
## How the phone is: a share of its battery, and how hot it says it is.
const NEARLY_FLAT := 0.1
const HOT := 2
const FAR_TOO_HOT := 3

var view: InsideView
var bar: InsideBar
var card: RoomCard
## The place's own floor that a visitor may not stand on (x, z).
var stage := Rect2(-1.6, -1.1, 3.2, 1.8)
## Something sharp in the doctor's hand, and it is down because somebody
## real is in the picture.
var sharp := false
var sharps_down := false
## True while there is something to read or answer that comes first: how to
## get about can wait.
var busy_reading := false
## True once the result is up: the ways out are put away with everything.
var finished := false
## The words that differ from the theatre's: story/inside.json, by the name
## of the place ("theatre" has none of its own).
var place := "theatre"

var _over: Control
var _ways: Control
var _last_hint := ""
## What was last said about where to point the phone.
var _finding := ""
var _pet_said := 0.0
var _visits: Array[float] = []
var _phone_said := {}


## over: what the cards are laid on; ways: the buttons out of here, which
## stay in reach.
func _init(for_view: InsideView, for_bar: InsideBar, over: Control, ways: Control) -> void:
	name = "RoomKeeper"
	view = for_view
	bar = for_bar
	_over = over
	_ways = ways
	bar.move_pressed.connect(view.lift)
	bar.here_pressed.connect(start_here)
	bar.picture_pressed.connect(only_a_picture)
	view.changed.connect(func() -> void: _last_hint = "")


# --- Words --------------------------------------------------------------------------------

## What the game says about where the player really is: in other words
## outdoors, where there is no sofa and no laundry, and at a bedside, where
## there is no operation. path: into "safety".
static func words(path: Array, where: String = "theatre") -> Variant:
	var safe: Dictionary = InsideTheatre.data()["safety"]
	var from: Array = []
	var own: Dictionary = safe.get("at_" + where, {})
	# A ward's bed is a bedside like casualty's, with a few words of its own.
	var alike: Dictionary = safe.get("at_" + str(own.get("like", "")), {})
	if RoomGuard.outside:
		from = [own.get("outside", {}), alike.get("outside", {}), safe["outside"]]
	for book: Dictionary in from + [own, alike, safe]:
		var here: Variant = book
		for key: String in path:
			here = (here as Dictionary).get(key) if here is Dictionary else null
		if here != null:
			return here
	return null


## How to hold the phone, indoors or out.
static func hint_words(hint: String, where: String = "theatre") -> String:
	var said: Variant = words(["hints", hint], where)
	return str(said if said != null else InsideTheatre.data()["hints"].get(hint, ""))


func says(path: Array) -> Variant:
	return words(path, place)


# --- Cards --------------------------------------------------------------------------------

## The one card before the camera: what to clear, and where the player is.
## Outdoors there is more to look at first, so that asks once more.
func ask_where() -> void:
	var where: Dictionary = says(["where"])
	ask(str(where["title"]), where["lines"], [["inside", where["inside"]], ["sitting", where["sitting"]],
		["outside", where["outside"]], ["drawn", says(["drawn"])]], 0.55)


func ask(title: String, lines: Array, choices: Array, shade: float) -> void:
	put_away()
	bar.say("")
	card = RoomCard.new(title, lines, choices, shade)
	_over.add_child(card)
	# The way out stays in reach over it, except for the long card at the
	# start, which has its own.
	if _ways != null:
		var part: Node = _ways
		while part.get_parent() != _over:
			part = part.get_parent()
		_over.move_child(part, -1)
		_ways.visible = not view.held
	card.chosen.connect(_on_card)


func put_away() -> void:
	if card != null:
		card.hide()
		card.queue_free()
		card = null
		if _ways != null:
			_ways.visible = not finished


func _on_card(which: String) -> void:
	put_away()
	match which:
		"inside", "sitting":
			RoomGuard.outside = false
			view.begin(which == "sitting")
		"outside":
			RoomGuard.outside = true
			ask(str(says(["title"])), says(["lines"]), [["clear", says(["clear"])], ["sitting_outside", says(["where", "sitting"])],
				["drawn", says(["drawn"])]], 0.55)
		"clear", "sitting_outside":
			view.begin(which == "sitting_outside")
		"move":
			view.guard.carry_on()
			view.lift()
		"again":
			view.lift()
		"anyway":
			view.trust()
			start_here()
		"seated":
			view.sit()
		"drawn":
			view.use_drawn()
		"carry_on":
			view.guard.carry_on()
		"picture":
			only_a_picture()
			view.guard.carry_on()


## There is no place for a bed: why ("tight" or "uneven"), and
## the other ways to go on.
func no_room(why: String) -> void:
	var said: Dictionary = says([why])
	ask(str(said["title"]), said["lines"],
		[["again", said["again"]], ["seated", says(["seated"])], ["anyway", said["anyway"]]], 0.55)


## The player wants the bed where it is. Where the phone knows better, it
## says so, with the other ways to go on.
func start_here() -> void:
	if card != null or not view.looking():
		return
	if view.put_down():
		Sfx.play(_over, "thud", -10.0)
	elif view.troubled():
		no_room("tight" if view.crowded() else "uneven")


## True while everything waits for the player: a card is up, the bed isn't
## down yet, or the phone has lost its place.
func waits() -> bool:
	return view.held or view.looking() or view.lost() or card != null or not view.guard.stopped.is_empty()


# --- Every frame --------------------------------------------------------------------------

## busy: false when there is nothing going on that people could walk into
## (the operation is over).
func tick(delta: float, busy: bool = true) -> void:
	_mind_the_room()
	_mind_the_people(delta, busy)
	_mind_the_phone()
	_say_hint()


## Outdoors the signs are bolder and the shadows darker, so that both can be
## seen in the sun.
func sunlight(sun: bool) -> void:
	if bar.sunlit != sun:
		bar.sunlit = sun
		LowPoly.in_sunlight(sun)


## Stops for a player who is about to walk into something: the hospital
## fades out of their way and says why. They carry on when they're ready.
func _mind_the_room() -> void:
	if card == null and view.lands():
		start_here()
	# (Whatever says what to do about the floor also says "or just start here".)
	bar.here.visible = view.looking() and view.showing and card == null and not view.held \
			and (not view.by_itself or view.troubled() or not _last_hint in ["", "looking", "asking"])
	if view.looking() and card == null and not view.held and view.waited() > NO_ROOM_AFTER and view.troubled():
		no_room("tight" if view.crowded() else "uneven")
		return
	if view.drawn or not view.placed:
		if card != null and card.button("carry_on") != null:
			put_away()
		return
	var guard := view.guard
	if card == null and view.bumpy():
		no_room("uneven")
		return
	if card == null and view.in_the_way():
		no_room("tight")
		return
	if view.made_way:
		view.made_way = false
		bar.say(str(says(["notes", "made_way"])), 5.0)
	if guard.stopped.is_empty():
		if not guard.note.is_empty():
			bar.say(str(says(["notes", guard.note])), 2.5)
		return
	if card == null:
		if guard.stopped in ["fast", "close", "edge"]:
			startled.emit(guard.going() * 0.8)
		var why: Array = says(["stops", guard.stopped])
		var choices := [["carry_on", says(["carry_on"])]]
		if guard.stopped == "busy":
			choices.append(["move", says(["move"])])
		if guard.stopped == "far":
			choices.append(["move", says(["bring"])])
		if guard.stopped in ["visitor", "busy"]:
			choices.append(["picture", says(["picture"])])
		ask(str(why[0]), [why[1]], choices, 0.0)
		Feel.play("stop")
		Sfx.play(_over, "thud", -8.0)
	var go_on := card.button("carry_on")
	if go_on == null:
		return
	go_on.disabled = not guard.calm(view.real_pose(), view.anchor / view.link.bigger) \
		or (guard.stopped in ["visitor", "busy"] and visitor("person") != null) \
		or (guard.stopped == "hot" and view.link.heat >= FAR_TOO_HOT)


## Whoever real stands in the way: "person" or "pet", or null.
func visitor(kind: String) -> Variant:
	return view.people.within(view.floor_plan(), stage, kind)


## Something sharp goes down while a real person is in the picture,
## everything waits for somebody who walks into it, and a cat gets a word.
func _mind_the_people(delta: float, busy: bool) -> void:
	_pet_said -= delta
	for index in _visits.size():
		_visits[index] += delta
	if view.drawn or not view.placed or not busy or view.lost():
		sharps_down = false
		bar.picture.visible = false
		return
	var there := view.people.in_picture(view.link)
	var was := sharps_down
	sharps_down = there and sharp and card == null
	if sharps_down != was:
		bar.say(str(says(["notes", "sharps"])) if sharps_down else "")
	bar.picture.visible = there and card == null and view.people.may_be_a_picture(view.link)
	if view.guard.stopped.is_empty() and card == null and visitor("person") != null:
		_visits = _visits.filter(func(ago: float) -> bool: return ago < VISITS_WITHIN)
		_visits.append(0.0)
		view.guard.stopped = "busy" if _visits.size() >= BUSY else "visitor"
	elif _pet_said <= 0.0 and card == null and not sharps_down:
		var pet: Variant = visitor("pet")
		if pet != null:
			_pet_said = PET_EVERY
			bar.say(str(says(["notes", pet["kind"]])), 6.0)


## A phone that is nearly flat gets a word, a hot one a simpler picture,
## and one that is far too hot a rest. In the sun the word comes earlier.
func _mind_the_phone() -> void:
	if view.drawn or not view.placed or card != null or not view.guard.stopped.is_empty():
		return
	var link := view.link
	if link.heat >= FAR_TOO_HOT:
		view.guard.stopped = "hot"
		return
	for what: Array in [["hot", link.heat >= HOT], ["warm", link.heat == HOT - 1 and RoomGuard.outside],
			["battery", link.battery >= 0.0 and link.battery < NEARLY_FLAT]]:
		if what[1] and not _phone_said.has(what[0]) and bar.saying().is_empty():
			_phone_said[what[0]] = true
			bar.say(str(says(["notes", what[0]])), 6.0)


func only_a_picture() -> void:
	view.people.only_pictures(view.link)
	bar.picture.visible = false


func _say_hint() -> void:
	if view.held or card != null:
		return
	if not view.reason.is_empty():
		bar.say(hint_words(view.reason, place), 6.0)
		view.reason = ""
		_last_hint = "drawn"
		return
	var hint := view.hint()
	if hint == _last_hint:
		return
	if busy_reading and hint.begins_with("placed") and _last_hint != "lost" and _last_hint != "covered":
		# How to get about can wait. How to find the floor is old news.
		if not _finding.is_empty() and bar.saying() == _finding:
			bar.say("")
		return
	# It comes, and lands, by itself in a moment: nothing to read, nothing
	# to press.
	if view.by_itself and view.looking() and hint != "covered" and view.link.state() != "asking" and not view.troubled() \
			and (view.showing and view.waited() < (DESK_SAID if view.small else InsideView.LANDS_LATE) or view.coming and view.waited() < InsideView.PATIENT_FOR + view.not_before):
		if _last_hint in ["looking", "asking"]:
			_last_hint = ""
			bar.say("")
		return
	var was := _last_hint
	_last_hint = hint
	if hint.begins_with("placed") and was in ["lost", "covered"] or hint == "placed" and was == "placed_here":
		bar.say("")
	elif hint == "drawn" and OS.get_name() == "macOS":
		bar.say(hint_words("drawn_keys", place), 7.0)
	elif hint in ["placed", "placed_here", "placed_desk", "placed_small", "drawn"]:
		bar.say(hint_words(hint, place), 7.0)
	else:
		_finding = hint_words(hint, place)
		bar.say(_finding)

class_name InsideView
extends Node3D
## The doctor's own eyes in the operating theatre (1.35.0), at life size.
## On an iPhone or iPad with the camera allowed, the theatre stands on the
## player's own floor and the phone is their eyes: they walk, turn and lean,
## and the theatre stays where it is (TableLink). Anywhere else the theatre
## has its own walls, a drag turns the head and the round pad, the keys or a
## tap on a sign does the walking. The game is the same in both.
##
## For somebody in a chair (1.38.1) the same bed stands small on their desk,
## whole and with everybody round it, and they lean in over it. Nothing here
## is made smaller for that: the room they sit in is taken to be bigger
## (TableLink.bigger), so their desk is the floor.
##
## Places here are the theatre's own: the operating table's foot is the
## origin, the patient lies along x and the doctor stands at +z.

signal changed
## The player's own room is there: the hospital's walls go (Crossing).
signal arrived

## How high the doctor's eyes are.
const EYES := 1.62
## How high people hold a phone on their feet: at the chest and not at the
## eyes (60 filmed walks: 1.13 to 1.37 m). So on a real floor everything is
## that much smaller than life that the phone is where the doctor's eyes
## would be, and nobody has to hold it up to see a face (docs/DEVELOPMENT.md,
## "Viewing angle"). In a tight room it may be this much smaller, no more.
const HELD := 1.23
const LEAST_LIFE := 1.6
## Metres a second, walking.
const PACE := 1.7
## Wide enough to have the team's faces and the wound in one look.
const LENS := 58.0
const LOOK_DOWN := deg_to_rad(-78.0)
const LOOK_UP := deg_to_rad(45.0)
## How long the eyes take to come in from the usual shot, or go back.
const DIVE := 0.7
## A flat thing nearer the phone than this is a table, not the floor.
const FLOOR_FROM := 0.55
## The phone says where the floor is when it points this near. The bed comes
## nearer than that by itself: to the bit of floor they cleared.
const PLACE_WITHIN := 4.5
## Nobody has to find a floor before they see anything (1.38.1): the bed is
## in front of the player from the first picture on, near enough to be in it
## however the phone is held. That is this far ahead, for a patient who lies
## this much lower than the eyes (in the theatre's own metres), and never
## nearer to a wall than this (theirs).
const NEAR := 1.5
const FAR := 2.3
const LIES_UNDER := 0.55
const PATIENT_UP := 0.6
const FROM_WALL := 0.55
## Until it is put down it comes along once they have turned this far away
## from it, or walked this near or far.
const TURNED := deg_to_rad(36.0)
const TOO_NEAR := 0.8
const TOO_FAR := 3.0
## How many times smaller everything is on a desk: a bed as long as a hand is
## wide and a bit, people as tall as a bottle of water.
const SMALL := 8.5
## It is made to fit what is free there (1.38.1): this much room round its
## middle at its own size, no smaller and no bigger than so many times less.
const FOOT := 1.75
const SMALLEST_FIT := 12.0
const BIGGEST_FIT := 2.6
## Over a model of this size or smaller the phone leans right in; a larger one
## can be worked on from further off.
const SMALL_ENOUGH := 5.0
## And everybody has to be in the picture, from the nearest feet to the
## tallest head, looking down at them as people do. That is from this many
## metres of its own over its floor, for a picture so many degrees high.
const WHOLE_FROM := {31.0: 3.8, 41.0: 3.0}
## It stands a little turned, so that it is seen to be a real thing.
const QUARTER := deg_to_rad(22.0)
## It grows and shrinks this quickly, before it is down and after, and only
## when it is out by more than this.
const FITS_IN := 0.14
const FITS_WITHIN := 0.05
## A room too tight for the whole theatre, or a table they keep pointing at:
## after this long it comes small by itself (seconds).
const TIGHT_FOR := 1.6
const TABLE_FOR := 0.7
## What two fingers can make of it: a matchbox, or half as large again as
## life. And how far off they can push it (metres).
const TINY := 24.0
const HUGE := 0.66
const SLIDES_TO := 2.4
## A floor under the phone further than this from the one the bed stands on
## is another one, or a mistake (metres).
const SAME_FLOOR := 0.15
## Until their desk is in the picture it hangs this far in front of them
## (metres of theirs), this much under where they look (radians), and comes
## along when it is this far out of sight.
const HANGS := 0.6
const HANGS_UNDER := 0.16
## How high the middle of everybody is: that is what goes to the middle of
## the picture, so that no heads are cut off.
const MIDDLE := 0.95
const OUT_OF_SIGHT := 0.42
## The desk has to be this near to where they look before it lands on it,
## and stay as high as it is for this long (radians, seconds).
const DESK_AHEAD := 0.5
const DESK_FOR := 0.3
const LANDS_DESK := 0.8
## A camera that sees nothing for this long is covered (seconds).
const COVERED_FOR := 0.7
## Looking down this long without the phone finding any desk, it goes down
## where one usually is (seconds, radians, metres of theirs).
const NO_DESK := 9.0
const LOOKING_DOWN := 0.44
const USUAL_DESK := 0.42
## How fast it glides to a new place, as a share of the way a second.
const GLIDE := 6.0
const GLIDE_DOWN := 2.2
## Somebody whose phone is lower than this over their floor is sitting: the
## signs take them about, not their legs.
const SITTING := 1.0
## Seconds without its place in the room before the theatre makes way, and
## seconds of not being sure of it before their room starts to show through.
const LOST_FOR := 0.4
const UNSURE_FOR := 3.0
const UNSURE_SHOWS := 0.35
## Seconds the first picture that knows its place is waited for.
const PATIENT_FOR := 3.0
## Seconds the hospital still stands round them once the phone knows where
## it is, so that they see where they are before its walls go.
const BEAT := 0.7
## The first time the bed puts itself down: seconds it has stood somewhere
## the phone is sure of, or while the floor is still being measured. Where
## nobody has seen any floor it never does: it would hang in the air, and
## slide about with every step they take.
const LANDS_SURE := 1.2
const LANDS_LATE := 5.0
## Something of the player's in this much of the bed, for this long, and it
## moves (a share of it, and seconds).
const IN_THE_WAY := 0.06
const IN_THE_WAY_FOR := 1.0
const STILL_COMING := 6.0
const STAYED := 0.5
## Looking down further than this, they see no faces; and it is said for so long.
const HEAD_DOWN := deg_to_rad(24.0)
const LOOK_UP_FOR := 12.0
## Outdoors the ground is looked at this long before a table goes on it, and
## for a while afterwards: a phone finds out late that a lawn isn't flat
## (seconds).
const LOOK_OUTSIDE := 2.5
const BUMPS_SHOW_BY := 20.0
const BUMPY_FOR := 0.6
## The drawn theatre's floor to walk on.
const ROOM := Rect2(-3.6, -2.7, 7.4, 6.0)

## True while the player stands in the theatre.
var on := false
## True while something else has the screen for a moment (a code blue, a
## call): the eyes go back to the usual shot, and the floor is kept.
var aside := false
## What the camera draws in a real room: everything, or only these layers,
## for a place that is a small part of a bigger scene.
var only := 0
## True without a camera: the theatre has walls, and a pad to walk with.
var drawn := true
## True once the player has put the theatre down.
var placed := false
## True once the theatre can be seen in their room, put down or not.
var showing := false
## True from the moment they step in until their own room can be shown: the
## hospital's walls stay up round them, and turning the phone turns their
## head, so that nobody ever looks at an empty camera picture.
var coming := false
## True for whoever says they sit: it stands small on their desk.
var sits := false
## How many times smaller it is just now, and what would fit best.
var size := SMALL
var _wants := SMALL
## How many times smaller than life it is for somebody on their feet, and
## what it is on its way to.
var life := EYES / HELD
var _life_wants := EYES / HELD
## True once the room was too tight for more.
var _squeezed := false
## True when it came small by itself, because there was no room for more.
var by_room := false
var _tight := 0.0
var _at_a_table := 0.0
## True until the phone has seen what they look at. A floor, and it grows as
## large as life; a desk or their bed, and it stays small and stands on that.
var _asks := false
## True once they made it larger or smaller by hand: it keeps that size.
var _by_hand := false
var _two := TwoFingers.new()
## True while it does.
var small: bool:
	get:
		return sits and not drawn
## Seconds the bed has been there to see, before it is put down.
var shown_for := 0.0
## True until the player asks to move the bed: it puts itself down (lands).
var by_itself := true
## Seconds the player's own room still has to wait (a title is up).
var not_before := 0.0
## True while the floor it stands on is only a guess: nobody has seen one.
var guessed := false
## True for a moment when the bed has moved out of something of theirs.
var made_way := false
var link: TableLink
var reason := ""
## True while the player hasn't said the floor is clear: the camera waits
## (InsideTheatre asks).
var held := false
## Watches how they walk about their own room.
var guard := RoomGuard.new()
## What the phone has seen of the room, and where in it a bed fits.
var room := RoomMap.new()
var fit := FloorFit.new([Rect2(-1.1, -0.4, 2.2, 0.8)])
var _seat_pose: Variant = null
var _seat_yaw := 0.0
## Lights the theatre the way the room is lit.
var lamps := RoomLight.new()
## Real people and animals in the room.
var people := RoomPeople.new()
## True once the player has said themselves that there is room.
var trusted := false
## How high the phone was when the theatre was put down.
var tall := 1.5
var _through := 0.0
## Seconds since the last picture from the phone.
var _since := 0.0
var _plan_in := 0.0
var _lost := 0.0
var _unsure := 0.0
## How high the floor is, once the phone has measured one, and how long it
## has said so (seconds).
var _floor: Variant = null
var _floor_for := 0.0
## Where in front of the player the bed is, before it is put down.
var _ahead := Vector3.INF
## How far what is drawn still is from where the bed stands: it glides.
var _slip := Vector3.ZERO
var _slip_turn := 0.0
var _slip_pace := GLIDE
## The phone's last place that was worth anything.
var _pose := Transform3D.IDENTITY
var _still := HeldStill.new()
var _covered_for := 0.0
## True while nobody knows yet that the bed stands clear of everything.
var _unchecked := false
var _taken_for := 0.0
var _put_from := Vector2.ZERO
## Where it was put down, as the phone was told: it keeps hold of that spot.
var _mark := Vector3.ZERO
## True once the phone is sure how high the floor is.
var _sure := false
## True while it has two ideas of how high the ground is, and for how long
## it has looked at it (seconds).
var _uneven := false
var _looked := 0.0
## Seconds the ground under the table has been two heights, and seconds
## since the table was put there.
var _bumps := 0.0
var _stood := 0.0
var _looked_up := false
## 0 in the usual shot, 1 behind the doctor's own eyes.
var blend := 0.0
## Where the doctor stands (x, z) and where they look, on the drawn floor.
var spot := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
## In a real room: where the theatre stands and which way it faces.
var stands := RoomAnchor.new()
var anchor: Vector3:
	get:
		return stands.at
var facing: float:
	get:
		return stands.facing
## Where the furniture and the people let the doctor walk.
var ground: WalkArea
## How far the doctor's eyes are below where they stand: sitting down, in the
## drawn one (metres).
var sunk := 0.0
## What the player has to touch just now, on the screen: nothing real that
## stands on their desk may hide it (RealThings).
var to_touch: Array[Rect2] = []
## 0 standing, 1 walking: how much the view and the hands bob.
var walking := 0.0
var steps := 0.0

var _path := PackedVector2Array()
var _look: Variant = null
var _waited := 0.0
var _came_for := 0.0
var _pace := CameraPace.new()
var _behind: PhonePicture
var _plan: FloorPlan
var _mask := -1
var _masked: Camera3D


func _init() -> void:
	name = "InsideView"
	link = TableView.link_override if TableView.link_override != null else TableLink.new()


func _exit_tree() -> void:
	lamps.give_back()
	link.stop()
	CameraPace.end()


# --- Two fingers ------------------------------------------------------------------

## Two fingers hold what stands there: larger, smaller, round and along, in
## every place it can be, and on its way there too.
func _input(event: InputEvent) -> void:
	_two.listen(self, event, on and not drawn and not held and showing and blend >= 1.0, _handle)


func _handle() -> void:
	_by_hand = true
	_in_hand()
	if placed:
		var way: Variant = _two.along(link, _pose, anchor.y, get_viewport().get_visible_rect().size)
		var there := Vector2(anchor.x, anchor.z)
		if way != null:
			there = TwoFingers.within(there + (way as Vector2), there, _pose.origin, SLIDES_TO * size)
		if way != null or _two.turned != 0.0:
			stands.stand(Vector3(there.x, anchor.y, there.y), wrapf(facing - _two.turned, -PI, PI))
			_slip = Vector3.ZERO
			_slip_turn = 0.0
	_make(_two.larger)
	_two.click(_two.turned, size <= HUGE or size >= TINY)


## Once the fingers are off it: what they made as large as life is no model
## any more, but people to stand among, and "small" is the other way round
## again. It stays where it is, as large as they made it.
func _settle_by_hand() -> void:
	if not _by_hand or not small or not placed or size > LEAST_LIFE or _two.holding():
		return
	life = size
	_life_wants = life
	fit.smaller = life
	sits = false
	by_room = false
	guessed = false
	_unchecked = false
	_scale_by(link.resize(1.0))
	tall = _pose.origin.y - anchor.y
	_mark = anchor
	_put_from = RoomGuard.standing(_pose)
	changed.emit()


## Where the phone is in metres of the player's own.
func real_pose() -> Transform3D:
	return Transform3D(link.pose.basis, link.pose.origin / link.bigger)


## How many times smaller than life it stands there.
func scaled_down() -> float:
	return size if small else life


## So many times larger, where it stands.
func _make(by: float) -> void:
	_in_hand()
	_wants = clampf(size / by, HUGE, TINY)
	_scale_by(link.resize(_wants))


## What is as large as life becomes a model of that size, on the same spot:
## that is what a hand can take hold of.
func _in_hand() -> void:
	_asks = false
	if small:
		return
	sits = true
	by_room = true
	_scale_by(link.resize(life))
	changed.emit()


# --- In and out -------------------------------------------------------------------

func open(at: Vector3, look: Vector3) -> void:
	if on:
		return
	on = true
	reason = ""
	drawn = not link.supported()
	coming = not drawn
	_ask()
	size = SMALL
	_wants = SMALL
	_came_for = 0.0
	by_itself = true
	placed = drawn
	_seat_pose = null
	_as_tall_as(HELD)
	life = _life_wants
	_waited = 0.0
	_look_afresh()
	stand(at, look)
	if not drawn:
		if _behind == null:
			_behind = PhonePicture.new()
			add_child(_behind)
		held = not RoomGuard.agreed
		if not held:
			_start_camera()
	changed.emit()


## Nobody has seen their floor yet, or their desk. So it comes small enough
## to be seen whole, and what they look at decides (_find_a_desk).
func _ask() -> void:
	sits = true
	by_room = not RoomGuard.sitting
	_asks = by_room
	_by_hand = false


## No beat between the camera's first picture and the player's own room.
func arrive_at_once() -> void:
	_came_for = BEAT


## The floor is clear, or they stay in their chair: the camera may start.
func begin(sitting: bool = false) -> void:
	RoomGuard.agreed = true
	RoomGuard.sitting = sitting
	_ask()
	if held:
		held = false
		_start_camera()
		changed.emit()


## The floor the theatre stands on, from its own places to the room's.
func floor_plan() -> Transform2D:
	return FloorFit.plan(Vector2(anchor.x, anchor.z), facing, smaller())


## How many of the theatre's metres go into one of the room's.
func smaller() -> float:
	return 1.0 if drawn or small else life


## A place of the theatre's in the player's own room, in their metres.
func in_room(at: Vector3) -> Vector3:
	return (anchor + Basis(Vector3.UP, facing) * at / smaller()) / (size if small else 1.0)


## For whoever would rather stay in their chair: it comes to their desk.
func sit() -> void:
	RoomGuard.agreed = true
	RoomGuard.sitting = true
	_ask()
	size = SMALL
	_wants = SMALL
	_forget_the_room()
	_start_camera()
	changed.emit()


## The theatre with its own walls after all.
func use_drawn() -> void:
	held = false
	coming = false
	link.stop()
	CameraPace.end()
	drawn = true
	placed = true
	guard.carry_on()
	if _behind != null:
		_behind.see_through(link, 0.0)
		_behind.among(link, false)
	changed.emit()


func shut() -> void:
	if not on:
		return
	on = false
	lamps.give_back()
	_show_only(_masked, 0)
	link.stop()
	CameraPace.end()
	stop_walking()
	if _behind != null:
		_behind.see_through(link, 0.0)
		_behind.among(link, false)
	changed.emit()


## Picks the theatre up off a real floor, to be put down somewhere else.
func lift() -> void:
	if on and not drawn:
		if by_room and not _by_hand:
			# Perhaps there is room for all of it here, or a desk.
			_ask()
			size = SMALL
			_wants = SMALL
			_forget_the_room()
		by_itself = false
		placed = false
		_waited = 0.0
		_squeezed = false
		_look_afresh()
		_start_camera()
		changed.emit()


## The game was away (a call, another app), and the phone went about without
## it: whatever it knew about the room is a guess now. It starts over, and
## the bed comes to wherever the player is.
func start_over() -> void:
	if not on or held or drawn:
		return
	_seat_pose = null
	_forget_the_room()
	_start_camera(true)
	changed.emit()


func _forget_the_room() -> void:
	_still.forget()
	by_itself = true
	placed = false
	_squeezed = false
	_as_tall_as(HELD)
	if not _by_hand:
		life = _life_wants
	_waited = 0.0
	_lost = 0.0
	shown_for = 0.0
	room = RoomMap.new()
	guard.carry_on()
	_look_afresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		start_over()


func _look_afresh() -> void:
	_sure = false
	_uneven = false
	_looked = 0.0
	_bumps = 0.0
	_stood = 0.0
	_looked_up = false
	trusted = false
	showing = false
	guessed = false
	made_way = false
	_unchecked = false
	_unsure = 0.0
	_floor = null
	_floor_for = 0.0
	_ahead = Vector3.INF
	_slip = Vector3.ZERO
	_slip_turn = 0.0
	stands.forget()
	fit.forget()
	if _plan == null and not drawn:
		_plan = FloorPlan.new(fit.needs)
		add_child(_plan)


## True until the player has put the bed down: the operation waits.
func looking() -> bool:
	return on and not drawn and not placed


## True while the hospital's own walls are round the doctor.
func indoors() -> bool:
	return drawn or coming


## True while the phone has lost its place in the room, when the theatre
## could be drawn anywhere: only the room shows, and the operation waits.
func lost() -> bool:
	return on and not drawn and placed and _lost > LOST_FOR


## True for whoever can't or shouldn't walk to things: they sit. The signs then bring things to them.
func carries() -> bool:
	return drawn or not small and stays_put()


## True for somebody in a chair. What stands where the bed would go is
## their own desk, and they won't walk into it.
func stays_put() -> bool:
	return sits or tall < SITTING


## True while the phone has been unsure of its place for a while, for
## somebody on their feet: the bed may be a little off, so their own room
## shows through it. In a chair a little off hurts nobody.
func drifting() -> bool:
	return on and not drawn and placed and _unsure > UNSURE_FOR and not small and not carries()


## True when the phone points at something flat that is a table, not a floor.
func on_a_table() -> bool:
	return looking() and link.steady and link.spot != null and (link.pose.origin.y - (link.spot as Vector3).y < FLOOR_FROM
		or RoomMap.is_raised(link, link.spot))


## True when the floor it points at is across the room, where a phone is a
## bad judge of how high it is.
func too_far() -> bool:
	return looking() and link.steady and link.spot != null \
		and Vector2(link.pose.origin.x - (link.spot as Vector3).x, link.pose.origin.z - (link.spot as Vector3).z).length() > PLACE_WITHIN


func _floor_ahead() -> bool:
	return looking() and link.steady and link.spot != null and not on_a_table() and not too_far()


## True while the phone sees a floor and is still working out how high it is
## and how far it goes.
func measuring() -> bool:
	return _floor_ahead() and not can_place()


## True when the floor is known, and something stands wherever a bed would.
func crowded() -> bool:
	return looking() and _floor_for >= RoomAnchor.SURE_FOR and not trusted and not stays_put() and fit.crowded()


## True when they are outdoors and the ground there is a slope, long grass
## or a heap of leaves: a table wouldn't stand still on it.
func uneven() -> bool:
	return RoomGuard.outside and not small and looking() and _floor_for >= RoomAnchor.SURE_FOR and not trusted and _uneven


## True when the ground turned out not to be flat after all, soon after the
## table was put on it.
func bumpy() -> bool:
	return placed and not drawn and not small and not trusted and _bumps >= BUMPY_FOR


## True when the bed would stand on floor the phone has seen, all of it, and
## clear of everything.
func can_place() -> bool:
	if small:
		return looking() and _floor != null and _floor_for >= DESK_FOR
	return _floor_ahead() and _sure and ((fit.good() and not (_uneven and RoomGuard.outside)) or (trusted and fit.ready))


## True when the phone knows that the bed would stand in something, or on a
## slope. The player may know better (trust).
func troubled() -> bool:
	return crowded() or uneven()


## Seconds a floor has been looked for, for whoever has to help.
func waited() -> float:
	return _waited


## The player has looked for themselves and there is room.
func trust() -> void:
	trusted = true


## True when the bed can put itself down where it hangs: nobody should have
## to press anything to see a patient.
func lands() -> bool:
	if not by_itself or held or not looking() or not showing or troubled():
		return false
	if small:
		return can_place() and shown_for > LANDS_DESK and _still.meant()
	return _floor != null and shown_for > (LANDS_SURE if can_place() else LANDS_LATE)


## Puts the bed down where it is drawn, and there it stays, like a line in
## Apple's Measure: they walk round it and look elsewhere, and only they move
## it. Not where the phone knows that something of theirs stands.
func put_down() -> bool:
	if not looking() or not showing or troubled():
		return false
	if _floor == null:
		# They want to start, and nobody has seen their desk: as high as desks are.
		_floor = _pose.origin.y - USUAL_DESK * size if small else anchor.y
		guessed = small
		_move_to(Vector3(anchor.x, _floor, anchor.z), facing, GLIDE_DOWN)
	_unchecked = not can_place()
	guessed = small and guessed
	made_way = false
	_taken_for = 0.0
	_put_from = RoomGuard.standing(_pose)
	if not small:
		tall = _pose.origin.y - anchor.y
		_as_tall_as(tall)
	_mark = anchor
	placed = true
	Feel.play("place")
	_start_camera()
	changed.emit()
	return true


## Every picture until the bed is put down: how high the floor is, as far as
## the phone knows, and the bed on it, near where it points or else in front
## of whoever holds it.
func _find_a_place() -> void:
	if small:
		_find_a_desk()
		_there_it_is()
		return
	link.spot = RoomMap.settle(link)
	_sure = stands.sure(link, _since) and (_looked >= LOOK_OUTSIDE or not RoomGuard.outside)
	var pointed := _floor_ahead()
	var height: Variant = (link.spot as Vector3).y if pointed else _floor_down_there() if link.there else null
	if height != null:
		_floor_for = _floor_for + _since if _floor != null and absf(float(height) - float(_floor)) < 0.06 else 0.0
		_floor = height
	if pointed:
		_ahead = _this_side_of(link.spot)
		_looked += _since
		_uneven = RoomMap.is_uneven(link, link.spot)
	elif _ahead == Vector3.INF or _left_behind():
		_ahead = _in_front()
		fit.forget()
		# It has only just come along: they get to see it here first.
		shown_for = 0.0
	if _floor == null:
		_ahead.y = _pose.origin.y - HELD if not showing or _ahead.y == INF else anchor.y
		_move_to(_ahead, _towards_me(_ahead))
	else:
		_ahead.y = _floor
		_as_tall_as(_pose.origin.y - _ahead.y)
		room.learn(link, _ahead.y)
		room.trod(RoomGuard.standing(_pose))
		if not is_nan(fit.head):
			fit.walls = RoomMap.walls(link, _ahead.y)
		fit.think(room, Vector2(_ahead.x, _ahead.z), _towards_me(_ahead))
		if fit.ready:
			_move_to(Vector3(fit.at.x, _ahead.y, fit.at.y), fit.facing)
		else:
			_move_to(_ahead, _towards_me(_ahead))
		_plan_in -= _since
		if _plan_in <= 0.0:
			_plan_in = 0.15
			_plan.show_floor(room, floor_plan())
	_live(FITS_IN if showing else 1.0)
	_there_it_is()


## How high the floor is, measured, or by the phone's loose points; or null.
func _floor_down_there() -> Variant:
	var under: Variant = RoomMap.floor_under(link)
	if under == null:
		link.loose.learn(link)
		var guess := link.loose.under(link, RoomMap.HELD_TO)
		if not guess.is_empty() and _pose.origin.y - float(guess["height"]) >= RoomMap.HELD_FROM:
			return guess["height"]
	return under


## There is a floor under what they look at, and nobody said that they sit:
## it grows as large as life, from where it hangs.
func on_their_feet() -> void:
	if not _asks:
		return
	_asks = false
	sits = false
	by_room = false
	life = size
	_scale_by(link.resize(1.0))
	size = SMALL
	_wants = SMALL
	_floor = null
	_floor_for = 0.0
	_ahead = Vector3.INF
	shown_for = 0.0
	stands.forget()
	fit.forget()
	changed.emit()


## What it takes to have the phone where the doctor's eyes would be, with
## the phone this high over the floor.
func _as_tall_as(high: float) -> void:
	_life_wants = LEAST_LIFE if _squeezed else clampf(EYES / maxf(high, 0.1), 1.0, LEAST_LIFE)


## A step towards that. It grows and shrinks where it stands.
func _live(pace: float) -> void:
	if _by_hand:
		_life_wants = life
	if absf(_life_wants / life - 1.0) >= FITS_WITHIN or pace >= 1.0:
		life = lerpf(life, _life_wants, UiKit.motion_weight(pace))
	fit.smaller = _life_wants


## The first time it can be seen.
func _there_it_is() -> void:
	if not showing:
		showing = true
		_slip = Vector3.ZERO
		_slip_turn = 0.0
	if coming:
		coming = false
		arrived.emit()
		changed.emit()


## The same for somebody in a chair. Until their desk is in the picture it
## hangs in front of them, all of it to be seen; then it glides down to a
## clear bit of the desk. It never comes to rest in the air.
func _find_a_desk() -> void:
	var desk := DeskTop.under(link, _deep()) if link.there else {}
	guessed = false
	if not desk.is_empty() and _off_sight(desk["at"]) > DESK_AHEAD:
		desk = {}
	if desk.is_empty() and _floor == null and _waited > NO_DESK and _pose.basis.z.y > sin(LOOKING_DOWN):
		var usual := Vector3(_pose.origin.x, _pose.origin.y - USUAL_DESK * size, _pose.origin.z)
		usual = DeskTop.within_reach(link, usual - _pose.basis.z * Vector3(1, 0, 1) * USUAL_DESK * size)
		desk = {"height": usual.y, "edge": PackedVector2Array(), "at": usual}
		guessed = true
	if desk.is_empty():
		_floor = null
		_floor_for = 0.0
		if _ahead == Vector3.INF or _off_sight(_ahead + Vector3(0, MIDDLE, 0)) > OUT_OF_SIGHT:
			_ahead = _hanging()
			shown_for = 0.0
	else:
		var height := float(desk["height"])
		_floor_for = _floor_for + _since if _floor != null and absf(height - float(_floor)) < 0.02 * size else 0.0
		_floor = height
		if _asks and not guessed and _floor_for >= DESK_FOR and _pose.origin.y - height >= RoomMap.HELD_FROM * size:
			on_their_feet()
			return
		_plan_in -= _since
		if _plan_in <= 0.0 or _ahead == Vector3.INF:
			_plan_in = 0.25
			_ahead = DeskTop.clear_spot(link, desk, MIDDLE)
			_ahead.y = height
			_wants = size if _by_hand else _fitting(desk, _ahead)
		_ahead.y = height
	_move_to(_ahead, _towards_me(_ahead))
	_grow(FITS_IN if showing else 1.0)


## How far under the phone it may stand.
func _deep() -> float:
	return DeskTop.MOST_STANDING if by_room else DeskTop.MOST


## How many times smaller it has to be for the room there is round a place,
## and to be seen whole from here.
func _fitting(desk: Dictionary, at: Vector3) -> float:
	var down := maxf(0.1, (_pose.origin.y - at.y) / link.bigger)
	return clampf(maxf(FOOT / DeskTop.free_round(link, desk, at), _whole_from() / down), BIGGEST_FIT, SMALLEST_FIT)


## How far over its floor, in its own metres, this phone sees all of it.
func _whole_from() -> float:
	var high := rad_to_deg(2.0 * atan(1.0 / maxf(float(link.lens[1]), 0.01)))
	var sizes := WHOLE_FROM.keys()
	return clampf(remap(high, sizes[0], sizes[1], WHOLE_FROM[sizes[0]], WHOLE_FROM[sizes[1]]), 2.2, 4.6)


## A step towards the size that fits. It stays on its bit of the desk.
func _grow(pace: float) -> void:
	if absf(_wants / size - 1.0) < FITS_WITHIN:
		return
	_scale_by(link.resize(lerpf(size, _wants, UiKit.motion_weight(pace))))


## Everything it knows about their room, in a room so many times bigger.
func _scale_by(by: float) -> void:
	size = link.bigger
	stands.resize(by)
	_pose.origin *= by
	_ahead = _ahead * by if _ahead != Vector3.INF else _ahead
	_slip *= by
	_mark *= by
	_floor = float(_floor) * by if _floor != null else null


## Somebody with a room too tight for the whole theatre, or who points at a
## table: it comes small, to where they look. "Move it" tries again.
func shrink() -> void:
	sits = true
	by_room = true
	size = SMALL
	_wants = SMALL
	_forget_the_room()
	_start_camera()
	changed.emit()


## True when one of the room's own walls runs through the best place there is
## for the bed. (Its squares can miss a wall, which is as thin as a line.)
func _walled_in() -> bool:
	if _floor == null or not fit.ready or _floor_for < RoomAnchor.SURE_FOR:
		return false
	var walls := RoomMap.walls(link, float(_floor))
	for need in fit.needs:
		var inner := need.grow(-0.06)
		var lay := FloorFit.plan(fit.at, fit.facing, fit.smaller)
		var corners := PackedVector2Array([lay * inner.position, lay * Vector2(inner.end.x, inner.position.y),
			lay * inner.end, lay * Vector2(inner.position.x, inner.end.y)])
		for wall: Array in walls:
			if not Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([wall[0], wall[1]]), corners).is_empty():
				return true
	return false


func _tick_tight() -> void:
	if small or placed or trusted or RoomGuard.outside:
		return
	_tight = _tight + _since if crowded() or _walled_in() else 0.0
	_at_a_table = _at_a_table + _since if on_a_table() and _still.meant() else 0.0
	if _tight > TIGHT_FOR and not _squeezed:
		# A little smaller may do: people stand closer in a small theatre.
		_tight = 0.0
		_squeezed = true
		fit.forget()
	elif _tight > TIGHT_FOR or _at_a_table > TABLE_FOR:
		_tight = 0.0
		_at_a_table = 0.0
		shrink()


## How far a place is from the middle of what they look at (radians).
func _off_sight(at: Vector3) -> float:
	return (-_pose.basis.z).angle_to(at - _pose.origin)


func _hanging() -> Vector3:
	var way := (-_pose.basis.z).rotated(_pose.basis.x.normalized(), -HANGS_UNDER)
	way.y = minf(way.y, -0.1)
	return _pose.origin + way.normalized() * HANGS * size - Vector3(0, MIDDLE, 0)


## The way the bed's front turns to face whoever holds the phone.
func _towards_me(at: Vector3) -> float:
	var back := _pose.origin - at
	return atan2(back.x, back.z) + (QUARTER if small else 0.0)


## The place in front of the player where the bed can be seen best: further
## for a phone held level, nearer for one that looks down, and this side of
## any wall there is.
func _in_front() -> Vector3:
	var from := Vector2(_pose.origin.x, _pose.origin.z)
	var way := RoomGuard.facing(_pose)
	var down := maxf(0.0, asin(clampf(_pose.basis.z.y, -1.0, 1.0)))
	var far := clampf(LIES_UNDER / tan(minf(down + 0.2, 1.4)), NEAR, FAR) / life
	if _floor != null:
		far = clampf(room.room_ahead(from, way, far + FROM_WALL) - FROM_WALL, NEAR / life, far)
	var at := from + way * far
	return Vector3(at.x, INF, at.y)


## Where the bed goes for somebody who points at this bit of the floor: a
## little nearer, so that the patient is where they look and not the bed's
## wheels, and never so near that it doesn't fit in the picture.
func _this_side_of(spot: Vector3) -> Vector3:
	var way := spot - _pose.origin
	var far := Vector2(way.x, way.z).length()
	if way.y > -0.1 or far < 0.01:
		return spot
	var to := clampf(far * minf(0.0, way.y + PATIENT_UP / life) / way.y, NEAR / life, FAR / life)
	return spot + Vector3(way.x, 0, way.z) * (to / far - 1.0)


## True when they have turned away from where the bed was, or walked off.
func _left_behind() -> bool:
	var way := Vector2(_ahead.x - _pose.origin.x, _ahead.z - _pose.origin.z)
	return way.length() < TOO_NEAR or way.length() > TOO_FAR or absf(way.angle_to(RoomGuard.facing(_pose))) > TURNED


## Stands the bed somewhere. What is drawn glides there, up and down too.
func _move_to(where: Vector3, turned: float, pace: float = GLIDE) -> void:
	var was := anchor
	_slip_turn = wrapf(_slip_turn + facing - turned, -PI, PI)
	stands.stand(where, turned)
	if not showing or not placed and Vector2(was.x - where.x, was.z - where.z).length() > 0.3 or absf(was.y - where.y) > 0.03:
		tall = _pose.origin.y - where.y
	_slip += was - where
	_slip_pace = pace


## Every picture once the bed is down. It stays put: only its height is put
## right, once, as the phone learns it.
func _keep_it_there() -> void:
	_settle_by_hand()
	if small:
		if link.there and guessed:
			var desk := DeskTop.under(link, _deep())
			if not desk.is_empty() and _off_sight(desk["at"]) < DESK_AHEAD:
				_land_on(desk["height"])
		elif link.there and link.level == null:
			link.loose.learn(link)
			link.level = link.loose.height_near(link, anchor, SAME_FLOOR)
		stands.follow(link, _since)
		return
	var under: Variant = _floor_down_there() if link.there and link.level == null else null
	if under != null and absf(float(under) - anchor.y) < SAME_FLOOR:
		link.level = under
	stands.follow(link, _since)
	room.learn(link, anchor.y)
	if link.steady:
		room.trod(RoomGuard.standing(_pose))
	_stood += _since
	_looked_up = _looked_up or -_pose.basis.z.y > -sin(HEAD_DOWN)
	if RoomGuard.outside and _stood < BUMPS_SHOW_BY:
		_bumps = _bumps + _since if RoomMap.is_uneven(link, anchor) else 0.0
	if _unchecked and not trusted:
		_make_way()


## The surface under a guess turns out to be further off, or nearer. It goes
## there along their line of sight and grows as it goes, so that in the
## picture nothing moves.
func _land_on(height: float) -> void:
	guessed = false
	_floor = height
	var by := (_pose.origin.y - height) / maxf(_pose.origin.y - anchor.y, 0.01)
	if by < 0.4 or by > 2.5 or size / by < HUGE or size / by > TINY:
		_move_to(Vector3(anchor.x, height, anchor.z), facing, GLIDE_DOWN)
		return
	stands.stand(_pose.origin + (anchor - _pose.origin) * by, facing)
	_slip *= by
	tall = _pose.origin.y - height
	_make(by)


## A bed that was put down before the phone had seen the room moves out of
## whatever turns out to stand there, once there is somewhere better. Only at
## first, and before they have walked anywhere: then it is where it is.
func _make_way() -> void:
	var taken := 0.0
	var size := 0.0
	for rect in fit.needs:
		taken += room.share(floor_plan(), rect, FloorFit.COARSE).y * rect.get_area()
		size += rect.get_area()
	if taken / maxf(size, 0.01) <= IN_THE_WAY:
		_taken_for = 0.0
		return
	if _taken_for <= 0.0:
		fit.forget()
	_taken_for += _since
	fit.think(room, Vector2(anchor.x, anchor.z), facing)
	if _taken_for >= IN_THE_WAY_FOR and fit.ready and fit.taken <= FloorFit.TAKEN_AT_MOST and _stood < STILL_COMING \
			and RoomGuard.standing(_pose).distance_to(_put_from) < STAYED:
		_move_to(Vector3(fit.at.x, anchor.y, fit.at.y), fit.facing, GLIDE_DOWN)
		_taken_for = 0.0
		made_way = true
		changed.emit()


## True when the bed turned out to stand in something, and there is nowhere
## better near it.
func in_the_way() -> bool:
	return placed and not drawn and _unchecked and not trusted and not stays_put() and _taken_for >= IN_THE_WAY_FOR * 3.0


## True while there is nothing in the picture: a finger is over the camera.
func covered() -> bool:
	return on and not drawn and _covered_for > COVERED_FOR


## What to say about the floor or how to get about (story/inside.json).
func hint() -> String:
	if not on:
		return ""
	if drawn:
		return "drawn"
	if covered():
		return "covered"
	if placed:
		return "lost" if lost() or drifting() else "look_up" if _head_down() else "placed_small" if by_room else "placed_desk" if small else "placed_here" if carries() else "placed"
	if link.state() == "asking":
		return "asking"
	if not showing:
		return "looking"
	if small and not can_place():
		var soon := _waited < TableView.PATIENCE
		return ("guessed" if soon else "slow") if _asks else "shrunk" if by_room else "desk" if soon else "desk_slow"
	if can_place():
		return "found"
	if troubled():
		return "crowded" if crowded() else "uneven"
	if on_a_table():
		return "raised"
	if too_far():
		return "far"
	if _floor != null:
		return "measuring"
	return "guessed" if _waited < TableView.PATIENCE else "slow"


## They looked for the floor, and now there are people as tall as they are:
## their faces are over the picture.
func _head_down() -> bool:
	return not small and not _looked_up and _stood < LOOK_UP_FOR


# --- The eyes ---------------------------------------------------------------------

## The doctor's eyes, in the theatre's own places.
func eyes() -> Transform3D:
	if indoors():
		var bob := 0.0 if GameSettings.current.reduce_motion else walking
		var sway := Vector3(sin(steps * PI) * 0.012, (absf(sin(steps * PI)) - 0.6) * 0.028, 0) * bob
		var turned := Basis.from_euler(Vector3(pitch, yaw, sin(steps * PI) * 0.008 * bob))
		return Transform3D(turned, spot + Vector3(0, EYES - sunk, 0) + Basis(Vector3.UP, yaw) * sway)
	if not showing:
		# No picture yet: look at nothing.
		return Transform3D(Basis.IDENTITY, Vector3(0, 900, 0))
	var back := Basis(Vector3.UP, -facing - _slip_turn)
	return Transform3D(back * _pose.basis.orthonormalized(), back * (_pose.origin - anchor - _slip) * smaller())


## Where the doctor stands (on the floor).
func feet() -> Vector3:
	if indoors():
		return spot
	var at := eyes().origin
	return Vector3(at.x, 0, at.z)


## True for somebody this near to a place, across the floor. Over a small
## one they are near everything.
func beside(at: Vector3, within: float) -> bool:
	if small:
		return true
	var here := feet()
	return Vector2(at.x - here.x, at.z - here.z).length() <= within


## True when the phone is near enough to a place on a small one to work there.
## A larger one is as easy to see and touch from further off.
func leans_in(at: Vector3, within: float) -> bool:
	return away_from(at) <= within * maxf(1.0, SMALL_ENOUGH / size)


## How far the phone is from a place, in the player's own metres.
func away_from(at: Vector3) -> float:
	return eyes().origin.distance_to(at) / (size if small else smaller())


## Stands somewhere on the drawn floor, looking at a point.
func stand(at: Vector3, look: Vector3) -> void:
	spot = Vector3(at.x, 0, at.z)
	stop_walking()
	_turn_to(look, 1.0)


## A drag turns the head the way it goes.
func turn(by: Vector2, screen: Vector2) -> void:
	if not drawn:
		return
	_look = null
	yaw = wrapf(yaw - by.x / maxf(screen.y, 1.0) * PI * 0.55, -PI, PI)
	pitch = clampf(pitch - by.y / maxf(screen.y, 1.0) * PI * 0.45, LOOK_DOWN, LOOK_UP)


## Walks for a moment: ahead is -y, right is +x, as on the pad.
func walk(by: Vector2, delta: float) -> void:
	if by.length() < 0.05 or not on or small or looking():
		return
	stop_walking()
	var heading := yaw if drawn else _heading()
	var way := Basis(Vector3.UP, heading) * Vector3(by.x, 0, by.y).limit_length(1.0)
	_step(Vector2(way.x, way.z) * PACE * delta, delta)


## Walks to a place by itself and looks at a point there (a tap on a sign).
## In a real room the theatre moves past the doctor instead.
func go_to(at: Vector3, look: Vector3) -> void:
	if looking() or small:
		return
	var from := feet()
	var to := Vector2(at.x, at.z)
	_path = ground.find_path(Vector2(from.x, from.z), to) if ground != null else PackedVector2Array([to])
	if _path.is_empty():
		_path = PackedVector2Array([to])
	_look = look


## Turns the head to a point, standing still. In a real room only the player
## can do that.
func face(point: Vector3) -> void:
	if drawn:
		_look = point


## True while the doctor is walking to a place, or turning to one, by
## themselves.
func on_the_way() -> bool:
	return not _path.is_empty() or (_look != null and drawn)


func stop_walking() -> void:
	_path = PackedVector2Array()
	_look = null


func _heading() -> float:
	var ahead := -eyes().basis.z
	return atan2(-ahead.x, -ahead.z)


## One step, going round what's in the way.
func _step(by: Vector2, delta: float) -> bool:
	var from := feet()
	var at := Vector2(from.x, from.z)
	var to := at + by
	if ground != null and not ground.is_walkable(to):
		var out := ground.closest_walkable(to)
		to = out if out.distance_to(at) <= by.length() * 1.5 or not ground.is_walkable(at) else at
	var moved := at.distance_to(to)
	if drawn:
		spot = Vector3(to.x, 0, to.y)
	else:
		stands.at -= Basis(Vector3.UP, facing) * Vector3(to.x - at.x, 0, to.y - at.y) / smaller()
	if delta > 0.0:
		walking = move_toward(walking, clampf(moved / delta / PACE, 0.0, 1.0), delta * 6.0)
		steps += moved / 0.62
	return moved > 0.0001


## Turns the head towards a point by a share of the way.
func _turn_to(point: Vector3, share: float) -> void:
	var way := point - (spot + Vector3(0, EYES - sunk, 0))
	if Vector2(way.x, way.z).length() < 0.01:
		return
	yaw = lerp_angle(yaw, atan2(-way.x, -way.z), share)
	pitch = lerpf(pitch, clampf(atan2(way.y, Vector2(way.x, way.z).length()), LOOK_DOWN, LOOK_UP), share)


# --- Every frame ------------------------------------------------------------------

func tick(delta: float) -> void:
	var goal := 1.0 if on and not aside else 0.0
	if GameSettings.current.reduce_motion:
		blend = goal
	else:
		blend = move_toward(blend, goal, delta / DIVE)
	if not on:
		return
	if not drawn:
		_tick_camera(delta)
	if _plan != null:
		_plan.visible = looking() and showing and _floor != null and not small
	if not _path.is_empty():
		var from := feet()
		var at := Vector2(from.x, from.z)
		var left := PACE * delta
		var by := Vector2.ZERO
		while left > 0.0 and not _path.is_empty():
			var gap := _path[0] - (at + by)
			if gap.length() <= left:
				by += gap
				left -= gap.length()
				_path.remove_at(0)
			else:
				by += gap.normalized() * left
				left = 0.0
		_step(by, delta)
	else:
		walking = move_toward(walking, 0.0, delta * 5.0)
	if _look != null and drawn:
		_turn_to(_look, UiKit.motion_weight(minf(1.0, delta * 5.0)))
		var ahead := Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), spot + Vector3(0, EYES, 0))
		if _path.is_empty() and (-ahead.basis.z).angle_to((_look as Vector3) - ahead.origin) < 0.02:
			_look = null
	if _behind != null:
		_behind.visible = not indoors() and blend > 0.0


## Puts the camera behind the eyes, over the scene's own shot.
func hold(camera: FitCamera, environment: Environment, sky: Color) -> void:
	if blend <= 0.0:
		return
	var out := smoothstep(0.0, 1.0, blend)
	var usual := camera.global_transform.translated_local(Vector3(camera.h_offset, 0, 0))
	var seat := global_transform * eyes()
	camera.h_offset = 0.0
	var plan := 1 << (FloorPlan.LAYER - 1)
	if looking() and not showing and not coming:
		_show_only(camera, plan)
	else:
		_show_only(camera, only | plan if only != 0 and not indoors() else 0)
	camera.global_transform = Transform3D(
		Basis(usual.basis.get_rotation_quaternion().slerp(seat.basis.get_rotation_quaternion(), out)),
		usual.origin.lerp(seat.origin, out) if placed or coming else seat.origin)
	if indoors():
		lamps.give_back()
		PhonePicture.own_lens(camera)
		camera.fov = lerpf(camera.fov, FitCamera.fitted(LENS, camera.get_viewport().get_visible_rect().size), out)
		return
	if out >= 1.0 or not placed:
		PhonePicture.phone_lens(camera, link)
	else:
		PhonePicture.own_lens(camera)
		camera.fov = lerpf(camera.fov, rad_to_deg(2.0 * atan(1.0 / float(link.lens[1]))), out)
	PhonePicture.behind(environment)
	lamps.borrow(_whole_scene(), environment)
	_behind.cover(sky, 1.0 - out)


func _whole_scene() -> Node:
	var out: Node = self
	while out.get_parent() is Node3D:
		out = out.get_parent()
	return out


## Draws only these layers, or everything again (0).
func _show_only(camera: Camera3D, layers: int) -> void:
	if layers != 0:
		if _mask < 0:
			_masked = camera
			_mask = camera.cull_mask
		camera.cull_mask = layers
	elif _mask >= 0:
		if is_instance_valid(_masked):
			_masked.cull_mask = _mask
		_mask = -1


## Gives the scene its own shot back while this stands aside.
func rest(camera: FitCamera, environment: Environment, sky: Color) -> void:
	_show_only(camera, 0)
	lamps.give_back()
	let_go(camera, environment, sky)


## Gives the camera and the background back.
static func let_go(camera: FitCamera, environment: Environment, sky: Color) -> void:
	PhonePicture.own_lens(camera)
	camera.designed_fov = camera.designed_fov
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = sky


func _start_camera(afresh: bool = false) -> void:
	var screen := get_viewport().get_visible_rect().size * maxf(1.0, get_viewport().get_stretch_transform().get_scale().x)
	_pace.begin(screen)
	link.bigger = size if small else 1.0
	link.start(screen, _pace.amount, not placed or afresh, _mark, afresh)


## Before their own room is there: the phone already turns their head.
func _look_along() -> void:
	var turned := link.pose.basis.get_euler()
	if _seat_pose == null:
		_seat_pose = link.pose
		_seat_yaw = yaw - turned.y
	_look = null
	yaw = wrapf(_seat_yaw + turned.y, -PI, PI)
	pitch = lerpf(pitch, clampf(turned.x, LOOK_DOWN, LOOK_UP), 0.2)


func _tick_camera(delta: float) -> void:
	if held:
		return
	if link.state() in ["denied", "unsupported"]:
		# No camera, no problem: the theatre brings its own walls.
		reason = "denied" if link.state() == "denied" else ""
		use_drawn()
		return
	_since += delta
	if link.poll():
		_behind.show_picture(link)
		lamps.follow(link, _since)
		if link.there:
			_pose = link.pose
			_still.tick(_pose, _since, link.bigger)
		if placed:
			_keep_it_there()
		elif coming and link.there and (blend < 1.0 or _came_for < BEAT or not_before > 0.0):
			_look_along()
		elif link.there or _waited > PATIENT_FOR:
			_find_a_place()
			_tick_tight()
		_since = 0.0
	_covered_for = _covered_for + delta if link.covered() else 0.0
	not_before = maxf(0.0, not_before - delta)
	if coming and link.there:
		_came_for += delta
	shown_for = shown_for + delta if looking() and showing and not troubled() else 0.0
	var settling := UiKit.motion_weight(1.0 - exp(-delta * _slip_pace))
	_slip = _slip.lerp(Vector3.ZERO, settling)
	_slip_turn = lerpf(_slip_turn, 0.0, settling)
	if not placed:
		if link.state() != "asking":
			_waited = 0.0 if can_place() else _waited + delta
	elif small:
		# Nobody walks into anything in a chair. On their feet they may.
		if by_room and guard.stopped.is_empty():
			guard.tick(Transform3D(_pose.basis, _pose.origin / size), anchor / size, 0.0, link.lux, link.there, delta)
	elif guard.stopped.is_empty():
		guard.tick(_pose, anchor, tall, link.lux, link.there, delta, room)
	else:
		guard.watch(_pose, link.there, delta)
	_lost = 0.0 if link.there or not placed else _lost + delta
	_unsure = 0.0 if link.steady or not placed else _unsure + delta
	# Quick to clear the view, slow to fill it again.
	var through := 0.0
	if placed:
		through = 1.0 if lost() else maxf(guard.see_through(), UNSURE_SHOWS if drifting() else 0.0)
	_through = move_toward(_through, through, delta * (6.0 if through > _through else 1.6))
	people.watch(link, delta, anchor.y if placed else -INF)
	# Those the phone has an outline of are in the scene itself. For the
	# others, cats and dogs too, a round window where they are has to do.
	_behind.among(link, placed and blend >= 1.0 and _through < 1.0, link.bigger * smaller(), RealThings.until(link, anchor), delta,
		RealThings.shares(to_touch, get_viewport().get_visible_rect().size))
	_behind.see_through(link, _through, people.shown(link, link.near == null) if placed and not small else ([] as Array[Rect2]))
	if _pace.tick(delta, link):
		_start_camera()

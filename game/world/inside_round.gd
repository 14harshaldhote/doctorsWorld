class_name InsideRound
extends InsideBed
## Ward 4's story patients from the doctor's own eyes at life size (1.38.0).
## The story goes on as ever: who says what, the replies, the histories and
## the examinations are the ward's (StoryPlayer, HistoryView, ExamView).
## Here only where it is seen from changes, and who is drawn: the bed the
## doctor has come to stands on the player's own floor, with the patient, the
## family and the staff who are at it, or else the doctor stands on the ward
## itself.
##
##   what is said   is beside whoever says it, from where they stand
##   examining      is leaning in to the place, or a tap on it
##   sitting down   by the bed is noticed, once by every patient
##
## The ward owns this, passes on touches, and lends its camera. When the next
## patient is in a bed too, that bed comes to the same floor.

## Where the doctor stands to talk to somebody who sits on the edge.
const BEFORE_THEM := Vector3(0.12, 0, 1.4)
## Where they stand to talk to somebody who lies there, with the family
## across the bed in sight as well.
const BESIDE_THEM := Vector3(0.28, 0, 1.12)
## Where they stand to examine them, over the bed, and what they look at.
const OVER_THEM := Vector3(-0.12, 0, 0.64)
const MIDDLE := Vector3(-0.24, 0.84, 0)
## The same for a sore arm held out by somebody who sits up.
const BEFORE_THE_ARM := Vector3(-0.02, 0, 1.12)
const ARM := Vector3(-0.12, 0.84, 0.36)
## A speaker outside this part of the screen (shares of it) is turned to, on
## the drawn ward: the replies have the rest.
const IN_SIGHT := Rect2(0.14, 0.12, 0.46, 0.6)
const ASIDE := 0.3
## Where else somebody can stand when their own place is taken by the
## player's furniture, best first.
const PLACES := {
	"other": [Vector3(-0.45, 0, -0.8), Vector3(0.1, 0, -0.8), Vector3(0.65, 0, -0.8), Vector3(1.5, 0, -0.35)],
	"head": [Vector3(-0.95, 0, -0.8), Vector3(-1.45, 0, 0.35), Vector3(0.65, 0, -0.8), Vector3(1.5, 0, 0.3)],
	"foot": [Vector3(1.5, 0, 0.2), Vector3(1.5, 0, -0.4), Vector3(1.0, 0, -0.85), Vector3(0.45, 0, -0.8)],
}
## People this near the bed are at it (and no other bed is nearer).
const AT_IT := 2.6
## Somebody who comes or goes does so from here, not from the far end of a
## ward that isn't there.
const WAY_IN := Vector3(2.5, 0, 0.7)
## How much of the way across the ward they are still to come.
const COMES_FROM := 2.6
## The part of the ward's floor the doctor can walk about on, round the bed.
const ROUND_IT := Rect2(-1.9, -2.0, 4.7, 4.0)
## Leaning in to examine: how near the eyes come to the place, how straight
## they look at it (radians), and how long it takes.
const LEAN := 0.62
const LEAN_AT := 0.3
const LEAN_FOR := 0.8
const TOUCHES := 1.6
## Sitting down: the eyes are this low, or this much lower than when the bed
## was put down, this near it and for so long.
const SITTING := 1.25
const DOWN_BY := 0.28
const SIT_NEAR := 1.7
const SIT_FOR := 1.8
## How far the drawn doctor's eyes go down onto the stool, and how fast.
const STOOL := 0.5
const SINKS := 1.1
const TRUST := 3
## Seconds the floor is kept while the doctor walks to somebody else.
const KEEPS := 40.0
## Brighter than this at ten past two in the morning gets a word (lux).
const DAYLIGHT := 700.0
const LISTENS := ["chest", "lungs", "heart", "breath", "bowel", "listen"]

var bed: WardBed
## True while the list of who is next is up.
var choosing_next := false
## The drawn doctor is on the stool.
var seated := false

var _walls: Node3D
var _round: Node3D
var _chair: Node3D
var _stool: Node3D
var _folded: Node3D
var _touch: MeshInstance3D
## Who is at the bed: id -> where they stand, in the bed's own places.
var _stands := {}
## Somebody who spoke up from further off, and where they came from.
var _fetched := {}
var _drawn_too: Array = []
var _listener := "you"
var _hushed := false
var _left_for := 0.0
var _leant := {}
var _touching := 0.0
var _touch_at := Vector3.ZERO
var _touch_with := ""
var _down_for := 0.0
var _then := ""
var _then_in := 0.0
var _told := ""
## The examination that leaning in was explained at.
var _shown_how: ExamTask
var _state := ""
var _turn_in := 0.0
var _has_bed := false


func _init(for_ward: Ward) -> void:
	super(for_ward)
	name = "InsideRound"


## The words of a ward round (story/inside.json, "round").
static func said() -> Dictionary:
	return InsideTheatre.data()["round"]


# --- In and out ------------------------------------------------------------------------

func open(which: String) -> void:
	ward.add_child(self)
	stage = CubicleSet.new(str(said()["banner"]))
	_set_up([])
	stage.kit.visible = false
	_furnish()
	_build_walls()
	keeper.place = "round"
	view.changed.connect(_on_changed)
	bar.leave_pressed.connect(ward.leave_round)
	bar.sign_pressed.connect(func(_which: String) -> void: sit_down(not seated))
	bar.chosen.connect(_on_chosen)
	bar.other.visible = false
	ward.talk_ui.dragged.connect(_on_dragged)
	_come_to(which)
	view.open(_you(), _at())
	_on_changed()
	if view.held:
		keeper.ask_where()
	_show(true)
	_hush(waits())


func shut() -> void:
	_show(false)
	_put_back()
	_leave_bed()
	ward.talk_ui.dragged.disconnect(_on_dragged)
	if is_instance_valid(_walls):
		_walls.queue_free()
	screen.queue_free()
	get_parent().remove_child(self)
	queue_free()


func _signs() -> Array[String]:
	return ["sit"]


func _lay(over: Control) -> void:
	ward.add_over_talk(over)


## This stands where that bed of the ward's does, and that bed is this one.
func _come_to(which: String) -> void:
	if bed != null and bed.id == which:
		return
	_leave_bed()
	bed = ward.bed(which)
	position = bed.position
	rotation.y = bed.rotation.y - PI / 2.0
	_stands.clear()
	_state = ""
	_leant.clear()
	_down_for = 0.0
	seated = false
	if _shown:
		_take_bed(true)


func _leave_bed() -> void:
	roll.stand()
	if bed != null:
		_take_bed(false)
	bed = null


## The ward's own bed is put away while the doctor is at it, and everybody
## has the other side of it; then all is as it was.
func _take_bed(yes: bool) -> void:
	if _has_bed == yes or bed == null:
		return
	_has_bed = yes
	if not yes:
		_get_up()
	var before := {}
	for which: String in WardBed.TURNED:
		before[which] = bed.mark(which)
	bed.visible = not yes
	bed.turned = yes
	for id: String in ward.people:
		if yes and ward.comes_to(id, bed.position, AT_IT):
			ward.arrive_now(id)
		var rig := ward.rig_for(id)
		if not _is_at_it(rig):
			continue
		ward.arrive_now(id)
		var place_now := ""
		for which: String in before:
			if _flat(rig.position, before[which]) < 0.6:
				place_now = which
				break
		if place_now.is_empty():
			# Nobody stands behind the doctor's back.
			place_now = _free_mark(rig)
		_put_at(rig, bed.mark(place_now), rig.sitting)
	if bed.patient != null and bed.patient.sitting:
		bed.sit_up(bed.patient)
	ward.player.position = bed.mark("side")
	_face_bed(ward.player)
	if not yes:
		for id: String in _fetched:
			var back: Array = _fetched[id]
			ward.arrive_now(id)
			ward.rig_for(id).position = back[0]
			ward.rig_for(id).rotation = back[1]
		_fetched.clear()
		_give_all_back()


## A place at the bed that nobody has yet.
func _free_mark(rig: AvatarRig) -> String:
	for which: String in ["foot", "other", "head"]:
		var free := true
		for id: String in ward.people:
			var other := ward.rig_for(id)
			if other != rig and other.visible and _flat(other.position, bed.mark(which)) < 0.5:
				free = false
		if free:
			return which
	return "foot"


func _put_at(rig: AvatarRig, there: Vector3, on_chair: bool) -> void:
	rig.position = there
	if on_chair:
		rig.rotation.y = bed.chair_facing()
	else:
		_face_bed(rig)


## Somebody has been put somewhere else by the story.
func forget(id: String) -> void:
	if relative != null and ward.rig_for(id) == relative:
		_seat = []
		_on_seat = false
		relative = null
	_stands.erase(id)
	_fetched.erase(id)
	_look_in = 0.0


## True for somebody whose place this decides.
func places_them(rig: AvatarRig) -> bool:
	return rig == ward.player or rig == body() or _is_at_it(rig)


## The nearest place to one by the bed (in the ward's own places) that has
## nothing of the player's in it.
func clear_place(there: Vector3) -> Vector3:
	var taken: Array[Vector3] = [_you()]
	for id: String in _stands:
		taken.append(_stands[id])
	return to_global(_place_at(to_local(there), taken))


func _face_bed(rig: AvatarRig) -> void:
	var pillow := bed.pillow_point()
	rig.rotation.y = atan2(pillow.x - rig.position.x, pillow.z - rig.position.z)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## What the ward's own bed has round it, on the sides that go with a turned
## bed, and what only comes out when it is needed.
func _furnish() -> void:
	_round = LowPoly.joint(self, "Round", Vector3.ZERO)
	var steel := LabStation.STEEL_DARK
	LowPoly.put(_round, LowPoly.box(Vector3(0.5, 2.5, 0.04), Color("#BFE3E8")), Vector3(-0.85, 1.35, 1.12))
	LowPoly.put(_round, LowPoly.box(Vector3(2.4, 0.04, 0.04), steel), Vector3(0, 2.62, 1.12))
	var locker := LowPoly.joint(_round, "Locker", Vector3(-0.84, 0, 0.72))
	LowPoly.put(locker, LowPoly.box(Vector3(0.42, 0.7, 0.4), Color("#E2C7A4")), Vector3(0, 0.35, 0))
	LowPoly.put(locker, LowPoly.box(Vector3(0.36, 0.02, 0.01), Color("#B99A72")), Vector3(0, 0.46, 0.205))
	LowPoly.put(locker, LowPoly.cylinder(0.04, 0.035, 0.11, 10, Color("#BFE7F0")), Vector3(0.06, 0.755, 0.04))
	LowPoly.put(locker, LowPoly.box(Vector3(0.13, 0.03, 0.18), Color("#D9593D")), Vector3(-0.1, 0.715, 0.02), Vector3(0, 0.3, 0))
	_chair = _make_seat(Color("#5FB7A6"), true)
	_chair.name = "Chair"
	_stool = _make_seat(Color("#5FB7A6"), false)
	_stool.name = "Stool"
	_stool.visible = false
	_folded = LowPoly.joint(self, "Folded", Vector3(0.8, WardBed.MATTRESS_TOP, 0))
	for layer in 3:
		LowPoly.put(_folded, LowPoly.box(Vector3(0.3 - layer * 0.02, 0.035, 0.62), CubicleSet.BLANKET.darkened(0.05 * layer)),
			Vector3(0.01 * layer, 0.02 + layer * 0.036, 0))
	_touch = LowPoly.torus(0.024, 0.03, UiKit.MINT, 28, 5)
	_touch.material_override = LowPoly.glow(UiKit.MINT, 0.9)
	_touch.visible = false
	add_child(_touch)


func _make_seat(colour: Color, with_back: bool) -> Node3D:
	var made := seat(colour, with_back)
	add_child(made)
	made.add_child(GroundShadow.under("seat" if with_back else "stool"))
	return made


## A chair, or a stool.
static func seat(colour: Color, with_back: bool) -> Node3D:
	var made := Node3D.new()
	made.name = "Seat"
	LowPoly.put(made, LowPoly.box(Vector3(0.44, 0.06, 0.44), colour), Vector3(0, 0.45, 0))
	if with_back:
		LowPoly.put(made, LowPoly.box(Vector3(0.44, 0.46, 0.05), colour), Vector3(0, 0.72, -0.2))
	for x: float in [-0.18, 0.18]:
		for z: float in [-0.18, 0.18]:
			LowPoly.put(made, LowPoly.cylinder(0.016, 0.016, 0.44, 8, LabStation.STEEL_DARK), Vector3(x, 0.22, z))
	return made


## What the usual shot leaves out so that it can see in: the ward's front
## wall, and a ceiling with its lights.
func _build_walls() -> void:
	_walls = LowPoly.joint(ward, "RoundWalls", Vector3.ZERO)
	var front := 4.15
	LowPoly.put(_walls, LowPoly.box(Vector3(18.8, 3.2, 0.12), Ward.WALL), Vector3(0.3, 1.6, front))
	LowPoly.put(_walls, LowPoly.box(Vector3(18.8, 0.16, 0.16), Ward.TEAL), Vector3(0.3, 0.08, front - 0.01))
	LowPoly.put(_walls, LowPoly.box(Vector3(18.8, 0.05, 0.13), Ward.TEAL.lightened(0.4)), Vector3(0.3, 1.15, front - 0.01))
	for index in 5:
		var board := Vector3(-7.0 + index * 3.1, 1.85, front - 0.075)
		LowPoly.put(_walls, LowPoly.box(Vector3(0.9, 0.62, 0.02), Color("#FFFDF5")), board)
		LowPoly.put(_walls, LowPoly.box(Vector3(0.9, 0.14, 0.024),
			[Color("#2C8C90"), Color("#E9B23B"), Color("#D9593D"), Color("#5B7FB5"), Color("#3E8E5A")][index]), board + Vector3(0, 0.24, 0))
	LowPoly.put(_walls, LowPoly.box(Vector3(18.8, 0.08, 8.4), Color("#EEF3F2")), Vector3(0.3, 3.24, 0))
	for x: float in [-7.0, -3.0, 1.0, 5.0, 8.0]:
		for z: float in [-1.6, 2.0]:
			var panel := LowPoly.box(Vector3(1.2, 0.02, 0.5), Color("#FFFDF2"))
			panel.material_override = LowPoly.glow(Color("#FFFDF2"), 0.12 if ward.night else 1.0)
			LowPoly.put(_walls, panel, Vector3(x, 3.19, z))
	for mesh in _walls.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	StaticBatch.optimise(_walls)


# --- The bed and who is in it ------------------------------------------------------------

func body() -> AvatarRig:
	return bed.patient if bed != null and bed.patient != null and bed.patient.visible else null


## Whose bed it is, by their name in the story, or "". Before anybody knows
## who the rider is, he is the rider.
func patient_id() -> String:
	if body() != null and body().at_rest:
		# Too late for her. It's her son who needs somebody to sit down.
		return str(ward.beat().get("with", ""))
	if str(ward.beat().get("with", "")) == "rider" and ward.rig_for("rider") == body():
		return "rider"
	for id: String in ward.people:
		if ward.people[id]["rig"] == body():
			return id
	return ""


func _sitting() -> bool:
	return body() != null and body().sitting


## An examination of somebody who lies there: the blanket is off them.
func _bare() -> bool:
	return ward.view is ExamView


func face_point() -> Vector3:
	if _sitting():
		return to_local(body().face_point())
	return super()


func heads() -> Array[Vector3]:
	var out := super()
	for id: String in _stands:
		out.append(ward.rig_for(id).face_point())
	return out


func _tuck_in(rig: AvatarRig, yes: bool) -> void:
	super(rig, yes and not _bare())


func _company() -> String:
	for id: String in ward.people:
		if ward.people[id]["rig"] == relative:
			return str(StoryBook.cast().get(id, {}).get("name", "")).get_slice(" ", 0)
	return ""


## Where the doctor stands for whoever is in the bed, as they are now.
func _you() -> Vector3:
	if _bare():
		return BEFORE_THE_ARM if _sitting() else OVER_THEM
	return BEFORE_THEM if _sitting() else BESIDE_THEM


## What the doctor looks at from there.
func _at() -> Vector3:
	if _bare():
		return ARM if _sitting() else MIDDLE
	return face_point()


func _on_changed() -> void:
	stage.canopy.visible = RoomGuard.outside and not view.indoors()
	var by_wall := view.fit.by_wall and not view.drawn
	stage.stand_monitor(InsideCubicle.MONITOR_BY_WALL if by_wall else InsideCubicle.MONITOR)
	_round.visible = view.indoors()
	_walls.visible = view.indoors() and _shown
	_stands.clear()
	_get_up()
	view.ground = _ground()
	_look_in = 0.0
	if view.drawn or not view.placed:
		return
	if by_wall:
		_remark("wall")
	if RoomGuard.outside:
		_remark("wheeled_out", said()["remarks"])


func _ground() -> WalkArea:
	var room := _of_the_ward(ward.walk_area.bounds) if view.drawn else Rect2(-4, -4, 8, 8)
	var ground := WalkArea.new(room.intersection(ROUND_IT) if view.drawn else room, 0.2, 0.18)
	ground.add_blocker(BED)
	if view.drawn:
		ground.add_blocker(Rect2(-1.05, 0.52, 0.42, 0.4))
		for other: String in Ward.BEDS:
			if ward.bed(other) != bed:
				for rect in ward.bed(other).blockers():
					ground.add_blocker(_of_the_ward(rect))
	for id: String in _stands:
		var at := _stands[id] as Vector3
		ground.add_blocker(Rect2(at.x - 0.16, at.z - 0.16, 0.32, 0.32))
	return ground


## A piece of the ward's floor, in the bed's own places.
func _of_the_ward(rect: Rect2) -> Rect2:
	var back := global_transform.affine_inverse()
	var a := back * Vector3(rect.position.x, 0, rect.position.y)
	var b := back * Vector3(rect.end.x, 0, rect.end.y)
	return Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z))


# --- Who is at the bed ---------------------------------------------------------------------

## Everybody at this bed but its patient, by their names in the story.
func at_the_bed() -> Array[String]:
	var found: Array[String] = []
	for id: String in ward.people:
		if _is_at_it(ward.rig_for(id)):
			found.append(id)
	return found


func _is_at_it(rig: AvatarRig) -> bool:
	if rig == null or not rig.visible or bed == null or rig == bed.patient or ward.bed_of(rig) != null:
		return false
	if rig == relative and not _seat.is_empty():
		# On the player's own sofa, across the room.
		return true
	var far := _flat(rig.position, bed.position)
	if far > AT_IT:
		return false
	for other: String in Ward.BEDS:
		if ward.bed(other) != bed and _flat(rig.position, ward.bed(other).position) < far:
			return false
	return true


## Everybody has a place of their own: the one the story gave them, or in a
## real room the nearest to it that has nothing of the player's in it.
func _place_people() -> void:
	var here := at_the_bed()
	for id: String in _stands.keys():
		if id not in here:
			_stands.erase(id)
	var was := relative
	relative = null
	var taken: Array[Vector3] = [_you()]
	for id in here:
		var rig := ward.rig_for(id)
		if rig.sitting or (rig == was and not _seat.is_empty()):
			relative = rig
			continue
		if ward.is_walking(id):
			continue
		if not _stands.has(id):
			_stands[id] = _place_for(rig, taken)
			view.ground = _ground()
		var at := _stands[id] as Vector3
		taken.append(at)
		if _flat(rig.position, to_global(at)) > 0.03:
			_put_at(rig, to_global(at), false)
	if relative == null:
		_seat = []
		_on_seat = false


func _place_for(rig: AvatarRig, taken: Array[Vector3]) -> Vector3:
	return _place_at(to_local(rig.global_position), taken)


func _place_at(now: Vector3, taken: Array[Vector3]) -> Vector3:
	now.y = 0.0
	if view.drawn:
		return now
	var spots: Array = [now]
	var best := INF
	for which: String in PLACES:
		var far := _flat(now, PLACES[which][0])
		if far < best:
			best = far
			spots = PLACES[which]
	if best > 0.6:
		spots = [now] + spots
	return _spot(spots, taken)


## Somebody speaks who isn't at the bed, from the desk or the door: they come
## over while they talk, and go back when the doctor leaves.
func _fetch(id: String) -> void:
	var rig := ward.rig_for(id)
	if rig == null or not rig.visible or rig == ward.player or rig == bed.patient or not (view.drawn or view.placed) \
			or ward.is_walking(id) or _is_at_it(rig) or ward.bed_of(rig) != null or rig.sitting:
		return
	_fetched[id] = [rig.position, rig.rotation]
	var taken: Array[Vector3] = [_you()]
	for other: String in _stands:
		taken.append(_stands[other])
	_stands[id] = _spot(PLACES["foot"], taken)
	var there := to_global(_stands[id])
	var from: Variant = way_in()
	if from == null:
		# Across the ward, but only the last of the way.
		from = there + (rig.position - there).limit_length(COMES_FROM)
	rig.position = from
	ward.send_over(id, there)
	_look_in = 0.0


## Back on the chair by the bed, where the story sat them.
func _get_up() -> void:
	super()
	if relative != null and bed != null:
		relative.moving = 0.0
		relative.sitting = true
		_put_at(relative, bed.mark("chair"), true)


func _others() -> Array[Node]:
	var here: Array[Node] = []
	for id in at_the_bed():
		here.append(ward.rig_for(id))
	for rig: Variant in _drawn_too:
		if is_instance_valid(rig) and rig not in here:
			_draw_here(rig, false)
	_drawn_too = here.duplicate()
	return here


func _give_all_back() -> void:
	for rig: Variant in _drawn_too:
		if is_instance_valid(rig):
			_draw_here(rig, false)
	_drawn_too = []
	_give_back()


## Where somebody comes in from, or goes out by, on the player's floor. null
## on the ward itself, which has a door.
func way_in() -> Variant:
	return to_global(WAY_IN) if _shown and not view.drawn else null


# --- Sitting down with them -------------------------------------------------------------------

## The drawn doctor takes the stool, or gets up. Somebody in a real room has
## to find something real to sit on; if they're in a chair already, that
## counts.
func sit_down(yes: bool) -> void:
	if not view.drawn:
		if view.small or view.stays_put():
			_noticed()
		else:
			bar.say(str(said()["sit_on"]), 6.0)
		return
	seated = yes
	if yes:
		var at := Vector3(0.1, 0, 1.2) if _sitting() else Vector3(-0.12, 0, 0.98)
		_stool.position = at
		view.go_to(at, face_point())
		Sfx.play(screen, "tap", -10.0)
	_stool.visible = yes


func _can_sit() -> bool:
	return ward.is_talking() and body() != null and not ward.profile.has_flag("sat_with_" + patient_id())


func _tick_sitting(delta: float) -> void:
	if view.drawn:
		if seated and view.walking > 0.05 and not view.on_the_way():
			sit_down(false)
		var goal := STOOL if seated and _flat(view.feet(), _stool.position) < 0.1 else 0.0
		if view.sunk != goal:
			view.sunk = move_toward(view.sunk, goal, delta * SINKS)
			view.face(face_point())
	if ward.view != null and not _told.is_empty() and bar.saying() == _told:
		bar.say("")
		if _told == _then:
			_then_in = 1.0
		_told = ""
	if _then_in > 0.0 and ward.view == null:
		_then_in -= delta
		if _then_in <= 0.0:
			_tell(_then)
	if not _can_sit():
		_down_for = 0.0
		return
	var down := view.sunk > STOOL * 0.8
	if not view.drawn:
		var high := view.eyes().origin.y
		down = high < SITTING or high < view.tall * view.smaller() - DOWN_BY
		down = view.small or down and _flat(view.feet(), Vector3(CHEST.x, 0, 0)) < SIT_NEAR
	_down_for = _down_for + delta if down else 0.0
	if _down_for >= SIT_FOR:
		_noticed()


## They notice that the doctor has sat down. Once by every patient, and
## never the same way twice.
func _noticed() -> void:
	var id := patient_id()
	if id.is_empty() or ward.profile.has_flag("sat_with_" + id):
		return
	_down_for = 0.0
	var first := not ward.profile.has_flag("sat_with_somebody")
	ward.profile.set_flag("sat_with_" + id, true)
	var line := str((said()["sat"] as Dictionary).get(id, ""))
	if line.is_empty():
		line = _unsaid(said()["sat_any"])
	if not line.is_empty():
		_tell(line)
	var start := ward.story.runner.start_trust(id)
	if start >= 0:
		ward.profile.change_trust(id, TRUST, start)
		ward.talk_ui.refresh_card(ward.story.card_for(id, TRUST))
	var rig := ward.rig_for(id)
	if rig != null and not rig.at_rest:
		rig.set_head_gesture("nod")
	Sfx.play(screen, "chime", -14.0)
	if first and (body() == null or not body().at_rest):
		ward.profile.set_flag("sat_with_somebody", true)
		_then = str(said()["sat_why"])
		_then_in = 9.5


## Something about sitting down. It makes way for an examination.
func _tell(line: String) -> void:
	_told = line
	bar.say(line, 9.0)


func _unsaid(pool: Array) -> String:
	for index in pool.size():
		var flag := "round_any_%d" % index
		if not ward.profile.has_flag(flag):
			ward.profile.set_flag(flag, true)
			return str(pool[index])
	return ""


# --- Examining -----------------------------------------------------------------------------------

## Leaning the phone in over a place and holding it there examines it.
func _tick_lean(delta: float) -> void:
	_touching = maxf(0.0, _touching - delta)
	var exam := ward.view as ExamView
	if exam == null or exam.result_open():
		_touching = 0.0
		_leant.clear()
	if _touching > 0.0:
		var pulse := 1.0 + 0.12 * sin(_touching * 9.0)
		# Turned to the doctor, so that it is a ring from anywhere.
		var out := (view.eyes().origin - _touch_at).normalized()
		_touch.position = _touch_at + out * 0.03
		_touch.basis = Basis(Quaternion(Vector3.UP, out)) * Basis.from_scale(Vector3(pulse, 0.6, pulse))
		if _touch_with == "tube":
			_hold_the_tube(_touch_at)
	_touch.visible = _touching > 0.0 and _touch_with != "tube"
	_tube.visible = _touching > 0.0 and _touch_with == "tube"
	if exam == null or exam.result_open() or view.drawn:
		return
	var task := exam.task as ExamTask
	if task.phase != "examine":
		return
	if _shown_how != task and not ward.profile.has_flag("leant_in"):
		_shown_how = task
		bar.say(str(said()["lean"]), 8.0)
	var eyes := view.eyes()
	# What they look at, out of what is near enough to touch.
	var nearest := ""
	var least := LEAN_AT
	for entry in task.spots:
		var id := str(entry.get("id", ""))
		var point: Variant = exam.spot_point(id)
		if point == null or task.is_examined(id):
			continue
		var place := to_local(point as Vector3)
		var off := (-eyes.basis.z).angle_to(place - eyes.origin)
		if off < least and (view.leans_in(place, InsideCubicle.LEAN_SMALL) if view.small else view.away_from(place) < LEAN):
			least = off
			nearest = id
	var was := float(_leant.get(nearest, 0.0))
	_leant = {nearest: was + delta} if not nearest.is_empty() else {}
	if was + delta >= LEAN_FOR and not nearest.is_empty():
		_leant.clear()
		ward.profile.set_flag("leant_in", true)
		exam.examine(nearest)


## The doctor's hand (or the stethoscope) is on a place that was examined
## just now, however it was done.
func on_examined(id: String) -> void:
	var exam := ward.view as ExamView
	var point: Variant = exam.spot_point(id) if exam != null else null
	if point == null:
		return
	_touch_at = to_local(point as Vector3) + Vector3(0, 0.012, 0)
	_touching = TOUCHES
	_touch_with = "tube" if LISTENS.any(func(word: String) -> bool: return id.contains(word)) else "hand"
	if view.drawn:
		view.face(_touch_at)


# --- Who is next ----------------------------------------------------------------------------------

## The next one the story sends the doctor to is in a bed as well: that bed
## can come here, or the doctor walks there.
func offer_next(which: String) -> void:
	choosing_next = not which.is_empty()
	if not choosing_next:
		return
	if view.drawn:
		sit_down(false)
	var there := ward.bed(which)
	var who := ward.name_in(there)
	bar.choose(str(said()["next"]), [[which, who, there.label], ["walk", str(said()["walk"])]])


func _on_chosen(which: String) -> void:
	choosing_next = false
	bar.choose("", [])
	if which == "walk":
		ward.show_walking()
		return
	ward.come_to_bed(which)


# --- Every frame ---------------------------------------------------------------------------------

## True while the hospital has something for the doctor at this bed.
func _wanted() -> bool:
	return choosing_next and ward.round_free() or not ward.round_bed().is_empty()


func _show(yes: bool) -> void:
	if _shown == yes:
		return
	_shown = yes
	visible = yes
	screen.visible = yes
	_walls.visible = yes and view.indoors()
	view.aside = not yes
	# A cut either way: everybody has changed sides of the bed.
	view.blend = 1.0 if yes else 0.0
	_take_bed(yes)
	_hide_player(yes)
	_left_for = 0.0
	_look_in = 0.0
	if yes:
		_say_night()
	else:
		_hush(false)
		_pressed = false
		choosing_next = false
		sit_down(false) if view.drawn else null
		view.sunk = 0.0
		ward.talk_ui.elsewhere = false
		ward.talk_ui.brief = false
		ward.hud.toasts_wait = false
		ward.talk_ui.make_room(0.0, 0.0)
		if ward.view != null:
			ward.view.elsewhere = false
			ward.view.make_room(0.0)
			if ward.view is ExamView:
				(ward.view as ExamView).keep_clear = []
				(ward.view as ExamView).own_eyes = false
			_own_monitor(true)
		view.rest(ward.camera, ward.room_environment(), ward.room_sky())
		Speech.come_from(0.0, true)
	ward.hud.visible = true
	ward.settle_camera()


func tick(delta: float) -> void:
	var where := ward.round_bed()
	if not where.is_empty() and bed != null and where != bed.id:
		_come_to(where)
		_state = ""
		if view.drawn:
			view.stand(_you(), _at())
		_on_changed()
		_wheel_in()
	var wanted := _wanted()
	if wanted != _shown:
		_show(wanted)
	if not wanted:
		view.tick(delta)
		_left_for += delta
		if _left_for > KEEPS:
			ward.shut_round()
		return
	var posture := "%s %s %s" % [body(), _sitting(), _bare()]
	if posture != _state:
		var first := _state.is_empty()
		_state = posture
		_look_in = 0.0
		seated = false
		_stool.visible = false
		if view.drawn and not first and body() != null:
			view.go_to(_you(), _at())
		elif view.drawn and body() != null:
			view.stand(_you(), _at())
	view.walk(bar.pad.push + _keys(), delta)
	view.tick(delta)
	bar.tick(delta)
	keeper.tick(delta)
	_tick_roll(delta)
	_look_in -= delta
	if _look_in <= 0.0 and not roll.rolling():
		_look_in = LOOK_AGAIN
		_place_people()
		_mind_the_seat()
		_dim_for = _dim_for + LOOK_AGAIN if view.placed and not view.drawn and view.lamps.night() else 0.0
		if _dim_for > 4.0:
			_remark("dim")
		_mark_mine()
	_walk_to_the_seat(delta)
	ward.hud.visible = not waits()
	_hush(waits())
	if waits():
		return
	var lying := body() != null and body().lying
	stage.blanket.visible = lying and not _bare() and roll.way != "out"
	_folded.visible = not stage.blanket.visible and roll.way != "out"
	_chair.visible = view.drawn or (relative != null and _seat.is_empty())
	_chair.position = to_local(bed.mark("chair"))
	_chair.rotation.y = 0.0
	_tick_sitting(delta)
	_tick_lean(delta)
	_look_about()
	_turn_to_speaker(delta)
	var exam := ward.view.task as ExamTask if ward.view is ExamView else null
	stage.bring_monitor(exam != null and exam.has_vitals, delta)
	if exam != null and exam.has_vitals:
		var weak := exam.stability < 60.0
		stage.watch(exam.vitals, "BLEEDING" if exam.bleeding() else "WEAK" if weak else "STABLE", exam.bleeding() or weak, delta)


## At night the ward is dark. If the player's room isn't, that gets a word.
func _say_night() -> void:
	if ward.night and not view.drawn and view.placed and view.link.lux > DAYLIGHT:
		_remark("bright", said()["remarks"])


## While the floor is looked for, or something has stopped, nothing of the
## talk or the task is in the way.
func _hush(yes: bool) -> void:
	if _hushed == yes:
		if yes and ward.talk_ui.visible:
			ward.talk_ui.visible = false
		return
	if yes:
		_hushed = true
		ward.talk_ui.visible = false
	else:
		_hushed = false
		ward.talk_ui.visible = ward.is_talking()
	if ward.view != null:
		ward.view.visible = not yes


## Who talks looks at whom they talk to, which is mostly the doctor, and the
## doctor's eyes are wherever the phone is. The others look at whoever talks.
func _look_about() -> void:
	var eyes := to_global(view.eyes().origin)
	var speaker := _speaker()
	var rigs: Array = [body()]
	for id in at_the_bed():
		rigs.append(ward.rig_for(id))
	for rig: AvatarRig in rigs:
		if rig == null or rig.moving > 0.05:
			continue
		if rig != speaker:
			rig.look_at_point(_face_of(speaker) if speaker != null else eyes)
			continue
		var to := ward.rig_for(_listener) if _listener not in ["", "you"] else null
		rig.look_at_point(_face_of(to) if to != null and to.visible and to != rig else eyes)


func _face_of(rig: AvatarRig) -> Vector3:
	return to_global(face_point()) if rig == body() else rig.face_point()


## Whoever is speaking now and can be seen, or null.
func _speaker() -> AvatarRig:
	if _line.is_empty():
		return null
	var rig: Variant = _line.get("rig")
	return rig if is_instance_valid(rig) else null


func on_line(speaker: String, listener: String) -> void:
	_listener = listener
	_fetch(speaker)
	_turn_in = 0.35


## On the drawn ward the doctor turns to whoever speaks up out of sight, so
## that nobody has to be looked for with a finger.
func _turn_to_speaker(delta: float) -> void:
	if _turn_in <= 0.0:
		return
	_turn_in -= delta
	var rig := _speaker()
	if _turn_in > 0.0 or rig == null or not view.drawn or view.on_the_way() or _pressed:
		return
	if ward.is_walking(ward.speaking()):
		_turn_in = 0.4
	var there := _face_of(rig)
	var sight := Rect2(IN_SIGHT.position * screen.size, IN_SIGHT.size * screen.size)
	if ward.camera.is_position_behind(there) or not sight.has_point(ward.camera.unproject_position(there)):
		var eyes := view.eyes()
		var place := to_local(there)
		view.face(place + eyes.basis.x * eyes.origin.distance_to(place) * ASIDE)


## What is being said just now, by the talk or by the task's own screen.
func _hear() -> void:
	_line = {}
	var from: Dictionary
	var id := ""
	if ward.is_talking() and ward.talk_ui.is_open():
		from = ward.talk_ui.spoken_line()
		id = ward.speaking()
	elif ward.view != null and not ward.view.result_open():
		from = ward.view.spoken_line()
		id = str(from["who"])
	if from.is_empty() or str(from["text"]).is_empty() or id in ["", "you"]:
		return
	var rig := ward.rig_for(id)
	if rig == null or not rig.visible or (rig != body() and not _is_at_it(rig)):
		return
	_line = {"who": str(from["name"]) + ("   >" if bool(from.get("more", false)) else ""), "text": from["text"], "rig": rig, "letters": from["letters"]}


## The task's own flat monitor makes way for the one on its stand.
func _own_monitor(yes: bool) -> void:
	var exam := ward.view as ExamView
	if exam != null and exam.monitor != null:
		exam.monitor.visible = yes
		exam.monitor.beeping = yes


## Puts the ward's camera behind the doctor's eyes, then everything that
## hangs on a place in the view.
func hold(camera: FitCamera, _delta: float) -> void:
	if not _shown:
		return
	view.hold(camera, ward.room_environment(), ward.room_sky())
	var open := not waits() and view.blend >= 1.0
	var over := ward.view != null and ward.view.result_open()
	keeper.sunlight(RoomGuard.outside and not view.drawn)
	_hear()
	bar.pad.visible = view.drawn and open and not over
	bar.move.visible = not view.drawn and view.placed and open and not over
	bar.hush = ward.talk_ui.is_open()
	bar.leave.visible = not over and (keeper.card == null or not view.held)
	if not choosing_next or not open:
		bar.choose("", [])
	var left := bar.pad.size.x + UiKit.px(12) if bar.pad.visible else bar.move.least() + UiKit.px(12) if bar.move.visible else 0.0
	ward.talk_ui.elsewhere = open and not _line.is_empty()
	ward.talk_ui.brief = not view.drawn
	ward.hud.toasts_wait = not view.drawn and ward.is_talking()
	ward.talk_ui.make_room(UiKit.px(52), left)
	bar.over = ward.talk_ui.line_height()
	bar.to_touch = (ward.view as ExamView).waiting() if ward.view is ExamView else ([] as Array[Rect2])
	view.to_touch = bar.to_touch
	if ward.view != null:
		ward.view.elsewhere = open and not _line.is_empty()
		ward.view.make_room(left)
		bar.over = maxf(bar.over, ward.view.coach_height())
		_own_monitor(false)
		if ward.view is ExamView:
			(ward.view as ExamView).keep_clear = bar.touched()
			(ward.view as ExamView).own_eyes = not view.drawn
	var clear := bar.taken()
	if ward.hud.toast_showing():
		clear.append(ward.hud.toast_rect())
	if ward.talk_ui.is_open():
		clear.append_array(ward.talk_ui.taken())
	if ward.view != null:
		clear.append_array(ward.view.taken())
	clear.append_array(bar.faces(camera, heads()))
	var tag := ""
	if open and not over and _can_sit() and (view.drawn or _down_for <= 0.0):
		tag = str(said()["stand" if seated else "sit"])
	_point("sit", tag, camera, _sit_sign(), clear)
	_draw_line(open and not over, camera, clear, _delta)
	var who := _speaker()
	Speech.come_from(Sfx.ear(camera, _face_of(who)) if who != null else 0.0)


func _sit_sign() -> Vector3:
	return Vector3(0.45, 0.55, 0.75) if _sitting() else Vector3(-0.2, 0.55, 0.55)


# --- Touches --------------------------------------------------------------------------------------

func _on_dragged(by: Vector2) -> void:
	if _shown and not waits():
		view.turn(by, screen.size)


func tap(point: Vector2) -> void:
	if not view.drawn and view.placed and keeper.card == null and view.people.on_person(view.link, point / screen.size):
		bar.say(str(keeper.says(["notes", "person"])), 5.0)
		return
	if waits():
		keeper.start_here()
		return
	if ward.view != null and not ward.view.result_open():
		ward.view.heard += 1
		ward.view.world_tap(point)

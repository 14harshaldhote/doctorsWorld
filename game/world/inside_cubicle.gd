class_name InsideCubicle
extends Node3D
## Seeing the day's patients from the doctor's own eyes at life size
## (1.37.0). On a phone with a camera the bed stands on the player's own
## floor and every patient of the shift is brought to it; anywhere else the
## doctor stands in the cubicle itself. The medicine is the ward's, as ever:
## each thing done here is what the same button on the patient's card
## (PatientPanel) does, and the card itself is the chart at the foot of the
## bed.
##
##   the head      ask them something; they answer, or whoever came with them
##   the chest     lean in to listen (the examination)
##   the trolley   one thing for every test
##   the chart     notes, results, the lab's calls, and the plan
##
## The ward owns this, passes on touches, and lends its camera. Between two
## patients the bed stays where it is and the doctor picks who is next.
## Outdoors it is a health camp: a canopy, and the queue at the foot end.

## The bed, and the doctor's own strip beside it, have to be on clear floor.
const NEEDS: Array[Rect2] = [Rect2(-1.12, -0.4, 2.26, 0.8), Rect2(-0.6, 0.4, 1.5, 0.7)]
const YOU := Vector3(-0.1, 0, 0.84)
const CHEST := Vector3(-0.32, 0.95, 0)
const FACE := Vector3(-0.72, 0.95, 0)
const KIT := Rect2(-0.5, -0.3, 1.0, 0.6)
## Ways to have the trolley, best first: where it stands, how it is turned
## and where the doctor stands to reach it.
const LAYOUTS := [
	{"kit": Vector3(1.62, 0, 0.62), "turn": -1.2, "at": Vector3(0.95, 0, 0.92)},
	{"kit": Vector3(0.3, 0, 1.9), "turn": PI, "at": Vector3(0.3, 0, 1.14)},
	{"kit": Vector3(1.66, 0, -0.1), "turn": -PI / 2, "at": Vector3(1.0, 0, 0.82)},
]
## Where the monitor stands: behind the bed's head, or beside it when that
## is against a wall.
const MONITOR := Vector3(-1.32, 0, -0.5)
const MONITOR_BY_WALL := Vector3(-0.86, 0, -0.82)
const HEAD_END := -1.12
## Relatives sit down on something real of the player's this near the bed,
## and get up again when the player comes this close to it.
const SEAT_WITHIN := 2.8
const SEAT_IS_YOURS := 0.75
const SEAT_REST := 12.0
const WALKS := 0.85
## Where the chest of somebody on the floor is, in the bed's own places.
const ON_THE_FLOOR := Vector3(-0.3, 0, 0.12)
## Eyes as low as this are those of somebody who has knelt down.
const DOWN_THERE := 1.2
const RELATIVE_SPOTS := [Vector3(-0.5, 0, -0.78), Vector3(0.1, 0, -0.78), Vector3(-1.45, 0, 0.42), Vector3(0.6, 0, -0.78)]
const NURSE_SPOTS := [Vector3(0.82, 0, -0.8), Vector3(1.45, 0, -0.45), Vector3(0.35, 0, -0.8), Vector3(-1.4, 0, 0.75)]
## The queue at the camp, from the front.
const QUEUE := [Vector3(2.75, 0, -0.35), Vector3(3.35, 0, -0.3), Vector3(3.95, 0, -0.38)]
## The drawn cubicle's floor to walk on.
const CUBICLE := Rect2(-1.35, -1.8, 4.3, 3.05)
## Everything that is brought to the player's floor is drawn on this layer
## too, so that the rest of the hospital can be left out.
const LAYER := 18
## How near the doctor must be to touch the patient, and the trolley.
const AT_THE_BED := 1.3
const REACH := 1.15
## Leaning in to listen: how near the eyes come to the chest, how straight
## they look at it (radians), and how long it takes.
const LEAN := 0.8
const LEAN_AT := 0.42
const LEAN_FOR := 0.9
const LISTEN_FOR := 2.6
## Letters a second of a line, and how long it stays: this long, and this
## much more for every letter.
const LETTERS := 42.0
const STAYS := 3.0
const STAYS_MORE := 0.055
const MOST_LISTED := 4
## How far above the hips the blanket ends, for a grown-up.
const WAIST := 0.16
const LOOK_AGAIN := 0.7

var ward: Ward
var stage: CubicleSet
var view: InsideView
var bar: CubicleBar
var keeper: RoomKeeper
var screen: Control
## Who is in the bed, or null.
var patient: ShiftPatient
var relative: AvatarRig
var nurse: AvatarRig
var queue := {}
## Where the trolley and everybody stand now.
var places := {}
## True while the chart is open.
var reading := false
## True while the list of questions is up.
var asking := false
## Seconds left of listening to the chest, or 0.
var listening := 0.0

var _shown := false
var _offered := ""
var _after := ""
var _leant := 0.0
var _beat_in := 0.0
var _line := {}
var _seen := {}
var _walls: Node3D
var _tube: Node3D
var _look_in := 0.0
var _header := ""
## The patient's body while it lies in this bed, under this blanket.
var _lent: AvatarRig
## Where the relative sits or is on their way to: [where, the way they
## face], the way there, and seconds until they look for a seat again.
var _seat := []
var _way := PackedVector2Array()
var _seat_rest := 0.0
## Seconds the player's room has been nearly dark.
var _dim_for := 0.0
## True while the player kneels by somebody whose heart has stopped, and
## what of the ward is drawn on their floor meanwhile.
var kneeling := false
## Which cubicle's trolley the bed stands in for.
var _cubicle := 0
var _floored: Array = []
var _press_at := Vector2.ZERO
var _pressed := false


func _init(for_ward: Ward) -> void:
	name = "InsideCubicle"
	ward = for_ward


static func words() -> Dictionary:
	return InsideTheatre.data()["bedside"]


# --- In and out ------------------------------------------------------------------------

func open() -> void:
	ward.casualty.add_child(self)
	_to_cubicle(ward.seeing.cubicle if ward.seeing != null else 0)
	stage = CubicleSet.new()
	add_child(stage)
	nurse = AvatarRig.new(CastLooks.config("priya"))
	nurse.name = "Nurse"
	nurse.outfit = CastLooks.outfit("priya")
	nurse.mood = CastLooks.mood("priya")
	add_child(nurse)
	_tube = Node3D.new()
	_tube.name = "Stethoscope"
	add_child(_tube)
	_build_walls()
	StaticBatch.optimise(stage)
	screen = Control.new()
	screen.name = "BedsideScreen"
	screen.theme = UiKit.theme()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.fill(screen)
	ward.add_under_card(screen)
	view = InsideView.new()
	view.fit = FloorFit.new(NEEDS, _wishes())
	view.only = 1 << (LAYER - 1)
	view.fit.head = HEAD_END
	view.lamps.by_day = true
	add_child(view)
	view.changed.connect(_on_changed)
	bar = CubicleBar.new()
	screen.add_child(bar)
	bar.sign_pressed.connect(_on_sign)
	bar.take_pressed.connect(func() -> void: order(_offered))
	bar.chosen.connect(_on_chosen)
	bar.leave_pressed.connect(ward.leave_bedside)
	bar.other_pressed.connect(func() -> void: _act("close"))
	keeper = RoomKeeper.new(view, bar, screen, bar.ways)
	keeper.place = "bedside"
	add_child(keeper)
	_arrange(LAYOUTS[0])
	view.open(YOU, FACE)
	if view.held:
		keeper.ask_where()
	_bring(ward.seeing if ward.panel != null else null)


func shut() -> void:
	stand_up()
	Speech.come_from(0.0, true)
	keeper.sunlight(false)
	keeper.put_away()
	view.shut()
	view.rest(ward.camera, ward.room_environment(), ward.room_sky())
	_show(false)
	_stand_in_for(-1)
	_empty_bed()
	_give_back()
	if is_instance_valid(_walls):
		_walls.queue_free()
	screen.queue_free()
	get_parent().remove_child(self)
	queue_free()


## The bed stands where that cubicle's trolley does, turned so that the
## doctor is on the patient's right, as doctors are.
func _to_cubicle(index: int) -> void:
	var trolleys := ward.casualty.trolleys
	_cubicle = index
	_stand_in_for(index)
	position = trolleys[index].position
	rotation.y = trolleys[index].rotation.y - PI / 2.0


## The bed is there instead of that cubicle's own trolley (-1: of none).
func _stand_in_for(index: int) -> void:
	for one in ward.casualty.trolleys.size():
		ward.casualty.trolleys[one].visible = one != index


## What the usual shot leaves out so that it can see in: casualty's front
## wall, and a ceiling with its lights.
func _build_walls() -> void:
	_walls = LowPoly.joint(ward.casualty, "BedsideWalls", Vector3.ZERO)
	var room := CasualtyRoom.ROOM
	var middle := room.get_center().x
	var front := room.end.y + 0.1
	LowPoly.put(_walls, LowPoly.box(Vector3(room.size.x + 0.4, 3.2, 0.12), CasualtyRoom.WALL), Vector3(middle, 1.6, front))
	LowPoly.put(_walls, LowPoly.box(Vector3(room.size.x + 0.4, 0.16, 0.16), CasualtyRoom.TEAL), Vector3(middle, 0.08, front - 0.01))
	LowPoly.put(_walls, LowPoly.box(Vector3(room.size.x + 0.4, 0.05, 0.13), CasualtyRoom.TEAL.lightened(0.4)), Vector3(middle, 1.15, front - 0.01))
	for index in 4:
		var board := Vector3(-4.8 + index * 3.2, 1.85, front - 0.075)
		LowPoly.put(_walls, LowPoly.box(Vector3(0.9, 0.62, 0.02), Color("#FFFDF5")), board)
		LowPoly.put(_walls, LowPoly.box(Vector3(0.9, 0.14, 0.024), [Color("#D9593D"), Color("#2C8C90"), Color("#E9B23B"), Color("#5B7FB5")][index]),
			board + Vector3(0, 0.24, 0))
	LowPoly.put(_walls, LowPoly.box(Vector3(room.size.x + 0.4, 0.08, room.size.y + 0.4), Color("#EEF3F2")), Vector3(middle, 3.24, room.get_center().y))
	for x: float in [-5.4, -1.8, 1.8, 5.4]:
		for z: float in [-2.3, 1.6]:
			var panel := LowPoly.box(Vector3(1.1, 0.02, 0.5), Color("#FFFDF2"))
			panel.material_override = LowPoly.glow(Color("#FFFDF2"), 1.0)
			LowPoly.put(_walls, panel, Vector3(x, 3.19, z))
	for mesh in _walls.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	StaticBatch.optimise(_walls)


# --- Everybody's places ------------------------------------------------------------------

static func _wishes() -> Array:
	var out := []
	for layout: Dictionary in LAYOUTS:
		out.append([InsidePlaces._round(layout["kit"], layout["turn"], KIT)])
	return out


func _on_changed() -> void:
	_arrange(LAYOUTS[0] if view.drawn else LAYOUTS[view.fit.wish])


func _arrange(layout: Dictionary) -> void:
	for part: String in layout:
		places[part] = layout[part]
	stage.kit.position = places["kit"]
	stage.kit.rotation.y = places["turn"]
	stage.canopy.visible = RoomGuard.outside and not view.drawn
	var by_wall := view.fit.by_wall and not view.drawn
	places["monitor"] = MONITOR_BY_WALL if by_wall else MONITOR
	stage.stand_monitor(places["monitor"])
	var taken: Array[Vector3] = [places["kit"], YOU, places["monitor"]]
	places["relative"] = _spot(RELATIVE_SPOTS, taken)
	taken.append(places["relative"])
	places["nurse"] = _spot(NURSE_SPOTS, taken)
	_stand(nurse, places["nurse"], CHEST)
	_get_up()
	view.ground = _ground()
	_look_in = 0.0
	if by_wall:
		_remark("wall")


func _spot(spots: Array, taken: Array[Vector3]) -> Vector3:
	return spots[0] if view.drawn else InsidePlaces.best_of(spots, view.room, view.floor_plan(), taken)


func _stand(rig: AvatarRig, at: Vector3, facing: Vector3) -> void:
	if rig == null:
		return
	rig.position = at
	rig.moving = 0.0
	rig.rotation.y = atan2(facing.x - at.x, facing.z - at.z)


# --- A seat for the relatives ------------------------------------------------------------

## Back to standing by the bed.
func _get_up() -> void:
	_seat = []
	_way.clear()
	if relative != null:
		relative.sitting = false
		_stand(relative, places["relative"], CHEST)


## The nearest real seat, in the bed's own places: [where, the way they
## face], or nothing.
func _seat_near() -> Array:
	if view.drawn or not view.placed or view.raised > 0.2:
		return []
	var plan := view.floor_plan()
	var back := plan.affine_inverse()
	var taken: Array[Rect2] = [Rect2(-1.2, -0.45, 2.4, 1.6), InsidePlaces._round(places["kit"], places["turn"], KIT).grow(0.1)]
	for seat: Array in RoomMap.seats(view.link, view.anchor.y, plan * Vector2(CHEST.x, CHEST.z), SEAT_WITHIN):
		var there := seat[0] as Vector3
		var on := back * Vector2(there.x, there.z)
		if taken.any(func(rect: Rect2) -> bool: return rect.has_point(on)) or _too_near(on):
			continue
		var way := back.basis_xform(seat[1])
		return [Vector3(on.x, there.y - view.anchor.y + view.raised, on.y), Vector3(way.x, 0, way.y)]
	return []


## A seat is the player's own before it is a relative's.
func _too_near(seat: Vector2) -> bool:
	var mine := view.feet()
	return seat.distance_to(Vector2(mine.x, mine.z)) < SEAT_IS_YOURS


## Now and then: whoever came along finds the sofa, and gives it back when
## its owner wants it.
func _mind_the_seat() -> void:
	if relative == null:
		return
	if not _seat.is_empty():
		var on := _seat[0] as Vector3
		if _too_near(Vector2(on.x, on.z)):
			_get_up()
			_remark("yours")
			_seat_rest = SEAT_REST
		return
	if _seat_rest > 0.0:
		return
	_seat = _seat_near()
	if _seat.is_empty():
		return
	var to := _seat[0] as Vector3
	var front := to + (_seat[1] as Vector3) * 0.42
	var floor_to_walk := WalkArea.new(Rect2(-4, -4, 8, 8), 0.16, 0.2)
	floor_to_walk.add_blocker(Rect2(-1.12, -0.38, 2.24, 0.76))
	floor_to_walk.add_blocker(InsidePlaces._round(places["kit"], places["turn"], KIT))
	_way = floor_to_walk.find_path(Vector2(relative.position.x, relative.position.z), Vector2(front.x, front.z))
	_way.append(Vector2(front.x, front.z))


func _walk_to_the_seat(delta: float) -> void:
	_seat_rest -= delta
	if relative == null or _seat.is_empty() or relative.sitting:
		return
	if not _way.is_empty():
		var here := Vector2(relative.position.x, relative.position.z)
		var gap := _way[0] - here
		if gap.length() < 0.03:
			_way.remove_at(0)
		else:
			var step := gap.limit_length(delta * WALKS)
			relative.position += Vector3(step.x, 0, step.y)
			relative.rotation.y = lerp_angle(relative.rotation.y, atan2(gap.x, gap.y), minf(1.0, delta * 7.0))
			relative.moving = move_toward(relative.moving, 0.8, delta * 4.0)
		return
	var on := _seat[0] as Vector3
	var way := _seat[1] as Vector3
	relative.moving = 0.0
	relative.sitting = true
	# Short legs hang off a sofa.
	relative.position = Vector3(on.x, on.y - CasualtyRoom.SEAT_HIGH * relative.scale.y, on.z)
	relative.rotation.y = atan2(way.x, way.z)
	_remark("sofa")


## Something seen in the player's own room, each remark once in a career.
func _remark(kind: String) -> void:
	var pool := words()["remarks"][kind] as Array
	for index in pool.size():
		var flag := "bedside_%s_%d" % [kind, index]
		if not ward.profile.has_flag(flag):
			ward.profile.set_flag(flag, true)
			var who := str(patient.company.get("first", "")) if patient != null else ""
			bar.say(str(pool[index]).replace("%s", who), 6.0)
			return


func _ground() -> WalkArea:
	var ground := WalkArea.new(CUBICLE, 0.2, 0.18)
	ground.add_blocker(Rect2(-1.06, -0.36, 2.16, 0.72))
	ground.add_blocker(Rect2(places["monitor"].x - 0.23, places["monitor"].z - 0.22, 0.45, 0.45))
	ground.add_blocker(InsidePlaces._round(places["kit"], places["turn"], KIT).grow(-0.03))
	for who: String in ["nurse", "relative"]:
		var at := places[who] as Vector3
		ground.add_blocker(Rect2(at.x - 0.16, at.z - 0.16, 0.32, 0.32))
	return ground


# --- Who is in the bed -------------------------------------------------------------------

## The next patient is in the bed, or nobody is (null).
func _bring(who: ShiftPatient) -> void:
	_empty_bed()
	patient = who
	reading = false
	asking = false
	listening = 0.0
	_after = ""
	_line = {}
	_seen = {}
	if patient == null:
		_sync_card()
		return
	if view.drawn:
		var from := ward.casualty.trolleys.find(ward.casualty.trolleys[patient.cubicle])
		_to_cubicle(from)
		view.stand(YOU, FACE)
	else:
		_to_cubicle(patient.cubicle)
	for test: String in patient.results:
		_seen[test] = true
	relative = CasualtyRoom.company_of(patient)
	if relative != null:
		relative.mood = AvatarConfig.Mood.WORRIED
		add_child(relative)
		_get_up()
	if patient.alert_open():
		read(true)
	else:
		_sync_card()
	_look_in = 0.0


## True while somebody is in the bed, even one the doctor has left for now.
func _somebody_lies_here() -> bool:
	return patient != null or ward.casualty.trolleys.any(func(one: WardBed) -> bool:
		return one.position.is_equal_approx(position) and one.patient != null)


func _empty_bed() -> void:
	if relative != null:
		relative.queue_free()
		relative = null


func body() -> AvatarRig:
	return ward.casualty.rig_of(patient) if patient != null else null


## Whoever answers the questions: the patient, or the one who came along.
func mouth() -> AvatarRig:
	return body() if patient == null or patient.speaker == "self" or relative == null else relative


## A part of the patient's body in the bed's own places.
func _part(joint: String, usual: Vector3) -> Vector3:
	var rig := body()
	var there := rig.joint(joint) if rig != null and rig.lying else null
	return to_local(there.global_position) if there != null else usual


func face_point() -> Vector3:
	return _part("Head", FACE) + Vector3(-0.06, 0.06, 0)


func chest_point() -> Vector3:
	var torso := _part("Torso", CHEST + Vector3(0.3, 0, 0))
	return Vector3(torso.x - 0.34, WardBed.MATTRESS_TOP + 0.27, torso.z)


## Puts everything of the bedside on its own layer, so that only it is
## drawn on the player's floor. Now and then: people change their clothes.
func _mark_mine() -> void:
	var mine: Array[Node] = [self]
	if body() != null and body() != _lent:
		_give_back()
		_lent = body()
	if is_instance_valid(_lent):
		mine.append(_lent)
		_tuck_in(_lent, _lent.lying)
	for root in mine:
		_draw_here(root, true)
	# The ward's own lights shine here as well.
	for light in ward.get_children():
		if light is Light3D:
			(light as Light3D).layers |= 1 << (LAYER - 1)


## The blanket comes up to the patient's waist, whatever their size, and
## nothing is drawn under it: shoes and long shirts would come through.
func _tuck_in(rig: AvatarRig, yes: bool) -> void:
	var hips := rig.joint("Hips")
	if hips == null:
		return
	for part in hips.get_children():
		if part is Node3D and part != rig.joint("Torso"):
			(part as Node3D).visible = not yes
	var edge := to_local(hips.global_position).x - WAIST * hips.global_basis.get_scale().y
	# So are the arms, as far as they reach down there: elbows, knuckles and
	# watches are thicker than a blanket.
	for side: String in ["L", "R"]:
		var elbow := rig.joint("Elbow" + side)
		if elbow == null:
			continue
		var hand := to_local(elbow.global_transform * Vector3(0, -0.31, 0)).x
		var over := not yes or hand < edge
		for part in elbow.get_children():
			if part is Node3D:
				(part as Node3D).visible = over or ((part as Node3D).position.y > -0.2 and to_local(elbow.global_position).x < edge - 0.12)
	if yes:
		stage.pull_up(edge)


## The one before goes back to being the ward's: the bed has moved on.
func _give_back() -> void:
	if is_instance_valid(_lent):
		_tuck_in(_lent, false)
		_draw_here(_lent, false)
	_lent = null


# --- Somebody on the floor ------------------------------------------------------------------

## Somebody's heart has stopped. In a real room they lie on the player's own
## floor, where the bed was, or on the bed if they never left it; the player
## kneels, and what they do is CprView's, as ever. False where there is no
## real floor: then it's the usual shot.
func kneel(spot: CprSpot, doll: Ragdoll, watcher: AvatarRig) -> bool:
	if view.drawn or not view.placed:
		return false
	_shown = false
	_floored = [doll.rig, spot] if doll != null and doll.rig != null else [spot]
	if watcher != null:
		_floored.append(watcher)
	var on_bed := doll != null and doll.chest_point().y > ward.casualty.floor_y() + 0.5
	if on_bed:
		_to_cubicle(maxi(0, ward.code_patient.cubicle))
		spot.kneel_by(doll, global_basis.z)
	else:
		# The bed's own places turn to where they lie, the head where a head
		# always is, so that they lie where the bed stood.
		var along := doll.lying_along() if doll != null else Vector3.LEFT
		global_basis = Basis(-along, Vector3.UP, (-along).cross(Vector3.UP))
		var chest := spot.global_position
		var at := chest - global_basis * ON_THE_FLOOR
		global_position = Vector3(at.x, ward.casualty.floor_y(), at.z)
		spot.kneel_by(doll, global_basis.z) if doll != null else spot.place_at(chest, global_basis.z)
	if watcher != null:
		# Whoever won't leave stands where a relative would, on clear floor.
		var stand := to_global(places["relative"])
		watcher.global_position = Vector3(stand.x, ward.casualty.floor_y(), stand.z)
		watcher.look_at_from_position(watcher.global_position, Vector3(spot.global_position.x, watcher.global_position.y, spot.global_position.z), Vector3.UP, true)
	kneeling = true
	visible = true
	screen.visible = true
	stage.visible = on_bed
	stage.blanket.visible = false
	nurse.look_at_point(spot.global_position)
	view.aside = false
	view.guard.kneeling = true
	bar.who([])
	bar.choose("", [])
	bar.offer("", ward.camera, Vector3.ZERO, [])
	for part: Control in [bar.pad, bar.move, bar.picture]:
		part.visible = false
	bar.speak("", "", 0, Vector2.ZERO, [], 0.0)
	for which: String in bar.signs:
		bar.button(which).visible = false
	bar.say(str(words()["push" if on_bed else "kneel"]), 7.0)
	# Over what CprView shows, so that a stop is never behind it.
	screen.get_parent().move_child(screen, ward.view.get_index())
	_look_in = 0.0
	return true


## It is over, either way: the bed comes back.
func stand_up() -> void:
	if not kneeling:
		return
	kneeling = false
	view.guard.kneeling = false
	view.aside = true
	if not view.drawn:
		view.blend = 0.0
	view.rest(ward.camera, ward.room_environment(), ward.room_sky())
	ward.cpr_spot.arms_from(ward.cpr_spot.usual_eyes())
	if ward.view != null:
		ward.view.visible = true
	for one in _floored:
		if is_instance_valid(one):
			_draw_here(one, false)
	_floored = []
	stage.visible = true
	bar.ways.visible = true
	bar.over = 0.0
	visible = false
	screen.visible = false
	screen.get_parent().move_child(screen, ward.hud.get_index())
	keeper.put_away()
	_to_cubicle(0)
	_stand_in_for(-1)


func _tick_kneeling(delta: float) -> void:
	view.tick(delta)
	if view.drawn:
		# They would rather have the picture: the usual shot goes on with it.
		stand_up()
		return
	bar.tick(delta)
	keeper.tick(delta)
	bar.ways.visible = false
	if view.eyes().origin.y < DOWN_THERE and bar.saying() == str(words()["kneel"]):
		bar.say("")
	if ward.view != null:
		ward.view.visible = not waits()
		bar.over = (ward.view as TrainingView).coach_height()
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOK_AGAIN
		_mark_mine()
		for one in _floored:
			if is_instance_valid(one):
				_draw_here(one, true)


## Draws something of the ward's on the player's own floor too, or not.
static func _draw_here(root: Node, yes: bool) -> void:
	for node in root.find_children("*", "VisualInstance3D", true, false):
		var one := node as VisualInstance3D
		if yes and one.layers != 1 << (FloorPlan.LAYER - 1):
			one.layers |= 1 << (LAYER - 1)
		elif not yes:
			one.layers &= ~(1 << (LAYER - 1))


# --- The camp's queue ----------------------------------------------------------------------

## Outdoors whoever is waiting stands in line at the foot of the bed, as
## far as the ground there is clear.
func _mind_the_queue() -> void:
	var wanted := []
	if RoomGuard.outside and not view.drawn and view.placed:
		for one: ShiftPatient in ward.shift.waiting():
			if wanted.size() < QUEUE.size() and InsidePlaces.trouble(QUEUE[wanted.size()], view.room, view.floor_plan()) < 1.2:
				wanted.append(one)
	for id: int in queue.keys():
		if not wanted.any(func(one: ShiftPatient) -> bool: return one.id == id):
			(queue[id]["rig"] as Node3D).queue_free()
			queue.erase(id)
	for index in wanted.size():
		var one := wanted[index] as ShiftPatient
		if not queue.has(one.id):
			var rig := CasualtyRoom.body_for(one)
			add_child(rig)
			queue[one.id] = {"rig": rig, "patient": one}
			_stand(rig, QUEUE[index] + Vector3(0.5, 0, 0), FACE)
			_look_in = 0.0
		queue[one.id]["to"] = QUEUE[index]


func _walk_the_queue(delta: float) -> void:
	for id: int in queue:
		var rig := queue[id]["rig"] as AvatarRig
		var to := queue[id]["to"] as Vector3
		var left := Vector2(to.x - rig.position.x, to.z - rig.position.z)
		rig.moving = move_toward(rig.moving, 1.0 if left.length() > 0.05 else 0.0, delta * 5.0)
		if left.length() > 0.02:
			var step := left.limit_length(delta * 0.9)
			rig.position += Vector3(step.x, 0, step.y)


# --- What the doctor does --------------------------------------------------------------------

func _act(kind: String, value: String = "") -> void:
	if ward.panel != null:
		ward.panel.acted.emit(kind, value)


func near_the_bed() -> bool:
	var here := view.feet()
	return Vector2(CHEST.x - here.x, CHEST.z - here.z).length() <= AT_THE_BED


func reaches(test: String) -> bool:
	var there := stage.item_point(test)
	var here := view.feet()
	return Vector2(there.x - here.x, there.z - here.z).length() <= REACH


## Opens the list of questions.
func ask() -> void:
	if patient == null or patient.decided():
		return
	read(false)
	asking = true
	if view.drawn:
		view.go_to(YOU, face_point())


## The next thing said, beside whoever says it (or, with nobody, where it is
## seen: a finding at the chest).
func say(who: String, text: String, rig: AvatarRig) -> void:
	_line = {"who": who, "text": text, "rig": rig, "letters": 0.0, "left": STAYS + text.length() * STAYS_MORE}


func _question(which: String) -> void:
	asking = false
	if patient == null or patient.asked.has(which):
		return
	var answer := str((patient.condition.get("answers", {}) as Dictionary).get(which, ""))
	_act("ask", which)
	if patient == null:
		return
	var who := patient.called()
	if patient.speaker != "self" and not patient.company.is_empty():
		who = "%s, %s %s" % [str(patient.company.get("first", "")), patient.their(), str(patient.company.get("relation", ""))]
	say(who, answer, mouth())


## Starts listening to the chest, once the doctor is beside it.
func listen() -> void:
	if patient == null or patient.examined or patient.decided() or listening > 0.0:
		return
	read(false)
	asking = false
	if not near_the_bed():
		if view.drawn:
			_after = "listen"
			view.go_to(YOU, chest_point())
		else:
			bar.say(str(words()["nearer"]), 3.0)
		return
	if view.drawn:
		view.face(chest_point())
	listening = LISTEN_FOR
	_beat_in = 0.0
	bar.say(str(words()["listening"]), LISTEN_FOR)


func _tick_listening(delta: float) -> void:
	if listening <= 0.0:
		_tube.visible = false
		return
	listening -= delta
	_beat_in -= delta
	if _beat_in <= 0.0:
		_beat_in = 60.0 / clampf(float(patient.vitals.get("pulse", 80)), 40.0, 180.0)
		Sfx.play(screen, "heartbeat", -4.0)
	_hold_the_tube()
	if listening > 0.0:
		return
	_tube.visible = false
	_act("exam")
	if patient != null:
		say(str(words()["found"]), str(patient.condition.get("exam", "")), null)


## The stethoscope, from the doctor's ears to the chest.
func _hold_the_tube() -> void:
	if _tube.get_child_count() == 0:
		var disc := LowPoly.joint(_tube, "Disc", Vector3.ZERO)
		LowPoly.put(disc, LowPoly.cylinder(0.024, 0.027, 0.014, 14, LabStation.STEEL), Vector3(0, 0.007, 0))
		LowPoly.put(disc, LowPoly.cylinder(0.011, 0.014, 0.024, 10, LabStation.STEEL_DARK), Vector3(0, 0.024, 0))
		for part in 6:
			var piece := LowPoly.cylinder(0.006, 0.006, 1.0, 6, Color("#27343A"))
			piece.name = "Tube%d" % part
			_tube.add_child(piece)
		_mark_mine()
	_tube.visible = true
	var from := chest_point()
	(_tube.get_node("Disc") as Node3D).position = from
	var eyes := view.eyes()
	var to := eyes.origin + eyes.basis * Vector3(0.05, -0.2, -0.1)
	var last := from + Vector3(0, 0.034, 0)
	for part in 6:
		var share := float(part + 1) / 6.0
		var next := from.lerp(to, share) + Vector3(0, 0.12 * sin(share * PI), 0)
		var piece := _tube.get_node("Tube%d" % part) as Node3D
		var way := next - last
		piece.transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())) * Basis.from_scale(Vector3(1, way.length(), 1)), last + way / 2.0)
		last = next


## Sends a test: the thing for it is on the trolley.
func order(test: String) -> void:
	if patient == null or test.is_empty() or patient.decided() or patient.ordered.has(test):
		return
	if not reaches(test):
		if view.drawn:
			_after = "order " + test
			view.go_to(places["at"], stage.item_point(test))
		else:
			bar.say(str(words()["reach"]), 3.0)
		return
	Sfx.play(screen, "tap", -8.0)
	_act("order", test)
	if patient == null or not patient.ordered.has(test):
		return
	nurse.set_head_gesture("nod")
	var at := int(patient.ordered[test])
	if not patient.results.has(test):
		bar.say(str(words()["sent"]) % [_name_of(test), "%02d:%02d" % [(at / 60) % 24, at % 60]], 4.0)


static func _name_of(test: String) -> String:
	return str(Conditions.TESTS[test]["name"])


## Opens the chart, or puts it back.
func read(open_it: bool) -> void:
	reading = open_it and ward.panel != null
	if reading:
		asking = false
	_sync_card()


func _sync_card() -> void:
	if ward.panel != null:
		ward.show_card(reading)


## The doctor picks somebody: the next one, or a question.
func _on_chosen(which: String) -> void:
	if which in ShiftPatient.QUESTIONS:
		_question(which)
	elif which == "enough":
		asking = false
	elif which.is_valid_int():
		ward.see_at_bedside(ward.shift.by_id(int(which)))


## Who can be seen now: somebody whose results are in, whoever is waiting,
## and the others already in a cubicle.
func who_is_next() -> Array:
	var first := []
	var waiting := []
	var rest := []
	for one: ShiftPatient in ward.shift.board():
		if one.decided() or not one.is_here():
			continue
		var colour: Color = PatientPanel.TRIAGE_COLOURS.get(one.triage(), UiKit.MINT)
		var entry := [str(one.id), one.full_name(), "", colour]
		if one.state == "waiting":
			entry[2] = str(words()["waiting"]) % one.waited(ward.profile.minutes)
			waiting.append(entry)
		elif one.unread > 0 or one.alert_open():
			entry[2] = str(words()["news"])
			first.append(entry)
		else:
			entry[2] = str(words()["seen"]) % (one.cubicle + 1)
			rest.append(entry)
	return (first + waiting + rest).slice(0, MOST_LISTED)


# --- Touches ----------------------------------------------------------------------------------

## True while the hospital waits for the player.
func waits() -> bool:
	return (_shown or kneeling) and keeper.waits()


## True while the doctor's own eyes have the screen.
func showing() -> bool:
	return _shown


func input(event: InputEvent) -> bool:
	if not _shown:
		return false
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_press_at = button.position
			_pressed = true
		else:
			_pressed = false
			if button.position.distance_to(_press_at) < 24.0:
				tap(button.position)
		return true
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _pressed and not waits():
			view.turn(motion.relative, screen.size)
		return true
	return false


func tap(point: Vector2) -> void:
	if not view.drawn and view.placed and keeper.card == null and view.people.on_person(view.link, point / screen.size):
		bar.say(str(keeper.says(["notes", "person"])), 5.0)
		return
	if waits():
		if keeper.card == null and view.put_down():
			Sfx.play(screen, "thud", -10.0)
		return
	var points := {}
	for id: int in queue:
		points["queue %d" % id] = (queue[id]["rig"] as AvatarRig).face_point()
	if patient != null:
		points["ask"] = to_global(face_point())
		points["listen"] = to_global(chest_point())
		points["notes"] = to_global(CubicleSet.CHART)
		for test: String in CubicleSet.ITEMS:
			points[test] = to_global(stage.item_point(test))
	var hit := LabStation.nearest_on_screen(ward.camera, point, points, UiKit.px(38))
	match hit:
		"":
			return
		"ask", "listen", "notes":
			_on_sign(hit)
		_:
			if hit.begins_with("queue "):
				_on_chosen(hit.trim_prefix("queue "))
			else:
				order(hit)


func _on_sign(which: String) -> void:
	match which:
		"ask":
			ask()
		"listen":
			listen()
		"notes":
			read(true)
		"kit":
			read(false)
			if view.drawn:
				view.go_to(places["at"], stage.item_point("urine"))
			else:
				bar.say(str(InsideTheatre.data()["hints"]["walk"]), 3.0)


# --- Every frame ---------------------------------------------------------------------------------

## The ward's own scenes come first: a code blue, a talk, a faint.
func _wanted() -> bool:
	return ward.place == "casualty" and ward.bedside_free()


func _show(yes: bool) -> void:
	if _shown == yes:
		return
	_shown = yes
	visible = yes
	screen.visible = yes
	if is_instance_valid(_walls):
		_walls.visible = yes and view.drawn
	view.aside = not yes
	if not yes and not view.drawn:
		# Casualty isn't drawn on the player's floor: a cut, not a flight
		# through an empty room.
		view.blend = 0.0
	_stand_in_for(_cubicle if yes else -1)
	_hide_player(yes)
	if yes:
		_look_in = 0.0
	else:
		_give_back()
	ward.hud.visible = true
	ward.hud.set_talking(yes or ward.mode not in ["walk", "approach"])
	if not yes:
		_pressed = false
		asking = false
	_sync_card()


## The doctor doesn't see themselves from outside.
func _hide_player(yes: bool) -> void:
	for node in ward.player.find_children("*", "VisualInstance3D", true, false):
		(node as VisualInstance3D).layers = 0 if yes else 1


func tick(delta: float) -> void:
	if kneeling:
		_tick_kneeling(delta)
		return
	var now := ward.seeing if ward.panel != null else null
	if now != patient:
		_bring(now)
	var wanted := _wanted()
	if wanted != _shown:
		_show(wanted)
		if not wanted:
			view.rest(ward.camera, ward.room_environment(), ward.room_sky())
	if not wanted:
		view.tick(delta)
		return
	_walls.visible = view.drawn
	view.walk(bar.pad.push + _keys(), delta)
	view.tick(delta)
	bar.tick(delta)
	keeper.tick(delta)
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOK_AGAIN
		_mind_the_queue()
		_mind_the_seat()
		_dim_for = _dim_for + LOOK_AGAIN if view.placed and not view.drawn and view.lamps.night() else 0.0
		if _dim_for > 4.0:
			_remark("dim")
		_mark_mine()
	_walk_the_queue(delta)
	_walk_to_the_seat(delta)
	ward.hud.visible = not waits()
	if waits():
		return
	stage.blanket.visible = _somebody_lies_here()
	if not _after.is_empty() and not view.on_the_way():
		var what := _after
		_after = ""
		if what == "listen":
			listen()
		elif what.begins_with("order "):
			order(what.trim_prefix("order "))
	if patient != null:
		_tick_lean(delta)
	if patient != null:
		_tick_listening(delta)
	if patient != null:
		_tick_results()
	_tick_line(delta)
	_look_about()
	stage.show_sent(patient.ordered.keys() if patient != null else [])
	stage.watch(_vitals(), patient.triage().to_upper() if patient != null else "", patient != null and patient.triage() == "red", delta)


func _vitals() -> Vitals:
	if patient == null:
		return null
	var shown := Vitals.new()
	shown.hr = int(patient.vitals.get("pulse", 80))
	shown.systolic = int(patient.vitals.get("bp", 120))
	shown.diastolic = int(patient.vitals.get("dia", 78))
	shown.spo2 = int(patient.vitals.get("spo2", 98))
	shown.rr = int(patient.vitals.get("breaths", 16))
	return shown


## Leaning the phone in over the chest and holding it there is listening.
func _tick_lean(delta: float) -> void:
	if view.drawn or patient.examined or listening > 0.0 or reading or asking:
		_leant = 0.0
		return
	var eyes := view.eyes()
	var chest := chest_point()
	var there := eyes.origin.distance_to(chest) < LEAN and (-eyes.basis.z).angle_to(chest - eyes.origin) < LEAN_AT
	_leant = _leant + delta if there else 0.0
	if _leant >= LEAN_FOR:
		_leant = 0.0
		listen()


## A result that has come back is read out, and the lab's own call opens
## the chart.
func _tick_results() -> void:
	if patient.alert_open() and not reading and not _seen.has("lab"):
		_seen["lab"] = true
		Sfx.play(screen, "ring", -8.0)
		read(true)
	for test: String in patient.results:
		if _seen.has(test):
			continue
		_seen[test] = true
		if not reading:
			Sfx.play(screen, "chime", -10.0)
			bar.say(str(words()["result"]) % [_name_of(test), str(patient.results[test])], STAYS + 4.0)


func _tick_line(delta: float) -> void:
	if _line.is_empty():
		return
	var long := str(_line["text"]).length()
	if float(_line["letters"]) < long:
		_line["letters"] = minf(long, float(_line["letters"]) + LETTERS * delta)
	else:
		_line["left"] = float(_line["left"]) - delta
		if float(_line["left"]) <= 0.0:
			_line = {}


## People look at the doctor when they come near, and at the bed when not.
func _look_about() -> void:
	var eyes := to_global(view.eyes().origin)
	var chest := to_global(CHEST)
	for rig: AvatarRig in [nurse, relative]:
		if rig != null:
			rig.look_at_point(eyes if rig.global_position.distance_to(Vector3(eyes.x, rig.global_position.y, eyes.z)) < 1.7
				or (not _line.is_empty() and _line["rig"] == rig) else chest)
	if body() != null:
		body().look_at_point(eyes)


func _keys() -> Vector2:
	if waits() or reading:
		return Vector2.ZERO
	return InsideTheatre.keys_pushed()


## Puts the ward's camera behind the doctor's eyes, then everything that
## hangs on a place in the view.
func hold(camera: FitCamera, delta: float) -> void:
	if not _shown and view.blend <= 0.0:
		return
	view.hold(camera, ward.room_environment(), ward.room_sky())
	if kneeling:
		keeper.sunlight(RoomGuard.outside)
		ward.cpr_spot.arms_from(ward.cpr_spot.global_transform.affine_inverse() * global_transform * view.eyes())
	if not _shown:
		return
	var open := not waits() and view.blend >= 1.0
	keeper.sunlight(RoomGuard.outside and not view.drawn)
	bar.pad.visible = view.drawn and open and not reading
	bar.move.visible = not view.drawn and view.placed and open and not reading
	bar.other.visible = open and patient != null and not reading and not patient.decided()
	bar.leave.visible = not reading and (keeper.card == null or not view.held)
	_fill_header(open and not reading)
	_fill_list(open and not reading)
	bar.make_way(ward.hud.toast_rect() if ward.hud.toast_showing() and ward.hud.visible else Rect2())
	var clear := bar.taken()
	if ward.hud.toast_showing():
		clear.append(ward.hud.toast_rect())
	if reading and ward.panel != null:
		clear.append(ward.panel.sheet.get_global_rect())
	_offer(open and not reading and not asking, camera, clear)
	var tags := words()["tags"] as Dictionary
	var busy := patient == null or patient.decided() or asking or listening > 0.0 or not open or reading
	var left := patient != null and ShiftPatient.QUESTIONS.any(func(which: String) -> bool: return not patient.asked.has(which))
	var talking := not _line.is_empty()
	_point("ask", str(tags["ask"]) % patient.called() if not busy and left and not talking else "", camera, face_point() + Vector3(0, 0.2, 0), clear)
	_point("listen", str(tags["listen"]) % ShiftSim.EXAM_MINUTES if not busy and not patient.examined and not talking else "", camera,
		chest_point() + Vector3(0, 0.08, 0), clear)
	var note := "" if busy else str(tags["lab" if patient.alert_open() else "plan" if patient.examined else "notes"])
	_point("notes", note, camera, CubicleSet.CHART + Vector3(0, 0.16, 0), clear)
	var tray := stage.item_point("urine")
	_point("kit", str(tags["kit"]) if not busy and not (reaches("urine") and _on_screen(camera, tray)) else "", camera, tray + Vector3(0, 0.22, 0), clear)
	_draw_line(open, camera, clear, delta)
	var who_talks := _line.get("rig") as AvatarRig if not _line.is_empty() else null
	Speech.come_from(Sfx.ear(camera, who_talks.face_point()) if who_talks != null and is_instance_valid(who_talks) else 0.0)


func _on_screen(camera: Camera3D, place: Vector3) -> bool:
	var there := to_global(place)
	return not camera.is_position_behind(there) and Rect2(Vector2.ZERO, screen.size).grow(-UiKit.px(24)).has_point(camera.unproject_position(there))


func _point(which: String, text: String, camera: Camera3D, place: Vector3, clear: Array[Rect2]) -> void:
	bar.point(which, text, camera, to_global(place), clear)
	var made := bar.button(which)
	if made.visible:
		clear.append(made.get_global_rect())


## The thing on the trolley in the middle of the view: what it is, and how
## long it takes.
func _offer(open: bool, camera: Camera3D, clear: Array[Rect2]) -> void:
	_offered = ""
	if open and patient != null and not patient.decided() and listening <= 0.0:
		var points := {}
		for test: String in CubicleSet.ITEMS:
			if reaches(test):
				points[test] = to_global(stage.item_point(test))
		_offered = LabStation.nearest_on_screen(camera, screen.size / 2.0, points, screen.size.y * InsideTheatre.AIM)
	stage.ring(_offered)
	if _offered.is_empty():
		bar.offer("", camera, Vector3.ZERO, clear)
		return
	var tags := words()["tags"] as Dictionary
	var text := str(tags["item"]) % [_name_of(_offered), int(Conditions.TESTS[_offered]["minutes"])]
	if patient.results.has(_offered):
		text = str(tags["back"]) % _name_of(_offered)
	elif patient.ordered.has(_offered):
		var at := int(patient.ordered[_offered])
		text = str(tags["sent"]) % [_name_of(_offered), "%02d:%02d" % [(at / 60) % 24, at % 60]]
	bar.offer(text, camera, to_global(stage.item_point(_offered)), clear)
	clear.append(bar.button("take").get_global_rect())


func _fill_header(yes: bool) -> void:
	var lines := []
	if yes and patient != null:
		var colour: Color = PatientPanel.TRIAGE_COLOURS.get(patient.triage(), UiKit.MINT)
		lines = [["Cubicle %d · %s · %s" % [patient.cubicle + 1, PatientPanel.TRIAGE_WORDS.get(patient.triage(), "Green"), ward.profile.clock_text()], 11, colour],
			["%s, %d" % [patient.full_name(), patient.age], 17, Color.WHITE],
			[("Invented illness: " if patient.invented else "") + str(patient.condition.get("board", "")), 13, UiKit.CORAL if patient.invented else UiKit.TEXT_SOFT]]
	elif yes:
		lines = [["Casualty · %s" % ward.profile.clock_text(), 11, UiKit.MINT]]
	if str(lines) != _header:
		_header = str(lines)
		bar.who(lines)


func _fill_list(yes: bool) -> void:
	if not yes:
		bar.choose("", [])
	elif patient == null:
		var next := who_is_next()
		bar.choose(str(words()["next" if not next.is_empty() else "nobody"]), next)
	elif asking:
		var left := []
		for which: String in ShiftPatient.QUESTIONS:
			if not patient.asked.has(which):
				left.append([which, str(ShiftPatient.QUESTION_TEXT[which]), "%d min" % ShiftSim.ASK_MINUTES])
		left.append(["enough", str(words()["enough"])])
		bar.choose(str(words()["questions"]), left)
	else:
		bar.choose("", [])


func _draw_line(open: bool, camera: Camera3D, clear: Array[Rect2], delta: float) -> void:
	if not open or _line.is_empty() or reading:
		bar.speak("", "", 0, Vector2.ZERO, clear, delta)
		return
	var rig: AvatarRig = _line["rig"] if is_instance_valid(_line["rig"]) else null
	var place := to_global(chest_point())
	if rig != null:
		place = to_global(face_point()) if rig == body() else rig.face_point() - Vector3(0, 0.3, 0)
	var at := screen.size / 2.0
	if camera.is_position_behind(place):
		at.x = screen.size.x if camera.global_basis.x.dot(place - camera.global_position) >= 0.0 else 0.0
	else:
		at = camera.unproject_position(place) + Vector2(0, UiKit.px(76))
	bar.speak(str(_line["who"]), str(_line["text"]), int(_line["letters"]), at, clear, delta)

class_name InsideBed
extends Node3D
## A bed with somebody in it, from the doctor's own eyes at life size, on
## the player's own floor or in the hospital's own drawn room (1.38.0): what
## the day's patients in casualty (InsideCubicle) and Ward 4's own
## (InsideRound) have in common. The bed and the eyes, who is drawn on the
## player's floor, a blanket that fits whoever is under it, a relative who
## finds the sofa, and what is said beside whoever says it.
##
## Places are the bed's own: its middle is the origin, the patient lies along
## x with their head at -x, and the doctor stands at +z, on the patient's
## right, as doctors do.

## The bed, and the doctor's own strip beside it, have to be on clear floor.
const NEEDS: Array[Rect2] = [Rect2(-1.12, -0.4, 2.26, 0.8), Rect2(-0.6, 0.4, 1.5, 0.7)]
const YOU := Vector3(-0.1, 0, 0.84)
const CHEST := Vector3(-0.32, 0.95, 0)
const FACE := Vector3(-0.72, 0.95, 0)
const HEAD_END := -1.12
## The bed itself, as something to walk round.
const BED := Rect2(-1.06, -0.36, 2.16, 0.72)
## Relatives sit down on something real of the player's this near the bed,
## and get up again when the player comes this close to it.
const SEAT_WITHIN := 2.8
## Nobody dangles their legs: a real seat is lower than this for people who
## are smaller than life there (InsideView.life).
const SEAT_HIGH := 0.68
const SEAT_IS_YOURS := 0.75
const SEAT_REST := 12.0
const WALKS := 0.85
## Everything that is brought to the player's floor is drawn on this layer
## too, so that the rest of the hospital can be left out.
const LAYER := 18
## Letters a second of a line, and how long it stays: this long, and this
## much more for every letter.
const LETTERS := 42.0
const STAYS := 3.0
const STAYS_MORE := 0.055
## How far above the hips the blanket ends, for a grown-up.
const WAIST := 0.16
const LOOK_AGAIN := 0.7

var ward: Ward
var stage: CubicleSet
var view: InsideView
var bar: CubicleBar
var keeper: RoomKeeper
var screen: Control
## Whoever came along and may have the sofa, or null.
var relative: AvatarRig
## Where everybody and everything stands now.
var places := {}

var _shown := false
var _line := {}
var _tube: Node3D
var _look_in := 0.0
## The patient's body while it lies in this bed, under this blanket.
var _lent: AvatarRig
## Where the relative sits or is on their way to: [where, the way they
## face], the way there, and seconds until they look for a seat again.
var _seat := []
var _way := PackedVector2Array()
var _seat_rest := 0.0
## True once they sit there.
var _on_seat := false
## Seconds the player's room has been nearly dark.
var _dim_for := 0.0
var _press_at := Vector2.ZERO
var _pressed := false
## The bed on its wheels, in the player's own room.
var roll := BedRoll.new()


func _init(for_ward: Ward) -> void:
	ward = for_ward
	add_to_group(TwoFingers.PRESSED)
	add_to_group(TwoFingers.COVERS)


static func words() -> Dictionary:
	return InsideTheatre.data()["bedside"]


## Builds the bed, the eyes and what is drawn over them. wishes: the other
## things that need clear floor, for FloorFit.
func _set_up(wishes: Array) -> void:
	add_child(stage)
	_tube = Node3D.new()
	_tube.name = "Stethoscope"
	add_child(_tube)
	StaticBatch.optimise(stage)
	screen = Control.new()
	screen.name = "BedsideScreen"
	screen.theme = UiKit.theme()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.fill(screen)
	_lay(screen)
	view = InsideView.new()
	view.fit = FloorFit.new(NEEDS, wishes)
	view.only = 1 << (LAYER - 1)
	view.fit.head = HEAD_END
	view.lamps.by_day = true
	add_child(view)
	bar = CubicleBar.new()
	bar.signs = _signs()
	screen.add_child(bar)
	keeper = RoomKeeper.new(view, bar, screen, bar.ways)
	keeper.place = "bedside"
	add_child(keeper)
	view.arrived.connect(_on_arrived)


## Their own room is there. The ward falls away round the bed.
func _on_arrived() -> void:
	Crossing.begin(self, Crossing.IN, Crossing.share_of(ward.camera, to_global(Vector3(0, 0.9, 0))))
	Sfx.play(screen, "cloth", -4.0)


## Lays what is drawn over the bedside where it belongs on the ward's screen.
func _lay(over: Control) -> void:
	ward.add_under_card(over)


## The signs that can hang over this bed.
func _signs() -> Array[String]:
	return ["ask", "listen", "kit", "notes"]


## Gives the ward everything back that was only lent.
func _put_back() -> void:
	Speech.come_from(0.0, true)
	keeper.sunlight(false)
	keeper.put_away()
	view.shut()
	view.rest(ward.camera, ward.room_environment(), ward.room_sky())


# --- The bed and who is in it ----------------------------------------------------------------

## The next bed is wheeled in with somebody in it, once the one that stands
## there is out of the way. In the drawn hospital the doctor goes to them.
func _wheel_in(company: AvatarRig = null) -> void:
	if view.drawn or not view.placed or view.blend < 1.0 or GameSettings.current.reduce_motion or body() == null:
		return
	var plan := view.floor_plan()
	var most := BedRoll.AWAY / view.smaller()
	var free := func(end: float) -> float: return view.room.room_ahead(plan * Vector2(end, 0), plan.basis_xform(Vector2(end, 0)), most)
	var side := 1.0 if float(free.call(1.0)) >= float(free.call(-1.0)) else -1.0
	# The blanket is laid over them while they are still in their place.
	_mark_mine()
	roll.start(stage.bed, body(), body().get_parent_node_3d().global_basis.inverse() * global_basis.x, side, true, company)


func _tick_roll(delta: float) -> void:
	match roll.tick(delta):
		"in":
			Sfx.play(screen, "wheels", -7.0)
		"there":
			Sfx.play(screen, "thud", -16.0)


## Whoever is in the bed, or null.
func body() -> AvatarRig:
	return null


## What whoever came along is called, for a remark about them.
func _company() -> String:
	return ""


## A part of the patient's body in the bed's own places.
func _part(joint: String, usual: Vector3) -> Vector3:
	var rig := body()
	var there := rig.joint(joint) if rig != null and rig.lying else null
	return to_local(there.global_position) if there != null else usual


func face_point() -> Vector3:
	return _part("Head", FACE) + Vector3(-0.06, 0.06, 0)


## Everybody's faces, where they are in the world.
func heads() -> Array[Vector3]:
	var out: Array[Vector3] = [to_global(face_point())]
	if relative != null and relative.visible:
		out.append(relative.face_point())
	return out


func chest_point() -> Vector3:
	var torso := _part("Torso", CHEST + Vector3(0.3, 0, 0))
	return Vector3(torso.x - 0.34, WardBed.MATTRESS_TOP + 0.27, torso.z)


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


# --- Where people stand -------------------------------------------------------------------------

func _spot(spots: Array, taken: Array[Vector3]) -> Vector3:
	return spots[0] if view.drawn else InsidePlaces.best_of(spots, view.room, view.floor_plan(), taken)


func _stand(rig: AvatarRig, at: Vector3, facing: Vector3) -> void:
	if rig == null:
		return
	rig.position = at
	rig.moving = 0.0
	rig.rotation.y = atan2(facing.x - at.x, facing.z - at.z)


## What a relative on their way to a seat walks round, and what no seat may
## be under.
func _furniture() -> Array[Rect2]:
	return []


## The relative is where they were before they saw the sofa.
func _get_up() -> void:
	_seat = []
	_way.clear()
	_on_seat = false


## The nearest real seat, in the bed's own places: [where, the way they
## face], or nothing.
func _seat_near() -> Array:
	if view.drawn or view.small or not view.placed:
		return []
	var plan := view.floor_plan()
	var back := plan.affine_inverse()
	var taken: Array[Rect2] = [Rect2(-1.2, -0.45, 2.4, 1.6)]
	for thing in _furniture():
		taken.append(thing.grow(0.1))
	for seat: Array in RoomMap.seats(view.link, view.anchor.y, plan * Vector2(CHEST.x, CHEST.z), SEAT_WITHIN):
		var there := seat[0] as Vector3
		var on := back * Vector2(there.x, there.z)
		if taken.any(func(rect: Rect2) -> bool: return rect.has_point(on)) or _too_near(on):
			continue
		var high := (there.y - view.anchor.y) * view.smaller()
		if high > SEAT_HIGH:
			continue
		var way := back.basis_xform(seat[1]).normalized()
		return [Vector3(on.x, high, on.y), Vector3(way.x, 0, way.y)]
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
	relative.sitting = false
	var to := _seat[0] as Vector3
	var front := to + (_seat[1] as Vector3) * 0.42
	var floor_to_walk := WalkArea.new(Rect2(-4, -4, 8, 8), 0.16, 0.2)
	floor_to_walk.add_blocker(Rect2(-1.12, -0.38, 2.24, 0.76))
	for thing in _furniture():
		floor_to_walk.add_blocker(thing)
	_way = floor_to_walk.find_path(Vector2(relative.position.x, relative.position.z), Vector2(front.x, front.z))
	_way.append(Vector2(front.x, front.z))


func _walk_to_the_seat(delta: float) -> void:
	_seat_rest -= delta
	if relative == null or _seat.is_empty() or _on_seat:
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
	_on_seat = true
	# Short legs hang off a sofa.
	relative.position = Vector3(on.x, on.y - CasualtyRoom.SEAT_HIGH * relative.scale.y, on.z)
	relative.rotation.y = atan2(way.x, way.z)
	_remark("sofa")


## Something seen in the player's own room, each remark once in a career.
func _remark(kind: String, book: Dictionary = words()["remarks"]) -> void:
	var pool := book[kind] as Array
	for index in pool.size():
		var flag := "bedside_%s_%d" % [kind, index]
		if not ward.profile.has_flag(flag):
			ward.profile.set_flag(flag, true)
			bar.say(str(pool[index]).replace("%s", _company()), 6.0)
			return


# --- Who is drawn where -------------------------------------------------------------------------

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
	mine.append_array(_others())
	for root in mine:
		_draw_here(root, true)
	# The ward's own lights shine here as well.
	for light in ward.get_children():
		if light is Light3D:
			(light as Light3D).layers |= 1 << (LAYER - 1)


## The ward's own people who are at this bed too.
func _others() -> Array[Node]:
	return []


## The one before goes back to being the ward's: the bed has moved on.
func _give_back() -> void:
	if is_instance_valid(_lent):
		_tuck_in(_lent, false)
		_draw_here(_lent, false)
	_lent = null


## Draws something of the ward's on the player's own floor too, or not.
static func _draw_here(root: Node, yes: bool) -> void:
	for rig in [root] + root.find_children("*", "AvatarRig", true, false):
		if rig is AvatarRig:
			(rig as AvatarRig).on_real_floor = yes
	for node in root.find_children("*", "VisualInstance3D", true, false):
		var one := node as VisualInstance3D
		if yes and one.layers != 1 << (FloorPlan.LAYER - 1):
			one.layers |= 1 << (LAYER - 1)
		elif not yes:
			one.layers &= ~(1 << (LAYER - 1))


## The doctor doesn't see themselves from outside.
func _hide_player(yes: bool) -> void:
	for node in ward.player.find_children("*", "VisualInstance3D", true, false):
		(node as VisualInstance3D).layers = 0 if yes else 1


# --- What is said -------------------------------------------------------------------------------

## The next thing said, beside whoever says it (or, with nobody, where it is
## seen: a finding at the chest).
func say(who: String, text: String, rig: AvatarRig) -> void:
	_line = {"who": who, "text": text, "rig": rig, "letters": 0.0, "left": STAYS + text.length() * STAYS_MORE}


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


func _draw_line(open: bool, camera: Camera3D, clear: Array[Rect2], delta: float) -> void:
	if not open or _line.is_empty():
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
		if view.small and rig != null:
			# Small on a desk everybody stands close together: over their own
			# head it hides nobody else.
			var top := to_global(face_point()) if rig == body() else rig.face_point()
			var high := bar.bubble_rect().size.y
			at = camera.unproject_position(top + Vector3(0, 0.34, 0)) - Vector2(0, high / 2.0)
			if at.y < high / 2.0:
				# No room over it: down where the blanket is.
				at.y = screen.size.y - high / 2.0 - UiKit.px(10)
	bar.speak(str(_line["who"]), str(_line["text"]), int(_line["letters"]), at, clear, delta)


## The stethoscope, from the doctor's ears to the chest, or to some other
## place of the bed's own.
func _hold_the_tube(at: Variant = null) -> void:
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
	var from: Vector3 = at if at is Vector3 else chest_point()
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


# --- Touches and signs --------------------------------------------------------------------------

## True while the hospital waits for the player.
func waits() -> bool:
	return _shown and keeper.waits()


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


func tap(_point: Vector2) -> void:
	pass


## True while something to read lies over the bed (TwoFingers).
func covers() -> bool:
	return false


## Two fingers hold the bed: the first one was no tap (TwoFingers).
func let_go() -> void:
	_pressed = false
	_press_at = Vector2.INF


func _keys() -> Vector2:
	if waits():
		return Vector2.ZERO
	return InsideTheatre.keys_pushed()


func _on_screen(camera: Camera3D, place: Vector3) -> bool:
	var there := to_global(place)
	return not camera.is_position_behind(there) and Rect2(Vector2.ZERO, screen.size).grow(-UiKit.px(24)).has_point(camera.unproject_position(there))


func _point(which: String, text: String, camera: Camera3D, place: Vector3, clear: Array[Rect2]) -> void:
	bar.point(which, text, camera, to_global(place), clear)
	var made := bar.button(which)
	if made.visible:
		clear.append(made.get_global_rect())

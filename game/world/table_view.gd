class_name TableView
extends Node3D
## "Ward 4 on your table" (1.34.0): the hospital as a scale model, one to
## forty, with everybody in it still at work. It's the same ward and the
## same day; only the camera moves. On an iPhone or iPad with the camera
## allowed the model stands on the player's own table and the phone is a
## window onto it (TableLink); anywhere else it stands on a drawn desk,
## next to somebody's chai. The game is the same in both.
##
## The ward asks hold() to place its camera last thing every frame. While
## the doctor walks about, that is the model's view; for a talk, a task or
## a card the camera dives into the room for the usual close shot, and
## comes back out after. A drag turns the model, a pinch sizes it.

signal changed
## The player's own table is there, and the ward goes onto it (Crossing).
signal arrived

## The model's scale: units of the ward to a metre of table.
const SCALE := 40.0
## The wooden base each room stands on (x and z), and how thick it is.
const BASES := {"ward": Rect2(-9.8, -4.8, 22.4, 9.5), "casualty": Rect2(-7.9, -4.8, 18.2, 9.5)}
const BASE_HIGH := 0.8
## How long the camera takes to dive into the room or come back out.
const DIVE := 0.75
## The drawn desk's camera: how far away, and how steeply it may look down.
const FAR := 25.0
const LENS := 34.0
const TILT_MIN := deg_to_rad(16.0)
const TILT_MAX := deg_to_rad(78.0)
const NEAREST := 0.32
const FURTHEST := 1.5
## On a real table: how small and how large it comes by itself, and what two
## fingers can make of it: from a matchbox to a ward to walk about in.
const SMALLEST := 0.45
const LARGEST := 5.0
const TINY := 0.25
const HUGE := SCALE
## How far off two fingers can push it (metres).
const SLIDES_TO := 1.5
const DESK_SKY := Color("#2A3B40")
const NIGHT_DESK_SKY := Color("#141E22")
const WOOD := Color("#A9744A")
const DARK_WOOD := Color("#5B3A29")
const BRASS := Color("#D8B04C")
## Until the phone has found a table the model hangs in front of whoever
## holds it, this far ahead and this much under the middle of what they
## see, and comes along when they look away (metres, 1.38.1).
const AHEAD := 0.8
const UNDER := deg_to_rad(9.0)
const TURNED := deg_to_rad(22.0)
## It hangs at eye height at most, and never at their feet.
const HIGHEST := deg_to_rad(8.0)
const DEEPEST := deg_to_rad(-55.0)
## How much of the screen's width the model takes when it comes, and how
## much of a small table: nobody's bed hangs over the edge.
const FILLS := 0.86
## How high whoever stands on it reaches (the ward's own metres).
const HEADS := 1.8
const ON_THE_TABLE := 0.92
const TOO_NEAR := 0.45
const TOO_FAR := 1.6
const GLIDE := 6.0
## Seconds the first picture that knows its place is waited for.
const PATIENT_FOR := 3.0
## What only makes a room of the ward (its walls, floor, windows and signs)
## is drawn on this layer. On a real table it's left out: the player's own
## table is the floor, and nobody wants a box on it (1.38.1).
const SHELL := 12
## Nearer the back wall than this, a thing hangs on it (z, the ward's own).
const ON_THE_WALL := -3.8
## The group of whatever is flat on a wall, an end wall too.
const ON_A_WALL := "on_a_wall"
## Seconds a table is looked at before the ward is put down on it. Without
## one it hangs in front of them and says so: it is never left in the air.
const SETTLES := 0.6
## A flat thing further than this from the height it stands at is another
## one (metres).
const NOT_THAT_TABLE := 0.12
## Seconds without a table before the hint changes.
const PATIENCE := 12.0
## How often a clear bit of the table is looked for, and how quickly the
## model grows to fit it (seconds, a share of the way). Once it is down it is
## as fixed as the table: only the player moves it, turns it or sizes it.
const LOOKS_EVERY := 0.25
const FITS_IN := 0.12

## Tests and the screenshot tool put a fake camera here before a ward opens.
static var link_override: TableLink

## True while the player has the model out.
var on := false
## True while the model stands on the drawn desk, not a real table.
var drawn := true
## True once the model has been put down on a real table.
var placed := false
## True once the model can be seen in the player's room, put down or not.
var showing := false
## True once it has been seen in the player's room: until then the ward's
## usual view stays, so that nobody looks at an empty camera picture.
var came := false
var link: TableLink
## How far the camera is out of the room: 0 in the usual shot, 1 at the table.
var blend := 0.0
## The model's turn, the drawn desk's camera height (as an angle) and how
## near it is, and the size of the model on a real table.
var turn := 0.0
var tilt := deg_to_rad(40.0)
var near := 1.0
var size := 1.0
## Where the model stands on a real table, in the phone's metres.
var stands := RoomAnchor.new()
var anchor: Vector3:
	get:
		return stands.at
## Why the drawn desk is out when the phone could have done better: "denied".
var reason := ""
var room := "ward"
var room_at := Vector3.ZERO
## The ground the model takes, in the room's own metres: its wooden base, or
## what WardRing makes of the ward on a real table.
var footprint := BASES["ward"] as Rect2
## The middle of that, which stands on the spot. Somebody new in a bed may
## make it wider later on: nothing else moves for that.
var middle := (BASES["ward"] as Rect2).get_center()

## Where it was put down, as the phone was told: it keeps hold of that spot.
var _mark := Vector3.ZERO
var _ahead := Vector3.INF
## How far what is drawn still is from where the model stands: it glides.
var _slip := Vector3.ZERO
var _slip_turn := 0.0
## The phone's last place that was worth anything.
var _pose := Transform3D.IDENTITY
var _still := HeldStill.new()
var _covered_for := 0.0
var _seat := Transform3D.IDENTITY
var _focus := Vector3.ZERO
var _waited := 0.0
var _by_itself := false
var _seen_for := 0.0
## True once the player has pinched it: the size is theirs from then on.
var _sized := false
## The size it has room for where it stands: it grows to that as it lands.
var _fits := 1.0
var _two := TwoFingers.new()
## True when it was put down where nobody knew of any table.
var _guessed := false
var _shelled: Array[Node] = []
var _since := 0.0
var _pace := CameraPace.new()
## The table they look at now (DeskTop.under), or nothing, and the clear bit
## of it, to be looked for again in so many seconds.
var _table := {}
var _clear := Vector3.INF
var _look_in := 0.0
var _model: Node3D
var _bases := {}
var _desk: Node3D
var _shade: MeshInstance3D
var _behind: PhonePicture


func _init() -> void:
	name = "Tabletop"
	link = link_override if link_override != null else TableLink.new()


func _ready() -> void:
	visible = false


func _exit_tree() -> void:
	link.stop()
	CameraPace.end()


# --- Out of the box, and back in -------------------------------------------------

## Brings the model out: onto the player's table where the phone can find
## one, or onto the drawn desk.
func open() -> void:
	if on:
		return
	on = true
	turn = 0.0
	near = 1.0
	size = 1.0
	tilt = deg_to_rad(40.0)
	reason = ""
	drawn = not link.supported()
	placed = drawn
	came = false
	_by_itself = not drawn
	_sized = false
	_seen_for = 0.0
	_waited = 0.0
	_look_afresh()
	_build()
	if not drawn:
		_start_camera()
	changed.emit()


## Back into the room.
func shut() -> void:
	if not on:
		return
	on = false
	link.stop()
	CameraPace.end()
	_two.clear()
	if came:
		# The walls come back with the ward's own view, not in mid-air.
		blend = 0.0
		visible = false
	came = false
	changed.emit()


## Lifts the model off a real table, to be put down somewhere else.
func lift() -> void:
	if on and not drawn:
		_by_itself = false
		placed = false
		_waited = 0.0
		_look_afresh()
		_start_camera()
		changed.emit()


func _look_afresh() -> void:
	showing = false
	_table = {}
	_clear = Vector3.INF
	_look_in = 0.0
	_ahead = Vector3.INF
	_slip = Vector3.ZERO
	_slip_turn = 0.0


## True until the player has put the model down: the hospital waits.
func looking() -> bool:
	return on and not drawn and not placed


## True when there is a table where the phone is pointing, or near it.
func can_place() -> bool:
	return looking() and not _table.is_empty()


## True when the player has to say where it goes: they wanted to move it.
func asks() -> bool:
	return looking() and showing and not _by_itself


## Puts the model down: on the table, or as high as tables are when the
## phone hasn't found theirs. True when it is out.
func put_down() -> bool:
	if not looking() or not showing:
		return false
	_guessed = not can_place()
	if _guessed:
		var under := _pose.origin.y - InsideView.USUAL_DESK
		_slip.y += anchor.y - under
		stands.stand(Vector3(anchor.x, under, anchor.z), stands.facing)
	# The open front towards whoever is holding the phone.
	turn = stands.facing
	_mark = anchor
	placed = true
	Feel.play("place")
	_start_camera()
	changed.emit()
	return true


## What to say while a table is being looked for (story/table.json), or "".
func hint() -> String:
	if not on:
		return ""
	if drawn:
		return "drawn"
	if _covered_for > InsideView.COVERED_FOR:
		return "covered"
	if placed:
		return "placed" if link.there else "lost"
	if link.state() == "asking":
		return "asking"
	if not showing:
		return "looking"
	if can_place():
		return "found"
	return "guessed" if _waited < PATIENCE else "slow"


## Puts what only makes a room of this place on its own layer, once.
func leave_out_the_shell(of: Node3D) -> void:
	if of in _shelled:
		return
	_shelled.append(of)
	for child in of.get_children():
		var node := child as Node3D
		if node is WardBed:
			node = (node as WardBed).curtain
		if node == null or node is AvatarRig or not child is WardBed and not _is_shell(node):
			continue
		for part in [node] + node.find_children("*", "VisualInstance3D", true, false):
			if part is VisualInstance3D and not part is Light3D:
				(part as VisualInstance3D).layers = 1 << (SHELL - 1)


static func _is_shell(node: Node3D) -> bool:
	if node is VisualInstance3D or str(node.name).begins_with("Door") or node.is_in_group(ON_A_WALL):
		return true
	var parts := node.find_children("*", "VisualInstance3D", true, false)
	return not parts.is_empty() and parts.all(func(part: Node) -> bool:
		var there := (part as Node3D).get_parent_node_3d()
		return there.position.z < ON_THE_WALL and there.get_parent() == node.get_parent())


# --- Every frame -----------------------------------------------------------------

## Reads the phone's camera and moves the dive along. The ward calls it
## before placing its own camera. "wanted" is false while a talk, a task or
## a card needs the close shot.
func tick(delta: float, wanted: bool, at: String, centre: Vector3, doctor: Vector3) -> void:
	if at != room or centre != room_at:
		room = at
		room_at = centre
		if drawn:
			take_ground(BASES[room], true)
		if _model != null:
			_show_base()
	if on and not drawn:
		_tick_camera(delta)
	var goal := 1.0 if on and wanted and (drawn or came) else 0.0
	if UiKit.motion_weight(0.5) >= 1.0:
		blend = goal
	else:
		blend = move_toward(blend, goal, delta / DIVE)
	# Close up, the drawn desk's camera keeps with the doctor's face, so
	# leaning in on somebody is enough to hear them.
	var close := clampf(inverse_lerp(1.0, 0.45, near), 0.0, 1.0)
	var target := Vector3(1.0 if room == "ward" else 0.6, 0.4, 0.0).lerp(doctor - room_at + Vector3(0, 1.3, 0), close)
	_focus = _focus.lerp(target, minf(1.0, delta * 3.0)) if delta > 0.0 else target
	visible = blend > 0.0
	if _behind != null:
		_behind.visible = visible and not drawn


## Puts the camera where the dive has got to, over the ward's own shot.
func hold(camera: FitCamera, environment: Environment, sky: Color, night: bool) -> void:
	camera.set_cull_mask_value(SHELL, drawn or blend < 0.5)
	if blend <= 0.0:
		PhonePicture.own_lens(camera)
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = sky
		return
	var out := smoothstep(0.0, 1.0, blend)
	var inside := camera.global_transform.translated_local(Vector3(camera.h_offset, 0, 0))
	_seat = drawn_seat() if drawn else phone_seat()
	camera.h_offset = 0.0
	camera.global_transform = Transform3D(
		Basis(inside.basis.get_rotation_quaternion().slerp(_seat.basis.get_rotation_quaternion(), out)),
		inside.origin.lerp(_seat.origin, out))
	if drawn:
		PhonePicture.own_lens(camera)
		camera.fov = lerpf(camera.fov, FitCamera.fitted(LENS, camera.get_viewport().get_visible_rect().size), out)
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = sky.lerp(NIGHT_DESK_SKY if night else DESK_SKY, out)
		return
	if out >= 1.0:
		PhonePicture.phone_lens(camera, link)
	else:
		PhonePicture.own_lens(camera)
		camera.fov = lerpf(camera.fov, rad_to_deg(2.0 * atan(1.0 / float(link.lens[1]))), out)
	PhonePicture.behind(environment)
	_behind.cover(sky, 1.0 - out)


## The camera over the drawn desk.
func drawn_seat() -> Transform3D:
	var away := Basis(Vector3.UP, turn) * Vector3(0, sin(tilt), cos(tilt)) * FAR * near
	var at := room_at + _focus
	return Transform3D(Basis.IDENTITY, at + away).looking_at(at)


## The phone's own place, seen from inside the model's scale.
func phone_seat() -> Transform3D:
	if not showing:
		# No picture yet: look the other way, so only the room shows.
		return Transform3D(Basis.IDENTITY, room_at + Vector3(0, 900, 0))
	var stand := anchor + _slip
	var facing := (turn if placed else stands.facing) + _slip_turn
	var per_metre := SCALE / size
	var back := Basis(Vector3.UP, -facing)
	return Transform3D(back * _pose.basis.orthonormalized(), room_at + Vector3(middle.x, 0.0, middle.y) + back * (_pose.origin - stand) * per_metre)


## The ground the model takes from now on, and round which place it stands.
func take_ground(ground: Rect2, afresh: bool) -> void:
	footprint = ground
	if afresh or not placed:
		middle = ground.get_center()


## Every picture until the model is put down: on the table the phone points
## at, or else in front of whoever holds it.
func _find_a_place() -> void:
	var at: Vector3
	_table = DeskTop.under(link) if link.there else {}
	if not _table.is_empty() and (-_pose.basis.z).angle_to((_table["at"] as Vector3) - _pose.origin) > InsideView.DESK_AHEAD:
		_table = {}
	if can_place():
		_look_in -= _since
		if _look_in <= 0.0 or _clear == Vector3.INF:
			_look_in = LOOKS_EVERY
			_clear = DeskTop.clear_spot(link, _table, 0.0)
		at = Vector3(_clear.x, _table["height"], _clear.z)
		_ahead = Vector3.INF
	else:
		var way := _ahead - _pose.origin
		if _ahead == Vector3.INF or way.length() < TOO_NEAR or way.length() > TOO_FAR or way.angle_to(_hangs()) > TURNED:
			_ahead = _pose.origin + _hangs()
		at = _ahead
	var was := anchor
	var before := stands.facing
	stands.stand(at, _towards(_pose.origin - at))
	if not _sized:
		_fits = _fitting(at, stands.facing)
		size = _fits if not showing else lerpf(size, _fits, UiKit.motion_weight(FITS_IN))
	if showing:
		_slip += was - anchor
		_slip_turn = wrapf(_slip_turn + before - stands.facing, -PI, PI)
	showing = true
	if not came:
		came = true
		arrived.emit()
		blend = 1.0


## From the phone to where the model hangs: ahead, a little under the
## middle of the picture, wherever it points.
func _hangs() -> Vector3:
	var flat := RoomGuard.facing(_pose)
	var up := clampf(asin(clampf(-_pose.basis.z.y, -1.0, 1.0)) - UNDER, DEEPEST, HIGHEST)
	return Vector3(flat.x * cos(up), sin(up), flat.y * cos(up)) * AHEAD


## The size that fills the screen from here. Its near side is nearer than
## its middle, and so looks wider: that is the side that has to fit.
func _filling(at: Vector3) -> float:
	var base := footprint.size / SCALE
	var off := _pose.origin - at
	var far := off.length()
	var down := clampf(off.y / maxf(far, 0.001), 0.0, 1.0)
	var nearer := base.y / 2.0 * sqrt(1.0 - down * down) + HEADS / SCALE * down
	return FILLS * far / (float(link.lens[0]) * base.x / 2.0 + FILLS * nearer)


## That, or what the clear bit of the table it stands on has room for.
func _fitting(at: Vector3, facing: float) -> float:
	var best := _filling(at)
	if can_place():
		var base := footprint.size / SCALE
		var table := _table_under(at, facing)
		if table == Vector2.ZERO or link.looks > 0 and not link.loose.settled(link, at.y):
			table = Vector2.ONE * 2.0 * maxf(DeskTop.free_round(link, _table, at), minf(table.x, table.y) / 2.0)
		best = minf(best, minf(table.x / base.x, table.y / base.y) * ON_THE_TABLE)
	return clampf(best, SMALLEST, LARGEST)


## How wide and how deep the table is round this spot (the shorter side of
## the spot counts twice), or nothing if the phone hasn't measured it.
func _table_under(at: Vector3, facing: float) -> Vector2:
	for flat: PackedVector3Array in link.level_flats:
		if flat.is_empty() or absf(flat[0].y - at.y) > 0.05:
			continue
		var outline := PackedVector2Array()
		var turned := Basis(Vector3.UP, -facing)
		for corner in flat:
			var seen := turned * (corner - at)
			outline.append(Vector2(seen.x, seen.z))
		if not Geometry2D.is_point_in_polygon(Vector2.ZERO, outline):
			continue
		var reach: Array[float] = []
		for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var far := INF
			for index in outline.size():
				var hit: Variant = Geometry2D.segment_intersects_segment(Vector2.ZERO, way * 9.0,
					outline[index], outline[(index + 1) % outline.size()])
				if hit != null:
					far = minf(far, (hit as Vector2).length())
			reach.append(far)
		if not reach.has(INF):
			return Vector2(minf(reach[0], reach[1]), minf(reach[2], reach[3])) * 2.0
	return Vector2.ZERO


## The turn that faces the model's open front along a direction.
static func _towards(direction: Vector3) -> float:
	return atan2(direction.x, direction.z)


func _start_camera(afresh: bool = false) -> void:
	var screen := get_viewport().get_visible_rect().size * maxf(1.0, get_viewport().get_stretch_transform().get_scale().x)
	_pace.begin(screen)
	link.start(screen, _pace.amount, not placed or afresh, _mark, afresh)


## Back from a call or another app: the phone may have been anywhere since,
## so the ward comes to wherever the player is now.
func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_RESUMED or not on or drawn:
		return
	placed = false
	_by_itself = true
	_seen_for = 0.0
	_waited = 0.0
	_ahead = Vector3.INF
	_start_camera(true)
	changed.emit()


func _tick_camera(delta: float) -> void:
	match link.state():
		"denied", "unsupported":
			# No camera, no problem: the drawn desk.
			reason = "denied" if link.state() == "denied" else ""
			link.stop()
			_behind.among(link, false)
			CameraPace.end()
			drawn = true
			placed = true
			_show_base()
			changed.emit()
			return
	_since += delta
	if link.poll():
		_behind.show_picture(link)
		if link.there:
			_pose = link.pose
			_still.tick(_pose, _since)
		if placed and not _sized and absf(_fits / size - 1.0) > 0.005:
			size = lerpf(size, _fits, UiKit.motion_weight(FITS_IN))
		if not placed:
			if link.there or _waited > PATIENT_FOR:
				_find_a_place()
		else:
			if link.there:
				_look_under_it()
			var was := stands.facing
			stands.follow(link, _since)
			turn = wrapf(turn + stands.facing - was, -PI, PI)
		_since = 0.0
	_behind.among(link, placed and blend >= 1.0, SCALE / size, RealThings.until(link, anchor), delta)
	_covered_for = _covered_for + delta if link.covered() else 0.0
	var settling := UiKit.motion_weight(1.0 - exp(-delta * GLIDE))
	_slip = _slip.lerp(Vector3.ZERO, settling)
	_slip_turn = lerpf(_slip_turn, 0.0, settling)
	if not placed:
		if link.state() != "asking":
			_waited = 0.0 if can_place() else _waited + delta
		_seen_for = _seen_for + delta if can_place() else 0.0
		if _by_itself and showing and _seen_for > SETTLES and _still.meant():
			put_down()
	if _pace.tick(delta, link):
		_start_camera()


## The phone hasn't measured the table yet: what its loose points say. And
## when nobody knew of any table, the first one there is.
func _look_under_it() -> void:
	if _guessed:
		var under := DeskTop.under(link)
		if not under.is_empty() and Vector2(anchor.x, anchor.z).distance_to(Vector2((under["at"] as Vector3).x, (under["at"] as Vector3).z)) < DeskTop.REACH:
			_guessed = false
			_slip.y += anchor.y - float(under["height"])
			stands.stand(Vector3(anchor.x, under["height"], anchor.z), stands.facing)
	elif link.level == null:
		link.loose.learn(link)
		link.level = link.loose.height_near(link, anchor, NOT_THAT_TABLE)


# --- Fingers -----------------------------------------------------------------------

## A drag turns the model (and, over the drawn desk, tips the view).
func drag(by: Vector2, screen: Vector2) -> void:
	turn = wrapf(turn - by.x / maxf(screen.y, 1.0) * PI * (1.0 if drawn else -1.0), -PI, PI)
	if drawn:
		tilt = clampf(tilt + by.y / maxf(screen.y, 1.0) * PI * 0.7, TILT_MIN, TILT_MAX)


## A pinch or a wheel: closer in over the drawn desk, a larger model on a
## real table.
func pinch(by: float) -> void:
	near = clampf(near / maxf(by, 0.01), NEAREST, FURTHEST)
	_sized = true
	size = clampf(size * by, TINY, HUGE)


## Two fingers make the model larger and smaller where it stands, turn it
## and push it over the table.
func _input(event: InputEvent) -> void:
	_two.listen(self, event, on and blend >= 0.5, _handle)


func _handle() -> void:
	pinch(_two.larger)
	if drawn or not placed:
		return
	var way: Variant = _two.along(link, _pose, anchor.y, get_viewport().get_visible_rect().size)
	if way != null:
		var here := Vector2(anchor.x, anchor.z)
		var there := TwoFingers.within(here + (way as Vector2), here, _pose.origin, SLIDES_TO)
		stands.stand(Vector3(there.x, anchor.y, there.y), stands.facing)
	turn = wrapf(turn - _two.turned, -PI, PI)
	_two.click(_two.turned, size <= TINY or size >= HUGE)


## A mouse's wheel, or two fingers along a trackpad. True when it was one.
func wheel(event: InputEvent) -> bool:
	var by := TwoFingers.wheel(event)
	if not on or blend < 0.5 or by == 1.0:
		return false
	pinch(by)
	return true


# --- The model, the desk and the picture behind them ---------------------------------

func _build() -> void:
	if _model != null:
		_show_base()
		return
	_model = LowPoly.joint(self, "Model", Vector3.ZERO)
	for id: String in BASES:
		_bases[id] = _build_base(id)
	_build_desk()
	_build_shade()
	_behind = PhonePicture.new()
	add_child(_behind)
	StaticBatch.optimise(_model)
	StaticBatch.optimise(_desk)
	_show_base()


## The wooden base a room stands on, with its brass plate, and on the back
## what people who walk round models deserve.
func _build_base(id: String) -> Node3D:
	var rect := BASES[id] as Rect2
	var base := LowPoly.joint(_model, "Base_" + id, Vector3(rect.get_center().x, -0.1, rect.get_center().y))
	LowPoly.put(base, LowPoly.box(Vector3(rect.size.x, BASE_HIGH * 0.6, rect.size.y), DARK_WOOD.lightened(0.08)),
		Vector3(0, -BASE_HIGH * 0.3, 0))
	LowPoly.put(base, LowPoly.box(Vector3(rect.size.x + 0.5, BASE_HIGH * 0.4, rect.size.y + 0.5), DARK_WOOD),
		Vector3(0, -BASE_HIGH * 0.8, 0))
	var words: Dictionary = data()["plates"][id]
	var front := rect.size.y / 2.0 + 0.01
	LowPoly.put(base, LowPoly.box(Vector3(6.4, BASE_HIGH * 0.46, 0.04), BRASS), Vector3(0, -BASE_HIGH * 0.3, front))
	_words(base, str(words["front"]), Vector3(0, -BASE_HIGH * 0.3, front + 0.03), 0.0, 0.0042)
	# The back wall's outside: a cardboard panel nobody was meant to see.
	var wall := -rect.position.y - rect.size.y / 2.0 + (-4.24)
	LowPoly.put(base, LowPoly.box(Vector3(12.4, 2.0, 0.05), Color("#C9A574")), Vector3(-1.4, 1.75, wall))
	_words(base, str(words["back"]), Vector3(-1.4, 1.75, wall - 0.04), PI, 0.0062)
	return base


func _words(parent: Node3D, text: String, at: Vector3, facing: float, pixel: float) -> void:
	var label := LabStation.label3d(text, 60, DARK_WOOD, pixel)
	label.double_sided = false
	label.position = at
	label.rotation.y = facing
	parent.add_child(label)


## The drawn desk: a table top at the foot of the base, and things on it at
## the size they'd be next to a model. The chai is taller than the walls.
func _build_desk() -> void:
	_desk = LowPoly.joint(self, "Desk", Vector3.ZERO)
	LowPoly.put(_desk, LowPoly.box(Vector3(96, 1.4, 54), WOOD), Vector3(0, -0.7, -4))
	for z in 5:
		LowPoly.put(_desk, LowPoly.box(Vector3(95.8, 0.02, 0.14), WOOD.darkened(0.14)), Vector3(0, 0.0, -22 + z * 10.0))
	# Chai, in a cutting glass, half drunk. It isn't yours.
	var chai := LowPoly.joint(_desk, "Chai", Vector3(18.4, 0, -3.4))
	LowPoly.put(chai, LowPoly.cylinder(1.3, 0.95, 3.4, 10, Color("#DCE9EA")), Vector3(0, 1.7, 0))
	LowPoly.put(chai, LowPoly.cylinder(1.18, 1.18, 0.06, 10, Color("#B9793F")), Vector3(0, 3.42, 0))
	LowPoly.put(chai, LowPoly.torus(1.12, 1.34, Color("#F3FAFA"), 10, 4), Vector3(0, 3.42, 0))
	LowPoly.put(_desk, LowPoly.torus(1.05, 1.25, WOOD.darkened(0.3), 14, 3), Vector3(20.6, 0.01, 1.2), Vector3.ZERO, Vector3(1, 0.1, 1))
	# A pen without its cap, a pad, a strip of tablets with two left.
	var pen := LowPoly.joint(_desk, "Pen", Vector3(4.5, 0.18, 9.4), Vector3(0, 0.35, PI / 2))
	LowPoly.put(pen, LowPoly.cylinder(0.17, 0.17, 4.6, 6, Color("#2F6FB0")), Vector3.ZERO)
	LowPoly.put(pen, LowPoly.cylinder(0.02, 0.16, 0.5, 6, Color("#22282B")), Vector3(0, 2.5, 0))
	var pad := LowPoly.joint(_desk, "Pad", Vector3(-19.5, 0, 2.6), Vector3(0, 0.3, 0))
	LowPoly.put(pad, LowPoly.box(Vector3(5.6, 0.36, 7.6), Color("#F6F3E6")), Vector3(0, 0.18, 0))
	LowPoly.put(pad, LowPoly.box(Vector3(5.6, 0.38, 1.0), Color("#127C80")), Vector3(0, 0.19, -3.3))
	for line in 4:
		LowPoly.put(pad, LowPoly.box(Vector3(4.2, 0.02, 0.08), Color("#8FA1A6")), Vector3(-0.3, 0.37, -1.6 + line * 1.1))
	var strip := LowPoly.joint(_desk, "Tablets", Vector3(-15.0, 0.06, 10.6), Vector3(0, -0.4, 0))
	LowPoly.put(strip, LowPoly.box(Vector3(3.8, 0.08, 1.6), Color("#BFC7CB")), Vector3.ZERO)
	for index in 8:
		var full := index in [2, 7]
		LowPoly.put(strip, LowPoly.cylinder(0.24, 0.28, 0.16 if full else 0.05, 8,
			Color("#F07C5A") if full else Color("#8E989D")), Vector3(-1.4 + (index % 4) * 0.93, 0.1, -0.38 + (index / 4) * 0.76))
	# A stethoscope, put down where nobody will find it in a hurry.
	var steth := LowPoly.joint(_desk, "Steth", Vector3(-13.5, 0.2, -13.0))
	LowPoly.put(steth, LowPoly.torus(3.0, 3.36, Color("#33474D"), 18, 5), Vector3.ZERO)
	LowPoly.put(steth, LowPoly.cylinder(0.75, 0.85, 0.4, 12, Color("#D5DDE0")), Vector3(3.2, 0.05, 2.1))


## The soft shadow under the base on a real table.
func _build_shade() -> void:
	_shade = MeshInstance3D.new()
	_shade.name = "Shade"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_shade.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = load("res://game/world/table_shade.gdshader")
	_shade.material_override = material
	add_child(_shade)


func _show_base() -> void:
	position = room_at
	for id: String in _bases:
		(_bases[id] as Node3D).visible = drawn and id == room
	var rect := BASES[room] as Rect2
	var foot := Vector3(rect.get_center().x, -0.1 - BASE_HIGH, rect.get_center().y)
	_desk.position = foot
	_desk.visible = drawn
	_shade.visible = drawn
	_shade.position = foot + Vector3(0, 0.01, 0)
	_shade.scale = Vector3(rect.size.x + 5.0, 1, rect.size.y + 5.0)
	(_shade.material_override as ShaderMaterial).set_shader_parameter("edge", Vector2(2.4 / (rect.size.x + 5.0), 2.4 / (rect.size.y + 5.0)))


## The walls that hide things from somebody walking round the model, in the
## ward's own space.
func walls() -> Array[AABB]:
	if not drawn:
		return []
	var inside := Rect2(-9.2, -4.2, 18.8, 8.3) if room == "ward" else Rect2(-7.4, -4.2, 14.8, 8.3)
	var found: Array[AABB] = []
	for wall: AABB in [AABB(Vector3(inside.position.x, 0, inside.position.y), Vector3(inside.size.x, 3.2, 0.2)),
			AABB(Vector3(inside.position.x, 0, inside.position.y), Vector3(0.2, 3.2, inside.size.y)),
			AABB(Vector3(inside.end.x - 0.2, 0, inside.position.y), Vector3(0.2, 3.2, inside.size.y))]:
		found.append(AABB(wall.position + room_at, wall.size))
	return found


## The words about the model: story/table.json.
static func data() -> Dictionary:
	return StoryBook.chapter("table")

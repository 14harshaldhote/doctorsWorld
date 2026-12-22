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
## On a real table: how small and how large a pinch makes the model.
const SMALLEST := 0.45
const LARGEST := 2.4
const DESK_SKY := Color("#2A3B40")
const NIGHT_DESK_SKY := Color("#141E22")
const WOOD := Color("#A9744A")
const DARK_WOOD := Color("#5B3A29")
const BRASS := Color("#D8B04C")
## Seconds without a table before the hint changes, and pictures too slow
## to draw in a row before the phone is asked for smaller ones.
const PATIENCE := 12.0
const SLOW_FRAME := 0.027
const SLOW_FOR := 90
## The camera picture is drawn behind the ward on this canvas layer.
const BACKDROP := -10

## Tests and the screenshot tool put a fake camera here before a ward opens.
static var link_override: TableLink

## True while the player has the model out.
var on := false
## True while the model stands on the drawn desk, not a real table.
var drawn := true
## True once the model has been put down on a real table.
var placed := false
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
var anchor := Vector3.ZERO
## Why the drawn desk is out when the phone could have done better: "denied".
var reason := ""
var room := "ward"
var room_at := Vector3.ZERO

var _seat := Transform3D.IDENTITY
var _focus := Vector3.ZERO
var _waited := 0.0
var _slow := 0
var _half := false
var _model: Node3D
var _bases := {}
var _desk: Node3D
var _shade: MeshInstance3D
var _behind: CanvasLayer
var _picture: ColorRect
var _cover: ColorRect
var _fingers := {}


func _init() -> void:
	name = "Tabletop"
	link = link_override if link_override != null else TableLink.new()


func _ready() -> void:
	visible = false


func _exit_tree() -> void:
	link.stop()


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
	_waited = 0.0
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
	_fingers.clear()
	changed.emit()


## Lifts the model off a real table, to be put down somewhere else.
func lift() -> void:
	if on and not drawn:
		placed = false
		_waited = 0.0
		_start_camera()
		changed.emit()


## True while the player is looking for a table: the hospital waits.
func looking() -> bool:
	return on and not drawn and not placed


## True when the model can be put down where the phone is pointing.
func can_place() -> bool:
	return looking() and link.steady and link.spot != null


## Puts the model down. True when it now stands on the table.
func put_down() -> bool:
	if not can_place():
		return false
	anchor = link.spot
	# The open front towards whoever is holding the phone.
	turn = _towards(link.pose.origin - anchor)
	placed = true
	# No need to look for more tables: the phone only follows from here.
	_start_camera()
	changed.emit()
	return true


## What to say while a table is being looked for (story/table.json), or "".
func hint() -> String:
	if not on:
		return ""
	if drawn:
		return "drawn"
	if placed:
		return "lost" if not link.steady else "placed"
	if link.state() == "asking":
		return "asking"
	if can_place():
		return "found"
	return "looking" if _waited < PATIENCE else "slow"


# --- Every frame -----------------------------------------------------------------

## Reads the phone's camera and moves the dive along. The ward calls it
## before placing its own camera. "wanted" is false while a talk, a task or
## a card needs the close shot.
func tick(delta: float, wanted: bool, at: String, centre: Vector3, doctor: Vector3) -> void:
	if at != room or centre != room_at:
		room = at
		room_at = centre
		if _model != null:
			_show_base()
	if on and not drawn:
		_tick_camera(delta)
	var goal := 1.0 if on and wanted else 0.0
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
	if blend <= 0.0:
		_own_lens(camera)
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
		_own_lens(camera)
		camera.fov = lerpf(camera.fov, FitCamera.fitted(LENS, camera.get_viewport().get_visible_rect().size), out)
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = sky.lerp(NIGHT_DESK_SKY if night else DESK_SKY, out)
		return
	if out >= 1.0:
		# Exactly the phone's own lens, or the ward would swim on the table.
		camera.projection = Camera3D.PROJECTION_FRUSTUM
		camera.size = 2.0 * camera.near / float(link.lens[1])
		camera.frustum_offset = Vector2(float(link.lens[2]) * camera.near / float(link.lens[0]),
			float(link.lens[3]) * camera.near / float(link.lens[1]))
	else:
		_own_lens(camera)
		camera.fov = lerpf(camera.fov, rad_to_deg(2.0 * atan(1.0 / float(link.lens[1]))), out)
	environment.background_mode = Environment.BG_CANVAS
	environment.background_canvas_max_layer = BACKDROP
	_cover.color = Color(sky, 1.0 - out)


static func _own_lens(camera: FitCamera) -> void:
	if camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE


## The camera over the drawn desk.
func drawn_seat() -> Transform3D:
	var away := Basis(Vector3.UP, turn) * Vector3(0, sin(tilt), cos(tilt)) * FAR * near
	var at := room_at + _focus
	return Transform3D(Basis.IDENTITY, at + away).looking_at(at)


## The phone's own place, seen from inside the model's scale.
func phone_seat() -> Transform3D:
	var stand := anchor
	var facing := turn
	if not placed:
		if link.spot == null or not link.steady:
			# No table yet: look the other way, so only the room shows.
			return Transform3D(Basis.IDENTITY, room_at + Vector3(0, 900, 0))
		stand = link.spot
		facing = _towards(link.pose.origin - stand)
	var per_metre := SCALE / size
	var back := Basis(Vector3.UP, -facing)
	var base := BASES[room] as Rect2
	var middle := room_at + Vector3(base.get_center().x, -0.1 - BASE_HIGH, base.get_center().y)
	return Transform3D(back * link.pose.basis.orthonormalized(), middle + back * (link.pose.origin - stand) * per_metre)


## The turn that faces the model's open front along a direction.
static func _towards(direction: Vector3) -> float:
	return atan2(direction.x, direction.z)


func _start_camera() -> void:
	link.start(get_viewport().get_visible_rect().size * maxf(1.0, get_viewport().get_stretch_transform().get_scale().x),
		2 if _half else 1, not placed)


func _tick_camera(delta: float) -> void:
	match link.state():
		"denied", "unsupported":
			# No camera, no problem: the drawn desk.
			reason = "denied" if link.state() == "denied" else ""
			link.stop()
			drawn = true
			placed = true
			_show_base()
			changed.emit()
			return
	if link.poll():
		var shader := _picture.material as ShaderMaterial
		var back := link.crop.affine_inverse()
		shader.set_shader_parameter("luma", link.luma)
		shader.set_shader_parameter("chroma", link.chroma)
		shader.set_shader_parameter("across", back.x)
		shader.set_shader_parameter("down", back.y)
		shader.set_shader_parameter("corner", back.origin)
		shader.set_shader_parameter("ready", true)
	if not placed:
		_waited = 0.0 if can_place() else _waited + delta
	# An older phone that can't keep up gets smaller pictures, not fewer.
	_slow = _slow + 1 if delta > SLOW_FRAME and FrameBudget.target() > 30 else maxi(0, _slow - 2)
	if _slow > SLOW_FOR and not _half:
		_half = true
		_start_camera()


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
	size = clampf(size * by, SMALLEST, LARGEST)


## Takes the touches and wheels that belong to the model. True when two
## fingers are at work, so the first one isn't taken for a drag.
func finger(event: InputEvent) -> bool:
	if not on or blend < 0.5:
		_fingers.clear()
		return false
	if event is InputEventMagnifyGesture:
		pinch((event as InputEventMagnifyGesture).factor)
		return true
	if event is InputEventPanGesture:
		pinch(exp(-(event as InputEventPanGesture).delta.y * 0.05))
		return true
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var wheel := event as InputEventMouseButton
		if wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			pinch(1.06 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.06)
			return true
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_fingers[touch.index] = touch.position
		else:
			_fingers.erase(touch.index)
	elif event is InputEventScreenDrag:
		var move := event as InputEventScreenDrag
		if _fingers.size() == 2 and _fingers.has(move.index):
			var other := Vector2.ZERO
			for index: int in _fingers:
				if index != move.index:
					other = _fingers[index]
			var before := (_fingers[move.index] as Vector2).distance_to(other)
			var after := move.position.distance_to(other)
			if before > 1.0:
				pinch(after / before)
		_fingers[move.index] = move.position
	return _fingers.size() >= 2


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
	_behind = CanvasLayer.new()
	_behind.name = "Behind"
	_behind.layer = BACKDROP
	_behind.visible = false
	add_child(_behind)
	_picture = ColorRect.new()
	_picture.name = "Picture"
	var shader := ShaderMaterial.new()
	shader.shader = load("res://game/world/table_picture.gdshader")
	_picture.material = shader
	_cover = ColorRect.new()
	_cover.name = "Cover"
	for rect: ColorRect in [_picture, _cover]:
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiKit.fill(rect)
		_behind.add_child(rect)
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
		(_bases[id] as Node3D).visible = id == room
	var rect := BASES[room] as Rect2
	var foot := Vector3(rect.get_center().x, -0.1 - BASE_HIGH, rect.get_center().y)
	_desk.position = foot
	_desk.visible = drawn
	_shade.position = foot + Vector3(0, 0.01, 0)
	_shade.scale = Vector3(rect.size.x + 5.0, 1, rect.size.y + 5.0)
	(_shade.material_override as ShaderMaterial).set_shader_parameter("edge", Vector2(2.4 / (rect.size.x + 5.0), 2.4 / (rect.size.y + 5.0)))


## The walls that hide things from somebody walking round the model, in the
## ward's own space.
func walls() -> Array[AABB]:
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

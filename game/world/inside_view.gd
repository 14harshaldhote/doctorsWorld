class_name InsideView
extends Node3D
## The doctor's own eyes in the operating theatre (1.35.0), at life size.
## On an iPhone or iPad with the camera allowed, the theatre stands on the
## player's own floor and the phone is their eyes: they walk, turn and lean,
## and the theatre stays where it is (TableLink). Anywhere else the theatre
## has its own walls, a drag turns the head and the round pad, the keys or a
## tap on a sign does the walking. The game is the same in both.
##
## Places here are the theatre's own: the operating table's foot is the
## origin, the patient lies along x and the doctor stands at +z.

signal changed

## How high the eyes are on the drawn floor, and the least they may be in a
## real room, so somebody playing from the sofa still looks down at the table.
const EYES := 1.62
const LOWEST := 1.5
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
## The theatre goes down this near the player: the bit of floor they cleared.
const PLACE_WITHIN := 2.4
## Seconds without its place in the room before the theatre makes way.
const LOST_FOR := 0.4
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
## True once the theatre stands on a real floor.
var placed := false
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
## True for a player in a chair: the phone turns the head in the drawn one.
var seated := false
var _seat_pose: Variant = null
var _seat_yaw := 0.0
var _lean := Vector3.ZERO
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
## 0 in the usual shot, 1 behind the doctor's own eyes.
var blend := 0.0
## Where the doctor stands (x, z) and where they look, on the drawn floor.
var spot := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
## In a real room: where the theatre stands and which way it faces, how far
## a tap on a sign has moved the doctor in it, and how much it was raised.
var stands := RoomAnchor.new()
var anchor: Vector3:
	get:
		return stands.at
var facing: float:
	get:
		return stands.facing
var slide := Vector3.ZERO
var raised := 0.0
## Where the furniture and the people let the doctor walk.
var ground: WalkArea
## How far the doctor's eyes are below where they stand: sitting down, in the
## drawn one (metres).
var sunk := 0.0
## 0 standing, 1 walking: how much the view and the hands bob.
var walking := 0.0
var steps := 0.0

var _path := PackedVector2Array()
var _look: Variant = null
var _waited := 0.0
var _slow := 0
var _half := false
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


# --- In and out -------------------------------------------------------------------

func open(at: Vector3, look: Vector3) -> void:
	if on:
		return
	on = true
	reason = ""
	drawn = not link.supported()
	placed = drawn
	slide = Vector3.ZERO
	raised = 0.0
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


## The floor is clear: the camera may start.
func begin() -> void:
	RoomGuard.agreed = true
	if held:
		held = false
		_start_camera()
		changed.emit()


## The floor the theatre stands on, from its own places to the room's.
func floor_plan() -> Transform2D:
	return FloorFit.plan(Vector2(anchor.x, anchor.z), facing)


## For whoever stays in their chair: the theatre with its own walls, and the
## phone is a window into it. Turning and leaning with it looks round; the
## signs do the walking.
func sit() -> void:
	RoomGuard.agreed = true
	use_drawn()
	seated = true
	_seat_pose = null
	_start_camera()


## The theatre with its own walls after all.
func use_drawn() -> void:
	held = false
	seated = false
	link.stop()
	drawn = true
	placed = true
	guard.carry_on()
	if _behind != null:
		_behind.see_through(link, 0.0)
	changed.emit()


func shut() -> void:
	if not on:
		return
	on = false
	lamps.give_back()
	_show_only(_masked, 0)
	link.stop()
	stop_walking()
	if _behind != null:
		_behind.see_through(link, 0.0)
	changed.emit()


## Picks the theatre up off a real floor, to be put down somewhere else.
func lift() -> void:
	if on and not drawn:
		placed = false
		slide = Vector3.ZERO
		_waited = 0.0
		_look_afresh()
		_start_camera()
		changed.emit()


func _look_afresh() -> void:
	_sure = false
	_uneven = false
	_looked = 0.0
	_bumps = 0.0
	_stood = 0.0
	trusted = false
	stands.forget()
	fit.forget()
	if _plan == null and not drawn:
		_plan = FloorPlan.new(fit.needs)
		add_child(_plan)


## True while a clear bit of floor is being looked for: the operation waits.
func looking() -> bool:
	return on and not drawn and not placed


## True while the phone has lost its place in the room, when the theatre
## could be drawn anywhere: only the room shows, and the operation waits.
func lost() -> bool:
	return on and not drawn and placed and _lost > LOST_FOR


## True when the phone points at something flat that is a table, not a floor.
func on_a_table() -> bool:
	return looking() and link.steady and link.spot != null and (link.pose.origin.y - (link.spot as Vector3).y < FLOOR_FROM
		or RoomMap.is_raised(link, link.spot))


## True when the floor it points at is across the room: the theatre would
## stand where nobody has cleared.
func too_far() -> bool:
	return looking() and link.steady and link.spot != null \
		and Vector2(link.pose.origin.x - (link.spot as Vector3).x, link.pose.origin.z - (link.spot as Vector3).z).length() > PLACE_WITHIN


func _floor_ahead() -> bool:
	return looking() and link.steady and link.spot != null and not on_a_table() and not too_far()


## True while the phone sees a floor and is still working out how high it is
## and how far it goes.
func measuring() -> bool:
	return _floor_ahead() and not can_place()


## True when the floor is seen, and something stands wherever a bed would.
func crowded() -> bool:
	return measuring() and _sure and fit.crowded()


## True when they are outdoors and the ground there is a slope, long grass
## or a heap of leaves: a table wouldn't stand still on it.
func uneven() -> bool:
	return RoomGuard.outside and measuring() and _uneven


## True when the ground turned out not to be flat after all, soon after the
## table was put on it.
func bumpy() -> bool:
	return placed and not drawn and not trusted and _bumps >= BUMPY_FOR


func can_place() -> bool:
	return _floor_ahead() and _sure and ((fit.good() and not (_uneven and RoomGuard.outside)) or (trusted and fit.ready))


## Seconds a floor has been looked for, for whoever has to help.
func waited() -> float:
	return _waited


## The player has looked for themselves and there is room.
func trust() -> void:
	trusted = true


## Stands the operating table where the phone points, the doctor's side
## towards whoever holds it.
func put_down() -> bool:
	if not can_place():
		return false
	_aim_at_floor()
	placed = true
	_start_camera()
	changed.emit()
	return true


## Where the bed would stand: where the phone points, or as near to that as
## there is room for it.
func _aim_at_floor() -> void:
	stands.aim(link)
	if fit.ready:
		stands.stand(Vector3(fit.at.x, stands.at.y, fit.at.y), fit.facing)
	tall = link.pose.origin.y - anchor.y
	raised = maxf(0.0, LOWEST - tall)


## What to say about the floor or how to get about (story/inside.json).
func hint() -> String:
	if not on:
		return ""
	if drawn:
		return "drawn"
	if placed:
		return "placed" if link.steady else "lost"
	if link.state() == "asking":
		return "asking"
	if can_place():
		return "found"
	if on_a_table():
		return "raised"
	if too_far():
		return "far"
	if measuring():
		return "crowded" if crowded() else "uneven" if _sure and uneven() else "measuring"
	return "looking" if _waited < TableView.PATIENCE else "slow"


# --- The eyes ---------------------------------------------------------------------

## The doctor's eyes, in the theatre's own places.
func eyes() -> Transform3D:
	if drawn:
		var bob := 0.0 if GameSettings.current.reduce_motion else walking
		var sway := Vector3(sin(steps * PI) * 0.012, (absf(sin(steps * PI)) - 0.6) * 0.028, 0) * bob
		var turned := Basis.from_euler(Vector3(pitch, yaw, sin(steps * PI) * 0.008 * bob))
		return Transform3D(turned, spot + _lean + Vector3(0, EYES - sunk, 0) + Basis(Vector3.UP, yaw) * sway)
	if not placed:
		if not _floor_ahead():
			# No floor yet: look at nothing, so only the player's room shows.
			return Transform3D(Basis.IDENTITY, Vector3(0, 900, 0))
		_aim_at_floor()
	var back := Basis(Vector3.UP, -facing)
	return Transform3D(back * link.pose.basis.orthonormalized(),
		back * (link.pose.origin - anchor) + slide + Vector3(0, raised, 0))


## Where the doctor stands (on the floor).
func feet() -> Vector3:
	if drawn:
		return spot
	var at := eyes().origin
	return Vector3(at.x, 0, at.z)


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
	if seated:
		_seat_yaw -= by.x / maxf(screen.y, 1.0) * PI * 0.55
	yaw = wrapf(yaw - by.x / maxf(screen.y, 1.0) * PI * 0.55, -PI, PI)
	pitch = clampf(pitch - by.y / maxf(screen.y, 1.0) * PI * 0.45, LOOK_DOWN, LOOK_UP)


## Walks for a moment: ahead is -y, right is +x, as on the pad.
func walk(by: Vector2, delta: float) -> void:
	if by.length() < 0.05 or not on or looking():
		return
	stop_walking()
	var heading := yaw if drawn else _heading()
	var way := Basis(Vector3.UP, heading) * Vector3(by.x, 0, by.y).limit_length(1.0)
	_step(Vector2(way.x, way.z) * PACE * delta, delta)


## Walks to a place by itself and looks at a point there (a tap on a sign).
## In a real room the theatre moves past the doctor instead.
func go_to(at: Vector3, look: Vector3) -> void:
	if looking():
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
		slide += Vector3(to.x - at.x, 0, to.y - at.y)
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
	if seated:
		_tick_seat()
	if not drawn:
		_tick_camera(delta)
	if _plan != null:
		_plan.visible = looking() and _floor_ahead()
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
		_behind.visible = not drawn and blend > 0.0


## Puts the camera behind the eyes, over the scene's own shot.
func hold(camera: FitCamera, environment: Environment, sky: Color) -> void:
	if blend <= 0.0:
		return
	var out := smoothstep(0.0, 1.0, blend)
	var usual := camera.global_transform.translated_local(Vector3(camera.h_offset, 0, 0))
	var seat := global_transform * eyes()
	camera.h_offset = 0.0
	var plan := 1 << (FloorPlan.LAYER - 1)
	if looking() and not can_place():
		# While there is no room for the bed yet only the squares on the
		# floor are drawn, so the player looks at their floor.
		_show_only(camera, plan)
	else:
		_show_only(camera, only | plan if only != 0 and not drawn else 0)
	camera.global_transform = Transform3D(
		Basis(usual.basis.get_rotation_quaternion().slerp(seat.basis.get_rotation_quaternion(), out)),
		usual.origin.lerp(seat.origin, out) if placed else seat.origin)
	if drawn:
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


## Half the picture is plenty for a phone that is hot or slow.
func halve() -> void:
	if not _half:
		_half = true
		_start_camera()


## Gives the camera and the background back.
static func let_go(camera: FitCamera, environment: Environment, sky: Color) -> void:
	PhonePicture.own_lens(camera)
	camera.designed_fov = camera.designed_fov
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = sky


func _start_camera() -> void:
	link.start(get_viewport().get_visible_rect().size * maxf(1.0, get_viewport().get_stretch_transform().get_scale().x),
		2 if _half or seated else 1, not placed, anchor)


## The phone in the hands of somebody sitting down: it turns their head,
## and leans it a little.
func _tick_seat() -> void:
	if not link.poll() or not link.steady:
		return
	var turned := link.pose.basis.get_euler()
	if _seat_pose == null or not _path.is_empty() or _look != null:
		# A sign has taken them somewhere: the phone goes on from there.
		_seat_pose = link.pose
		_seat_yaw = yaw - turned.y
		if _path.is_empty() and _look == null:
			pitch = clampf(turned.x, LOOK_DOWN, LOOK_UP)
		return
	yaw = wrapf(_seat_yaw + turned.y, -PI, PI)
	pitch = clampf(turned.x, LOOK_DOWN, LOOK_UP)
	_lean = (Basis(Vector3.UP, _seat_yaw) * (link.pose.origin - (_seat_pose as Transform3D).origin)).limit_length(0.45)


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
		if placed:
			stands.follow(link, _since)
			room.learn(link, anchor.y)
			_stood += _since
			if RoomGuard.outside and _stood < BUMPS_SHOW_BY:
				_bumps = _bumps + _since if RoomMap.is_uneven(link, anchor) else 0.0
			if link.steady:
				room.trod(RoomGuard.standing(link.pose))
		else:
			link.spot = RoomMap.settle(link)
			_sure = stands.sure(link, _since) and (_looked >= LOOK_OUTSIDE or not RoomGuard.outside)
			if _floor_ahead():
				_looked += _since
				room.learn(link, (link.spot as Vector3).y)
				room.trod(RoomGuard.standing(link.pose))
				var spot_now := link.spot as Vector3
				_uneven = RoomMap.is_uneven(link, spot_now)
				var back := link.pose.origin - spot_now
				if not is_nan(fit.head):
					fit.walls = RoomMap.walls(link, spot_now.y)
				fit.think(room, Vector2(spot_now.x, spot_now.z), atan2(back.x, back.z))
				_plan_in -= _since
				if _plan_in <= 0.0:
					_plan_in = 0.15
					_aim_at_floor()
					_plan.show_floor(room, FloorFit.plan(Vector2(anchor.x, anchor.z), facing))
		_since = 0.0
	if not placed:
		_waited = 0.0 if can_place() else _waited + delta
	elif guard.stopped.is_empty():
		guard.tick(link.pose, anchor, tall, link.lux, link.steady, delta, room)
	else:
		guard.watch(link.pose, link.steady, delta)
	_lost = 0.0 if link.steady or not placed else _lost + delta
	# Quick to clear the view, slow to fill it again.
	var through := 0.0
	if placed:
		through = 1.0 if lost() else guard.see_through()
	_through = move_toward(_through, through, delta * (6.0 if through > _through else 1.6))
	people.watch(link, delta, anchor.y if placed else -INF)
	_behind.see_through(link, _through, people.shown(link) if placed else ([] as Array[Rect2]))
	_slow = _slow + 1 if delta > TableView.SLOW_FRAME and FrameBudget.target() > 30 else maxi(0, _slow - 2)
	if _slow > TableView.SLOW_FOR:
		halve()

extends SceneTree
## Where everything in the AR scenes is seen from, in degrees, without a
## phone (docs/DEVELOPMENT.md, "Viewing angle"):
##
##   godot --headless --path . -s res://tools/angle_check.gd [-- theatre casualty round table]
##
## For every scene, on a short and on a long screen, with the phone held at
## the heights people hold one: how big the scene comes, how far the phone
## has to be tilted to have the wound (or the patient) and everybody's face
## in one picture, and what doesn't fit. "BAD" is out of the limits below.

const Screens := preload("res://tools/screenshots.gd")
const STEP := 1.0 / 30.0
const SIZES := {"16:9": Vector2(1334, 750), "19.5:9": Vector2(2532, 1170)}
## Metres over a table for somebody who sits, and over the floor for
## somebody who stands.
const SITTING := [0.30, 0.42, 0.75]
const STANDING := [1.05, 1.23, 1.50]
## How far down the phone may have to look for it, and how much of the
## picture's height it all may take.
const DOWN_SMALL := [27.0, 48.0]
const DOWN := [5.0, 25.0]
const FULL := 0.93
## What has to be touched is seen from at least this far over it.
const OVER := 20.0
const STEEPEST := 58.0
## The ward on a table takes at least this share of the picture's width.
const SMALLEST_ACROSS := 0.5

var _phone: FakeTableLink
var _screen := Vector2.ZERO
var _scene: Node
var _bad := 0


func _initialize() -> void:
	SettingsPanel.save_path = ""
	WardFeelings.hold = true
	RoomGuard.agreed = true
	_go.call_deferred()


func _go() -> void:
	var wanted := OS.get_cmdline_user_args()
	for which: String in ["theatre", "casualty", "round"]:
		if not wanted.is_empty() and not which in wanted:
			continue
		for sits: bool in [true, false]:
			for name: String in SIZES:
				for high: float in SITTING if sits else STANDING:
					await _look_at(which, sits, name, high)
	if wanted.is_empty() or "table" in wanted:
		for name: String in SIZES:
			for high: float in SITTING:
				for deep: float in [0.6, 1.1]:
					await _look_at_the_table(name, high, deep)
	print("%d out of the limits" % _bad)
	quit(1 if _bad > 0 else 0)


func _look_at(which: String, sits: bool, screen: String, high: float) -> void:
	seed(7)
	RoomGuard.sitting = sits
	RoomGuard.on_feet = 0.0
	WardTalk.hold = which == "casualty"
	_phone = FakeTableLink.new()
	_phone.said = "seeing"
	_screen = SIZES[screen]
	_phone.flat = Rect2(-0.8, -1.2, 1.6, 1.1) if sits else Rect2(-3, -4, 6, 5)
	TableView.link_override = _phone
	_phone.at = Transform3D(Basis.IDENTITY, Vector3(0, high, 0)).looking_at(Vector3(0, 0, -high * 1.3))
	var view := await _open(which)
	if view == null:
		print("%s: nothing came" % which)
		_bad += 1
		return
	for frame in 240:
		if view.placed:
			break
		_tick()
	for frame in 60:
		_tick()
	await process_frame
	_tell(which, sits, screen, high, view)
	root.remove_child(_scene)
	_scene.free()


## Ward 4 on a desk and on a dining table: all of it in one picture, looked
## down at the way a model is.
func _look_at_the_table(screen: String, high: float, deep: float) -> void:
	seed(7)
	_phone = FakeTableLink.new()
	_phone.said = "seeing"
	_screen = SIZES[screen]
	_phone.flat = Rect2(-deep, -0.1 - deep, deep * 2.0, deep)
	TableView.link_override = _phone
	_phone.at = Transform3D(Basis.IDENTITY, Vector3(0, high, 0)).looking_at(Vector3(0, 0, -high * 1.2))
	GameSettings.current.bedside = false
	var ward := Ward.new(Screens.sample_profile_on_ward(7, ["beds_checked", "casualty_intro", "rider_treated"]))
	_scene = ward
	root.add_child(ward)
	ward.set_process(false)
	await process_frame
	Autoplay.until(ward, func() -> bool: return ward.mode == "walk", Autoplay.pick_tones(["Honest", "Calm"]))
	ward.tabletop.toggle()
	var view := ward.tabletop.view
	for frame in 300:
		_tick()
	var seat := view.phone_seat()
	var base := view.footprint
	var middle := view.room_at + Vector3(base.get_center().x, 0, base.get_center().y)
	# The phone turned to its middle, and where the corners are in the
	# picture then, as shares of it.
	var aimed := Transform3D(Basis.IDENTITY, seat.origin).looking_at(middle)
	var most := Vector2.ZERO
	for corner: Vector2 in [base.position, base.end, Vector2(base.position.x, base.end.y), Vector2(base.end.x, base.position.y)]:
		for up: float in [0.0, 1.8]:
			var at := aimed.affine_inverse() * (view.room_at + Vector3(corner.x, up, corner.y))
			most = most.max(Vector2(absf(at.x) * float(view.link.lens[0]), absf(at.y) * float(view.link.lens[1])) / maxf(-at.z, 0.01))
	var over := -_angles(middle - seat.origin).y
	var bad := PackedStringArray()
	if not view.placed:
		bad.append("not down")
	# A desk that ends close to somebody on their feet has to be looked down at.
	if over < DOWN_SMALL[0] or over > (DOWN_SMALL[1] if deep > 1.0 else STEEPEST):
		bad.append("tilt")
	if most.x > 1.0 or most.y > 1.0:
		bad.append("cut off")
	elif most.x < SMALLEST_ACROSS:
		bad.append("too small")
	_bad += 1 if not bad.is_empty() else 0
	var across := base.size.x / TableView.SCALE * view.size
	print("table    %.1f m deep %-7s phone %.2f m  %d cm wide  %.2f m off  tilt %2d down  fills %3d%% across  %3d%% up  %s" % [deep, screen, high,
		roundi(across * 100.0), Vector2(seat.origin.x - middle.x, seat.origin.z - middle.z).length() / (TableView.SCALE / view.size),
		roundi(over), roundi(most.x * 100.0), roundi(most.y * 100.0), "BAD " + ", ".join(bad) if not bad.is_empty() else "ok"])
	root.remove_child(_scene)
	_scene.free()


func _tick() -> void:
	# The game asks for a picture as large as its own window.
	_phone.screen = _screen
	_phone.take(false)
	_scene.call("update", STEP)


func _open(which: String) -> InsideView:
	if which == "theatre":
		var doctor := PlayerProfile.new()
		doctor.name = "Kabir Mehta"
		doctor.created = true
		doctor.opening_seen = true
		GameSettings.current.inside = true
		var theatre := PracticeTheatre.new(doctor)
		theatre.next_seed = 3
		_scene = theatre
		root.add_child(theatre)
		theatre.set_process(false)
		await process_frame
		return (theatre.view as OperationView).inside.view
	GameSettings.current.bedside = which == "round"
	var ward := Ward.new(Screens.sample_profile_on_ward(7, ["beds_checked", "casualty_intro", "rider_treated"]))
	_scene = ward
	root.add_child(ward)
	ward.set_process(false)
	await process_frame
	if which == "casualty":
		Screens._into_casualty(ward)
		for frame in 30:
			_tick()
		await process_frame
		var patient := ward.shift.make_patient("renal_colic")
		patient.worsens = 0.0
		ward.shift.patients.append(patient)
		ward.see_patient(patient)
	else:
		Autoplay.skip_to(ward, "joseph")
		ward.player.position = ward.bed(ward._go_place()).mark("side")
		ward.go_to(ward._go_place())
	for frame in 1200:
		_tick()
		if which == "casualty" and ward.panel != null and ward.panel.button("Bedside") != null:
			ward.panel.button("Bedside").pressed.emit()
		var beds := _scene.find_children("*", "InsideView", true, false).filter(func(view: Node) -> bool: return (view as InsideView).on)
		if not beds.is_empty():
			return beds[0]
		if frame % 15 == 14:
			await process_frame
	return null


func _tell(which: String, sits: bool, screen: String, high: float, view: InsideView) -> void:
	var place := (view.get_parent() as Node3D).global_transform
	var eye := view.eyes().origin
	var touch := InsideTheatre.WOUND if which == "theatre" else InsideBed.CHEST
	var over := -_angles(touch - eye).y
	# A model is there to be seen whole, down to the nearest feet.
	var low := _angles(Vector3(touch.x, 0, 0.4) - eye).y if sits else -over
	var top := low
	var left := _angles(touch - eye).x
	var right := left
	var names := []
	var patient := (view.get_parent() as InsideBed).body() if view.get_parent() is InsideBed else null
	for rig: AvatarRig in _scene.find_children("*", "AvatarRig", true, false):
		if not rig.is_visible_in_tree() or rig.global_position.distance_to(view.global_position) > 4.0 or not _drawn(rig, view.only):
			continue
		if rig == patient:
			continue
		var at := _angles(place.affine_inverse() * (rig.face_point() + Vector3(0, 0.22, 0)) - eye)
		names.append("%s %d/%d" % [rig.name.left(10), roundi(at.x), roundi(at.y)])
		top = maxf(top, at.y)
		left = minf(left, at.x)
		right = maxf(right, at.x)
	var tall := rad_to_deg(2.0 * atan(1.0 / float(view.link.lens[1])))
	var wide := rad_to_deg(2.0 * atan(1.0 / float(view.link.lens[0])))
	var middle := -(low + top) / 2.0
	var limits: Array = DOWN_SMALL if sits else DOWN
	var bad := PackedStringArray()
	if not view.placed:
		bad.append("not down")
	if middle < limits[0] or middle > limits[1]:
		bad.append("tilt")
	if top - low > tall * FULL:
		bad.append("too high")
	if over < OVER:
		bad.append("too flat")
	if sits and right - left > wide:
		bad.append("too wide")
	_bad += 1 if not bad.is_empty() else 0
	print("%-8s %-8s %-7s phone %.2f m  1:%-4.1f  %.2f m off  tilt %2d down  %2d of %2d high  %2d of %2d wide  touched from %2d  %s" % [which,
		"sitting" if sits else "standing", screen, high, view.size if view.small else view.smaller(),
		Vector2(eye.x - touch.x, eye.z - touch.z).length() / (view.size if view.small else view.smaller()),
		roundi(middle), roundi(top - low), roundi(tall), roundi(right - left), roundi(wide), roundi(over),
		"BAD " + ", ".join(bad) if not bad.is_empty() else "ok"])
	if OS.is_stdout_verbose() or not bad.is_empty():
		print("         ", "  ".join(names))


## True for somebody the camera draws in the player's room (InsideView.only).
static func _drawn(rig: AvatarRig, layers: int) -> bool:
	return layers == 0 or rig.find_children("*", "VisualInstance3D", true, false).any(func(part: Node) -> bool:
		return (part as VisualInstance3D).layers & layers != 0)


## Degrees to the right and up of level, seen from the phone, for somebody
## who faces the wound.
static func _angles(way: Vector3) -> Vector2:
	return Vector2(rad_to_deg(atan2(way.x, -way.z)), rad_to_deg(atan2(way.y, Vector2(way.x, way.z).length())))

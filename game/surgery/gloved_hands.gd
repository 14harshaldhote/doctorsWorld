class_name GlovedHands
extends Node3D
## The doctor's own hands at life size, seen from their own eyes (1.35.0):
## they rest low in view, trail a little when the head turns, reach for a
## tool on the trolley, and go to the wound when there is work for them.
## Where they work is the operating table's business (its small hands, not
## shown here, still press on the skin); these only follow it.

const GLOVE := OperatingTable.GLOVE
const SLEEVE := Color("#6E9FD1")
const REST := {"L": Vector3(-0.21, -0.17, -0.5), "R": Vector3(0.2, -0.15, -0.5)}
const REST_TURN := {"L": Vector3(0.4, -0.36, 0.12), "R": Vector3(0.45, 0.32, -0.12)}
## How the working hand and what it holds are turned over the wound.
const WORK_TURN := Vector3(-0.1, 0.5, -0.15)
const WORK_SIZE := 0.86
const HELD_SIZE := 1.3
const FINGERTIPS := Vector3(0, -0.016, -0.115)
## The right elbow, seen from the eyes (turned with the head, never nodded),
## and how low it may come beside whatever the hand is doing.
const ELBOW := Vector3(0.27, -0.52, 0.08)
const ELBOW_OVER := 0.08
## Where the sleeve starts and how long it was cut.
const WRIST := 0.07
const MOST_BEND := 0.75
const SLEEVE_LONG := 0.42

var held := ""
## 0 resting, 1 at the wound; and how far out to the trolley.
var working := 0.0
var reaching := 0.0
## 1 while the right hand is held down at the doctor's side: nothing sharp
## is held up at a real person.
var lowered := 0.0
var lower := false
## True in the player's own room: their hands hold a phone, so only a hand
## that does something is there to see.
var only_busy := false

## Seconds of an empty hand after something slipped out of it.
const EMPTY_FOR := 1.6

var _hand := {}
var _empty := 0.0
var _tool: Node3D
var _trail := Basis.IDENTITY
var _trailing := false


func _init() -> void:
	name = "GlovedHands"
	for side: String in ["L", "R"]:
		_hand[side] = _build(side)
		add_child(_hand[side])


func _build(side: String) -> Node3D:
	var hand := Node3D.new()
	hand.name = "Glove" + side
	var out := 1 if side == "L" else -1
	LowPoly.put(hand, LowPoly.box(Vector3(0.08, 0.03, 0.09), GLOVE), Vector3(0, 0, -0.01))
	for finger in 4:
		var across := -0.028 + finger * 0.0187
		LowPoly.put(hand, LowPoly.box(Vector3(0.017, 0.019, 0.045), GLOVE), Vector3(across, -0.004, -0.07))
		LowPoly.put(hand, LowPoly.box(Vector3(0.0165, 0.018, 0.035), GLOVE.darkened(0.03)), Vector3(across, -0.014, -0.102),
			Vector3(-0.55, 0, 0))
	LowPoly.put(hand, LowPoly.box(Vector3(0.021, 0.021, 0.055), GLOVE), Vector3(0.048 * out, 0, -0.04), Vector3(0, 0.5 * out, 0))
	LowPoly.put(hand, LowPoly.cylinder(0.042, 0.04, 0.05, 10, GLOVE.darkened(0.05)), Vector3(0, 0, 0.055), Vector3(PI / 2, 0, 0))
	LowPoly.put(hand, LowPoly.cylinder(0.047, 0.047, 0.02, 10, SLEEVE.darkened(0.12)), Vector3(0, -0.002, 0.075), Vector3(PI / 2, 0, 0))
	var sleeve := LowPoly.joint(hand, "Sleeve", Vector3(0, -0.005, WRIST))
	LowPoly.put(sleeve, LowPoly.cylinder(0.045, 0.062, SLEEVE_LONG, 10, SLEEVE), Vector3(0, 0, SLEEVE_LONG / 2.0), Vector3(PI / 2, 0, 0))
	return hand


## Runs a sleeve from the wrist to the elbow, and past it, wherever that is:
## an arm that is held out never ends in mid air.
func _reach_elbow(hand: Node3D, elbow: Vector3) -> void:
	var sleeve := hand.get_node("Sleeve") as Node3D
	var way := hand.transform.affine_inverse() * elbow - sleeve.position
	var straight := Vector3.BACK
	# A wrist bends only so far.
	var bend := straight.angle_to(way)
	if bend > 0.001:
		way = straight.slerp(way.normalized(), minf(1.0, MOST_BEND / bend)) * way.length()
	sleeve.basis = Basis.looking_at(-way.normalized()) * Basis.from_scale(Vector3(1, 1, maxf(1.0, way.length() / SLEEVE_LONG)))


## Holds an instrument, or nothing ("").
func take(instrument: String) -> void:
	if instrument == held:
		return
	held = instrument
	if _tool != null:
		_tool.queue_free()
		_tool = null
	if held.is_empty():
		return
	_tool = Instruments.make(held)
	_tool.scale = Vector3.ONE * HELD_SIZE
	(_hand["R"] as Node3D).add_child(_tool)
	_hold(0.0)


## The tool lies along the hand when carried and points down at work.
func _hold(down: float) -> void:
	if _tool == null:
		return
	_tool.rotation = Vector3(lerpf(-0.12, -0.55, down), 0.12, 0)
	_tool.position = Vector3(0.022, lerpf(-0.022, -0.012, down), lerpf(-0.13, -0.158, down))


## Something has slipped out: the hand is empty until it is given another.
func fumble() -> void:
	_empty = EMPTY_FOR
	if _tool != null:
		_tool.visible = false


func fumbling() -> bool:
	return _empty > 0.0


## Where the thing in the hand is, in the theatre's own places.
func tool_place() -> Transform3D:
	var hand := (_hand["R"] as Node3D).transform
	return Transform3D(hand.basis.orthonormalized(), hand * (_tool.position if _tool != null else FINGERTIPS))


## Where the working tip is in the right hand's own space.
func _tip() -> Vector3:
	if _tool == null:
		return FINGERTIPS
	return _tool.transform * Vector3(0, 0, -float(Instruments.TIPS.get(held, 0.07)))


## Puts the hands where they belong this frame. eyes: the doctor's eyes and
## walking: how fast they go (InsideView). at_wound and on_tray: the point
## the hand works at or reaches for, or null.
func follow(eyes: Transform3D, steps: float, walking: float, at_wound: Variant, on_tray: Variant, delta: float) -> void:
	var facing := eyes.basis.orthonormalized()
	_trail = _trail.slerp(facing, clampf(delta * 9.0, 0.0, 1.0)) if _trailing and delta > 0.0 else facing
	_trailing = true
	var seat := Transform3D(facing.slerp(_trail, 0.3), eyes.origin)
	var calm := 0.0 if GameSettings.current.reduce_motion else walking
	var sway := Vector3(sin(steps * PI) * 0.006, absf(sin(steps * PI)) * 0.008, 0) * calm
	if _empty > 0.0:
		_empty -= delta
		if _empty <= 0.0 and _tool != null:
			_tool.visible = true
	working = move_toward(working, 1.0 if at_wound != null else 0.0, delta * 4.0)
	reaching = move_toward(reaching, 1.0 if on_tray != null else 0.0, delta * 3.2)
	# Down at once, and up again without hurry.
	lowered = move_toward(lowered, 1.0 if lower else 0.0, delta * (7.0 if lower else 2.0))
	var work := smoothstep(0.0, 1.0, working)
	var reach := smoothstep(0.0, 1.0, reaching)
	_hold(maxf(work, reach))
	var left := seat * Transform3D(Basis.from_euler(REST_TURN["L"]), (REST["L"] as Vector3) - sway - Vector3(0, 0.05 * work, 0))
	(_hand["L"] as Node3D).transform = left
	var right := seat * Transform3D(Basis.from_euler(REST_TURN["R"]), (REST["R"] as Vector3) + sway)
	if on_tray != null:
		_last_tray = on_tray
	if at_wound != null:
		_last_wound = at_wound
	if reach > 0.0:
		var way := _last_tray - eyes.origin
		way.y = 0.0
		var turned := Basis.looking_at(way.normalized() if way.length() > 0.01 else Vector3.FORWARD) * Basis.from_euler(Vector3(-0.12, 0.12, 0))
		right = right.interpolate_with(Transform3D(turned, _last_tray + Vector3(0, 0.035, 0) - way.normalized() * 0.12), reach)
	if work > 0.0:
		# The forearm comes in from the doctor's own side, wherever they stand.
		var way := _last_wound - eyes.origin
		var round_by := atan2(-way.x, -way.z) if Vector2(way.x, way.z).length() > 0.05 else 0.0
		var turned := (Basis(Vector3.UP, round_by) * Basis.from_euler(WORK_TURN)).scaled(Vector3.ONE * WORK_SIZE)
		right = right.interpolate_with(Transform3D(turned, _last_wound - turned * _tip()), work)
	if lowered > 0.0:
		var down := smoothstep(0.0, 1.0, lowered)
		right = Transform3D(right.basis * Basis.from_euler(Vector3(-0.9 * down, 0, 0)), right.origin
			+ Vector3(0, -0.34, 0) * down + facing * Vector3(0.06, 0, 0.1) * down)
	(_hand["R"] as Node3D).transform = right
	(_hand["L"] as Node3D).visible = not only_busy
	(_hand["R"] as Node3D).visible = not only_busy or work > 0.02 or reach > 0.02 or not held.is_empty()
	var ahead := Vector3(facing.z.x, 0, facing.z.z)
	var level := Basis(Vector3.UP, atan2(ahead.x, ahead.z)) if ahead.length() > 0.05 else Basis.IDENTITY
	var elbow := eyes.origin + level * ELBOW
	elbow.y = maxf(elbow.y, right.origin.y + ELBOW_OVER)
	var busy := maxf(work, reach)
	_reach_elbow(_hand["R"], (right * Vector3(0, 0, WRIST + SLEEVE_LONG)).lerp(elbow, busy))


var _last_tray := Vector3.ZERO
var _last_wound := Vector3.ZERO


## True once the reaching hand is on the tray.
func there() -> bool:
	return reaching >= 1.0

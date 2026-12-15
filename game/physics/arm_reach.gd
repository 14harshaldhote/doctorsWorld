class_name ArmReach
extends RefCounted
## One of the doctor's hands going out to something (physics for your
## doctor, step 4): the push plate on a door, the files on the nurses'
## station, a bed's frame grabbed as a slip starts, or the thing a tired
## stumble lurches into. The hand rises to it, stays, and comes back, all on
## the game's clock (tick()); each frame the arm is posed onto it with
## TwoBone (pose()), the elbow bending to match. touch is called once, when
## the hand gets there.
##
## After the touch the hand either stays on the spot ("room": a hand on a
## rail, a palm on a door that swings away with the door) or goes on with
## the body ("body": a stumble's hand comes back with the doctor as they
## walk on, rather than clinging to the spot).

## Shoulder to elbow, elbow to the palm.
const UPPER := 0.3
const LOWER := 0.31

var side := "R"
## The point (world), or a point in on's own space when on is set (a door
## that swings carries its plate with it).
var to := Vector3.ZERO
var on: Node3D
## Seconds to get there, to stay (less than 0: until let_go()), to come back.
var rise := 0.24
var hold := 0.18
var back := 0.35
## "room" or "body" (see above).
var stays := "room"
var time := 0.0
var touched := false
var _touch: Callable
var _held := Vector3.ZERO


## A reach for a point in the room (world), with the nearer hand unless a
## side is given.
static func towards(rig: Node3D, point: Vector3, which: String = "", on_touch: Callable = Callable()) -> ArmReach:
	var made := ArmReach.new()
	made.to = point
	made._touch = on_touch
	if which.is_empty() and rig != null and rig.is_inside_tree():
		which = "L" if (rig.global_transform.affine_inverse() * point).x < 0.0 else "R"
	made.side = which if not which.is_empty() else "R"
	return made


## Where the hand is going, in the world.
func target(rig: Node3D) -> Vector3:
	if touched and stays == "body" and rig != null:
		return rig.global_transform * _held
	if on != null and is_instance_valid(on) and on.is_inside_tree():
		return on.global_transform * to
	return to


## Moves the reach on; false once the hand is back.
func tick(rig: Node3D, delta: float) -> bool:
	time += delta
	if not touched and time >= rise:
		touched = true
		if rig != null and rig.is_inside_tree():
			# From now on the body's own space, in case it stays with the body.
			_held = rig.global_transform.affine_inverse() * target(rig)
		if _touch.is_valid():
			_touch.call()
	if hold < 0.0:
		return true
	return time < rise + hold + back


## The hand lets go now (a hold "until let go"), and comes back.
func let_go() -> void:
	if hold < 0.0:
		hold = maxf(time - rise, 0.0)


## Whether the hand is on its way back (or back).
func going_back() -> bool:
	return hold >= 0.0 and time >= rise + hold


## How far out the hand is, 0 to 1.
func share() -> float:
	if time < rise:
		var up := time / rise if rise > 0.0 else 1.0
		return up * up * (3.0 - 2.0 * up)
	if hold < 0.0 or time < rise + hold:
		return 1.0
	var down := clampf((time - rise - hold) / back, 0.0, 1.0) if back > 0.0 else 1.0
	return 1.0 - down * down * (3.0 - 2.0 * down)


## Turns the arm onto the target, as far out as share() says, on top of
## whatever pose the arm had this frame.
func pose(rig: AvatarRig) -> void:
	var shoulder := rig.joint("Shoulder" + side)
	var elbow := rig.joint("Elbow" + side)
	if shoulder == null or elbow == null or not shoulder.is_inside_tree():
		return
	var parent := shoulder.get_parent() as Node3D
	var aim := parent.global_transform.affine_inverse() * target(rig) - shoulder.position
	var turns := TwoBone.solve(aim, UPPER, LOWER, -1.0)
	var amount := share()
	shoulder.rotation = shoulder.rotation.lerp(Vector3(turns.x, 0.0, turns.y), amount)
	elbow.rotation = elbow.rotation.lerp(Vector3(turns.z, 0.0, 0.0), amount)


## Where the palm is now (world), or null.
func hand(rig: AvatarRig) -> Variant:
	var elbow := rig.joint("Elbow" + side) if rig != null else null
	if elbow == null or not elbow.is_inside_tree():
		return null
	return elbow.global_transform * Vector3(0, -LOWER, 0)

class_name DoctorWeight
extends RefCounted
## The weight of the doctor's body (physics for your doctor, step 2): the
## lean from the ankles (Balance), feet that stay put on the floor
## (FootPlant), the coat, stethoscope, ID card and hair that swing
## (SpringChain), arms that go out to catch a wobble, and a tired hand that
## goes out to steady itself and sends whatever it hits flying.
##
## The character (AvatarRig) poses itself as before; this runs on top of it
## (rig.poser): before(), to time the arms' swing to the feet, and after(),
## to lean the body, bend the legs and swing what hangs. Sitting, lying,
## out cold or in a ragdoll, it leaves the character alone.

## Faster than this in one frame is a jump to a new place, not a walk.
const JUMP_SPEED := 9.0
## How quickly the measured speed follows the real one.
const SMOOTH := 10.0
## How far the arms go out to the side to catch a wobble, and up in front.
const ARMS_OUT := 0.95
const ARMS_UP := 0.35
## A stumble into something: how long the hand takes to get there, stays,
## and takes to come back; the kick towards it.
const REACH_TIME := 0.24
const REACH_HOLD := 0.18
const REACH_BACK := 0.35
const STUMBLE_KICK := 1.5
## Arm lengths for the reach (shoulder to elbow, elbow to the palm).
const UPPER_ARM := 0.3
const FOREARM := 0.31

var rig: AvatarRig
var balance := Balance.new()
var feet := FootPlant.new()
var swing := SpringChain.new()
## How the body moves, measured from where the character is each frame.
var velocity := Vector3.ZERO
var accel := Vector3.ZERO
## Frames this has posed the character (the tests check it ran).
var posed := 0
var _last := Vector3.INF
var _built := false
## The stumble under way: {"to": Vector3, "side": "L"|"R", "time": float,
## "touch": Callable, "touched": bool}, or empty.
var _reach := {}
var _was_active := false
## How tired the doctor is today: Life.tremor, 0 to 1.
var tired := 0.0:
	set(value):
		tired = clampf(value, 0.0, 1.0)
		balance.tired = tired


func _init(for_rig: AvatarRig = null) -> void:
	rig = for_rig
	if rig != null:
		rig.rebuilt.connect(_rebuilt)


func _rebuilt() -> void:
	_built = false


## The swinging parts, found again whenever the character is rebuilt.
func _build_swing() -> void:
	swing = SpringChain.new()
	_built = true
	var tail := rig.joint("CoatTail")
	if tail != null:
		var link := swing.add(tail, 55.0, 6.0, 0.035, 0.3, 0.05)
		link.least = Vector2(-0.06, -0.18)
		link.most = Vector2(0.5, 0.18)
	var stetho := rig.joint("StethoSwing")
	if stetho != null:
		var link := swing.add(stetho, 18.0, 2.6, 0.05, 1.0)
		link.least = Vector2(-0.7, -0.45)
		link.most = Vector2(0.04, 0.45)
	var badge := rig.joint("BadgeSwing")
	if badge != null:
		var link := swing.add(badge, 22.0, 2.4, 0.05, 1.0)
		link.least = Vector2(-0.8, -0.5)
		link.most = Vector2(0.03, 0.5)
	var hair := rig.joint("HairSwing")
	if hair != null:
		var link := swing.add(hair, 30.0, 3.2, 0.05, 0.5, 0.06)
		link.least = Vector2(-0.12, -0.35)
		link.most = Vector2(0.55, 0.35)
	var tip := rig.joint("HairTip")
	if tip != null:
		var link := swing.add(tip, 24.0, 2.6, 0.06, 0.6, 0.04)
		link.least = Vector2(-0.25, -0.4)
		link.most = Vector2(0.5, 0.4)


## Whether the doctor is standing on their own feet (else leave them be).
func active() -> bool:
	return rig != null and not rig.sitting and not rig.lying and not rig.unconscious and rig.ragdoll == null \
		and rig.is_inside_tree()


## Before the character poses itself: measure the motion, move the feet on,
## and time the arms' swing to them.
func before(delta: float) -> void:
	if not active():
		return
	if not _built:
		_build_swing()
	var at := rig.global_position
	var moved := Vector3.ZERO if _last == Vector3.INF else at - _last
	_last = at
	if delta <= 0.0:
		return
	if moved.length() / delta > JUMP_SPEED or not feet.ready:
		_settle_all()
		return
	var now := Vector3(moved.x, 0.0, moved.z) / delta
	var smooth := 1.0 - exp(-delta * SMOOTH)
	var was := velocity
	velocity = velocity.lerp(now, smooth)
	accel = accel.lerp((velocity - was) / delta, smooth)
	feet.step(rig, delta, moved, velocity)
	rig.walk_phase = asin(clampf(feet.ahead, -1.0, 1.0))


## After the character posed itself: lean, legs, arms, the swinging parts.
func after(delta: float) -> void:
	var model := rig.joint("Model") if rig != null else null
	if not active():
		if _was_active and model != null:
			# Hand the body back as the character's own posing expects it.
			model.rotation = Vector3.ZERO
			for side: String in ["L", "R"]:
				var hip := rig.joint("Hip" + side)
				if hip != null:
					hip.rotation.z = 0.0
			swing.reset()
		_was_active = false
		_last = Vector3.INF
		feet.ready = false
		return
	_was_active = true
	if model == null:
		return
	var frame := rig.global_transform.basis.orthonormalized()
	var local := frame.inverse() * accel
	var speed := Vector2(velocity.x, velocity.z).length()
	balance.step(delta, Vector2(local.x, local.z), speed, feet.weight_side)
	model.rotation = Vector3(balance.lean.x, 0.0, -balance.lean.y)
	feet.pose(rig)
	_arms_out()
	_reach_pose()
	swing.step(delta, accel, speed)
	posed += 1


## Arms out to the sides as the lean grows (and on a slip), on top of
## whatever the arms were doing.
func _arms_out() -> void:
	var amount := balance.reflex
	if amount <= 0.001:
		return
	# Further out on the side the body leans to.
	for side: String in ["L", "R"]:
		var sign := -1.0 if side == "L" else 1.0
		var shoulder := rig.joint("Shoulder" + side)
		var elbow := rig.joint("Elbow" + side)
		if shoulder == null or elbow == null:
			continue
		var towards := clampf(1.0 + signf(-balance.lean.y) * sign * 0.35, 0.6, 1.35)
		shoulder.rotation.z = lerpf(shoulder.rotation.z, ARMS_OUT * sign * towards, amount)
		shoulder.rotation.x = lerpf(shoulder.rotation.x, -ARMS_UP, amount)
		elbow.rotation.x = lerpf(elbow.rotation.x, -0.35, amount)


## Starts afresh after something else held the body (a fall, getting up):
## the next frame puts both feet down where the doctor stands.
func restart() -> void:
	_last = Vector3.INF
	feet.ready = false
	_was_active = false
	_reach.clear()
	velocity = Vector3.ZERO
	accel = Vector3.ZERO
	balance.reset()
	swing.reset()


## Every part at rest and both feet down (a jump to a new place).
func _settle_all() -> void:
	velocity = Vector3.ZERO
	accel = Vector3.ZERO
	balance.reset()
	swing.reset()
	feet.reset(rig)


# --- Shoves ------------------------------------------------------------------

## A push in the world (a shoulder bump): direction and how hard, in radians
## a second of lean.
func shove(direction: Vector3, amount: float) -> void:
	if rig == null:
		return
	var local := rig.global_transform.basis.orthonormalized().inverse() * direction
	var flat := Vector2(local.z, local.x)
	if flat.length() > 0.001:
		balance.shove(flat.normalized() * amount)


## A wet floor takes the feet (Monsoon). towards: the way the slide goes.
func slip(towards: Vector3) -> void:
	if rig == null:
		return
	var local := rig.global_transform.basis.orthonormalized().inverse() * towards
	balance.slip(1.0 if local.x >= 0.0 else -1.0)


## Whether a slip is still wobbling.
func slipping() -> bool:
	return balance.slip_left > 0.0


# --- A stumble into something ---------------------------------------------------

## A tired stumble: the body lurches towards point and the nearer hand goes
## out to it; touch is called once, when the hand gets there (from tick(),
## so it happens on the game's clock even with the character off screen).
func stumble_into(point: Vector3, touch: Callable) -> void:
	if rig == null:
		touch.call()
		return
	var local := rig.global_transform.affine_inverse() * point
	_reach = {"to": point, "side": "L" if local.x < 0.0 else "R", "time": 0.0, "touch": touch, "touched": false}
	shove(point - rig.global_position, STUMBLE_KICK)
	# The stride checks while the hand is out.
	if rig.body is DoctorBody:
		(rig.body as DoctorBody).check(REACH_TIME + REACH_HOLD)


## Whether a stumble's hand is still out.
func reaching() -> bool:
	return not _reach.is_empty()


## The game's clock: moves a stumble on, and lands its touch.
func tick(delta: float) -> void:
	if _reach.is_empty():
		return
	_reach["time"] = float(_reach["time"]) + delta
	var time := float(_reach["time"])
	if not bool(_reach["touched"]) and time >= REACH_TIME:
		_reach["touched"] = true
		# From now on the hand stays where it got to on the body, and comes
		# back with it, rather than clinging to the spot as the doctor walks on.
		_reach["held"] = rig.global_transform.affine_inverse() * (_reach["to"] as Vector3)
		(_reach["touch"] as Callable).call()
	if time >= REACH_TIME + REACH_HOLD + REACH_BACK:
		_reach.clear()


## How far out the stumbling hand is, 0 to 1.
func _reach_share() -> float:
	var time := float(_reach.get("time", 0.0))
	if time < REACH_TIME:
		var rise := time / REACH_TIME
		return rise * rise * (3.0 - 2.0 * rise)
	if time < REACH_TIME + REACH_HOLD:
		return 1.0
	var fall := clampf((time - REACH_TIME - REACH_HOLD) / REACH_BACK, 0.0, 1.0)
	return 1.0 - fall * fall * (3.0 - 2.0 * fall)


## The hand reaching for the stumble's point (straight at it, elbow nearly
## straight: this is a grab, not a careful reach).
func _reach_pose() -> void:
	if _reach.is_empty():
		return
	var side := str(_reach["side"])
	var shoulder := rig.joint("Shoulder" + side)
	var elbow := rig.joint("Elbow" + side)
	if shoulder == null or elbow == null or not shoulder.is_inside_tree():
		return
	var parent := shoulder.get_parent() as Node3D
	var point: Vector3 = _reach["to"]
	if _reach.has("held"):
		point = rig.global_transform * (_reach["held"] as Vector3)
	var to := parent.global_transform.affine_inverse() * point - shoulder.position
	var turns := TwoBone.solve(to, UPPER_ARM, FOREARM, -1.0)
	var share := _reach_share()
	shoulder.rotation = shoulder.rotation.lerp(Vector3(turns.x, 0.0, turns.y), share)
	elbow.rotation = elbow.rotation.lerp(Vector3(turns.z, 0.0, 0.0), share)


## Where the stumbling hand is now (world), or null.
func hand() -> Variant:
	if _reach.is_empty() or rig == null:
		return null
	var elbow := rig.joint("Elbow" + str(_reach["side"]))
	return elbow.global_transform * Vector3(0, -FOREARM, 0) if elbow != null and elbow.is_inside_tree() else null

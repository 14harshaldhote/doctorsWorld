class_name FootPlant
extends RefCounted
## The doctor's feet (physics for your doctor, step 2): each foot stays put
## on the floor while the body passes over it, then lifts and swings to
## where it lands next, and the legs bend to reach (TwoBone). No more
## sliding on the spot or skating along the floor.
##
## The steps follow the ground covered, not the clock: a stride is so many
## centimetres, so a slowed walk takes slower steps and a run longer ones
## with a moment in the air. When the walk ends, the foot in the air comes
## down and a foot left behind steps back under the hip; turning on the
## spot is a couple of small steps.

## Hip to sole, thigh and shin (with the shoe), metres before the
## character's own scale.
const THIGH := 0.34
const SHIN := 0.365
## How long a step is (metres before scale) at a slow walk and at a run,
## and the share of a stride a foot spends on the floor at each.
const STEP_SLOW := 0.42
const STEP_RUN := 0.66
const ON_FLOOR_SLOW := 0.5
const ON_FLOOR_RUN := 0.4
## How high a foot lifts at a walk and at a run.
const LIFT_WALK := 0.07
const LIFT_RUN := 0.1
## How far the toe and the heel stick out from the ankle.
const TOE := 0.14
const HEEL := 0.07
## Moving slower than this is standing (m/s).
const STILL := 0.25
## Standing: a foot further than this from under its hip steps back, taking
## this long.
const SETTLE := 0.08
const SETTLE_TIME := 0.24
## A jump further than this in one frame (a scene putting the doctor
## somewhere) puts both feet straight down at the new place.
const JUMP := 0.5

class Foot:
	var side := 1.0
	## On the floor (world), while planted.
	var plant := Vector3.ZERO
	var swinging := false
	var from := Vector3.ZERO
	var start := 0.0
	var at := Vector3.ZERO
	## Seconds into a step taken while standing (time, not distance).
	var settle := -1.0

var feet: Array[Foot] = []
## Share of the stride, 0 to 1: the left foot lands at 0, the right at 0.5.
var stride := 0.0
var walking := false
var ready := false
## -1 (all the weight on the left foot) to 1 (on the right), for a tired
## wobble; and -1 to 1, which foot is ahead (for the arms' swing).
var weight_side := 0.0
var ahead := 0.0
## Steps landed so far (the tests count them).
var steps := 0


func _init() -> void:
	for side: float in [-1.0, 1.0]:
		var foot := Foot.new()
		foot.side = side
		feet.append(foot)


## Where a foot rests, under its hip (world).
static func home(rig: AvatarRig, side: float) -> Vector3:
	var hip := rig.joint("HipL" if side < 0.0 else "HipR")
	var model := rig.joint("Model")
	var across := absf(hip.position.x) * model.scale.x if hip != null and model != null else 0.09
	return rig.global_transform * Vector3(across * side, 0.0, 0.0)


## Both feet straight down under the hips.
func reset(rig: AvatarRig) -> void:
	for foot in feet:
		foot.plant = home(rig, foot.side)
		foot.at = foot.plant
		foot.swinging = false
		foot.settle = -1.0
	walking = false
	ready = true


## Moves the feet on. moved: how far the body went this frame (world);
## velocity: its smoothed velocity (world, m/s).
func step(rig: AvatarRig, delta: float, moved: Vector3, velocity: Vector3) -> void:
	if not ready or Vector2(moved.x, moved.z).length() > JUMP:
		reset(rig)
		return
	var scale := _scale(rig)
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var speed := flat.length()
	var run := clampf((speed - 1.8) / 1.4, 0.0, 1.0)
	var length := lerpf(STEP_SLOW, STEP_RUN, clampf((speed - 0.8) / 2.4, 0.0, 1.0)) * scale
	var on_floor := lerpf(ON_FLOOR_SLOW, ON_FLOOR_RUN, run)
	var lift := lerpf(LIFT_WALK, LIFT_RUN, run) * scale
	var floor_y := rig.global_position.y
	if speed >= STILL:
		if not walking:
			_start_walking()
		var covered := Vector2(moved.x, moved.z).length()
		stride = fposmod(stride + covered / (2.0 * length), 1.0)
		var going := flat / speed
		for foot in feet:
			var share := fposmod(stride - (0.0 if foot.side < 0.0 else 0.5), 1.0)
			if share < on_floor:
				if foot.swinging:
					_land(foot, foot.at, floor_y)
				foot.at = foot.plant
				continue
			if not foot.swinging:
				foot.swinging = true
				foot.from = foot.plant
				foot.start = (share - on_floor) / (1.0 - on_floor)
			var swing := (share - on_floor) / (1.0 - on_floor)
			# It lands half a floor-time ahead of its hip, where the hip will be.
			var still_to_go := (1.0 - share) * 2.0 * length
			var target := home(rig, foot.side) + going * (still_to_go + on_floor * length)
			var progress := clampf((swing - foot.start) / maxf(0.001, 1.0 - foot.start), 0.0, 1.0)
			foot.at = _arc(foot.from, target, progress, lift, floor_y)
	else:
		if walking:
			walking = false
			# Caught in the air at a run: one foot finishes its step, the
			# other just comes down.
			if feet[0].swinging and feet[1].swinging:
				_land(feet[1], feet[1].at, floor_y)
		_stand(rig, delta, lift * 0.7, floor_y, scale)
	_measure(rig)


## Starting off from standing: the stride starts with the right foot half
## way through its time on the floor (right under its hip) and the left
## half way through its swing, so the first step is a short one.
func _start_walking() -> void:
	walking = true
	for foot in feet:
		foot.swinging = false
		foot.settle = -1.0
	stride = fposmod(0.5 + ON_FLOOR_SLOW * 0.5, 1.0)


func _stand(rig: AvatarRig, delta: float, lift: float, floor_y: float, scale: float) -> void:
	# A foot still in the air finishes its step under its hip.
	var busy := false
	for foot in feet:
		if foot.swinging and foot.settle < 0.0:
			foot.settle = 0.0
			foot.from = foot.at
		if foot.settle >= 0.0:
			busy = true
			foot.swinging = true
			foot.settle += delta
			var progress := clampf(foot.settle / SETTLE_TIME, 0.0, 1.0)
			foot.at = _arc(foot.from, home(rig, foot.side), progress, lift, floor_y)
			if progress >= 1.0:
				foot.settle = -1.0
				_land(foot, home(rig, foot.side), floor_y)
			break
	if busy:
		return
	# Both down: the one furthest from under its hip steps back, if it's far.
	var worst: Foot = null
	var worst_gap := SETTLE * scale
	for foot in feet:
		var gap := Vector2(foot.plant.x, foot.plant.z).distance_to(_flat(home(rig, foot.side)))
		if gap > worst_gap:
			worst_gap = gap
			worst = foot
	if worst != null:
		worst.settle = 0.0
		worst.swinging = true
		worst.from = worst.plant
	for foot in feet:
		if not foot.swinging:
			foot.at = foot.plant


func _land(foot: Foot, where: Vector3, floor_y: float) -> void:
	foot.swinging = false
	foot.plant = Vector3(where.x, floor_y, where.z)
	foot.at = foot.plant
	steps += 1


static func _arc(from: Vector3, to: Vector3, progress: float, lift: float, floor_y: float) -> Vector3:
	var eased := progress * progress * (3.0 - 2.0 * progress)
	var spot := from.lerp(to, eased)
	spot.y = floor_y + sin(progress * PI) * lift
	return spot


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


static func _scale(rig: AvatarRig) -> float:
	var model := rig.joint("Model")
	return model.scale.x if model != null else 1.0


func _measure(rig: AvatarRig) -> void:
	var inverse := rig.global_transform.affine_inverse()
	var left := inverse * feet[0].at
	var right := inverse * feet[1].at
	var spread := maxf(0.2, absf(left.z - right.z) + 0.15)
	ahead = clampf((left.z - right.z) / spread, -1.0, 1.0)
	if feet[0].swinging == feet[1].swinging:
		weight_side = move_toward(weight_side, 0.0, 0.05)
	else:
		weight_side = 1.0 if feet[0].swinging else -1.0


## Bends the legs so each foot is where it should be, and lowers the hips
## when a foot is too far to reach from where they are.
func pose(rig: AvatarRig) -> void:
	var model := rig.joint("Model")
	var hips := rig.joint("Hips")
	if model == null or hips == null or not model.is_inside_tree():
		return
	var to_model := model.global_transform.affine_inverse()
	var spots: Array[Vector3] = []
	for foot in feet:
		spots.append(to_model * foot.at)
	# Lower the hips until both feet on the floor are in reach.
	var height := hips.position.y
	var longest := THIGH + SHIN - 0.0005
	for index in 2:
		var hip := rig.joint("HipL" if index == 0 else "HipR")
		var spot := spots[index]
		var across := Vector2(spot.x - (hips.position.x + hip.position.x), spot.z - hips.position.z)
		var room := longest * longest - across.length_squared()
		if room <= 0.0:
			continue
		if not feet[index].swinging:
			height = minf(height, spot.y + sqrt(room))
	hips.position.y = maxf(height, longest * 0.82)
	for index in 2:
		var hip := rig.joint("HipL" if index == 0 else "HipR")
		var knee := rig.joint("KneeL" if index == 0 else "KneeR")
		var top := hips.position + hip.position
		var turns := TwoBone.solve(spots[index] - top, THIGH, SHIN, 1.0)
		# A shoe tipped by the leg would dig its toe (or heel) into the
		# floor: up on the toes behind, down on the heel in front.
		var tip := turns.x + turns.z
		var dig := sin(tip) * TOE if tip > 0.0 else sin(-tip) * HEEL
		if dig > 0.002:
			turns = TwoBone.solve(spots[index] + Vector3(0, dig, 0) - top, THIGH, SHIN, 1.0)
		hip.rotation = Vector3(turns.x, 0.0, turns.y)
		knee.rotation = Vector3(turns.z, 0.0, 0.0)

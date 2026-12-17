class_name DoctorFall
extends Node3D
## The doctor goes down (physics for your doctor, step 3): a wet floor
## takes the feet of a doctor far too tired to catch it, or, very rarely, a
## doctor who skipped dinner after a terrible night faints. The body goes
## limp (Ragdoll) and falls for real, lies there a moment, then gets up:
## from however it landed, onto one knee, then up on its feet (a blend of
## the fallen pose into a kneel, then into standing), all in under three
## seconds for a slip.
##
## The ward decides when (Ward._fall: at most one fall a day, never with a
## card, a talk or a task on screen) and moves this on with its own clock
## (tick()), so the timing is the game's, not the screen's. If the body
## hasn't come to rest by MOST_DOWN, the doctor gets up anyway.
##
## A faint (1.27.0, Faint) keeps the doctor lying (hold) until they come
## round, and gets them up slowly (slow). A doctor who sits down in time
## (sit()) goes down to the floor on purpose instead, head down, and gets
## up when get_up() says so.

signal landed
signal stood_up

## Seconds the body gets to fall and settle at most, and at least.
const MOST_DOWN := 1.4
const LEAST_DOWN := 0.6
## Seconds lying there once down: a slip gets straight up, a faint is out
## for a moment first.
const LIE := {"slip": 0.25, "faint": 2.4}
## Getting up: onto one knee, then standing.
const KNEEL_TIME := 0.6
const STAND_TIME := 0.7
## Sitting down on purpose, before the legs go.
const SIT_TIME := 1.1
## The joints the getting up moves, parents first.
const JOINTS := ["Hips", "Torso", "Head", "ShoulderL", "ElbowL", "ShoulderR", "ElbowR", "HipL", "KneeL", "HipR",
	"KneeR"]
## Kneeling on the right knee, left foot forward, a hand on the left knee:
## each joint's [position (Hips only), rotation].
const KNEEL := {
	"Hips": [Vector3(0, 0.44, -0.04), Vector3(0.25, 0, 0)],
	"Torso": [Vector3.ZERO, Vector3(0.35, 0, 0)],
	"Head": [Vector3(0, 0.565, 0), Vector3(-0.3, 0, 0)],
	"ShoulderL": [Vector3.ZERO, Vector3(-0.75, 0, -0.1)],
	"ElbowL": [Vector3.ZERO, Vector3(-0.5, 0, 0)],
	"ShoulderR": [Vector3.ZERO, Vector3(0.1, 0, 0.15)],
	"ElbowR": [Vector3.ZERO, Vector3(-0.3, 0, 0)],
	"HipL": [Vector3.ZERO, Vector3(-1.75, 0, 0)],
	"KneeL": [Vector3.ZERO, Vector3(1.55, 0, 0)],
	"HipR": [Vector3.ZERO, Vector3(-0.15, 0, 0)],
	"KneeR": [Vector3.ZERO, Vector3(1.6, 0, 0)],
}
## Sat on the floor, knees up, forearms on the knees, head hanging down
## between them: what to do when the world starts going grey.
const SIT := {
	"Hips": [Vector3(0, 0.13, -0.12), Vector3(-0.1, 0, 0)],
	"Torso": [Vector3.ZERO, Vector3(0.62, 0, 0)],
	"Head": [Vector3(0, 0.565, 0), Vector3(0.62, 0, 0)],
	"ShoulderL": [Vector3.ZERO, Vector3(-0.55, 0, -0.18)],
	"ElbowL": [Vector3.ZERO, Vector3(-1.2, 0, 0)],
	"ShoulderR": [Vector3.ZERO, Vector3(-0.55, 0, 0.18)],
	"ElbowR": [Vector3.ZERO, Vector3(-1.2, 0, 0)],
	"HipL": [Vector3.ZERO, Vector3(-2.05, 0, -0.14)],
	"KneeL": [Vector3.ZERO, Vector3(1.75, 0, 0)],
	"HipR": [Vector3.ZERO, Vector3(-2.05, 0, 0.14)],
	"KneeR": [Vector3.ZERO, Vector3(1.75, 0, 0)],
}

var rig: AvatarRig
var kind := "slip"
var doll: Ragdoll
## "falling", "lying", "kneeling", "standing", then "up"; or, sitting down
## on purpose, "sitting", "sat", then "kneeling" and on.
var stage := "falling"
var clock := 0.0
## Keep lying there (out cold) until this is cleared.
var hold := false
## Getting up takes this many times as long (after a faint, slowly).
var slow := 1.0
var _world: Node3D
var _from := {}
var _kneel := {}
var _stand := {}
var _sit := {}
## The body's lean as the doctor began to sit, taken off as they go down.
var _lean := Vector3.ZERO
## Each joint's own scale (the head is drawn bigger than life).
var _scales := {}


## Starts a fall: the doctor goes limp where they stand, with a push.
static func start(target: AvatarRig, world: Node3D, fall_kind: String, push: Vector3) -> DoctorFall:
	var made := DoctorFall.new()
	made.name = "DoctorFall"
	made.rig = target
	made.kind = fall_kind
	made._world = world
	world.add_child(made)
	if fall_kind == "slip":
		# The feet go, the back comes down. Eyes open: you see the ceiling
		# coming.
		made.doll = Ragdoll.collapse(target, world)
		made.doll.trip(push, push.length())
		target.unconscious = false
	else:
		# The knees go and the body folds forward.
		made.doll = Ragdoll.collapse(target, world, push)
	Sfx.play(target, "cloth", -10.0)
	return made


## The doctor sits down on the floor where they stand, on purpose, and
## stays there until get_up().
static func sit(target: AvatarRig, world: Node3D) -> DoctorFall:
	var made := DoctorFall.new()
	made.name = "DoctorFall"
	made.rig = target
	made.kind = "sit"
	made._world = world
	made.stage = "sitting"
	world.add_child(made)
	made._from_standing()
	Sfx.play(target, "cloth", -12.0)
	return made


## Up off the floor after sitting (slow: how much slower than a slip).
func get_up(slower: float = 1.0) -> void:
	if stage != "sat" and stage != "sitting":
		return
	slow = maxf(1.0, slower)
	_from = _sit.duplicate()
	stage = "kneeling"
	clock = 0.0


## Whether the doctor is back on their feet (the fall can be freed).
func done() -> bool:
	return stage == "up"


## Moves the fall on by the game's clock.
func tick(delta: float) -> void:
	if rig == null or not is_instance_valid(rig):
		stage = "up"
		return
	clock += delta
	match stage:
		"falling":
			var resting := doll != null and is_instance_valid(doll) and doll.settled()
			if clock >= MOST_DOWN or (resting and clock >= LEAST_DOWN):
				stage = "lying"
				clock = maxf(clock - MOST_DOWN, 0.0)
				Sfx.play(rig, "thud", -8.0)
				landed.emit()
		"lying":
			var lie := float(LIE.get(kind, 0.3))
			if hold:
				clock = minf(clock, lie)
			elif clock >= lie:
				_start_rising()
				stage = "kneeling"
				clock -= lie
		"sitting":
			_blend(_from, _sit, _ease(clock / SIT_TIME))
			var model := rig.joint("Model")
			if model != null:
				model.rotation = _lean.lerp(Vector3.ZERO, _ease(clock / SIT_TIME))
			if clock >= SIT_TIME:
				stage = "sat"
				clock = 0.0
				Sfx.play(rig, "thud", -18.0)
		"sat":
			_blend(_sit, _sit, 1.0)
		"kneeling":
			_blend(_from, _kneel, _ease(clock / (KNEEL_TIME * slow)))
			if clock >= KNEEL_TIME * slow:
				stage = "standing"
				clock -= KNEEL_TIME * slow
		"standing":
			_blend(_kneel, _stand, _ease(clock / (STAND_TIME * slow)))
			if clock >= STAND_TIME * slow:
				_finish()


## How long a fall takes from going down to standing, at most.
static func longest(fall_kind: String) -> float:
	return MOST_DOWN + float(LIE.get(fall_kind, 0.3)) + KNEEL_TIME + STAND_TIME


## The doctor's standing pose as it is now, to blend into sitting from:
## the rig stops posing itself, the lean is taken off.
func _from_standing() -> void:
	var model := rig.joint("Model")
	if model != null:
		_lean = model.rotation
	rig.ragdoll = self
	rig.unconscious = false
	for name: String in JOINTS:
		var node := rig.joint(name)
		if node == null:
			continue
		_scales[name] = node.scale
		_from[name] = Transform3D(node.basis.orthonormalized(), node.position)
	_sit = _pose_of(SIT)
	_targets()


## A pose dictionary (KNEEL, SIT) as each joint's place in its parent.
func _pose_of(pose: Dictionary) -> Dictionary:
	var found := {}
	for name: String in JOINTS:
		var node := rig.joint(name)
		if node == null:
			continue
		var entry: Array = pose[name]
		var at: Vector3 = entry[0] if name == "Hips" else node.position
		found[name] = Transform3D(Basis.from_euler(entry[1] as Vector3), at)
	return found


## The kneel and the standing pose to get up through, for this rig.
func _targets() -> void:
	_kneel = _pose_of(KNEEL)
	for name: String in JOINTS:
		var node := rig.joint(name)
		if node == null:
			continue
		var rest_at := Vector3(0, AvatarRig.HIP_HEIGHT, 0) if name == "Hips" else node.position
		var rest := Vector3.ZERO
		if name.begins_with("Shoulder"):
			rest = Vector3(0, 0, AvatarRig.ARM_REST[2] * (-1.0 if name.ends_with("L") else 1.0))
		elif name.begins_with("Elbow"):
			rest = Vector3(AvatarRig.ARM_REST[3], 0, 0)
		_stand[name] = Transform3D(Basis.from_euler(rest), rest_at)


static func _ease(share: float) -> float:
	var x := clampf(share, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## From the ragdoll to the doctor's own joints: the doctor's place moves to
## where the body lies, facing the way they'll get up (towards the feet
## from the back, towards the head from the front), and the fallen pose is
## kept as the joints' own turns, to blend from.
func _start_rising() -> void:
	var model := rig.joint("Model")
	var floor_y := rig.global_position.y
	if doll != null and is_instance_valid(doll):
		var hips := rig.joint("Hips").global_position
		var along := doll.lying_along()
		var on_back := doll.chest_facing().y > 0.0
		var facing := -along if on_back else along
		rig.global_position = Vector3(hips.x, floor_y, hips.z)
		rig.global_rotation = Vector3(0.0, atan2(facing.x, facing.z), 0.0)
	if model != null:
		model.rotation = Vector3.ZERO
	# The fallen pose, as each joint's place in its parent, now the doctor's
	# place has moved under it.
	var globals := {}
	for name: String in JOINTS:
		var node := rig.joint(name)
		if node != null:
			globals[name] = node.global_transform
	if doll != null and is_instance_valid(doll):
		# Keep the joints where they are while the ragdoll lets go.
		doll.rig = null
		doll.queue_free()
		doll = null
	rig.ragdoll = self
	rig.unconscious = false
	for name: String in JOINTS:
		var node := rig.joint(name)
		if node == null:
			continue
		node.global_transform = globals[name]
		_scales[name] = node.scale
		_from[name] = Transform3D(node.basis.orthonormalized(), node.position)
	_targets()


func _blend(from: Dictionary, to: Dictionary, share: float) -> void:
	for name: String in JOINTS:
		var node := rig.joint(name)
		if node == null or not from.has(name) or not to.has(name):
			continue
		var a: Transform3D = from[name]
		var b: Transform3D = to[name]
		var turn := Quaternion(a.basis.orthonormalized()).slerp(Quaternion(b.basis.orthonormalized()), share)
		node.transform = Transform3D(Basis(turn).scaled_local(_scales.get(name, Vector3.ONE)), a.origin.lerp(b.origin, share))


## Back on their feet: the character poses itself again.
func _finish() -> void:
	_blend(_kneel, _stand, 1.0)
	stage = "up"
	if rig != null and is_instance_valid(rig):
		rig.ragdoll = null
		rig.unconscious = false
		if rig.body is DoctorBody and (rig.body as DoctorBody).weight != null:
			(rig.body as DoctorBody).weight.restart()
	stood_up.emit()


## Lets go at once (the day ends, the doctor is needed elsewhere): whatever
## state the fall is in, the doctor stands where they are.
func stop() -> void:
	if stage == "up":
		return
	if doll != null and is_instance_valid(doll):
		doll.release()
		doll = null
	if not _kneel.is_empty():
		_blend(_kneel, _stand, 1.0)
	stage = "up"
	if rig != null and is_instance_valid(rig):
		rig.ragdoll = null
		rig.unconscious = false
		var model := rig.joint("Model")
		if model != null:
			model.rotation = Vector3.ZERO
		if rig.body is DoctorBody and (rig.body as DoctorBody).weight != null:
			(rig.body as DoctorBody).weight.restart()


## What the fall is called on the toast, with what a nurse says if one is
## there to say it: each narration and each line once in a career, then
## the falls go by without a word (and "" comes back).
static func told(profile: PlayerProfile, fall_kind: String, who_here: Array) -> String:
	return str(told_with_voice(profile, fall_kind, who_here)[0])


## As told(), with what to play: [toast, [line, who]] when a nurse says
## something (her lines are voiced; the narration is text), else
## [toast, []].
static func told_with_voice(profile: PlayerProfile, fall_kind: String, who_here: Array) -> Array:
	if profile == null:
		return ["", []]
	var book: Dictionary = StoryBook.chapter("physics").get("falls", {})
	var narration := profile.fresh_telling("fall_" + fall_kind, book.get(fall_kind, []))
	if narration.is_empty():
		return ["", []]
	var said: Array = book.get(fall_kind + "_said", [])
	var names: Dictionary = StoryBook.chapter("physics").get("names", {})
	for who: String in who_here:
		var line := profile.fresh_telling(who, StoryBook.said_by(said, who))
		if not line.is_empty():
			return ["%s %s: \"%s\"" % [narration, str(names.get(who, who.capitalize())), line], [line, who]]
	return [narration, []]

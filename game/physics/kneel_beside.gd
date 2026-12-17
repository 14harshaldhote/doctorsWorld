class_name KneelBeside
extends RefCounted
## Someone down on both knees beside a person on the floor, leaning over
## them, one hand on their shoulder (1.27.0: the nurse who finds the doctor
## after a faint). Poses the character on top of its own posing
## (AvatarRig.poser); let_go() blends back to standing before it's taken off.

## Each joint's [position (Hips only), rotation].
const POSE := {
	"Hips": [Vector3(0, 0.42, 0), Vector3(0.2, 0, 0)],
	"Torso": [Vector3.ZERO, Vector3(0.3, 0, 0)],
	"Head": [Vector3.ZERO, Vector3(0.3, 0, 0)],
	"ShoulderL": [Vector3.ZERO, Vector3(-0.5, 0, -0.14)],
	"ElbowL": [Vector3.ZERO, Vector3(-0.55, 0, 0)],
	"ShoulderR": [Vector3.ZERO, Vector3(-1.0, 0, 0.1)],
	"ElbowR": [Vector3.ZERO, Vector3(-0.35, 0, 0)],
	"HipL": [Vector3.ZERO, Vector3(-0.3, 0, -0.08)],
	"KneeL": [Vector3.ZERO, Vector3(1.75, 0, 0)],
	"HipR": [Vector3.ZERO, Vector3(-0.3, 0, 0.08)],
	"KneeR": [Vector3.ZERO, Vector3(1.75, 0, 0)],
}
const LET_GO := 0.7
## How far the head turns from straight, at most (radians).
const NECK := 1.1

var rig: AvatarRig
## 1 kneeling, 0 standing.
var weight := 1.0
## Where the face turns to look (the face of the person on the floor), or
## Vector3.INF to keep the pose's own.
var look_point := Vector3.INF
var _letting_go := false


## Puts the character on their knees at once, in place of whatever posed it.
static func on(target: AvatarRig) -> KneelBeside:
	var made := KneelBeside.new()
	made.rig = target
	target.poser = made
	target.sitting = false
	target.lying = false
	target.moving = 0.0
	return made


## Starts getting up; done() once standing.
func let_go() -> void:
	_letting_go = true


## Moves the getting up on (by the game's clock, seen or not).
func tick(delta: float) -> void:
	if _letting_go:
		weight = maxf(0.0, weight - delta / LET_GO)


func done() -> bool:
	return _letting_go and weight <= 0.0


## Takes this off the character (it poses itself again).
func off() -> void:
	if rig != null and is_instance_valid(rig) and rig.poser == self:
		rig.poser = null


func before(_delta: float) -> void:
	pass


func after(_delta: float) -> void:
	if rig == null or not is_instance_valid(rig):
		return
	var share := weight * weight * (3.0 - 2.0 * weight)
	if share <= 0.0:
		return
	for name: String in POSE:
		var node := rig.joint(name)
		if node == null:
			continue
		var entry: Array = POSE[name]
		var size := node.basis.get_scale()
		var now := Quaternion(node.basis.orthonormalized())
		var turn := now.slerp(Quaternion(Basis.from_euler(entry[1] as Vector3)), share)
		node.basis = Basis(turn).scaled_local(size)
		if name == "Hips":
			node.position = node.position.lerp(entry[0] as Vector3, share)
	if look_point != Vector3.INF:
		_look(share)


## The head turned so the face looks at look_point (the neck only goes so far).
func _look(share: float) -> void:
	var head := rig.joint("Head")
	if head == null or not (head.get_parent() is Node3D):
		return
	var parent := (head.get_parent() as Node3D).global_basis.orthonormalized()
	var way := look_point - head.global_position
	if way.length() < 0.05:
		return
	var want := Basis.looking_at(way.normalized(), parent.y, true)
	var local := Quaternion((parent.inverse() * want).orthonormalized())
	var now := Quaternion(head.basis.orthonormalized())
	# No further than a neck turns.
	var limited := Quaternion.IDENTITY.slerp(local, minf(1.0, NECK / maxf(0.001, local.get_angle())))
	var size := head.basis.get_scale()
	head.basis = Basis(now.slerp(limited, share)).scaled_local(size)

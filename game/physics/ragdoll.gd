class_name Ragdoll
extends Node3D
## A body that goes limp (stage 29, physics): someone collapses, and the
## character's jointed parts become real rigid bodies held together by
## joints, so they fall the way a body falls, off a bench, onto the floor,
## and lie there. A defibrillator's shock jolts them.
##
## The character (AvatarRig) stops posing itself while a ragdoll holds it;
## every physics frame the rig's joints are put where the bodies are. Ten
## bodies: torso, head, upper arms, forearms, thighs, shins. They only hit
## the room (PhysicsWorld.ROOM), not each other, so nothing tangles. The
## world they fall in comes from PhysicsWorld's colliders (floor, benches,
## trolleys, walls).
##
## Units are metres and kilograms. The Jolt physics engine runs it at the
## game's 60 physics frames a second.

## A body counts as still under these speeds.
const STILL_SPEED := 0.05
const STILL_SPIN := 0.12
## Settled: everything still for this long.
const SETTLE_TIME := 0.5
## Each part: the rig joint that follows it, its body's centre in that
## joint's space, its shape and its mass.
const PARTS := {
	"torso": {"joint": "Hips", "centre": Vector3(0, 0.26, 0), "box": Vector3(0.34, 0.56, 0.24), "mass": 26.0},
	"head": {"joint": "Head", "centre": Vector3(0, 0.17, 0.01), "sphere": 0.18, "mass": 5.0},
	"arm_l": {"joint": "ShoulderL", "centre": Vector3(0, -0.15, 0), "capsule": [0.05, 0.3], "mass": 2.4},
	"arm_r": {"joint": "ShoulderR", "centre": Vector3(0, -0.15, 0), "capsule": [0.05, 0.3], "mass": 2.4},
	"forearm_l": {"joint": "ElbowL", "centre": Vector3(0, -0.16, 0), "capsule": [0.045, 0.32], "mass": 1.8},
	"forearm_r": {"joint": "ElbowR", "centre": Vector3(0, -0.16, 0), "capsule": [0.045, 0.32], "mass": 1.8},
	"thigh_l": {"joint": "HipL", "centre": Vector3(0, -0.17, 0), "capsule": [0.07, 0.34], "mass": 8.0},
	"thigh_r": {"joint": "HipR", "centre": Vector3(0, -0.17, 0), "capsule": [0.07, 0.34], "mass": 8.0},
	"shin_l": {"joint": "KneeL", "centre": Vector3(0, -0.18, 0.01), "capsule": [0.055, 0.36], "mass": 4.0},
	"shin_r": {"joint": "KneeR", "centre": Vector3(0, -0.18, 0.01), "capsule": [0.055, 0.36], "mass": 4.0},
}
## Parents first, so each joint is placed after the one it hangs from.
const ORDER := ["torso", "head", "arm_l", "forearm_l", "arm_r", "forearm_r", "thigh_l", "shin_l", "thigh_r",
	"shin_r"]
## How each part hangs from its parent: [parent part, how far it may bend].
## "x" joints bend one way only, round the joint's own x axis: [low, high]
## in radians, as the rig turns that joint (a knee folds back to +2.4, an
## elbow forward to -2.4); "cone" joints swing within an angle and twist a
## little. (The physics engine measures the bend the other way round, so
## _link() flips the limits.)
const LINKS := {
	"head": ["torso", "cone", 0.6, 0.4],
	"arm_l": ["torso", "cone", 1.4, 0.6],
	"arm_r": ["torso", "cone", 1.4, 0.6],
	"forearm_l": ["arm_l", "x", -2.4, 0.0],
	"forearm_r": ["arm_r", "x", -2.4, 0.0],
	"thigh_l": ["torso", "cone", 1.2, 0.4],
	"thigh_r": ["torso", "cone", 1.2, 0.4],
	"shin_l": ["thigh_l", "x", 0.0, 2.4],
	"shin_r": ["thigh_r", "x", 0.0, 2.4],
}

var rig: AvatarRig
## The bodies by part.
var bodies := {}
## Seconds everything has been still.
var still_for := 0.0
## How far the chest is pushed in, 0 to 1 (CPR shows it on the torso).
var squash := 0.0
var _offsets := {}
## Each joint's own scale in its parent (the head is drawn bigger than
## life), kept while the bodies move it.
var _own_scale := {}
var _scale := 1.0
var _frozen := false


## Makes a rig go limp where it stands (or sits), with a push to start the
## fall. The ragdoll goes in world (the room), and holds the rig until
## release().
static func collapse(target: AvatarRig, world: Node3D, push: Vector3 = Vector3.ZERO) -> Ragdoll:
	var made := Ragdoll.new()
	made.name = "Ragdoll_" + str(target.name)
	world.add_child(made)
	made.take(target)
	if push != Vector3.ZERO:
		made.shove(push)
	return made


func take(target: AvatarRig) -> void:
	rig = target
	_scale = rig.global_transform.basis.get_scale().x * rig.joint("Hips").get_parent_node_3d().scale.x
	rig.ragdoll = self
	if rig.joint("Shadow") != null:
		# It stays behind where they stood: a body on the floor has its own.
		rig.joint("Shadow").visible = false
	rig.unconscious = true
	# The torso joint sits on the hips: straight, unscaled, so the torso
	# body carries both.
	var torso := rig.joint("Torso")
	torso.transform = Transform3D.IDENTITY
	for part: String in ORDER:
		_make_body(part)
	for part: String in LINKS:
		_link(part)


## A push on the whole body (newtons times seconds, spread by weight).
func shove(impulse: Vector3) -> void:
	freeze(false)
	var total := 0.0
	for part: String in bodies:
		total += (bodies[part] as RigidBody3D).mass
	for part: String in bodies:
		var body: RigidBody3D = bodies[part]
		body.apply_central_impulse(impulse * body.mass / total)
	still_for = 0.0


## The feet go out from under: the legs are kicked along way (newtons
## times seconds) and the chest tips back the other way, so the body goes
## down on its back, the way a slip on a wet floor ends.
func trip(way: Vector3, strength: float) -> void:
	freeze(false)
	var flat := Vector3(way.x, 0.0, way.z).normalized() if Vector2(way.x, way.z).length() > 0.001 else Vector3.FORWARD
	for part in ["shin_l", "shin_r"]:
		(bodies[part] as RigidBody3D).apply_central_impulse(flat * strength * 0.22 + Vector3.UP * strength * 0.06)
	for part in ["thigh_l", "thigh_r"]:
		(bodies[part] as RigidBody3D).apply_central_impulse(flat * strength * 0.12)
	(bodies["torso"] as RigidBody3D).apply_central_impulse(-flat * strength * 0.2)
	still_for = 0.0


## A defibrillator's shock: the chest and arms jump.
func jolt(strength: float = 1.0) -> void:
	freeze(false)
	(bodies["torso"] as RigidBody3D).apply_central_impulse(Vector3.UP * 55.0 * strength)
	for part in ["arm_l", "arm_r", "forearm_l", "forearm_r"]:
		(bodies[part] as RigidBody3D).apply_central_impulse(Vector3.UP * 2.2 * strength)
	for part in ["thigh_l", "thigh_r"]:
		(bodies[part] as RigidBody3D).apply_central_impulse(Vector3.UP * 3.0 * strength)
	still_for = 0.0


## Holds every body where it is (true) or lets physics move them again.
func freeze(on: bool) -> void:
	if on == _frozen:
		return
	_frozen = on
	for part: String in bodies:
		var body: RigidBody3D = bodies[part]
		body.freeze = on
		if not on:
			body.sleeping = false


func is_frozen() -> bool:
	return _frozen


## True once everything has been still for SETTLE_TIME.
func settled() -> bool:
	return _frozen or still_for >= SETTLE_TIME


## Where the chest is, for the camera and the hands.
func chest_point() -> Vector3:
	var torso: RigidBody3D = bodies["torso"]
	return torso.global_transform * Vector3(0, 0.12 * _scale, 0.12 * _scale)


## Which way the chest faces (up, for someone on their back).
func chest_facing() -> Vector3:
	return (bodies["torso"] as RigidBody3D).global_transform.basis.z.normalized()


func head_point() -> Vector3:
	return (bodies["head"] as RigidBody3D).global_position


## Rolls the body onto its back, lying straight where it fell: what anyone
## does before CPR. Frozen there.
func lay_flat(floor_y: float, spot: Variant = null, way: Variant = null) -> void:
	var at := torso_spot()
	if spot != null:
		at = Vector3((spot as Vector2).x, 0.0, (spot as Vector2).y)
	var along := lying_along()
	if way != null and (way as Vector2).length() > 0.01:
		along = Vector3((way as Vector2).x, 0.0, (way as Vector2).y).normalized()
	at.y = floor_y + 0.12 * _scale
	# On the back: chest (z) up, head (y) along the floor the way it lay.
	var lying := Transform3D(Basis(along.cross(Vector3.UP), along, Vector3.UP).orthonormalized(), at)
	freeze(true)
	var rest := _rest_layout()
	for part: String in ORDER:
		var body: RigidBody3D = bodies[part]
		body.global_transform = lying * rest[part]
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
	_sync_rig()


## Where the torso is now (in the world).
func torso_spot() -> Vector3:
	return (bodies["torso"] as RigidBody3D).global_position


## Which way the head points along the floor (from the hips), flat.
func lying_along() -> Vector3:
	var along := (bodies["torso"] as RigidBody3D).global_transform.basis.y
	along.y = 0.0
	return along.normalized() if along.length() > 0.01 else Vector3.FORWARD


## How far the body reaches from the torso's middle along the floor, lying
## straight: towards the feet, and towards the top of the head.
func reach() -> Vector2:
	return Vector2(1.05, 0.55) * _scale


## Gives the rig back to its own posing and removes the bodies.
func release() -> void:
	if rig != null and is_instance_valid(rig):
		rig.ragdoll = null
		rig.unconscious = false
		rig.joint("Torso").transform = Transform3D.IDENTITY
		var hips := rig.joint("Hips")
		hips.transform = Transform3D(Basis.IDENTITY, Vector3(0, AvatarRig.HIP_HEIGHT, 0))
		for name_of in ["Head", "ShoulderL", "ShoulderR", "ElbowL", "ElbowR", "HipL", "HipR", "KneeL", "KneeR"]:
			var node := rig.joint(name_of)
			node.rotation = Vector3.ZERO
	queue_free()


func _physics_process(delta: float) -> void:
	if rig == null or not is_instance_valid(rig):
		queue_free()
		return
	if not _frozen:
		var still := true
		for part: String in bodies:
			var body: RigidBody3D = bodies[part]
			if body.linear_velocity.length() > STILL_SPEED or body.angular_velocity.length() > STILL_SPIN:
				still = false
				break
		still_for = still_for + delta if still else 0.0
	_sync_rig()


## Puts each rig joint where its body is. The torso joint (on the hips)
## takes the chest's squash first, so the head and arms are placed after it.
func _sync_rig() -> void:
	for part: String in ORDER:
		var body: RigidBody3D = bodies[part]
		var node := rig.joint(str(PARTS[part]["joint"]))
		var basis := body.global_transform.basis.orthonormalized()
		var offset: Vector3 = _offsets[part]
		node.global_transform = Transform3D(basis * Basis.from_scale(Vector3.ONE * _scale * float(_own_scale[part])),
			body.global_position + basis * offset)
		if part == "torso":
			rig.joint("Torso").transform = Transform3D(
				Basis.from_scale(Vector3(1.0, 1.0, 1.0 - 0.28 * clampf(squash, 0.0, 1.0))), Vector3.ZERO)


func _make_body(part: String) -> void:
	var spec: Dictionary = PARTS[part]
	var node := rig.joint(str(spec["joint"]))
	var joint_global := node.global_transform
	var basis := joint_global.basis.orthonormalized()
	var centre: Vector3 = joint_global * (spec["centre"] as Vector3)
	var body := RigidBody3D.new()
	body.name = part
	body.mass = float(spec["mass"])
	body.collision_layer = PhysicsWorld.BODIES
	body.collision_mask = PhysicsWorld.ROOM
	body.linear_damp = 0.15
	body.angular_damp = 1.6
	body.can_sleep = true
	var material := PhysicsMaterial.new()
	material.friction = 0.9
	material.bounce = 0.05
	body.physics_material_override = material
	var shape := CollisionShape3D.new()
	if spec.has("box"):
		var box := BoxShape3D.new()
		box.size = (spec["box"] as Vector3) * _scale
		shape.shape = box
	elif spec.has("sphere"):
		var sphere := SphereShape3D.new()
		sphere.radius = float(spec["sphere"]) * _scale
		shape.shape = sphere
	else:
		var capsule := CapsuleShape3D.new()
		var sizes: Array = spec["capsule"]
		capsule.radius = float(sizes[0]) * _scale
		capsule.height = float(sizes[1]) * _scale + capsule.radius * 2.0
		shape.shape = capsule
	body.add_child(shape)
	add_child(body)
	body.global_transform = Transform3D(basis, centre)
	_offsets[part] = basis.inverse() * (joint_global.origin - centre)
	_own_scale[part] = node.scale.x
	bodies[part] = body


func _link(part: String) -> void:
	var link: Array = LINKS[part]
	var parent: RigidBody3D = bodies[str(link[0])]
	var child: RigidBody3D = bodies[part]
	var anchor := rig.joint(str(PARTS[part]["joint"])).global_transform
	var joint: Joint3D
	if str(link[1]) == "x":
		var hinge := Generic6DOFJoint3D.new()
		for axis in ["x", "y", "z"]:
			hinge.set("linear_limit_%s/enabled" % axis, true)
			hinge.set("linear_limit_%s/upper_distance" % axis, 0.0)
			hinge.set("linear_limit_%s/lower_distance" % axis, 0.0)
			hinge.set("angular_limit_%s/enabled" % axis, true)
		hinge.set("angular_limit_x/lower_angle", -float(link[3]))
		hinge.set("angular_limit_x/upper_angle", -float(link[2]))
		for axis in ["y", "z"]:
			hinge.set("angular_limit_%s/lower_angle" % axis, -0.05)
			hinge.set("angular_limit_%s/upper_angle" % axis, 0.05)
		joint = hinge
	else:
		var cone := ConeTwistJoint3D.new()
		cone.swing_span = float(link[2])
		cone.twist_span = float(link[3])
		cone.softness = 0.8
		cone.relaxation = 1.0
		joint = cone
	joint.name = "Joint_" + part
	add_child(joint)
	# Cone joints twist round their x axis: point it along the limb (up the
	# neck, down an arm or a leg).
	var basis := anchor.basis.orthonormalized()
	if str(link[1]) == "cone":
		basis = basis * Basis(Vector3(0, 0, 1), PI / 2.0 if part == "head" else -PI / 2.0)
	joint.global_transform = Transform3D(basis, anchor.origin)
	joint.node_a = joint.get_path_to(parent)
	joint.node_b = joint.get_path_to(child)
	joint.exclude_nodes_from_collision = true


## Each body's place relative to the torso in a straight standing pose,
## for lay_flat().
func _rest_layout() -> Dictionary:
	var s := _scale
	var layout := {}
	var torso_centre := Vector3(0, 0.26, 0) * s
	var hip := Vector3.ZERO
	# Lying on the back the torso's z points up: limbs rest on the floor,
	# a little below the chest's middle; the head is bigger than the chest
	# is deep.
	var spots := {
		"torso": torso_centre,
		"head": Vector3(0, 0.565 + 0.17, 0.06) * s,
		"arm_l": Vector3(-0.24, 0.46 - 0.15, -0.07) * s,
		"arm_r": Vector3(0.24, 0.46 - 0.15, -0.07) * s,
		"forearm_l": Vector3(-0.25, 0.46 - 0.3 - 0.16, -0.075) * s,
		"forearm_r": Vector3(0.25, 0.46 - 0.3 - 0.16, -0.075) * s,
		"thigh_l": Vector3(-0.09, -0.17, -0.05) * s,
		"thigh_r": Vector3(0.09, -0.17, -0.05) * s,
		"shin_l": Vector3(-0.09, -0.34 - 0.18, -0.065) * s,
		"shin_r": Vector3(0.09, -0.34 - 0.18, -0.065) * s,
	}
	for part: String in spots:
		layout[part] = Transform3D(Basis.IDENTITY, (spots[part] as Vector3) - torso_centre + hip)
	return layout

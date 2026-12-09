extends SceneTree
## Checks the game's physics in a real running world, frame by frame (the
## unit tests can't step physics): a body collapses standing and sitting,
## falls to the floor, settles with its joints bending the right way, is
## laid flat for CPR, and jumps under a shock; loose things knocked off a
## desk land and settle. Prints PASS or FAIL for each and exits non-zero on
## any failure.
##
##   godot --headless --path . -s res://tools/physics_check.gd

const FLOOR := Rect2(-4, -4, 8, 8)

var _world: Node3D
var _checks: Array = []
var _failed := 0
var _step := 0
var _frames := 0
var _state := {}


func _initialize() -> void:
	_world = Node3D.new()
	_world.name = "PhysicsCheck"
	root.add_child(_world)
	PhysicsWorld.floor_slab(_world, 0.0, FLOOR)
	PhysicsWorld.walls(_world, 0.0, FLOOR)
	# A bench to sit on and fall off.
	PhysicsWorld.box(_world, Vector3(2.0, 0.22, 0.0), Vector3(1.4, 0.44, 0.45), "Bench")
	_checks = [_standing, _sitting, _flat_and_shock, _props]


func _physics_process(_delta: float) -> bool:
	_frames += 1
	if _step >= _checks.size():
		print("\n%s: %d of %d checks failed" % ["FAIL" if _failed > 0 else "PASS", _failed, _checks.size()])
		quit(1 if _failed > 0 else 0)
		return true
	var check: Callable = _checks[_step]
	var done: bool = check.call()
	if done:
		_step += 1
		_frames = 0
		_state = {}
	return false


func _expect(ok: bool, what: String) -> void:
	print("%s %s" % ["  ok  " if ok else "  FAIL", what])
	if not ok:
		_failed += 1


func _rig(at: Vector3, sitting: bool) -> AvatarRig:
	var rig := AvatarRig.new(AvatarConfig.new())
	rig.sitting = sitting
	rig.position = at
	_world.add_child(rig)
	rig.set_pose(0.0, 0.0)
	return rig


func _joints_bend_right(rig: AvatarRig, label: String) -> void:
	for knee in ["KneeL", "KneeR"]:
		var bend := rig.joint(knee).rotation.x
		_expect(bend > -0.35 and bend < 2.7, "%s: %s bends back, not forward (%.2f)" % [label, knee, bend])
	for elbow in ["ElbowL", "ElbowR"]:
		var bend := rig.joint(elbow).rotation.x
		_expect(bend < 0.35 and bend > -2.7, "%s: %s bends forward, not back (%.2f)" % [label, elbow, bend])


func _no_part_under_floor(doll: Ragdoll, label: String) -> void:
	var lowest := INF
	for part: String in doll.bodies:
		var at := (doll.bodies[part] as RigidBody3D).global_position
		if is_nan(at.x) or is_nan(at.y) or is_nan(at.z):
			_expect(false, "%s: %s has no position" % [label, part])
			return
		lowest = minf(lowest, at.y)
	_expect(lowest > -0.02, "%s: nothing sinks through the floor (lowest %.2f m)" % [label, lowest])


func _standing() -> bool:
	if _frames == 1:
		print("A standing body collapses")
		var rig := _rig(Vector3(-1.5, 0, 0), false)
		_state["doll"] = Ragdoll.collapse(rig, _world, Vector3(0, 0, 25))
		_state["start"] = rig.joint("Head").global_position.y
		return false
	var doll: Ragdoll = _state["doll"]
	if not doll.settled() and _frames < 60 * 8:
		return false
	var head := doll.head_point().y
	_expect(_frames < 60 * 8, "settles within 8 s (%.1f s)" % (_frames / 60.0))
	_expect(head < 0.45, "the head ends near the floor (%.2f m, from %.2f)" % [head, float(_state["start"])])
	_no_part_under_floor(doll, "standing")
	_joints_bend_right(doll.rig, "standing")
	doll.release()
	return true


func _sitting() -> bool:
	if _frames == 1:
		print("Someone on a bench slumps off it")
		var rig := _rig(Vector3(2.0, 0, 0.12), true)
		rig.position.y = 0.0
		_state["doll"] = Ragdoll.collapse(rig, _world, Vector3(0, 0, 20))
		return false
	var doll: Ragdoll = _state["doll"]
	if not doll.settled() and _frames < 60 * 8:
		return false
	_expect(_frames < 60 * 8, "settles within 8 s (%.1f s)" % (_frames / 60.0))
	var torso := (doll.bodies["torso"] as RigidBody3D).global_position
	_expect(torso.y < 0.5, "slumps down, off the seat or against it (torso at %.2f m)" % torso.y)
	_no_part_under_floor(doll, "sitting")
	_joints_bend_right(doll.rig, "sitting")
	_state["keep"] = doll
	doll.release()
	return true


func _flat_and_shock() -> bool:
	if _frames == 1:
		print("Laid flat for CPR, then shocked")
		var rig := _rig(Vector3(0, 0, -1.5), false)
		var doll := Ragdoll.collapse(rig, _world, Vector3(10, 0, 0))
		_state["doll"] = doll
		return false
	var doll: Ragdoll = _state["doll"]
	if not _state.has("flat"):
		if not doll.settled() and _frames < 60 * 8:
			return false
		doll.lay_flat(0.0)
		_state["flat"] = _frames
		var facing := doll.chest_facing()
		_expect(facing.y > 0.95, "on the back, chest up (%.2f)" % facing.y)
		_expect(absf(doll.chest_point().y - 0.2) < 0.15, "the chest is at kneeling height (%.2f m)" % doll.chest_point().y)
		_expect(doll.is_frozen(), "held still for the compressions")
		doll.squash = 1.0
		return false
	if not _state.has("shocked"):
		if _frames - int(_state["flat"]) < 10:
			return false
		var torso := doll.rig.joint("Torso")
		_expect(torso.scale.z < 0.8, "pushing squashes the chest (z scale %.2f)" % torso.scale.z)
		doll.squash = 0.0
		_state["before"] = (doll.bodies["torso"] as RigidBody3D).global_position.y
		_state["peak"] = _state["before"]
		doll.jolt()
		_state["shocked"] = _frames
		return false
	var y := (doll.bodies["torso"] as RigidBody3D).global_position.y
	_state["peak"] = maxf(float(_state["peak"]), y)
	var since := _frames - int(_state["shocked"])
	if since < 20 or (not doll.settled() and since < 60 * 5):
		return false
	var rise := float(_state["peak"]) - float(_state["before"])
	_expect(rise > 0.02 and rise < 0.4, "the shock jolts the body up a little (%.0f cm)" % (rise * 100.0))
	_expect(since < 60 * 5, "and it settles again (%.1f s)" % (since / 60.0))
	_no_part_under_floor(doll, "shocked")
	doll.release()
	return true


func _props() -> bool:
	if _frames == 1:
		print("Loose things knocked off a desk")
		PhysicsWorld.box(_world, Vector3(0, 0.45, 2.5), Vector3(1.2, 0.9, 0.6), "Desk")
		var things: Array = []
		for kind in LooseProp.KINDS:
			var prop := LooseProp.make(str(kind))
			_world.add_child(prop)
			prop.global_position = Vector3(-0.4 + things.size() * 0.4, 0.95, 2.5)
			things.append(prop)
		_state["things"] = things
		return false
	var things: Array = _state["things"]
	if _frames == 30:
		for prop: LooseProp in things:
			_expect(prop.global_position.y > 0.85, "%s rests on the desk until knocked" % prop.kind)
			prop.knock(Vector3(0, 0, 1))
		return false
	if _frames < 30:
		return false
	var all_still := true
	for prop: LooseProp in things:
		if not prop.still():
			all_still = false
	if not all_still and _frames < 60 * 8:
		return false
	for prop: LooseProp in things:
		_expect(prop.global_position.y < 0.3, "%s ends on the floor (%.2f m)" % [prop.kind, prop.global_position.y])
		_expect(prop.global_position.y > -0.02, "%s doesn't fall through it" % prop.kind)
	_expect(_frames < 60 * 8, "everything settles within 8 s")
	return true

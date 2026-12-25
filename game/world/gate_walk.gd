class_name GateWalk
extends EyesWalk
## The first Monday, 06:52: along the compound from the tea stall to the
## glass doors, with the letter in one hand (EyesWalk "gate"). Whoever
## stands still long enough is asked about it by the guard, and remembered.

const DOORS := Vector3(4.5, 0, 0.55)

var front: HospitalFront
var _glass_self: AvatarRig
## The chai in Rafiq Chacha's hand, till it's in yours.
var _his: Node3D
var _siren := false


func _build_place() -> void:
	colour_out = Color(0.93, 0.97, 0.97)
	front = HospitalFront.new(true, false)
	front.name = "HospitalFront"
	front.manual_time = true
	add_child(front)
	var world := front.get_node("WorldEnvironment") as WorldEnvironment
	camera.environment = world.environment
	front.remove_child(world)
	world.queue_free()
	# Not here yet: it comes past on the road in a moment.
	front.ambulance.position = HospitalFront.ROAD_START + Vector3(-14, 0, 0)
	path.add_point(Vector3(16.0, 0, 3.3), Vector3.ZERO, Vector3(-0.9, 0, 0.05))
	path.add_point(Vector3(13.5, 0, 3.34), Vector3(0.9, 0, 0.0), Vector3(-1.0, 0, 0.0))
	path.add_point(Vector3(8.7, 0, 3.2), Vector3(1.2, 0, 0.0), Vector3(-1.2, 0, 0.0))
	path.add_point(Vector3(5.6, 0, 3.0), Vector3(1.0, 0, 0.1), Vector3(-0.8, 0, -0.1))
	path.add_point(Vector3(4.5, 0, 1.85), Vector3(0.0, 0, 0.7))
	# The stall's owner is somebody now; the one the street came with goes home.
	var seller := front.find_child("TeaSeller", true, false)
	if seller != null:
		seller.get_parent().remove_child(seller)
		seller.queue_free()
	var rafiq := person("rafiq", HospitalFront.TEA + Vector3(0.15, 0, -0.78), -0.1)
	rafiq.set_gesture("hand_over")
	_his = _chai()
	_his.name = "HisChai"
	rafiq.joint("ElbowR").add_child(_his)
	# Upright in a forearm that is held out.
	_his.position = Vector3(0, -0.345, 0.0)
	_his.rotation.x = 1.82
	var guard := person("dagdu", Vector3(8.75, 0, 1.75), 0.0)
	guard.set_gesture("fold_arms")
	_cap(guard)
	# Somebody who got here before you, on the bench.
	var waiting := stranger("m", 63, 4, Vector3(8.75, 0, 0.72), 0.0)
	waiting.sitting = true
	waiting.set_mood(AvatarConfig.Mood.TIRED)
	_reflect()
	hand("R", Props.make("letter")).rotation = Vector3(0.5, 0.1, 0)


## Security's cap, half a size too big.
func _cap(rig: AvatarRig) -> void:
	var head := rig.joint("Head")
	var top := 0.0
	for part in head.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		top = maxf(top, (mesh.transform * mesh.get_aabb()).end.y)
	var khaki := Color("#8A7A4E")
	LowPoly.put(head, LowPoly.cylinder(0.2, 0.165, 0.07, 10, khaki), Vector3(0, top - 0.01, 0.0))
	LowPoly.put(head, LowPoly.cylinder(0.168, 0.168, 0.05, 10, Color("#2B2F33")), Vector3(0, top - 0.06, 0.0))
	LowPoly.put(head, LowPoly.soft_box(Vector3(0.24, 0.015, 0.12), Color("#2B2F33"), 0.01), Vector3(0, top - 0.075, 0.19), Vector3(0.3, 0, 0))
	LowPoly.put(head, LowPoly.box(Vector3(0.045, 0.045, 0.012), Color("#E2B93B")), Vector3(0, top - 0.005, 0.185))


## The new doctor in the glass of the doors: them, the other way round, and
## a little smaller than they feel.
func _reflect() -> void:
	_glass_self = AvatarRig.new(profile.avatar)
	_glass_self.name = "Reflection"
	_glass_self.outfit = "doctor"
	_glass_self.position = DOORS + Vector3(0.0, 0.05, -0.22)
	add_child(_glass_self)
	_glass_self.set_mood(AvatarConfig.Mood.WORRIED)
	_glass_self.hold("letter", "L")
	var pane := LowPoly.box(Vector3(1.96, 2.3, 0.01), Color.WHITE)
	var clear := StandardMaterial3D.new()
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	clear.albedo_color = Color(0.56, 0.78, 0.78, 0.42)
	pane.material_override = clear
	LowPoly.put(self, pane, DOORS + Vector3(0, 1.2, 0.17))
	for x: float in [-0.98, 0.98]:
		LowPoly.put(self, LowPoly.box(Vector3(0.05, 2.34, 0.05), Color("#7E8D93")), DOORS + Vector3(x, 1.18, 0.17))


func _step_sound() -> void:
	Sfx.play(self, "gravel" if at < length() - 2.2 else "step", -12.0)


## A small glass of chai, as one hand gives it to another.
func _chai() -> Node3D:
	var made := Node3D.new()
	LowPoly.put(made, LowPoly.cylinder(0.034, 0.026, 0.09, 8, Color("#C98F5E")), Vector3(0, 0.075, -0.05))
	LowPoly.put(made, LowPoly.cylinder(0.036, 0.035, 0.018, 8, Color("#E9F0F0")), Vector3(0, 0.126, -0.05))
	return made


func _do(what: String) -> void:
	match what:
		"chai":
			hand("L", _chai())
			_his.visible = false
			Sfx.play(self, "splash", -20.0)
			(people["rafiq"] as AvatarRig).set_gesture("", "nod")
		"glass":
			look_to(DOORS + Vector3(0, 1.42, 0))
			(_hands["R"] as Node3D).set_meta("rest", Vector3(0.27, -0.3, -0.52))
		"ambulance":
			if not _siren:
				_siren = true
				Sfx.play(self, "siren", -5.0)
				front.drive_in()


func _place(delta: float) -> void:
	front.tick(delta)
	if _glass_self != null:
		_glass_self.moving = clampf(pace / PACE, 0.0, 1.0)
		# What is in a mirror comes nearer as you do.
		var far := clampf((camera.position - DOORS).length() / 9.0, 0.0, 1.0)
		_glass_self.scale = Vector3(-1, 1, 1) * lerpf(0.96, 0.7, far)

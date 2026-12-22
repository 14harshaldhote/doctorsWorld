class_name DroppedTool
extends RigidBody3D
## An instrument that slipped out of the doctor's hand (1.36.0). It falls,
## bounces and slides like the bit of steel it is, on the theatre's floor or
## the player's own, and stops at whatever stands there. Nobody picks it up
## and uses it again.

## How long it may roll about before it is left where it is.
const SETTLED := 6.0

var tool := ""
var landed := false
var _for := 0.0


func _init(what: String) -> void:
	tool = what
	name = "Dropped" + what.to_pascal_case()
	collision_layer = PhysicsWorld.PROPS
	collision_mask = PhysicsWorld.ROOM | PhysicsWorld.PROPS
	mass = 0.12
	contact_monitor = true
	max_contacts_reported = 2
	continuous_cd = true
	angular_damp = 0.6
	var steel := PhysicsMaterial.new()
	steel.friction = 0.35
	steel.bounce = 0.1 if what == "swab" else 0.42
	physics_material_override = steel
	var model := Instruments.make(what)
	model.scale = Vector3.ONE * GlovedHands.HELD_SIZE
	add_child(model)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var long := (float(Instruments.TIPS.get(what, 0.07)) + 0.06) * GlovedHands.HELD_SIZE
	box.size = Vector3(0.03, 0.018, long)
	shape.shape = box
	add_child(shape)
	body_entered.connect(_on_hit)


func _on_hit(_what: Node) -> void:
	if not landed or linear_velocity.length() > 0.8:
		Sfx.play_at(self, "thud" if tool == "swab" else "clatter", -14.0 if landed else -8.0)
	landed = true


func _physics_process(delta: float) -> void:
	_for += delta
	if _for > SETTLED or (landed and _for > 1.0 and linear_velocity.length() < 0.02 and angular_velocity.length() < 0.1):
		freeze = true
		set_physics_process(false)

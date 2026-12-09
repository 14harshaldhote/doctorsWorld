class_name LooseProp
extends RigidBody3D
## Something that can be knocked over (stage 29, physics): a steel tray of
## instruments, a glass of chai, a stack of files. It rests where it was
## put, held still, until someone knocks it; then it falls for real,
## clatters or splashes where it lands, and settles. A doctor who slept
## four hours knocks things over (Spills decides when).

signal landed(prop: LooseProp)

const KINDS := ["tray", "chai", "files", "drip", "sign", "dustbin"]
## The sound each makes landing.
const SOUNDS := {"tray": "clatter", "chai": "splash", "files": "thud", "drip": "clatter", "sign": "knock", "dustbin": "bin"}
const STILL_SPEED := 0.04

var kind := "tray"
## Knocked and not yet put back.
var knocked := false
## Has hit something since it was knocked.
var hit := false
var _home := Transform3D.IDENTITY
var _puddle: MeshInstance3D


static func make(prop_kind: String) -> LooseProp:
	var prop := LooseProp.new()
	prop.kind = prop_kind
	prop.name = prop_kind.capitalize()
	prop._build()
	return prop


func _build() -> void:
	collision_layer = PhysicsWorld.PROPS
	collision_mask = PhysicsWorld.ROOM | PhysicsWorld.BODIES | PhysicsWorld.PROPS
	contact_monitor = true
	max_contacts_reported = 2
	can_sleep = true
	freeze = true
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	var material := PhysicsMaterial.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	match kind:
		"tray":
			mass = 1.2
			material.friction = 0.35
			material.bounce = 0.25
			box.size = Vector3(0.42, 0.03, 0.3)
			LowPoly.put(self, LowPoly.box(box.size, Color("#B9C6C9")), Vector3.ZERO)
			LowPoly.put(self, LowPoly.box(Vector3(0.18, 0.012, 0.02), Color("#8D9A9D")), Vector3(-0.06, 0.021, -0.06))
			LowPoly.put(self, LowPoly.box(Vector3(0.14, 0.012, 0.016), Color("#8D9A9D")), Vector3(0.05, 0.021, 0.04),
				Vector3(0, 0.4, 0))
			LowPoly.put(self, LowPoly.cylinder(0.025, 0.025, 0.012, 6, Color("#E6EEF0")), Vector3(0.12, 0.021, -0.07))
		"chai":
			mass = 0.25
			material.friction = 0.5
			material.bounce = 0.1
			box.size = Vector3(0.07, 0.1, 0.07)
			LowPoly.put(self, LowPoly.cylinder(0.038, 0.032, 0.1, 8, Color("#EAF4F6", 0.9)), Vector3.ZERO)
			LowPoly.put(self, LowPoly.cylinder(0.034, 0.034, 0.01, 8, Color("#B7834F")), Vector3(0, 0.03, 0))
		"drip":
			# A drip stand in a corridor (stage 30): a pole on a five-legged
			# base, a bag of saline at the top. Its middle is half-way up.
			mass = 4.0
			material.friction = 0.6
			material.bounce = 0.15
			box.size = Vector3(0.36, 1.85, 0.36)
			LowPoly.put(self, LowPoly.cylinder(0.012, 0.012, 1.8, 6, Color("#C7D3D6")), Vector3(0, 0.0, 0))
			LowPoly.put(self, LowPoly.cylinder(0.18, 0.18, 0.03, 5, Color("#8FA1A6")), Vector3(0, -0.88, 0))
			LowPoly.put(self, LowPoly.box(Vector3(0.24, 0.012, 0.012), Color("#C7D3D6")), Vector3(0, 0.88, 0))
			LowPoly.put(self, LowPoly.box(Vector3(0.1, 0.18, 0.04), Color("#E8F4F8", 0.9)), Vector3(0.09, 0.76, 0))
			LowPoly.put(self, LowPoly.shadow_blob(0.2), Vector3(0, -0.9, 0))
		"sign":
			# The yellow wet floor sign, an A-frame. Its middle is half-way up.
			mass = 0.8
			material.friction = 0.5
			material.bounce = 0.2
			box.size = Vector3(0.3, 0.62, 0.26)
			for lean: float in [-0.2, 0.2]:
				LowPoly.put(self, LowPoly.box(Vector3(0.3, 0.64, 0.02), Color("#F2C230")), Vector3(0, 0, lean * 0.3),
					Vector3(lean, 0, 0))
			var caution := LabStation.label3d("CAUTION\nWET FLOOR", 22, Color("#1E1E1E"), 0.0022)
			caution.position = Vector3(0, 0.05, 0.075)
			caution.rotation = Vector3(-0.2, 0, 0)
			add_child(caution)
		"dustbin":
			# The blue plastic dustbin that is the wicket in car-park cricket.
			# Its middle is half-way up.
			mass = 1.4
			material.friction = 0.6
			material.bounce = 0.3
			box.size = Vector3(0.44, CricketMatch.BIN_TOP, 0.44)
			LowPoly.put(self, LowPoly.cylinder(0.24, 0.2, CricketMatch.BIN_TOP, 10, Color("#2F6FB0")), Vector3.ZERO)
			LowPoly.put(self, LowPoly.cylinder(0.25, 0.25, 0.04, 10, Color("#245A91")), Vector3(0, CricketMatch.BIN_TOP / 2.0, 0))
			LowPoly.put(self, LowPoly.box(Vector3(0.18, 0.12, 0.01), Color("#F2EEE4")), Vector3(0, 0.05, 0.225))
			LowPoly.put(self, LowPoly.shadow_blob(0.3), Vector3(0, -CricketMatch.BIN_TOP / 2.0 + 0.01, 0))
		_:
			mass = 0.9
			material.friction = 0.7
			material.bounce = 0.05
			box.size = Vector3(0.24, 0.07, 0.32)
			LowPoly.put(self, LowPoly.box(Vector3(0.24, 0.035, 0.32), Color("#E8C468")), Vector3(0, -0.017, 0))
			LowPoly.put(self, LowPoly.box(Vector3(0.23, 0.035, 0.31), Color("#7FB3D5")), Vector3(0.006, 0.018, 0.004),
				Vector3(0, 0.06, 0))
	physics_material_override = material
	shape.shape = box
	add_child(shape)
	body_entered.connect(_on_hit)


func _ready() -> void:
	_home = global_transform


## Puts it back where it started, held still.
func put_back() -> void:
	freeze = true
	knocked = false
	hit = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = _home
	if _puddle != null and is_instance_valid(_puddle):
		_puddle.queue_free()
	_puddle = null


## Marks where it rests now as home (after it's been placed).
func set_home() -> void:
	_home = global_transform


## Knocks it over, away along direction (on the floor's plane).
func knock(direction: Vector3, strength: float = 1.0) -> void:
	if knocked:
		return
	knocked = true
	hit = false
	freeze = false
	sleeping = false
	var flat := Vector3(direction.x, 0.0, direction.z)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	var impulse := (flat * 1.9 + Vector3.UP * 0.8) * mass * strength
	if kind == "dustbin":
		# Hit high on its side, so it tips over instead of sliding upright.
		apply_impulse(impulse, Vector3(0, CricketMatch.BIN_TOP * 0.3, 0))
	else:
		apply_central_impulse(impulse)
	apply_torque_impulse(flat.cross(Vector3.UP) * -0.04 * mass * strength)


## Knocked and come to rest (or never knocked).
func still() -> bool:
	if not knocked:
		return true
	return freeze or sleeping or (linear_velocity.length() < STILL_SPEED and angular_velocity.length() < STILL_SPEED * 4.0)


func _on_hit(_other: Node) -> void:
	if not knocked or hit:
		return
	if global_position.y > _home.origin.y - 0.15:
		# Still sliding on the desk: it hasn't landed yet.
		return
	hit = true
	Sfx.play(self, str(SOUNDS.get(kind, "thud")), -4.0)
	if kind == "chai":
		_spill()
	landed.emit(self)


## A puddle of chai where the glass landed.
func _spill() -> void:
	var parent := get_parent_node_3d()
	if parent == null:
		return
	_puddle = LowPoly.cylinder(0.16, 0.16, 0.004, 10, Color("#B7834F", 0.85))
	_puddle.name = "ChaiPuddle"
	parent.add_child(_puddle)
	var at := global_position
	_puddle.global_position = Vector3(at.x, at.y - 0.03, at.z)

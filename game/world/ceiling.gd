class_name Ceiling
extends Node3D
## The ceiling over a room, and the wall along its open front (1.27.0).
## Rooms are drawn without either, so the camera can look in from above;
## the only time anyone sees a ceiling is flat on their back on the floor
## after a faint (Faint), so this is built the first time it's needed and
## shown only then.
##
## An old government hospital's ceiling: off-white gone a little grey,
## ceiling fans every few metres (not turning: the narration of a slip
## says so), tube lights between them, and a brown water stain where the
## monsoon got in.

const HEIGHT := 3.2
const PAINT := Color("#E4E5DD")
const FAN := Color("#D8D2C2")
const ROD := Color("#5A5F60")
const TUBE := Color("#F4F8F4")
const BATTEN := Color("#C9CCC6")
const STAIN := Color("#C8B990")
## Fans and lights about this far apart.
const SPACING := 4.0

static var _paints := {}


## A ceiling over rect (x and z, in the parent's space), floor at floor_y,
## with a wall along the front edge (rect's largest z). Starts hidden.
static func make(parent: Node3D, rect: Rect2, floor_y: float, wall_colour: Color, seed: int) -> Ceiling:
	var made := Ceiling.new()
	made.name = "Ceiling"
	made.visible = false
	parent.add_child(made)
	made._build(rect, floor_y, wall_colour, seed)
	return made


func _build(rect: Rect2, floor_y: float, wall_colour: Color, seed: int) -> void:
	var rng := SeededRandom.new(absi(seed) % 1000003 + 1)
	var top := floor_y + HEIGHT
	var centre := Vector3(rect.get_center().x, top + 0.04, rect.get_center().y)
	# The ceiling itself, lit a little from below (the tubes, the bounce off
	# the floor), since the room's sun only reaches its top.
	var slab := LowPoly.box(Vector3(rect.size.x + 0.6, 0.08, rect.size.y + 0.6), PAINT, "Slab")
	slab.material_override = _lit(PAINT, 0.55)
	LowPoly.put(self, slab, centre)
	var wall := LowPoly.box(Vector3(rect.size.x + 0.6, HEIGHT, 0.2), wall_colour, "FrontWall")
	wall.material_override = _lit(wall_colour, 0.35)
	LowPoly.put(self, wall, Vector3(centre.x, floor_y + HEIGHT * 0.5, rect.end.y + 0.1))
	# A cornice where the walls meet the ceiling.
	var cornice := _lit(PAINT.darkened(0.08), 0.45)
	for z: float in [rect.position.y + 0.02, rect.end.y - 0.02]:
		var strip := LowPoly.box(Vector3(rect.size.x + 0.4, 0.08, 0.08), PAINT, "Cornice")
		strip.material_override = cornice
		LowPoly.put(self, strip, Vector3(centre.x, top - 0.04, z))
	var across := maxi(1, roundi(rect.size.x / SPACING))
	var deep := maxi(1, roundi(rect.size.y / SPACING))
	for ix in across:
		for iz in deep:
			var x := rect.position.x + rect.size.x * (ix + 0.5) / across
			var z := rect.position.y + rect.size.y * (iz + 0.5) / deep
			_fan(Vector3(x, top, z), rng.range_float(0.0, TAU))
	for ix in across + 1:
		for iz in deep:
			if ix == 0 or ix == across:
				continue
			var x := rect.position.x + rect.size.x * ix / across
			var z := rect.position.y + rect.size.y * (iz + 0.5) / deep
			_tube(Vector3(x, top, z))
	# A water stain, off to one side, and a crack running from it.
	var spot := Vector3(lerpf(rect.position.x + 1.0, rect.end.x - 1.0, rng.next_float()), top - 0.002,
		lerpf(rect.position.y + 1.0, rect.end.y - 1.0, rng.next_float()))
	var stain_paint := StandardMaterial3D.new()
	stain_paint.albedo_color = STAIN
	stain_paint.roughness = 1.0
	stain_paint.emission_enabled = true
	stain_paint.emission = STAIN * 0.5
	for ring in 3:
		var patch := LowPoly.cylinder(0.55 - ring * 0.15, 0.55 - ring * 0.15, 0.004, 9, STAIN, "Stain")
		var shade := stain_paint.duplicate() as StandardMaterial3D
		shade.albedo_color = STAIN.darkened(0.06 * ring)
		shade.emission = shade.albedo_color * 0.5
		patch.material_override = shade
		LowPoly.put(self, patch, spot + Vector3(ring * 0.06, -0.001 * ring, ring * -0.04),
			Vector3(0, rng.range_float(0.0, TAU), 0), Vector3(1.5 - ring * 0.1, 1.0, 0.9))
	var crack := LowPoly.box(Vector3(1.1, 0.004, 0.012), Color("#8E8A80"), "Crack")
	crack.material_override = _lit(Color("#8E8A80"), 0.3)
	LowPoly.put(self, crack, spot + Vector3(0.75, -0.004, 0.1), Vector3(0, 0.4, 0))


## The fan nearest a point on the floor moves over it (its own x and z),
## and the stain beside it: what someone lying there sees first. Takes
## parent-space x and z.
func fan_over(point: Vector3) -> void:
	var nearest: Node3D = null
	for child: Node in get_children():
		if child is Node3D and str(child.name).begins_with("Fan"):
			var fan := child as Node3D
			if nearest == null or _flat(fan.position, point) < _flat(nearest.position, point):
				nearest = fan
	if nearest != null:
		nearest.position = Vector3(point.x, nearest.position.y, point.z)
	var shift := Vector3.ZERO
	for child: Node in get_children():
		if child is Node3D and str(child.name).begins_with("Stain"):
			var stain := child as Node3D
			if shift == Vector3.ZERO:
				shift = Vector3(point.x + 0.9, 0.0, point.z - 0.7) - Vector3(stain.position.x, 0.0, stain.position.z)
			stain.position += shift
		elif child is Node3D and str(child.name).begins_with("Crack") and shift != Vector3.ZERO:
			(child as Node3D).position += shift


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## A ceiling fan: rod, motor and three blades, standing still.
func _fan(at: Vector3, turn: float) -> void:
	var fan := LowPoly.joint(self, "Fan", at)
	var rod := LowPoly.cylinder(0.022, 0.022, 0.36, 6, ROD, "Rod")
	rod.material_override = _lit(ROD, 0.3)
	LowPoly.put(fan, rod, Vector3(0, -0.18, 0))
	var paint := _lit(FAN, 0.45)
	var motor := LowPoly.cylinder(0.11, 0.13, 0.11, 10, FAN, "Motor")
	motor.material_override = paint
	LowPoly.put(fan, motor, Vector3(0, -0.41, 0))
	var cap := LowPoly.cylinder(0.05, 0.05, 0.05, 8, FAN, "Cap")
	cap.material_override = paint
	LowPoly.put(fan, cap, Vector3(0, -0.48, 0))
	for blade in 3:
		var angle := turn + blade * TAU / 3.0
		var arm := LowPoly.joint(fan, "Blade", Vector3(0, -0.43, 0), Vector3(0, angle, 0))
		var piece := LowPoly.box(Vector3(0.13, 0.012, 0.62), FAN, "Paddle")
		piece.material_override = paint
		# Blades are pitched a little, and dusty on top.
		LowPoly.put(arm, piece, Vector3(0, 0, 0.44), Vector3(0, 0, 0.12))


## A tube light on its batten, glowing.
func _tube(at: Vector3) -> void:
	var batten := LowPoly.box(Vector3(0.09, 0.05, 1.25), BATTEN, "Batten")
	batten.material_override = _lit(BATTEN, 0.4)
	LowPoly.put(self, batten, at + Vector3(0, -0.03, 0))
	var tube := LowPoly.cylinder(0.022, 0.022, 1.2, 6, TUBE, "Tube")
	tube.material_override = LowPoly.glow(TUBE, 2.2)
	LowPoly.put(self, tube, at + Vector3(0, -0.075, 0), Vector3(PI / 2, 0, 0))


## A matte paint that glows a little of its own colour, as if lit from
## below (one for each colour and share).
static func _lit(colour: Color, share: float) -> StandardMaterial3D:
	var key := "%s/%s" % [colour.to_html(), share]
	if _paints.has(key):
		return _paints[key]
	var made := StandardMaterial3D.new()
	made.albedo_color = colour
	made.roughness = 0.95
	made.metallic_specular = 0.1
	made.emission_enabled = true
	made.emission = colour * share
	_paints[key] = made
	return made

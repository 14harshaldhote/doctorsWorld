class_name GroundShadow
extends RefCounted
## The shadow a thing really has under the lamps of a room (1.40.0): not an
## oval but the frame, the wheels and the feet, dark where they touch and
## lighter the higher they are. It is what makes something stand on a real
## floor and not float over it.
##
## Nothing is worked out while the game runs. tools/make_shadows.gd asks every
## point of the floor how much of the room it can still see past the thing,
## and keeps the answer as a small picture in assets/shadows.

const FOLDER := "res://assets/shadows"
## How dark they are under a room's lamps, and in the sun.
const INDOORS := 0.92
const OUTDOORS := 1.0

static var _places := {}
static var _materials := {}


## The shadow of this thing ("bed", "person"...), to be put where it stands.
static func under(what: String) -> MeshInstance3D:
	if _places.is_empty():
		_places = JSON.parse_string(FileAccess.get_file_as_string(FOLDER.path_join("places.json")))
	var on: Array = _places[what]
	var quad := PlaneMesh.new()
	quad.size = Vector2(float(on[2]), float(on[3]))
	quad.center_offset = Vector3(float(on[0]), 0.003, float(on[1]))
	var node := MeshInstance3D.new()
	node.name = "GroundShadow"
	node.mesh = quad
	node.material_override = _material(what)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func _material(what: String) -> StandardMaterial3D:
	if not _materials.has(what):
		var made := StandardMaterial3D.new()
		made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.albedo_color = Color(0.02, 0.03, 0.035, INDOORS)
		made.albedo_texture = load(FOLDER.path_join(what + ".png"))
		made.texture_repeat = false
		made.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		# Under everything else that can be seen through.
		made.render_priority = -1
		_materials[what] = made
	return _materials[what]


## Darker in the sun than under a tube light.
static func in_sunlight(sun: bool) -> void:
	for what: String in _materials:
		(_materials[what] as StandardMaterial3D).albedo_color.a = OUTDOORS if sun else INDOORS

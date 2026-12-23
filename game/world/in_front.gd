class_name InFront
extends MeshInstance3D
## Real people, and the player's own hands, inside the scene (1.40.0). The
## phone draws their outline and says how far away they are (TableLink.near);
## this puts the camera's picture of them back into the scene at that
## distance. A hand over the desk covers the ward, and somebody walking round
## the bed goes behind it. Nothing about them is kept: each picture is
## written over by the next one.

## Somebody has to be this much further away than what the game drew before
## it covers them. The phone's idea of the distance is a tenth out, and a
## hand that dips in and out of a blanket looks worse than one in front.
const LEANS := 0.9


func _init() -> void:
	name = "RealPeople"
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2, 2)
	mesh = sheet
	var shader := ShaderMaterial.new()
	shader.shader = load("res://game/world/in_front.gdshader")
	# Before everything else, so that what they hide isn't drawn first.
	shader.render_priority = -100
	material_override = shader
	# It is always in the picture, whatever is being looked at.
	custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	layers = (1 << 20) - 1
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Takes in the newest picture. on: false while the scene isn't where the
## camera is, or shows through anyway. bigger: how many of the scene's metres
## one of the room's is.
func follow(link: TableLink, on: bool, bigger: float) -> void:
	visible = on and link.near != null and link.luma != null
	if not visible:
		return
	var shader := material_override as ShaderMaterial
	var back := link.crop.affine_inverse()
	shader.set_shader_parameter("luma", link.luma)
	shader.set_shader_parameter("chroma", link.chroma)
	shader.set_shader_parameter("near", link.near)
	shader.set_shader_parameter("near_points", link.near)
	shader.set_shader_parameter("across", back.x)
	shader.set_shader_parameter("down", back.y)
	shader.set_shader_parameter("corner", back.origin)
	shader.set_shader_parameter("reach", Vector2(TableLink.NEAREST, TableLink.FURTHEST))
	shader.set_shader_parameter("bigger", bigger * LEANS)

class_name RealThings
extends MeshInstance3D
## What stands on the player's own desk or floor (1.44.0): a mug, a laptop, a
## chair. The phone works out where it is (TableLink.fronts), and whatever of
## the ward is behind it is hidden, as if the ward stood there. No LiDAR
## scanner is needed for it. People and hands have their own part (InFront).
##
## Nothing the player has to touch is ever hidden: there the thing in front
## turns to glass.

## The sheet has a corner every so many points of the picture.
const EVERY := 6
## An answer older than this (seconds) is about a room that has changed.
const OLD := 0.9
## How fast things come in and go (seconds).
const FADES := 0.25
const PAST_THE_MIDDLE := 1.12

## Where nothing may be in the way, on the screen, as shares of it.
var open: Array[Rect2] = []

var _marks: ImageTexture
var _looks := 0
var _age := INF
var _shown := 0.0
var _size := Vector2i.ZERO


func _init() -> void:
	name = "RealThings"
	var shader := ShaderMaterial.new()
	shader.shader = load("res://game/world/real_things.gdshader")
	# After everything else: its edges are soft.
	shader.render_priority = 120
	material_override = shader
	custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	layers = (1 << 20) - 1
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Takes in the newest picture, and what the phone knows about the things in
## it. on: false while the scene isn't where the camera is. bigger: how many
## of the scene's metres one of the room's is. until: how far from the phone
## the scene's middle is, in the room's metres; behind it nothing is hidden.
func follow(link: TableLink, on: bool, bigger: float, until: float, delta: float) -> void:
	if link.fronts_looks != _looks:
		_looks = link.fronts_looks
		_age = 0.0
	else:
		_age += delta
	if link.fronts != null:
		_marks = link.fronts
	var there := on and link.fronts != null and link.luma != null and _age < OLD
	_shown = move_toward(_shown, 1.0 if there else 0.0, delta / FADES) if on else 0.0
	# What is gone fades where it was.
	visible = _shown > 0.0 and _marks != null and link.luma != null
	if not visible:
		return
	_fit(Vector2i(_marks.get_size()))
	var shader := material_override as ShaderMaterial
	var back := link.crop.affine_inverse()
	shader.set_shader_parameter("luma", link.luma)
	shader.set_shader_parameter("chroma", link.chroma)
	shader.set_shader_parameter("things", _marks)
	shader.set_shader_parameter("things_points", _marks)
	shader.set_shader_parameter("across", back.x)
	shader.set_shader_parameter("down", back.y)
	shader.set_shader_parameter("corner", back.origin)
	shader.set_shader_parameter("reach", Vector2(TableLink.NEAREST, TableLink.FURTHEST))
	shader.set_shader_parameter("lens", link.fronts_lens)
	shader.set_shader_parameter("since", since(link, bigger))
	shader.set_shader_parameter("bigger", bigger)
	shader.set_shader_parameter("until", until)
	shader.set_shader_parameter("shown", smoothstep(0.0, 1.0, _shown))
	var places := PackedVector4Array()
	for rect in open.slice(0, 4):
		places.append(Vector4(rect.get_center().x, rect.get_center().y, rect.size.x / 2.0, rect.size.y / 2.0))
	shader.set_shader_parameter("how_many", places.size())
	places.resize(4)
	shader.set_shader_parameter("open", places)


## From where the phone was when it looked to where it is now, in the
## scene's metres.
static func since(link: TableLink, bigger: float) -> Transform3D:
	var moved := link.pose.affine_inverse() * link.fronts_from
	return Transform3D(moved.basis, moved.origin * bigger / link.bigger)


## How far from the phone things still count, in the room's metres, for a
## scene whose middle is there: nothing stands in front of it any more a
## little behind that, and walls do.
static func until(link: TableLink, middle: Vector3) -> float:
	return maxf(0.3, -(link.pose.affine_inverse() * middle).z / link.bigger * PAST_THE_MIDDLE)


## Places on the screen as shares of it, with a little room round them.
static func shares(places: Array[Rect2], screen: Vector2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for place in places:
		var there := place.grow(UiKit.px(10)).intersection(Rect2(Vector2.ZERO, screen))
		if there.has_area():
			out.append(Rect2(there.position / screen, there.size / screen))
	return out


## A sheet with corners all over the picture.
func _fit(size: Vector2i) -> void:
	if size == _size:
		return
	_size = size
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE
	sheet.subdivide_width = maxi(1, size.x / EVERY) - 1
	sheet.subdivide_depth = maxi(1, size.y / EVERY) - 1
	mesh = sheet

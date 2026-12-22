class_name PhonePicture
extends CanvasLayer
## The phone's camera picture, drawn behind the 3D scene, with a cover over
## it for coming and going. Used wherever the game stands in the player's
## own room: the ward on their table (TableView) and the theatre round them
## (InsideView). The picture itself comes from TableLink.

## The canvas layer it is drawn on, under everything else.
const BACKDROP := -10

## The layer it can also be drawn on over the scene, under the game's own
## buttons, so the real room shows through.
const OVER := 0

var _picture: ColorRect
var _cover: ColorRect
var _front: CanvasLayer
var _through: ColorRect


func _init() -> void:
	name = "Behind"
	layer = BACKDROP
	visible = false
	_picture = ColorRect.new()
	_picture.name = "Picture"
	var shader := ShaderMaterial.new()
	shader.shader = load("res://game/world/table_picture.gdshader")
	_picture.material = shader
	_front = CanvasLayer.new()
	_front.name = "Front"
	_front.layer = OVER
	_front.visible = false
	add_child(_front)
	_through = ColorRect.new()
	_through.name = "Through"
	_through.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_through.material = shader.duplicate()
	UiKit.fill(_through)
	_front.add_child(_through)
	_cover = ColorRect.new()
	_cover.name = "Cover"
	for rect: ColorRect in [_picture, _cover]:
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiKit.fill(rect)
		add_child(rect)


## Puts the newest picture up.
func show_picture(link: TableLink) -> void:
	_show_on(_picture.material as ShaderMaterial, link)
	if _front.visible:
		_show_on(_through.material as ShaderMaterial, link)


## Lets the real room show through whatever the game has put in it: 0 not
## at all, 1 nothing but the room.
func see_through(link: TableLink, amount: float) -> void:
	var there := visible and amount > 0.01
	if there and not _front.visible:
		_show_on(_through.material as ShaderMaterial, link)
	_front.visible = there
	(_through.material as ShaderMaterial).set_shader_parameter("show", clampf(amount, 0.0, 1.0))


func _show_on(shader: ShaderMaterial, link: TableLink) -> void:
	if link.luma == null:
		return
	var back := link.crop.affine_inverse()
	shader.set_shader_parameter("luma", link.luma)
	shader.set_shader_parameter("chroma", link.chroma)
	shader.set_shader_parameter("across", back.x)
	shader.set_shader_parameter("down", back.y)
	shader.set_shader_parameter("corner", back.origin)
	shader.set_shader_parameter("ready", true)


func cover(colour: Color, amount: float) -> void:
	_cover.color = Color(colour, clampf(amount, 0.0, 1.0))


## Draws the scene over the picture.
static func behind(environment: Environment) -> void:
	environment.background_mode = Environment.BG_CANVAS
	environment.background_canvas_max_layer = BACKDROP


## Exactly the phone's own lens, or the scene would swim in the room.
static func phone_lens(camera: Camera3D, link: TableLink) -> void:
	camera.projection = Camera3D.PROJECTION_FRUSTUM
	camera.size = 2.0 * camera.near / float(link.lens[1])
	camera.frustum_offset = Vector2(float(link.lens[2]) * camera.near / float(link.lens[0]),
		float(link.lens[3]) * camera.near / float(link.lens[1]))


## Back to the game's own lens.
static func own_lens(camera: Camera3D) -> void:
	if camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE

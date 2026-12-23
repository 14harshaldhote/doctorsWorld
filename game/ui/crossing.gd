class_name Crossing
extends CanvasLayer
## Going from the hospital into the player's own room, and back (1.38.1).
## What was on the screen a moment ago falls away in small pieces, from the
## patient outwards, and the other place is already behind it. Nothing is
## ever empty in between, and whoever lay in the bed still does.
##
## It works on one still of the screen, so it costs a phone one texture for
## less than a second.

const IN := 1.0
const OUT := 0.65
## For players who asked for less movement: a plain fade.
const CALM := 0.25
const LAYER := 90

## Tests put a picture of their own here; there is no screen to copy.
static var picture_override: Image
## The one that is falling now, or null.
static var now: Crossing

var _still: TextureRect
var _shader: ShaderMaterial
var _lasts := IN
var _gone := 0.0


## Starts one over whatever is on the screen now. from: where it opens
## first, as a share of the screen. False when there is nothing to copy.
static func begin(over: Node, lasts: float = IN, from: Vector2 = Vector2(0.5, 0.55)) -> bool:
	if not over.is_inside_tree():
		return false
	var picture := picture_override
	if picture == null:
		if DisplayServer.get_name() == "headless":
			return false
		picture = over.get_viewport().get_texture().get_image()
	if picture == null or picture.is_empty():
		return false
	if is_instance_valid(now):
		now.queue_free()
	now = Crossing.new()
	now._set_up(picture, CALM if GameSettings.current.reduce_motion else lasts, from)
	over.get_tree().root.add_child(now)
	return true


## Where a place in the world is on the screen, as a share of it.
static func share_of(camera: Camera3D, place: Vector3) -> Vector2:
	if camera == null or camera.is_position_behind(place):
		return Vector2(0.5, 0.55)
	return (camera.unproject_position(place) / camera.get_viewport().get_visible_rect().size).clamp(Vector2(0.1, 0.1), Vector2(0.9, 0.9))


func _set_up(picture: Image, lasts: float, from: Vector2) -> void:
	name = "Crossing"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_lasts = lasts
	_still = TextureRect.new()
	_still.name = "Still"
	_still.texture = ImageTexture.create_from_image(picture)
	_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.fill(_still)
	_shader = ShaderMaterial.new()
	_shader.shader = load("res://game/ui/crossing.gdshader")
	_shader.set_shader_parameter("from", from)
	_shader.set_shader_parameter("wide", float(picture.get_width()) / maxf(1.0, picture.get_height()))
	_shader.set_shader_parameter("calm", GameSettings.current.reduce_motion)
	_shader.set_shader_parameter("gone", 0.0)
	_still.material = _shader
	add_child(_still)


## How much of it has fallen away, 0 to 1.
func gone() -> float:
	return clampf(_gone / _lasts, 0.0, 1.0)


func _process(delta: float) -> void:
	# The copy itself may have taken a moment: that isn't skipped over.
	_gone += minf(delta, 0.05)
	_shader.set_shader_parameter("gone", gone())
	if _gone >= _lasts:
		if now == self:
			now = null
		queue_free()

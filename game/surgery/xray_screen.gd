class_name XrayScreen
extends Node3D
## The X-ray machine's round picture over the open hip: the thigh bone, its
## neck, the ball in its socket and the break, drawn live by a shader from
## where this patient's bones are. While the break has to be judged it goes
## from the front view to the side view and back, because a break can look
## fine from the front and gape from the side.

const RADIUS := 0.105
## How long each view stays while both have to be read.
const EACH_VIEW := 2.8
const DIP := 0.22
const SHADER := preload("res://game/surgery/xray_screen.gdshader")

## "front" or "side", for whoever wants to know what is on it.
var view := "front"
var _bones := {}
var _picture: ShaderMaterial
var _caption: Label3D
var _clock := 0.0
var _shown := ""


## bones: head, neck (its lower end) and shaft (two points), all from the
## middle of the picture, where 1 is its edge; along, up the neck.
static func make(bones: Dictionary) -> XrayScreen:
	var made := XrayScreen.new()
	made._bones = bones
	made._build()
	return made


func _build() -> void:
	name = "XrayScreen"
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * RADIUS * 2.0
	var picture := MeshInstance3D.new()
	picture.name = "Picture"
	picture.mesh = sheet
	_picture = ShaderMaterial.new()
	_picture.shader = SHADER
	picture.material_override = _picture
	add_child(picture)
	LowPoly.put(self, LowPoly.torus(RADIUS - 0.002, RADIUS + 0.007, Color("#2B373C"), 40, 6, "Rim"), Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.8, 1.0))
	_caption = Label3D.new()
	_caption.name = "Caption"
	_caption.font = UiKit.heavy_font()
	_caption.font_size = 44
	_caption.pixel_size = 0.00024
	_caption.outline_size = 10
	_caption.outline_modulate = Color(0, 0, 0, 0.7)
	_caption.modulate = Color("#DCEBEF")
	_caption.position = Vector3(0.0, 0.0012, -RADIUS * 0.84)
	_caption.rotation.x = -PI / 2.0
	add_child(_caption)
	_put("front", "lined")


## film: "lined", "rotated" (only the side view shows it) or "stuck".
func tick(film: String, both: bool, delta: float) -> void:
	_clock = _clock + delta if both else 0.0
	view = "side" if fmod(_clock, EACH_VIEW * 2.0) >= EACH_VIEW else "front"
	_put(view, film)
	# The picture goes dark for a moment while the machine swings round.
	var since := fmod(_clock, EACH_VIEW)
	var near := minf(since, EACH_VIEW - since) if both and _clock > DIP else DIP
	_picture.set_shader_parameter("lit", clampf(near / DIP, 0.0, 1.0))


func _put(which: String, film: String) -> void:
	var key := which + ":" + film
	if key == _shown:
		return
	_shown = key
	_caption.text = "L  ·  " + which.to_upper()
	var head: Vector2 = _bones["head"]
	var neck: Vector2 = _bones["neck"]
	var shaft: Array = _bones["shaft"]
	var moved := film == "stuck" or (film == "rotated" and which == "side")
	if which == "side":
		# From the side the neck runs on almost straight from the thigh.
		var tilt: float = _bones.get("tilt", 0.0)
		neck = (shaft[0] as Vector2) + Vector2(0.06, -0.06)
		head = neck + Vector2(-0.46, -0.17).rotated(tilt * 0.5)
	var along := (head - neck).normalized()
	var up := Vector2(along.y, -along.x)
	if up.y > 0.0:
		up = -up
	var stub := -along
	var ball := head
	if moved:
		# The ball has tipped back and slid off the end of the neck.
		stub = stub.rotated(0.62 if which == "side" else 0.40)
		ball = head + up * (0.085 if which == "side" else 0.075) + along * 0.02
	_picture.set_shader_parameter("shaft_from", shaft[0])
	_picture.set_shader_parameter("shaft_to", shaft[1])
	_picture.set_shader_parameter("neck_from", neck)
	_picture.set_shader_parameter("neck_to", head - along * 0.215)
	_picture.set_shader_parameter("along", along)
	_picture.set_shader_parameter("head", ball)
	_picture.set_shader_parameter("stub", stub)
	_picture.set_shader_parameter("socket", head)
	_picture.set_shader_parameter("gap", 0.085 if moved else 0.0)
	_picture.set_shader_parameter("pelvis", 0.55 if which == "side" else 1.0)

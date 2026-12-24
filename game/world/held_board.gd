class_name HeldBoard
extends Node3D
## The white board of the operating theatre, held up by whoever holds it: one
## line of the time-out at a time in large letters, and a box to tick for
## every line. In the theatre at life size it stands for a panel on the glass
## (1.41.0): it is read by looking at it, and only the answers are buttons.
##
## Letters on a phone have to be large enough to read (15 points), so the
## board is a little larger for somebody further off. Where that isn't enough
## the panel comes back (reads()).

const SIZE := Vector2(0.56, 0.4)
## How high the letters of the line are, in metres.
const LETTERS := 0.062
const PIXEL := LETTERS / 64.0
## In points: the letters it aims at, and the least it can be read at.
const AIM := 16.0
const LEAST := 13.5
const LARGEST := 1.5
## Seconds to lift it, or to put it down.
const LIFT := 0.45

## 0 hanging down, 1 held up to be read.
var lifted := 0.0
var grown := 1.0
var _head: Label3D
var _label: Label3D
var _text: Label3D
var _boxes: Array[Node3D] = []
var _said := ""


func _init() -> void:
	name = "HeldBoard"
	LowPoly.put(self, LowPoly.box(Vector3(SIZE.x + 0.03, SIZE.y + 0.03, 0.014), Color("#5E6B70"), "Frame"), Vector3(0, 0, -0.004))
	LowPoly.put(self, LowPoly.box(Vector3(SIZE.x, SIZE.y, 0.014), Color("#FBFAF5"), "White"), Vector3.ZERO)
	LowPoly.put(self, LowPoly.box(Vector3(SIZE.x, 0.062, 0.016), Color("#127C80"), "Strip"), Vector3(0, SIZE.y / 2.0 - 0.031, 0))
	# The hands that hold it, in gloves, at both sides.
	for side: float in [-1.0, 1.0]:
		LowPoly.put(self, LowPoly.box(Vector3(0.036, 0.085, 0.05), Color("#E9DDB8"), "Fingers"),
			Vector3(side * (SIZE.x / 2.0 + 0.004), -0.07, 0.002))
	_head = _letters(34, Color.WHITE, Vector3(-SIZE.x / 2.0 + 0.022, SIZE.y / 2.0 - 0.031, 0.0095))
	_label = _letters(36, Color("#127C80"), Vector3(-SIZE.x / 2.0 + 0.022, SIZE.y / 2.0 - 0.092, 0.0085))
	_text = _letters(64, UiKit.INK, Vector3(-SIZE.x / 2.0 + 0.022, 0.012, 0.0085))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.width = (SIZE.x - 0.044) / PIXEL
	_text.line_spacing = -10.0
	visible = false


func _letters(size: int, colour: Color, at: Vector3) -> Label3D:
	var made := LabStation.label3d("", size, colour, PIXEL)
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.position = at
	made.double_sided = false
	add_child(made)
	return made


## words: {head, label, text, marks}. marks has one entry a line: "confirm",
## "stop", "unsure", or "" for what hasn't been answered.
func write(words: Dictionary) -> void:
	if str(words) == _said:
		return
	_said = str(words)
	_head.text = str(words.get("head", "")).to_upper()
	_label.text = str(words.get("label", "")).to_upper()
	_text.text = str(words.get("text", ""))
	for old in _boxes:
		old.queue_free()
	_boxes.clear()
	var marks: Array = words.get("marks", [])
	for index in marks.size():
		var box := Node3D.new()
		add_child(box)
		# In the top strip, at the right: the drapes hide the lower edge.
		box.position = Vector3(SIZE.x / 2.0 - 0.034 - (marks.size() - 1 - index) * 0.046, SIZE.y / 2.0 - 0.031, 0.0085)
		_boxes.append(box)
		LowPoly.put(box, LowPoly.box(Vector3(0.036, 0.036, 0.001), Color("#5E6B70")), Vector3.ZERO)
		LowPoly.put(box, LowPoly.box(Vector3(0.029, 0.029, 0.0015), Color("#FBFAF5")), Vector3.ZERO)
		_mark(box, str(marks[index]))


## A tick, a cross or a dash, as a marker leaves it.
func _mark(box: Node3D, which: String) -> void:
	var strokes: Array = {
		"confirm": [[Vector2(-0.007, -0.004), 0.016, -PI / 4, "#1E8E6A"], [Vector2(0.006, 0.004), 0.032, PI / 3.4, "#1E8E6A"]],
		"stop": [[Vector2.ZERO, 0.036, PI / 4, "#C8402F"], [Vector2.ZERO, 0.036, -PI / 4, "#C8402F"]],
		"unsure": [[Vector2.ZERO, 0.022, 0.0, "#B87A12"]],
	}.get(which, [])
	for stroke: Array in strokes:
		var at: Vector2 = stroke[0]
		LowPoly.put(box, LowPoly.box(Vector3(float(stroke[1]), 0.0055, 0.001), Color(str(stroke[3]))),
			Vector3(at.x, at.y, 0.0014), Vector3(0, 0, float(stroke[2])))


## Lifts it or lets it sink, in the hands of somebody whose face is at "face"
## and who looks at "eyes" (all in this node's parent's space).
func follow(face: Vector3, eyes: Vector3, up: bool, delta: float) -> void:
	lifted = move_toward(lifted, 1.0 if up else 0.0, delta / LIFT)
	visible = lifted > 0.02
	if not visible:
		return
	var way := eyes - face
	way.y = 0.0
	way = way.normalized() if way.length() > 0.01 else Vector3.BACK
	var held := smoothstep(0.0, 1.0, lifted)
	# Under the chin, however large it is.
	var high := face.y - 0.2 - (SIZE.y * grown) / 2.0
	position = Vector3(face.x, lerpf(high - 0.45, high, held), face.z) + way * lerpf(0.2, 0.36, held)
	# It faces the eyes, leaning back a little.
	var towards := (eyes - position).normalized()
	basis = Basis.looking_at(-towards, Vector3.UP).scaled(Vector3.ONE * grown)
	rotate_object_local(Vector3.RIGHT, lerpf(1.1, 0.0, held))


## Grows for somebody far off, and says whether it can be read from there: up,
## all of it on the screen, and in letters that are large enough.
func reads(camera: Camera3D, screen: Rect2, delta: float) -> bool:
	if lifted < 0.9 or camera.is_position_behind(global_position):
		return false
	var now := letters_on(camera)
	var wished := UiKit.px(AIM) * GameSettings.current.text_scale()
	grown = lerpf(grown, clampf(grown * wished / maxf(now, 0.001), 1.0, LARGEST), minf(1.0, delta * 5.0))
	return now >= UiKit.px(LEAST) * GameSettings.current.text_scale() and screen.encloses(on_screen(camera))


## How high the line's letters are on the screen.
func letters_on(camera: Camera3D) -> float:
	var up := camera.global_basis.y.normalized() * LETTERS * global_basis.y.length()
	return camera.unproject_position(global_position).distance_to(camera.unproject_position(global_position + up))


## Where it is on the screen.
func on_screen(camera: Camera3D) -> Rect2:
	var out := Rect2(camera.unproject_position(global_position), Vector2.ZERO)
	for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		var there := global_transform * Vector3(corner.x * (SIZE.x + 0.03), corner.y * (SIZE.y + 0.03), 0)
		if camera.is_position_behind(there):
			return Rect2(-1e5, -1e5, 0, 0)
		out = out.expand(camera.unproject_position(there))
	return out

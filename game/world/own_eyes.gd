class_name OwnEyes
extends Node3D
## A short scene of the doctor's own (1.47.0): at the washroom mirror
## (MirrorMoment) or walking somewhere through their own eyes (EyesWalk).
## Whoever plays it (the ward, an evening, Main) adds it, calls begin() and
## then tick() each frame, and waits for finished; nothing else moves
## meanwhile. The scene has its own camera, air and lamps, and puts out the
## suns of the place it was opened from until it closes, because a sun
## shines through every wall there is.

signal finished

## True for the picture tool and for tests that play whole days: nobody is
## sent to a mirror or down a corridor.
static var hold := false

## Far under every other room.
const FAR := Vector3(0, -260, 0)
## Fading in and out, in seconds.
const FADE := 0.55

var camera: FitCamera
var air: Environment
## What is on the glass.
var glass: Control
var closing := false
var over := false

var _layer: CanvasLayer
var _black: ColorRect
var _fade := 1.0
var _suns: Array[DirectionalLight3D] = []
var _before: Camera3D


func _init() -> void:
	camera = FitCamera.new()
	camera.name = "Eyes"
	air = Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	air.tonemap_exposure = 0.95
	air.tonemap_white = 2.2


## Opens over a host's scene: its camera and suns wait.
func begin(host: Node) -> void:
	host.add_child(self)
	for sun: DirectionalLight3D in host.find_children("*", "DirectionalLight3D", true, false):
		if sun.visible and not is_ancestor_of(sun):
			sun.visible = false
			_suns.append(sun)
	if is_inside_tree():
		_before = host.get_viewport().get_camera_3d() if host.get_viewport().get_camera_3d() != camera else null
	camera.make_current()


## The host's scene again, as it was.
func end() -> void:
	for sun in _suns:
		if is_instance_valid(sun):
			sun.visible = true
	_suns.clear()
	if _before != null and is_instance_valid(_before) and _before.is_inside_tree():
		_before.make_current()
	if get_parent() != null:
		get_parent().remove_child(self)
	queue_free()


func _ready() -> void:
	camera.environment = air
	add_child(camera)
	_layer = CanvasLayer.new()
	_layer.name = "EyesLayer"
	_layer.layer = 6
	add_child(_layer)
	glass = Control.new()
	glass.name = "Glass"
	glass.theme = UiKit.theme()
	UiKit.fill(glass)
	_layer.add_child(glass)
	_black = ColorRect.new()
	_black.name = "Black"
	_black.color = Color(0.01, 0.02, 0.03)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.fill(_black)
	_layer.add_child(_black)


## Moves the scene on. Subclasses do their own part in _play().
func tick(delta: float) -> void:
	if over:
		return
	Speech.tick(delta)
	if closing:
		_fade = minf(1.0, _fade + delta / FADE)
	else:
		_fade = maxf(0.0, _fade - delta / FADE)
	_black.modulate.a = _fade
	_play(delta)
	if closing and _fade >= 1.0:
		over = true
		finished.emit()


func _play(_delta: float) -> void:
	pass


## The scene goes dark and hands back.
func close(colour: Color = Color(0.01, 0.02, 0.03)) -> void:
	if closing:
		return
	closing = true
	_black.color = colour


## A lamp of the scene's own.
func lamp(at: Vector3, colour: Color, energy: float, reach: float, parent: Node3D = null) -> OmniLight3D:
	var made := OmniLight3D.new()
	made.light_color = colour
	made.light_energy = energy
	made.omni_range = reach
	made.omni_attenuation = 1.1
	made.position = at
	(parent if parent != null else self as Node3D).add_child(made)
	return made


## For the pictures and the tests: past the fade.
func settle() -> void:
	_fade = 0.0
	if _black != null:
		_black.modulate.a = 0.0

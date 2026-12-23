class_name SensesView
extends CanvasLayer
## What the doctor's own body does to what the player sees and hears
## (1.27.0): the picture of the world goes out of focus, drains of colour,
## closes in to a tunnel with stars at its rim, or goes behind shut eyelids
## (game/ui/senses.gdshader); sound goes dull and far away, the ears ring,
## and the doctor's own heart thumps. It sits between the world and the
## panels (canvas layer 0, below the HUD's), so every panel, button and
## line of text stays sharp whatever the eyes are doing.
##
## Senses and Faint decide the levels; apply() shows them. Besides the
## picture's (LOOKS): "muffle" (sound going dull), "deaf" (the world's sound
## gone, out cold; "black" counts too), "ringing" and "heart" (the body's
## own sounds, 0 to 1), with heart_rate set on its own. With nothing to
## show, the picture isn't touched at all (the effect costs nothing), and
## the sound filters are switched off.

## The picture: each 0 to 1 (see the shader).
const LOOKS := ["blur", "edge_blur", "ghost", "grey", "wash", "dim", "tunnel", "sparkle", "pulse", "lids", "lid_glow",
	"black"]
## How low sounds are cut at full "muffle" (hertz), and how much quieter
## everything is out cold ("black", decibels).
const MUFFLED_HZ := 350.0
const OUT_COLD_DB := -32.0
## The buses the world's sounds play on. The body's own sounds (heartbeat,
## ringing) go straight to the master bus, so they stay clear.
const WORLD_BUSES := [&"Music", &"Effects", &"Voices"]
## Marks this view's filters on the buses, so nothing else mistakes them for its own.
const MARK := "senses"

var levels := {}
## The heart's beats a minute, for the heartbeat sound.
var heart_rate := 72.0
var _rect: ColorRect
var _material: ShaderMaterial
var _clock := 0.0
var _beat_in := 0.0
var _ring: AudioStreamPlayer
## Frames left to draw the effect with nothing in it, so the shader is
## compiled while the scene loads and not the first time the eyes go.
var _warm := 2
var _shown := false


func _init() -> void:
	name = "Senses"
	layer = 0


func _ready() -> void:
	_rect = ColorRect.new()
	_rect.name = "Eyes"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_material = ShaderMaterial.new()
	_material.shader = preload("res://game/ui/senses.gdshader")
	_rect.material = _material
	# Drawn (showing nothing) for the first frames: see _warm.
	_rect.visible = true
	add_child(_rect)
	# The body's sounds are made once, here, not in the middle of a faint.
	Sfx.stream("heartbeat")
	Sfx.stream("ringing")
	_ring = AudioStreamPlayer.new()
	_ring.name = "Ringing"
	_ring.bus = &"Master"
	add_child(_ring)


func _exit_tree() -> void:
	set_hearing(0.0, 0.0)


## Shows these levels (missing ones are 0) and moves the effect's own clock on.
func apply(new_levels: Dictionary, delta: float) -> void:
	levels = new_levels
	_clock += delta
	if _rect == null:
		return
	var showing := false
	for key: String in LOOKS:
		var value := clampf(float(levels.get(key, 0.0)), 0.0, 1.0)
		_material.set_shader_parameter(key, value)
		showing = showing or value > 0.002
	_shown = showing
	_rect.visible = showing or _warm > 0
	_warm = maxi(0, _warm - 1)
	if _rect.visible:
		var size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16, 9)
		_material.set_shader_parameter("aspect", size.x / maxf(1.0, size.y))
		_material.set_shader_parameter("clock", _clock)
	set_hearing(float(levels.get("muffle", 0.0)), maxf(float(levels.get("deaf", 0.0)), float(levels.get("black", 0.0))))
	_body_sounds(delta)


## True while anything shows on the picture.
func showing() -> bool:
	return _rect != null and _shown


## Hearing: 0 is clear; 1 is everything dull and far away. out_cold
## turns the world down too.
static func set_hearing(muffle: float, out_cold: float) -> void:
	for bus: StringName in WORLD_BUSES:
		var index := AudioServer.get_bus_index(bus)
		if index < 0:
			continue
		var filter := _filter_on(index)
		var on := muffle > 0.002 or out_cold > 0.002
		AudioServer.set_bus_effect_enabled(index, filter, on)
		var made := AudioServer.get_bus_effect(index, filter) as AudioEffectLowPassFilter
		var dull := clampf(maxf(muffle, out_cold), 0.0, 1.0)
		made.cutoff_hz = 20000.0 * pow(MUFFLED_HZ / 20000.0, dull)
		AudioServer.set_bus_effect_enabled(index, filter + 1, on)
		var quiet := AudioServer.get_bus_effect(index, filter + 1) as AudioEffectAmplify
		quiet.volume_db = OUT_COLD_DB * clampf(out_cold, 0.0, 1.0) - 3.0 * clampf(muffle, 0.0, 1.0)


## How dull the world sounds now on a bus (the filter's cut-off), for tests.
static func cutoff(bus: StringName) -> float:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return 20000.0
	var filter := _filter_on(index)
	if not AudioServer.is_bus_effect_enabled(index, filter):
		return 20000.0
	return (AudioServer.get_bus_effect(index, filter) as AudioEffectLowPassFilter).cutoff_hz


## This view's low-pass filter on a bus (made the first time), followed by
## its own volume: the filter's index.
static func _filter_on(index: int) -> int:
	for at in AudioServer.get_bus_effect_count(index):
		var effect := AudioServer.get_bus_effect(index, at)
		if effect is AudioEffectLowPassFilter and effect.resource_name == MARK:
			return at
	var filter := AudioEffectLowPassFilter.new()
	filter.resource_name = MARK
	filter.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(index, filter)
	var quiet := AudioEffectAmplify.new()
	quiet.resource_name = MARK
	AudioServer.add_bus_effect(index, quiet)
	var at := AudioServer.get_bus_effect_count(index) - 2
	AudioServer.set_bus_effect_enabled(index, at, false)
	AudioServer.set_bus_effect_enabled(index, at + 1, false)
	return at


## The ring in the ears and the heart's thump, heard from inside.
func _body_sounds(delta: float) -> void:
	var effects := GameSettings.current.effects if GameSettings.current != null else 0.0
	var allowed := Voice.enabled and effects > 0.0 and is_inside_tree()
	var ringing := clampf(float(levels.get("ringing", 0.0)), 0.0, 1.0) if allowed else 0.0
	if ringing > 0.01:
		if not _ring.playing:
			var loop := Sfx.stream("ringing").duplicate() as AudioStreamWAV
			loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
			loop.loop_begin = 0
			loop.loop_end = loop.data.size() / 2
			_ring.stream = loop
			_ring.play()
		_ring.volume_db = linear_to_db(ringing * 0.22 * effects)
	elif _ring.playing:
		_ring.stop()
	var heart := clampf(float(levels.get("heart", 0.0)), 0.0, 1.0) if is_inside_tree() else 0.0
	_beat_in -= delta
	if heart > 0.01 and _beat_in <= 0.0:
		_beat_in = 60.0 / clampf(heart_rate, 30.0, 200.0)
		Feel.play("heartbeat", 0.4 + 0.6 * heart)
		if not allowed:
			return
		var thump := AudioStreamPlayer.new()
		thump.name = "Heartbeat"
		thump.stream = Sfx.stream("heartbeat")
		thump.bus = &"Master"
		thump.volume_db = linear_to_db(heart * 0.9 * effects)
		add_child(thump)
		thump.finished.connect(thump.queue_free)
		thump.play()
	elif heart <= 0.01:
		_beat_in = minf(_beat_in, 0.0)

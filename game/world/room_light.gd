class_name RoomLight
extends RefCounted
## Lights what the game puts in the player's own room the way that room is
## lit (1.37.0): a dark room is a night shift, a bright one is midday, and
## under warm lamps white sheets are a little yellow. The phone measures
## both with every picture (TableLink.lux and warmth), on every iPhone the
## game runs on.
##
## The scene's own lights are borrowed: give_back() leaves them as they were.

## How strongly the light follows the room, and how far it goes either way.
## The camera evens a room out in its own picture, so this does it less than
## the lamps do.
const FOLLOWS := 0.5
const LEAST := 0.5
const MOST := 1.12
## Daylight, which the game's own colours are made for (kelvin), and how
## much of a lamp's own colour is taken over.
const DAYLIGHT := 6500.0
const TINTED := 0.3
## Seconds for the light to settle, so that a passing shadow isn't a blink.
const SETTLES := 1.2
## Darker than this and it is a night shift.
const NIGHT := 0.6

## True where the game's own hour doesn't count, only the room's: the lamps
## of its night are out and its sun is up.
var by_day := false
var level := 1.0
var tint := Color.WHITE
var _lights: Array = []
var _environment: Environment
var _ambient := 0.0
var _ambient_colour := Color.WHITE
var _day := []


## What the phone's readings come to: how bright.
static func level_for(lux: float) -> float:
	return clampf(pow(maxf(lux, 1.0) / 1000.0, FOLLOWS), LEAST, MOST)


## The colour of a lamp of so many kelvin, as light on something white: warm
## ones take the blue out, cold ones a little of the red.
static func colour_for(kelvin: float) -> Color:
	var way := clampf((kelvin - DAYLIGHT) / DAYLIGHT, -0.6, 0.6)
	var full := Color(1.0, 1.0 + way * 0.42, 1.0 + way * 1.05) if way < 0.0 else Color(1.0 - way * 0.45, 1.0 - way * 0.15, 1.0)
	return Color.WHITE.lerp(full, TINTED)


func night() -> bool:
	return level < NIGHT


## Borrows the lights of this scene, and its environment.
func borrow(from: Node, environment: Environment) -> void:
	if _environment != null:
		return
	_environment = environment
	_ambient = environment.ambient_light_energy
	_ambient_colour = environment.ambient_light_color
	if by_day:
		_day = [maxf(_ambient, 0.42), Color("#DDE8F0")]
	else:
		_day = [_ambient, _ambient_colour]
	for node in from.find_children("*", "Light3D", true, false):
		var light := node as Light3D
		if not light.is_visible_in_tree():
			continue
		var lit := light.light_energy
		var colour := light.light_color
		if by_day and light.name == "Sun":
			lit = 0.8
			colour = Color("#FFF4E3")
		elif by_day and not light is DirectionalLight3D:
			lit = 0.0
		_lights.append([light, light.light_energy, light.light_color, light.light_energy, lit, colour])
	_light_up()


## Follows the room with every picture.
func follow(link: TableLink, delta: float) -> void:
	var share := 1.0 - exp(-delta / SETTLES * 3.0)
	level = lerpf(level, level_for(link.lux), share)
	tint = tint.lerp(colour_for(link.warmth), share)
	if _environment != null:
		_light_up()


func _light_up() -> void:
	_environment.ambient_light_energy = float(_day[0]) * level
	_environment.ambient_light_color = (_day[1] as Color) * tint
	for one: Array in _lights:
		if is_instance_valid(one[0]):
			var light := one[0] as Light3D
			if not is_equal_approx(light.light_energy, one[3]):
				# The scene has changed its own lamp: a power cut.
				one[1] = light.light_energy
				one[4] = light.light_energy
			light.light_energy = float(one[4]) * level
			light.light_color = (one[5] as Color) * tint
			one[3] = light.light_energy


func give_back() -> void:
	if _environment == null:
		return
	if is_equal_approx(_environment.ambient_light_energy, float(_day[0]) * level):
		_environment.ambient_light_energy = _ambient
	_environment.ambient_light_color = _ambient_colour
	for one: Array in _lights:
		if is_instance_valid(one[0]):
			var light := one[0] as Light3D
			if is_equal_approx(light.light_energy, one[3]):
				light.light_energy = one[1]
			light.light_color = one[2]
	_lights.clear()
	_environment = null

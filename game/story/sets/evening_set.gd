class_name EveningSet
extends StorySet
## The places of an evening off (stage 27): the hospital canteen at night,
## the doctor's hostel room, and the party places (the hostel common room,
## the terrace at Diwali, the nurses' break room, a wedding hall and the
## seminar room), and the car park, where the late shift plays cricket. One class builds them all, from small shared pieces.
##
## Every place has the same layout, so conversations stage the same way: the
## doctor stands front right at "you", guests gather at "g1".."g7" round
## the middle facing them, and "door" is where a late arrival walks in from.
## Shots: "wide", "talk" (the group, left of the replies), "game" (the
## dance floor, the carrom board; left of the game's card, or above the
## dance strip) and, in the hostel room, "desk". A shot may set "offset"
## and "lift" (the camera's h_offset and v_offset) to leave room for a card.

const PLACES := ["canteen", "hostel_room", "hostel", "terrace", "breakroom", "wedding", "seminar", "car_park"]
const YOU := Vector3(1.05, 0, 1.3)
const GUESTS := [Vector3(-0.35, 0, -0.3), Vector3(-1.3, 0, 0.25), Vector3(0.45, 0, -0.95), Vector3(-0.95, 0, -1.05),
	Vector3(-2.05, 0, -0.45), Vector3(-1.95, 0, 0.95), Vector3(-0.15, 0, 0.75)]
const DOOR := Vector3(3.7, 0, -1.6)
## Where home is built for the video call: far enough off that the room's
## camera never sees it.
const FAMILY := Vector3(40, 0, 0)
const NIGHT := Color("#101C2B")

var place := "canteen"
## Dressed for a party (place "terrace"): lights, diyas, a rangoli, sweets.
var festive := true
## The people who were put in the set, by id (besides "you").
var guests: Array[String] = []
## Where the doctor ("you") and the rival ("rival") stand for the party's
## game: {who: [spot, facing]}. Empty: they play where they are.
var play_spots := {}
## One of the hospital's own rooms (StoryRoom), when the evening goes there.
var room: StoryRoom
## The car park's cricket pitch (place "car_park" only).
var car_park: CarPark
var _fans: Array[Node3D] = []
var _lights: Array[MeshInstance3D] = []
var _clock := 0.0


func _init(for_profile: PlayerProfile = null, where: String = "canteen") -> void:
	super(for_profile)
	place = where if where in PLACES or StoryRoom.has(where) else "canteen"


func _ready() -> void:
	name = "Evening" + place.capitalize().replace(" ", "")
	marks = {"you": YOU, "door": DOOR}
	for index in GUESTS.size():
		marks["g%d" % (index + 1)] = GUESTS[index]
	if place == "terrace" and not festive:
		marks["g1"] = Vector3(-0.75, 0, 0.05)
	shots = {
		"wide": {"from": Vector3(4.3, 2.9, 6.6), "at": Vector3(-0.7, 1.0, -0.5), "fov": 46.0},
		"talk": {"from": Vector3(3.0, 2.05, 5.3), "at": Vector3(-0.55, 1.05, -0.15), "fov": 42.0, "offset": 0.62},
		"game": {"from": Vector3(0.6, 2.5, 5.8), "at": Vector3(-0.3, 0.95, -0.2), "fov": 46.0},
	}
	if StoryRoom.has(place):
		_build_hospital_room()
		return
	match place:
		"car_park":
			_build_car_park()
		"canteen":
			_build_canteen()
		"hostel_room":
			_build_hostel_room()
		"hostel":
			_build_common_room()
		"terrace":
			_build_terrace()
		"breakroom":
			_build_breakroom()
		"wedding":
			_build_wedding()
		"seminar":
			_build_seminar()


## Moves the ceiling fan and the twinkling lights on (story time).
func tick(delta: float) -> void:
	_clock += delta
	if room != null:
		room.tick(delta)
	for index in _fans.size():
		_fans[index].rotation.y += delta * (7.0 - index)
	for index in _lights.size():
		var bulb := _lights[index]
		if is_instance_valid(bulb):
			bulb.visible = fmod(_clock * 1.3 + index * 0.37, 2.6) > 0.25


## Puts the doctor (in home clothes) and the guests in their places. A guest
## not in the cast's looks is left out. Mum, Dad and Anu are never here.
func add_people(ids: Array) -> void:
	var you := add_player(YOU, atan2(-0.6 - YOU.x, -0.2 - YOU.z), "casual")
	you.set_mood(AvatarConfig.Mood.CALM)
	if room != null:
		_add_to_room(ids)
		return
	var spot := 0
	for id: String in ids:
		if not CastLooks.has(id) or actors.has(id) or spot >= GUESTS.size():
			continue
		var at: Vector3 = GUESTS[spot]
		if place == "terrace" and not festive and spot == 0:
			# Only two of them up there: neither stands in front of the other.
			at = marks["g1"]
		var rig := add_actor(id, CastLooks.config(id), at, atan2(YOU.x - at.x, YOU.z - at.z), "casual")
		rig.set_mood(CastLooks.mood(id))
		rig.scale = Vector3.ONE * CastLooks.scale(id)
		guests.append(id)
		spot += 1


## In one of the hospital's rooms people wear what they wear at work, and
## "mani:seat" sits down on the seat it has.
func _add_to_room(ids: Array) -> void:
	room.seat(actors["you"], "you")
	var spot := 1
	for entry: String in ids:
		var id := entry.get_slice(":", 0)
		if not CastLooks.has(id) or actors.has(id):
			continue
		var where := entry.get_slice(":", 1) if ":" in entry else "g%d" % spot
		spot += int(":" not in entry)
		var rig := add_actor(id, CastLooks.config(id), Vector3.ZERO, 0.0, CastLooks.outfit(id))
		room.seat(rig, where)
		rig.set_mood(CastLooks.mood(id))
		rig.scale = Vector3.ONE * CastLooks.scale(id)
		guests.append(id)


## Someone who isn't in the set yet, waiting out of sight by the door.
func add_late(id: String) -> AvatarRig:
	if actors.has(id) or not CastLooks.has(id):
		return actors.get(id)
	var rig := add_actor(id, CastLooks.config(id), marks["door"], -PI / 2, "casual")
	rig.set_mood(CastLooks.mood(id))
	rig.visible = false
	return rig


## The next free guest spot, for a late arrival.
func free_spot() -> Vector3:
	if room != null:
		return StoryRoom.GUESTS[mini(guests.size(), StoryRoom.GUESTS.size() - 1)]
	return GUESTS[mini(guests.size(), GUESTS.size() - 1)]


## The records room, the roof, the morgue...: the same rooms the ward's
## long stories use.
func _build_hospital_room() -> void:
	room = StoryRoom.new(place)
	add_child(room)
	for which: String in ["you", "door", "g1", "g2", "g3", "g4"] + (StoryRoom.SPOTS.get(place, {}) as Dictionary).keys():
		marks[which] = room.mark(which)
	shots["talk"] = StoryRoom.TALK
	shots["wide"] = StoryRoom.WIDE
	var with := room.lights()
	StageLighting.add_to(self, with[0], Vector3(-48, 28, 0), with[4], with[1], with[2], with[3])


# --- Shared pieces -----------------------------------------------------------------

func _room(wall: Color, floor_colour: Color, background: Color = NIGHT, ambient: Color = Color("#C9D3E0"),
		ambient_energy: float = 0.5, energy: float = 0.62, sun: Color = Color("#FFE9CC")) -> void:
	StageLighting.add_to(self, background, Vector3(-48, 28, 0), energy, ambient, ambient_energy, sun)
	# A closed room: floor, four walls and a ceiling reaching well past what
	# any shot sees, so a wider screen (an iPad, a Mac window) widens the view
	# into more room and never past its edges into the dark.
	LowPoly.put(self, LowPoly.box(Vector3(14, 0.1, 14), floor_colour), Vector3(1.2, -0.05, 3.4))
	LowPoly.put(self, LowPoly.box(Vector3(12, 3.3, 0.2), wall), Vector3(1.2, 1.65, -3.1))
	LowPoly.put(self, LowPoly.box(Vector3(12, 0.14, 0.24), wall.darkened(0.25)), Vector3(1.2, 0.07, -3.0))
	LowPoly.put(self, LowPoly.box(Vector3(0.2, 3.3, 13), wall.darkened(0.06)), Vector3(-4.6, 1.65, 3.4))
	LowPoly.put(self, LowPoly.box(Vector3(0.24, 0.14, 13), wall.darkened(0.3)), Vector3(-4.5, 0.07, 3.4))
	LowPoly.put(self, LowPoly.box(Vector3(0.2, 3.3, 13), wall.darkened(0.1)), Vector3(7.0, 1.65, 3.4))
	LowPoly.put(self, LowPoly.box(Vector3(0.24, 0.14, 13), wall.darkened(0.3)), Vector3(6.9, 0.07, 3.4))
	LowPoly.put(self, LowPoly.box(Vector3(12, 3.3, 0.2), wall.darkened(0.1)), Vector3(1.2, 1.65, 9.9))
	# The ceiling, lit a little from below by the room's own lights.
	var ceiling := LowPoly.box(Vector3(12, 0.12, 13.2), wall.lightened(0.3))
	ceiling.material_override = LowPoly.glow(wall.lightened(0.3).darkened(0.35), 0.35)
	LowPoly.put(self, ceiling, Vector3(1.2, 3.36, 3.4))
	LowPoly.put(self, LowPoly.box(Vector3(12, 0.12, 0.14), wall.darkened(0.12)), Vector3(1.2, 3.25, -2.94))
	LowPoly.put(self, LowPoly.box(Vector3(0.14, 0.12, 13), wall.darkened(0.16)), Vector3(-4.44, 3.25, 3.4))


func _lamp(at: Vector3, colour: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = colour
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.position = at
	add_child(lamp)


func _glow_box(size: Vector3, colour: Color, at: Vector3, energy: float = 0.9, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var made := LowPoly.box(size, colour)
	made.material_override = LowPoly.glow(colour, energy)
	LowPoly.put(self, made, at, turn)
	return made


func _tube_light(at: Vector3) -> void:
	_glow_box(Vector3(1.2, 0.06, 0.08), Color("#F4FBFF"), at, 1.2)
	LowPoly.put(self, LowPoly.box(Vector3(1.3, 0.04, 0.12), Color("#D9DDE0")), at + Vector3(0, 0.05, 0))


func _table(at: Vector3, size: Vector3, top: Color, legs: Color) -> Node3D:
	var table := LowPoly.joint(self, "Table", at)
	LowPoly.put(table, LowPoly.box(Vector3(size.x, 0.05, size.z), top), Vector3(0, size.y, 0))
	for x in [-size.x / 2 + 0.06, size.x / 2 - 0.06]:
		for z in [-size.z / 2 + 0.06, size.z / 2 - 0.06]:
			LowPoly.put(table, LowPoly.box(Vector3(0.05, size.y, 0.05), legs), Vector3(x, size.y / 2, z))
	LowPoly.put(table, LowPoly.shadow_blob(size.x * 0.6, Vector2(1.0, size.z / size.x)), Vector3.ZERO)
	return table


func _chair(at: Vector3, facing: float, colour: Color) -> void:
	var chair := LowPoly.joint(self, "Chair", at, Vector3(0, facing, 0))
	LowPoly.put(chair, LowPoly.box(Vector3(0.46, 0.05, 0.46), colour), Vector3(0, 0.45, 0))
	LowPoly.put(chair, LowPoly.box(Vector3(0.46, 0.5, 0.05), colour.darkened(0.08)), Vector3(0, 0.72, -0.21))
	for x in [-0.19, 0.19]:
		for z in [-0.19, 0.19]:
			LowPoly.put(chair, LowPoly.box(Vector3(0.04, 0.45, 0.04), colour.darkened(0.2)), Vector3(x, 0.22, z))


func _cup(at: Vector3) -> void:
	LowPoly.put(self, LowPoly.cylinder(0.04, 0.032, 0.09, 8, Color("#F7F4EE")), at + Vector3(0, 0.045, 0))
	LowPoly.put(self, LowPoly.cylinder(0.036, 0.036, 0.006, 8, Color("#B98552")), at + Vector3(0, 0.086, 0))


func _sign(text: String, at: Vector3, size: int, colour: Color, turn: float = 0.0) -> Label3D:
	var label := label3d(text, size, colour)
	label.position = at
	label.rotation.y = turn
	add_child(label)
	return label


## What stands on every canteen table: sauce, salt, sugar, a paper napkin
## for eight people.
func _table_things(at: Vector3) -> void:
	LowPoly.put(self, LowPoly.cylinder(0.028, 0.032, 0.13, 7, Color("#B3263A")), at + Vector3(0, 0.065, 0))
	LowPoly.put(self, LowPoly.cylinder(0.008, 0.02, 0.05, 6, Color("#F4ECDC")), at + Vector3(0, 0.155, 0))
	LowPoly.put(self, LowPoly.cylinder(0.022, 0.026, 0.06, 7, Color("#DCE9EA")), at + Vector3(0.08, 0.03, 0.03))
	LowPoly.put(self, LowPoly.cylinder(0.05, 0.04, 0.05, 8, Color("#C9CED2")), at + Vector3(-0.02, 0.025, 0.11))
	LowPoly.put(self, LowPoly.box(Vector3(0.11, 0.05, 0.11), Color("#F7F4EE")), at + Vector3(0.12, 0.025, -0.07), Vector3(0, 0.3, 0))


## A sofa facing the room: soft seats, a back, two arms, one cushion.
func _sofa(at: Vector3, wide: float, colour: Color, parent: Node3D = self) -> void:
	var sofa := LowPoly.joint(parent, "Sofa", at)
	LowPoly.put(sofa, LowPoly.box(Vector3(wide, 0.2, 0.72), colour.darkened(0.3)), Vector3(0, 0.16, 0))
	for half: float in [-1.0, 1.0]:
		LowPoly.put(sofa, LowPoly.soft_box(Vector3(wide / 2.0 - 0.14, 0.2, 0.66), colour, 0.05), Vector3(half * (wide / 4.0 - 0.065), 0.37, 0.04))
		LowPoly.put(sofa, LowPoly.soft_box(Vector3(wide / 2.0 - 0.14, 0.46, 0.18), colour.lightened(0.05), 0.06), Vector3(half * (wide / 4.0 - 0.065), 0.68, -0.26), Vector3(-0.12, 0, 0))
		LowPoly.put(sofa, LowPoly.soft_box(Vector3(0.18, 0.56, 0.78), colour.darkened(0.08), 0.05), Vector3(half * (wide / 2.0), 0.34, 0))
	LowPoly.put(sofa, LowPoly.soft_box(Vector3(0.36, 0.34, 0.12), Color("#E8B23A"), 0.05), Vector3(-wide / 2.0 + 0.36, 0.62, -0.08), Vector3(-0.3, 0.2, 0.1))
	LowPoly.put(sofa, LowPoly.shadow_blob(wide * 0.56, Vector2(1.0, 0.45)), Vector3.ZERO)


func _ceiling_fan(at: Vector3) -> void:
	var fan := LowPoly.joint(self, "Fan", at)
	LowPoly.put(fan, LowPoly.cylinder(0.09, 0.09, 0.1, 8, Color("#E8EEEE")), Vector3.ZERO)
	for blade in 3:
		var arm := LowPoly.joint(fan, "Blade", Vector3.ZERO, Vector3(0, TAU * blade / 3.0, 0))
		LowPoly.put(arm, LowPoly.box(Vector3(0.62, 0.015, 0.12), Color("#DADFD9")), Vector3(0.36, -0.02, 0))
	LowPoly.put(self, LowPoly.cylinder(0.015, 0.015, 0.3, 4, Color("#C9CED2")), at + Vector3(0, 0.15, 0))
	_fans.append(fan)


## A string of little lights hanging between two points, sagging in the middle.
func _string_lights(from: Vector3, to: Vector3, count: int, colours: Array, twinkle: bool = false) -> void:
	for index in count:
		var t := float(index) / float(maxi(1, count - 1))
		var at := from.lerp(to, t) - Vector3(0, sin(t * PI) * 0.35, 0)
		var bulb := LowPoly.sphere(0.04, colours[index % colours.size()], 5, 3)
		bulb.material_override = LowPoly.glow(colours[index % colours.size()], 1.6)
		LowPoly.put(self, bulb, at)
		if twinkle and index % 3 == 0:
			_lights.append(bulb)


## Seated figures for a crowd (silent: batchmates, wedding guests).
func _crowd(spots: Array, seed_value: int) -> void:
	var rng := SeededRandom.new(seed_value)
	for spot: Vector3 in spots:
		var figure := crowd_figure(rng)
		LowPoly.put(self, figure, Vector3(spot.x, 0, spot.z), Vector3(0, spot.y, 0))


## Somebody who happens to be here, sitting with their own thoughts.
func _sitter(seed_value: int, at: Vector3, facing: float, outfit: String, watching: Vector3) -> void:
	var rig := AvatarRig.new(AvatarConfig.random(SeededRandom.new(seed_value)))
	rig.name = "Sitter%d" % seed_value
	rig.outfit = outfit
	rig.position = at
	rig.rotation.y = facing
	rig.sitting = true
	add_child(rig)
	rig.look_at_point(watching)
	rig.set_mood(AvatarConfig.Mood.TIRED)


## A window onto the city at night. turn: PI / 2 on the left wall.
func _window(at: Vector3, width: float, height: float, lights: int, seed_value: int, turn: float = 0.0) -> void:
	var window := LowPoly.joint(self, "Window", at, Vector3(0, turn, 0))
	LowPoly.put(window, LowPoly.box(Vector3(width + 0.12, height + 0.12, 0.05), Color("#DCE3E6")), Vector3.ZERO)
	LowPoly.put(window, LowPoly.box(Vector3(width, height, 0.06), Color("#1A2C44")), Vector3(0, 0, 0.01))
	var rng := SeededRandom.new(seed_value)
	for index in lights:
		var x := rng.next_float() * (width - 0.12) - (width - 0.12) / 2.0
		var y := rng.next_float() * (height * 0.6) - height / 2.0 + 0.06
		var colour: Color = rng.pick([Color("#F5D58A"), Color("#F5B841"), Color("#CFE3F5")])
		var lit := LowPoly.box(Vector3(0.05, 0.05, 0.02), colour)
		lit.material_override = LowPoly.glow(colour, 1.2)
		LowPoly.put(window, lit, Vector3(x, y, 0.045))
	# The bars in it, and the sill things get left on.
	LowPoly.put(window, LowPoly.box(Vector3(0.05, height, 0.03), Color("#DCE3E6")), Vector3(0, 0, 0.05))
	LowPoly.put(window, LowPoly.box(Vector3(width + 0.24, 0.05, 0.16), Color("#DCE3E6")), Vector3(0, -height / 2.0 - 0.08, 0.06))


# --- The canteen at night ------------------------------------------------------------

func _build_canteen() -> void:
	_room(Color("#E8DCC2"), Color("#C9C2B2"))
	add_child(CanteenRoom.new())
	_sign("MANI'S CANTEEN", Vector3(-2.35, 2.78, -2.98), 64, Color("#2F7F78"))
	_window(Vector3(-4.48, 2.05, -0.75), 1.7, 0.95, 9, 271, PI / 2)
	for x in [-2.0, 1.4]:
		_tube_light(Vector3(x, 3.1, -1.5))
	_ceiling_fan(Vector3(-0.6, 3.0, 0.9))
	_ceiling_fan(Vector3(2.9, 3.0, 0.9))
	# The table by the window where whoever's on late has their chai.
	_table(Vector3(-0.85, 0, 0.0), Vector3(1.3, 0.74, 0.9), Color("#E8EEEE"), Color("#8E9599"))
	_chair(Vector3(-1.75, 0, 0.0), PI / 2, Color("#C0603E"))
	_chair(Vector3(-0.85, 0, -0.85), 0.0, Color("#C0603E"))
	_chair(Vector3(-0.85, 0, 0.85), PI, Color("#C0603E"))
	_cup(Vector3(-1.2, 0.765, 0.05))
	_cup(Vector3(-0.8, 0.765, -0.25))
	_cup(Vector3(-0.5, 0.765, 0.2))
	_table_things(Vector3(-0.72, 0.765, 0.28))
	# The other tables: somebody from the ambulances, somebody's father.
	_table(Vector3(2.35, 0, -1.0), Vector3(1.1, 0.74, 0.8), Color("#E8EEEE"), Color("#8E9599"))
	_chair(Vector3(2.35, 0, -1.75), 0.0, Color("#3E8E5A"))
	_chair(Vector3(3.2, 0, -1.0), -PI / 2, Color("#3E8E5A"))
	_cup(Vector3(2.3, 0.765, -1.15))
	_table_things(Vector3(2.66, 0.765, -0.85))
	_table(Vector3(-3.35, 0, 2.7), Vector3(1.1, 0.74, 0.8), Color("#E8EEEE"), Color("#8E9599"))
	_chair(Vector3(-3.35, 0, 1.95), 0.0, Color("#C0603E"))
	_chair(Vector3(-2.5, 0, 2.7), -PI / 2, Color("#C0603E"))
	_cup(Vector3(-3.3, 0.765, 2.55))
	_sitter(31, Vector3(2.35, 0, -1.75), 0.0, "kurta", Vector3(2.3, 0.8, -1.1))
	_sitter(44, Vector3(-3.35, 0, 1.95), 0.0, "casual", Vector3(-3.3, 0.8, 2.6))
	_lamp(Vector3(-2.2, 2.3, -1.6), Color("#FFC98A"), 0.7, 3.4)
	_lamp(Vector3(-0.8, 2.4, 0.4), Color("#FFE2B0"), 0.8, 5.0)
	# Between his samosas and his biscuits, where a customer can see him.
	marks["mani"] = Vector3(-1.86, 0.15, -2.8)
	marks["seat_a"] = Vector3(-1.75, 0, 0.0)
	marks["seat_b"] = Vector3(-0.85, 0, -0.85)
	# In past the front of the other table, not through whoever is eating there.
	marks["door"] = Vector3(3.7, 0, 0.9)
	# From where Mani shows between the two at the table, not behind them.
	shots["wide"] = {"from": Vector3(1.35, 2.35, 4.9), "at": Vector3(-1.35, 1.0, -1.2), "fov": 48.0}
	shots["talk"] = {"from": Vector3(1.3, 1.95, 4.3), "at": Vector3(-1.05, 0.98, -0.6), "fov": 44.0, "offset": 0.62}
	# The back wall: Mani at his counter, the menu, the radio on its shelf.
	shots["radio"] = {"from": Vector3(1.25, 2.2, 3.9), "at": Vector3(-0.1, 1.35, -2.8), "fov": 48.0, "lift": -0.25}


## Mani behind his counter, and two colleagues sitting at the table.
func add_canteen_people(staff: Array) -> void:
	# By the end of the table, out of the camera's way.
	var you := add_player(Vector3(0.35, 0, 0.3), atan2(-0.85 - 0.35, 0.0 - 0.3), "casual")
	you.set_mood(AvatarConfig.Mood.TIRED)
	if CastLooks.has("mani"):
		var mani := add_actor("mani", CastLooks.config("mani"), marks["mani"], 0.0, CastLooks.outfit("mani"))
		mani.set_mood(AvatarConfig.Mood.HAPPY)
	var seats := [[marks["seat_a"], PI / 2], [marks["seat_b"], 0.0]]
	for index in mini(staff.size(), seats.size()):
		var id := str(staff[index])
		if not CastLooks.has(id):
			continue
		var rig := add_actor(id, CastLooks.config(id), seats[index][0], float(seats[index][1]), CastLooks.outfit(id))
		rig.sitting = true
		rig.set_mood(CastLooks.mood(id))
		guests.append(id)


# --- The hostel room ------------------------------------------------------------------

func _build_hostel_room() -> void:
	_room(Color("#C9D8C5"), Color("#A8846A"), NIGHT, Color("#B9C6D8"), 0.48, 0.5)
	# Red floor tiles, and gloss paint up to where a shoulder rubs.
	LowPoly.put(self, LowPoly.tiles(23, 25, 0.5, [Color("#B5876A"), Color("#AD7E62")]), Vector3(-4.6, 0.003, 9.5), Vector3(-PI / 2, 0, 0))
	var gloss := Color("#8FB39A")
	LowPoly.put(self, LowPoly.box(Vector3(11.8, 1.1, 0.03), gloss), Vector3(1.25, 0.62, -2.99))
	LowPoly.put(self, LowPoly.box(Vector3(0.03, 1.1, 12.6), gloss.darkened(0.05)), Vector3(-4.49, 0.62, 3.3))
	LowPoly.put(self, LowPoly.box(Vector3(11.8, 0.03, 0.04), gloss.darkened(0.3)), Vector3(1.25, 1.18, -2.985))
	LowPoly.put(self, LowPoly.box(Vector3(0.04, 0.03, 12.6), gloss.darkened(0.3)), Vector3(-4.485, 1.18, 3.3))
	_hostel_bed(Vector3(-3.6, 0, 0.7))
	# The desk under the window: the laptop's screen glowing, books, the kettle.
	var desk := _table(Vector3(-1.9, 0, -2.45), Vector3(1.5, 0.74, 0.7), Color("#8A5A3A"), Color("#6B4A33"))
	LowPoly.put(desk, LowPoly.box(Vector3(0.42, 0.02, 0.3), Color("#2B2F33")), Vector3(0.1, 0.775, 0.05))
	var screen := LowPoly.box(Vector3(0.42, 0.28, 0.02), Color("#BFE3F0"))
	screen.material_override = LowPoly.glow(Color("#BFE3F0"), 1.1)
	LowPoly.put(desk, screen, Vector3(0.1, 0.92, -0.1), Vector3(-0.2, 0, 0))
	for index in 3:
		LowPoly.put(desk, LowPoly.box(Vector3(0.24, 0.05, 0.32), [Color("#24427A"), Color("#B3263A"), Color("#3E8E5A")][index]),
			Vector3(-0.5, 0.79 + index * 0.05, 0.0))
	LowPoly.put(desk, LowPoly.cylinder(0.07, 0.08, 0.2, 8, Color("#C9CED2")), Vector3(0.55, 0.87, -0.05))
	LowPoly.put(desk, LowPoly.cylinder(0.09, 0.09, 0.07, 8, Color("#E2A35A")), Vector3(0.6, 0.8, 0.2))
	_chair(Vector3(-1.9, 0, -1.75), PI, Color("#3A5A7A"))
	_window(Vector3(-1.9, 1.95, -2.98), 1.5, 0.9, 12, 337)
	# Posters, a calendar crossed off, a coat on a hook.
	LowPoly.put(self, LowPoly.box(Vector3(0.6, 0.85, 0.02), Color("#24427A")), Vector3(0.6, 1.85, -2.99))
	_sign("GRAY'S\nANATOMY\nREVISION\nWALL", Vector3(0.6, 1.85, -2.97), 26, Color("#F4FBFA"))
	LowPoly.put(self, LowPoly.box(Vector3(0.5, 0.6, 0.02), Color.WHITE), Vector3(1.55, 1.75, -2.99))
	for row in 4:
		for column in 5:
			if row * 5 + column < 13:
				LowPoly.put(self, LowPoly.box(Vector3(0.05, 0.012, 0.01), Color("#B3263A")),
					Vector3(1.38 + column * 0.085, 1.88 - row * 0.1, -2.975), Vector3(0, 0, 0.7))
	LowPoly.put(self, LowPoly.box(Vector3(0.05, 0.05, 0.12), Color("#8E9599")), Vector3(2.25, 1.9, -2.94))
	LowPoly.put(self, LowPoly.box(Vector3(0.55, 1.0, 0.1), Color("#F7F4EE")), Vector3(2.25, 1.4, -2.9))
	# A pile of clothes on the second chair, and a suitcase under the bed.
	_chair(Vector3(-3.4, 0, -1.9), PI / 2, Color("#8E9599"))
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.42, 0.14, 0.38), Color("#5E9FD0"), 0.04), Vector3(-3.4, 0.54, -1.9), Vector3(0, 0.3, 0.1))
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.36, 0.11, 0.32), Color("#1F8A8A"), 0.035), Vector3(-3.38, 0.66, -1.85), Vector3(0.05, -0.4, 0))
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.3, 0.09, 0.3), Color("#E8B23A"), 0.03), Vector3(-3.42, 0.75, -1.92), Vector3(-0.06, 0.8, 0.08))
	# The ceiling fan, turning.
	_ceiling_fan(Vector3(-0.6, 3.0, 0.2))
	_hostel_clutter()
	_lamp(Vector3(-1.9, 1.4, -1.9), Color("#BFE3F0"), 0.5, 3.0)
	_lamp(Vector3(0.0, 2.6, 0.6), Color("#FFE2B0"), 0.6, 5.5)
	_lamp(Vector3(-1.35, 1.25, -2.4), Color("#FFC98A"), 0.55, 2.4)
	marks["desk"] = Vector3(-1.9, 0, -1.75)
	marks["bed"] = Vector3(-2.75, 0, 0.6)
	shots["wide"] = {"from": Vector3(1.75, 2.25, 3.3), "at": Vector3(-1.75, 0.95, -1.0), "fov": 52.0}
	shots["talk"] = {"from": Vector3(2.4, 2.0, 3.6), "at": Vector3(-1.4, 0.95, -1.2), "fov": 44.0, "offset": 0.62}
	shots["desk"] = {"from": Vector3(-0.6, 1.75, 0.2), "at": Vector3(-2.0, 1.0, -2.3), "fov": 44.0}
	shots["bed"] = {"from": Vector3(0.4, 2.2, 3.0), "at": Vector3(-3.0, 0.6, 0.4), "fov": 44.0}


## The bed along the left wall: a wooden cot, a mattress from the last
## tenant, Mum's quilt half off it, one sad pillow.
func _hostel_bed(at: Vector3) -> void:
	var bed := LowPoly.joint(self, "Bed", at)
	var wood := Color("#7A5236")
	for x: float in [-0.5, 0.5]:
		LowPoly.put(bed, LowPoly.box(Vector3(0.06, 0.16, 2.04), wood), Vector3(x, 0.34, 0))
		LowPoly.put(bed, LowPoly.box(Vector3(0.08, 0.98, 0.08), wood.darkened(0.12)), Vector3(x, 0.49, -1.03))
		LowPoly.put(bed, LowPoly.box(Vector3(0.08, 0.62, 0.08), wood.darkened(0.12)), Vector3(x, 0.31, 1.03))
	for rail in 3:
		LowPoly.put(bed, LowPoly.box(Vector3(0.96, 0.09, 0.03), wood), Vector3(0, 0.6 + rail * 0.15, -1.03))
	LowPoly.put(bed, LowPoly.box(Vector3(0.96, 0.18, 0.03), wood), Vector3(0, 0.44, 1.03))
	LowPoly.put(bed, LowPoly.soft_box(Vector3(0.96, 0.17, 1.98), Color("#F2EEE4"), 0.045), Vector3(0, 0.49, 0))
	# The sheet's blue stripes, the pillow with a dent in it.
	for stripe in 5:
		LowPoly.put(bed, LowPoly.box(Vector3(0.025, 0.004, 0.85), Color("#8FB4D9")), Vector3(-0.36 + stripe * 0.18, 0.577, -0.5))
	LowPoly.put(bed, LowPoly.soft_box(Vector3(0.62, 0.13, 0.36), Color("#FBF8F1"), 0.055), Vector3(0.02, 0.63, -0.74), Vector3(0.1, 0.06, 0))
	# The quilt: patches of three colours, folded back, sliding off one side.
	var quilt := [Color("#B3263A"), Color("#C9763E"), Color("#8C2F4B"), Color("#D9A441")]
	LowPoly.put(bed, LowPoly.soft_box(Vector3(1.08, 0.1, 1.32), quilt[0], 0.045), Vector3(0.04, 0.6, 0.36))
	LowPoly.put(bed, LowPoly.soft_box(Vector3(1.06, 0.09, 0.26), Color("#E8C9A0"), 0.04), Vector3(0.04, 0.665, -0.24), Vector3(0.05, 0.02, 0))
	LowPoly.put(bed, LowPoly.soft_box(Vector3(0.07, 0.36, 1.24), quilt[0].darkened(0.1), 0.03), Vector3(0.56, 0.44, 0.38), Vector3(0.03, 0, 0.08))
	for row in 4:
		for column in 4:
			if (row + column) % 2 == 0:
				LowPoly.put(bed, LowPoly.box(Vector3(0.2, 0.006, 0.23), quilt[1 + (row + column * 2) % 3]),
					Vector3(-0.31 + column * 0.235, 0.652, 0.03 + row * 0.27))
	LowPoly.put(bed, LowPoly.shadow_blob(1.15, Vector2(0.62, 1.0)), Vector3.ZERO)
	# The suitcase that never got unpacked.
	LowPoly.put(bed, LowPoly.soft_box(Vector3(0.5, 0.2, 0.7), Color("#3E5A78"), 0.02), Vector3(0.28, 0.11, 0.5), Vector3(0, 0.1, 0))
	LowPoly.put(bed, LowPoly.box(Vector3(0.02, 0.05, 0.18), Color("#2B2F33")), Vector3(0.545, 0.13, 0.47), Vector3(0, 0.1, 0))


## Everything else a hostel room collects: the steel almirah, a bucket and
## mug, a towel on a string, curtains that don't meet, a rug, slippers, a
## desk lamp, a clock that's five minutes fast, the dustbin of failed notes,
## a shelf of books bought second-hand from a senior, and the door.
func _hostel_clutter() -> void:
	# The room is small: a wall on the right with the door in it.
	var wall := Color("#C9D8C5").darkened(0.1)
	LowPoly.put(self, LowPoly.box(Vector3(0.2, 3.3, 13), wall), Vector3(3.95, 1.65, 3.4))
	LowPoly.put(self, LowPoly.box(Vector3(0.24, 0.14, 13), wall.darkened(0.25)), Vector3(3.85, 0.07, 3.4))
	# The almirah, with a mirror on its door and a sticker from home.
	var almirah := LowPoly.joint(self, "Almirah", Vector3(3.3, 0, -2.72))
	LowPoly.put(almirah, LowPoly.box(Vector3(1.0, 1.95, 0.55), Color("#7F8C93")), Vector3(0, 0.975, 0))
	LowPoly.put(almirah, LowPoly.box(Vector3(0.02, 1.8, 0.02), Color("#4E575C")), Vector3(0, 0.975, 0.285))
	LowPoly.put(almirah, LowPoly.box(Vector3(0.3, 0.75, 0.01), Color("#CFE4EA")), Vector3(-0.24, 1.25, 0.285))
	LowPoly.put(almirah, LowPoly.box(Vector3(0.12, 0.12, 0.01), Color("#E05A3A")), Vector3(0.25, 1.45, 0.285))
	LowPoly.put(almirah, LowPoly.box(Vector3(0.75, 0.32, 0.5), Color("#3E5A78")), Vector3(0.02, 2.11, -0.02), Vector3(0, 0.12, 0))
	LowPoly.put(almirah, LowPoly.shadow_blob(0.8, Vector2(0.7, 0.45)), Vector3.ZERO)
	# The bucket and mug every hostel room is issued with, by the door.
	LowPoly.put(self, LowPoly.cylinder(0.2, 0.16, 0.36, 10, Color("#2F7FC1")), Vector3(3.45, 0.18, -1.35))
	LowPoly.put(self, LowPoly.cylinder(0.07, 0.07, 0.12, 8, Color("#E05A3A")), Vector3(3.5, 0.06, -0.95))
	# The door, a shirt on its hook.
	LowPoly.put(self, LowPoly.box(Vector3(0.08, 2.15, 1.0), Color("#7A5236")), Vector3(3.83, 1.075, 0.4))
	LowPoly.put(self, LowPoly.box(Vector3(0.1, 2.25, 0.08), Color("#5C3D28")), Vector3(3.83, 1.12, -0.13))
	LowPoly.put(self, LowPoly.box(Vector3(0.1, 2.25, 0.08), Color("#5C3D28")), Vector3(3.83, 1.12, 0.93))
	LowPoly.put(self, LowPoly.sphere(0.04, Color("#C9B27A"), 6, 4), Vector3(3.75, 1.05, 0.78))
	LowPoly.put(self, LowPoly.box(Vector3(0.06, 0.7, 0.5), Color("#F2EEE4")), Vector3(3.75, 1.55, 0.25))
	# A towel and yesterday's shirt on a string across the corner.
	LowPoly.put(self, LowPoly.box(Vector3(1.5, 0.015, 0.015), Color("#D9DDE0")), Vector3(-3.75, 2.35, -2.85))
	LowPoly.put(self, LowPoly.box(Vector3(0.42, 0.55, 0.02), Color("#E8B23A")), Vector3(-4.1, 2.08, -2.85))
	LowPoly.put(self, LowPoly.box(Vector3(0.48, 0.42, 0.02), Color("#5E9FD0")), Vector3(-3.45, 2.14, -2.85), Vector3(0, 0, 0.05))
	# Curtains that don't quite meet over the window, and lights that Anu sent.
	for side in [-1.0, 1.0]:
		LowPoly.put(self, LowPoly.pleats(0.46, 1.42, 4, 0.07, Color("#C98B2E")), Vector3(-1.9 + 0.93 * side, 2.54, -2.88), Vector3(0, PI / 2, 0))
	LowPoly.put(self, LowPoly.box(Vector3(2.5, 0.04, 0.04), Color("#8E9599")), Vector3(-1.9, 2.56, -2.88))
	_string_lights(Vector3(-3.05, 2.72, -2.86), Vector3(-0.75, 2.72, -2.86), 15, [Color("#FFD28A"), Color("#FFE9C2")], true)
	# On the sill, a plant that is doing better than you are.
	LowPoly.put(self, PotPlant.make(0.34), Vector3(-1.45, 1.44, -2.88))
	# Home, in a frame, where the desk can see it.
	LowPoly.put(self, LowPoly.box(Vector3(0.34, 0.27, 0.02), Color("#6B4A33")), Vector3(-0.32, 1.52, -2.965))
	LowPoly.put(self, LowPoly.box(Vector3(0.28, 0.21, 0.02), Color("#DCEBF0")), Vector3(-0.32, 1.52, -2.96))
	for person in 3:
		var clothes: Color = [Color("#3E8E5A"), Color("#E8A27A"), Color("#6A4C9C")][person]
		LowPoly.put(self, LowPoly.box(Vector3(0.06, 0.08, 0.008), clothes), Vector3(-0.4 + person * 0.08, 1.46, -2.945))
		LowPoly.put(self, LowPoly.sphere(0.022, Color("#A8734F"), 6, 4), Vector3(-0.4 + person * 0.08, 1.525 - 0.02 * int(person == 2), -2.945))
	# A bat in the corner. It has been out for a duck since first year.
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.11, 0.56, 0.05), Color("#E0BE8A"), 0.015), Vector3(-4.3, 0.3, -2.72), Vector3(-0.14, 0.7, 0.1))
	LowPoly.put(self, LowPoly.cylinder(0.018, 0.018, 0.3, 6, Color("#3E5A78")), Vector3(-4.35, 0.72, -2.79), Vector3(-0.14, 0.7, 0.1))
	LowPoly.put(self, LowPoly.sphere(0.04, Color("#B3263A"), 8, 5), Vector3(-4.02, 0.04, -2.6))
	# A rug between the bed and the desk, slippers kicked off by the bed.
	LowPoly.put(self, LowPoly.box(Vector3(1.7, 0.012, 1.15), Color("#9C3B2E")), Vector3(-1.65, 0.006, 0.15))
	LowPoly.put(self, LowPoly.box(Vector3(1.45, 0.014, 0.9), Color("#C9763E")), Vector3(-1.65, 0.008, 0.15))
	LowPoly.put(self, LowPoly.box(Vector3(1.1, 0.016, 0.55), Color("#9C3B2E")), Vector3(-1.65, 0.01, 0.15))
	for slipper in 2:
		LowPoly.put(self, LowPoly.box(Vector3(0.11, 0.03, 0.26), Color("#2B2F33")), Vector3(-2.85 + slipper * 0.17, 0.015, 1.25),
			Vector3(0, 0.3 - slipper * 0.5, 0))
	# The desk lamp, its pool of warm light on the notes.
	LowPoly.put(self, LowPoly.cylinder(0.08, 0.09, 0.03, 8, Color("#2B2F33")), Vector3(-1.3, 0.765, -2.55))
	LowPoly.put(self, LowPoly.box(Vector3(0.02, 0.38, 0.02), Color("#2B2F33")), Vector3(-1.3, 0.95, -2.55), Vector3(0.3, 0, 0))
	var shade := LowPoly.cylinder(0.05, 0.11, 0.12, 8, Color("#E8B23A"))
	shade.material_override = LowPoly.glow(Color("#E8B23A"), 0.6)
	LowPoly.put(self, shade, Vector3(-1.3, 1.13, -2.45), Vector3(0.5, 0, 0))
	for sheet in 3:
		LowPoly.put(self, LowPoly.box(Vector3(0.21, 0.004, 0.29), Color("#F7F4EE")), Vector3(-1.05 - sheet * 0.05, 0.778 + sheet * 0.004, -2.3),
			Vector3(0, 0.2 * sheet - 0.2, 0))
	LowPoly.put(self, LowPoly.cylinder(0.035, 0.035, 0.24, 8, Color("#8FD3E8")), Vector3(-2.5, 0.89, -2.25))
	# The dustbin of crumpled notes.
	LowPoly.put(self, LowPoly.cylinder(0.14, 0.11, 0.3, 8, Color("#4E575C")), Vector3(-0.85, 0.15, -2.6))
	for ball in 3:
		LowPoly.put(self, LowPoly.sphere(0.05, Color("#F2EEE4"), 5, 3), Vector3(-0.85 + (ball - 1) * 0.06, 0.32, -2.6 + (ball % 2) * 0.05))
	LowPoly.put(self, LowPoly.sphere(0.05, Color("#F2EEE4"), 5, 3), Vector3(-0.55, 0.05, -2.35))
	# Books from a senior, on a shelf over the bed.
	LowPoly.put(self, LowPoly.box(Vector3(0.28, 0.04, 1.3), Color("#6B4A33")), Vector3(-4.35, 1.65, 0.6))
	var spines := [Color("#24427A"), Color("#B3263A"), Color("#3E8E5A"), Color("#E8B23A"), Color("#5A3A6E"), Color("#24427A"), Color("#C9763E")]
	for book in spines.size():
		var tall := 0.26 + float(book % 3) * 0.05
		LowPoly.put(self, LowPoly.box(Vector3(0.2, tall, 0.07), spines[book]), Vector3(-4.33, 1.67 + tall / 2.0, 0.08 + book * 0.1),
			Vector3(0.12 if book == spines.size() - 1 else 0.0, 0, 0))
	# The clock, five minutes fast on purpose.
	var clock := LowPoly.cylinder(0.17, 0.17, 0.04, 14, Color("#F7F4EE"))
	LowPoly.put(self, clock, Vector3(1.0, 2.75, -2.98), Vector3(PI / 2, 0, 0))
	LowPoly.put(self, LowPoly.box(Vector3(0.015, 0.12, 0.01), Color("#2B2F33")), Vector3(1.0, 2.79, -2.95))
	LowPoly.put(self, LowPoly.box(Vector3(0.09, 0.015, 0.01), Color("#2B2F33")), Vector3(1.04, 2.75, -2.95))
	# Sticky notes round the revision wall.
	var notes := [Vector2(0.15, 2.2), Vector2(1.05, 2.05), Vector2(0.2, 1.4), Vector2(1.0, 1.5), Vector2(0.95, 2.3)]
	for index in notes.size():
		LowPoly.put(self, LowPoly.box(Vector3(0.13, 0.13, 0.01), [Color("#F5E37A"), Color("#8FE3D2"), Color("#F0A3B5")][index % 3]),
			Vector3(notes[index].x, notes[index].y, -2.985), Vector3(0, 0, 0.12 * (index % 2) - 0.06))


## The doctor at the desk, laptop open, and (off to one side of the set, out
## of sight of the room) home on the other end of the call.
func add_hostel_people() -> void:
	var you := add_player(marks["desk"], PI, "casual")
	you.sitting = true
	you.set_mood(AvatarConfig.Mood.TIRED)
	_build_home_end()


## Home, as the laptop's camera sees it: the sitting room at FAMILY, all
## three on the sofa, Mum in the middle so nobody else gets a word in. The
## "call" shot looks at it; a call frame goes over it on screen.
func _build_home_end() -> void:
	var home := LowPoly.joint(self, "HomeEnd", FAMILY)
	# A whole sitting room round the camera, so a wider screen sees more of
	# it, never its edges.
	LowPoly.put(home, LowPoly.box(Vector3(8.4, 2.8, 0.2), Color("#E9C79A")), Vector3(0, 1.4, -1.0))
	LowPoly.put(home, LowPoly.box(Vector3(8.4, 0.1, 6.0), Color("#9A6B4A")), Vector3(0, -0.05, 1.9))
	for side in [-1.0, 1.0]:
		LowPoly.put(home, LowPoly.box(Vector3(0.2, 2.8, 6.0), Color("#E2BE90")), Vector3(4.1 * side, 1.4, 1.9))
	var ceiling := LowPoly.box(Vector3(8.4, 0.1, 6.0), Color("#F2E4CC"))
	ceiling.material_override = LowPoly.glow(Color("#B9A98F"), 0.35)
	LowPoly.put(home, ceiling, Vector3(0, 2.85, 1.9))
	LowPoly.put(home, LowPoly.box(Vector3(8.4, 0.12, 0.22), Color("#B98D5E")), Vector3(0, 0.06, -0.88))
	# A steel almirah and a shelf with the good plates nobody uses.
	LowPoly.put(home, LowPoly.box(Vector3(0.9, 1.9, 0.5), Color("#7E9499")), Vector3(-2.75, 0.95, -0.66))
	LowPoly.put(home, LowPoly.box(Vector3(0.02, 1.7, 0.02), Color("#4E5F64")), Vector3(-2.75, 0.95, -0.4))
	LowPoly.put(home, LowPoly.box(Vector3(0.28, 0.9, 0.01), Color("#CFE4EA")), Vector3(-2.52, 1.2, -0.4))
	LowPoly.put(home, LowPoly.box(Vector3(0.05, 0.14, 0.03), Color("#C9CED2")), Vector3(-2.8, 1.0, -0.39))
	LowPoly.put(home, LowPoly.soft_box(Vector3(0.7, 0.26, 0.42), Color("#A65A3A"), 0.03), Vector3(-2.75, 2.04, -0.66))
	LowPoly.put(home, LowPoly.box(Vector3(1.1, 0.05, 0.25), Color("#6B4A33")), Vector3(2.5, 1.55, -0.78))
	for plate in 4:
		LowPoly.put(home, LowPoly.cylinder(0.11, 0.11, 0.02, 10, Color("#F4F1EA")), Vector3(2.1 + plate * 0.27, 1.69, -0.8),
			Vector3(PI / 2, 0, 0))
	# The sofa with the plastic still on the arms, the family photo, the
	# calendar from the sweet shop, the tube light everybody's lit by.
	_sofa(Vector3(0, 0, -0.52), 2.5, Color("#8A4657"), home)
	LowPoly.put(home, LowPoly.box(Vector3(0.5, 0.006, 0.3), Color("#F4ECDC")), Vector3(0.62, 0.94, -0.78), Vector3(-0.12, 0, 0))
	LowPoly.put(home, LowPoly.box(Vector3(0.78, 0.56, 0.04), Color("#6B4A33")), Vector3(-0.42, 1.86, -0.89))
	LowPoly.put(home, LowPoly.box(Vector3(0.66, 0.44, 0.02), Color("#CFE3E8")), Vector3(-0.42, 1.86, -0.865))
	# The photo: a small doctor in a big gown between two proud people.
	for person in 3:
		var clothes: Color = [Color("#3E8E5A"), Color("#2B2F33"), Color("#E8A27A")][person]
		LowPoly.put(home, LowPoly.box(Vector3(0.15, 0.2, 0.008), clothes), Vector3(-0.59 + person * 0.17, 1.74, -0.85))
		LowPoly.put(home, LowPoly.sphere(0.05, Color("#A8734F"), 7, 5), Vector3(-0.59 + person * 0.17, 1.89, -0.85), Vector3.ZERO, Vector3(1, 1.1, 0.25))
	LowPoly.put(home, LowPoly.box(Vector3(0.14, 0.012, 0.01), Color("#2B2F33")), Vector3(-0.42, 1.95, -0.84))
	LowPoly.put(home, LowPoly.box(Vector3(0.4, 0.58, 0.02), Color.WHITE), Vector3(1.1, 1.85, -0.89))
	LowPoly.put(home, LowPoly.box(Vector3(0.4, 0.24, 0.025), Color("#E05A3A")), Vector3(1.1, 2.02, -0.88))
	LowPoly.put(home, LowPoly.sphere(0.07, Color("#F5D23A"), 8, 5), Vector3(1.1, 2.03, -0.865), Vector3.ZERO, Vector3(1, 1, 0.2))
	for row in 4:
		for column in 6:
			LowPoly.put(home, LowPoly.box(Vector3(0.03, 0.025, 0.004), Color("#B3263A") if column == 5 else Color("#5E676B")),
				Vector3(0.96 + column * 0.056, 1.83 - row * 0.065, -0.877))
	LowPoly.put(home, LowPoly.pleats(0.7, 1.75, 5, 0.09, Color("#C97B5A")), Vector3(-1.72, 2.45, -0.8), Vector3(0, PI / 2, 0))
	LowPoly.put(home, LowPoly.box(Vector3(0.9, 0.04, 0.04), Color("#8A5A3A")), Vector3(-1.72, 2.47, -0.8))
	var tube := LowPoly.box(Vector3(1.1, 0.05, 0.07), Color("#F4FBFF"))
	tube.material_override = LowPoly.glow(Color("#F4FBFF"), 1.1)
	LowPoly.put(home, tube, Vector3(0.3, 2.55, -0.85))
	LowPoly.put(home, PotPlant.make(1.0, "palm", PotPlant.CLAY), Vector3(-1.75, 0, -0.6))
	var family := family_looks(profile.avatar)
	# All three on the sofa, as people are when a phone leans on a flask.
	var mum := add_actor("mum", family["mum"], FAMILY + Vector3(0.02, 0.02, -0.42), 0.0, "kurta")
	mum.sitting = true
	mum.set_mood(AvatarConfig.Mood.HAPPY)
	var dad := add_actor("dad", family["dad"], FAMILY + Vector3(-0.72, 0.02, -0.4), 0.2, "casual")
	dad.sitting = true
	dad.set_mood(AvatarConfig.Mood.HAPPY)
	var anu := add_actor("anu", family["anu"], FAMILY + Vector3(0.72, 0.09, -0.4), -0.2, "casual")
	anu.scale = Vector3.ONE * 0.86
	anu.sitting = true
	anu.set_mood(AvatarConfig.Mood.CALM)
	shots["call"] = {"from": FAMILY + Vector3(0.05, 1.28, 2.3), "at": FAMILY + Vector3(0.0, 0.98, -0.3), "fov": 40.0}


# --- The hostel common room ------------------------------------------------------------

func _build_common_room() -> void:
	_room(Color("#9FBF9A"), Color("#B9B2A2"), NIGHT, Color("#C8D6C4"), 0.52, 0.55)
	# Paint coming off in maps of countries nobody has heard of.
	for patch: Vector3 in [Vector3(-3.2, 2.4, -2.99), Vector3(1.9, 0.9, -2.99), Vector3(-1.1, 2.75, -2.99)]:
		LowPoly.put(self, LowPoly.box(Vector3(0.5, 0.3, 0.01), Color("#C9D3C3")), patch, Vector3(0, 0, 0.4))
	LowPoly.put(self, LowPoly.tiles(23, 25, 0.5, [Color("#C3BBA8"), Color("#AEB5A2")]), Vector3(-4.6, 0.003, 9.5), Vector3(-PI / 2, 0, 0))
	LowPoly.put(self, LowPoly.box(Vector3(11.8, 1.1, 0.03), Color("#7FA47C")), Vector3(1.25, 0.62, -2.99))
	LowPoly.put(self, LowPoly.box(Vector3(0.03, 1.1, 12.6), Color("#799D76")), Vector3(-4.49, 0.62, 3.3))
	_sign("NO COOKING IN ROOMS\nTHIS MEANS YOU, ROOM 14", Vector3(1.7, 2.1, -2.97), 30, Color("#2B2F33"))
	LowPoly.put(self, LowPoly.box(Vector3(1.5, 0.55, 0.02), Color("#F7F4EE")), Vector3(1.7, 2.1, -2.99))
	# The old TV with the match on, sound off, on a cabinet of dead batteries.
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.95, 0.74, 0.5), Color("#2B2F33"), 0.04), Vector3(-3.3, 1.08, -2.5))
	var match_on := LowPoly.box(Vector3(0.72, 0.52, 0.02), Color("#4E9A57"))
	match_on.material_override = LowPoly.glow(Color("#4E9A57"), 0.7)
	LowPoly.put(self, match_on, Vector3(-3.36, 1.1, -2.24))
	LowPoly.put(self, LowPoly.box(Vector3(0.12, 0.4, 0.022), Color("#D9C58E")), Vector3(-3.36, 1.07, -2.238))
	for player: Vector2 in [Vector2(-3.34, 1.0), Vector2(-3.4, 1.22), Vector2(-3.58, 1.14), Vector2(-3.12, 1.06)]:
		LowPoly.put(self, LowPoly.box(Vector3(0.022, 0.06, 0.022), Color("#F4FBFA")), Vector3(player.x, player.y, -2.232))
	LowPoly.put(self, LowPoly.box(Vector3(0.72, 0.07, 0.023), Color("#24427A")), Vector3(-3.36, 0.875, -2.237))
	for knob in 3:
		LowPoly.put(self, LowPoly.cylinder(0.022, 0.022, 0.03, 8, Color("#8E9599")), Vector3(-2.9, 1.28 - knob * 0.1, -2.24), Vector3(PI / 2, 0, 0))
	for side: float in [-1.0, 1.0]:
		LowPoly.put(self, LowPoly.box(Vector3(0.012, 0.5, 0.012), Color("#C9CED2")), Vector3(-3.3 + 0.13 * side, 1.66, -2.55), Vector3(0, 0, -0.5 * side))
	LowPoly.put(self, LowPoly.box(Vector3(1.1, 0.7, 0.52), Color("#8A5A3A")), Vector3(-3.3, 0.35, -2.5))
	for side: float in [-1.0, 1.0]:
		LowPoly.put(self, LowPoly.box(Vector3(0.48, 0.56, 0.02), Color("#9A6B47")), Vector3(-3.3 + 0.26 * side, 0.36, -2.235))
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.11, 0.56, 0.05), Color("#E2C48A"), 0.015), Vector3(-2.56, 0.3, -2.3), Vector3(-0.12, 0, -0.2))
	LowPoly.put(self, LowPoly.cylinder(0.018, 0.018, 0.3, 6, Color("#B3263A")), Vector3(-2.47, 0.72, -2.35), Vector3(-0.12, 0, -0.2))
	# The sofa that four batches have slept on, and today's paper in pieces.
	_sofa(Vector3(-0.75, 0, -2.45), 1.9, Color("#7A5E8C"))
	for sheet in 3:
		LowPoly.put(self, LowPoly.box(Vector3(0.3, 0.008, 0.4), Color("#ECE7D8").darkened(0.05 * sheet)), Vector3(-0.35 + sheet * 0.12, 0.475 + sheet * 0.009, -2.3),
			Vector3(0, 0.3 * sheet - 0.2, 0))
	# Water that is filtered. Officially.
	LowPoly.put(self, LowPoly.box(Vector3(0.4, 0.9, 0.4), Color("#DDE5E8")), Vector3(3.2, 0.45, -2.7))
	LowPoly.put(self, LowPoly.cylinder(0.15, 0.17, 0.4, 10, Color("#8FC7E3")), Vector3(3.2, 1.12, -2.7))
	LowPoly.put(self, LowPoly.box(Vector3(0.05, 0.05, 0.08), Color("#B3263A")), Vector3(3.2, 0.78, -2.47))
	_ceiling_fan(Vector3(-0.6, 3.0, 1.2))
	# The carrom board, on its stand, in the middle of everything.
	var board := LowPoly.joint(self, "Carrom", Vector3(-0.55, 0, 0.2))
	LowPoly.put(board, LowPoly.box(Vector3(0.95, 0.06, 0.95), Color("#6B4A33")), Vector3(0, 0.74, 0))
	LowPoly.put(board, LowPoly.box(Vector3(0.82, 0.065, 0.82), Color("#E8CF9A")), Vector3(0, 0.745, 0))
	for x in [-0.37, 0.37]:
		for z in [-0.37, 0.37]:
			LowPoly.put(board, LowPoly.cylinder(0.035, 0.035, 0.07, 8, Color("#1B1411")), Vector3(x, 0.75, z))
	LowPoly.put(board, LowPoly.torus(0.08, 0.095, Color("#B3263A"), 12, 3), Vector3(0, 0.78, 0))
	LowPoly.put(board, LowPoly.torus(0.2, 0.208, Color("#8C5A3A"), 16, 3), Vector3(0, 0.777, 0))
	for side in 4:
		var line := LowPoly.joint(board, "Line", Vector3.ZERO, Vector3(0, side * PI / 2, 0))
		LowPoly.put(line, LowPoly.box(Vector3(0.46, 0.003, 0.006), Color("#8C2F2F")), Vector3(0, 0.779, 0.3))
		LowPoly.put(line, LowPoly.box(Vector3(0.46, 0.003, 0.006), Color("#8C2F2F")), Vector3(0, 0.779, 0.262))
		for end: float in [-1.0, 1.0]:
			LowPoly.put(line, LowPoly.cylinder(0.022, 0.022, 0.003, 8, Color("#B3263A")), Vector3(0.23 * end, 0.779, 0.281))
	LowPoly.put(board, LowPoly.box(Vector3(0.25, 0.7, 0.25), Color("#4A3426")), Vector3(0, 0.35, 0))
	LowPoly.put(board, LowPoly.box(Vector3(0.6, 0.05, 0.6), Color("#3A281C")), Vector3(0, 0.025, 0))
	LowPoly.put(board, LowPoly.shadow_blob(0.6), Vector3.ZERO)
	for index in 7:
		var angle := TAU * index / 7.0
		LowPoly.put(board, LowPoly.cylinder(0.025, 0.025, 0.015, 8, Color("#F2EEE4") if index % 2 == 0 else Color("#2B2F33")),
			Vector3(cos(angle) * 0.07, 0.785, sin(angle) * 0.07))
	_tube_light(Vector3(-0.6, 3.1, 0.0))
	_window(Vector3(-4.48, 1.95, 0.4), 1.4, 1.0, 7, 419, PI / 2)
	# The audience. They have opinions about every shot.
	_sitter(27, Vector3(-2.75, 0, 1.0), 1.95, "casual", Vector3(-0.55, 0.8, 0.2))
	_sitter(23, Vector3(-3.0, 0, -0.35), 1.35, "kurta", Vector3(-0.55, 0.8, 0.2))
	_sitter(8, Vector3(1.75, 0, -0.75), -1.2, "casual", Vector3(-0.55, 0.8, 0.2))
	_chair(Vector3(-2.75, 0, 1.0), 1.95, Color("#B3263A"))
	_chair(Vector3(-3.0, 0, -0.35), 1.35, Color("#B3263A"))
	_chair(Vector3(1.75, 0, -0.75), -1.2, Color("#B3263A"))
	_lamp(Vector3(-0.6, 2.4, 0.4), Color("#F4FBFF"), 0.7, 5.0)
	play_spots = {"you": [Vector3(-0.55, 0, 0.98), PI], "rival": [Vector3(-0.55, 0, -0.6), 0.0]}
	shots["game"] = {"from": Vector3(1.9, 2.5, 2.9), "at": Vector3(-0.55, 0.8, 0.2), "fov": 46.0, "offset": 0.95}


# --- The terrace at Diwali --------------------------------------------------------------

func _build_terrace() -> void:
	StageLighting.add_to(self, Color("#0E1A33"), Vector3(-40, 30, 0), 0.45, Color("#8C9AC4"), 0.55, Color("#FFC98A"))
	LowPoly.put(self, LowPoly.box(Vector3(11, 0.1, 9), Color("#7D7870")), Vector3(0, -0.05, 0.5))
	LowPoly.put(self, LowPoly.tiles(15, 12, 0.72, [Color("#9A938A"), Color("#938C82"), Color("#A0998F"), Color("#968F86")], false, 0.02),
		Vector3(-4.95, 0.003, 5.3), Vector3(-PI / 2, 0, 0))
	# The parapet round the roof: pillars, a cap, stains where the rain runs.
	LowPoly.put(self, LowPoly.box(Vector3(11, 0.84, 0.16), Color("#B9B2A2")), Vector3(0, 0.42, -3.4))
	LowPoly.put(self, LowPoly.box(Vector3(11, 0.07, 0.3), Color("#CFC8B8")), Vector3(0, 0.87, -3.4))
	LowPoly.put(self, LowPoly.box(Vector3(0.16, 0.84, 9), Color("#ADA697")), Vector3(-5.0, 0.42, 0.5))
	LowPoly.put(self, LowPoly.box(Vector3(0.3, 0.07, 9), Color("#C4BDAD")), Vector3(-5.0, 0.87, 0.5))
	for index in 6:
		LowPoly.put(self, LowPoly.box(Vector3(0.24, 0.86, 0.24), Color("#C4BDAD")), Vector3(-5.0 + index * 2.0, 0.43, -3.38))
		LowPoly.put(self, LowPoly.box(Vector3(0.05, 0.3 + 0.1 * (index % 3), 0.004), Color("#9C9585")), Vector3(-4.2 + index * 1.7, 0.66, -3.318))
	for index in 14 if festive else 0:
		var at := Vector3(-4.6 + index * 0.7, 0.925, -3.36) if index < 10 else Vector3(-4.96, 0.925, -2.6 + (index - 10) * 0.9)
		LowPoly.put(self, LowPoly.cylinder(0.06, 0.04, 0.04, 8, Color("#C0603E")), at)
		var flame := LowPoly.sphere(0.03, Color("#FFB347"), 5, 3)
		flame.material_override = LowPoly.glow(Color("#FFB347"), 2.2)
		LowPoly.put(self, flame, at + Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(0.7, 1.5, 0.7))
		if index % 2 == 0:
			_lights.append(flame)
	_city()
	_tank(Vector3(3.6, 0, -2.75))
	# What a hospital roof collects: a dish, a drying pot plant or three.
	LowPoly.put(self, LowPoly.cylinder(0.025, 0.025, 0.7, 6, Color("#8E979C")), Vector3(1.55, 1.2, -3.38))
	LowPoly.put(self, LowPoly.cylinder(0.34, 0.06, 0.12, 12, Color("#C9CED2")), Vector3(1.55, 1.58, -3.3), Vector3(-0.9, 0.4, 0))
	LowPoly.put(self, PotPlant.make(0.8, "rubber", PotPlant.CLAY), Vector3(-4.5, 0, -2.85))
	LowPoly.put(self, PotPlant.make(0.55, "palm", PotPlant.CLAY), Vector3(-3.95, 0, -3.0))
	if not festive:
		_dress_quiet_terrace()
		return
	# Strings of lights from the tank to the stairs, a rangoli, the sweets.
	_string_lights(Vector3(-4.8, 2.6, -3.2), Vector3(3.0, 2.6, -2.2), 22, [Color("#F5B841"), Color("#F07C5A"), Color("#8FE3D2")], true)
	_string_lights(Vector3(-4.8, 2.5, 1.8), Vector3(3.0, 2.4, -2.0), 18, [Color("#F5B841"), Color("#E85D9A")], true)
	_rangoli(Vector3(-0.6, 0.006, 0.15))
	for lantern: Vector3 in [Vector3(-3.2, 2.05, -2.7), Vector3(-1.1, 2.0, -2.95), Vector3(1.0, 2.05, -2.8)]:
		_sky_lantern(lantern, [Color("#E85D9A"), Color("#F5A623"), Color("#8FE3D2")][int(lantern.x + 3.2) % 3])
	var sweets := _table(Vector3(-3.0, 0, -1.4), Vector3(1.4, 0.74, 0.7), Color("#F2EEE4"), Color("#8E9599"))
	LowPoly.put(sweets, LowPoly.box(Vector3(1.46, 0.02, 0.76), Color("#B3263A")), Vector3(0, 0.775, 0))
	LowPoly.put(sweets, LowPoly.box(Vector3(1.46, 0.2, 0.02), Color("#B3263A")), Vector3(0, 0.68, 0.38))
	LowPoly.put(sweets, LowPoly.box(Vector3(1.46, 0.03, 0.022), Color("#F5B841")), Vector3(0, 0.6, 0.38))
	for tray in 3:
		var at := Vector3(-0.46 + tray * 0.46, 0.79, 0.0)
		LowPoly.put(sweets, LowPoly.cylinder(0.19, 0.17, 0.02, 12, Color("#D5DADD")), at)
		for sweet in 7:
			var angle := TAU * sweet / 6.0
			var spot := at + (Vector3.ZERO if sweet == 6 else Vector3(cos(angle), 0, sin(angle)) * 0.11) + Vector3(0, 0.04, 0)
			if tray == 1:
				LowPoly.put(sweets, LowPoly.box(Vector3(0.08, 0.03, 0.06), Color("#F2EEE4") if sweet % 2 else Color("#9CCB8B")), spot, Vector3(0, angle, 0))
			else:
				LowPoly.put(sweets, LowPoly.sphere(0.042, Color("#F0A030") if tray == 0 else Color("#8A4A24"), 7, 4), spot)
	_lamp(Vector3(-0.6, 2.2, 0.0), Color("#FFC98A"), 1.0, 7.0)
	shots["wide"] = {"from": Vector3(4.6, 3.1, 6.6), "at": Vector3(-0.8, 1.0, -0.8), "fov": 48.0}
	shots["game"] = {"from": Vector3(2.2, 2.4, 4.6), "at": Vector3(-0.6, 0.95, -0.2), "fov": 46.0, "offset": 0.95}


## The city beyond: two rows of blocks, windows lit, a few stars that got
## through the haze.
func _city() -> void:
	var rng := SeededRandom.new(1010)
	for row in 2:
		for index in 11 if row == 0 else 9:
			var height := rng.next_float() * 2.4 + (3.6 if row == 0 else 1.4)
			var wide := 1.1 + rng.next_float() * 0.7
			var at := Vector3(-9.0 + index * (1.9 if row == 0 else 1.75), height / 2.0 - 1.6, -13.0 if row == 0 else -8.5)
			var front := at.z + 0.51
			LowPoly.put(self, LowPoly.box(Vector3(wide, height, 1.0), Color("#1A2745") if row == 0 else Color("#22304C")), at)
			LowPoly.put(self, LowPoly.box(Vector3(wide + 0.08, 0.08, 1.06), Color("#2C3B5A")), at + Vector3(0, height / 2.0, 0))
			if index % 3 == 0:
				LowPoly.put(self, LowPoly.box(Vector3(0.03, 0.7, 0.03), Color("#3A4866")), at + Vector3(wide * 0.25, height / 2.0 + 0.35, 0))
			for floor_of in int(height / 0.42) - 2:
				for column in 3:
					if rng.next_float() < 0.42:
						_glow_box(Vector3(0.13, 0.17, 0.02), rng.pick([Color("#F5D58A"), Color("#F5B841"), Color("#F0C9A0"), Color("#BFD6EE")]),
							Vector3(at.x + (column - 1) * wide * 0.28, at.y + height / 2.0 - 0.35 - floor_of * 0.42, front), 1.0 if row == 0 else 1.3)
	# Diwali is always on a night without a moon.
	if not festive:
		var moon := LowPoly.sphere(0.62, Color("#F4EBD2"), 14, 8)
		moon.material_override = LowPoly.glow(Color("#F4EBD2"), 0.9)
		LowPoly.put(self, moon, Vector3(-4.2, 5.4, -15.0))
	for star in 26:
		var bright := 0.03 + 0.03 * rng.next_float()
		_glow_box(Vector3(bright, bright, 0.01), Color("#DCE6FF"), Vector3(-12.0 + rng.next_float() * 24.0, 3.8 + rng.next_float() * 4.5, -15.5), 1.2)


## The black water tank every roof has, on its brick feet, with the pipe
## that has been "temporarily" tied up since 2009.
func _tank(at: Vector3) -> void:
	var tank := LowPoly.joint(self, "Tank", at)
	for x: float in [-0.42, 0.42]:
		LowPoly.put(tank, LowPoly.box(Vector3(0.26, 0.62, 0.95), Color("#9C5A44")), Vector3(x, 0.31, 0))
	LowPoly.put(tank, LowPoly.box(Vector3(1.35, 0.1, 1.15), Color("#A8A193")), Vector3(0, 0.67, 0))
	LowPoly.put(tank, LowPoly.cylinder(0.56, 0.58, 1.1, 14, Color("#2C343C")), Vector3(0, 1.27, 0))
	for ring in 4:
		LowPoly.put(tank, LowPoly.cylinder(0.6, 0.6, 0.06, 14, Color("#38424B")), Vector3(0, 0.86 + ring * 0.27, 0))
	LowPoly.put(tank, LowPoly.cylinder(0.24, 0.56, 0.2, 14, Color("#2C343C")), Vector3(0, 1.92, 0))
	LowPoly.put(tank, LowPoly.cylinder(0.25, 0.25, 0.07, 12, Color("#46525C")), Vector3(0, 2.05, 0))
	LowPoly.put(tank, LowPoly.cylinder(0.03, 0.03, 1.5, 6, Color("#B9C2C6")), Vector3(-0.66, 0.75, 0.35))
	LowPoly.put(tank, LowPoly.cylinder(0.03, 0.03, 0.2, 6, Color("#B9C2C6")), Vector3(-0.58, 1.48, 0.35), Vector3(0, 0, PI / 2))
	LowPoly.put(tank, LowPoly.shadow_blob(0.9), Vector3.ZERO)


## A rangoli: petals in three rounds of coloured powder, small lamps round it.
func _rangoli(at: Vector3) -> void:
	var drawn := LowPoly.joint(self, "Rangoli", at)
	LowPoly.put(drawn, LowPoly.cylinder(0.74, 0.74, 0.004, 24, Color("#F4ECDC")), Vector3.ZERO)
	LowPoly.put(drawn, LowPoly.cylinder(0.7, 0.7, 0.005, 24, Color("#B3265E")), Vector3(0, 0.001, 0))
	for petal in 12:
		var angle := TAU * petal / 12.0
		LowPoly.put(drawn, LowPoly.cylinder(0.12, 0.12, 0.004, 10, Color("#F5A623") if petal % 2 else Color("#F5D23A")),
			Vector3(cos(angle) * 0.54, 0.004, sin(angle) * 0.54), Vector3(0, -angle, 0), Vector3(1.25, 1, 0.8))
	LowPoly.put(drawn, LowPoly.cylinder(0.42, 0.42, 0.005, 20, Color("#1F8A8A")), Vector3(0, 0.004, 0))
	for petal in 8:
		var angle := TAU * (petal + 0.5) / 8.0
		LowPoly.put(drawn, LowPoly.cylinder(0.1, 0.1, 0.004, 10, Color("#F4ECDC") if petal % 2 else Color("#E85D9A")),
			Vector3(cos(angle) * 0.27, 0.008, sin(angle) * 0.27), Vector3(0, -angle, 0), Vector3(1.35, 1, 0.7))
	LowPoly.put(drawn, LowPoly.cylinder(0.13, 0.13, 0.005, 14, Color("#F5B841")), Vector3(0, 0.01, 0))
	for lamp in 8:
		var angle := TAU * (lamp + 0.25) / 8.0
		var spot := Vector3(cos(angle), 0, sin(angle)) * 0.86
		LowPoly.put(drawn, LowPoly.cylinder(0.055, 0.035, 0.035, 8, Color("#C0603E")), spot + Vector3(0, 0.018, 0))
		var flame := LowPoly.sphere(0.024, Color("#FFB347"), 5, 3)
		flame.material_override = LowPoly.glow(Color("#FFB347"), 2.2)
		LowPoly.put(drawn, flame, spot + Vector3(0, 0.055, 0), Vector3.ZERO, Vector3(0.7, 1.5, 0.7))
		if lamp % 3 == 0:
			_lights.append(flame)


## A paper sky lantern with tails, a bulb in it.
func _sky_lantern(at: Vector3, colour: Color) -> void:
	var lantern := LowPoly.joint(self, "Lantern", at)
	LowPoly.put(lantern, LowPoly.box(Vector3(0.008, 0.6, 0.008), Color("#C9CED2")), Vector3(0, 0.5, 0))
	for half: Array in [[0.02, 0.2, 0.17], [0.2, 0.2, 0.12], [0.2, 0.02, -0.03]]:
		var paper := LowPoly.cylinder(half[0], half[1], 0.17 if half[2] != 0.12 else 0.06, 6, colour)
		paper.material_override = LowPoly.glow(colour, 0.75)
		LowPoly.put(lantern, paper, Vector3(0, float(half[2]) + 0.06, 0))
	for tail in 5:
		LowPoly.put(lantern, LowPoly.box(Vector3(0.02, 0.3, 0.004), colour.lightened(0.25)), Vector3(-0.08 + tail * 0.04, -0.2, 0.02 * (tail % 2)), Vector3(0, 0, 0.06 * (tail - 2)))


## The same roof on any other night: two chairs nobody took down, a tea
## glass on the parapet, washing on a line, one yellow lamp.
func _dress_quiet_terrace() -> void:
	_chair(Vector3(-2.6, 0, -1.7), 0.5, Color("#C9D3D8"))
	_chair(Vector3(-3.55, 0, -1.2), 0.9, Color("#C9D3D8"))
	_cup(Vector3(-1.9, 0.9, -3.36))
	for pole: float in [0.7, 2.7]:
		LowPoly.put(self, LowPoly.cylinder(0.022, 0.028, 1.9, 6, Color("#8E979C")), Vector3(pole, 0.95, -2.7))
	LowPoly.put(self, LowPoly.box(Vector3(2.0, 0.012, 0.012), Color("#D7DEE2")), Vector3(1.7, 1.86, -2.7))
	for index in 2:
		LowPoly.put(self, LowPoly.box(Vector3(0.74, 0.95, 0.015), Color("#B9CBD2").darkened(0.08 * index)), Vector3(1.2 + index * 0.95, 1.38, -2.7),
			Vector3(0.04 * index, 0, 0))
	_glow_box(Vector3(0.12, 0.2, 0.1), Color("#FFD48A"), Vector3(-4.8, 2.1, -2.4), 1.5)
	LowPoly.put(self, LowPoly.box(Vector3(0.05, 1.3, 0.05), Color("#6E7378")), Vector3(-4.88, 1.5, -2.4))
	_lamp(Vector3(-4.2, 2.1, -1.7), Color("#FFCF87"), 0.8, 6.0)
	_lamp(Vector3(-0.6, 2.4, 1.0), Color("#A9BCE4"), 0.7, 6.5)
	shots["wide"] = {"from": Vector3(4.6, 3.1, 6.6), "at": Vector3(-0.8, 1.0, -0.8), "fov": 48.0}


# --- The car park, for cricket -------------------------------------------------------

func _build_car_park() -> void:
	StageLighting.add_to(self, Color("#0B1424"), Vector3(-55, 25, 0), 0.32, Color("#8C96B0"), 0.5, Color("#FFC98A"))
	car_park = CarPark.new()
	car_park.name = "CarPark"
	add_child(car_park)
	shots["wide"] = {"from": Vector3(5.5, 4.2, 7.5), "at": Vector3(-1.5, 0.8, -9.0), "fov": 52.0}
	shots["game"] = {"from": CarPark.BEHIND_FROM, "at": CarPark.BEHIND_AT, "fov": 50.0}


## The people playing who have no cast looks of their own (Bablu the porter
## and the ward boys): the same face every night, from their name.
func add_crew(ids: Array) -> void:
	var spot := guests.size()
	for id: String in ids:
		if actors.has(id) or CastLooks.has(id):
			continue
		var look := PatientLook.make({"sex": "m"}, 30 + absi(id.hash()) % 18, absi(("crew|" + id).hash()))
		var at: Vector3 = GUESTS[spot % GUESTS.size()]
		var rig := add_actor(id, look["config"], at, atan2(YOU.x - at.x, YOU.z - at.z), "casual")
		rig.set_mood(AvatarConfig.Mood.CALM)
		guests.append(id)
		spot += 1


# --- The nurses' break room ---------------------------------------------------------------

func _build_breakroom() -> void:
	_room(Color("#DCE9E6"), Color("#AEBBBB"))
	LowPoly.put(self, LowPoly.tiles(23, 25, 0.5, [Color("#D3DCDA"), Color("#BACBCA")]), Vector3(-4.6, 0.003, 9.5), Vector3(-PI / 2, 0, 0))
	LowPoly.put(self, LowPoly.box(Vector3(11.8, 0.9, 0.03), Color("#9CC4C0")), Vector3(1.25, 0.52, -2.99))
	LowPoly.put(self, LowPoly.box(Vector3(0.03, 0.9, 12.6), Color("#95BDB9")), Vector3(-4.49, 0.52, 3.3))
	# Lockers: names on tape, one that has never shut, a bag on the last.
	for index in 6:
		var colour := Color("#5E9FD0").darkened(0.05 * (index % 2))
		var at := Vector3(1.0 + index * 0.5, 0.95, -2.75)
		LowPoly.put(self, LowPoly.box(Vector3(0.48, 1.9, 0.5), colour), at)
		LowPoly.put(self, LowPoly.box(Vector3(0.42, 1.78, 0.02), colour.lightened(0.1)), at + Vector3(0.03 * int(index == 3), 0, 0.255 + 0.04 * int(index == 3)),
			Vector3(0, -0.22 * int(index == 3), 0))
		for slot in 3:
			LowPoly.put(self, LowPoly.box(Vector3(0.2, 0.015, 0.01), colour.darkened(0.35)), at + Vector3(0, 0.66 + slot * 0.05, 0.27))
		LowPoly.put(self, LowPoly.box(Vector3(0.04, 0.12, 0.02), Color("#C9CED2")), at + Vector3(0.15, 0.12, 0.275))
		LowPoly.put(self, LowPoly.box(Vector3(0.22, 0.05, 0.008), Color("#F7F4EE")), at + Vector3(0, 0.5, 0.27))
	LowPoly.put(self, LowPoly.soft_box(Vector3(0.4, 0.26, 0.26), Color("#C9763E"), 0.05), Vector3(2.0, 2.04, -2.72))
	# The noticeboard, and the sofa where a night's sleep takes eleven minutes.
	LowPoly.put(self, LowPoly.box(Vector3(1.4, 0.95, 0.03), Color("#8A5A3A")), Vector3(-3.35, 1.85, -2.985))
	LowPoly.put(self, LowPoly.box(Vector3(1.3, 0.85, 0.03), Color("#C9A15A")), Vector3(-3.35, 1.85, -2.975))
	for index in 6:
		var paper := Vector3(-3.72 + (index % 3) * 0.37, 2.04 - int(index / 3.0) * 0.4, -2.952)
		LowPoly.put(self, LowPoly.box(Vector3(0.24, 0.3, 0.008), [Color.WHITE, Color("#F5D58A"), Color("#CFE3F5"), Color("#F0A3B5")][index % 4]), paper, Vector3(0, 0, 0.05 * (index % 3 - 1)))
		LowPoly.put(self, LowPoly.sphere(0.018, Color("#B3263A"), 5, 3), paper + Vector3(0, 0.12, 0.01))
		for line in 3:
			LowPoly.put(self, LowPoly.box(Vector3(0.15, 0.012, 0.004), Color("#7B8683")), paper + Vector3(0, 0.03 - line * 0.05, 0.006), Vector3(0, 0, 0.05 * (index % 3 - 1)))
	_sofa(Vector3(-3.3, 0, -2.42), 1.7, Color("#4F8C94"))
	_sign("HAPPY BIRTHDAY\nSISTER GRACE", Vector3(-1.05, 2.42, -2.98), 60, Color("#B3263A"))
	# Paper flags from corner to corner, balloons where nobody can sit.
	for flag in 24:
		var t := flag / 23.0
		var colour: Color = [Color("#E85D9A"), Color("#F5B841"), Color("#1F8A8A"), Color("#5E9FD0")][flag % 4]
		LowPoly.put(self, LowPoly.cylinder(0.0, 0.1, 0.18, 3, colour), Vector3(lerpf(-4.3, 4.6, t), 3.02 - sin(t * PI * 3.0) * sin(t * PI * 3.0) * 0.16, -2.88),
			Vector3(PI, 0, 0), Vector3(1, 1, 0.12))
	var rng := SeededRandom.new(1717)
	for index in 8:
		var at := Vector3([-4.15, -3.9, -4.2, 0.35, 0.6, 0.42, 4.2, 4.4][index], 1.95 + rng.next_float() * 0.45 + 0.25 * int(index < 3), -2.35 + rng.next_float() * 0.4)
		var colour: Color = [Color("#E85D9A"), Color("#F5B841"), Color("#8FE3D2"), Color("#5E9FD0")][index % 4]
		LowPoly.put(self, LowPoly.sphere(0.17, colour, 9, 6), at, Vector3.ZERO, Vector3(1.0, 1.2, 1.0))
		LowPoly.put(self, LowPoly.cylinder(0.0, 0.03, 0.04, 5, colour.darkened(0.1)), at - Vector3(0, 0.215, 0))
		LowPoly.put(self, LowPoly.box(Vector3(0.006, 0.9, 0.006), Color("#DADFD9")), at - Vector3(0, 0.66, 0))
	# The table with the cake (her face on it, printed) and the paper plates.
	var table := _table(Vector3(-0.7, 0, -0.95), Vector3(1.5, 0.74, 0.8), Color("#F7F4EE"), Color("#8E9599"))
	LowPoly.put(table, LowPoly.box(Vector3(1.56, 0.02, 0.86), Color("#F5C6D3")), Vector3(0, 0.775, 0))
	LowPoly.put(table, LowPoly.box(Vector3(1.56, 0.18, 0.02), Color("#F0B3C4")), Vector3(0, 0.69, 0.43))
	LowPoly.put(table, LowPoly.box(Vector3(0.02, 0.18, 0.86), Color("#F0B3C4")), Vector3(0.78, 0.69, 0))
	LowPoly.put(table, LowPoly.cylinder(0.32, 0.32, 0.012, 14, Color("#D5DADD")), Vector3(0, 0.788, 0))
	LowPoly.put(table, LowPoly.cylinder(0.26, 0.26, 0.14, 14, Color("#F5D58A")), Vector3(0, 0.86, 0))
	for dot in 12:
		var angle := TAU * dot / 12.0
		LowPoly.put(table, LowPoly.sphere(0.024, Color("#FBF8F1"), 5, 3), Vector3(cos(angle) * 0.245, 0.94, sin(angle) * 0.245))
	LowPoly.put(table, LowPoly.cylinder(0.27, 0.27, 0.02, 14, Color("#E85D9A")), Vector3(0, 0.92, 0))
	LowPoly.put(table, LowPoly.cylinder(0.11, 0.11, 0.005, 12, Color("#7A5038")), Vector3(0, 0.935, 0))
	for index in 3:
		LowPoly.put(table, LowPoly.cylinder(0.008, 0.008, 0.08, 4, Color.WHITE), Vector3(-0.08 + index * 0.08, 0.98, 0.14))
		var flame := LowPoly.sphere(0.014, Color("#FFB347"), 4, 3)
		flame.material_override = LowPoly.glow(Color("#FFB347"), 2.4)
		LowPoly.put(table, flame, Vector3(-0.08 + index * 0.08, 1.035, 0.14))
	for index in 4:
		LowPoly.put(table, LowPoly.cylinder(0.08, 0.08, 0.01, 10, Color.WHITE), Vector3(-0.6 + index * 0.4, 0.792, 0.31))
	# The kettle, older than the interns, on top of the lockers.
	LowPoly.put(self, LowPoly.cylinder(0.1, 0.12, 0.22, 10, Color("#C9CED2")), Vector3(3.05, 2.01, -2.7))
	LowPoly.put(self, LowPoly.sphere(0.03, Color("#2B2F33"), 6, 4), Vector3(3.05, 2.14, -2.7))
	_tube_light(Vector3(-0.5, 3.1, -0.2))
	_lamp(Vector3(-0.6, 2.2, 0.4), Color("#FFE8C8"), 0.6, 5.0)
	# The toast: the doctor by the cake, everyone turned to listen.
	play_spots = {"you": [Vector3(1.3, 0, 0.1), atan2(-0.6 - 1.3, 0.0 - 0.1)]}
	shots["game"] = {"from": Vector3(2.2, 2.3, 4.6), "at": Vector3(-0.2, 1.3, -0.8), "fov": 48.0, "offset": 1.35}


# --- A wedding hall --------------------------------------------------------------------

func _build_wedding() -> void:
	_room(Color("#5A2742"), Color("#3A2A3A"), Color("#1A1024"), Color("#D6B8D0"), 0.55, 0.6, Color("#FFD9A8"))
	# Marigolds in strands down the back wall, fairy lights across the top.
	for index in 18:
		var x := -4.2 + index * 0.5
		for bead in 7:
			LowPoly.put(self, LowPoly.sphere(0.055, Color("#F5A623") if (bead + index) % 2 == 0 else Color("#F5D23A"), 6, 4),
				Vector3(x, 3.0 - bead * 0.14, -2.95))
	_string_lights(Vector3(-4.4, 3.1, -2.6), Vector3(4.0, 3.1, -2.6), 24, [Color("#FFF1CF")], true)
	_string_lights(Vector3(-4.4, 3.0, 2.4), Vector3(4.0, 3.0, -2.6), 20, [Color("#FFF1CF"), Color("#F5B841")], true)
	# The stage with the couple's chairs, and a backdrop of drapes.
	LowPoly.put(self, LowPoly.box(Vector3(3.6, 0.35, 1.4), Color("#7A1F3D")), Vector3(-2.3, 0.175, -2.25))
	LowPoly.put(self, LowPoly.box(Vector3(3.6, 0.02, 1.42), Color("#C9A15A")), Vector3(-2.3, 0.36, -2.25))
	for x in [-2.75, -1.85]:
		LowPoly.put(self, LowPoly.box(Vector3(0.6, 0.5, 0.55), Color("#F2E2B8")), Vector3(x, 0.6, -2.35))
		LowPoly.put(self, LowPoly.box(Vector3(0.6, 0.85, 0.12), Color("#C9A15A")), Vector3(x, 1.05, -2.6))
	# The dance floor: squares that light up.
	for row in 4:
		for column in 4:
			var lit := (row + column) % 2 == 0
			var tile := LowPoly.box(Vector3(0.58, 0.02, 0.58), Color("#F5B841") if lit else Color("#2E1F40"))
			if lit:
				tile.material_override = LowPoly.glow(Color("#F5B841"), 0.45)
			LowPoly.put(self, tile, Vector3(-1.5 + column * 0.6, 0.012, -0.6 + row * 0.6))
	# Round tables with white cloths and guests round them.
	for spot: Vector3 in [Vector3(2.5, 0, -1.4), Vector3(-3.6, 0, 1.4)]:
		LowPoly.put(self, LowPoly.cylinder(0.6, 0.62, 0.74, 14, Color("#F7F4EE")), spot + Vector3(0, 0.37, 0))
		LowPoly.put(self, LowPoly.cylinder(0.12, 0.1, 0.25, 8, Color("#C9A15A")), spot + Vector3(0, 0.86, 0))
	_crowd([Vector3(2.5, 0.0, -2.2), Vector3(3.3, -1.57, -1.4), Vector3(1.7, 1.57, -1.4), Vector3(-3.6, 3.14, 2.2),
		Vector3(-2.8, -1.57, 1.4), Vector3(-4.3, 1.57, 1.2)], 2020)
	_lamp(Vector3(-0.6, 2.4, 0.0), Color("#FFD9A8"), 1.0, 6.5)
	_lamp(Vector3(-2.3, 2.0, -1.6), Color("#F5A623"), 0.6, 3.5)
	# The dance-off: both out front on the floor, facing the room.
	play_spots = {"you": [Vector3(-0.25, 0, 0.8), 0.15], "rival": [Vector3(-1.15, 0, 0.8), 0.25]}
	shots["game"] = {"from": Vector3(0.1, 2.0, 5.2), "at": Vector3(-0.6, 1.0, 0.0), "fov": 46.0, "lift": -0.55}


# --- The seminar room, for a farewell ------------------------------------------------------

func _build_seminar() -> void:
	_room(SeminarRoom.WALL, SeminarRoom.FLOOR.darkened(0.25))
	# The same room as the meetings: its boards, its panels.
	SeminarRoom.boards(self, Vector3(-4.6, 0, -3.0), 9, 43)
	SeminarRoom.panels(self, Vector3(-4.1, 0, -2.98), 0.0, 14)
	SeminarRoom.panels(self, Vector3(-4.48, 0, -2.5), PI / 2, 14, -1.0)
	# The screen with the slide, the banner, the flowers, the mic.
	LowPoly.put(self, LowPoly.box(Vector3(2.72, 1.42, 0.03), Color("#2B2F33")), Vector3(-1.4, 1.85, -2.985))
	LowPoly.put(self, LowPoly.box(Vector3(2.6, 1.3, 0.03), Color("#F7F4EE")), Vector3(-1.4, 1.85, -2.975))
	_sign("THANK YOU, DR. RAO\n34 YEARS · 1 PEN", Vector3(-1.4, 1.9, -2.95), 54, Color("#127C80"))
	LowPoly.put(self, LowPoly.box(Vector3(3.6, 0.36, 0.02), Color("#127C80")), Vector3(-1.4, 2.85, -2.97))
	_sign("WARD 4 WILL MISS YOU", Vector3(-1.4, 2.85, -2.95), 40, Color("#F4FBFA"))
	var podium := LowPoly.joint(self, "Podium", Vector3(1.2, 0, -1.9))
	LowPoly.put(podium, LowPoly.box(Vector3(0.6, 1.1, 0.45), Color("#8A5A3A")), Vector3(0, 0.55, 0))
	LowPoly.put(podium, LowPoly.cylinder(0.008, 0.008, 0.35, 4, Color("#2B2F33")), Vector3(0, 1.27, 0.1), Vector3(-0.4, 0, 0))
	LowPoly.put(podium, LowPoly.sphere(0.03, Color("#2B2F33"), 6, 4), Vector3(0, 1.42, 0.17))
	var vase := LowPoly.joint(self, "Flowers", Vector3(2.4, 0, -2.4))
	LowPoly.put(vase, LowPoly.box(Vector3(0.5, 0.74, 0.5), Color("#E8EEEE")), Vector3(0, 0.37, 0))
	LowPoly.put(vase, LowPoly.cylinder(0.1, 0.08, 0.3, 8, Color("#5E9FD0")), Vector3(0, 0.89, 0))
	var rng := SeededRandom.new(2323)
	for index in 9:
		LowPoly.put(vase, LowPoly.sphere(0.06, rng.pick([Color("#F5D23A"), Color("#E85D9A"), Color.WHITE, Color("#F07C5A")]), 6, 4),
			Vector3(rng.next_float() * 0.3 - 0.15, 1.12 + rng.next_float() * 0.18, rng.next_float() * 0.3 - 0.15))
	# Chairs in rows, half full, and the samosas, which are full.
	for row in 2:
		for column in 4:
			_chair(Vector3(-3.6 + column * 0.62, 0, 1.5 + row * 0.8), PI, Color("#24427A"))
	_crowd([Vector3(-3.6, 3.14, 1.5), Vector3(-2.36, 3.14, 1.5), Vector3(-2.98, 3.14, 2.3), Vector3(-1.74, 3.14, 2.3)], 3434)
	var food := _table(Vector3(2.9, 0, 0.4), Vector3(0.8, 0.74, 1.4), Color("#F7F4EE"), Color("#8E9599"))
	for index in 4:
		LowPoly.put(food, LowPoly.cylinder(0.12, 0.12, 0.03, 10, Color("#E2A35A")), Vector3(0, 0.78, -0.5 + index * 0.33))
	for x in [-2.0, 1.0]:
		_tube_light(Vector3(x, 3.1, -0.3))
	_lamp(Vector3(-0.6, 2.4, 0.4), Color("#FFF1DC"), 0.6, 5.5)
	# The speech: the doctor at the podium, the room turned to listen.
	play_spots = {"you": [Vector3(1.2, 0, -2.4), 0.0]}
	shots["game"] = {"from": Vector3(2.9, 2.3, 3.4), "at": Vector3(0.1, 1.2, -1.3), "fov": 46.0, "offset": 0.95}

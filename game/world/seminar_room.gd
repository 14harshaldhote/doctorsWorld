class_name SeminarRoom
extends Node3D
## The department's seminar room, for meetings and reviews from Day 12: a
## projector screen with the slide on show, a long table with chairs, a
## window with blinds, the portraits of the heads before this one, a shelf of
## bound journals and a photo of the department nobody remembers posing for.
##
## Marks (see mark()): "screen" where a speaker stands, "head" at the
## table's end by the screen, "seat1" to "seat5" along the far side and the
## near end, and "door".

const WALL := Color("#F1EEE6")
const FLOOR := Color("#C9B9A0")
const TEAL := Color("#127C80")
const WOOD := Color("#9A6B45")
const SEAT := Color("#1F8A8A")
const PANEL := Color("#A8815C")
const ROOM := Rect2(-4.2, -3.2, 8.4, 7.0)
## How much further than ROOM the walls go, past the camera.
const REACH := 3.2
const TABLE := Vector3(0.6, 0, -0.2)
## Seats: where each chair stands and which way its sitter faces (radians).
const SEATS := {
	"head": [Vector3(-1.75, 0, -0.2), PI / 2],
	"seat1": [Vector3(-0.6, 0, -1.0), 0.0],
	"seat2": [Vector3(0.6, 0, -1.0), 0.0],
	"seat3": [Vector3(1.8, 0, -1.0), 0.0],
	"seat4": [Vector3(2.95, 0, -0.2), -PI / 2],
	"seat5": [Vector3(1.8, 0, 0.62), PI],
}

## The slide on the screen.
var slide: Label3D


func _init() -> void:
	name = "SeminarRoom"
	_build()


func _build() -> void:
	_shell()
	_front_wall()
	_side_walls()
	_table()
	for seat: String in SEATS:
		var entry: Array = SEATS[seat]
		_chair(entry[0] as Vector3, float(entry[1]))


func _box(size: Vector3, colour: Color, at: Vector3, turn: Vector3 = Vector3.ZERO) -> void:
	LowPoly.put(self, LowPoly.box(size, colour), at, turn)


func _lit(size: Vector3, colour: Color, at: Vector3, energy: float) -> void:
	var made := LowPoly.box(size, colour)
	made.material_override = LowPoly.glow(colour, energy)
	LowPoly.put(self, made, at)


## Floor, walls and ceiling. They reach behind the camera, so a taller screen
## (an iPad, a Mac window) sees more room and never the sky over a wall.
func _shell() -> void:
	var back := ROOM.position.y
	var long := ROOM.size.y + REACH
	var middle := back + long / 2.0
	var across := ROOM.position.x + ROOM.size.x / 2.0
	_box(Vector3(ROOM.size.x, 0.1, long), FLOOR.darkened(0.25), Vector3(across, -0.05, middle))
	boards(self, Vector3(ROOM.position.x, 0, back), 6, 34)
	_box(Vector3(ROOM.size.x, 3.2, 0.2), WALL, Vector3(across, 1.6, back - 0.1))
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.2, 3.2, long), WALL.darkened(0.04), Vector3(across + side * (ROOM.size.x / 2.0 + 0.1), 1.6, middle))
		panels(self, Vector3(across + side * (ROOM.size.x / 2.0 - 0.02), 0, back + 0.45), -side * PI / 2, 11, side)
	panels(self, Vector3(ROOM.position.x + 0.42, 0, back + 0.02), 0.0, 10)
	var ceiling := LowPoly.box(Vector3(ROOM.size.x, 0.1, long), WALL)
	ceiling.material_override = LowPoly.glow(WALL.darkened(0.22), 0.4)
	LowPoly.put(self, ceiling, Vector3(across, 3.25, middle))
	for x: float in [-1.9, 1.9]:
		for z: float in [-1.2, 1.6]:
			_box(Vector3(1.32, 0.04, 0.42), Color("#C9CED2"), Vector3(x, 3.19, z))
			_lit(Vector3(1.24, 0.02, 0.34), Color("#F7FBFF"), Vector3(x, 3.165, z), 0.95)


## Wooden panels up to the chair rail, along a wall of parent, from "from".
## way: 1 the row runs along the wall's own x, -1 the other way.
static func panels(parent: Node3D, from: Vector3, turn: float, count: int, way: float = 1.0) -> void:
	var wall := LowPoly.joint(parent, "Panels", from, Vector3(0, turn, 0))
	for index in count:
		var x := index * 0.84 * way
		LowPoly.put(wall, LowPoly.box(Vector3(0.84, 0.92, 0.03), PANEL), Vector3(x, 0.46, 0))
		LowPoly.put(wall, LowPoly.box(Vector3(0.62, 0.62, 0.015), PANEL.lightened(0.07)), Vector3(x, 0.48, 0.02))
		LowPoly.put(wall, LowPoly.box(Vector3(0.84, 0.05, 0.06), PANEL.darkened(0.2)), Vector3(x, 0.94, 0.01))
		LowPoly.put(wall, LowPoly.box(Vector3(0.84, 0.1, 0.05), PANEL.darkened(0.25)), Vector3(x, 0.05, 0.01))


## Its floorboards, from the back left corner.
static func boards(parent: Node3D, corner: Vector3, columns: int, rows: int) -> void:
	LowPoly.put(parent, LowPoly.tiles(columns, rows, 1.4, [FLOOR, FLOOR.lightened(0.05), FLOOR.darkened(0.06), FLOOR.lightened(0.02), FLOOR.darkened(0.03)],
		false, 0.012, 0.3), corner + Vector3(0, 0.004, rows * 0.3), Vector3(-PI / 2, 0, 0))


## The wall everyone looks at: the screen with the slide, the window, the
## clock that every meeting runs past.
func _front_wall() -> void:
	var back := ROOM.position.y
	var screen := LowPoly.joint(self, "Screen", Vector3(-1.5, 1.85, back + 0.06))
	LowPoly.put(screen, LowPoly.box(Vector3(2.3, 1.35, 0.03), Color("#2B2F33")), Vector3.ZERO)
	var glow := LowPoly.box(Vector3(2.2, 1.25, 0.01), Color("#F4F8FA"))
	glow.material_override = LowPoly.glow(Color("#F4F8FA"), 0.5)
	LowPoly.put(screen, glow, Vector3(0, 0, 0.02))
	# The slide has the hospital's stripe, like all its slides.
	LowPoly.put(screen, LowPoly.box(Vector3(2.2, 0.09, 0.004), TEAL), Vector3(0, -0.58, 0.027))
	LowPoly.put(screen, LowPoly.box(Vector3(2.44, 0.12, 0.12), Color("#DDE3E4")), Vector3(0, 0.74, 0.02))
	slide = LabStation.label3d("", 30, UiKit.INK, 0.0034)
	slide.position = Vector3(0, 0.04, 0.035)
	slide.width = 600
	slide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.add_child(slide)
	var window := LowPoly.joint(self, "Window", Vector3(2.4, 1.86, back + 0.02))
	LowPoly.put(window, LowPoly.box(Vector3(1.66, 1.26, 0.05), Color("#FBFCFA")), Vector3.ZERO)
	var sky := LowPoly.box(Vector3(1.5, 1.1, 0.04), Color("#BFE7F0"), "Glass")
	sky.material_override = LowPoly.glow(Color("#BFE7F0"), 0.35)
	LowPoly.put(window, sky, Vector3(0, 0, 0.012))
	LowPoly.put(window, LowPoly.box(Vector3(0.05, 1.1, 0.05), Color("#FBFCFA")), Vector3(0, 0, 0.02))
	LowPoly.put(window, LowPoly.box(Vector3(1.8, 0.05, 0.18), Color("#FBFCFA")), Vector3(0, -0.65, 0.07))
	# Blinds, let down as far as they still go.
	for slat in 7:
		LowPoly.put(window, LowPoly.box(Vector3(1.54, 0.012, 0.06), Color("#E9E4D6")), Vector3(0, 0.52 - slat * 0.07, 0.07), Vector3(0.5, 0, 0))
	LowPoly.put(window, LowPoly.box(Vector3(0.01, 0.75, 0.01), Color("#E9E4D6")), Vector3(0.7, 0.18, 0.09))
	LowPoly.put(self, PotPlant.make(0.42), Vector3(2.85, 1.26, back + 0.12))
	var label := LabStation.label3d("SEMINAR ROOM · DEPARTMENT OF SURGERY", 34, TEAL, 0.0035)
	label.position = Vector3(1.35, 2.86, back + 0.03)
	add_child(label)
	var clock := LowPoly.joint(self, "Clock", Vector3(0.62, 2.25, back + 0.04))
	LowPoly.put(clock, LowPoly.cylinder(0.2, 0.2, 0.05, 16, WOOD.darkened(0.3)), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	LowPoly.put(clock, LowPoly.cylinder(0.17, 0.17, 0.02, 16, Color("#FBFCFA")), Vector3(0, 0, 0.022), Vector3(PI / 2, 0, 0))
	LowPoly.put(clock, LowPoly.box(Vector3(0.014, 0.1, 0.006), UiKit.INK), Vector3(0.028, 0.032, 0.036), Vector3(0, 0, -0.75))
	LowPoly.put(clock, LowPoly.box(Vector3(0.01, 0.14, 0.006), UiKit.INK), Vector3(-0.03, 0.055, 0.036), Vector3(0, 0, 0.5))
	# The projector hangs from the ceiling now, out of everybody's shins.
	var projector := LowPoly.joint(self, "Projector", Vector3(-1.1, 2.82, 1.0))
	LowPoly.put(projector, LowPoly.cylinder(0.025, 0.025, 0.34, 6, Color("#C9CED2")), Vector3(0, 0.22, 0))
	LowPoly.put(projector, LowPoly.soft_box(Vector3(0.4, 0.13, 0.32), Color("#EDF1F1"), 0.02), Vector3.ZERO)
	LowPoly.put(projector, LowPoly.cylinder(0.045, 0.045, 0.04, 10, Color("#2B2F33")), Vector3(0.08, 0, -0.17), Vector3(PI / 2, 0, 0))


## The left wall has the heads of department before this one and the shelf of
## bound journals; the right one the photo nobody remembers posing for.
func _side_walls() -> void:
	var left := ROOM.position.x + 0.03
	for index in 4:
		var at := Vector3(left + 0.02, 2.05, -2.35 + index * 0.82)
		_box(Vector3(0.05, 0.72, 0.56), WOOD.darkened(0.35), at)
		_box(Vector3(0.05, 0.6, 0.44), [Color("#8FA79B"), Color("#A79B84"), Color("#7F93A3"), Color("#9C8A93")][index], at + Vector3(0.008, 0, 0))
		var skin: Color = [Color("#8A5A3C"), Color("#6B4A35"), Color("#A8734F"), Color("#7A4E36")][index]
		_box(Vector3(0.012, 0.2, 0.34), Color("#F4F6F4") if index % 2 else Color("#33434C"), at + Vector3(0.038, -0.19, 0))
		LowPoly.put(self, LowPoly.sphere(0.09, skin, 8, 5), at + Vector3(0.035, 0.02, 0), Vector3.ZERO, Vector3(0.25, 1.15, 1.0))
		LowPoly.put(self, LowPoly.sphere(0.095, [Color("#D9D6CF"), Color("#3A2A20"), Color("#B9B4AA"), Color("#241A15")][index], 8, 3, true),
			at + Vector3(0.036, 0.06, 0), Vector3.ZERO, Vector3(0.28, 0.9 if index != 0 else 0.45, 1.05))
		_box(Vector3(0.012, 0.05, 0.22), Color("#C9A54E"), at + Vector3(0.03, -0.42, 0))
	var shelf := LowPoly.joint(self, "Journals", Vector3(ROOM.position.x + 0.2, 0, 1.55))
	LowPoly.put(shelf, LowPoly.box(Vector3(0.36, 2.1, 1.5), WOOD.darkened(0.3)), Vector3(0, 1.05, 0))
	for row in 4:
		LowPoly.put(shelf, LowPoly.box(Vector3(0.02, 0.42, 1.38), WOOD.darkened(0.55)), Vector3(0.175, 0.32 + row * 0.49, 0))
		var spines := [Color("#7A2E33"), Color("#2C4A6B"), Color("#2F6B54"), Color("#8A6A32")]
		for book in 15:
			if row == 1 and book > 10:
				continue
			var tall := 0.3 + 0.06 * float((book * 5 + row * 3) % 3) / 2.0
			LowPoly.put(shelf, LowPoly.box(Vector3(0.05, tall, 0.075), (spines[(row + int(book / 5.0)) % 4] as Color).lightened(0.05 * (book % 3))),
				Vector3(0.18, 0.12 + row * 0.49 + tall / 2.0, -0.63 + book * 0.09), Vector3(0.18 if row == 1 and book == 10 else 0.0, 0, 0))
	LowPoly.put(shelf, LowPoly.cylinder(0.05, 0.09, 0.2, 8, Color("#C9A54E")), Vector3(0.02, 2.2, -0.3))
	LowPoly.put(shelf, LowPoly.cylinder(0.12, 0.05, 0.14, 8, Color("#D9B65C")), Vector3(0.02, 2.36, -0.3))
	LowPoly.put(self, PotPlant.make(1.15, "palm"), Vector3(ROOM.position.x + 0.6, 0, back_corner()))
	var photo := LowPoly.joint(self, "Photo", Vector3(ROOM.end.x - 0.04, 1.95, -1.2), Vector3(0, -PI / 2, 0))
	LowPoly.put(photo, LowPoly.box(Vector3(1.1, 0.7, 0.04), WOOD.darkened(0.35)), Vector3.ZERO)
	LowPoly.put(photo, LowPoly.box(Vector3(0.98, 0.58, 0.02), Color("#C8D8D0")), Vector3(0, 0, 0.018))
	for row in 2:
		for index in 7:
			var at := Vector3(-0.39 + index * 0.13 + row * 0.04, -0.03 + row * 0.12, 0.035 - row * 0.004)
			LowPoly.put(photo, LowPoly.box(Vector3(0.09, 0.13, 0.006), Color("#F4F6F4") if (index + row) % 3 else TEAL), at - Vector3(0, 0.1, 0))
			LowPoly.put(photo, LowPoly.sphere(0.036, [Color("#6B4A35"), Color("#8A5A3C"), Color("#A8734F")][(index + row) % 3], 6, 4), at,
				Vector3.ZERO, Vector3(1, 1, 0.3))


## Where the palm stands: the corner by the screen.
func back_corner() -> float:
	return ROOM.position.y + 0.55


## The long table and everything a meeting leaves on it.
func _table() -> void:
	var table := LowPoly.joint(self, "Table", TABLE)
	LowPoly.put(table, LowPoly.soft_box(Vector3(3.7, 0.08, 1.16), WOOD, 0.025), Vector3(0, 0.76, 0))
	LowPoly.put(table, LowPoly.box(Vector3(3.3, 0.006, 0.76), WOOD.lightened(0.09)), Vector3(0, 0.802, 0))
	for x: float in [-1.15, 1.15]:
		LowPoly.put(table, LowPoly.box(Vector3(0.14, 0.7, 0.62), WOOD.darkened(0.3)), Vector3(x, 0.37, 0))
		LowPoly.put(table, LowPoly.box(Vector3(0.22, 0.06, 0.86), WOOD.darkened(0.4)), Vector3(x, 0.03, 0))
	LowPoly.put(table, LowPoly.box(Vector3(2.2, 0.16, 0.05), WOOD.darkened(0.35)), Vector3(0, 0.45, 0))
	LowPoly.put(table, LowPoly.shadow_blob(1.9, Vector2(1.0, 0.36)), Vector3.ZERO)
	var folders := [Color("#C9A15A"), Color("#8FB9B3"), Color("#C97B63"), Color("#8FA3C2")]
	for index in 4:
		var at := Vector3(-1.15 + index * 0.78, 0.808, -0.24 + 0.1 * (index % 2))
		var turn := Vector3(0, 0.12 * (index % 3) - 0.1, 0)
		LowPoly.put(table, LowPoly.box(Vector3(0.27, 0.012, 0.35), folders[index]), at, turn)
		LowPoly.put(table, LowPoly.box(Vector3(0.23, 0.01, 0.31), Color("#F8F8F4")), at + Vector3(0.01, 0.01, 0), turn)
		for line in 4:
			LowPoly.put(table, LowPoly.box(Vector3(0.15, 0.002, 0.012), Color("#9AA5A6")), at + Vector3(0.0, 0.017, -0.08 + line * 0.045), turn)
		LowPoly.put(table, LowPoly.box(Vector3(0.012, 0.012, 0.15), [Color("#24427A"), Color("#B3263A")][index % 2]), at + Vector3(0.17, 0.006, 0.02),
			Vector3(0, 0.5, 0))
	# The jug, the glasses nobody is sure are clean, and the plate that went
	# first: one biscuit left, out of politeness.
	LowPoly.put(table, LowPoly.cylinder(0.06, 0.075, 0.2, 10, Color("#CFE8EE")), Vector3(0.1, 0.9, 0.14))
	LowPoly.put(table, LowPoly.cylinder(0.063, 0.063, 0.02, 10, Color("#F4F6F4")), Vector3(0.1, 1.01, 0.14))
	for index in 4:
		LowPoly.put(table, LowPoly.cylinder(0.034, 0.028, 0.09, 8, Color("#DCEFF3")), Vector3(0.28 + 0.09 * (index % 2), 0.85, 0.08 + 0.1 * int(index / 2.0)))
	LowPoly.put(table, LowPoly.cylinder(0.13, 0.1, 0.02, 12, Color("#F8F8F4")), Vector3(-0.42, 0.815, 0.18))
	LowPoly.put(table, LowPoly.box(Vector3(0.07, 0.014, 0.045), Color("#C98F4E")), Vector3(-0.4, 0.832, 0.19), Vector3(0, 0.5, 0))


func _chair(at: Vector3, facing: float) -> void:
	var chair := LowPoly.joint(self, "Chair", at, Vector3(0, facing, 0))
	LowPoly.put(chair, LowPoly.soft_box(Vector3(0.52, 0.1, 0.5), SEAT, 0.03), Vector3(0, 0.43, 0))
	LowPoly.put(chair, LowPoly.soft_box(Vector3(0.5, 0.58, 0.09), SEAT.darkened(0.1), 0.03), Vector3(0, 0.77, -0.24), Vector3(-0.08, 0, 0))
	for side: float in [-1.0, 1.0]:
		LowPoly.put(chair, LowPoly.box(Vector3(0.035, 0.2, 0.035), LabStation.STEEL_DARK), Vector3(0.27 * side, 0.55, -0.06))
		LowPoly.put(chair, LowPoly.box(Vector3(0.055, 0.03, 0.28), Color("#2B3A3A")), Vector3(0.27 * side, 0.66, -0.03))
	LowPoly.put(chair, LowPoly.cylinder(0.03, 0.03, 0.34, 6, LabStation.STEEL_DARK), Vector3(0, 0.23, 0))
	for leg in 5:
		var turn := TAU * leg / 5.0
		LowPoly.put(chair, LowPoly.box(Vector3(0.04, 0.03, 0.26), LabStation.STEEL_DARK), Vector3(sin(turn) * 0.13, 0.055, cos(turn) * 0.13), Vector3(0, turn, 0))
		LowPoly.put(chair, LowPoly.box(Vector3(0.05, 0.05, 0.05), Color("#2B2F33")), Vector3(sin(turn) * 0.25, 0.025, cos(turn) * 0.25))
	LowPoly.put(chair, LowPoly.shadow_blob(0.34, Vector2(1.0, 0.9)), Vector3.ZERO)


## A mark in the ward's space, or null.
func mark(mark_name: String) -> Variant:
	if SEATS.has(mark_name):
		return position + (SEATS[mark_name][0] as Vector3)
	match mark_name:
		"screen":
			return position + Vector3(-0.2, 0, -2.3)
		"standing":
			return position + Vector3(-2.7, 0, -1.6)
		"door":
			return position + Vector3(ROOM.end.x - 0.5, 0, 2.6)
		"middle":
			return position + Vector3(0.6, 0, 1.6)
		# Behind the table, in the window's light: whoever comes in to say a
		# word stands facing the room (and us).
		"window":
			return position + Vector3(2.55, 0, -2.0)
		"side":
			return position + Vector3(3.75, 0, -1.5)
	return null


## Which way someone at a mark faces, as a point in the ward's space.
func facing(mark_name: String) -> Vector3:
	if SEATS.has(mark_name):
		var at: Vector3 = mark(mark_name)
		var angle := float(SEATS[mark_name][1])
		return at + Vector3(sin(angle), 0, cos(angle))
	return position + TABLE


func is_seat(mark_name: String) -> bool:
	return SEATS.has(mark_name)


## Where the camera stands for the meeting, and what it looks at.
func camera_pose() -> Array:
	return [position + Vector3(2.9, 2.5, 4.4), position + Vector3(0.0, 1.0, -0.8)]

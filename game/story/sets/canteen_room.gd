class_name CanteenRoom
extends Node3D
## What makes the empty hall of EveningSet Mani's canteen: a chequered floor
## and glazed tiles, the counter with its samosa case and chai urn, the hatch
## to a kitchen that never quite closes, the cold drinks nobody pays for on
## the day, a basin with an opinion, and the other tables.
##
## The set's own marks stay where they were (Mani behind the counter, two
## seats at the first table), so every scene that is staged here still fits.

const TEAL := Color("#2F7F78")
const STEEL := Color("#C9CED2")
const STEEL_DARK := Color("#9AA3A8")
const WOOD := Color("#8A5A3A")
const WOOD_DARK := Color("#5F3D28")
const SAMOSA := Color("#D9943F")
const CREAM := Color("#F4ECDC")
const MARIGOLD := [Color("#F08A24"), Color("#F5B841")]


func _init() -> void:
	name = "Canteen"


func _ready() -> void:
	_surfaces()
	_kitchen_hatch()
	_counter()
	_garland()
	_menu_and_radio()
	_fridge()
	_basin()
	_notices()


func _put(node: Node3D, at: Vector3, turn: Vector3 = Vector3.ZERO, size: Vector3 = Vector3.ONE) -> void:
	LowPoly.put(self, node, at, turn, size)


func _box(size: Vector3, colour: Color, at: Vector3, turn: Vector3 = Vector3.ZERO) -> void:
	_put(LowPoly.box(size, colour), at, turn)


func _lit(size: Vector3, colour: Color, at: Vector3, energy: float) -> void:
	var made := LowPoly.box(size, colour)
	made.material_override = LowPoly.glow(colour, energy)
	_put(made, at)


func _words(text: String, at: Vector3, size: int, colour: Color, turn: Vector3 = Vector3.ZERO) -> void:
	var label := StorySet.label3d(text, size, colour)
	label.position = at
	label.rotation = turn
	add_child(label)


## The floor and the lower half of the walls.
func _surfaces() -> void:
	_put(LowPoly.tiles(19, 21, 0.6, [Color("#DDD2BC"), Color("#C4A78B")]), Vector3(-4.6, 0.004, 9.6), Vector3(-PI / 2, 0, 0))
	var glazed := [Color("#8CBFB4"), Color("#83B7AC"), Color("#96C6BB"), Color("#8CBFB4"), Color("#7FB3A8")]
	_put(LowPoly.tiles(46, 5, 0.25, glazed, false, 0.01), Vector3(-4.5, 0.14, -2.985))
	_put(LowPoly.tiles(50, 5, 0.25, glazed, false, 0.01), Vector3(-4.485, 0.14, 9.4), Vector3(0, PI / 2, 0))
	_box(Vector3(11.5, 0.05, 0.03), TEAL, Vector3(1.25, 1.42, -2.985))
	_box(Vector3(0.03, 0.05, 12.5), TEAL, Vector3(-4.485, 1.42, 3.2))


## A hole in the wall behind the counter, warm light and pans on hooks in it.
func _kitchen_hatch() -> void:
	var at := Vector3(-2.35, 1.86, -2.99)
	_lit(Vector3(2.3, 0.86, 0.02), Color("#F2B463"), at, 0.55)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.07, 1.0, 0.16), WOOD, at + Vector3(1.18 * side, 0, 0.05))
	_box(Vector3(2.43, 0.07, 0.16), WOOD, at + Vector3(0, 0.465, 0.05))
	_box(Vector3(2.5, 0.05, 0.3), STEEL, at + Vector3(0, -0.455, 0.1))
	# A shelf of steel tins, and what hangs from the rail over them.
	_box(Vector3(2.28, 0.03, 0.1), WOOD_DARK, at + Vector3(0, -0.06, 0.05))
	for index in 7:
		var tall := 0.17 + 0.05 * float((index * 3) % 4) / 3.0
		_put(LowPoly.cylinder(0.07, 0.07, tall, 8, STEEL if index % 2 == 0 else STEEL_DARK),
			at + Vector3(-0.96 + index * 0.21, -0.045 + tall / 2.0, 0.055))
	_box(Vector3(2.28, 0.02, 0.02), STEEL_DARK, at + Vector3(0, 0.38, 0.06))
	for index in 6:
		var x := -0.95 + index * 0.17
		_box(Vector3(0.014, 0.2 + 0.05 * (index % 2), 0.014), WOOD_DARK, at + Vector3(x, 0.27, 0.07))
		_put(LowPoly.sphere(0.04, WOOD_DARK, 6, 3), at + Vector3(x, 0.16 - 0.05 * (index % 2), 0.07), Vector3.ZERO, Vector3(1, 0.7, 0.5))
	for index in 2:
		_put(LowPoly.cylinder(0.12, 0.12, 0.03, 10, WOOD_DARK), at + Vector3(0.42 + index * 0.33, 0.2, 0.07), Vector3(PI / 2, 0, 0))
		_box(Vector3(0.025, 0.12, 0.015), WOOD_DARK, at + Vector3(0.42 + index * 0.33, 0.34, 0.07))


## The counter: planks, a steel top, the samosa case, the urn, the jars, the
## cash box, and the house rule.
func _counter() -> void:
	var at := Vector3(-2.2, 0, -2.4)
	_box(Vector3(3.4, 0.98, 0.58), TEAL.darkened(0.12), at + Vector3(0, 0.51, 0))
	for index in 11:
		_box(Vector3(0.285, 0.8, 0.02), TEAL if index % 2 == 0 else TEAL.lightened(0.06), at + Vector3(-1.55 + index * 0.31, 0.55, 0.3))
	_box(Vector3(3.42, 0.1, 0.56), Color("#2B3A3A"), at + Vector3(0, 0.05, -0.03))
	_put(LowPoly.soft_box(Vector3(3.56, 0.07, 0.74), STEEL, 0.02), at + Vector3(0, 1.03, 0))
	_put(LowPoly.shadow_blob(1.9, Vector2(1.0, 0.32)), at)
	# The plank Mani stands on, so that the customers look up to him.
	_box(Vector3(1.1, 0.15, 0.4), WOOD_DARK, Vector3(-1.86, 0.075, -2.86))
	# The chai urn, its little red lamp, the tap over a tray.
	var urn := at + Vector3(-1.38, 1.065, -0.05)
	_put(LowPoly.cylinder(0.19, 0.2, 0.44, 12, Color("#D5DADD")), urn + Vector3(0, 0.25, 0))
	_put(LowPoly.cylinder(0.205, 0.205, 0.03, 12, STEEL_DARK), urn + Vector3(0, 0.08, 0))
	_put(LowPoly.cylinder(0.205, 0.205, 0.03, 12, STEEL_DARK), urn + Vector3(0, 0.44, 0))
	_put(LowPoly.cylinder(0.06, 0.19, 0.08, 12, STEEL), urn + Vector3(0, 0.51, 0))
	_put(LowPoly.sphere(0.03, Color("#2B2F33"), 6, 4), urn + Vector3(0, 0.57, 0))
	_put(LowPoly.cylinder(0.018, 0.018, 0.1, 6, Color("#2B2F33")), urn + Vector3(0, 0.17, 0.22), Vector3(PI / 2, 0, 0))
	_box(Vector3(0.05, 0.02, 0.02), Color("#C6402F"), urn + Vector3(0, 0.2, 0.26))
	_lit(Vector3(0.025, 0.025, 0.01), Color("#FF5A3C"), urn + Vector3(0.09, 0.14, 0.185), 1.4)
	_box(Vector3(0.3, 0.012, 0.18), STEEL_DARK, urn + Vector3(0.02, 0.008, 0.25))
	# Glasses upside down in rows, as in every canteen.
	for index in 8:
		_put(LowPoly.cylinder(0.026, 0.034, 0.085, 7, Color("#DCE9EA")),
			at + Vector3(0.34 + (index % 4) * 0.085, 1.11, -0.06 + int(index / 4.0) * 0.095))
	# The samosa case: a steel frame, two shelves, one lamp keeping them "hot".
	var case_at := at + Vector3(-0.56, 1.065, 0.02)
	_box(Vector3(0.98, 0.05, 0.42), STEEL, case_at + Vector3(0, 0.025, 0))
	_box(Vector3(0.98, 0.05, 0.42), STEEL, case_at + Vector3(0, 0.55, 0))
	_box(Vector3(0.92, 0.48, 0.015), Color("#F7E3BC"), case_at + Vector3(0, 0.29, -0.19))
	_box(Vector3(0.92, 0.014, 0.36), Color("#DCE9EA"), case_at + Vector3(0, 0.3, 0))
	_lit(Vector3(0.8, 0.02, 0.05), Color("#FFD28A"), case_at + Vector3(0, 0.515, 0.1), 1.5)
	for side: float in [-1.0, 1.0]:
		for deep: float in [-1.0, 1.0]:
			_box(Vector3(0.025, 0.5, 0.025), STEEL_DARK, case_at + Vector3(0.475 * side, 0.29, 0.195 * deep))
	for index in 9:
		_put(LowPoly.cylinder(0.0, 0.065, 0.1, 3, SAMOSA if index % 3 else SAMOSA.darkened(0.12)),
			case_at + Vector3(-0.38 + (index % 5) * 0.12 + 0.05 * int(index / 5.0), 0.1, 0.1 - 0.13 * int(index / 5.0)), Vector3(0, 0.6 + index * 0.9, 0))
	for index in 5:
		_put(LowPoly.sphere(0.055, Color("#E8C48A"), 8, 4), case_at + Vector3(-0.36 + index * 0.13, 0.335, 0.08), Vector3.ZERO, Vector3(1, 0.62, 1))
	for index in 2:
		_put(LowPoly.cylinder(0.09, 0.09, 0.02, 10, STEEL), case_at + Vector3(0.31, 0.32 + index * 0.02, 0.05))
	# Biscuits in jars. The lids are never screwed on properly.
	for index in 3:
		var jar := at + Vector3(0.72 + index * 0.21, 1.065, -0.02)
		_put(LowPoly.cylinder(0.08, 0.08, 0.22, 10, [Color("#E3B778"), Color("#C98A4B"), Color("#EAD3A0")][index]), jar + Vector3(0, 0.12, 0))
		_put(LowPoly.cylinder(0.086, 0.086, 0.05, 10, [Color("#C6402F"), Color("#24427A"), Color("#3E8E5A")][index]), jar + Vector3(0, 0.255, 0),
			Vector3(0, 0, [0.0, 0.09, -0.06][index]))
	_box(Vector3(0.3, 0.13, 0.24), Color("#3E5A78"), at + Vector3(1.48, 1.13, 0.0), Vector3(0, -0.15, 0))
	_box(Vector3(0.1, 0.02, 0.03), STEEL, at + Vector3(1.47, 1.2, 0.02), Vector3(0, -0.15, 0))
	_box(Vector3(0.86, 0.3, 0.02), CREAM, at + Vector3(0.95, 0.62, 0.325))
	_words("NO CREDIT.\nNOT EVEN SURGEONS.", at + Vector3(0.95, 0.62, 0.34), 20, Color("#8C2F2F"))


## Marigolds over the hatch, from the last festival. Nobody has dared.
func _garland() -> void:
	for swag in 3:
		for index in 9:
			var t := index / 8.0
			_put(LowPoly.sphere(0.036, MARIGOLD[(swag + index) % 2], 5, 3),
				Vector3(-3.55 + (swag + t) * 0.8, 2.46 - sin(t * PI) * 0.13, -2.9))


func _menu_and_radio() -> void:
	_box(Vector3(1.46, 0.94, 0.05), WOOD, Vector3(0.45, 2.1, -2.98))
	_box(Vector3(1.34, 0.82, 0.05), Color("#27312F"), Vector3(0.45, 2.1, -2.965))
	_words("TODAY\nCHAI 10\nSAMOSA 15\nCHAI 10", Vector3(0.45, 2.1, -2.93), 32, Color("#F4FBFA"))
	# The radio on its shelf, Riverside FM's dial lit.
	var radio := Vector3(2.0, 1.66, -2.82)
	_box(Vector3(0.95, 0.04, 0.3), WOOD, radio + Vector3(0, -0.14, 0))
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.03, 0.14, 0.2), WOOD_DARK, radio + Vector3(0.36 * side, -0.22, -0.04))
	_put(LowPoly.soft_box(Vector3(0.46, 0.26, 0.17), Color("#B0482F"), 0.02), radio + Vector3(0, 0.01, 0))
	_box(Vector3(0.2, 0.17, 0.01), Color("#5A241A"), radio + Vector3(-0.1, 0.0, 0.088))
	for line in 4:
		_box(Vector3(0.18, 0.012, 0.012), Color("#E8D9C2"), radio + Vector3(-0.1, -0.06 + line * 0.04, 0.09))
	_lit(Vector3(0.15, 0.06, 0.012), Color("#F5B841"), radio + Vector3(0.12, 0.05, 0.088), 1.4)
	for knob in 2:
		_put(LowPoly.cylinder(0.022, 0.022, 0.02, 8, CREAM), radio + Vector3(0.08 + knob * 0.08, -0.05, 0.092), Vector3(PI / 2, 0, 0))
	_box(Vector3(0.008, 0.36, 0.008), STEEL, radio + Vector3(0.2, 0.28, -0.03), Vector3(0, 0, -0.35))
	_put(LowPoly.cylinder(0.045, 0.06, 0.17, 8, STEEL), radio + Vector3(0.36, -0.03, 0))


## Cold drinks behind glass, lit all night.
func _fridge() -> void:
	var at := Vector3(3.55, 0, -2.62)
	_put(LowPoly.soft_box(Vector3(0.95, 1.95, 0.66), Color("#C6402F"), 0.03), at + Vector3(0, 1.0, 0))
	_lit(Vector3(0.78, 1.42, 0.02), Color("#DDF2F7"), at + Vector3(0, 0.98, 0.325), 0.55)
	_words("COLD. MOSTLY.", at + Vector3(0, 1.81, 0.345), 26, CREAM)
	var drinks := [Color("#E8862E"), Color("#3E8E5A"), Color("#7A3B22"), Color("#F0C23A"), Color("#B3263A")]
	for shelf in 4:
		var low := 0.33 + shelf * 0.35
		_box(Vector3(0.78, 0.02, 0.05), STEEL, at + Vector3(0, low, 0.345))
		for index in 6 - int(shelf == 3) * 3:
			var spot := at + Vector3(-0.32 + index * 0.128, low + 0.01, 0.35)
			var colour: Color = drinks[(index + shelf * 2) % drinks.size()]
			_put(LowPoly.cylinder(0.038, 0.04, 0.15, 6, colour), spot + Vector3(0, 0.075, 0))
			_put(LowPoly.cylinder(0.016, 0.032, 0.07, 6, colour), spot + Vector3(0, 0.185, 0))
			_put(LowPoly.cylinder(0.018, 0.018, 0.02, 6, CREAM), spot + Vector3(0, 0.228, 0))
	_box(Vector3(0.03, 0.5, 0.04), STEEL, at + Vector3(0.43, 1.0, 0.36))
	_put(LowPoly.shadow_blob(0.65, Vector2(1.0, 0.7)), at)


## The basin on the left wall, a mirror, and Sister Grace's sign.
func _basin() -> void:
	var at := Vector3(-4.42, 0, 1.35)
	_put(LowPoly.soft_box(Vector3(0.42, 0.18, 0.56), Color("#F7F9F8"), 0.04), at + Vector3(0.2, 0.84, 0))
	_box(Vector3(0.28, 0.01, 0.4), Color("#C5D6D8"), at + Vector3(0.21, 0.933, 0))
	_put(LowPoly.cylinder(0.05, 0.07, 0.75, 8, Color("#E6ECEB")), at + Vector3(0.14, 0.38, 0))
	_box(Vector3(0.03, 0.14, 0.03), STEEL, at + Vector3(0.05, 1.0, 0))
	_box(Vector3(0.14, 0.03, 0.03), STEEL, at + Vector3(0.11, 1.07, 0))
	_box(Vector3(0.03, 0.72, 0.52), STEEL, at + Vector3(-0.03, 1.72, 0))
	_box(Vector3(0.03, 0.64, 0.44), Color("#CFE4EA"), at + Vector3(-0.022, 1.72, 0))
	_put(LowPoly.soft_box(Vector3(0.08, 0.05, 0.1), Color("#8FD3A8"), 0.012), at + Vector3(0.12, 0.96, 0.2))
	_box(Vector3(0.02, 0.36, 0.72), CREAM, at + Vector3(-0.045, 2.35, 0))
	_words("WASH HANDS.\nYES, YOU, DOCTOR.", at + Vector3(-0.03, 2.35, 0), 18, TEAL, Vector3(0, PI / 2, 0))


## The notice board: a lost umbrella, a cricket team, a kitten.
func _notices() -> void:
	var at := Vector3(-4.46, 1.95, 2.75)
	_box(Vector3(0.05, 0.95, 1.3), WOOD, at)
	_box(Vector3(0.05, 0.85, 1.2), Color("#C49A68"), at + Vector3(0.012, 0, 0))
	var papers := [[-0.4, 0.18, 0.3, CREAM, 0.05], [-0.02, 0.2, 0.28, Color("#F5E37A"), -0.06], [0.36, 0.14, 0.34, CREAM, 0.03],
		[-0.32, -0.22, 0.26, Color("#8FE3D2"), -0.04], [0.1, -0.2, 0.3, CREAM, 0.08], [0.44, -0.26, 0.2, Color("#F0A3B5"), -0.1]]
	for paper: Array in papers:
		var spot := at + Vector3(0.045, paper[1], paper[0])
		_box(Vector3(0.006, paper[2], paper[2] * 0.8), paper[3], spot, Vector3(paper[4], 0, 0))
		_put(LowPoly.sphere(0.016, Color("#C6402F"), 5, 3), spot + Vector3(0.008, float(paper[2]) / 2.0 - 0.02, 0))
		for line in 3:
			_box(Vector3(0.004, 0.012, float(paper[2]) * 0.55), Color("#7B8683"), spot + Vector3(0.006, 0.04 - line * 0.045, 0), Vector3(paper[4], 0, 0))

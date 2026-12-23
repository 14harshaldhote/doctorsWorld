class_name CubicleSet
extends Node3D
## What stands round a patient when the doctor is at their bedside (1.37.0),
## made to be looked at from an arm's length away: the bed with its rails,
## drip and chart, the monitor on its stand, and the trolley with one thing
## on it for every test that can be ordered. Outdoors there is a canopy.
##
## Places are the bed's own: its middle is the origin, the patient lies along
## x with their head at -x, and the doctor stands at +z.

const FRAME := Color("#D5DEE1")
const RAIL := Color("#AEBBC0")
const WHEEL := Color("#2B2F33")
const MATTRESS := Color("#5E8FA3")
const LINEN := Color("#F1F5F5")
const BLANKET := Color("#8FBFD0")
const TOP := WardBed.MATTRESS_TOP
const LONG := 2.04
const WIDE := 0.74
## Where the blanket's own shape begins.
const BLANKET_FROM := 0.02
## The chart hangs off the foot of the bed, turned to the doctor.
const CHART := Vector3(1.09, 0.98, 0.2)
## Where the monitor's screen is, and how big.
const SCREEN := Vector3(-1.32, 1.5, -0.5)
const SCREEN_SIZE := Vector2(0.62, 0.36)
## The trolley's top, and where each test's thing stands on it: across,
## and back (-) or front (+).
const SHELF := 0.94
const ITEMS := {
	"ecg": Vector2(-0.3, -0.1), "xray": Vector2(-0.02, -0.15), "usg": Vector2(0.14, -0.15), "ct": Vector2(0.3, -0.15),
	"sugar": Vector2(-0.37, 0.13), "urine": Vector2(-0.23, 0.13), "gas": Vector2(-0.09, 0.13), "clot": Vector2(0.05, 0.13),
	"rapid": Vector2(0.19, 0.13), "bloods": Vector2(0.35, 0.12),
}
## How far over its thing a test's name is shown.
const TAG_OVER := 0.06
## Seconds for the monitor's stand to be pushed in, or out.
const MONITOR_COMES := 0.8

var bed: Node3D
var kit: Node3D
var monitor: Node3D
var canopy: Node3D
var _monitor_at := Vector3.ZERO
var _monitor_in := 1.0
var chart: Node3D
var pillow: Node3D
var blanket: Node3D
var _banner := ""
var _things := {}
var _ring: MeshInstance3D
var _screen_port: SubViewport
var _screen: VitalsMonitor
var _drawn_in := 0.0


## banner: what the canopy says outdoors, if not casualty's health camp.
func _init(banner: String = "") -> void:
	name = "CubicleSet"
	_banner = banner if not banner.is_empty() else str(InsideTheatre.data()["bedside"]["banner"])
	_build_bed()
	_build_monitor()
	_build_kit()
	_build_canopy()


# --- The bed --------------------------------------------------------------------------

## The blanket, from this far along the bed down to its foot.
func pull_up(to: float) -> void:
	var long := (LONG / 2.0 + 0.01 - to) / (DrapedBody.TO - BLANKET_FROM)
	blanket.scale = Vector3(long, 1.32, (WIDE / 2.0 + 0.005) / DrapedBody.HALF)
	blanket.position = Vector3(to - BLANKET_FROM * long, TOP + 0.012, 0)


func _build_bed() -> void:
	bed = LowPoly.joint(self, "Bed", Vector3.ZERO)
	LowPoly.put(bed, LowPoly.shadow_blob(1.0, Vector2(1.12, 0.52)), Vector3(0, 0.004, 0))
	# The chassis: a low frame on four wheels, two lifting columns.
	LowPoly.put(bed, LowPoly.box(Vector3(1.6, 0.06, 0.44), RAIL), Vector3(0, 0.2, 0))
	for x: float in [-0.5, 0.5]:
		LowPoly.put(bed, LowPoly.cylinder(0.05, 0.065, 0.3, 10, FRAME), Vector3(x, 0.38, 0))
		LowPoly.put(bed, LowPoly.box(Vector3(0.1, 0.05, 0.62), RAIL), Vector3(x * 1.5, 0.2, 0))
		for z: float in [-0.28, 0.28]:
			LowPoly.put(bed, LowPoly.cylinder(0.07, 0.07, 0.035, 12, WHEEL), Vector3(x * 1.5, 0.075, z), Vector3(PI / 2, 0, 0))
			LowPoly.put(bed, LowPoly.cylinder(0.03, 0.03, 0.045, 8, RAIL), Vector3(x * 1.5, 0.075, z), Vector3(PI / 2, 0, 0))
	LowPoly.put(bed, LowPoly.box(Vector3(LONG - 0.06, 0.05, WIDE - 0.06), FRAME), Vector3(0, 0.545, 0))
	# The mattress, with its corners cut, and a sheet over it.
	LowPoly.put(bed, LowPoly.box(Vector3(LONG, 0.07, WIDE - 0.02), MATTRESS), Vector3(0, 0.605, 0))
	LowPoly.put(bed, LowPoly.box(Vector3(LONG - 0.02, 0.05, WIDE), LINEN), Vector3(0, TOP - 0.025, 0))
	LowPoly.put(bed, LowPoly.box(Vector3(LONG - 0.3, 0.09, WIDE + 0.012), LINEN.darkened(0.03)), Vector3(0.05, TOP - 0.05, 0))
	pillow = LowPoly.joint(bed, "Pillow", Vector3(-0.74, TOP, 0))
	for layer: Array in [[Vector3(0.4, 0.04, 0.58), 0.02], [Vector3(0.36, 0.04, 0.54), 0.055], [Vector3(0.28, 0.025, 0.44), 0.085]]:
		LowPoly.put(pillow, LowPoly.box(layer[0], Color.WHITE), Vector3(0, layer[1], 0))
	# Head and foot boards, and the rails: up on the far side, folded down on
	# the doctor's.
	for end: float in [-1.0, 1.0]:
		LowPoly.put(bed, LowPoly.box(Vector3(0.035, 0.34, WIDE - 0.08), FRAME), Vector3(end * (LONG / 2.0 + 0.025), 0.75, 0))
		LowPoly.put(bed, LowPoly.box(Vector3(0.045, 0.05, WIDE - 0.02), LabStation.TEAL), Vector3(end * (LONG / 2.0 + 0.025), 0.93, 0))
	for side: float in [-1.0, 1.0]:
		var up := 0.2 if side < 0.0 else -0.13
		var z := side * (WIDE / 2.0 + 0.03)
		for x: float in [-0.52, -0.17, 0.17, 0.52]:
			LowPoly.put(bed, LowPoly.cylinder(0.011, 0.011, 0.24, 6, RAIL), Vector3(x, TOP + up - 0.08, z))
		for high: float in [0.04, -0.06]:
			LowPoly.put(bed, LowPoly.cylinder(0.014, 0.014, 1.24, 6, RAIL), Vector3(0, TOP + up + high, z), Vector3(0, 0, PI / 2))
	# A drip at the head, on the far side: a bag, a chamber and its line.
	LowPoly.put(bed, LowPoly.cylinder(0.012, 0.012, 1.35, 6, RAIL), Vector3(-0.94, 1.3, -0.4))
	LowPoly.put(bed, LowPoly.box(Vector3(0.22, 0.015, 0.015), RAIL), Vector3(-0.94, 1.96, -0.4))
	LowPoly.put(bed, LowPoly.box(Vector3(0.12, 0.2, 0.04), Color("#DCEFF5")), Vector3(-0.86, 1.84, -0.4))
	LowPoly.put(bed, LowPoly.box(Vector3(0.09, 0.07, 0.042), Color("#F7FBFC")), Vector3(-0.86, 1.86, -0.4))
	LowPoly.put(bed, LowPoly.cylinder(0.014, 0.014, 0.07, 8, Color("#EAF6FA")), Vector3(-0.86, 1.7, -0.4))
	LowPoly.put(bed, LowPoly.cylinder(0.004, 0.004, 0.86, 5, Color("#EAF6FA")), Vector3(-0.8, 1.25, -0.37), Vector3(0.05, 0, 0.13))
	blanket = DrapedBody.sheet(0.0, Rect2(5, 5, 0, 0), 0.0, [BLANKET, BLANKET.darkened(0.07), BLANKET.darkened(0.18)], BLANKET_FROM, 0.17, 0.07)
	blanket.name = "Blanket"
	bed.add_child(blanket)
	pull_up(BLANKET_FROM)
	# The chart, on the foot board.
	chart = LowPoly.joint(bed, "Chart", CHART, Vector3(-0.35, 0.75, 0))
	LowPoly.put(chart, LowPoly.box(Vector3(0.24, 0.32, 0.012), Color("#8A5A32")), Vector3.ZERO)
	LowPoly.put(chart, LowPoly.box(Vector3(0.21, 0.27, 0.004), Color("#FFFDF5")), Vector3(0, -0.012, 0.009))
	LowPoly.put(chart, LowPoly.box(Vector3(0.09, 0.03, 0.016), RAIL), Vector3(0, 0.145, 0.008))
	for line in 7:
		LowPoly.put(chart, LowPoly.box(Vector3(0.16 - 0.03 * (line % 3), 0.006, 0.002), Color("#7B8B92")),
			Vector3(-0.015 * (line % 3), 0.085 - line * 0.03, 0.012))


# --- The monitor ----------------------------------------------------------------------

func _build_monitor() -> void:
	monitor = LowPoly.joint(self, "Monitor", Vector3(SCREEN.x, 0, SCREEN.z))
	LowPoly.put(monitor, LowPoly.shadow_blob(0.3), Vector3(0, 0.004, 0))
	for leg in 5:
		var turned := leg * TAU / 5.0
		LowPoly.put(monitor, LowPoly.box(Vector3(0.26, 0.025, 0.035), RAIL), Vector3(cos(turned) * 0.13, 0.075, -sin(turned) * 0.13), Vector3(0, turned, 0))
		LowPoly.put(monitor, LowPoly.cylinder(0.03, 0.03, 0.02, 8, WHEEL), Vector3(cos(turned) * 0.25, 0.032, -sin(turned) * 0.25), Vector3(PI / 2, turned, 0))
	LowPoly.put(monitor, LowPoly.cylinder(0.018, 0.022, 1.3, 8, FRAME), Vector3(0, 0.73, 0))
	LowPoly.put(monitor, LowPoly.box(Vector3(0.22, 0.12, 0.16), FRAME), Vector3(0, 0.95, 0.02))
	var head := LowPoly.joint(monitor, "Head", Vector3(0, SCREEN.y, 0))
	stand_monitor(SCREEN)
	LowPoly.put(head, LowPoly.box(Vector3(SCREEN_SIZE.x + 0.05, SCREEN_SIZE.y + 0.05, 0.06), Color("#E9EFF0")), Vector3.ZERO)
	LowPoly.put(head, LowPoly.box(Vector3(SCREEN_SIZE.x + 0.015, SCREEN_SIZE.y + 0.015, 0.01), Color("#16292E")), Vector3(0, 0, 0.028))
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	var plane := QuadMesh.new()
	plane.size = SCREEN_SIZE
	glass.mesh = plane
	head.add_child(glass)
	glass.position.z = 0.0345


## Puts the monitor somewhere (its height stays), its screen turned to
## where the doctor stands.
func stand_monitor(at: Vector3) -> void:
	_monitor_at = Vector3(at.x, 0, at.z)
	_place_monitor()
	var towards := Vector3(0.1, InsideView.EYES, 0.95) - Vector3(at.x, SCREEN.y, at.z)
	(monitor.get_node("Head") as Node3D).basis = Basis.looking_at(-towards.normalized())


## Its stand has wheels too (1.40.0): it is pushed in from behind the head
## of the bed when it is wanted, and pushed back out.
func bring_monitor(yes: bool, delta: float) -> void:
	var goal := 1.0 if yes else 0.0
	if _monitor_in == goal and monitor.visible == yes:
		return
	_monitor_in = goal if GameSettings.current.reduce_motion else move_toward(_monitor_in, goal, delta / MONITOR_COMES)
	monitor.visible = _monitor_in > 0.0
	_place_monitor()


func _place_monitor() -> void:
	var left := pow(1.0 - _monitor_in, 2.0)
	monitor.position = _monitor_at + Vector3(-1.6, 0, -1.1) * left


## The monitor's picture needs a screen of its own, once this is in the tree.
func _ready() -> void:
	_screen_port = SubViewport.new()
	_screen_port.size = Vector2i(UiKit.px(OperationView.MONITOR_SIZE.x), UiKit.px(OperationView.MONITOR_SIZE.x * SCREEN_SIZE.y / SCREEN_SIZE.x))
	_screen_port.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_screen_port)
	_screen = VitalsMonitor.new()
	_screen.theme = UiKit.theme()
	_screen.size = Vector2(_screen_port.size)
	_screen_port.add_child(_screen)
	_screen.beeping = true
	_screen.stands = monitor
	_screen.loud = -26.0
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_texture = _screen_port.get_texture()
	(monitor.get_node("Head/Glass") as MeshInstance3D).material_override = lit


## The numbers of whoever lies here, or an idle screen (null).
func watch(vitals: Vitals, status: String, alarm: bool, delta: float) -> void:
	var glass := monitor.get_node("Head/Glass") as Node3D
	glass.visible = vitals != null
	if vitals == null:
		return
	_screen.set_vitals(vitals)
	_screen.status = status
	_screen.status_colour = VitalsMonitor.ALARM if alarm else VitalsMonitor.RIGHT
	_screen.tick(delta)
	_drawn_in -= delta
	if _drawn_in <= 0.0:
		_drawn_in = InsideTheatre.MONITOR_EVERY
		_screen_port.render_target_update_mode = SubViewport.UPDATE_ONCE


# --- The trolley ----------------------------------------------------------------------

func _build_kit() -> void:
	kit = LowPoly.joint(self, "Kit", Vector3(1.62, 0, 0.62), Vector3(0, -PI / 2 + 0.3, 0))
	LowPoly.put(kit, LowPoly.shadow_blob(0.55, Vector2(1.0, 0.6)), Vector3(0, 0.004, 0))
	for x: float in [-0.44, 0.44]:
		for z: float in [-0.23, 0.23]:
			LowPoly.put(kit, LowPoly.cylinder(0.013, 0.013, 0.84, 6, RAIL), Vector3(x, 0.5, z))
			LowPoly.put(kit, LowPoly.cylinder(0.04, 0.04, 0.025, 10, WHEEL), Vector3(x, 0.045, z), Vector3(0, 0, PI / 2))
	# A lower shelf with boxes on it, two drawers, and the top with a rim.
	LowPoly.put(kit, LowPoly.box(Vector3(0.92, 0.02, 0.5), FRAME), Vector3(0, 0.26, 0))
	for box: Array in [[Vector3(-0.28, 0.35, 0), Vector3(0.24, 0.16, 0.3), "#7FB9C9"], [Vector3(0.02, 0.33, 0.03), Vector3(0.22, 0.12, 0.3), "#E8C27A"],
			[Vector3(0.29, 0.36, -0.02), Vector3(0.2, 0.18, 0.26), "#F4F7F7"]]:
		LowPoly.put(kit, LowPoly.box(box[1], Color(str(box[2]))), box[0])
		LowPoly.put(kit, LowPoly.box(Vector3((box[1] as Vector3).x * 0.6, 0.05, 0.004), LabStation.TEAL),
			(box[0] as Vector3) + Vector3(0, 0, (box[1] as Vector3).z / 2.0 + 0.002))
	LowPoly.put(kit, LowPoly.box(Vector3(0.9, 0.24, 0.48), Color("#5FA6B8")), Vector3(0, 0.78, 0))
	for x: float in [-0.225, 0.225]:
		LowPoly.put(kit, LowPoly.box(Vector3(0.42, 0.2, 0.012), Color("#74B7C8")), Vector3(x, 0.78, 0.245))
		LowPoly.put(kit, LowPoly.box(Vector3(0.14, 0.018, 0.02), FRAME), Vector3(x, 0.81, 0.256))
	LowPoly.put(kit, LowPoly.box(Vector3(0.96, 0.025, 0.54), FRAME), Vector3(0, SHELF - 0.0125, 0))
	LowPoly.put(kit, LowPoly.box(Vector3(0.96, 0.06, 0.014), FRAME), Vector3(0, SHELF + 0.025, -0.265))
	LowPoly.put(kit, LowPoly.box(Vector3(0.9, 0.004, 0.17), Color("#CFE6E2")), Vector3(0, SHELF + 0.002, 0.13))
	for test: String in ITEMS:
		var thing := LowPoly.joint(kit, test.to_pascal_case(), Vector3((ITEMS[test] as Vector2).x, SHELF + 0.004, (ITEMS[test] as Vector2).y))
		_build_thing(test, thing)
		var done := LowPoly.sphere(0.013, UiKit.MINT, 8, 5)
		done.name = "Sent"
		done.material_override = LowPoly.glow(UiKit.MINT, 0.9)
		LowPoly.put(thing, done, Vector3(0.0, 0.004, 0.075))
		done.visible = false
		_things[test] = thing
	_ring = LowPoly.torus(0.05, 0.062, UiKit.AMBER, 22, 5)
	_ring.name = "Ring"
	_ring.material_override = LowPoly.glow(UiKit.AMBER, 1.2)
	kit.add_child(_ring)
	_ring.visible = false


## One thing for each test, as it lies on a real trolley.
static func _build_thing(test: String, on: Node3D) -> void:
	var white := Color("#F7FAFA")
	var dark := Color("#24343A")
	match test:
		"ecg":
			# The machine, its paper coming out, and its bunch of leads.
			LowPoly.put(on, LowPoly.box(Vector3(0.27, 0.07, 0.2), white), Vector3(0, 0.035, 0))
			LowPoly.put(on, LowPoly.box(Vector3(0.11, 0.01, 0.07), dark), Vector3(-0.055, 0.073, -0.04))
			LowPoly.put(on, LowPoly.box(Vector3(0.1, 0.004, 0.17), Color("#FBE3DF")), Vector3(0.065, 0.074, 0.03), Vector3(0.05, 0, 0))
			for beat in 3:
				LowPoly.put(on, LowPoly.box(Vector3(0.008, 0.003, 0.05), dark), Vector3(0.03 + beat * 0.034, 0.079, 0.02 - 0.012 * (beat % 2)), Vector3(0.05, 0.25, 0))
			for lead in 5:
				LowPoly.put(on, LowPoly.cylinder(0.011, 0.011, 0.016, 8, [Color("#D94B3D"), Color("#F5C84B"), Color("#4FA968"), dark, Color("#4C7FD1")][lead]),
					Vector3(-0.11 + lead * 0.028, 0.008, 0.115))
		"sugar":
			LowPoly.put(on, LowPoly.box(Vector3(0.055, 0.018, 0.085), Color("#2F4C9A")), Vector3(0, 0.009, 0))
			LowPoly.put(on, LowPoly.box(Vector3(0.04, 0.003, 0.035), Color("#CFE8D8")), Vector3(0, 0.0195, -0.012))
			LowPoly.put(on, LowPoly.box(Vector3(0.012, 0.004, 0.035), white), Vector3(0, 0.012, 0.055))
		"urine":
			LowPoly.put(on, LowPoly.cylinder(0.028, 0.024, 0.055, 12, Color("#F3E3A0")), Vector3(0, 0.0275, 0))
			LowPoly.put(on, LowPoly.cylinder(0.031, 0.031, 0.014, 12, Color("#E9A93B")), Vector3(0, 0.062, 0))
		"gas":
			LowPoly.put(on, LowPoly.cylinder(0.009, 0.009, 0.075, 10, Color("#DCEFF5")), Vector3(0, 0.01, 0), Vector3(PI / 2, 0, 0.2))
			LowPoly.put(on, LowPoly.cylinder(0.0095, 0.0095, 0.026, 10, Color("#B3303A")), Vector3(0.002, 0.01, -0.02), Vector3(PI / 2, 0, 0.2))
			LowPoly.put(on, LowPoly.cylinder(0.006, 0.006, 0.035, 8, white), Vector3(-0.004, 0.01, 0.05), Vector3(PI / 2, 0, 0.2))
			LowPoly.put(on, LowPoly.cylinder(0.006, 0.006, 0.03, 8, Color("#4C7FD1")), Vector3(0.004, 0.01, -0.052), Vector3(PI / 2, 0, 0.2))
		"clot":
			LowPoly.put(on, LowPoly.box(Vector3(0.05, 0.02, 0.05), Color("#B98D5E")), Vector3(0, 0.01, 0))
			LowPoly.put(on, LowPoly.cylinder(0.012, 0.012, 0.085, 10, Color("#E4F1F4")), Vector3(0, 0.055, 0))
			LowPoly.put(on, LowPoly.cylinder(0.0125, 0.0125, 0.035, 10, Color("#8E1F2B")), Vector3(0, 0.033, 0))
		"rapid":
			for strip in 2:
				var at := Vector3(-0.022 + strip * 0.044, 0.005, 0)
				LowPoly.put(on, LowPoly.box(Vector3(0.032, 0.01, 0.08), white), at)
				LowPoly.put(on, LowPoly.box(Vector3(0.012, 0.002, 0.03), Color("#F2D9DC")), at + Vector3(0, 0.0055, -0.01))
				LowPoly.put(on, LowPoly.box(Vector3(0.012, 0.0025, 0.003), Color("#C0392B")), at + Vector3(0, 0.0058, -0.017))
		"bloods":
			LowPoly.put(on, LowPoly.box(Vector3(0.12, 0.035, 0.05), Color("#E2EEEC")), Vector3(0, 0.0175, 0))
			for tube in 3:
				var x := -0.038 + tube * 0.038
				LowPoly.put(on, LowPoly.cylinder(0.0105, 0.0105, 0.07, 10, Color("#8E1F2B")), Vector3(x, 0.05, 0))
				LowPoly.put(on, LowPoly.cylinder(0.0125, 0.0125, 0.022, 10, [Color("#7A4AA0"), Color("#E9B23B"), Color("#4C7FD1")][tube]), Vector3(x, 0.092, 0))
		"xray", "usg", "ct":
			# A form on a stand, with a picture of what comes back.
			var colour: Color = {"xray": Color("#17323C"), "usg": Color("#2A2F36"), "ct": Color("#3A4A8C")}[test]
			LowPoly.put(on, LowPoly.box(Vector3(0.1, 0.01, 0.06), RAIL), Vector3(0, 0.005, 0))
			var form := LowPoly.joint(on, "Form", Vector3(0, 0.012, -0.005), Vector3(-0.28, 0, 0))
			LowPoly.put(form, LowPoly.box(Vector3(0.125, 0.17, 0.005), white), Vector3(0, 0.085, 0))
			LowPoly.put(form, LowPoly.box(Vector3(0.1, 0.085, 0.003), colour), Vector3(0, 0.115, 0.004))
			match test:
				"xray":
					for side: float in [-1.0, 1.0]:
						LowPoly.put(form, LowPoly.box(Vector3(0.026, 0.055, 0.002), Color("#6FA3B5")), Vector3(side * 0.022, 0.115, 0.006))
					LowPoly.put(form, LowPoly.box(Vector3(0.007, 0.072, 0.002), Color("#DDEBF0")), Vector3(0, 0.115, 0.0065))
				"usg":
					LowPoly.put(form, LowPoly.cylinder(0.012, 0.042, 0.06, 3, Color("#9AA7AD")), Vector3(0, 0.113, 0.004), Vector3.ZERO, Vector3(1, 1, 0.08))
				"ct":
					LowPoly.put(form, LowPoly.cylinder(0.033, 0.033, 0.002, 14, Color("#E7ECF7")), Vector3(0, 0.115, 0.006), Vector3(PI / 2, 0, 0))
					LowPoly.put(form, LowPoly.cylinder(0.026, 0.026, 0.002, 12, Color("#8A94B8")), Vector3(0, 0.115, 0.0072), Vector3(PI / 2, 0, 0))
			var words := LabStation.label3d({"xray": "X-RAY", "usg": "SCAN", "ct": "CT"}[test], 26, dark, 0.00075)
			words.position = Vector3(0, 0.045, 0.0045)
			form.add_child(words)


## Where a test's thing is, in the bed's own places.
func item_point(test: String) -> Vector3:
	return kit.transform * ((_things[test] as Node3D).position + Vector3(0, TAG_OVER, 0))


## The ring round the thing in the middle of the view, or none ("").
func ring(test: String) -> void:
	_ring.visible = not test.is_empty()
	if test.is_empty():
		return
	var wide := 2.9 if test == "ecg" else 1.35 if test in ["xray", "usg", "ct"] else 1.3 if test == "bloods" else 1.0
	_ring.scale = Vector3(wide, 1.0, 0.85 * wide)
	_ring.position = (_things[test] as Node3D).position + Vector3(0, 0.003, 0)


## A small light by everything that has been sent for.
func show_sent(tests: Array) -> void:
	for test: String in _things:
		((_things[test] as Node3D).get_node("Sent") as Node3D).visible = test in tests


# --- The camp -------------------------------------------------------------------------

## Outdoors patients are seen under a canopy: four poles, a striped cloth
## and the hospital's name.
func _build_canopy() -> void:
	canopy = LowPoly.joint(self, "Canopy", Vector3.ZERO)
	var half := Vector2(1.95, 1.45)
	for x: float in [-half.x, half.x]:
		for z: float in [-half.y, half.y]:
			LowPoly.put(canopy, LowPoly.cylinder(0.022, 0.022, 2.3, 8, FRAME), Vector3(x, 1.15, z))
			LowPoly.put(canopy, LowPoly.cylinder(0.1, 0.12, 0.05, 10, WHEEL), Vector3(x, 0.025, z))
			LowPoly.put(canopy, LowPoly.shadow_blob(0.16), Vector3(x, 0.004, z))
	var cloth := SurfaceTool.new()
	var made := ArrayMesh.new()
	for colour in 2:
		cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
		cloth.set_smooth_group(-1)
		for stripe in 10:
			if stripe % 2 != colour:
				continue
			var from := lerpf(-half.x, half.x, stripe / 10.0)
			var to := lerpf(-half.x, half.x, (stripe + 1) / 10.0)
			for side: float in [-1.0, 1.0]:
				var a := Vector3(from, 2.75, 0)
				var b := Vector3(to, 2.75, 0)
				var c := Vector3(to, 2.3, side * half.y)
				var d := Vector3(from, 2.3, side * half.y)
				for corner: Vector3 in [a, b, c, a, c, d]:
					cloth.add_vertex(corner)
				# The edge hangs in a scallop.
				var e := Vector3((from + to) / 2.0, 2.12, side * (half.y + 0.02))
				for corner: Vector3 in [d, c, e]:
					cloth.add_vertex(corner)
		cloth.generate_normals()
		cloth.commit(made)
		made.surface_set_material(colour, LowPoly.material([Color("#F7FAFA"), Color("#2C8C90")][colour], 0.95, true))
	var roof := MeshInstance3D.new()
	roof.name = "Cloth"
	roof.mesh = made
	canopy.add_child(roof)
	for z: float in [-half.y, half.y]:
		LowPoly.put(canopy, LowPoly.cylinder(0.014, 0.014, half.x * 2.0, 6, FRAME), Vector3(0, 2.3, z), Vector3(0, 0, PI / 2))
	var banner := LowPoly.joint(canopy, "Banner", Vector3(0, 1.98, -half.y))
	LowPoly.put(banner, LowPoly.box(Vector3(2.6, 0.36, 0.01), Color("#127C80")), Vector3.ZERO)
	var words := LabStation.label3d(_banner, 40, Color.WHITE, 0.0036)
	words.position = Vector3(0, 0, 0.008)
	banner.add_child(words)
	canopy.visible = false

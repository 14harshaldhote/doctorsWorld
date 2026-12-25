class_name Props
extends RefCounted
## Small things people hold: a pager, a letter, a rolled certificate, a cup
## of coffee and a phone. Each is built to sit in a hand: the hand's fingers point
## along -Y and the palm faces +Z, so with the forearm held out in front the
## prop sits the right way up.

const ITEMS := ["pager", "letter", "certificate", "coffee", "phone", "bat", "baby", "box", "sweets", "file", "mango", "photo", "cup",
	"snack", "glass"]
## Carried in both arms against the chest, not in a hand. The "board" is only
## the way it is held: HeldBoard is the thing itself.
const IN_ARMS := ["baby", "box", "sweets", "board"]


static func make(item: String) -> Node3D:
	var prop := Node3D.new()
	match item:
		"pager":
			LowPoly.put(prop, LowPoly.box(Vector3(0.062, 0.088, 0.026), Color("#2B2F33"), "Pager"), Vector3(0, -0.02, 0.026))
			var screen := LowPoly.box(Vector3(0.044, 0.03, 0.004), Color("#8FE3A6"))
			screen.material_override = LowPoly.glow(Color("#8FE3A6"), 0.9)
			LowPoly.put(prop, screen, Vector3(0, -0.035, 0.04))
			LowPoly.put(prop, LowPoly.box(Vector3(0.016, 0.01, 0.006), Color("#F07C5A")), Vector3(0, 0.008, 0.04))
		"letter":
			LowPoly.put(prop, LowPoly.box(Vector3(0.21, 0.15, 0.004), Color("#FBFAF5"), "Letter"), Vector3(0, -0.07, 0.024))
			LowPoly.put(prop, LowPoly.box(Vector3(0.21, 0.026, 0.006), Color("#127C80")), Vector3(0, -0.13, 0.025))
			for row in 3:
				LowPoly.put(prop, LowPoly.box(Vector3(0.15, 0.008, 0.006), Color("#B7C3C6")),
					Vector3(-0.01, -0.095 + row * 0.024, 0.025))
		"certificate":
			LowPoly.put(prop, LowPoly.cylinder(0.024, 0.024, 0.3, 8, Color("#F3EBD6"), "Certificate"),
				Vector3(0, -0.01, 0.03), Vector3(0, 0, PI / 2))
			LowPoly.put(prop, LowPoly.torus(0.022, 0.03, Color("#B3263A"), 8, 4), Vector3(0, -0.01, 0.03),
				Vector3(0, 0, PI / 2))
		"coffee":
			var cup := Node3D.new()
			LowPoly.put(prop, cup, Vector3(0, -0.02, 0.018), Vector3(PI / 2, 0, 0))
			LowPoly.put(cup, LowPoly.cylinder(0.042, 0.034, 0.12, 8, Color("#F7F4EE"), "Coffee"), Vector3(0, 0.06, 0))
			LowPoly.put(cup, LowPoly.cylinder(0.043, 0.039, 0.045, 8, Color("#9A6A44")), Vector3(0, 0.055, 0))
			LowPoly.put(cup, LowPoly.cylinder(0.045, 0.045, 0.014, 8, Color("#E2DCD2")), Vector3(0, 0.124, 0))
		"phone":
			LowPoly.put(prop, LowPoly.box(Vector3(0.072, 0.148, 0.01), Color("#22262B"), "Phone"), Vector3(0, -0.06, 0.03))
			var glass := LowPoly.box(Vector3(0.062, 0.128, 0.003), Color("#7FD3E8"))
			glass.material_override = LowPoly.glow(Color("#7FD3E8"), 0.8)
			LowPoly.put(prop, glass, Vector3(0, -0.06, 0.036))
		"bat":
			# A tape-ball cricket bat: the handle in the hand, the blade below.
			LowPoly.put(prop, LowPoly.cylinder(0.017, 0.017, 0.24, 6, Color("#2B2F33"), "Bat"), Vector3(0, -0.04, 0.02))
			LowPoly.put(prop, LowPoly.box(Vector3(0.105, 0.56, 0.035), Color("#D8B57A")), Vector3(0, -0.44, 0.02))
			LowPoly.put(prop, LowPoly.box(Vector3(0.06, 0.5, 0.02), Color("#C49A5C")), Vector3(0, -0.45, 0.042))
		"baby":
			# A day old, wrapped to the chin, asleep.
			var bundle := Node3D.new()
			LowPoly.put(prop, bundle, Vector3.ZERO, Vector3(0, 0.12, 1.22))
			LowPoly.put(bundle, LowPoly.cylinder(0.075, 0.06, 0.34, 9, Color("#F6E7DA"), "Baby"), Vector3(0, -0.03, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.86))
			LowPoly.put(bundle, LowPoly.cylinder(0.079, 0.074, 0.05, 9, Color("#E9A7A0")), Vector3(0, -0.02, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.86))
			LowPoly.put(bundle, LowPoly.sphere(0.07, Color("#F6E7DA"), 9, 6), Vector3(0, 0.165, -0.014))
			LowPoly.put(bundle, LowPoly.sphere(0.058, Color("#A9714B"), 9, 6), Vector3(0, 0.17, 0.018))
			for side: float in [-0.021, 0.021]:
				LowPoly.put(bundle, LowPoly.box(Vector3(0.017, 0.004, 0.004), Color("#3A231A")), Vector3(side, 0.172, 0.073))
		"box":
			# A carton with a label, a strip of tape and a stamp.
			LowPoly.put(prop, LowPoly.box(Vector3(0.3, 0.17, 0.2), Color("#C9A77A"), "Box"), Vector3.ZERO)
			LowPoly.put(prop, LowPoly.box(Vector3(0.05, 0.172, 0.202), Color("#E8DDC4")), Vector3.ZERO)
			LowPoly.put(prop, LowPoly.box(Vector3(0.1, 0.07, 0.004), Color("#FBFAF5")), Vector3(-0.085, -0.01, 0.102))
			LowPoly.put(prop, LowPoly.cylinder(0.019, 0.019, 0.003, 10, Color("#E8762C")), Vector3(0.095, 0.01, 0.101), Vector3(PI / 2, 0, 0))
		"sweets":
			# A sweet shop's box, tied with a string. Pedas.
			LowPoly.put(prop, LowPoly.box(Vector3(0.3, 0.08, 0.21), Color("#E86F9A"), "Sweets"), Vector3(0, -0.02, 0))
			LowPoly.put(prop, LowPoly.box(Vector3(0.306, 0.034, 0.216), Color("#F5C24B")), Vector3(0, 0.024, 0))
			LowPoly.put(prop, LowPoly.box(Vector3(0.012, 0.088, 0.22), Color("#FFF4DC")), Vector3(0, -0.015, 0))
		"file":
			LowPoly.put(prop, LowPoly.box(Vector3(0.23, 0.31, 0.022), Color("#D8C39A"), "File"), Vector3(0, -0.08, 0.026))
			LowPoly.put(prop, LowPoly.box(Vector3(0.21, 0.29, 0.024), Color("#F4EEDF")), Vector3(0.006, -0.08, 0.026))
			LowPoly.put(prop, LowPoly.box(Vector3(0.234, 0.012, 0.03), Color("#A8322B")), Vector3(0, -0.06, 0.026))
			LowPoly.put(prop, LowPoly.box(Vector3(0.012, 0.314, 0.03), Color("#A8322B")), Vector3(0.02, -0.08, 0.026))
		"mango":
			LowPoly.put(prop, LowPoly.sphere(0.052, Color("#F2A72E"), 9, 7, false, "Mango"), Vector3(0, -0.035, 0.045), Vector3(0.3, 0, 0.35),
				Vector3(0.88, 1.22, 0.82))
			LowPoly.put(prop, LowPoly.sphere(0.03, Color("#E2643A"), 7, 5), Vector3(0.022, -0.005, 0.06), Vector3.ZERO, Vector3(0.9, 1.0, 0.9))
			LowPoly.put(prop, LowPoly.box(Vector3(0.008, 0.024, 0.008), Color("#5E4526")), Vector3(-0.02, 0.036, 0.042), Vector3(0, 0, 0.35))
		"photo":
			# A framed photograph: a yellow sari, laughing at whoever held the
			# camera.
			var frame := Node3D.new()
			LowPoly.put(prop, frame, Vector3(0, -0.02, 0.02), Vector3(PI / 2, 0, 0))
			LowPoly.put(frame, LowPoly.box(Vector3(0.2, 0.26, 0.016), Color("#7A5038"), "Photo"), Vector3(0, 0.13, 0))
			LowPoly.put(frame, LowPoly.box(Vector3(0.166, 0.226, 0.018), Color("#EFE6D2")), Vector3(0, 0.13, 0.001))
			LowPoly.put(frame, LowPoly.box(Vector3(0.1, 0.09, 0.019), Color("#F0BE3C")), Vector3(0, 0.075, 0.0015))
			LowPoly.put(frame, LowPoly.cylinder(0.034, 0.034, 0.003, 10, Color("#A9714B")), Vector3(0, 0.155, 0.012), Vector3(PI / 2, 0, 0))
			LowPoly.put(frame, LowPoly.box(Vector3(0.07, 0.024, 0.004), Color("#2A1A14")), Vector3(0, 0.186, 0.012))
		"cup":
			var steel := Node3D.new()
			LowPoly.put(prop, steel, Vector3(0, -0.02, 0.018), Vector3(PI / 2, 0, 0))
			LowPoly.put(steel, LowPoly.cylinder(0.042, 0.036, 0.1, 10, Color("#C3CBD0"), "Cup"), Vector3(0, 0.05, 0))
			LowPoly.put(steel, LowPoly.cylinder(0.044, 0.044, 0.008, 10, Color("#E9EEF0")), Vector3(0, 0.1, 0))
		"glass":
			# Chai, the small roadside kind.
			var tea := Node3D.new()
			LowPoly.put(prop, tea, Vector3(0, -0.02, 0.018), Vector3(PI / 2, 0, 0))
			LowPoly.put(tea, LowPoly.cylinder(0.034, 0.026, 0.09, 8, Color("#C98F5E"), "Glass"), Vector3(0, 0.045, 0))
			LowPoly.put(tea, LowPoly.cylinder(0.036, 0.035, 0.018, 8, Color("#E9F0F0")), Vector3(0, 0.096, 0))
		"snack":
			# Vada pav, in half a newspaper.
			LowPoly.put(prop, LowPoly.box(Vector3(0.11, 0.1, 0.02), Color("#E9E4D6"), "Snack"), Vector3(0, -0.07, 0.022))
			LowPoly.put(prop, LowPoly.sphere(0.055, Color("#D9913F"), 9, 6), Vector3(0, -0.03, 0.042), Vector3.ZERO, Vector3(1.0, 0.6, 0.72))
			LowPoly.put(prop, LowPoly.sphere(0.055, Color("#E6B26A"), 9, 6), Vector3(0, -0.062, 0.042), Vector3.ZERO, Vector3(1.0, 0.5, 0.72))
			LowPoly.put(prop, LowPoly.box(Vector3(0.09, 0.008, 0.05), Color("#4E8E3A")), Vector3(0, -0.045, 0.05))
		"board":
			pass  # HeldBoard follows the arms by itself.
		_:
			push_error("Unknown prop: %s" % item)
	return prop

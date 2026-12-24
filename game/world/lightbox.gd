class_name Lightbox
extends LabStation
## The X-ray viewer on the ward wall: a glowing panel with films clipped to
## it, and a stool. The film itself is drawn on screen by ScanView.

func _init() -> void:
	id = "scan"
	name = "Lightbox"
	spot = Vector3(0, 0, 0.85)
	trainer_spot = Vector3(0.8, 0, 0.6)
	close_from = Vector3(0.0, 1.55, 1.25)
	close_at = Vector3(0.0, 1.5, 0.0)
	close_fov = 40.0
	tag_point = Vector3(0, 2.2, 0.1)
	footprints = [Rect2(-0.5, -0.2, 1.0, 0.4)]


func _build() -> void:
	var box := LowPoly.joint(self, "Box", Vector3(0, 1.5, 0.04))
	LowPoly.put(box, LowPoly.box(Vector3(1.0, 0.7, 0.08), Color("#DDE4E4")), Vector3.ZERO)
	var glow := LowPoly.box(Vector3(0.9, 0.6, 0.01), Color("#F4FBFF"))
	glow.material_override = LowPoly.glow(Color("#F4FBFF"), 0.9)
	LowPoly.put(box, glow, Vector3(0, 0, 0.045))
	for index in 2:
		# Two films clipped to it, front and side, lit from behind.
		var at := Vector3(-0.21 + index * 0.42, 0, 0.052)
		LowPoly.put(box, LowPoly.box(Vector3(0.4, 0.5, 0.005), Color("#0B1214")), at)
		var film := MeshInstance3D.new()
		film.name = "Film%d" % index
		var sheet := QuadMesh.new()
		sheet.size = Vector2(0.39, 0.39)
		film.mesh = sheet
		film.material_override = _picture("front" if index == 0 else "side")
		LowPoly.put(box, film, at + Vector3(0, 0.03, 0.004))
		LowPoly.put(box, LowPoly.box(Vector3(0.05, 0.02, 0.014), STEEL_DARK), at + Vector3(0, 0.255, 0.004))
	var sign := label3d("X-RAY VIEWER", 30, TEAL, 0.0035)
	sign.position = Vector3(0, 1.95, 0.05)
	add_child(sign)
	var stool := LowPoly.joint(self, "Stool", Vector3(0.45, 0, 0.6))
	LowPoly.put(stool, LowPoly.cylinder(0.18, 0.18, 0.05, 10, Color("#1F8A8A")), Vector3(0, 0.6, 0))
	LowPoly.put(stool, LowPoly.cylinder(0.025, 0.025, 0.58, 6, STEEL_DARK), Vector3(0, 0.3, 0))
	LowPoly.put(stool, LowPoly.cylinder(0.2, 0.2, 0.03, 10, STEEL_DARK), Vector3(0, 0.02, 0))


static var _pictures := {}


static func _picture(which: String) -> StandardMaterial3D:
	if not _pictures.has(which):
		var made := StandardMaterial3D.new()
		made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		made.albedo_texture = XrayFilm.FILMS[which]
		_pictures[which] = made
	return _pictures[which]

class_name FloorPlan
extends MultiMeshInstance3D
## The squares drawn on the player's floor while a place for the bed is
## looked for (1.36.0): mint where the phone has seen clear floor, amber
## where it still has to look, coral where something stands or the ground
## drops. Drawn alone, on
## a layer of its own, so the player looks at their floor and not at a
## theatre that isn't there yet.

const LAYER := 20
const SQUARE := 0.2
const COLOURS := {RoomMap.FLOOR: UiKit.MINT, RoomMap.UNSEEN: UiKit.AMBER, RoomMap.THING: UiKit.CORAL,
	RoomMap.DROP: UiKit.CORAL}

var _places := PackedVector2Array()


func _init(rects: Array[Rect2]) -> void:
	name = "FloorPlan"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = 1 << (LAYER - 1)
	for rect in rects:
		var across := maxi(1, roundi(rect.size.x / SQUARE))
		var down := maxi(1, roundi(rect.size.y / SQUARE))
		for x in across:
			for y in down:
				_places.append(rect.position + Vector2((x + 0.5) / across, (y + 0.5) / down) * rect.size)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	var tile := QuadMesh.new()
	tile.size = Vector2.ONE * SQUARE * 0.82
	tile.orientation = PlaneMesh.FACE_Y
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.vertex_color_use_as_albedo = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(1, 1, 1, 0.62)
	tile.material = look
	multimesh.mesh = tile
	multimesh.instance_count = _places.size()
	for index in _places.size():
		multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, Vector3(_places[index].x, 0.004, _places[index].y)))
		multimesh.set_instance_color(index, UiKit.AMBER)


## Colours every square by what is known about the floor under it.
func show_floor(room: RoomMap, place: Transform2D) -> void:
	for index in _places.size():
		multimesh.set_instance_color(index, COLOURS[room.what(place * _places[index])])

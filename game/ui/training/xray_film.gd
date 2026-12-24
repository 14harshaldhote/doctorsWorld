class_name XrayFilm
extends Control
## A child's neck and chest X-ray, from the front and from the side (worked out
## by tools/make_xrays.py), with something round stuck in the gullet. From the
## front a button battery and a coin look alike until you zoom in on the edge
## (a battery shows a second ring, its "halo"); from the side a battery has a
## step at its edge where a coin is a thin flat line.

signal object_tapped

const FILM := Color("#0B1214")
const BONE := Color("#C9D3D6")
const METAL := Color("#F7FCFD")
const FILMS := {"front": preload("res://assets/xray/front.png"), "side": preload("res://assets/xray/side.png")}

## The object's radius, as part of the film, plain and zoomed in.
const PLAIN := 0.05
const ZOOMED := 0.3

## "battery", "coin" or "none".
var truth := "battery"
## "front" or "side".
var view := "front"
var zoomed := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func set_state(new_view: String, new_zoom: bool) -> void:
	if new_view != view or new_zoom != zoomed:
		view = new_view
		zoomed = new_zoom
		queue_redraw()


## Where the object is on the film, in this control's pixels.
func object_centre() -> Vector2:
	if zoomed:
		return size / 2.0
	return Vector2(size.x * (0.5 if view == "front" else 0.484), size.y * 0.34)


func object_radius() -> float:
	return minf(size.x, size.y) * (ZOOMED if zoomed else PLAIN)


func _gui_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
		if truth == "none" or press.position.distance_to(object_centre()) <= object_radius() * 1.8 + UiKit.px(16):
			object_tapped.emit()
			accept_event()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), FILM)
	var film: Texture2D = FILMS[view]
	if zoomed:
		# The same film, that much nearer.
		var part := PLAIN / ZOOMED
		var middle := Vector2(0.5 if view == "front" else 0.484, 0.34)
		var from := (middle - Vector2.ONE * part / 2.0) * film.get_size()
		draw_texture_rect_region(film, Rect2(Vector2.ZERO, size), Rect2(from, film.get_size() * part))
	else:
		draw_texture_rect(film, Rect2(Vector2.ZERO, size), false)
	if truth != "none":
		if view == "front":
			_draw_face_on()
		else:
			_draw_edge_on()
	# Film markings.
	var font := UiKit.heavy_font()
	draw_string(font, Vector2(UiKit.px(10), UiKit.px(18)), "R", HORIZONTAL_ALIGNMENT_LEFT, -1, int(UiKit.px(14)), BONE)
	var caption := "ZOOM" if zoomed else ("AP" if view == "front" else "LATERAL")
	draw_string(font, Vector2(0, size.y - UiKit.px(10)), caption, HORIZONTAL_ALIGNMENT_RIGHT, size.x - UiKit.px(10),
		int(UiKit.px(11)), Color(BONE, 0.7))


## Metal stops the rays: white, with the little blur every edge has on film.
func _disc(centre: Vector2, radius: float, colour: Color) -> void:
	var blur := maxf(UiKit.px(0.6), radius * 0.012)
	draw_circle(centre, radius + blur * 1.6, Color(colour, 0.22))
	draw_circle(centre, radius + blur * 0.7, Color(colour, 0.5))
	draw_circle(centre, radius, colour)


func _draw_face_on() -> void:
	var centre := object_centre()
	var radius := object_radius()
	_disc(centre, radius, METAL)
	if not zoomed:
		return
	if truth == "battery":
		# The halo: the rim of the can, a gap, and the smaller half inside it.
		_disc(centre, radius * 0.83, Color("#75868C"))
		_disc(centre, radius * 0.73, Color("#E3ECEF"))
	else:
		# A coin has its raised edge, and the ghost of a lion.
		draw_arc(centre, radius * 0.93, 0, TAU, 64, Color("#DCE5E8"), radius * 0.02, true)
		draw_circle(centre, radius * 0.4, Color("#EDF4F6"))


func _draw_edge_on() -> void:
	var centre := object_centre()
	var half := object_radius()
	if truth == "battery":
		# Edge on: thick, with a step where the two halves meet.
		_slab(centre + Vector2(-half * 0.1, 0), Vector2(half * 0.42, half))
		_slab(centre + Vector2(half * 0.4, 0), Vector2(half * 0.22, half * 0.72))
	else:
		_slab(centre, Vector2(half * 0.13, half))


## Something of metal seen from its edge: half is half its width and height.
func _slab(centre: Vector2, half: Vector2) -> void:
	var round_off := minf(half.x, half.y) * 0.45
	for step: Array in [[UiKit.px(1.2), 0.22], [UiKit.px(0.5), 0.5], [0.0, 1.0]]:
		var out := half + Vector2.ONE * float(step[0])
		draw_colored_polygon(PackedVector2Array([centre + Vector2(-out.x + round_off, -out.y), centre + Vector2(out.x - round_off, -out.y),
			centre + Vector2(out.x, -out.y + round_off), centre + Vector2(out.x, out.y - round_off), centre + Vector2(out.x - round_off, out.y),
			centre + Vector2(-out.x + round_off, out.y), centre + Vector2(-out.x, out.y - round_off), centre + Vector2(-out.x, -out.y + round_off)]),
			Color(METAL, float(step[1])))

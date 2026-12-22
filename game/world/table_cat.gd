class_name TableCat
extends Node3D
## The cat from records, somewhere round the model (1.34.0): one spot a day,
## from the day and the hospital, often one that can only be seen from
## behind or from close by. She sits, and her tail keeps its own time. Tap
## her to have found her for the day. Her coat is a little different every
## few weeks; nobody mentions it.

const COATS := [Color("#8D9095"), Color("#7C7976"), Color("#9A8E80"), Color("#868B8C")]
## Days between one coat and the next.
const COAT_DAYS := 17
const LEAVING := 0.5

var room := "ward"
var found := false
var _tail: Node3D
var _head: Node3D
var _time := 0.0
var _leaving := -1.0


## Today's cat for a doctor.
static func make(day: int, seed_value: int) -> TableCat:
	var cat := TableCat.new()
	cat.name = "Cat"
	var places: Array = []
	var spots: Dictionary = TableView.data()["cat"]["spots"]
	for id: String in spots:
		for spot: Dictionary in spots[id]:
			places.append([id, spot])
	# A step that shares nothing with the number of spots, so she uses them
	# all before she comes back to one.
	var chosen: Array = places[absi(seed_value + day * 5) % places.size()]
	cat.room = chosen[0]
	var at: Array = chosen[1]["at"]
	cat.position = (Vector3.ZERO if cat.room == "ward" else Ward.CASUALTY_AT) + Vector3(at[0], at[1], at[2])
	cat.rotation.y = deg_to_rad(float(chosen[1]["face"]))
	cat._build(COATS[(absi(seed_value) / 7 + day / COAT_DAYS) % COATS.size()])
	return cat


func _build(coat: Color) -> void:
	var dark := coat.darkened(0.22)
	LowPoly.put(self, LowPoly.sphere(0.2, coat, 7, 5), Vector3(0, 0.2, -0.04), Vector3.ZERO, Vector3(0.85, 1.05, 1.1))
	LowPoly.put(self, LowPoly.sphere(0.13, coat.lightened(0.18), 6, 4), Vector3(0, 0.22, 0.11), Vector3.ZERO, Vector3(0.8, 1.2, 0.7))
	for x: float in [-0.07, 0.07]:
		LowPoly.put(self, LowPoly.cylinder(0.03, 0.035, 0.2, 5, coat), Vector3(x, 0.1, 0.17))
	_head = LowPoly.joint(self, "Head", Vector3(0, 0.45, 0.13))
	LowPoly.put(_head, LowPoly.sphere(0.13, coat, 7, 5), Vector3.ZERO)
	LowPoly.put(_head, LowPoly.sphere(0.05, coat.lightened(0.3), 6, 4), Vector3(0, -0.04, 0.1))
	for x: float in [-1.0, 1.0]:
		LowPoly.put(_head, LowPoly.cylinder(0.0, 0.05, 0.1, 4, dark), Vector3(x * 0.075, 0.13, 0.0), Vector3(0, 0, -x * 0.2))
		var eye := LowPoly.sphere(0.022, Color("#D9E06A"), 5, 3)
		eye.material_override = LowPoly.glow(Color("#D9E06A"), 0.5)
		LowPoly.put(_head, eye, Vector3(x * 0.05, 0.02, 0.115))
	_tail = LowPoly.joint(self, "Tail", Vector3(0, 0.06, -0.24))
	LowPoly.put(_tail, LowPoly.cylinder(0.025, 0.035, 0.34, 5, dark), Vector3(0.1, 0.02, -0.08), Vector3(PI / 2, 0.8, 0))


func tick(delta: float) -> void:
	_time += delta
	_tail.rotation.y = sin(_time * 1.3) * 0.5 + sin(_time * 0.37) * 0.3
	# Now and then she looks round, at nothing.
	_head.rotation.y = 0.7 * sin(_time * 0.21) * smoothstep(0.55, 0.9, absf(sin(_time * 0.13)))
	if _leaving >= 0.0:
		_leaving += delta
		position.y += delta * 1.2
		scale = Vector3.ONE * maxf(0.01, 1.0 - _leaving / LEAVING)
		if _leaving >= LEAVING:
			_leaving = -1.0
			visible = false


## Where to tap her: the middle of the cat.
func middle() -> Vector3:
	return global_position + Vector3(0, 0.3, 0)


## Off she goes, for today.
func leave() -> void:
	found = true
	_leaving = 0.0

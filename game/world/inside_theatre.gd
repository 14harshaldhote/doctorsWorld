class_name InsideTheatre
extends Node3D
## Standing in the operating theatre (1.35.0): the same operation, played
## from the doctor's own eyes at life size. The patient is in front of
## them, the team stands round the table and looks back, and whatever the
## surgeon asks for has to be fetched from the trolley by hand.
##
## Who may pick up what goes by rank (Instruments.FROM_RANK). For a tool
## above their badge the doctor asks whoever leads, who says yes for the
## rest of the operation. From Surgeon up nobody fetches: they look, point,
## and the scrub nurse hands it over.
##
## The operation's screen (OperationView) owns this and passes on touches.
## The eyes are InsideView's, the hands GlovedHands', the words InsideBar's.

const DATA := "res://story/inside.json"
## Where the doctor stands (the table's foot is the origin, their side +z).
## The rest is InsidePlaces'.
const YOU := Vector3(0.2, 0, 0.84)
const WOUND := Vector3(0.18, OperatingTable.SKIN_Y, -0.01)
## Where the doctor looks first: over the wound, at whoever leads.
const FIRST_LOOK := Vector3(0.16, 1.12, -0.3)
## The monitor's arm is pulled up to clear the drape between it and them,
## and out towards them; its screen is a big one, to be read from the table.
const MONITOR_UP := 0.62
const MONITOR_OUT := Vector3(0.12, 0, 0.2)
const MONITOR_SIZE := 1.8
## How often its picture is drawn: a heart trace needs no more.
const MONITOR_EVERY := 1.0 / 20.0
## The wall behind the doctor, and how high the ceiling is.
const WALL_BEHIND := 3.62
const WALL_HIGH := 3.2
## How far an arm reaches to the tray, and how near the wound the doctor
## must stand to work on it (metres across the floor).
const REACH := 1.12
const AT_THE_TABLE := 1.15
## How far from the middle of the view a tool may be to be offered (a share
## of the screen's height), and a face to be looked at (radians).
const AIM := 0.2
const FACE := 0.13
## Seconds before the team says something about it, and between remarks.
const PATIENCE := {"wander": 4.0, "close": 1.6, "stare_monitor": 4.5, "stare_khan": 3.5, "stare_iyer": 3.5, "stare_tom": 3.5}
const QUIET := 18.0
const FAR_OFF := 2.6
const TOO_CLOSE := 0.36
## Fetching takes longer than tapping a ring: the scrub nurse waits this
## much longer, and what drains the patient eases while the doctor walks.
const FETCHING := 3.5
const EASED := 0.35
const NO_HURRY := 12.0
## Seconds of looking for clear floor before the game offers another way.
const NO_ROOM_AFTER := 14.0
## How long a line stays up once it has been said, when nothing hangs on it.
const LINGER := 4.0
## The floor that is the theatre's own, for whoever walks into it, and how
## long before the cat is mentioned again.
const IN_THE_THEATRE := Rect2(-1.6, -1.1, 3.2, 1.6)
const PET_EVERY := 90.0
const MOST_DROPPED := 4
## This many times somebody walks in within so many seconds, and it's the
## place that is wrong.
const BUSY := 3
const VISITS_WITHIN := 240.0
## How the phone is: a share of its battery, and how hot it says it is
## (0 fine, 1 warm, 2 hot, 3 about to stop).
const NEARLY_FLAT := 0.1
const HOT := 2
const FAR_TOO_HOT := 3
## Seconds in the open air before somebody has to say something about it.
const OUT_THERE := 7.0
## How often the team looks whether they stand in the furniture.
const SHUFFLE_EVERY := 1.5

static var _data := {}

var screen: OperationView
var view: InsideView
var bar: InsideBar
var trolley: InstrumentTrolley
var hands: GlovedHands
## True once whoever leads has said yes for this operation.
var allowed := false
## True while the doctor has to ask before taking the tool they want.
var asking := false

## What is being asked about the player's own room, or null.
var card: RoomCard
## Where the trolley and everybody stand now (InsidePlaces).
var places := {}
## True while something sharp is held down, because a real person is in the
## picture. The operation waits.
var sharps_down := false

var _lab: Node3D
var _was := {}
var _hidden: Array[Node3D] = []
var _runner: AvatarRig
var _monitor: VitalsMonitor
var _screen_port: SubViewport
var _walls: Node3D
var _monitor_arm: Node3D
var _monitor_in := 0.0
var _was_monitor := Transform3D.IDENTITY
var _turning := false
var _press_at := Vector2.ZERO
var _fetching := ""
var _offered := ""
var _wrong_left := 0.0
var _dwell := {}
var _since := QUIET
var _said_for := 0.0
var _last_hint := ""
var _shuffle_in := 0.0
var _pet_said := 0.0
var _solids: Node3D
var _dropped: Array[Node3D] = []
var _carried := ""
var _taken_at := Vector3.ZERO
var _rolled := false
var _slips := false
var _visits: Array[float] = []
var _phone_said := {}
var _out_there := 0.0


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _data


func _init(for_screen: OperationView) -> void:
	name = "InsideTheatre"
	screen = for_screen


func _table() -> OperatingTable:
	return screen.station() as OperatingTable


func _op() -> OperationTask:
	return screen.task as OperationTask


func _rank() -> int:
	return screen.profile.rank() if screen.profile != null else Rank.INTERN


func _camera() -> FitCamera:
	return screen.view_camera() as FitCamera


# --- In and out ----------------------------------------------------------------------

## Stands the doctor at the table, with the team and the trolley round them.
func open() -> void:
	_lab = screen.lab as Node3D
	_lab.add_child(self)
	position = _table().position
	rotation = _table().rotation
	var tray: Array = _op().procedure.get("tray", Instruments.ALL)
	places = InsidePlaces.LAYOUTS[0].duplicate()
	for who: String in InsidePlaces.SPOTS:
		places[who] = InsidePlaces.SPOTS[who][0]
	trolley = InstrumentTrolley.new(tray)
	trolley.position = places["trolley"]
	trolley.rotation.y = places["turn"]
	add_child(trolley)
	LowPoly.put(trolley, LowPoly.shadow_blob(0.8, Vector2(0.95, 0.55)), Vector3(0, 0.004, 0))
	_mark_seniors()
	hands = GlovedHands.new()
	add_child(hands)
	_runner = AvatarRig.new(_runner_look())
	_runner.name = "Runner"
	add_child(_runner)
	Theatre.dress_for_theatre(_runner, false)
	_stand(_runner, places["runner"], Vector3(0.2, 0, 0.3))
	_gather()
	_build_walls()
	_build_screen()
	StaticBatch.optimise(self)
	view = InsideView.new()
	view.fit = FloorFit.new(InsidePlaces.NEEDS, InsidePlaces.wishes())
	add_child(view)
	view.ground = _ground()
	view.changed.connect(_on_changed)
	bar = InsideBar.new()
	screen.add_child(bar)
	screen.move_child(bar, 0)
	bar.sign_pressed.connect(_on_sign)
	bar.take_pressed.connect(func() -> void: take(_offered))
	bar.move_pressed.connect(view.lift)
	bar.picture_pressed.connect(_only_a_picture)
	view.open(YOU + Vector3(0, 0, 0.12), FIRST_LOOK)
	if view.held:
		var where: Dictionary = data()["safety"]["where"]
		_ask(str(where["title"]), where["lines"], [["inside", where["inside"]], ["outside", where["outside"]]] + _ways_out(), 0.55)
	_op().fetching = FETCHING if _rank() < Rank.SURGEON else 1.0


## Outdoors the signs are bolder and the shadows darker, so that both can be
## seen in the sun.
func _sunlight(sun: bool) -> void:
	if bar.sunlit != sun:
		bar.sunlit = sun
		LowPoly.in_sunlight(sun)


## Everything back where the theatre had it.
func shut() -> void:
	if bar != null:
		_sunlight(false)
	if view != null:
		view.shut()
		var environment := _environment()
		if environment != null and _camera() != null:
			InsideView.let_go(_camera(), environment, _sky())
	for rig: AvatarRig in _was:
		if is_instance_valid(rig):
			rig.transform = _was[rig]["at"]
			rig.look_at_point(null)
			rig.mood = _was[rig]["mood"]
	_was.clear()
	_show_room(true)
	_hidden.clear()
	if is_instance_valid(_monitor_arm):
		_monitor_arm.transform = _was_monitor
	if _op() != null:
		_op().fetching = 1.0
		_op().ease = 1.0
	_put_away_card()
	if bar != null:
		bar.queue_free()
		bar = null
	if is_inside_tree():
		get_parent().remove_child(self)
	queue_free()


## What the usual shot leaves out so that it can see in, and a doctor who
## turns round would miss: the wall behind them and a ceiling with its
## lights. Only in the drawn theatre.
func _build_walls() -> void:
	_walls = LowPoly.joint(self, "Walls", Vector3.ZERO)
	var wall := TheatreSet.WALL
	var middle := InsideView.ROOM.get_center().x
	var wide := InsideView.ROOM.size.x + 2.4
	LowPoly.put(_walls, LowPoly.box(Vector3(wide, WALL_HIGH, 0.1), wall), Vector3(middle, WALL_HIGH / 2.0, WALL_BEHIND))
	LowPoly.put(_walls, LowPoly.box(Vector3(wide, 0.16, 0.14), TheatreSet.TEAL), Vector3(middle, 0.08, WALL_BEHIND))
	for row in 3:
		for column in 8:
			if (row + column) % 2 == 0:
				LowPoly.put(_walls, LowPoly.box(Vector3(0.9, 0.5, 0.01), wall.darkened(0.06)),
					Vector3(middle - 3.6 + column * 1.0, 0.6 + row * 0.55, WALL_BEHIND - 0.055))
	var deep := WALL_BEHIND + 4.0
	LowPoly.put(_walls, LowPoly.box(Vector3(wide, 0.08, deep), Color("#EEF3F2")), Vector3(middle, WALL_HIGH, WALL_BEHIND - deep / 2.0))
	for x: float in [-2.2, 0.2, 2.6]:
		for z: float in [-1.9, 1.7]:
			var panel := LowPoly.box(Vector3(1.1, 0.02, 0.5), Color("#FFFDF2"))
			panel.material_override = LowPoly.glow(Color("#FFFDF2"), 1.0)
			LowPoly.put(_walls, panel, Vector3(x, WALL_HIGH - 0.05, z))
	for mesh in _walls.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _on_changed() -> void:
	_walls.visible = view.drawn
	if not view.drawn and view.placed:
		_arrange()
	elif view.drawn:
		_put_everybody(InsidePlaces.LAYOUTS[0])
	# In the player's own room the theatre leaves its walls behind.
	_show_room(view.drawn)
	_last_hint = ""


# --- The player's own room --------------------------------------------------------------

func _ask(title: String, lines: Array, choices: Array, shade: float) -> void:
	_put_away_card()
	bar.say("")
	card = RoomCard.new(title, lines, choices, shade)
	screen.add_child(card)
	# The way out stays in reach over it, except for the long card at the
	# start, which has its own.
	var ways := screen.find_child("Ways", false, false) as Control
	screen.move_child(ways, -1)
	ways.visible = not view.held
	card.chosen.connect(_on_card)


## What the game says about where the player really is: in other words
## outdoors, where there is no sofa and no laundry. path: into "safety".
static func words(path: Array) -> Variant:
	for from: Dictionary in ([data()["safety"]["outside"], data()["safety"]] if RoomGuard.outside else [data()["safety"]]):
		var here: Variant = from
		for key: String in path:
			here = (here as Dictionary).get(key) if here is Dictionary else null
		if here != null:
			return here
	return null


## How to hold the phone, indoors or out.
static func hint_words(hint: String) -> String:
	var said: Variant = words(["hints", hint])
	return str(said if said != null else data()["hints"].get(hint, ""))


## For whoever would rather not walk about.
func _ways_out() -> Array:
	var safe: Dictionary = data()["safety"]
	return [["seated", safe["seated"]], ["drawn", safe["drawn"]]]


func _put_away_card() -> void:
	if card != null:
		card.hide()
		card.queue_free()
		card = null
		(screen.find_child("Ways", false, false) as Control).visible = not screen.result_open()


func _on_card(which: String) -> void:
	_put_away_card()
	match which:
		"inside", "outside":
			RoomGuard.outside = which == "outside"
			_ask(str(words(["title"])), words(["lines"]), [["clear", words(["clear"])]] + _ways_out(), 0.55)
		"clear":
			view.begin()
		"move":
			view.guard.carry_on()
			view.lift()
		"again":
			view.lift()
		"anyway":
			view.trust()
		"seated":
			view.sit()
		"drawn":
			view.use_drawn()
		"carry_on":
			view.guard.carry_on()
		"picture":
			_only_a_picture()
			view.guard.carry_on()


## Stops for a player who is about to walk into something: the theatre
## fades out of their way and says why. They carry on when they're ready.
func _mind_the_room() -> void:
	if view.looking() and card == null and not view.held and view.waited() > NO_ROOM_AFTER and view.measuring():
		no_room("tight" if view.crowded() else "uneven" if view.uneven() else "unseen")
		return
	if view.drawn or not view.placed:
		if card != null and card.button("carry_on") != null:
			_put_away_card()
		return
	var guard := view.guard
	if card == null and view.bumpy():
		no_room("uneven")
		return
	if guard.stopped.is_empty():
		if not guard.note.is_empty():
			bar.say(str(words(["notes", guard.note])), 2.5)
		return
	if card == null:
		if guard.stopped in ["fast", "close", "edge"]:
			# Steel in one hand and a phone in the other: something goes.
			drop_tool(guard.going() * 0.8)
		var safe: Dictionary = data()["safety"]
		var why: Array = words(["stops", guard.stopped])
		var choices := [["carry_on", safe["carry_on"]]]
		if guard.stopped == "busy":
			choices.append(["move", safe["move"]])
		if guard.stopped in ["visitor", "busy"]:
			choices.append(["picture", safe["picture"]])
		_ask(str(why[0]), [why[1]], choices, 0.0)
		Sfx.play(screen, "thud", -8.0)
	var go_on := card.button("carry_on")
	if go_on == null:
		return
	go_on.disabled = not guard.calm(view.link.pose, view.anchor) \
		or (guard.stopped in ["visitor", "busy"] and _visitor("person") != null) \
		or (guard.stopped == "hot" and view.link.heat >= FAR_TOO_HOT)


## There is no place for a table: why ("tight", "unseen" or "uneven"), and
## the other ways to go on.
func no_room(why: String) -> void:
	var said: Dictionary = words([why])
	_ask(str(said["title"]), said["lines"],
		[["again", said["again"]], ["seated", data()["safety"]["seated"]], ["anyway", said["anyway"]]], 0.55)


## The team's places round the table, and where they stood before.
func _gather() -> void:
	var op := _op()
	for part: String in ["lead", "scrub", "anaesthetist"]:
		var rig := _rig(op.role(part))
		if rig == null or not rig.visible:
			continue
		_was[rig] = {"at": rig.transform, "mood": rig.mood}
		_stand(rig, places[part], YOU if part != "scrub" else places["at"])
	for child in _lab.find_children("BackTable", "Node3D", true, false):
		_hidden.append(child as Node3D)
		(child as Node3D).visible = false


# --- Real people and animals ------------------------------------------------------------

## Whoever real stands in the theatre: "person" or "pet", or null.
func _visitor(kind: String) -> Variant:
	return view.people.within(view.floor_plan(), IN_THE_THEATRE, kind)


## Something sharp goes down while a real person is in the picture, the
## operation waits for somebody who walks into it, and a cat gets a word.
func _mind_the_people(delta: float) -> void:
	_pet_said -= delta
	for index in _visits.size():
		_visits[index] += delta
	if view.drawn or not view.placed or _op().finished or view.lost():
		sharps_down = false
		bar.picture.visible = false
		return
	var held := _op().in_hand if not _op().in_hand.is_empty() else _fetching
	var there := view.people.in_picture(view.link)
	var was := sharps_down
	sharps_down = there and held in Instruments.SHARP and card == null
	if sharps_down != was:
		bar.say(str(data()["safety"]["notes"]["sharps"]) if sharps_down else "")
	bar.picture.visible = there and card == null and view.people.may_be_a_picture(view.link)
	if view.guard.stopped.is_empty() and card == null and _visitor("person") != null:
		_visits = _visits.filter(func(ago: float) -> bool: return ago < VISITS_WITHIN)
		_visits.append(0.0)
		view.guard.stopped = "busy" if _visits.size() >= BUSY else "visitor"
	elif _pet_said <= 0.0 and card == null and not sharps_down:
		var pet: Variant = _visitor("pet")
		if pet != null:
			_pet_said = PET_EVERY
			bar.say(str(data()["safety"]["notes"][pet["kind"]]), 6.0)


## A phone that is nearly flat gets a word, a hot one a simpler picture,
## and one that is far too hot a rest. In the sun the word comes earlier.
func _mind_the_phone() -> void:
	if view.drawn or not view.placed or card != null or not view.guard.stopped.is_empty():
		return
	var link := view.link
	if link.heat >= FAR_TOO_HOT:
		view.guard.stopped = "hot"
		return
	if link.heat >= HOT:
		view.halve()
	for what: Array in [["hot", link.heat >= HOT], ["warm", link.heat == HOT - 1 and RoomGuard.outside],
			["battery", link.battery >= 0.0 and link.battery < NEARLY_FLAT]]:
		if what[1] and not _phone_said.has(what[0]) and bar.saying().is_empty():
			_phone_said[what[0]] = true
			bar.say(str(words(["notes", what[0]])), 6.0)


func _only_a_picture() -> void:
	view.people.only_pictures(view.link)
	bar.picture.visible = false


## Everybody finds a place on the player's own floor that is free.
func _arrange() -> void:
	_put_everybody(InsidePlaces.LAYOUTS[view.fit.wish])


func _put_everybody(layout: Dictionary) -> void:
	for part: String in layout:
		places[part] = layout[part]
	trolley.position = places["trolley"]
	trolley.rotation.y = places["turn"]
	var taken: Array[Vector3] = [places["scrub"], places["trolley"], YOU]
	for part: String in InsidePlaces.SPOTS:
		places[part] = InsidePlaces.SPOTS[part][0] if view.drawn \
			else InsidePlaces.spot_for(part, view.room, view.floor_plan(), taken)
		taken.append(places[part])
	for part: String in ["lead", "scrub", "anaesthetist", "runner"]:
		var rig := _runner if part == "runner" else _rig(_op().role(part))
		if rig != null and (part == "runner" or _was.has(rig)):
			_stand(rig, places[part], YOU if part != "scrub" else places["at"])
	view.ground = _ground()


## Somebody who turns out to stand in the player's sofa steps out of it.
func _mind_the_furniture(delta: float) -> void:
	if view.drawn or not view.placed:
		return
	_shuffle_in -= delta
	if _shuffle_in <= 0.0:
		_shuffle_in = SHUFFLE_EVERY
		for part: String in InsidePlaces.SPOTS:
			if InsidePlaces.trouble(places[part], view.room, view.floor_plan()) < 1.2:
				continue
			var taken: Array[Vector3] = [places["trolley"], view.feet()]
			for other: String in ["lead", "scrub", "anaesthetist", "runner"]:
				if other != part:
					taken.append(places[other])
			places[part] = InsidePlaces.spot_for(part, view.room, view.floor_plan(), taken)
	for part: String in InsidePlaces.SPOTS:
		var rig := _runner if part == "runner" else _rig(_op().role(part))
		if rig == null or (part != "runner" and not _was.has(rig)):
			continue
		var to: Vector3 = places[part] if rig == _runner else transform * (places[part] as Vector3)
		var left := Vector2(to.x - rig.position.x, to.z - rig.position.z)
		rig.moving = move_toward(rig.moving, 1.0 if left.length() > 0.05 else 0.0, delta * 5.0)
		if left.length() > 0.02:
			var step := left.limit_length(delta * 0.8)
			rig.position += Vector3(step.x, 0, step.y)


func _stand(rig: AvatarRig, at: Vector3, facing: Vector3) -> void:
	var there := at if rig.get_parent() == self else transform * at
	var towards := facing if rig.get_parent() == self else transform * facing
	rig.position = there
	rig.moving = 0.0
	rig.sitting = false
	rig.rotation.y = atan2(towards.x - there.x, towards.z - there.z)


func _rig(who: String) -> AvatarRig:
	if who.is_empty() or not _lab.has_method("rig_for"):
		return null
	return _lab.call("rig_for", who)


## A theatre nurse who fetches what nobody else will. The mask stays on.
static func _runner_look() -> AvatarConfig:
	var look := AvatarConfig.new()
	look.skin = 5
	look.face = 0
	look.hair_style = 8
	look.hair_colour = 0
	look.scrubs = 2
	look.coat = false
	look.stethoscope = false
	look.height = 1
	return look


## Where the doctor may walk: round the table, the trolley, the machines and
## the people.
func _ground() -> WalkArea:
	var ground := WalkArea.new(InsideView.ROOM, 0.2, 0.2)
	ground.add_blocker(Rect2(-1.05, -0.32, 2.1, 0.64))
	ground.add_blocker(InsidePlaces._round(places["trolley"], places["turn"], InsidePlaces.TROLLEY).grow(-0.02))
	ground.add_blocker(Rect2(-1.68, -0.85, 0.75, 0.6))
	ground.add_blocker(Rect2(-1.1, 0.4, 0.1, 0.1))
	for part: String in ["lead", "scrub", "anaesthetist", "runner"]:
		var at := places[part] as Vector3
		ground.add_blocker(Rect2(at.x - 0.16, at.z - 0.16, 0.32, 0.32))
	return ground


## The heart monitor's own screen, on the machine behind the patient's head.
func _build_screen() -> void:
	var monitor := _table().find_child("Monitor", true, false) as Node3D
	if monitor == null:
		return
	_was_monitor = monitor.transform
	_monitor_arm = monitor
	monitor.position += MONITOR_OUT + Vector3(0, MONITOR_UP, 0)
	var seen_from := YOU + Vector3(0, InsideView.EYES, 0) - transform.affine_inverse() * monitor.global_position
	monitor.global_basis = global_basis * Basis.looking_at(-seen_from.normalized()) * Basis.from_scale(Vector3.ONE * MONITOR_SIZE)
	var pole := LowPoly.cylinder(0.022, 0.022, MONITOR_UP, 6, Color("#7C8B90"))
	var foot := transform.affine_inverse() * (monitor.get_parent() as Node3D).global_position
	LowPoly.put(self, pole, foot + Vector3(0, 1.6 + MONITOR_UP / 2.0, 0))
	var top := foot + Vector3(0, 1.6 + MONITOR_UP, 0)
	var way := transform.affine_inverse() * monitor.global_position - top
	var bracket := LowPoly.put(self, LowPoly.cylinder(0.018, 0.018, way.length(), 6, Color("#7C8B90")), top + way / 2.0)
	bracket.basis = Basis(Quaternion(Vector3.UP, way.normalized()))
	_screen_port = SubViewport.new()
	_screen_port.size = Vector2i(UiKit.px(OperationView.MONITOR_SIZE.x), UiKit.px(OperationView.MONITOR_SIZE.y))
	_screen_port.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_screen_port)
	_monitor = VitalsMonitor.new()
	_monitor.theme = UiKit.theme()
	_monitor.size = Vector2(_screen_port.size)
	_screen_port.add_child(_monitor)
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	var plane := QuadMesh.new()
	plane.size = Vector2(0.44, 0.44 * OperationView.MONITOR_SIZE.y / OperationView.MONITOR_SIZE.x)
	glass.mesh = plane
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_texture = _screen_port.get_texture()
	glass.material_override = lit
	add_child(glass)
	glass.global_transform = monitor.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0445))


## Hides the lab's rooms so only the table and the team stand on the
## player's floor, or brings them back.
func _show_room(there: bool) -> void:
	if there:
		for node in _hidden:
			if is_instance_valid(node) and node.name != "BackTable":
				node.visible = true
		if view == null or not view.on:
			for node in _hidden:
				if is_instance_valid(node):
					node.visible = true
		return
	for child in _lab.get_children():
		var node := child as Node3D
		if node == null or node == self or node == _table() or _was.has(node) or node is Light3D or node is Camera3D \
				or not node.visible:
			continue
		_hidden.append(node)
		node.visible = false


func _environment() -> Environment:
	var world := _lab.get_node_or_null("WorldEnvironment") as WorldEnvironment
	return world.environment if world != null else null


func _sky() -> Color:
	return _lab.get("_sky") if "_sky" in _lab else Theatre.SKY


# --- Rank ------------------------------------------------------------------------------

## True when the doctor may pick this up: their rank says so, or whoever
## leads has.
func may_take(tool: String) -> bool:
	return allowed or Instruments.may_take(tool, _rank())


## A small red card on every tool above the doctor's badge.
func _mark_seniors() -> void:
	for index in trolley.laid.size():
		var tool: String = trolley.laid[index]
		if Instruments.may_take(tool, _rank()):
			continue
		var card := Node3D.new()
		card.name = "Card" + tool.to_pascal_case()
		card.add_to_group("senior_cards")
		trolley.add_child(card)
		card.position = Vector3(-InstrumentTrolley.SLOT * 3.5 + index * InstrumentTrolley.SLOT, InstrumentTrolley.TRAY_HEIGHT + 0.004, 0.225)
		card.rotation.x = -0.6
		LowPoly.put(card, LowPoly.box(Vector3(0.12, 0.034, 0.004), Color("#C8452E")), Vector3.ZERO)
		var words := LabStation.label3d(str(data()["tags"]["senior"]), 26, Color.WHITE, 0.00066)
		words.position = Vector3(0, 0, 0.004)
		card.add_child(words)


## Asks whoever leads for the tray. They say yes, in their own way.
func ask() -> void:
	if allowed:
		return
	allowed = true
	asking = false
	for card in get_tree().get_nodes_in_group("senior_cards") if is_inside_tree() else []:
		if is_ancestor_of(card):
			(card as Node3D).visible = false
	var lead := _op().role("lead")
	var line := _next("nod", lead)
	if line.is_empty():
		var plain: Array = data()["lines"]["nod_any"]
		line = str(plain[_op().calls % plain.size()])
	_remark(lead, line)
	var rig := _rig(lead)
	if rig != null:
		rig.set_head_gesture("nod")


# --- Taking a tool -----------------------------------------------------------------------

## True when the doctor's arm reaches the tool from where they stand.
func reaches(tool: String) -> bool:
	if _rank() >= Rank.SURGEON:
		return true
	var there := trolley.instrument_point(tool)
	var here := view.feet()
	return Vector2(there.x - here.x, there.z - here.z).length() <= REACH


## Picks a tool up off the tray, if it's within reach and within rank.
func take(tool: String) -> void:
	var op := _op()
	if tool.is_empty() or op.phase != "call" or op.finished or not _fetching.is_empty():
		return
	if not reaches(tool):
		_remark(op.role("scrub"), _next("far", op.role("scrub")))
		_on_sign("trolley")
		return
	if not may_take(tool):
		asking = true
		_remark(op.role("scrub"), _next("badge", op.role("scrub")))
		return
	_fetching = tool
	Sfx.play(screen, "tap", -8.0)


## What the doctor holds slips out of their hand and falls, on this floor or
## the player's own. The scrub nurse has another.
func drop_tool(push: Vector2) -> void:
	var tool := _op().in_hand
	if tool.is_empty() or _op().finished or hands.fumbling():
		return
	_build_solids()
	var body := DroppedTool.new(tool)
	add_child(body)
	body.transform = hands.tool_place()
	var along := push if view.drawn else push.rotated(view.facing)
	body.linear_velocity = Vector3(along.x, 0.5, along.y).limit_length(2.5)
	body.angular_velocity = Vector3(4.0, 2.5, -3.0)
	hands.fumble()
	_dropped.append(body)
	if _dropped.size() > MOST_DROPPED:
		(_dropped.pop_front() as Node3D).queue_free()
	var line := _next("dropped", _op().role("scrub"))
	if line.is_empty():
		bar.say(hint_words("dropped"), 4.0)
	else:
		_remark(_op().role("scrub"), line)


## The floor, the table, the trolley and whatever the phone has seen in the
## room, for things to fall on. Built when something falls.
func _build_solids() -> void:
	if _solids != null:
		_solids.queue_free()
	_solids = Node3D.new()
	_solids.name = "Solids"
	add_child(_solids)
	PhysicsWorld.floor_slab(_solids, 0.0, Rect2(-8, -8, 16, 16))
	PhysicsWorld.box(_solids, Vector3(0, 0.45, 0), Vector3(2.0, 0.9, 0.6), "Table")
	var tray := PhysicsWorld.box(_solids, (places["trolley"] as Vector3) + Vector3(0, 0.45, 0), Vector3(1.32, 0.9, 0.62), "Tray")
	tray.rotation.y = places["turn"]
	if view.drawn:
		PhysicsWorld.walls(_solids, 0.0, InsideView.ROOM)
		return
	var plan := view.floor_plan()
	for run in view.room.rows_near(Vector2(view.anchor.x, view.anchor.z), 3.2):
		var middle := plan.affine_inverse() * run.get_center()
		var solid := PhysicsWorld.box(_solids, Vector3(middle.x, 0.5, middle.y), Vector3(run.size.x, 1.0, run.size.y), "Real")
		solid.rotation.y = -view.facing


## Tired hands drop things, once in an operation at most, on the way back
## from the trolley.
func _mind_the_grip() -> void:
	var op := _op()
	if op.in_hand == _carried:
		if _slips and op.phase == "act" and not at_the_table() and _far_enough():
			_slips = false
			drop_tool(Vector2.ZERO)
		return
	_carried = op.in_hand
	_taken_at = view.feet()
	if not _carried.is_empty() and not _rolled and op.tremor >= Spills.TIRED_FROM:
		_rolled = true
		_slips = hash("grip|%d|%s" % [screen.profile.day if screen.profile != null else 0, _carried]) % 100 < 100.0 * Spills.chance(op.tremor)


func _far_enough() -> bool:
	var here := view.feet()
	return Vector2(here.x - _taken_at.x, here.z - _taken_at.z).length() > 0.25


## The hand has reached the tray (or the scrub nurse's has reached you).
func _tick_fetch(delta: float) -> void:
	_wrong_left = maxf(0.0, _wrong_left - delta)
	if _fetching.is_empty():
		return
	if _op().phase != "call":
		_fetching = ""
		return
	if _rank() < Rank.SURGEON and not hands.there():
		return
	var tool := _fetching
	_fetching = ""
	var wanted := _op().wanted
	var helped := _op().helps_now(tool)
	screen.call_for(tool)
	if tool != wanted and not helped:
		_offered = tool
		_wrong_left = 1.2


## The line from a list this doctor hasn't heard, if it is this person's to
## say, or "".
func _next(list: String, who: String) -> String:
	for entry: Dictionary in data()["lines"][list]:
		var text := str(entry["text"])
		if str(entry["say"]) == who and (screen.profile == null or not screen.profile.said.has(PlayerProfile.said_key("", text))):
			return text
	return ""


func _remark(who: String, line: String) -> void:
	if line.is_empty():
		return
	if screen.profile != null:
		screen.profile.note_said("", line)
	_op().remark(who, line)
	_since = 0.0


# --- Touches ------------------------------------------------------------------------------

## True while the floor is being looked for or was lost, or the player has been stopped
## or asked something about their room: the operation waits.
func waits() -> bool:
	return view != null and (view.looking() or view.lost() or card != null or not view.guard.stopped.is_empty() or sharps_down)


## True when the doctor stands where they can work on the wound.
func at_the_table() -> bool:
	var here := view.feet()
	return Vector2(WOUND.x - here.x, WOUND.z - here.z).length() <= AT_THE_TABLE


## True for a point on the skin, near enough to touch, while there is work
## to do there. The operation gets those touches; the rest turn the head.
func on_the_skin(point: Vector2) -> bool:
	return not hands.fumbling() and at_the_table() and _op().phase in ["act", "search"] and _table().skin_point(_camera(), point) != null


func _middle_tool() -> String:
	return str(trolley.laid[trolley.laid.size() / 2])


## True when a place in the theatre is on the screen, clear of its edges.
func in_view(place: Vector3) -> bool:
	var camera := _camera()
	var there := transform * place
	return not camera.is_position_behind(there) and Rect2(Vector2.ZERO, screen.size).grow(-UiKit.px(24)).has_point(camera.unproject_position(there))


## True for a touch on a real person, which does nothing to anybody.
func _on_somebody(point: Vector2) -> bool:
	if view.drawn or not view.placed or card != null or not view.people.on_person(view.link, point / screen.size):
		return false
	if not sharps_down:
		bar.say(str(data()["safety"]["notes"]["person"]), 5.0)
	return true


## Each of these is true when the touch was the theatre's, not the wound's.
func press(point: Vector2) -> bool:
	_press_at = point
	if _on_somebody(point):
		_turning = true
		return true
	_turning = not on_the_skin(point)
	return _turning


func drag(by: Vector2) -> bool:
	if _turning and not waits():
		view.turn(by, screen.size)
	return _turning


func tap(point: Vector2) -> bool:
	if _on_somebody(point):
		return true
	if waits():
		if card == null and view.put_down():
			Sfx.play(screen, "thud", -10.0)
		return true
	if on_the_skin(point):
		return false
	var points := {}
	for tool: String in trolley.laid:
		points[tool] = transform * trolley.instrument_point(tool)
	var tool := LabStation.nearest_on_screen(_camera(), point, points, UiKit.px(30))
	if not tool.is_empty() and _op().phase == "call":
		take(tool)
		return true
	var lead := _rig(_op().role("lead"))
	if lead != null and asking and not _camera().is_position_behind(lead.face_point()) \
			and _camera().unproject_position(lead.face_point()).distance_to(point) < UiKit.px(60):
		ask()
	return true


## A sign walks the doctor there, or only turns their head when they are
## there already.
func _on_sign(which: String) -> void:
	match which:
		"trolley":
			if reaches(_middle_tool()):
				view.face(trolley.instrument_point(_middle_tool()))
			else:
				_walk_to(places["at"], trolley.instrument_point(_middle_tool()))
		"table":
			if at_the_table():
				view.face(WOUND)
			else:
				_walk_to(YOU, WOUND)
		"ask":
			ask()


## The doctor goes there by themselves, except across the player's own
## floor: there the table stays where it is, and the legs are the player's.
func _walk_to(at: Vector3, look: Vector3) -> void:
	if view.drawn:
		view.go_to(at, look)
	else:
		bar.say(str(data()["hints"]["walk"]), 3.0)


# --- Every frame -----------------------------------------------------------------------------

func tick(delta: float) -> void:
	view.walk(bar.pad.push + _keys(), delta)
	view.tick(delta)
	bar.tick(delta)
	_mind_the_room()
	_mind_the_people(delta)
	_mind_the_phone()
	_mind_the_furniture(delta)
	_say_hint()
	var op := _op()
	if waits():
		bar.speak("", "", 0, Vector2.ZERO, [], delta)
		if sharps_down:
			_tick_hands(delta)
		return
	# Nobody hurries across a real floor: there the clocks wait for them.
	op.ease = 1.0 if at_the_table() or op.finished else (EASED if view.drawn else 0.0)
	if _rank() < Rank.SURGEON:
		op.fetching = FETCHING if view.drawn else NO_HURRY
	_tick_fetch(delta)
	_mind_the_grip()
	_look_about()
	_tick_hands(delta)
	if _monitor != null:
		_monitor.set_vitals(op.vitals)
		_monitor.status = op.condition()
		_monitor.status_colour = VitalsMonitor.RIGHT if op.condition() == "STABLE" else VitalsMonitor.ALARM
		_monitor.tick(delta)
		_monitor_in -= delta
		if _monitor_in <= 0.0:
			_monitor_in = MONITOR_EVERY
			_screen_port.render_target_update_mode = SubViewport.UPDATE_ONCE
	_sense(delta)


## Drawn last, once the camera is behind the eyes: what hangs on places in
## the view.
func after_camera(delta: float) -> void:
	var op := _op()
	var open := not waits() and view.blend >= 1.0 and not screen.result_open() and not op.finished
	bar.visible = not screen.result_open()
	bar.pad.visible = view.drawn and open
	_sunlight(RoomGuard.outside and not view.drawn)
	bar.move.visible = not view.drawn and view.placed and open
	var clear := screen.taken()
	if bar.pad.visible:
		clear.append(bar.pad.get_global_rect())
	if bar.move.visible:
		clear.append(bar.move.get_global_rect())
	if not bar.saying().is_empty():
		clear.append((bar.get_node("Column/Hint") as Control).get_global_rect())
	_offer(open, clear)
	var tags: Dictionary = data()["tags"]
	var calling := open and op.phase == "call"
	var tray := trolley.instrument_point(_middle_tool())
	var fetch := calling and not asking and (not reaches(_middle_tool()) or not in_view(tray))
	bar.point("trolley", str(tags["trolley" if op.role("scrub") == "tom" else "trolley_other"]) if fetch else "", _camera(),
		transform * ((places["trolley"] as Vector3) + Vector3(0, 1.05, 0)), clear)
	var back := open and op.phase in ["act", "search"] and (not at_the_table() or not in_view(WOUND))
	bar.point("table", str(tags["table"]) if back else "", _camera(), transform * (WOUND + Vector3(0, 0.12, 0)), clear)
	var lead := _rig(op.role("lead"))
	bar.point("ask", str(tags["ask"]) % op.lead_name() if calling and asking else "", _camera(),
		lead.face_point() + Vector3(0, 0.32, 0) if lead != null else transform * ((places["lead"] as Vector3) + Vector3(0, 1.8, 0)), clear)
	for which: String in ["trolley", "table", "ask", "take"]:
		var button := bar.button(which)
		if button.visible:
			clear.append(button.get_global_rect())
	_speak(open, clear, delta)


## What was said last, beside whoever said it, for as long as it matters.
func _speak(open: bool, clear: Array[Rect2], delta: float) -> void:
	var line := screen.spoken_line()
	var full := str(line["text"])
	_said_for = _said_for + delta if bool(line["done"]) else 0.0
	var matters := _op().phase in ["call", "timeout", "decide", "count"]
	if not open or full.is_empty() or (_said_for > LINGER and not matters):
		bar.speak("", "", 0, Vector2.ZERO, clear, delta)
		return
	var rig := _rig(str(line["who"]))
	var camera := _camera()
	var at := Vector2(screen.size.x / 2.0, screen.size.y)
	if rig != null and rig.visible:
		var chest := rig.face_point() - Vector3(0, 0.36, 0)
		if camera.is_position_behind(chest):
			var side := camera.global_transform.basis.x.dot(chest - camera.global_position)
			at = Vector2(screen.size.x if side >= 0.0 else 0.0, screen.size.y * 0.4)
		else:
			at = camera.unproject_position(chest)
	bar.speak(str(line["name"]), full, int(line["letters"]), at, clear, delta)


## The tool in the middle of the view gets its name, and a ring.
func _offer(open: bool, clear: Array[Rect2]) -> void:
	var op := _op()
	if _wrong_left > 0.0:
		trolley.ring(_offered, UiKit.CORAL)
		bar.offer("", _camera(), Vector3.ZERO, clear)
		return
	_offered = ""
	if open and op.phase == "call" and _fetching.is_empty():
		var points := {}
		for tool: String in trolley.laid:
			if reaches(tool):
				points[tool] = transform * trolley.instrument_point(tool)
		_offered = LabStation.nearest_on_screen(_camera(), screen.size / 2.0, points, screen.size.y * AIM)
	trolley.ring(_offered)
	if _offered.is_empty():
		bar.offer("", _camera(), Vector3.ZERO, clear)
		return
	bar.offer(str(data()["tags"]["take"]) % Instruments.name_of(_offered), _camera(),
		transform * trolley.instrument_point(_offered), clear)


func _tick_hands(delta: float) -> void:
	var op := _op()
	for tool: String in trolley.laid:
		trolley.show_item(tool, tool != op.in_hand)
	hands.take(op.in_hand)
	hands.lower = sharps_down
	var work: Variant = null
	if at_the_table() and view.placed and not op.finished and op.phase in ["act", "beat", "search"] and view.blend >= 1.0:
		work = _table().working_tip()
	var tray: Variant = null
	if not _fetching.is_empty() and _rank() < Rank.SURGEON:
		tray = trolley.instrument_point(_fetching)
	hands.visible = view.placed and view.blend >= 0.6 and not op.finished
	hands.follow(view.eyes(), view.steps, view.walking, work, tray, delta)


## Everybody looks at the work, at whoever comes near, or at whoever talks.
func _look_about() -> void:
	var op := _op()
	var here := transform * view.eyes().origin
	var wound := transform * WOUND
	var talking := _rig(op.speaker)
	for who: String in [op.role("lead"), op.role("scrub"), op.role("anaesthetist"), "runner"]:
		var rig := _runner if who == "runner" else _rig(who)
		if rig == null or not is_instance_valid(rig) or not rig.visible:
			continue
		var near := rig.global_position.distance_to(Vector3(here.x, rig.global_position.y, here.z)) < 1.6
		var at := wound
		if rig == talking and not bool(screen.spoken_line()["done"]):
			at = here
		elif op.phase in ["timeout", "decide", "count", "call"]:
			at = here if near or rig != _runner else wound
		elif not at_the_table():
			at = here
		rig.look_at_point(at)


func _keys() -> Vector2:
	if screen.result_open() or waits():
		return Vector2.ZERO
	var push := Vector2.ZERO
	for entry: Array in [[KEY_W, Vector2.UP], [KEY_UP, Vector2.UP], [KEY_S, Vector2.DOWN], [KEY_DOWN, Vector2.DOWN],
			[KEY_A, Vector2.LEFT], [KEY_LEFT, Vector2.LEFT], [KEY_D, Vector2.RIGHT], [KEY_RIGHT, Vector2.RIGHT]]:
		if Input.is_physical_key_pressed(entry[0]):
			push += entry[1]
	return push.limit_length(1.0)


func _say_hint() -> void:
	if view.held or card != null:
		return
	if not view.reason.is_empty():
		bar.say(hint_words(view.reason), 6.0)
		view.reason = ""
		_last_hint = "drawn"
		return
	var hint := view.hint()
	if hint == _last_hint:
		return
	var was := _last_hint
	_last_hint = hint
	if hint == "placed" and was == "lost":
		bar.say("")
	elif hint == "drawn" and OS.get_name() == "macOS":
		bar.say(hint_words("drawn_keys"), 7.0)
	elif hint.begins_with("drawn") and view.seated:
		bar.say(str(data()["safety"]["seated_hint"]), 7.0)
	elif hint in ["placed", "drawn"]:
		bar.say(hint_words(hint), 7.0)
	else:
		bar.say(hint_words(hint))


# --- The team notices --------------------------------------------------------------------------

## Wandering off, staring, or a nose in the wound: somebody says so, once
## each, when nobody is saying anything that matters.
func _sense(delta: float) -> void:
	_since += delta
	var op := _op()
	if RoomGuard.outside and not view.drawn and _out_there >= 0.0:
		_out_there += delta
		if _out_there > OUT_THERE and _since > OUT_THERE and op.active_complication.is_empty() and bool(screen.spoken_line()["done"]):
			_out_there = -1.0
			for part: String in ["anaesthetist", "scrub", "lead"]:
				var line := _next("outside", op.role(part))
				if not line.is_empty():
					_remark(op.role(part), line)
					return
	var doing := _doing() if op.phase == "act" and not op.holding and not op.tracing and op.pull.is_empty() else ""
	for key: String in PATIENCE:
		_dwell[key] = float(_dwell.get(key, 0.0)) + delta if key == doing else 0.0
	if doing.is_empty() or float(_dwell[doing]) < float(PATIENCE[doing]) or _since < QUIET or not bool(screen.spoken_line()["done"]) \
			or not op.active_complication.is_empty():
		return
	_dwell[doing] = 0.0
	var who := str((data()["lines"][doing] as Array)[0]["say"])
	if who in [op.role("lead"), op.role("scrub"), op.role("anaesthetist")]:
		_remark(who, _next(doing, who))


## What the doctor is up to that the team would mention, or "".
func _doing() -> String:
	var eyes := view.eyes()
	var here := view.feet()
	if Vector2(here.x, here.z).length() > FAR_OFF:
		return "wander"
	if eyes.origin.distance_to(WOUND) < TOO_CLOSE:
		return "close"
	if not at_the_table():
		return ""
	var ahead := -eyes.basis.z
	for who: String in [_op().role("lead"), _op().role("scrub"), _op().role("anaesthetist")]:
		var rig := _rig(who)
		if rig == null or not PATIENCE.has("stare_" + who):
			continue
		var face := transform.affine_inverse() * rig.face_point()
		if ahead.angle_to(face - eyes.origin) < FACE:
			return "stare_" + who
	var glass := get_node_or_null("Glass") as Node3D
	if glass != null and ahead.angle_to(glass.position - eyes.origin) < FACE:
		return "stare_monitor"
	return ""

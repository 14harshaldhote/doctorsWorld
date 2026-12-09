class_name CricketGame
extends MiniGame
## Car-park cricket (physics part 2): the screen for a CricketMatch played
## in the CarPark. The whole screen is the pitch: touch as the ball reaches
## you and flick where you want it to go (up the screen is straight back
## past the bowler); a long, quick flick lofts it. On a Mac, Space swings,
## the arrow keys aim and Up lofts. A small card at the top left keeps the
## score, and a strip at the bottom left says what just happened, so the
## middle of the screen (the bowler, the ball, you) stays clear.
##
## The match moves only through tick() (the evening calls it); auto_step()
## plays it at a skill for the tests and the screenshot tool.

## How far a flick has to go, as a share of the screen's height, for
## everything you've got.
const FULL_FLICK := 0.15
## Shorter than this (pixels) is a pat back down the pitch.
const PAT := 10.0
const PAT_POWER := 0.08
## The bot's shots: along the ground, and lofted when it needs a lot.
const DRIVE := 0.6
const LOFT := 0.82

var innings: CricketMatch
var car_park: CarPark
var profile: PlayerProfile
var pad: Control
## The strip at the bottom left with the latest call.
var ticker: PanelContainer
var _call: Label
var _balls: Label
var _down := false
var _down_at := Vector2.ZERO
var _seen := 0
var _contact := false
var _plans := {}
var _was := ""


func _init(with_match: CricketMatch = null, park: CarPark = null, for_profile: PlayerProfile = null) -> void:
	innings = with_match if with_match != null else CricketMatch.new()
	car_park = park
	profile = for_profile if for_profile != null else PlayerProfile.new()
	against = innings.bowler
	title = str(CricketNights.lines().get("row_title", "Car-park cricket"))
	how = str(CricketNights.lines().get("how", ""))


func build() -> void:
	pad = Control.new()
	pad.name = "Pitch"
	pad.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.fill(pad)
	add_child(pad)
	move_child(pad, 0)
	pad.gui_input.connect(_on_pad)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ticker = UiKit.panel(Color(8 / 255.0, 22 / 255.0, 27 / 255.0, 0.88), 14, Vector2(14, 10))
	ticker.name = "Ticker"
	ticker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ticker)
	_call = UiKit.label(CricketNights.intro(profile, innings.bowler, innings.target), 14, UiKit.TEXT, UiKit.body_font())
	_call.name = "Call"
	_call.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ticker.add_child(_call)
	_balls = UiKit.label("", 13, UiKit.TEXT_SOFT, UiKit.heavy_font())
	_balls.name = "Balls"
	content.add_child(_balls)
	_refresh()
	if car_park != null:
		car_park.start(innings, car_park.rigs)


## The card sits small at the top left, the ticker at the bottom left, out
## of the way of the pitch.
func _layout() -> void:
	var view := get_viewport_rect().size if is_inside_tree() else size
	var wide := minf(UiKit.px(290) * GameSettings.current.text_scale(), view.x * 0.36)
	card.anchor_left = 0.0
	card.anchor_right = 0.0
	card.anchor_top = 0.0
	card.anchor_bottom = 0.0
	card.offset_left = UiKit.px(14)
	card.offset_right = UiKit.px(14) + wide
	card.offset_top = UiKit.px(14)
	card.offset_bottom = UiKit.px(14)
	UiKit.keep_off_edges(card)
	if ticker != null:
		ticker.anchor_left = 0.0
		ticker.anchor_right = 0.0
		ticker.anchor_top = 1.0
		ticker.anchor_bottom = 1.0
		ticker.offset_left = UiKit.px(14)
		ticker.offset_right = UiKit.px(14) + minf(UiKit.px(330) * GameSettings.current.text_scale(), view.x * 0.32)
		ticker.offset_top = -UiKit.px(14)
		ticker.offset_bottom = -UiKit.px(14)
		ticker.grow_vertical = Control.GROW_DIRECTION_BEGIN
		UiKit.keep_off_edges(ticker)


## The camera's place, from the car park ({} when there's no car park).
func camera_shot() -> Dictionary:
	return car_park.camera_shot() if car_park != null else {}


func tick(delta: float) -> void:
	super(delta)
	if car_park != null:
		car_park.show_match(delta)


func play(delta: float) -> void:
	innings.tick(delta)
	if not _contact and innings.contact.has("timing"):
		_contact = true
		if car_park != null:
			car_park.on_contact()
	if innings.state == "runup" and _was != "runup":
		_contact = false
		if car_park != null:
			car_park.ready_for_ball()
	if innings.last_call in ["dropped", "misfield", "edge"] and _call.get_meta("mid", "") != innings.last_call + str(_seen):
		_call.set_meta("mid", innings.last_call + str(_seen))
		_call.text = CricketNights.call_out(innings.last_call, _seen, innings.bowler, _fumbler())
	_was = innings.state
	if innings.history.size() > _seen:
		_seen = innings.history.size()
		var what: Dictionary = innings.history[_seen - 1]
		var kind := "trial" if bool(what.get("trial", false)) and str(what["kind"]) != "wide" else str(what["kind"])
		_call.text = CricketNights.call_out(kind, _seen, innings.bowler, str(what.get("by", "")))
		if not bool(what.get("trial", false)):
			if bool(what["out"]):
				moment.emit("bad")
			elif int(what["runs"]) >= 4:
				moment.emit("great")
			elif int(what["runs"]) > 0 and kind != "wide":
				moment.emit("good")
		_refresh()
		if _how_label != null:
			_how_label.visible = false
	if innings.is_over() and not is_over():
		var won := innings.result == "won"
		var text := "Won! %d off %d." % [innings.runs, innings.balls] if won \
			else "Lost. %d of %d needed." % [innings.runs, innings.target]
		end("won" if won else "lost", text)


func _fumbler() -> String:
	for fielder: Dictionary in innings.fielders:
		if bool(fielder["fumbled"]):
			return str(fielder["id"])
	return ""


func _refresh() -> void:
	set_score(innings.score_line())
	var marks: Array[String] = []
	for what: Dictionary in innings.history:
		if bool(what.get("trial", false)):
			continue
		if bool(what.get("extra", false)):
			marks.append("wd")
		elif bool(what["out"]):
			marks.append("W")
		elif int(what["runs"]) == 0:
			marks.append("0")
		else:
			marks.append(str(what["runs"]))
	for index in range(innings.balls, CricketMatch.BALLS):
		marks.append("·")
	_balls.text = "  ".join(marks)


## Sitting it out: the over's over, and the ward boys win.
func give_up() -> void:
	innings.state = "over"
	innings.result = "lost"
	end("lost", "You walked off. The ward boys are calling it a win. Technically, they're right.")


# --- Touch and keys -------------------------------------------------------------------

func _on_pad(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press != null and press.button_index == MOUSE_BUTTON_LEFT:
		if press.pressed:
			if is_over():
				hurry()
				return
			_down = true
			_down_at = press.position
			if innings.can_swing():
				innings.swing(0.0, PAT_POWER)
		else:
			_aim_from(press.position)
			_down = false
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _down:
		_aim_from(motion.position)


## A flick so far: up the screen is straight, right is your off side.
func _aim_from(point: Vector2) -> void:
	var flick := point - _down_at
	if flick.length() < PAT:
		innings.aim(0.0, PAT_POWER)
		return
	var full := maxf(1.0, get_viewport_rect().size.y * FULL_FLICK)
	innings.aim(atan2(flick.x, -flick.y), clampf(flick.length() / full, 0.0, 1.0))


## Keys on a Mac: Space to swing, arrows to aim, Up for a lofted shot.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_over():
		return
	if event.is_action_pressed("push") and innings.can_swing():
		var angle := (Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")) * 0.8
		innings.swing(angle, LOFT if Input.is_action_pressed("loft") else DRIVE)
		get_viewport().set_input_as_handled()


# --- Playing by itself ---------------------------------------------------------------

func auto_step(skill: float) -> void:
	if is_over():
		hurry()
		return
	if not innings.can_swing() or innings.ideal < 0.0:
		return
	var index := innings.history.size()
	if not _plans.has(index):
		_plans[index] = plan(innings, skill, index)
	var shot: Dictionary = _plans[index]
	if shot.is_empty():
		return
	if innings.since_release() >= float(shot["at"]):
		innings.swing(float(shot["angle"]), float(shot["power"]))


## The bot's shot for this ball: when to swing ({} to leave it), where and
## how hard. A skill of 1 times it perfectly; less, and it's off by up to a
## sixth of a second. It drives into the widest gap, and lofts it straight
## when it needs more than two a ball.
static func plan(on: CricketMatch, skill: float, index: int) -> Dictionary:
	if not on.hittable():
		return {}
	var rng := SeededRandom.new(absi(index * 7907 + int(skill * 1000.0) * 13 + on.target) % 1000003 + 3)
	var off := (1.0 - clampf(skill, 0.0, 1.0)) * rng.range_float(-0.16, 0.16)
	var at := on.ideal - CricketMatch.SWING + off
	var left := maxi(1, on.balls_left())
	var loft := float(on.needed()) / float(left) > 2.5 and not on.trial
	var angle := best_gap(on, -0.35, 0.35) if loft else best_gap(on, -1.1, 1.1)
	return {"at": at, "angle": angle, "power": LOFT if loft else DRIVE}


## The angle (see CricketMatch.swing_angle) between from and to that passes
## furthest from every fielder, keeping off the ambulance.
static func best_gap(on: CricketMatch, from: float, to: float) -> float:
	var best := 0.0
	var best_room := -INF
	var angle := from
	while angle <= to + 0.0001:
		var room := INF
		var way := Vector2(sin(angle), -cos(angle))
		for fielder: Dictionary in on.fielders:
			var at: Vector3 = fielder["home"] if on.state == "runup" else fielder["at"]
			var flat := Vector2(at.x, at.z)
			var along := flat.dot(way)
			if along < 0.0:
				continue
			room = minf(room, absf(way.cross(flat)) - along * 0.12)
		if angle > 0.4 and angle < 0.68:
			room -= 3.0
		if room > best_room:
			best_room = room
			best = angle
		angle += 0.05
	return best

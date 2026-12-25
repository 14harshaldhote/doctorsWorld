class_name Autoplay
extends RefCounted
## Plays the game by itself, for the tests, the screenshots and the checks:
## jumps to a moment of a day, reads talks through, walks from place to
## place and plays the tasks with an AutoPlayer. It lives here and not in
## game/, so nothing of it is in the app people get.

const STEP := 1.0 / 30.0


## A reply picker that takes the first offered reply whose tone is in
## tones (in that order of preference), else the first reply.
static func pick_tones(tones: Array) -> Callable:
	return func(offered: Array) -> int:
		for tone: String in tones:
			for index in offered.size():
				if str((offered[index] as Dictionary).get("tone", "")) == tone:
					return index
		return 0


# --- Jumping ahead ---------------------------------------------------------------

## In a Ward: jumps to the start of a beat (by id) on today's list. The
## conversations before it are skipped. In a Theatre: "consent" (at the bed),
## "scrub" (at the sink) or "operation" (the table, task open). flags are set
## first (rohit_allergy_known, rohit_delayed...).
static func skip_to(room: Node, moment: String, flags: Array = [], scrub: int = 90) -> void:
	if room is Theatre:
		_skip_theatre(room as Theatre, moment, flags, scrub)
	else:
		_skip_ward(room as Ward, moment, flags)


static func _skip_ward(ward: Ward, beat_id: String, flags: Array) -> void:
	ward._intro_in = -1.0
	ward._clear_in = -1.0
	ward.overlay.fade("clear", 0.01)
	ward.overlay.tick(10.0)
	if ward.story.is_playing():
		ward.story.skip()
	for flag: String in flags:
		ward.profile.set_flag(flag)
	ward._day_card_in = -1.0
	ward._stage_day()
	for index in ward.beats.size():
		var beat: Dictionary = ward.beats[index]
		if str(beat.get("id", "")) == beat_id:
			ward.beat_index = index - 1
			break
		if ward._beat_open(beat):
			ward.done_beats.append(str(beat.get("id", "")))
			ward._stage_beat(beat)
			ward._pass_card_time(beat)
			ward._after_talk(str(beat.get("after", beat.get("talk", ""))))
			ward._apply_puts(beat.get("put_back", []))
			ward._apply_puts(beat.get("put_end", []))
	ward._next_beat()
	ward.settle_camera()


static func _skip_theatre(theatre: Theatre, moment: String, flags: Array, scrub: int) -> void:
	theatre._intro_in = -1.0
	theatre._clear_in = -1.0
	theatre.overlay.fade("clear", 0.01)
	if theatre.story.is_playing():
		theatre.story.skip()
	for flag: String in flags:
		theatre.profile.set_flag(flag)
	theatre.profile.set_flag("theatre_morning")
	match moment:
		"consent":
			theatre.stage = "consent"
			theatre._back_to_walking()
		"scrub":
			theatre._after_consent()
			theatre._place("iyer", Theatre.THEATRE_DOOR + Vector3(0.8, 0, 0.2), Theatre.SINK)
		"operation":
			theatre.profile.set_flag("rohit_consent")
			theatre.scrub_score = scrub
			(theatre.people["tom"]["rig"] as AvatarRig).visible = true
			theatre._enter_theatre()
			theatre.story.skip()
	theatre.settle_camera()


# --- Talks -------------------------------------------------------------------------

## Plays the conversation on show to its end. how: which reply to take each
## time, or a picker (given the offered replies, returns an index).
static func talk_through(room: Node, how: Variant = 0, seconds: float = 180.0) -> void:
	for frame in int(seconds / STEP):
		var gathering: bool = room is SkillsLab and not (room as SkillsLab)._gather.is_empty()
		if not room.story.is_playing() and not gathering and room._intro_in <= 0.0:
			return
		if not _answer(room, how) and room.story.is_playing() and not room.story.is_busy():
			room.talk_ui.tap()
		room.update(STEP)


## Picks a reply when one is asked for. True when it did.
static func _answer(room: Node, how: Variant) -> bool:
	if not room.talk_ui.is_choosing():
		return false
	var picker := how as Callable if how is Callable else Callable()
	room.story.choose(int(picker.call(room.story.runner.offered())) if picker.is_valid() else int(how) if how is int else 0)
	return true


# --- Playing on --------------------------------------------------------------------

## Plays on until a condition holds. True when it does.
## - Ward and Theatre: talks with how (see talk_through), walks to each place
##   and plays the tasks with hand (an AutoPlayer).
## - Evening: how is the number of the reply, hand how well games are played
##   (0 to 1). Menu choices are the caller's (choose()).
## - Opening: how is the number of the reply (a negative one leaves the
##   letter open), hand the seconds it may take.
static func until(room: Node, condition: Callable, how: Variant = null, hand: Variant = null, seconds: float = 0.0) -> bool:
	if room is Evening:
		return _evening(room as Evening, condition, int(how) if how != null else 0, float(hand) if hand != null else 0.7,
			seconds if seconds > 0.0 else 300.0)
	if room is Opening:
		return _opening(room as Opening, condition, int(how) if how != null else 0, float(hand) if hand != null else 240.0)
	var bot := hand as AutoPlayer if hand != null else AutoPlayer.new()
	if seconds <= 0.0:
		seconds = 900.0 if room is Ward else 600.0
	for frame in int(seconds / STEP):
		if bool(condition.call()):
			return true
		if room is Ward and (room as Ward).eyes != null:
			look((room as Ward).eyes, frame % 3)
		elif room.story.is_playing():
			if not _answer(room, how) and not room.story.is_busy():
				room.talk_ui.tap()
		elif room.view != null:
			if room.view.result_open():
				room.view.done_pressed.emit()
			else:
				bot.step(room.view, STEP)
		elif room is Ward:
			_get_on(room as Ward)
		elif room.mode == "walk" and not (room as Theatre)._places_open().is_empty():
			(room as Theatre).go_to((room as Theatre)._places_open()[0])
		room.update(STEP)
	return bool(condition.call())


## A scene through the doctor's own eyes (OwnEyes), one frame of it: the walk
## is walked and its questions answered, the mirror gets a feeling and keeps
## it, each after a moment to be looked at.
static func look(scene: OwnEyes, pick: int = 0) -> void:
	if scene.closing or scene.over:
		return
	if scene is MirrorMoment:
		var mirror := scene as MirrorMoment
		if mirror.clock() < 1.0:
			return
		if mirror.trying.is_empty():
			mirror.try_on(str(Heart.order()[pick % Heart.order().size()]))
		elif mirror.clock() > 2.0:
			mirror.keep()
	elif scene is EyesWalk:
		var walk := scene as EyesWalk
		if not walk.choices.is_empty():
			if walk.offered > 0.8:
				walk.press(0, Vector2.ZERO, false)
				walk.choose(pick % walk.choices.size())
		elif not walk.held():
			walk.press(0, walk.walk_button.get_global_rect().get_center(), true)


## A walk that is a screen by itself (the gate), to its end or for so long.
static func walk_on(screen: WalkScreen, seconds: float = 240.0) -> bool:
	for frame in int(seconds / STEP):
		if screen.walk.over:
			return true
		look(screen.walk, frame % 3)
		screen.walk.tick(STEP)
	return screen.walk.over


## What a ward waits for between its talks and its tasks.
static func _get_on(ward: Ward) -> void:
	if ward.family != null:
		if ward.family.telling.is_empty():
			ward.family.choose(str(Fates.TELLINGS[0]))
		else:
			ward.family.done_button.pressed.emit()
	elif ward.feelings != null and ward.feelings.card != null:
		var card := ward.feelings.card
		var options: Array = card.entry.get("choices", [])
		if card.choice.is_empty() and not options.is_empty():
			card.choose(str((options[0] as Dictionary).get("id", "")))
		else:
			card.done_button.pressed.emit()
	elif ward.mode == "patient":
		ward._on_panel("done" if ward.panel != null and ward.panel.done_button.visible else "close", "")
	elif ward.mode == "walk" and ward.place == "casualty":
		ward.leave_casualty()
	elif ward.mode == "walk" and not ward._go_place().is_empty():
		ward.go_to(ward._go_place())


static func _evening(evening: Evening, condition: Callable, reply: int, skill: float, seconds: float) -> bool:
	var elapsed := 0.0
	var reading := evening.ui.auto_advance
	evening.ui.auto_advance = 0.0
	while elapsed < seconds:
		if evening.eyes != null:
			# The mirror after a talk, over the evening's menu.
			look(evening.eyes, reply)
			evening.update(STEP)
			elapsed += STEP
			continue
		if bool(condition.call()):
			evening.ui.auto_advance = reading
			return true
		if evening.phase == "done":
			break
		if evening.ui.is_choosing():
			evening.story.choose(clampi(reply, 0, evening.ui.choice_buttons().size() - 1))
		elif evening.game != null:
			game_step(evening.game, skill)
		elif evening.phase == "card":
			evening.overlay.skip_end_card()
		evening.update(STEP)
		elapsed += STEP
	evening.ui.auto_advance = reading
	return bool(condition.call())


static func _opening(opening: Opening, condition: Callable, reply: int, seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < seconds:
		if bool(condition.call()):
			return true
		if opening._done:
			return false
		if opening.ui.is_choosing():
			opening.story.choose(maxi(reply, 0))
		elif opening.overlay.letter_open() and reply >= 0:
			opening.overlay.close_letter()
		opening.update(STEP)
		elapsed += STEP
	return bool(condition.call())


# --- The training wing -----------------------------------------------------------------

## Walks to a station and through its introduction until the task is open.
static func go_to_task(lab: SkillsLab, id: String, seconds: float = 60.0) -> bool:
	lab.start_station(id)
	for frame in int(seconds / STEP):
		if lab.view != null:
			lab.settle_camera()
			return true
		if not _answer(lab, 0) and lab.story.is_playing() and not lab.story.is_busy():
			lab.talk_ui.tap()
		lab.update(STEP)
	return lab.view != null


## Plays the open task with an AutoPlayer until stop() says so (or it ends
## and the score card is up). True when stop() was met.
static func play_task(lab: SkillsLab, stop: Callable = Callable(), seconds: float = 120.0, with_bot: AutoPlayer = null) -> bool:
	var bot := with_bot if with_bot != null else AutoPlayer.new()
	for frame in int(seconds / STEP):
		if lab.view == null:
			return false
		if stop.is_valid() and bool(stop.call()):
			return true
		if not stop.is_valid() and lab.view.result_open():
			return true
		bot.step(lab.view, STEP)
		lab.update(STEP)
	return false


# --- Party games ---------------------------------------------------------------------

## Plays a move of a party game as well as skill (0 to 1). Time still passes
## only through the game's tick().
static func game_step(game: MiniGame, skill: float) -> void:
	skill = clampf(skill, 0.0, 1.0)
	if game is DanceGame:
		_dance(game, skill)
	elif game is AntakshariGame:
		_sing(game, skill)
	elif game is SpeechGame:
		_speak(game, skill)
	elif game is CarromGame:
		_strike(game, skill)
	elif game is CricketGame:
		_bat(game, skill)


## The dice a game's stand-in player rolls, the same ones every time.
static func _dice(game: MiniGame, seed_number: int) -> SeededRandom:
	if not game.has_meta(&"dice"):
		game.set_meta(&"dice", SeededRandom.new(seed_number))
	return game.get_meta(&"dice")


static func _dance(game: DanceGame, skill: float) -> void:
	if game.is_over():
		return
	for note: Dictionary in game.notes:
		if not str(note["judged"]).is_empty():
			continue
		# A good player taps on the beat; a worse one a little late.
		if game.time - float(note["t"]) >= (1.0 - skill) * 0.14 - 0.01:
			game.tap()
		return


static func _sing(game: AntakshariGame, skill: float) -> void:
	if game.state != "choose" or game.time_left > game.seconds - 0.4:
		return
	var right := -1
	var wrong := -1
	for index in game.options.size():
		var song_title := AntakshariGame.title_of(game.options[index])
		if AntakshariGame.first_letter(song_title) == game.letter and song_title not in game.sung:
			right = index
		elif wrong < 0:
			wrong = index
	game.pick(right if _dice(game, 99).chance(skill) or wrong < 0 else wrong)


static func _speak(game: SpeechGame, skill: float) -> void:
	match game.state:
		"choose":
			var options: Array = game.rounds[game.line_index]
			var best := 0
			for index in options.size():
				if int((options[index] as Dictionary).get("points", 0)) > int((options[best] as Dictionary).get("points", 0)):
					best = index
			game.pick(best if _dice(game, 77).chance(skill) else (best + 1) % options.size())
		"react":
			if game._left < SpeechGame.REACT - 0.5:
				game.next_line()


static func _strike(game: CarromGame, skill: float) -> void:
	if game.state != "aim" or game.is_over():
		return
	var shot := game.best_shot(CarromGame.LINE, -1.0, (1.0 - skill) * 0.16)
	game.striker["p"] = Vector2(float(shot["x"]), CarromGame.LINE)
	game._clear_line()
	game.shoot(shot["dir"], float(shot["power"]))


static func _bat(game: CricketGame, skill: float) -> void:
	if game.is_over():
		game.hurry()
		return
	var innings := game.innings
	if not innings.can_swing() or innings.ideal < 0.0:
		return
	var index := innings.history.size()
	if not game.has_meta(&"shots"):
		game.set_meta(&"shots", {})
	var shots: Dictionary = game.get_meta(&"shots")
	if not shots.has(index):
		shots[index] = cricket_shot(innings, skill, index)
	var shot: Dictionary = shots[index]
	if not shot.is_empty() and innings.since_release() >= float(shot["at"]):
		innings.swing(float(shot["angle"]), float(shot["power"]))


## The shot for this ball: when to swing ({} to leave it), where and how
## hard. A skill of 1 times it perfectly; less, and it's off by up to a
## sixth of a second. It drives into the widest gap, and lofts it straight
## when it needs more than two a ball.
static func cricket_shot(on: CricketMatch, skill: float, index: int) -> Dictionary:
	if not on.hittable():
		return {}
	var rng := SeededRandom.new(absi(index * 7907 + int(skill * 1000.0) * 13 + on.target) % 1000003 + 3)
	var off := (1.0 - clampf(skill, 0.0, 1.0)) * rng.range_float(-0.16, 0.16)
	var at := on.ideal - CricketMatch.SWING + off
	var left := maxi(1, on.balls_left())
	var loft := float(on.needed()) / float(left) > 2.5 and not on.trial
	var angle := cricket_gap(on, -0.35, 0.35) if loft else cricket_gap(on, -1.1, 1.1)
	return {"at": at, "angle": angle, "power": CricketGame.LOFT if loft else CricketGame.DRIVE}


## The angle (see CricketMatch.swing_angle) between from and to that passes
## furthest from every fielder, keeping off the ambulance.
static func cricket_gap(on: CricketMatch, from: float, to: float) -> float:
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

class_name WardFeelings
extends RefCounted
## Ward 4's side of the director and the staff's lives (stage 26): it
## shows what the director decides and lets the colleagues come and ask.
##
##   moments    the emotional ones, on a MomentCard once the doctor is free
##              (a patient's only in casualty, where they are)
##   silliness  a toast and a voice in the middle of a serious scene, if the
##              doctor is there to see it (the goat walks across casualty)
##   breathers  a toast and a voice anywhere (the radio plays a song)
##   colleagues on a day one of them wants to ask (Lives), they walk up to
##              the doctor standing on the ward and the conversation plays;
##              then they go back to what they were doing. Mum does the same
##              when nobody has called home for days (Life, stage 27)
##   songs      the night nurses' song late on a night shift, the canteen's
##              jingle at lunchtime every few days, with the words on screen
##
## None of it runs while a conversation, a task, a card or the phone's own
## song is on, and the clock doesn't run while a card or a colleague is
## with the doctor.

## Seconds between looks for a colleague who wants to ask.
const LIVES_EVERY := 0.5
## How far into the room the goat walks: in front of everybody's knees.
const GOAT_LINE := 3.05
## How close a colleague comes to talk, in metres.
const SIDE_REACH := 1.15
## A colleague who hasn't arrived after this long just starts talking.
const SIDE_TIMEOUT := 9.0
## The night nurses sing from 23:30; the canteen's jingle plays between
## 12:45 and 14:30, one day in DAL_EVERY (and the first time casualty's open).
const NIGHT_SONG_AT := 23 * 60 + 30
const DAL_FROM := 12 * 60 + 45
const DAL_UNTIL := 14 * 60 + 30
const DAL_EVERY := 3
## The most moments waiting for the doctor at once.
const MOMENTS_QUEUE := 2
## What a card needs: the doctor free for this long, in the pause after
## something is finished, and enough of the day behind them. A part of the
## story and a patient seen count for this many seconds of it. A doctor more
## shaken than SHAKEN (Senses) is left alone.
const PAUSE := 1.2
## The same for a doctor on the move, who is stopped and then walks on.
const STROLL := 3.5
const SHAKEN := 0.2
const BEAT := 20.0
const SEEN := 10.0

var ward: Ward
## Moments waiting to be shown: [{"moment", "patient"}].
var moments: Array[Dictionary] = []
var card: MomentCard
## The colleague walking up or talking: {"arc", "who", "talk", "phase"
## ("walking", "talking"), "was": {"visible", "position", "turn"}, "clock"}.
var side := {}
## A colleague walking back to where they were: {"who", "turn"}.
var returning := {}
## For the screenshot tool: nothing comes round by itself (no moments,
## silliness, breathers, colleagues or songs), so the other screens show
## what they are meant to.
static var hold := false

## People's faces and how they stand (Moods).
var bodies: WardMoods
var songs: SongPlayer
var banner: LyricsBanner
var goat: Goat
var _stare: Array[AvatarRig] = []
var _lives_in := 0.0
var _rng := SeededRandom.new(26)
## Seconds until the next look for a triggered moment, and how long the
## doctor has been free for one.
var _trigger_in := 0.0
## How long the doctor has been free just now, and how much of the day they
## have had since the last card: free seconds, and BEAT or SEEN for what they
## finished. Somebody who goes straight from one thing to the next has hardly
## a free second in a day, and shouldn't miss everybody for it.
var _free_time := 0.0
var _breath := 0.0
var _post_read := false
## The doctor was on the way somewhere when a card came: to the story's next
## place, or along a way of their own.
var _on_the_way := false
var _way: Variant = null


func _init(for_ward: Ward = null) -> void:
	ward = for_ward


## Makes the song player (once the ward is in the tree).
func setup() -> void:
	songs = SongPlayer.new()
	songs.name = "Songs"
	songs.manual = true
	songs.called = ward.profile.called()
	songs.finished.connect(_on_song_finished)
	ward.add_child(songs)
	bodies = WardMoods.new(ward)
	# Every other day somebody comes after the first thing, else after the
	# second: nobody should be able to set a watch by it.
	_breath = BEAT if (ward.profile.day + ward.profile.count("hospital_seed")) % 2 == 0 else 0.0


## A new shift: nothing carried over.
func reset() -> void:
	moments.clear()
	_breath = 0.0
	_post_read = false
	_close_card()
	stop_song()
	if bodies != null:
		bodies.clear()
	if goat != null and is_instance_valid(goat):
		goat.queue_free()
	goat = null
	if not side.is_empty():
		_put_back(str(side["who"]), side["was"])
	side = {}
	returning = {}


func tick(delta: float) -> void:
	if songs != null and songs.playing():
		if not _free_for_song(true):
			stop_song()
		else:
			songs.tick(delta)
	if goat != null:
		if not is_instance_valid(goat) or goat.is_queued_for_deletion():
			goat = null
		elif ward.place == "casualty":
			goat.tick(delta)
		else:
			goat.queue_free()
			goat = null
		_stare_at_goat()
	if bodies != null and not hold:
		bodies.tick(delta)
	_tick_side(delta)
	_tick_returning()
	_open_moment()
	_tick_triggered(delta)
	_lives_in -= delta
	if _lives_in <= 0.0 and not hold:
		_lives_in = LIVES_EVERY
		_maybe_side()
		_maybe_song()


## The director's events the ward passes on.
func on_event(event: Dictionary) -> void:
	if hold:
		return
	match str(event.get("kind", "")):
		"moment":
			if moments.size() < MOMENTS_QUEUE:
				moments.append({"moment": str(event.get("moment", "")), "patient": event.get("patient")})
		"silly":
			_silly(event)
		"lift":
			_lift(event)


# --- Moments ------------------------------------------------------------------------

func _open_moment() -> void:
	if card != null or moments.is_empty() or not _free_for_card():
		return
	# A patient's moment waits for the doctor in casualty, while they're still there.
	for index in moments.size():
		var waiting: Dictionary = moments[index]
		var patient: ShiftPatient = waiting.get("patient")
		if patient != null and not patient.is_here():
			moments.remove_at(index)
			return
		if patient != null and ward.place != "casualty":
			continue
		moments.remove_at(index)
		_show_card(str(waiting["moment"]), patient)
		return


## A moment the record sets off (Triggered), once the doctor has been free
## for a little while and nothing else is waiting; failing that, after a
## little longer, the day's first (Firsts).
func _tick_triggered(delta: float) -> void:
	if hold or card != null or not moments.is_empty() or not _free_for_card() or (ward.hud != null and ward.hud.phone_open()):
		_free_time = 0.0
		_trigger_in = 0.0
		return
	_free_time += delta
	_breath += delta
	_trigger_in -= delta
	if not _post_read:
		# The morning's post: how a dare went, and news of ways not taken.
		_post_read = true
		Storyteller.settle(ward.profile, ward.profile.minutes)
		Chase.let_go(ward.profile, ward.profile.minutes)
	# On the way to a patient or a door nobody stops the doctor.
	var strolling := ward.mode == "walk" and ward.player.moving > 0.05
	if _trigger_in > 0.0 or _free_time < (STROLL if strolling else PAUSE) or not ward.heading.is_empty() \
			or _breath < float(Triggered.rule("free_for", 20)) or _red_waiting():
		return
	_trigger_in = float(Triggered.rule("look_every", 2.0))
	var id := Triggered.due(ward.profile, ward.present)
	if not id.is_empty():
		Triggered.queued(ward.profile)
		moments.append({"moment": id, "patient": null})
		return
	# Nothing small straight after something terrible.
	if ward.senses.stress > SHAKEN:
		return
	# Nothing the record set off: perhaps the storyteller, after a run of bad
	# days or good ones, or the next piece of something the doctor started.
	if _breath < float(Web.rule("free_for", 25)):
		return
	id = Storyteller.due(ward.profile, ward.present)
	if not id.is_empty():
		Storyteller.queued(ward.profile)
		moments.append({"moment": id, "patient": null})
		return
	id = Web.due(ward.profile, ward.present)
	if not id.is_empty():
		Web.queued(ward.profile)
		moments.append({"moment": id, "patient": null})
		return
	# Or somebody whose mood has got the better of them.
	if _breath < float(Moods.rule("free_for", 30)):
		return
	id = Moods.due(ward.profile, ward.present)
	if not id.is_empty():
		Moods.queued(ward.profile, id)
		moments.append({"moment": id, "patient": null})
		return
	# Or something that has never happened before, once the doctor has had a
	# little longer on the floor.
	if _breath < float(Firsts.rule("free_for", 40)):
		return
	id = Firsts.due(ward.profile, ward.present, {"place": ward.place, "rain": ward.monsoon != null})
	if id.is_empty():
		return
	Firsts.queued(ward.profile)
	moments.append({"moment": id, "patient": null})


## Nobody comes with a small thing while somebody red is waiting downstairs
## and the doctor is standing there.
func _red_waiting() -> bool:
	return ward.place == "casualty" and ward.shift != null and ward.shift.patients.any(func(one: ShiftPatient) -> bool:
		return one.is_here() and not one.decided() and one.triage() == "red")


## Something is finished: a part of the day's story, or a patient seen.
func breathe(worth: float) -> void:
	_breath += worth


func _free_for_card() -> bool:
	return ward.mode in ["walk", "approach"] and ward.family == null and ward.wall == null and ward.view == null \
		and ward._deaths.is_empty() and side.is_empty() and ward.place in ["ward", "casualty"] and not ward.story.is_playing()


func _show_card(id: String, patient: ShiftPatient) -> void:
	stop_song()
	_breath = 0.0
	_on_the_way = ward.mode == "approach"
	_way = ward._routes.get("you") if ward.mode == "walk" and ward.heading.is_empty() else null
	ward._stop_answer()
	ward._routes.erase("you")
	ward.heading = ""
	ward.mode = "family"
	ward.player.moving = 0.0
	ward.hud.set_talking(true)
	if bodies != null:
		bodies.clear()
	card = MomentCard.new(id, patient)
	if Web.is_piece(id):
		card.because = Web.because(ward.profile, id)
		card.page_for = _page_after.bind(id)
	card.finished.connect(_on_card_done.bind(id, patient))
	ward._layer.add_child(card)
	ward._layer.move_child(card, ward.overlay.get_index())


## The page the end of a goal leaves (Chase), or {}.
func _page_after(choice: String, id: String) -> Dictionary:
	if not Chase.ends(id, choice):
		return {}
	return {"kicker": "What you wanted", "title": str(Chase.path(Chase.picked(ward.profile))["title"]),
		"lines": Chase.page(ward.profile, id)}


func _on_card_done(choice: String, id: String, patient: ShiftPatient) -> void:
	Feelings.choose(ward.profile, id, choice, patient)
	if Triggered.is_triggered(id):
		Triggered.chosen(ward.profile, id, choice)
	elif Firsts.is_first(id):
		Firsts.chosen(ward.profile, id, choice)
	elif Storyteller.is_card(id):
		Storyteller.chosen(ward.profile, id, choice)
	elif Web.is_piece(id):
		Web.chosen(ward.profile, id, choice)
	elif Moods.is_act(id):
		Moods.chosen(ward.profile, id, choice)
	_close_card()
	ward._back_to_walking()
	ward.save_requested.emit()
	# Stopped on the way to where the story wants them: they walk on.
	if _on_the_way and moments.is_empty() and ward.mode == "walk" and not ward._go_place().is_empty():
		ward.go_to(ward._go_place())
	elif _way != null and moments.is_empty() and ward.mode == "walk":
		ward._routes["you"] = _way
	_on_the_way = false
	_way = null


func _close_card() -> void:
	if card != null:
		if card.get_parent() != null:
			card.get_parent().remove_child(card)
		card.queue_free()
		card = null


## The moment open now, for tests.
func moment_card() -> MomentCard:
	return card


# --- Silliness and breathers -----------------------------------------------------------

## Something silly in the middle of a serious scene, if the doctor is
## there to see it.
func _silly(event: Dictionary) -> void:
	if ward.place != "casualty":
		return
	var id := str(event.get("silly", ""))
	var entry: Dictionary = Feelings.sillies().get(id, {})
	Feelings.mark_extra(ward.profile, id)
	var patient: ShiftPatient = event.get("patient")
	var line: Dictionary = entry.get("line", {})
	ward._queue_toast(str(entry.get("text", "")), 3, false,
		[str(line.get("text", "")), Feelings.voice_for(line, patient, _rng)] if not line.is_empty() else [])
	if bool(entry.get("goat", false)):
		_bring_goat(str(entry.get("eaten", "")))
	if entry.has("sound"):
		Sfx.play(ward, str(entry["sound"]), -6.0)


## A goat, in through casualty's door and along the front of the benches,
## where everybody sees it. It eats the token of whoever sits nearest the
## gap between them (eaten is what is said about that) and goes out again.
func _bring_goat(eaten: String) -> void:
	if goat != null and is_instance_valid(goat):
		return
	var room := ward.casualty
	goat = Goat.new()
	var corner := Vector3(6.78, 0, GOAT_LINE)
	var stop := Vector3(3.4, 0, GOAT_LINE)
	var owner := room.seated_nearest(stop)
	if not owner.is_empty():
		stop.x = owner["at"].x + 0.5
		goat.token_at = owner["at"] + Vector3(0, 0.62, 0.42)
		if not eaten.is_empty():
			var who: ShiftPatient = owner["patient"]
			var rig: AvatarRig = owner["rig"]
			goat.bitten.connect(func() -> void:
				ward._queue_toast(eaten.format({"who": who.called()}), 3, false)
				if is_instance_valid(rig):
					rig.set_mood(AvatarConfig.Mood.SHOCKED))
	goat.path = [CasualtyRoom.DOOR + Vector3(0.23, 0, 0.35), corner, stop, corner, CasualtyRoom.DOOR + Vector3(0.23, 0, 0.35)]
	goat.stop_at = 2
	room.add_child(goat)
	_stare.clear()


## Everybody waiting follows the goat with their eyes, till it's gone.
func _stare_at_goat() -> void:
	if goat != null:
		for rig in ward.casualty.seated_rigs():
			if rig not in _stare:
				_stare.append(rig)
	for rig in _stare:
		if is_instance_valid(rig):
			rig.look_at_point(goat.global_position + Vector3(0, 0.7, 0) if goat != null else null)
	if goat == null:
		_stare.clear()


## A breather after a hard stretch: anywhere in the hospital. The radio's
## plays a song, when nothing else is on.
func _lift(event: Dictionary) -> void:
	var id := str(event.get("lift", ""))
	var entry: Dictionary = Feelings.lifts().get(id, {})
	Feelings.mark_extra(ward.profile, id)
	var line: Dictionary = entry.get("line", {})
	if entry.has("song") and _free_for_song(false) and not line.is_empty():
		ward._queue_toast(str(entry.get("text", "")), 2, false)
		play_song(str(entry["song"]), line)
		return
	ward._queue_toast(str(entry.get("text", "")), 2, false,
		[str(line.get("text", "")), str(line.get("say", ""))] if not line.is_empty() else [])


# --- Songs ---------------------------------------------------------------------------

## True when a song can play (or carry on): the doctor walking on the ward
## or in casualty with nothing else on.
func _free_for_song(playing: bool) -> bool:
	if ward.place not in ["ward", "casualty"] or ward.story.is_playing() or ward.view != null:
		return false
	if not playing and (card != null or not side.is_empty() or (songs != null and songs.playing())):
		return false
	return ward.mode in ["walk", "approach"]


## Plays a song with its words on screen, after a request when given.
func play_song(id: String, request: Dictionary = {}) -> bool:
	if songs == null or not songs.play(id, request):
		return false
	if banner == null:
		banner = LyricsBanner.new(songs)
		banner.buttons_rect = ward.hud.buttons_rect
		banner.stop_pressed.connect(stop_song)
		ward._layer.add_child(banner)
		ward._layer.move_child(banner, ward.overlay.get_index())
		ward.hud.set_hint_hidden(true)
	return true


func stop_song() -> void:
	if songs != null and songs.playing():
		songs.stop()
	_drop_banner()


func _on_song_finished() -> void:
	_drop_banner()


func _drop_banner() -> void:
	if banner != null:
		ward.hud.set_hint_hidden(false)
		if banner.get_parent() != null:
			banner.get_parent().remove_child(banner)
		banner.queue_free()
		banner = null


## The songs that come round by themselves: the night nurses late on a
## night shift on the ward, the canteen's jingle at lunchtime.
func _maybe_song() -> void:
	if not _free_for_song(false) or SongPlayer.active != null:
		return
	var profile := ward.profile
	if ward.night:
		if ward.place == "ward" and profile.minutes >= NIGHT_SONG_AT and profile.count("song_night") != profile.day:
			profile.set_count("song_night", profile.day)
			play_song("night")
		return
	if ward.shift == null or profile.minutes < DAL_FROM or profile.minutes > DAL_UNTIL or profile.count("song_dal") == profile.day:
		return
	var due := profile.count("song_dal") == 0 \
		or absi(("dal|%d|%d" % [ShiftDay.hospital_seed(profile), profile.day]).hash()) % DAL_EVERY == 0
	if due:
		profile.set_count("song_dal", profile.day)
		play_song("dal")


# --- Colleagues ------------------------------------------------------------------------

## A colleague who wants to ask today walks up, if the doctor is standing
## on the ward with nothing on, the shift isn't in a hard stretch, and
## they're free to (not lying in a bed or walking somewhere for the story).
func _maybe_side() -> void:
	if not side.is_empty() or not returning.is_empty() or ward.place != "ward" or ward.mode != "walk":
		return
	if not ward.heading.is_empty() or ward._routes.has("you") or ward.story.is_playing() or ward.view != null:
		return
	if card != null or ward.family != null or ward.wall != null or (songs != null and songs.playing()):
		return
	var profile := ward.profile
	if profile.minutes < int(Lives.data().get("talk_from", 600)) and not ward.night:
		return
	if ward.shift != null and ward.shift.director != null and ward.shift.director.tension >= float(Feelings.rule("hard", 55)):
		return
	# Nobody has called home for days (stage 27, Life): Mum comes herself.
	# (Only while her visit has something new to say: a visit she has
	# already made would be a choice with no lines.)
	if not ward.night and Life.mum_due(profile) and profile.count(Life.MUM) != profile.day \
			and StoryRunner.opens_with_news(profile, StoryBook.conversation("evenings", str(Life.rule("visit_talk", "lf_mum_visit")))):
		start_mum()
		return
	# The monthly mortality meeting (Review): Dr. Iyer comes for the doctor.
	if not ward.night and Review.due(profile):
		var iyer := ward.rig_for("iyer")
		if iyer != null and not iyer.lying and not iyer.sitting and not ward.is_walking("iyer"):
			_visit("iyer", Review.TALK, "")
		return
	# Dr. Iyer's envelope (Envelope): given on Day 4, opened as Chief.
	var envelope := Envelope.due(profile) if not ward.night else ""
	if not envelope.is_empty():
		var iyer := ward.rig_for("iyer")
		if iyer != null and iyer.visible and not iyer.lying and not iyer.sitting and not ward.is_walking("iyer"):
			_visit("iyer", envelope, "")
			return
	# The smaller stories of 1.30.0 (Stakes): the CarePlus transfer, Varun's
	# call, the intercom, the generator. Whoever brings one must be free.
	for talk: String in Stakes.due(profile, ward.night):
		var teller := str(Stakes.WHO[talk])
		var rig := ward.rig_for(teller)
		if rig != null and rig.visible and not rig.lying and not rig.sitting and not ward.is_walking(teller):
			_visit(teller, talk, "")
			return
	var arc := Lives.today(profile)
	if arc.is_empty():
		return
	var who := Lives.who(arc)
	var rig := ward.rig_for(who)
	if rig == null or rig.lying or rig.sitting or ward.is_walking(who):
		return
	start_side(arc)


## A colleague walks up to ask (also for tests and screenshots).
func start_side(arc: String) -> void:
	_visit(Lives.who(arc), Lives.talk(arc), arc)


## Mum walks onto the ward with rajma (also for tests and screenshots).
## Sister Grace has a word if she's on the ward.
func start_mum() -> void:
	var grace := ward.rig_for("grace")
	ward.profile.set_flag("lf_grace_here", grace != null and grace.visible)
	_visit("mum", str(Life.rule("visit_talk", "lf_mum_visit")), "")


func _visit(who: String, talk: String, arc: String) -> void:
	var rig := ward.rig_for(who)
	if rig == null:
		return
	side = {"arc": arc, "who": who, "talk": talk, "phase": "walking", "clock": 0.0,
		"was": {"visible": rig.visible, "position": rig.position, "turn": rig.rotation.y}}
	if not rig.visible:
		ward.put(who, "door")
	ward.mode = "side"
	ward.player.moving = 0.0
	ward.hud.set_talking(true)
	var name := str(StoryBook.cast().get(who, {}).get("name", who))
	if who == "mum":
		ward.hud.toast("Is that Mum? On Ward 4? With a steel dabba?")
	else:
		ward.hud.toast("%s is coming over." % (name if name.begins_with("Dr.") or name.begins_with("Sister") else name.split(" ")[0]))
	var towards := rig.position - ward.player.position
	towards.y = 0.0
	if towards.length() > SIDE_REACH + 0.2:
		ward._send(who, ward.player.position + towards.normalized() * SIDE_REACH, Ward.WALK_SPEED)


func _tick_side(delta: float) -> void:
	if side.is_empty() or str(side["phase"]) != "walking":
		return
	side["clock"] = float(side["clock"]) + delta
	var who := str(side["who"])
	if ward.is_walking(who) and float(side["clock"]) < SIDE_TIMEOUT:
		return
	ward._routes.erase(who)
	var rig := ward.rig_for(who)
	rig.moving = 0.0
	ward._face(rig, ward.player.position)
	ward._face(ward.player, rig.position)
	side["phase"] = "talking"
	ward.hud.hide_toast()
	ward._talk(str(side["talk"]), who)


## The ward's conversation ended: true when it was a colleague's ask (they
## are noted as having asked and walk back to what they were doing).
func talk_finished(key: String) -> bool:
	if side.is_empty() or key != str(side["talk"]):
		return false
	if not str(side["arc"]).is_empty():
		Lives.asked(ward.profile, str(side["arc"]))
	elif str(side["talk"]) == Review.TALK:
		Review.done(ward.profile)
	elif Envelope.is_talk(str(side["talk"])):
		Envelope.done(ward.profile, str(side["talk"]))
	elif Stakes.is_talk(str(side["talk"])):
		Stakes.done(ward.profile, str(side["talk"]))
	elif str(side["who"]) == "mum":
		Life.mum_came(ward.profile)
	var who := str(side["who"])
	var was: Dictionary = side["was"]
	side = {}
	if bool(was["visible"]):
		ward._send(who, was["position"], Ward.WALK_SPEED)
		returning = {"who": who, "turn": float(was["turn"]), "position": was["position"]}
	else:
		ward._leaving[who] = true
		ward._send(who, Ward.DOOR, Ward.WALK_SPEED)
		if not ward.is_walking(who):
			ward._leaving.erase(who)
			ward._hide(who)
	return true


func _tick_returning() -> void:
	if returning.is_empty():
		return
	var who := str(returning["who"])
	if ward.is_walking(who):
		return
	var rig := ward.rig_for(who)
	if rig != null and rig.position.distance_to(returning["position"]) < 0.6:
		rig.rotation.y = float(returning["turn"])
	returning = {}


## Puts someone back exactly as they were, at once (a shift ending mid-ask).
func _put_back(who: String, was: Dictionary) -> void:
	var rig := ward.rig_for(who)
	if rig == null:
		return
	ward._routes.erase(who)
	ward._leaving.erase(who)
	if not bool(was.get("visible", true)):
		ward._hide(who)
		return
	rig.position = was["position"]
	rig.rotation.y = float(was["turn"])
	rig.moving = 0.0

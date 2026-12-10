class_name AntakshariGame
extends MiniGame
## Antakshari, the doctors against the nurses: each side in turn sings a
## song that starts with the last letter of the one before. Every song is
## Riverside's own (story/life.json): our own words, sung aloud by the
## people at the party over a dholak the game makes itself
## (assets/music/song_antakshari.ogg), so no film song and nobody's music.
##
## Each side has its own book. On the doctor's turn there are three to pick
## from before the clock runs out: the right one, one already sung (or
## another wrong one), and one with the wrong letter. The doctor picks and
## a doctor on their side sings it (the player's own doctor is never
## voiced). The nurses forget the words now and then. Every turn gets a
## jibe from the other side, out loud. Ties go to the nurses; they made the
## rules.

## Someone starts singing (their cast id), or stops ("").
signal singing(who: String)

## How long a jibe stays at least, in seconds.
const SHOW := 1.6
## The longest a song may take when no voice says when it's done.
const LONGEST_SONG := 9.0
## The clock ticks out loud for the last few seconds.
const TICK_FROM := 3
const BED := "song_antakshari"
## How loud the dholak plays under the choosing, and under a song.
const BED_QUIET := -15.0
const BED_SINGING := -5.0

## The two books: {"doctors": [{title, words}], "nurses": [...]}.
var books := {"doctors": [], "nurses": []}
## Who sings for each side.
var singers := {"doctors": "khan", "nurses": "grace"}
## The jibes: {cast id: {event: [lines]}}.
var lines := {}
## The doctor's save, at a party: a jibe heard at an earlier party is never
## said again (silence beats a repeat). Practice and tests have none.
var profile: PlayerProfile = null
## Songs this career sang in earlier games: picked last, so the same ones
## don't come round every party.
var heard: Array = []
var rounds := 8
var seconds := 8.0
var miss := 0.25
## Titles sung so far tonight.
var sung: Array = []
var letter := ""
var round_index := 0
## Doctors first, the other side second.
var scores := [0, 0]
## "choose" (the doctor's turn), "them", "sing", "react" or "over".
var state := "choose"
var time_left := 0.0
## The doctor's three titles this turn.
var options: Array = []
var buttons: Array[Button] = []
## The song being sung, or the jibe being said.
var current := {}
var _rng: SeededRandom
var _auto := SeededRandom.new(99)
var _wait := 0.0
var _speech := 0
## True while the song playing has a voice that will say when it's done.
var _voiced := false
var _ticked := 99
var _used_lines := {}
var _bed: AudioStreamPlayer
var _letter_label: Label
var _timer_back: ColorRect
var _timer_fill: ColorRect
var _status: Label
var _words: Label
var _jibe: Label
var _choices: VBoxContainer
var _prompt: Label


func _init(rival: String = "grace", seed_value: int = 1, data: Dictionary = {}, guests: Array = [],
		heard_before: Array = []) -> void:
	against = rival
	_rng = SeededRandom.new(seed_value % 1000003 + 11)
	for side: String in ["doctors", "nurses"]:
		for entry: Variant in data.get(side, []):
			if typeof(entry) == TYPE_DICTIONARY and not str(entry.get("title", "")).is_empty():
				(books[side] as Array).append(entry)
	lines = data.get("lines", {})
	rounds = maxi(2, int(data.get("rounds", 8)))
	seconds = maxf(2.0, float(data.get("seconds", 8.0)))
	miss = clampf(float(data.get("miss", 0.25)), 0.0, 1.0)
	heard = heard_before.duplicate()
	singers["nurses"] = rival if lines.has(rival) else "grace"
	singers["doctors"] = "zoya"
	for id: String in ["khan", "zoya"]:
		if id in guests:
			singers["doctors"] = id
			break
	title = "Antakshari"
	how = "Match the letter. No repeats. %d seconds. Our own songs only." % int(seconds)


func their_team() -> String:
	return "Nurses"


func build() -> void:
	var row := UiKit.hbox(14)
	content.add_child(row)
	var tile := UiKit.panel(UiKit.AMBER, 16, Vector2(14, 4))
	tile.custom_minimum_size = Vector2(UiKit.px(60), UiKit.px(60))
	row.add_child(tile)
	_letter_label = UiKit.label("", 36, UiKit.AMBER_TEXT, UiKit.heading_font())
	_letter_label.name = "Letter"
	_letter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_letter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tile.add_child(_letter_label)
	var column := UiKit.vbox(4)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(column)
	_prompt = UiKit.label("", 15, UiKit.TEXT, UiKit.heading_medium_font())
	_prompt.name = "Prompt"
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_prompt)
	_timer_back = ColorRect.new()
	_timer_back.color = Color(1, 1, 1, 0.12)
	_timer_back.custom_minimum_size = Vector2(0, UiKit.px(6))
	column.add_child(_timer_back)
	_timer_fill = ColorRect.new()
	_timer_fill.color = UiKit.MINT
	_timer_back.add_child(_timer_fill)
	_timer_back.resized.connect(_timer)
	# Who's singing, the words as they sing them, and the other side's jibe,
	# where the songs to pick were, so the card never scrolls mid-song.
	_status = UiKit.label("", 13, UiKit.AMBER, UiKit.heavy_font())
	_status.name = "Status"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.visible = false
	content.add_child(_status)
	_words = UiKit.label("", 16, UiKit.TEXT, UiKit.heading_medium_font())
	_words.name = "Words"
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.visible = false
	content.add_child(_words)
	_jibe = UiKit.label("", 14, UiKit.TEXT_SOFT, UiKit.heavy_font())
	_jibe.name = "Jibe"
	_jibe.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_jibe.visible = false
	content.add_child(_jibe)
	_choices = UiKit.vbox(6)
	_choices.name = "Choices"
	content.add_child(_choices)
	letter = _any_letter("doctors")
	_start_bed()
	_start_turn()


# --- The song books ----------------------------------------------------------------

static func first_letter(song_title: String) -> String:
	return song_title.substr(0, 1).to_upper()


static func title_of(song: Dictionary) -> String:
	return str(song.get("title", ""))


func side_now() -> String:
	return "doctors" if my_turn() else "nurses"


func _book(side: String) -> Array:
	return books.get(side, [])


## The songs a side could sing with a letter: never one sung tonight, and
## ones this career hasn't heard before first.
func _open(side: String, start: String) -> Array:
	var open := _book(side).filter(func(song: Dictionary) -> bool:
		return first_letter(title_of(song)) == start and title_of(song) not in sung)
	var fresh := open.filter(func(song: Dictionary) -> bool: return title_of(song) not in heard)
	return fresh if not fresh.is_empty() else open


func _any_letter(side: String) -> String:
	var open := _book(side).filter(func(song: Dictionary) -> bool: return title_of(song) not in sung)
	var fresh := open.filter(func(song: Dictionary) -> bool: return title_of(song) not in heard)
	if not fresh.is_empty():
		open = fresh
	if open.is_empty():
		return "A"
	return first_letter(title_of(open[_rng.next_int(open.size())]))


## The letter after a song, for the side singing next: its last letter, or
## the last one in it that still has songs left in their book, or any.
func next_letter(song_title: String, side: String) -> String:
	var plain := song_title.to_upper()
	for index in range(plain.length() - 1, -1, -1):
		var character := plain.substr(index, 1)
		if character >= "A" and character <= "Z" and not _open(side, character).is_empty():
			return character
	return _any_letter(side)


# --- Turns -------------------------------------------------------------------------

func my_turn() -> bool:
	return round_index % 2 == 0


func _start_turn() -> void:
	var side := side_now()
	if _open(side, letter).is_empty():
		letter = _any_letter(side)
	_letter_label.text = letter
	for button in buttons:
		_choices.remove_child(button)
		button.queue_free()
	buttons.clear()
	options.clear()
	current = {}
	_show_words("", "", "")
	_choices.visible = true
	_set_bed(BED_QUIET)
	_ticked = 99
	if my_turn():
		state = "choose"
		time_left = seconds
		_prompt.text = _pick_line_from([
			"Your turn. Something with %s. The whole terrace is watching.",
			"Your turn: %s. No pressure. Some pressure.",
			"Your turn: %s. Sister Grace has her pen ready.",
			"%s. Quickly, Doctor. The nurses are already smirking.",
		], "prompt") % letter
		options = _options()
		for index in options.size():
			var button := UiKit.ghost_button(title_of(options[index]), 42, 15)
			button.name = "Song%d" % (index + 1)
			button.focus_mode = Control.FOCUS_NONE
			button.pressed.connect(pick.bind(index))
			UiKit.respond_to_press(button)
			_choices.add_child(button)
			buttons.append(button)
	else:
		state = "them"
		_wait = 1.1 + _rng.next_float() * 1.3
		time_left = 0.0
		_prompt.text = _pick_line_from([
			"%s are thinking. Loudly.",
			"%s are arguing about the second line.",
			"%s are pretending they've forgotten. They haven't.",
			"%s are humming. It's a strategy.",
		], "thinking") % their_team()
	_score()
	_timer()


## Three songs from the doctors' book: the right one, one already sung (or
## another wrong one), and one with the wrong letter, in any order.
func _options() -> Array:
	var right: Array = _open("doctors", letter)
	var picked: Array = [right[_rng.next_int(right.size())]]
	var again := _book("doctors").filter(func(song: Dictionary) -> bool:
		return first_letter(title_of(song)) == letter and title_of(song) in sung)
	var other := _book("doctors").filter(func(song: Dictionary) -> bool:
		return first_letter(title_of(song)) != letter and title_of(song) not in sung)
	if not again.is_empty():
		picked.append(again[_rng.next_int(again.size())])
	for _try in 8:
		if picked.size() >= 3 or other.is_empty():
			break
		var wrong: Dictionary = other[_rng.next_int(other.size())]
		if wrong not in picked:
			picked.append(wrong)
	return _rng.shuffled(picked)


## The doctor picks a song.
func pick(index: int) -> void:
	if state != "choose" or index < 0 or index >= options.size():
		return
	var song: Dictionary = options[index]
	var song_title := title_of(song)
	if first_letter(song_title) != letter:
		_missed("%s starts with %s, not %s." % [song_title, first_letter(song_title), letter], "wrong_letter")
	elif song_title in sung:
		_missed("%s was sung already tonight." % song_title, "repeat")
	else:
		_sing("doctors", song)


## A side sings: the point, their singer's voice over the dholak, the words.
func _sing(side: String, song: Dictionary) -> void:
	scores[0 if side == "doctors" else 1] += 1
	sung.append(title_of(song))
	var next_side := "nurses" if side == "doctors" else "doctors"
	letter = next_letter(title_of(song), next_side)
	var who := str(singers[side])
	current = {"kind": "song", "side": side, "who": who, "song": song}
	state = "sing"
	_choices.visible = false
	for button in buttons:
		button.disabled = true
	_show_words("%s, for the %s:" % [Life.short_name(who), "doctors" if side == "doctors" else "nurses"],
		"“%s”" % str(song.get("words", "")), "")
	_set_bed(BED_SINGING)
	_speech = Speech.say(str(song.get("words", "")), who)
	_voiced = _speech != 0
	_wait = _length_of(str(song.get("words", "")))
	singing.emit(who)
	_score()
	_timer()


## The doctor's turn went wrong: a buzz, and the nurses enjoy it out loud.
func _missed(text: String, event: String) -> void:
	Sfx.play(self, "buzz", -8.0)
	moment.emit("bad")
	_react(text, str(singers["nurses"]), event)


## The other side's jibe, said aloud, and a moment to take it in.
func _react(text: String, who: String, event: String) -> void:
	var jibe := _jibe_line(who, event)
	state = "react"
	current = {"kind": "jibe", "who": who, "text": jibe}
	_choices.visible = false
	for button in buttons:
		button.disabled = true
	_set_bed(BED_QUIET)
	if text.is_empty() and _words.visible:
		_jibe.text = "%s: %s" % [Life.short_name(who), jibe] if not jibe.is_empty() else ""
		_jibe.visible = not jibe.is_empty()
	else:
		_show_words("", text, "%s: %s" % [Life.short_name(who), jibe] if not jibe.is_empty() else "")
	_stop_speech()
	_speech = Speech.say(jibe, who) if not jibe.is_empty() else 0
	_wait = maxf(SHOW, _length_of(jibe) * 0.85) if not jibe.is_empty() else SHOW
	_score()
	_timer()


func _show_words(status: String, words: String, jibe: String) -> void:
	_status.text = status
	_status.visible = not status.is_empty()
	_words.text = words
	_words.visible = not words.is_empty()
	_jibe.text = jibe
	_jibe.visible = not jibe.is_empty()


## A line not yet used tonight, nor at any earlier party, from someone's
## jibes for an event; "" once they have all been said.
func _jibe_line(who: String, event: String) -> String:
	var pool: Array = (lines.get(who, {}) as Dictionary).get(event, [])
	if profile != null:
		var used: Array = _used_lines.get(who + "|" + event, [])
		var fresh := []
		for index in pool.size():
			if index not in used and not profile.said_before(who, str(pool[index])):
				fresh.append(index)
		if fresh.is_empty():
			return ""
		var chosen: int = fresh[_rng.next_int(fresh.size())]
		used.append(chosen)
		_used_lines[who + "|" + event] = used
		profile.note_said(who, str(pool[chosen]))
		return str(pool[chosen])
	return _pick_line_from(pool, who + "|" + event)


func _pick_line_from(pool: Array, key: String) -> String:
	if pool.is_empty():
		return ""
	var used: Array = _used_lines.get(key, [])
	if used.size() >= pool.size():
		used = []
	var left := []
	for index in pool.size():
		if index not in used:
			left.append(index)
	var chosen: int = left[_rng.next_int(left.size())]
	used.append(chosen)
	_used_lines[key] = used
	return str(pool[chosen])


## How long a line takes to say when no voice tells us: about a third of a
## second a word, and a beat either side.
static func _length_of(text: String) -> float:
	var count := text.split(" ", false).size()
	return clampf(0.8 + count * 0.34, 1.2, LONGEST_SONG)


func play(delta: float) -> void:
	if _speech != 0:
		if Speech.speaking(_speech):
			Speech.tick(delta)
		else:
			_speech = 0
	match state:
		"choose":
			time_left -= delta
			var whole := int(ceil(time_left))
			if whole <= TICK_FROM and whole < _ticked and time_left > 0.0:
				_ticked = whole
				Sfx.play(self, "tick", -6.0)
			_timer()
			if time_left <= 0.0:
				_missed("Time. The whole terrace hums the wrong song at you.", "time")
		"them":
			_wait -= delta
			if _wait <= 0.0:
				var open := _open("nurses", letter)
				if open.is_empty() or _rng.chance(miss):
					moment.emit("good")
					_react("%s go blank. The doctors cheer like they cured something." % their_team(),
						str(singers["doctors"]), "nurses_blank")
				else:
					_sing("nurses", open[_rng.next_int(open.size())])
					moment.emit("bad")
		"sing":
			_wait -= delta
			# Done when the voice is, or (with no voice) when it would have
			# been; never longer than a song can be.
			if (_voiced and _speech == 0) or (not _voiced and _wait <= 0.0) or _wait <= -LONGEST_SONG:
				_end_song()
		"react":
			_wait -= delta
			if _wait <= 0.0 and _speech == 0:
				_next_round()


## The song ends: the dholak's flourish, a cheer, and the other side's jibe.
func _end_song() -> void:
	var side := str(current.get("side", "doctors"))
	singing.emit("")
	Sfx.play(self, "dholak", -4.0)
	if side == "doctors":
		Sfx.play(self, "applause", -14.0)
		moment.emit("good")
		_react("", str(singers["nurses"]), "doctors_sang")
	else:
		_react("", str(singers["doctors"]), "nurses_sang")


func _next_round() -> void:
	round_index += 1
	if round_index >= rounds:
		_finish()
	else:
		_start_turn()


func _finish() -> void:
	state = "over"
	_stop_speech()
	_stop_bed()
	_score()
	if scores[0] > scores[1]:
		end("won", "Doctors win, %d to %d. The nurses demand a recount. Then a rematch. Then chai." % [scores[0], scores[1]])
	elif scores[0] == scores[1]:
		end("lost", "%d all. Ties go to the nurses. They wrote the rules. On the wall. In marker." % scores[0])
	else:
		end("lost", "Nurses win, %d to %d. They will sing about this at handover. Every handover." % [scores[1], scores[0]])


func give_up() -> void:
	_stop_speech()
	_stop_bed()
	singing.emit("")
	super.give_up()


func _score() -> void:
	set_score("Doctors %d   %s %d   Round %d of %d" % [scores[0], their_team(), scores[1], mini(round_index + 1, rounds),
		rounds])


func _timer() -> void:
	if _timer_fill == null:
		return
	var share := clampf(time_left / seconds, 0.0, 1.0) if state == "choose" else 0.0
	_timer_fill.size = Vector2(_timer_back.size.x * share, _timer_back.size.y)
	_timer_fill.color = UiKit.MINT if share > 0.35 else UiKit.CORAL


# --- Sound ---------------------------------------------------------------------------

## The dholak under the whole game, with the party's own music stepped back.
func _start_bed() -> void:
	if not Voice.enabled or not is_inside_tree() or not ResourceLoader.exists("res://assets/music/%s.ogg" % BED):
		return
	Music.hold_for_song(true)
	GameSettings.ensure_buses()
	_bed = AudioStreamPlayer.new()
	_bed.name = "Dholak"
	_bed.bus = &"Music"
	_bed.stream = Music.stream(BED)
	if _bed.stream is AudioStreamOggVorbis:
		(_bed.stream as AudioStreamOggVorbis).loop = true
	_bed.volume_db = BED_QUIET
	add_child(_bed)
	_bed.play()


func _set_bed(volume: float) -> void:
	if _bed == null or not is_instance_valid(_bed) or not _bed.is_inside_tree():
		return
	var tween := create_tween()
	tween.tween_property(_bed, "volume_db", volume, 0.35)


func _stop_bed() -> void:
	if _bed != null and is_instance_valid(_bed):
		_bed.stop()
		_bed.queue_free()
		_bed = null
		Music.hold_for_song(false)


func _stop_speech() -> void:
	if _speech != 0:
		Speech.stop_line(_speech)
		_speech = 0


func _exit_tree() -> void:
	_stop_speech()
	if _bed != null:
		_stop_bed()


func auto_step(skill: float) -> void:
	if state != "choose" or time_left > seconds - 0.4:
		return
	var right := -1
	var wrong := -1
	for index in options.size():
		var song_title := title_of(options[index])
		if first_letter(song_title) == letter and song_title not in sung:
			right = index
		elif wrong < 0:
			wrong = index
	pick(right if _auto.chance(clampf(skill, 0.0, 1.0)) or wrong < 0 else wrong)

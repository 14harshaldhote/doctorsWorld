class_name Speech
extends RefCounted
## The voices of everyone the player meets. Every line is recorded ahead of
## time (VoiceBank, made by tools/make_voices.py) and plays from its clip,
## so what you hear is exactly what you see typed. The player's doctor is
## never voiced: their lines and replies are only shown, so the only voices
## in the game are the other characters'.
##
## Nobody ever speaks with a computer's voice. A line that has no recording
## yet is shown and typed out in silence: say() returns 0, the mouth moves
## and the words carry it. The phone's own reading voice is never used, and
## neither is any sound made up in code to stand in for a person.
##
## Only one line speaks at a time; a new line cuts off the one before. The
## owner of a line hears back through its callables: on_start(), on_word(
## end of the word in the shown text) and on_done().

## Speech speed choices (Settings) and how much each one speeds the voice.
const SPEED_NAMES := ["Slower", "Normal", "Faster"]
const SPEEDS := [0.8, 1.0, 1.2]
## The player's cast id: the one person who is never voiced.
const PLAYER := "you"
## The bus recorded lines play on: it sends to Voices, and keeps their
## pitch when the speed setting plays them faster or slower.
const RECORDED_BUS := &"Spoken"
const MOST_TO_ONE_SIDE := 0.7
## Extra time allowed past a recording's length before it counts as over,
## for the gaps between its parts.
const RECORDED_SLACK := 0.3

## A stand-in for the recordings, which only tests have: it keeps time for
## any line it is given, so they can follow the words without a sound. The
## game itself never has one.
static var stand_in: RefCounted
## Off for tools that must not wait on voices (the screenshot tool).
static var enabled := true
## The voice tool's catalogue run (tools/voice_lines.gd) notes every line
## asked for here, read aloud or not: "who\ttext" keys.
static var listening := false
static var heard := {}
## True while a check notes every line said (into heard) as players hear
## them: the name where the voice can say it, else "Doctor" (tools/name_audit.gd).
static var noting := false
static var _next_id := 0
static var _current := {}
static var _recorded: RecordedVoice


## Puts a stand-in for the recordings in (tests), or takes it out (null).
static func use_stand_in(voice: RefCounted) -> void:
	stop()
	stand_in = voice


## True when lines may be read aloud at all: the setting is on and the
## Voices volume is up.
static func allowed() -> bool:
	var settings := GameSettings.current
	return enabled and settings.read_aloud and settings.voices > 0.0


## How who addresses the doctor in a line they say aloud: called ("Dr.
## Verma") when their recorded voice can say that name, else "Doctor", so
## the words on screen are the words heard. With voices off, the name; and
## while lines are being listed for recording (listening), the name, which
## tools/make_voices.py turns back into {called}.
static func address(who: String, called: String) -> String:
	if who == PLAYER or who.is_empty() or not allowed() or listening or called == "Doctor":
		return called
	if VoiceBank.names_doctor(who) and not VoiceBank.can_say_name(who, called):
		return "Doctor"
	return called


## Starts saying a line as a cast member. Returns the line's number, or 0
## when it is only shown: it has no recording, voices are off, or it is the
## player's own ("you").
static func say(text: String, who: String, on_start: Callable = Callable(), on_word: Callable = Callable(),
		on_done: Callable = Callable()) -> int:
	if who == PLAYER:
		return 0
	if listening or noting:
		heard[who + "\t" + text] = true
	if not allowed():
		return 0
	var parts := VoiceBank.find(who, text)
	if not parts.is_empty() and _recorder() != null:
		return _say_recorded(text, parts, on_start, on_word, on_done)
	if stand_in == null:
		return 0
	_end_current()
	_next_id += 1
	_current = {"id": _next_id, "text": text, "start": on_start, "word": on_word, "done": on_done}
	stand_in.speak(text, who, float(SPEEDS[clampi(GameSettings.current.speech_speed, 0, SPEEDS.size() - 1)]), _next_id)
	return _next_id


## Notes a line that is only written (Aloud), so the checks know it too.
static func written(text: String, who: String) -> void:
	if (listening or noting) and who != PLAYER and not who.is_empty() and not text.is_empty():
		var line := who + "\t" + text
		heard[line] = bool(heard.get(line, false))


## Stops whatever is being said.
static func stop() -> void:
	if _current.is_empty():
		return
	var recorded := bool(_current.get("recorded", false))
	_end_current()
	if recorded:
		if _recorded != null and is_instance_valid(_recorded):
			_recorded.halt()
	elif stand_in != null:
		stand_in.stop()
	Music.duck_for_speech(false)


## Stops one line, if it is still the one being said.
static func stop_line(id: int) -> void:
	if not _current.is_empty() and int(_current["id"]) == id:
		stop()


## True while a line (this one, or any with 0) is being said.
static func speaking(id: int = 0) -> bool:
	return not _current.is_empty() and (id == 0 or int(_current["id"]) == id)


## Moves time on: a line's words are reached on this clock.
static func tick(delta: float) -> void:
	if not _current.is_empty() and bool(_current.get("recorded", false)):
		_tick_recorded(delta)
		return
	if stand_in != null:
		stand_in.tick(delta)


## Events from a stand-in: "start", "word" (at a letter of the line), "end"
## and "cancel".
static func on_event(kind: String, id: int, position: int) -> void:
	if _current.is_empty() or int(_current["id"]) != id:
		return
	match kind:
		"start":
			Music.duck_for_speech(true)
			_call(_current["start"])
		"word":
			_call(_current["word"], [_word_end(position)])
		"end", "cancel":
			var done: Callable = _current["done"]
			_current = {}
			Music.duck_for_speech(false)
			_call(done)


# --- Recorded lines ---------------------------------------------------------

static func _say_recorded(text: String, parts: Array, on_start: Callable, on_word: Callable,
		on_done: Callable) -> int:
	if stand_in != null and not _current.is_empty() and not bool(_current.get("recorded", false)):
		stand_in.stop()
	_end_current()
	_next_id += 1
	var speed := float(SPEEDS[clampi(GameSettings.current.speech_speed, 0, SPEEDS.size() - 1)])
	# Where each word ends, in seconds from the start, over all the parts.
	var times := []
	var offset := 0.0
	for part: Dictionary in parts:
		for time: Variant in part["words"]:
			times.append(offset + float(time))
		offset += float(part["length"])
	_current = {"id": _next_id, "text": text, "recorded": true, "clock": 0.0, "speed": speed,
		"length": offset, "times": times, "ends": _word_ends(text), "said": 0, "started": false,
		"start": on_start, "word": on_word, "done": on_done}
	_set_recorded_speed(speed)
	_recorded.play_parts(parts, speed)
	return _next_id


## The player for recorded lines, kept on the scene tree's root.
static func _recorder() -> RecordedVoice:
	if _recorded != null and is_instance_valid(_recorded):
		return _recorded
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	GameSettings.ensure_buses()
	_ensure_recorded_bus()
	_recorded = RecordedVoice.new()
	_recorded.name = "RecordedVoice"
	_recorded.bus = RECORDED_BUS
	_recorded.started.connect(_on_recorded_started)
	_recorded.ran_out.connect(_on_recorded_ran_out)
	tree.root.add_child.call_deferred(_recorded)
	return _recorded


static func _ensure_recorded_bus() -> void:
	if AudioServer.get_bus_index(RECORDED_BUS) >= 0:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, RECORDED_BUS)
	AudioServer.set_bus_send(index, &"Voices")
	AudioServer.add_bus_effect(index, AudioEffectPitchShift.new())
	AudioServer.set_bus_effect_enabled(index, 0, false)
	AudioServer.add_bus_effect(index, AudioEffectPanner.new())
	AudioServer.set_bus_effect_enabled(index, 1, false)


## Where the recorded voice comes from, -1 the left ear to 1 the right (0
## the middle, as ever). Never all in one ear: that is not how rooms sound.
static func come_from(side: float, at_once: bool = false) -> void:
	var index := AudioServer.get_bus_index(RECORDED_BUS)
	if index < 0 or AudioServer.get_bus_effect_count(index) < 2:
		return
	var panner := AudioServer.get_bus_effect(index, 1) as AudioEffectPanner
	var now := move_toward(panner.pan, clampf(side, -1.0, 1.0) * MOST_TO_ONE_SIDE, 2.0 if at_once else 0.08)
	if is_equal_approx(now, panner.pan):
		return
	panner.pan = now
	AudioServer.set_bus_effect_enabled(index, 1, absf(now) > 0.01)


## How far to one side the recorded voice is now, for tests.
static func side() -> float:
	var index := AudioServer.get_bus_index(RECORDED_BUS)
	return (AudioServer.get_bus_effect(index, 1) as AudioEffectPanner).pan if index >= 0 and AudioServer.get_bus_effect_count(index) > 1 else 0.0


## Playing faster raises the pitch; the bus's pitch shift puts it back.
static func _set_recorded_speed(speed: float) -> void:
	var index := AudioServer.get_bus_index(RECORDED_BUS)
	if index < 0 or AudioServer.get_bus_effect_count(index) == 0:
		return
	var shift := AudioServer.get_bus_effect(index, 0) as AudioEffectPitchShift
	if shift != null:
		shift.pitch_scale = 1.0 / speed
	AudioServer.set_bus_effect_enabled(index, 0, not is_equal_approx(speed, 1.0))


## The pitch the recorded lines' bus puts back (1 when off), for tests.
static func recorded_pitch() -> float:
	var index := AudioServer.get_bus_index(RECORDED_BUS)
	if index < 0 or AudioServer.get_bus_effect_count(index) == 0 or not AudioServer.is_bus_effect_enabled(index, 0):
		return 1.0
	return (AudioServer.get_bus_effect(index, 0) as AudioEffectPitchShift).pitch_scale


## True while the line being said comes from a recording.
static func recorded() -> bool:
	return not _current.is_empty() and bool(_current.get("recorded", false))


static func _on_recorded_started() -> void:
	if recorded() and not bool(_current["started"]):
		_current["started"] = true
		Music.duck_for_speech(true)
		_call(_current["start"])


static func _on_recorded_ran_out() -> void:
	if recorded():
		_finish_recorded()


static func _tick_recorded(delta: float) -> void:
	if not bool(_current["started"]):
		_on_recorded_started()
	var clock := float(_current["clock"]) + delta * float(_current["speed"])
	_current["clock"] = clock
	var times: Array = _current["times"]
	var ends: PackedInt32Array = _current["ends"]
	while int(_current["said"]) < times.size() and float(times[int(_current["said"])]) <= clock:
		var said := int(_current["said"]) + 1
		_current["said"] = said
		# The recording may count words a little differently from the shown
		# line (a name, a number): share them out evenly.
		var shown := str(_current["text"]).length()
		if not ends.is_empty():
			shown = ends[clampi(roundi(float(said) / times.size() * ends.size()) - 1, 0, ends.size() - 1)]
		_call(_current["word"], [shown])
		if not recorded():
			return
	if clock >= float(_current["length"]) + RECORDED_SLACK * maxf(1.0, times.size() / 8.0):
		_finish_recorded()


static func _finish_recorded() -> void:
	var done: Callable = _current["done"]
	_current = {}
	Music.duck_for_speech(false)
	_call(done)


## Where each word of a shown line ends.
static func _word_ends(text: String) -> PackedInt32Array:
	var ends := PackedInt32Array()
	for index in text.length():
		if text[index] not in " \n" and (index + 1 == text.length() or text[index + 1] in " \n"):
			ends.append(index + 1)
	return ends


## Where the word that starts at this letter of the line ends.
static func _word_end(position: int) -> int:
	var text: String = _current["text"]
	var at := clampi(position, 0, text.length())
	while at < text.length() and text[at] in " \n":
		at += 1
	while at < text.length() and not text[at] in " \n":
		at += 1
	return at


static func _end_current() -> void:
	if _current.is_empty():
		return
	var done: Callable = _current["done"]
	_current = {}
	_call(done)


static func _call(action: Callable, arguments: Array = []) -> void:
	if action.is_valid():
		action.callv(arguments)

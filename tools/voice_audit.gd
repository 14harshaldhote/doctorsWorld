extends "res://tools/voice_lines.gd"
## Plays parts of the game the way a person might (different replies,
## doing well and badly, quick and slow) and sorts every line asked to be
## read aloud by how it would sound:
##
##   whole    one recorded take
##   name     a recorded take with the player's name put in
##   pieces   recorded words joined around a number, or sentences joined
##   device   no recording: the phone's own reading voice
##
##   godot --headless --path . -s res://tools/voice_audit.gd -- day3 [OUT.json]
##   godot --headless --path . -s res://tools/voice_audit.gd -- all [OUT.json]
##
## "all" plays everything tools/voice_lines.gd plays: the whole test suite
## (every day, evenings, the phone, parties) and the extra operation runs.

const PACES := [0.12, 0.3, 0.55, 0.9]


func _run_all() -> void:
	var args := OS.get_cmdline_user_args()
	Speech.listening = true
	Speech.heard = {}
	VoiceBank.reset()
	if "day3" in args:
		await _day3()
	if "all" in args:
		_run_suite()
		await _extra_runs()
		await _day3()
	var report := _sort(Speech.heard)
	var out := ""
	for argument in args:
		if argument.ends_with(".json"):
			out = argument
	if not out.is_empty():
		var file := FileAccess.open(out, FileAccess.WRITE)
		file.store_string(JSON.stringify(report, "\t"))
		file.close()
	for kind: String in ["whole", "name", "pieces", "device"]:
		print("%-7s %d" % [kind, (report[kind] as Array).size()])
	for kind: String in ["device", "pieces"]:
		for line: String in (report[kind] as Array).slice(0, 60):
			print("  %s  %s" % [kind, line])
	quit()


## Day 3 from the morning to his mother after, every way it can go.
func _day3() -> void:
	var tones := [
		["Ask Rohit", "Allergies", "Ask about the exam", "Explain", "Be straight", "Hold firm", "Honest", "Plain", "Own it"],
		["Explain", "Wait and see", "Soften", "Deflect", "Defend", "Doubt"],
		[],
	]
	for quality: String in QUALITIES:
		for picks: Array in tones:
			for pace: float in PACES:
				_whole_theatre_day(quality, picks, pace)
				await process_frame


func _whole_theatre_day(quality: String, picks: Array, pace: float) -> void:
	var doctor := PlayerProfile.new()
	doctor.name = "Asha Verma"
	doctor.day = 3
	doctor.opening_seen = true
	doctor.created = true
	var theatre := Theatre.new(doctor)
	root.add_child(theatre)
	var ended := [false]
	theatre.day_finished.connect(func() -> void: ended[0] = true)
	var bot := AutoPlayer.new()
	bot.quality = quality
	bot.pace = pace
	Autoplay.until(theatre, func() -> bool: return ended[0], Autoplay.pick_tones(picks), bot, 900.0)
	theatre.free()


## Each heard line by how it sounds, as "who: text".
func _sort(heard: Dictionary) -> Dictionary:
	var report := {"whole": [], "name": [], "pieces": [], "device": []}
	var keys := heard.keys()
	keys.sort()
	for key: String in keys:
		var parts := key.split("\t", true, 1)
		if parts.size() < 2 or parts[0] == Speech.PLAYER or VoiceBank.normalize(parts[1]).is_empty():
			continue
		var found := VoiceBank.find(parts[0], parts[1])
		var line := "%s: %s" % [parts[0], parts[1]]
		var kind := "whole"
		if found.is_empty():
			kind = "device"
		elif found.size() > 1:
			kind = "name" if found.any(func(part: Dictionary) -> bool: return part.has("from")) and found.size() <= 3 else "pieces"
		(report[kind] as Array).append(line)
	return report

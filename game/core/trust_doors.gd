class_name TrustDoors
extends RefCounted
## Trust that opens and shuts doors (1.29.0, story/corridor.json "trust").
## Until now trust only nudged which colleague asked a favour. Now a
## colleague who trusts the doctor texts a heads-up on the morning of a
## crisis they can see coming (with the one thing worth remembering), comes
## running when a code blue is called, and covers when the doctor is late
## for them. One who doesn't gives a curt handover in the morning, and when
## two of them feel that way the administrator wants a word.
##
## The texts are noted in the record on the morning they're sent, so the
## phone shows them the same way every time, and a day played over sends
## them again. Every spoken line is said once a career.

## Counters: the last day someone covered, and the last curt handover.
const COVERED := "trust_cover_day"
const CURT := "trust_handover_day"
## Who counts for the administrator's word.
const STAFF := ["grace", "priya", "iyer", "tom", "sethi", "zoya", "khan"]


static func data() -> Dictionary:
	return Corridor.data().get("trust", {})


static func high() -> int:
	return int(data().get("high", 75))


static func low() -> int:
	return int(data().get("low", 35))


## The morning's texts: a heads-up about today's crisis from someone who
## trusts the doctor, and the administrator's word once two colleagues have
## given up on them. Noted in the record (the phone reads them from there).
static func morning(profile: PlayerProfile) -> void:
	var day := profile.day
	if Record.of_day(profile, day, "warn").is_empty():
		var crisis := Crises.for_day(profile, day)
		var options: Array = (data().get("warn", {}) as Dictionary).get(crisis, [])
		for index in options.size():
			var entry: Dictionary = options[index]
			var who := str(entry.get("from", ""))
			if profile.trust(who) >= high() and not profile.said_before(who, str(entry.get("text", ""))):
				profile.note_said(who, str(entry["text"]))
				Record.note(profile, "warn", {"w": crisis, "x": index})
				break
	if Record.last(profile, "hr").is_empty() and day >= int(Lives.data().get("first_day", 9)):
		var cold := STAFF.filter(func(who: String) -> bool: return profile.trust(who) <= low())
		if cold.size() >= 2:
			Record.note(profile, "hr", {"n": ",".join(PackedStringArray(cold))})


## The texts for the phone's last few days, as PhoneBook items.
static func items(profile: PlayerProfile) -> Array:
	var found: Array = []
	var first := maxi(1, profile.day - PhoneBook.WINDOW + 1)
	for entry: Dictionary in Record.between(profile, "warn", first, profile.day):
		var options: Array = (data().get("warn", {}) as Dictionary).get(str(entry.get("w", "")), [])
		var index := int(entry.get("x", -1))
		if index < 0 or index >= options.size():
			continue
		var text_entry: Dictionary = options[index]
		var who := str(text_entry.get("from", ""))
		var day := int(entry.get("d", 0))
		found.append(PhoneWriter.message("warn_%d" % day, who, who, str(text_entry.get("text", "")), day, 7 * 60 + 40))
	for entry: Dictionary in Record.between(profile, "hr", first, profile.day):
		var hr: Dictionary = data().get("hr", {})
		var day := int(entry.get("d", 0))
		found.append(PhoneWriter.message("hr_%d" % day, str(hr.get("from", "malhotra")), str(hr.get("from", "malhotra")),
			str(hr.get("text", "")), day, 11 * 60 + 5))
	return found


## Someone who trusts the doctor comes running to a code blue: [line, who],
## or [] (nobody does, or they've said all they have). The one who trusts
## the doctor most comes first.
static func code_line(profile: PlayerProfile) -> Array:
	var lines: Array = data().get("code", [])
	var order: Array = []
	for line: Dictionary in lines:
		var who := str(line.get("say", ""))
		if who not in order and profile.trust(who) >= high():
			order.append(who)
	order.sort_custom(func(a: String, b: String) -> bool: return profile.trust(a) > profile.trust(b))
	for who: String in order:
		for line: Dictionary in lines:
			var text := str(line.get("text", ""))
			if str(line.get("say", "")) == who and not profile.said_before(who, text):
				profile.note_said(who, text)
				return [text, who]
	return []


## The doctor is late for someone who trusts them: they cover (every few
## days at most). Their line, or "".
static func cover_line(profile: PlayerProfile, who: String) -> String:
	if profile.trust(who) < high():
		return ""
	var last := profile.count(COVERED)
	if last > 0 and profile.day - last < int(data().get("cover_every", 3)):
		return ""
	for line: Dictionary in (data().get("cover", {}) as Dictionary).get(who, []):
		var text := str(line.get("text", ""))
		if not profile.said_before(who, text):
			profile.note_said(who, text)
			profile.set_count(COVERED, profile.day)
			return text
	return ""


## A curt handover from someone here who has stopped trusting the doctor
## (every other morning at most): [line, who], or [].
static func handover(profile: PlayerProfile, here: Array) -> Array:
	var last := profile.count(CURT)
	if last > 0 and profile.day - last < int(data().get("handover_every", 2)):
		return []
	var lines: Dictionary = data().get("handover", {})
	for who: String in here:
		if profile.trust(who) > low():
			continue
		for line: Dictionary in lines.get(who, []):
			var text := str(line.get("text", ""))
			if not profile.said_before(who, text):
				profile.note_said(who, text)
				profile.set_count(CURT, profile.day)
				return [text, who]
	return []


## Who has a curt handover to give.
static func handover_people() -> Array:
	return (data().get("handover", {}) as Dictionary).keys()


## Every spoken line, for the voices and the checks: [{"say", "text"}].
static func every_line() -> Array:
	var found: Array = (data().get("code", []) as Array).duplicate()
	for key: String in ["cover", "handover"]:
		var by_who: Dictionary = data().get(key, {})
		for who: String in by_who:
			found.append_array(by_who[who])
	return found

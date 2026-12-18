class_name Families
extends RefCounted
## The families who come back (1.29.0, story/review.json "families"). Days
## after a death the doctor's call or a long wait caused, the administrator
## texts about a notice from the family. After a death nobody could have
## stopped, Grace passes on a thank-you anyway. Weeks after a code the doctor
## won, Priya has a wedding card or a box of sweets. Each text is chosen on
## the morning it arrives and noted in the record ("fam"), so the phone
## shows it the same way every time; one every few days at most, each text
## once a career.

const KIND := "fam"


static func data() -> Dictionary:
	return Review.data().get("families", {})


## The morning's family text, if one is due: the earliest death or save
## whose family is ready to write today (or a day or two ago), of a kind
## with a text left.
static func morning(profile: PlayerProfile) -> void:
	var day := profile.day
	if not Record.of_day(profile, day, KIND).is_empty():
		return
	var last := Record.last(profile, KIND)
	if not last.is_empty() and day - int(last.get("d", 0)) < int(Review.rule("family_gap", 4)):
		return
	var used := {}
	var sent := {}
	for entry: Dictionary in Record.between(profile, KIND, 0, day):
		used[str(entry.get("n", ""))] = true
		sent[str(entry.get("w", ""))] = int(sent.get(str(entry.get("w", "")), 0)) + 1
	var best := {}
	for candidate: Dictionary in _candidates(profile):
		var kind := str(candidate["kind"])
		var arrives := int(candidate["arrives"])
		if arrives > day or day - arrives > int(Review.rule("family_late", 3)) or used.has(str(candidate["name"])):
			continue
		if int(sent.get(kind, 0)) >= (data().get(kind, {}).get("texts", []) as Array).size():
			continue
		if best.is_empty() or arrives < int(best["arrives"]):
			best = candidate
	if best.is_empty():
		return
	Record.note(profile, KIND, {"w": str(best["kind"]), "n": str(best["name"]), "x": int(sent.get(str(best["kind"]), 0))})


## Every family that could write: [{"kind", "name", "arrives"}].
static func _candidates(profile: PlayerProfile) -> Array:
	var found := []
	for entry: Dictionary in profile.record:
		var what := str(entry.get("k", ""))
		var name := str(entry.get("n", ""))
		if name.is_empty():
			continue
		var kind := ""
		if what == "death":
			var fault := str(entry.get("x", ""))
			for each: String in ["notice", "thanks"]:
				if fault in (data().get(each, {}).get("faults", []) as Array):
					kind = each
		elif what == "code" and int(entry.get("s", 0)) == 1:
			kind = "saved"
		if kind.is_empty():
			continue
		var delay: Array = data().get(kind, {}).get("delay", [5, 10])
		var roll := absi(("family|%s|%d|%d" % [name, int(entry.get("d", 0)), ShiftDay.hospital_seed(profile)]).hash())
		var wait := int(delay[0]) + roll % maxi(1, int(delay[1]) - int(delay[0]) + 1)
		found.append({"kind": kind, "name": name, "arrives": int(entry.get("d", 0)) + wait})
	return found


## The texts for the phone's last few days, as PhoneBook items.
static func items(profile: PlayerProfile) -> Array:
	var found: Array = []
	var at := _minutes(str(Review.rule("family_at", "12:40")))
	for entry: Dictionary in Record.between(profile, KIND, maxi(1, profile.day - PhoneBook.WINDOW + 1), profile.day):
		var kind: Dictionary = data().get(str(entry.get("w", "")), {})
		var texts: Array = kind.get("texts", [])
		var index := int(entry.get("x", -1))
		if index < 0 or index >= texts.size():
			continue
		var who := str(kind.get("from", "grace"))
		var day := int(entry.get("d", 0))
		var text := str(texts[index]).replace("{name}", str(entry.get("n", "")))
		found.append(PhoneWriter.message("fam_%d" % day, who, who, text, day, at))
	return found


static func _minutes(clock: String) -> int:
	var parts := clock.split(":")
	return int(parts[0]) * 60 + int(parts[1]) if parts.size() == 2 else 12 * 60

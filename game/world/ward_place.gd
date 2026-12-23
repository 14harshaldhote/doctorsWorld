class_name WardPlace
extends RefCounted
## Keeps the doctor's place in the middle of a day on the ward (Bookmark)
## and puts the ward back as it was when the game is opened again (1.39.0).

const BOOK := "return"
## The lines used, so none comes round before the others (PlayerProfile.heard).
const HEARD := "carry"
## The day's own tallies, kept as they are.
const TALLIES := ["done_beats", "results", "shift_xp", "late_beats", "casualty_xp", "_streak", "_streak_at",
	"_shift_over_said", "_diverted_day", "_paged_at"]


## True when the doctor is free: walking about, with nobody's talk, card,
## fall or trolley in the middle of something.
static func quiet(ward: Ward) -> bool:
	return ward.mode == "walk" and ward.place in ["ward", "casualty"] and ward.beat_index >= 0 \
		and ward.beat_index < ward.beats.size() and ward.beat().has("go") and _nothing_open(ward)


static func _nothing_open(ward: Ward) -> bool:
	return ward.view == null and ward.panel == null and ward.family == null and ward.code_patient == null \
		and ward.run_patient == null and ward._run_due == null and ward.door_crowd == null and ward._deaths.is_empty() \
		and not ward.story.is_playing() and ward.feelings.side.is_empty() and ward.feelings.moments.is_empty()


## Keeps the place now. between: a part of the story is over and the next
## hasn't begun (else the doctor is walking to it). False when this isn't a
## moment to come back to: the last mark stays.
static func keep(ward: Ward, between: bool = false) -> bool:
	if not (_nothing_open(ward) if between else quiet(ward)):
		return false
	var notes := {"plan": plan(ward), "next": ward.beat_index + (1 if between else 0), "walking": not between,
		"place": ward.place, "people": _people(ward), "shift": ShiftKeeper.freeze(ward.shift),
		"stress": ward.senses.stress, "tired": ward.senses.tired}
	for tally: String in TALLIES:
		var value: Variant = ward.get(tally)
		if typeof(value) == TYPE_ARRAY:
			var plain := []
			plain.assign(value)
			value = plain.duplicate(true)
		notes[tally] = value
	Bookmark.keep(ward.profile, notes)
	return true


## The day's parts by name: the same day of the same game has the same ones.
static func plan(ward: Ward) -> Array:
	return ward.beats.map(func(entry: Dictionary) -> String: return "%s|%s" % [entry.get("id", ""), entry.get("talk", "")])


## Who is where: the place each was put in, and for those on their feet the
## spot they stand on (or are walking to) and what is in their hands.
static func _people(ward: Ward) -> Dictionary:
	var found := {}
	for id: String in ["you"] + ward.people.keys():
		var rig := ward.rig_for(id)
		if not rig.visible:
			continue
		var entry := {"where": ward.you_where if id == "you" else str(ward.people[id].get("where", ""))}
		if not rig.lying and not rig.sitting:
			var at := rig.position
			if ward._routes.has(id):
				var path: Array = Array(ward._routes[id]["path"])
				var last: Variant = path.back() if not path.is_empty() else null
				if last is Vector2:
					at = Vector3(last.x, at.y, last.y)
				elif last is Vector3:
					at = last
			entry["at"] = at
			entry["turn"] = rig.rotation.y
		for side: String in ["L", "R"]:
			if not rig.held(side).is_empty():
				entry["hold" + side] = rig.held(side)
		found[id] = entry
	return found


## Puts the ward back as the mark has it, over a morning already set up.
## False when the mark doesn't fit today: the caller starts the day.
static func carry_on(ward: Ward, mark: Dictionary) -> bool:
	var notes: Dictionary = mark.get("ward", {})
	if notes.get("plan") != plan(ward) or typeof(notes.get("next")) != TYPE_INT or typeof(notes.get("people")) != TYPE_DICTIONARY:
		return false
	var next := int(notes["next"])
	if next < 0 or next > ward.beats.size():
		return false
	for tally: String in TALLIES:
		if typeof(notes.get(tally)) != typeof(ward.get(tally)):
			return false
	var profile := ward.profile
	profile.go_back(mark["snap"])
	var shift: ShiftSim = null
	if not (notes.get("shift", {}) as Dictionary).is_empty():
		shift = ShiftKeeper.thaw(notes["shift"], profile)
		if shift == null:
			return false
	ward.shift = shift
	for tally: String in TALLIES:
		var now: Variant = ward.get(tally)
		if typeof(now) == TYPE_ARRAY:
			(now as Array).assign(notes[tally])
		else:
			ward.set(tally, notes[tally])
	ward.senses.stress = float(notes.get("stress", 0.0))
	ward.senses.tired = float(notes.get("tired", 0.0))
	_put_people(ward, notes["people"])
	ward.carried = {"walking": bool(notes.get("walking", false)), "place": str(notes.get("place", "ward")),
		"paged": int(notes["_paged_at"])}
	# The same part again when the doctor was on the way to it, else the next.
	ward.beat_index = next - 1
	return true


static func _put_people(ward: Ward, people: Dictionary) -> void:
	for id: String in ward.people:
		if not people.has(id):
			ward.put(id, "off")
	for id: Variant in people:
		var rig := ward.rig_for(str(id))
		if rig == null:
			continue
		var entry: Dictionary = people[id]
		var where := str(entry.get("where", ""))
		if where.is_empty():
			rig.visible = true
		else:
			ward.put(str(id), where)
		if entry.get("at") is Vector3:
			rig.position = entry["at"]
			rig.rotation.y = float(entry.get("turn", rig.rotation.y))
		for side: String in ["L", "R"]:
			if entry.has("hold" + side):
				rig.hold(str(entry["hold" + side]), side)


## The small line on the card, one the career hasn't had lately.
static func line(profile: PlayerProfile) -> String:
	var lines: Array = StoryBook.chapter(BOOK).get("carry", [])
	if lines.is_empty():
		return ""
	var used := profile.heard_list(HEARD)
	var fresh := lines.filter(func(text: String) -> bool: return text not in used)
	var picked := ""
	if fresh.is_empty():
		# All used: the one heard longest ago.
		for text: Variant in used:
			if text in lines:
				picked = str(text)
				break
	else:
		picked = str(fresh[absi(hash("%d|%d" % [profile.day, profile.minutes])) % fresh.size()])
	profile.note_heard(HEARD, [picked])
	return picked

class_name Spills
extends RefCounted
## A doctor who barely slept knocks things over (stage 29, physics): the
## chai and the files on the nurses' station, the tray and the files on
## casualty's triage desk. Each is a LooseProp, held still where it was put
## until the doctor walks too close on a tired day; then it falls for real.
##
## Rules: only when tired (Life.tremor at least TIRED_FROM), at most once a
## day, a roll each time the doctor comes within REACH of something (more
## likely the more tired), from the day's own stream, so a day played again
## spills the same way. Everything is back in its place the next morning.
##
## What the nurses say is in story/physics.json: each line once in a
## career (PlayerProfile.fresh_telling), then only the narration.

const TIRED_FROM := 0.45
const REACH := 0.9
const MOST_A_DAY := 1

## {prop: LooseProp, place: "ward" | "casualty"}
var props: Array[Dictionary] = []
var spilled := 0
var _near := {}
var _rng := SeededRandom.new(1)


static func data() -> Dictionary:
	return StoryBook.chapter("physics")


## The chance of a spill on one pass, at a tiredness from 0 to 1.
static func chance(tired: float) -> float:
	if tired < TIRED_FROM:
		return 0.0
	return clampf(0.3 + 0.5 * tired, 0.0, 0.8)


## A new morning: everything back in its place, and the day's own luck.
func new_day(day: int, hospital: int) -> void:
	spilled = 0
	_near.clear()
	_rng = SeededRandom.new(absi(hash("spill|%d|%d" % [hospital, day])) % 1000003 + 1)
	for entry in props:
		var prop: LooseProp = entry["prop"]
		if is_instance_valid(prop) and prop.is_inside_tree():
			prop.put_back()


func track(prop: LooseProp, place: String) -> void:
	props.append({"prop": prop, "place": place})


## Called while the doctor walks: the thing knocked over this step, or null.
func check(tired: float, at: Vector3, place: String) -> LooseProp:
	if spilled >= MOST_A_DAY or tired < TIRED_FROM:
		return null
	for entry in props:
		var prop: LooseProp = entry["prop"]
		if str(entry["place"]) != place or not is_instance_valid(prop) or prop.knocked or not prop.visible \
				or not prop.is_inside_tree():
			continue
		var key := prop.get_instance_id()
		var close := Vector2(prop.global_position.x - at.x, prop.global_position.z - at.z).length() < REACH
		if not close:
			_near.erase(key)
			continue
		if _near.has(key):
			continue
		# One roll each time the doctor comes near, not one a frame.
		_near[key] = true
		if _rng.chance(chance(tired)):
			spilled += 1
			return prop
	return null


## The toast for a spill and the line said with it: [text, say] where say
## is [line, who] (empty when the line isn't spoken). who_here: the nurses
## around to say it, first choice first.
static func told(profile: PlayerProfile, kind: String, place: String, who_here: Array) -> Array:
	var book := data()
	var narration := str((book.get("spill_text", {}) as Dictionary).get(kind, ""))
	var spills: Dictionary = book.get("spills", {})
	if place == "casualty":
		var lines: Array = (book.get("casualty", {}) as Dictionary).get(kind, [])
		var fresh := profile.fresh_telling("triage_nurse", lines) if profile != null else ""
		if fresh.is_empty():
			return ["%s %s" % [narration, str(book.get("spill_quiet", ""))], []]
		return ["%s %s" % [narration, fresh], []]
	for who: String in who_here:
		var theirs := []
		for entry: Dictionary in spills.get(kind, []):
			if str(entry.get("say", "")) == who:
				theirs.append(str(entry.get("text", "")))
		var line := profile.fresh_telling(who, theirs) if profile != null else ""
		if not line.is_empty():
			var name := str((book.get("names", {}) as Dictionary).get(who, who.capitalize()))
			return ["%s %s: \"%s\"" % [narration, name, line], [line, who]]
	return ["%s %s" % [narration, str(book.get("spill_quiet", ""))], []]


## Every line a nurse says over a spill, as {who, text}, for the voices.
static func spoken_lines() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for kind: String in data().get("spills", {}):
		for entry: Variant in data()["spills"][kind]:
			if typeof(entry) == TYPE_DICTIONARY:
				found.append({"who": str(entry["say"]), "text": str(entry["text"])})
	return found

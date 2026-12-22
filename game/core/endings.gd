class_name Endings
extends RefCounted
## How a career can end (1.33.0). Day 28, the last written day, closes with
## a verdict read from the record (judge): a careless, dangerous career is
## shown the door by Mrs. Rajan; any other gets Dr. Kapoor's CarePlus offer,
## with a third answer, going back to Ward 4, for a doctor the ward trusts.
## Staying keeps the chair and the Chief years go on; the other three end
## the career with a page written from its record (epilogue), the ending is
## kept for good (Legacy) and a second career finds the old diary in its
## locker.
##
## The rules and words are in story/legacy.json; the two talks in
## story/endings.json.

const BOOK := "legacy"
## The day the verdict comes.
const DAY := 28
## Endings that close the career.
const FINAL := ["careplus", "ward", "door"]
const FLAG := "ending_"
## Set by judge for the day's beats and the offer's answers.
const DOOR := "verdict_door"
const WARD_OK := "verdict_ward_ok"


static func book() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func rule(key: String, fallback: Variant) -> Variant:
	return (book().get("judge", {}) as Dictionary).get(key, fallback)


static func ids() -> Array:
	return book().get("order", [])


static func ending(id: String) -> Dictionary:
	var found: Variant = (book().get("endings", {}) as Dictionary).get(id)
	return found if found is Dictionary else {}


static func title(id: String) -> String:
	return str(ending(id).get("title", ""))


static func hint(id: String) -> String:
	return str(ending(id).get("hint", ""))


## The ending this career chose ("" before the verdict).
static func chosen(profile: PlayerProfile) -> String:
	for id: String in ids():
		if profile.has_flag(FLAG + id):
			return id
	return ""


static func is_final(id: String) -> bool:
	return id in FINAL


## True once the career has ended (a final ending chosen or given).
static func career_over(profile: PlayerProfile) -> bool:
	return is_final(chosen(profile))


## How much harm the record holds: deaths that were the doctor's own call
## weigh most, then patients left waiting too long, then the marks wrong
## calls in a crisis left behind.
static func harm(profile: PlayerProfile) -> int:
	var marks := Record.between(profile, "mark", 0, 1000000).size()
	return profile.count("deaths_you") * int(rule("harm_you", 3)) + profile.count("deaths_wait") * int(rule("harm_wait", 1)) \
		+ marks * int(rule("harm_mark", 3))


## The average trust of some people (each at 50 until met).
static func trust_of(profile: PlayerProfile, people: Array) -> float:
	if people.is_empty():
		return 50.0
	var total := 0
	for who: String in people:
		total += profile.trust(who, 50)
	return float(total) / people.size()


## Reads the record for the verdict, until an ending is chosen: sets
## verdict_door (shown the door) and verdict_ward_ok (Ward 4 trusts the
## doctor enough to have them back).
static func judge(profile: PlayerProfile) -> void:
	if not chosen(profile).is_empty():
		return
	var hurt := harm(profile)
	var cold := trust_of(profile, rule("trust_of", [])) < float(rule("cold_trust", 40))
	var door := hurt >= int(rule("door_harm", 30)) or (cold and hurt >= int(rule("door_harm_cold", 18)))
	profile.set_flag(DOOR, door)
	var ward := not door and trust_of(profile, rule("ward_of", [])) >= float(rule("ward_trust", 65)) \
		and profile.count("deaths_you") <= int(rule("ward_most_you", 2))
	profile.set_flag(WARD_OK, ward)


## The page an ending leaves: its opening, what the record says, what came
## after, and its last line.
static func epilogue(profile: PlayerProfile, id: String) -> Array[String]:
	var told := ending(id)
	var lines: Array[String] = []
	if told.is_empty():
		return lines
	lines.append(str(told.get("open", "")))
	lines.append_array(_from_record(profile))
	for line: Variant in told.get("later", []):
		lines.append(str(line))
	if told.has("close"):
		lines.append(str(told["close"]))
	return lines.filter(func(line: String) -> bool: return not line.is_empty())


static func _from_record(profile: PlayerProfile) -> Array[String]:
	var words: Dictionary = book().get("record", {})
	var found: Array[String] = []
	var codes := profile.count("codes_saved")
	if codes > 0:
		found.append(_fill(words, "codes" if codes > 1 else "codes_one", {"codes": codes}))
	var seen := profile.count("casualty_seen")
	if seen > 0:
		found.append(_fill(words, "casualty", {"seen": seen, "right": profile.count("casualty_right")}))
	var mine := profile.wall.filter(func(entry: Dictionary) -> bool: return str(entry.get("fault", "")) == "you")
	if mine.is_empty():
		found.append(_fill(words, "wall_none", {}))
	elif mine.size() == 1:
		found.append(_fill(words, "wall_one", {"name": str(mine[0].get("full", ""))}))
	else:
		found.append(_fill(words, "wall_many", {"deaths": profile.wall.size(), "name": str(mine[0].get("full", ""))}))
	var nick := Nickname.current(profile)
	if not nick.is_empty():
		found.append(_fill(words, "nick", {"nick": nick}))
	var best := ""
	for who: String in ["grace", "iyer", "priya", "tom", "zoya", "malhotra"]:
		if profile.relationships.has(who) and (best.is_empty() or profile.trust(who) > profile.trust(best)):
			best = who
	if not best.is_empty():
		found.append(_fill(words, "trusted", {"person": short_name(best)}))
	var won := profile.count("rival_won")
	var lost := profile.count("rival_lost")
	if won != lost:
		found.append(_fill(words, "varun_won" if lost > won else "varun_lost", {}))
	# One small thing only this career did, and what was said at the door.
	var odd: Dictionary = words.get("odd", {})
	for counter: String in odd:
		if profile.count(counter) > 0:
			found.append(str(odd[counter]))
			break
	var answers: Dictionary = words.get("answers", {})
	for flag: String in answers:
		if profile.has_flag(flag):
			found.append(str(answers[flag]))
	return found


static func _fill(words: Dictionary, key: String, values: Dictionary) -> String:
	var text := str(words.get(key, ""))
	for name: String in values:
		text = text.replace("{%s}" % name, str(values[name]))
	return text


## How the epilogue names a colleague.
static func short_name(who: String) -> String:
	return {"grace": "Grace", "iyer": "Dr. Iyer", "priya": "Priya", "tom": "Tom", "zoya": "Zoya",
		"malhotra": "Mr. Malhotra"}.get(who, who.capitalize())

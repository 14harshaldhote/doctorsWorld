class_name Lessons
extends RefCounted
## Zoya's lessons (Drills.planned): from Day 18, before every seventh day,
## Zoya asks the doctor to teach her one thing properly at the plastic
## patient in the skills lab. Each lesson is a crisis puzzle the doctor
## answers for her: two questions, the facts on a card, her reaction to
## each answer. What is taught is in story/teach.json; what she says is
## under "teach_<lesson>" in story/crisis_lines.json. Teaching her well or
## badly is kept as a flag ("zoya_taught_<lesson>" or
## "zoya_mistaught_<lesson>").

const PREFIX := "teach_"
const ACTOR := "zoya"


static func book() -> Dictionary:
	return StoryBook.chapter("teach")


static func ids() -> Array:
	return book().get("order", [])


static func lesson(id: String) -> Dictionary:
	var found: Variant = (book().get("lessons", {}) as Dictionary).get(id)
	return found if found is Dictionary else {}


## The crisis id for a lesson ("teach_airway").
static func crisis_id(id: String) -> String:
	return PREFIX + id


static func is_lesson(crisis: String) -> bool:
	return crisis.begins_with(PREFIX)


## Which lesson this is (1 to 6).
static func number(id: String) -> int:
	return ids().find(id) + 1


## The lesson as Crises builds a crisis.
static func build(crisis: String, dice: SeededRandom) -> Dictionary:
	var id := crisis.trim_prefix(PREFIX)
	var written := lesson(id)
	if written.is_empty():
		return {}
	var facts: Array[String] = []
	for fact: Variant in written.get("facts", []):
		facts.append(str(fact))
	var steps: Array[Dictionary] = []
	var index := 0
	for step: Dictionary in written.get("steps", []):
		index += 1
		var options := []
		var choices: Dictionary = step.get("options", {})
		for option_id: String in choices:
			options.append(Crises._opt(option_id, str(choices[option_id])))
		steps.append(Crises._one(dice, "s%d" % index, str(step.get("prompt", "")), options, str(step.get("answer", "")),
			{"why": str(step.get("why", "")), "good": str(step.get("why", "")), "explain": step.get("explain", {})}))
	return {"title": "Teaching Zoya: %s" % str(written.get("title", "")), "spot": "Skills lab",
		"card": "Lesson %d of %d" % [number(id), ids().size()], "facts": facts, "steps": steps, "actor": ACTOR}


## The flag a finished lesson leaves.
static func flag_for(id: String, taught_well: bool) -> String:
	return ("zoya_taught_" if taught_well else "zoya_mistaught_") + id


## The odd thing about the plastic patient on the drill card before a day,
## or "" (Zoya practises on it at night; nobody ever says so).
static func oddity(day: int) -> String:
	return str((book().get("oddities", {}) as Dictionary).get(str(day), ""))

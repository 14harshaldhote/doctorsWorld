class_name Aloud
extends RefCounted
## Which lines people say out loud, and which are only written (1.45.0).
##
## With everything spoken, an ordinary day had over seven minutes of talking
## in it, and most of that was trainers counting stitches. So by default
## ("Highlights") the voices keep what is worth hearing: how someone opens a
## talk, the answer to what you have just said, short lines and jokes,
## warnings, emergencies, and the big scenes from start to end. The rest
## shows at once, quick to read. The setting "Voices" brings everything back,
## or turns all of it off.

## A line in a talk this short is said, whoever says it.
const SHORT := 10
## In a task: orders and praise ("Good. Now soap."), never the counting.
const ORDER := 6
## A warning is heard, unless it is a lecture.
const WARNING := 14
## A patient's answers: the first one is heard whatever its length.
const ANSWER := 12
## Letters a second for a line that is only written. Somebody who reads
## faster taps once.
const WRITTEN_SPEED := 130.0

## Whole chapters where every word counts: the first day, the long stories,
## the evenings with somebody, the calls at two in the morning, the endings.
const WHOLE := ["opening", "day1", "endings", "threads", "thread_talks", "after_hours", "envelope", "codes",
	"night_calls", "room_zero"]


## True when only the highlights are said.
static func brief() -> bool:
	return GameSettings.current.highlights


## A line in a talk. opens: this person's first line in it. replies: it
## answers what the doctor has just said. whole: a scene that is heard from
## start to end, or a line marked "aloud" in the story file.
static func talk(text: String, opens: bool, replies: bool, whole: bool) -> bool:
	return not brief() or opens or replies or whole or words(text) <= SHORT


## A trainer's line during a task. ends: the last word on how it went.
static func task(text: String, warns: bool, ends: bool) -> bool:
	if not brief():
		return true
	var length := words(text)
	if warns or ends:
		return length <= WARNING
	return length <= ORDER and not _explains(text)


## Somebody shouting orders in an emergency: how it starts, and anything
## that can be shouted.
static func urgent(text: String, first: bool) -> bool:
	return not brief() or first or words(text) <= WARNING


## A patient's answer to a question at the bedside.
static func answer(text: String, first: bool) -> bool:
	return not brief() or first or words(text) <= ANSWER


## How many words a line has.
static func words(text: String) -> int:
	return text.split(" ", false).size()


## How fast a line that nobody says shows itself.
static func written_speed(usual: float) -> float:
	return WRITTEN_SPEED if brief() else usual


## "2 stitches. 3 stitches." and "Scalpel. Yes: cut through skin." The eye
## sees them, the ear is spared.
static func _explains(text: String) -> bool:
	if text.contains(": "):
		return true
	for letter in text:
		if letter >= "0" and letter <= "9":
			return true
	return false


## Marks every line of a chapter to be heard whole (StoryBook, on loading).
static func mark(what: Variant) -> void:
	if typeof(what) == TYPE_ARRAY:
		for item: Variant in what:
			mark(item)
	elif typeof(what) == TYPE_DICTIONARY:
		var step := what as Dictionary
		if step.has("say") and typeof(step.get("text")) == TYPE_STRING:
			step["aloud"] = true
		for item: Variant in step.values():
			mark(item)

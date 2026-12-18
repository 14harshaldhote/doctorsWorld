class_name Doors
extends RefCounted
## Doors that close (1.29.0, story/doors.json): the three biggest answers in
## the written story shut a later scene for good. When the Chief's hard call
## a door names comes round and the door's condition holds, the door's scene
## plays instead of the call's own: Dr. Rao doesn't come back to teach after
## the swab lie, Dr. Saxena asks for the "known complication" form after
## Mrs. Sinha was covered up, Grace arranges her own cover after the agency
## nurses broke the strike. The record keeps which door closed, for the
## day's diary page.

const BOOK := "doors"
## The record entry for a door that closed: {"w": id}.
const KIND := "door"


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func all() -> Dictionary:
	return data().get("doors", {})


## The door that shuts this conversation for this career, or "".
static func swap(profile: PlayerProfile, key: String) -> String:
	for id: String in all():
		var door: Dictionary = all()[id]
		if str(door.get("closes", "")) == key and PhoneBook.holds(profile, str(door.get("if", "-"))):
			return id
	return ""


## The scene a door plays instead.
static func steps(id: String) -> Array:
	return ((all().get(id, {}) as Dictionary).get("steps", []) as Array).duplicate(true)


## The door's scene has started: the record keeps it (once a day).
static func closed(profile: PlayerProfile, id: String) -> void:
	for entry: Dictionary in Record.of_day(profile, profile.day, KIND):
		if str(entry.get("w", "")) == id:
			return
	Record.note(profile, KIND, {"w": id})


## Whether a door has closed in this career.
static func has_closed(profile: PlayerProfile, id: String) -> bool:
	return not Record.between(profile, KIND, 0, 1000000).filter(func(entry: Dictionary) -> bool:
		return str(entry.get("w", "")) == id).is_empty()


## The diary's sentence for a door that closed on a day, or "".
static func diary_line(profile: PlayerProfile, day: int) -> String:
	for entry: Dictionary in Record.of_day(profile, day, KIND):
		var line := str((all().get(str(entry.get("w", "")), {}) as Dictionary).get("diary", ""))
		if not line.is_empty():
			return line
	return ""


## Every spoken line, for the voice checks: [{who, text}].
static func every_line() -> Array:
	var found := []
	var walk := func(item: Variant, again: Callable) -> void:
		if item is Dictionary:
			var line: Dictionary = item
			if line.has("say") and line.has("text"):
				found.append({"who": str(line["say"]), "text": str(line["text"])})
			for value: Variant in line.values():
				again.call(value, again)
		elif item is Array:
			for value: Variant in item:
				again.call(value, again)
	for id: String in all():
		walk.call(all()[id].get("steps", []), walk)
	return found

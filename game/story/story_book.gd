class_name StoryBook
extends RefCounted
## Loads the story files in res://story: the cast (cast.json) and the
## conversations and scenes (one JSON file per chapter).
##
## Writing a new conversation means editing a JSON file, not code. Each
## conversation is a list of steps; see StoryRunner for what a step can be.

const FOLDER := "res://story"
## Story files that hold rules and data, not conversations.
const RULE_BOOKS := ["cast.json", "phone.json", "patients.json", "mistakes.json", "feelings.json", "songs.json", "arcs.json",
	"life.json", "nights.json", "after_hours.json", "physics.json", "diary.json", "corridor.json", "triggered.json", "review.json",
	"firsts.json", "envelope.json", "doors.json", "stakes.json", "ward_group.json", "confessions.json", "night_calls.json",
	"invitations.json", "codes.json", "teach.json",
	"callouts.json", "asides.json", "legacy.json", "goals.json", "seasons.json", "echoes.json",
	"bedside.json", "room_zero.json", "donor.json", "quiet.json", "team.json", "table.json", "inside.json", "return.json",
	"threads.json", "thread_talks.json", "files.json", "heart.json", "walks.json", "moods.json",
	"spine.json", "web.json", "storyteller.json", "chase.json"]

static var _cache := {}


## The cast: id -> {name, role, voice, trust}. "you" is the player.
static func cast() -> Dictionary:
	return chapter("cast")


## A whole chapter file, for example chapter("day1") -> {conversation id: steps}.
static func chapter(chapter_name: String) -> Dictionary:
	if not _cache.has(chapter_name):
		_cache[chapter_name] = _read(FOLDER.path_join(chapter_name + ".json"))
		if chapter_name in Aloud.WHOLE:
			Aloud.mark(_cache[chapter_name])
	return _cache[chapter_name]


## One conversation's steps, or [] if it does not exist.
static func conversation(chapter_name: String, id: String) -> Array:
	var found: Variant = chapter(chapter_name).get(id)
	return found if typeof(found) == TYPE_ARRAY else []


## Every chapter file in the story folder except the cast and the phone
## (phone.json is messages and calls, read by PhoneBook, not conversations),
## and the rule books: patients, mistakes, feelings, songs and arcs.
static func chapter_names() -> PackedStringArray:
	var names := PackedStringArray()
	for file in DirAccess.get_files_at(FOLDER):
		# Exported games list "file.json.remap" style names for some files.
		var plain := file.trim_suffix(".remap")
		if plain.ends_with(".json") and plain not in RULE_BOOKS:
			names.append(plain.get_basename())
	names.sort()
	return names


## Every line spoken in the conversations, by who says it: {who, text},
## where "you" is the player (their lines and the replies they can pick).
## Text still holds {called} and the like. The after-hours talks are in
## twice, once for each side of the story (AfterHours), with their people
## and words filled in.
static func spoken_lines() -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	for chapter_name in chapter_names():
		var book := chapter(chapter_name)
		for id: String in book:
			_collect_lines(book[id], lines)
	var seen := {}
	var both: Dictionary = AfterHours.every_talk()
	for on_side: String in both:
		var found: Array[Dictionary] = []
		_collect_lines(both[on_side], found)
		for line: Dictionary in found:
			var key := "%s|%s" % [line["who"], line["text"]]
			if not seen.has(key):
				seen[key] = true
				lines.append(line)
	return lines


## Every {"say", "text"} line in some piece of a rule book, as {who, text}
## (for the voices; e.g. lines_in(chapter("physics")["bumps"])).
static func lines_in(item: Variant) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	_collect_lines(item, lines)
	return lines


## The words of the lines one person says in a list of {"say", "text"}
## entries.
static func said_by(entries: Array, who: String) -> Array:
	var found := []
	for entry: Variant in entries:
		if entry is Dictionary and str((entry as Dictionary).get("say", "")) == who:
			found.append(str(entry.get("text", "")))
	return found


static func _collect_lines(item: Variant, lines: Array[Dictionary]) -> void:
	if item is Array:
		for step: Variant in item:
			_collect_lines(step, lines)
	elif item is Dictionary:
		if item.has("say") and item.has("text"):
			lines.append({"who": str(item["say"]), "text": str(item["text"])})
		for key: String in item:
			if key == "choose" and item[key] is Array:
				for option: Variant in item[key]:
					if option is Dictionary and (option as Dictionary).has("text"):
						lines.append({"who": "you", "text": str(option["text"])})
					_collect_lines(option, lines)
			elif item[key] is Array or item[key] is Dictionary:
				_collect_lines(item[key], lines)


static func _read(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("Story file missing or empty: %s" % path)
		return {}
	var json := JSON.new()
	if json.parse(text) != OK:
		push_error("Story file %s line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	if typeof(json.data) != TYPE_DICTIONARY:
		push_error("Story file %s must hold an object" % path)
		return {}
	return json.data

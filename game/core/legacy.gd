class_name Legacy
extends RefCounted
## What outlives a career (1.33.0): the endings found in every career on
## this device, and the diaries of careers that ended or were left behind,
## so the next doctor finds the last one's diary in their locker.
##
## Kept in its own small file next to the save (never inside a career's
## save, so starting a new career cannot lose it), written to a temporary
## file first and sealed like the save, so an edited file is simply ignored.

const VERSION := 1
## Careers kept, newest last.
const MOST_CAREERS := 3
## Diary pages kept from each career, the last ones.
const MOST_PAGES := 120
const MOST_PAGE_TEXT := 2400
## A flag on a new career whose locker holds an old diary.
const OLD_DIARY := "old_diary"

static var path := "user://legacy.json"


## Everything kept: {"endings": [...], "careers": [...]}. Empty lists when
## there is no file, or it was damaged or edited.
static func data() -> Dictionary:
	var empty := {"endings": [], "careers": []}
	if not FileAccess.file_exists(path):
		return empty
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return empty
	var raw: Dictionary = json.data
	var body := raw.duplicate()
	body.erase("seal")
	if str(raw.get("seal", "")) != _seal(body):
		return empty
	var made := {"endings": [], "careers": []}
	for id: Variant in raw.get("endings", []):
		if typeof(id) == TYPE_STRING and str(id) in Endings.ids() and id not in made["endings"]:
			made["endings"].append(str(id))
	for career: Variant in raw.get("careers", []):
		if typeof(career) == TYPE_DICTIONARY:
			made["careers"].append(career)
	return made


static func _write(made: Dictionary) -> void:
	var body := {"version": VERSION, "endings": made.get("endings", []), "careers": made.get("careers", [])}
	# Sealed as it will read back (numbers come back from JSON as floats).
	body["seal"] = _seal(JSON.parse_string(JSON.stringify(body, "", true)))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(body, "\t", true))
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	DirAccess.rename_absolute(temporary, path)


static func _seal(body: Dictionary) -> String:
	var canonical := JSON.stringify(body, "", true)
	return (SaveStore.PEPPER + "|legacy|" + canonical).sha256_text()


static func endings_seen() -> Array:
	return data()["endings"]


## Notes an ending as found (once).
static func see(id: String) -> void:
	if id not in Endings.ids():
		return
	var made := data()
	if id in made["endings"]:
		return
	made["endings"].append(id)
	_write(made)


## Which career this is, so the same one is never kept twice.
static func identity(profile: PlayerProfile) -> String:
	return "%s|%d" % [profile.name, ShiftDay.hospital_seed(profile)]


## Keeps a career's diary as it ends or is left for a new one: its name,
## how far it got and how it ended ("" when it was simply left). Replaces an
## earlier copy of the same career.
static func keep_career(profile: PlayerProfile, ending: String = "") -> void:
	if profile == null or profile.name.is_empty() or profile.day <= 1:
		return
	var pages: Array = []
	for entry: Dictionary in Diary.pages(profile):
		pages.append({"d": int(entry.get("d", 0)), "t": str(entry.get("t", "")).left(MOST_PAGE_TEXT)})
	pages.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["d"]) < int(b["d"]))
	if pages.size() > MOST_PAGES:
		pages = pages.slice(pages.size() - MOST_PAGES)
	var made := data()
	var id := identity(profile)
	var careers: Array = made["careers"].filter(func(career: Dictionary) -> bool: return str(career.get("id", "")) != id)
	careers.append({"id": id, "name": profile.name, "title": Rank.title(profile.rank()), "day": profile.day,
		"ending": ending, "pages": pages})
	while careers.size() > MOST_CAREERS:
		careers.pop_front()
	made["careers"] = careers
	if not ending.is_empty() and ending not in made["endings"]:
		made["endings"].append(ending)
	_write(made)


## The latest career kept that isn't this one ({} for none).
static func last_career(profile: PlayerProfile = null) -> Dictionary:
	var mine := identity(profile) if profile != null else ""
	var careers: Array = data()["careers"]
	for index in range(careers.size() - 1, -1, -1):
		if str(careers[index].get("id", "")) != mine:
			return careers[index]
	return {}

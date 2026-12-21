class_name Seasons
extends RefCounted
## A Chief's year (1.33.0, story/seasons.json). From Day 43 the weeks follow
## the seasons in order (ChiefDays.YEAR): the rains, the outbreak they
## bring, festival week, exam season, the inspectors and the election, with
## ordinary weeks between. On a season's first day one scene plays at the
## desk at lunch: the first of the season's scenes this career hasn't heard,
## so a season brings something new for three years, then only its work.

const BOOK := "seasons"
const PREFIX := "season_"
## When a season's scene comes: lunch, between the morning's work and the
## afternoon's.
const AT := 12 * 60 + 20


static func scenes(event: String) -> Array:
	return ((StoryBook.chapter(BOOK) as Dictionary).get("scenes", {}) as Dictionary).get(event, [])


## The scene for a season's first day, or {} (an ordinary week, a day that
## isn't the first, or every scene of the season already heard).
static func beat(profile: PlayerProfile, day: int) -> Dictionary:
	if not ChiefDays.event_starts(profile, day):
		return {}
	var event := ChiefDays.event_for(profile, day)
	var list := scenes(event)
	for index in list.size():
		var scene: Dictionary = list[index]
		var lines: Array = scene["lines"]
		var opening: Dictionary = lines[0]
		if profile.said_before(str(opening["say"]), str(opening["text"])):
			continue
		var who := str(scene["with"])
		return {"id": "season", "row": str(scene["row"]), "go": "desk", "talk": "%s%s_%d" % [PREFIX, event, index],
			"with": who, "page": str(scene["page"]), "at": AT, "put": [[who, "desk:left"]], "put_end": [[who, "off"]]}
	return {}


## Puts the scene among the day's beats by its time: after the morning and
## anything earlier, before anything later.
static func place(found: Array[Dictionary], scene: Dictionary) -> void:
	var at := found.size()
	for index in range(1, found.size()):
		if int(found[index].get("at", 0)) > int(scene["at"]):
			at = index
			break
	found.insert(at, scene)


static func is_talk(key: String) -> bool:
	return key.begins_with(PREFIX)


## A scene's lines, by its talk key ("season_monsoon_1").
static func steps(key: String) -> Array:
	var rest := key.trim_prefix(PREFIX)
	var cut := rest.rfind("_")
	if cut < 0:
		return []
	var list := scenes(rest.substr(0, cut))
	var index := int(rest.substr(cut + 1))
	if index < 0 or index >= list.size():
		return []
	return ((list[index] as Dictionary)["lines"] as Array).duplicate(true)

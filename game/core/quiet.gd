class_name Quiet
extends RefCounted
## Small scenes for quiet days (1.33.0, story/quiet.json). A Chief's day
## with room in it (still in the chair, no walk-in, no busy rota, no season or
## record scene, no board report) gets one short scene at the desk in the
## afternoon: somebody with a story, a complaint, a secret about the coffee
## machine. Some carry a clue to the building's mysteries. Each comes once a
## career, in order, when what it needs is true.

const BOOK := "quiet"
const PREFIX := "quiet_"


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func scenes() -> Array:
	return data().get("scenes", [])


## True when what a scene needs holds: "donor" (a gift has come), "crane"
## (Dr. Iyer has mentioned the paper crane), or a flag.
static func _holds(profile: PlayerProfile, need: String) -> bool:
	match need:
		"":
			return true
		"donor":
			return Donor.given(profile) > 0
		"crane":
			var first: Dictionary = (Bedside.data()["round"]["crane"] as Array)[0]
			return profile.said_before(str(first["say"]), str(first["text"]))
	return profile.has_flag(need)


## True when Grace is in the scene or in what anybody says in it (none of
## those while she's away, Days 36 to 41).
static func _about_grace(scene: Dictionary) -> bool:
	if str(scene["with"]) == "grace":
		return true
	for step: Dictionary in scene["lines"]:
		if JSON.stringify(step).contains("Grace"):
			return true
	return false


## True on a day with room for a small scene.
static func has_room(profile: PlayerProfile, day: int) -> bool:
	if day < ChiefDays.ROUNDS_FROM or Endings.career_over(profile) or Standing.out(profile, day):
		return false
	if not ChiefDays.patient_today(profile, day).is_empty() or ChiefDays.busy_day(profile, day):
		return false
	if ChiefDays.reports_today(profile, day) or not Seasons.beat(profile, day).is_empty():
		return false
	return Echoes.beats(profile, day).is_empty()


## Today's scene as a beat, or {}.
static func beat(profile: PlayerProfile, day: int) -> Dictionary:
	if not has_room(profile, day):
		return {}
	var list := scenes()
	for index in list.size():
		var scene: Dictionary = list[index]
		var who := str(scene["with"])
		if not _holds(profile, str(scene.get("need", ""))) or (ChiefDays.grace_away(day) and _about_grace(scene)):
			continue
		var opening: Dictionary = (scene["lines"] as Array)[0]
		if profile.said_before(str(opening["say"]), str(opening["text"])):
			continue
		var home := str((data().get("homes", {}) as Dictionary).get(who, "off"))
		return {"id": "quiet", "row": str(scene["row"]), "go": "desk", "talk": PREFIX + str(scene["id"]), "with": who,
			"at": int(data().get("at", 15 * 60 + 30)), "page": str(scene["page"]), "put": [[who, "desk:left"]],
			"put_end": [[who, home]]}
	return {}


static func is_talk(key: String) -> bool:
	return key.begins_with(PREFIX)


## A scene's lines, by its talk key ("quiet_kettle").
static func steps(key: String) -> Array:
	var id := key.trim_prefix(PREFIX)
	for scene: Dictionary in scenes():
		if str(scene["id"]) == id:
			return (scene["lines"] as Array).duplicate(true)
	return []

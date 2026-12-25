class_name Team
extends RefCounted
## The Team page (1.33.0, story/team.json): everyone the doctor works with
## and has met, how far they trust the doctor, and what they'd say about them
## behind a closed door. The line follows the trust, so it changes as the
## doctor does.

const BOOK := "team"


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


## The colleagues met by today: [{id, name, role, trust, line}], as they
## turned up.
static func met(profile: PlayerProfile) -> Array[Dictionary]:
	var runner := StoryRunner.new(profile)
	var found: Array[Dictionary] = []
	for entry: Dictionary in data().get("people", []):
		var id := str(entry["id"])
		if profile.day < int(entry["from"]) and not profile.relationships.has(id):
			continue
		var value := trust(profile, runner, id)
		found.append({"id": id, "name": runner.display_name(id), "role": runner.role(id), "trust": value,
			"line": str((entry["lines"] as Array)[band(value)]),
			"mood": Moods.of(profile, id) if Moods.has(id) else "", "today": Moods.line(profile, id) if Moods.has(id) else ""})
	return found


## How many are still to come.
static func unmet(profile: PlayerProfile) -> int:
	return (data().get("people", []) as Array).size() - met(profile).size()


## Their trust, from 0 to 100: people with no meter of their own start in
## the middle.
static func trust(profile: PlayerProfile, runner: StoryRunner, id: String) -> int:
	var start := runner.start_trust(id)
	return profile.trust(id, start if start >= 0 else 50)


## Which of a colleague's lines fits: 0 cold, 1 getting there, 2 sure.
static func band(value: int) -> int:
	var bands: Array = data().get("bands", [40, 70])
	return 0 if value < int(bands[0]) else (1 if value < int(bands[1]) else 2)


## Where the page says how many colleagues are still strangers, or "".
static func unmet_text(profile: PlayerProfile) -> String:
	var left := unmet(profile)
	if left <= 0:
		return ""
	var words: Array = data()["unmet"]
	return str(words[0]) if left == 1 else str(words[1]).replace("{n}", str(left))

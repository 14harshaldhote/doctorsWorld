class_name Chase
extends RefCounted
## What the doctor is after once they have the chair (1.48.0,
## story/chase.json). After Day 28 Mum rings the ward and asks, and the
## answer (a flag, goal_best, goal_clean, goal_love or goal_home) opens one of
## four chains that Web plays among everything else. Some pieces wait for the
## doctor to have done something (two good operations). The last one leaves a
## page (on its MomentCard) written from this career's days. The three that weren't
## picked go on without the doctor: one message each.

const BOOK := "chase"
const DONE := "goal_done"
const ASK := "goal_ask"
## The day a way not taken closed, by its id.
const GONE := "goal_gone_"


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func paths() -> Dictionary:
	return data().get("paths", {})


static func path(id: String) -> Dictionary:
	return paths().get(id, {})


## What this doctor is after ("best", "clean", "love", "home"), or "".
static func picked(profile: PlayerProfile) -> String:
	for id: String in paths():
		if profile.has_flag("goal_" + id):
			return id
	return ""


static func done(profile: PlayerProfile) -> bool:
	return profile.has_flag(DONE)


## The pieces of this doctor's chain that have come, in order: [[day, id]].
static func came(profile: PlayerProfile) -> Array:
	var thread := "goal_" + picked(profile)
	var found := []
	for id: String in Web.pieces():
		if str(Web.card(id)["thread"]) == thread and Web.seen(profile, id):
			found.append([Web.day_of(profile, id), id])
	found.sort()
	return found


## The line for the end of the day, or "": what the doctor is after, and what
## it waits for.
static func line(profile: PlayerProfile) -> String:
	var mine := picked(profile)
	if mine.is_empty() or done(profile):
		return ""
	var text := str(path(mine)["line"])
	for id: String in Web.pieces():
		var piece := Web.card(id)
		if str(piece["thread"]) != "goal_" + mine or Web.seen(profile, id) or not piece.has("grown") \
				or not (piece.get("needs", []) as Array).any(func(before: String) -> bool: return Web.seen(profile, before)):
			continue
		var left := int(piece["grown"].get("ops_won", 0)) - profile.count("ops_won") + profile.count(Web.MARK + id + "_ops_won")
		if left > 0:
			text += " · %s to go" % ("one good operation" if left == 1 else "%d good operations" % left)
	return text


## The ways not taken, one message each as their day comes. Returns the
## messages sent now.
static func let_go(profile: PlayerProfile, minute: int) -> Array:
	var mine := picked(profile)
	if mine.is_empty():
		return []
	var asked := Web.day_of(profile, ASK)
	var days: Array = (data()["rules"] as Dictionary).get("gone_days", [16, 27, 38])
	var others := paths().keys().filter(func(id: String) -> bool: return id != mine)
	var sent := []
	for index in others.size():
		var id := str(others[index])
		if profile.count(GONE + id) > 0 or profile.day < asked + int(days[index]):
			continue
		profile.set_count(GONE + id, profile.day)
		var gone: Dictionary = AfterHours.resolve(path(id)["gone"], AfterHours.side(profile))
		var item := {"id": "gone_" + id, "chat": str(gone["from"]), "from": str(gone["from"]), "name": "",
			"text": str(gone["text"]), "day": profile.day, "at": minute}
		PhoneBook.keep(profile, item)
		sent.append(item)
	return sent


## Whether a choice in a piece is the end of the chain.
static func ends(id: String, choice_id: String) -> bool:
	return (Web.card(id).get("choices", []) as Array).any(func(choice: Dictionary) -> bool:
		return str(choice["id"]) == choice_id and str(choice.get("flag", "")) == DONE)


## The page the last piece leaves: a line a day of how it went, then how it
## is now. last: the piece on the card, which hasn't been noted yet.
static func page(profile: PlayerProfile, last: String = "") -> Array[String]:
	var mine := picked(profile)
	var lines: Array[String] = []
	if mine.is_empty():
		return lines
	lines.append("Day %d. You told your mother that you wanted %s." % [Web.day_of(profile, ASK), path(mine)["wanted"]])
	for entry: Array in came(profile):
		lines.append("Day %d. %s" % [entry[0], Web.card(entry[1])["diary"]])
	if not last.is_empty() and not Web.seen(profile, last):
		lines.append("Day %d. %s" % [profile.day, Web.card(last)["diary"]])
	for text: String in path(mine)["page"]:
		lines.append(text)
	return lines

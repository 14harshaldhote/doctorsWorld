class_name Recap
extends RefCounted
## "Last time at Riverside" (1.39.0): three things on the card of the first
## open of a new day, so nobody has to remember where they were. What the
## diary says about the last finished day, the question still open, and what
## is waiting now.

## The most letters of the diary shown; a longer pair of sentences is cut
## back to the first.
const MOST := 170


## {"day", "diary", "title", "question", "now"}, or {} for a career with no
## finished day yet.
static func of(profile: PlayerProfile) -> Dictionary:
	var pages := Diary.pages(profile)
	if pages.is_empty():
		return {}
	var page: Dictionary = pages[0]
	var text := str(page.get("t", ""))
	var said := Diary.opening(text, 2)
	if said.length() > MOST:
		said = Diary.opening(text, 1)
	var made := {"day": int(page.get("d", 0)), "diary": said, "title": "", "question": "", "now": now(profile)}
	for story: Dictionary in Threads.known(profile, profile.day):
		if story["state"] == "open":
			made["title"] = story["title"]
			made["question"] = story["question"]
			break
	return made


## What is waiting: the rest of an evening, the rest of a day, or the day
## the last one promised.
static func now(profile: PlayerProfile) -> String:
	if Life.evening_due(profile, profile.day - 1):
		return "Day %d isn't over. There's an evening left in it." % (profile.day - 1)
	if not Bookmark.today(profile).is_empty():
		return "You stopped at %s on Day %d." % [profile.clock_text(), profile.day]
	var promised := DayHooks.tomorrow(profile, profile.day - 1)
	if promised.is_empty():
		return "Day %d starts now." % profile.day
	return promised.replace("Tomorrow night", "Tonight").replace("Tomorrow", "Today")

class_name Nickname
extends RefCounted
## What the ward calls the doctor behind their back (1.28.0), read from the
## career's record of the last few days: the one who orders six tests, the
## one whose light is on at two, the one who skips every party. From Day 6 a
## new name can stick every few days, and Priya or Tom lets it slip on the
## morning it does (voiced, once each). A name the doctor has never had
## wins over one they had before.
##
## The names and their lines are in story/diary.json "nicknames".

## The name in use (its index + 1; 0 before the first) and the day it stuck.
const ID := "nick_id"
const DAY := "nick_day"
## The first day a name can stick, and the days between new ones.
const FIRST := 6
const EVERY := 5
## The days of record a name is read from.
const WINDOW := 5


static func names() -> Array:
	return Diary.data().get("nicknames", [])


## The name the ward calls the doctor now ("" before the first).
static func current(profile: PlayerProfile) -> String:
	var index := profile.count(ID) - 1
	var all := names()
	return str((all[index] as Dictionary).get("name", "")) if index >= 0 and index < all.size() else ""


## Every name the doctor has had, oldest first (for the casebook).
static func given(profile: PlayerProfile) -> Array:
	var found := []
	for entry: Dictionary in Record.between(profile, "nick", 0, 1000000):
		var name := name_of(str(entry.get("w", "")))
		if not name.is_empty() and name not in found:
			found.append(name)
	return found


static func name_of(id: String) -> String:
	for entry: Dictionary in names():
		if str(entry.get("id", "")) == id:
			return str(entry.get("name", ""))
	return ""


## How well each name fits the last WINDOW days before a day: id -> score
## (only the ones that fit at all).
static func fits(profile: PlayerProfile, day: int) -> Dictionary:
	var days := Record.days_before(profile, day - 1, WINDOW)
	var seen := 0
	var right := 0
	var tests := 0
	var saved := 0
	var deaths := 0
	var clumsy := 0
	var late := 0
	var hungry := 0
	var chai := 0
	var parties := 0
	var skipped := 0
	var calls := 0
	for summary: Dictionary in days:
		seen += int(summary.get("s", 0))
		right += int(summary.get("r", 0))
		tests += int(summary.get("t", 0))
		saved += int(summary.get("c", 0))
		deaths += int(summary.get("x", 0))
		clumsy += int(summary.get("m", 0)) + int(summary.get("g", 0))
		var did := str(summary.get("w", "")).split(",", false)
		if did.is_empty():
			continue
		if int(summary.get("b", -1)) >= Diary.LATE:
			late += 1
		if int(summary.get("a", 1)) == 0:
			hungry += 1
		if not str(summary.get("n", "")).is_empty():
			chai += 1
		if not str(summary.get("p", "")).is_empty():
			if "party" in did:
				parties += 1
			else:
				skipped += 1
		if "call" in did:
			calls += 1
	var score := {}
	if saved >= 2:
		score["lazarus"] = 6
	if deaths >= 4:
		score["green_marker"] = 5
	if clumsy >= 2:
		score["butterfingers"] = 5
	if seen >= 6 and float(tests) / float(seen) >= 4.0:
		score["six_tests"] = 4
	if seen >= 6 and float(right) / float(seen) <= 0.5:
		score["coin_toss"] = 4
	if late >= 3:
		score["owl"] = 4
	if hungry >= 3:
		score["empty_tiffin"] = 4
	if parties >= 2:
		score["dhol"] = 3
	if skipped >= 2:
		score["no_show"] = 3
	if seen >= 8 and float(right) / float(seen) >= 0.85:
		score["topper"] = 3
	if seen >= 25:
		score["speedrun"] = 2
	if chai >= 3:
		score["cutting_chai"] = 2
	if calls >= 4:
		score["video_call"] = 2
	return score


## The morning a new name sticks: [toast, say] (say: [line, who], empty
## when nobody here says it), or [] on other mornings. who_here: who could
## let it slip, first choice first.
static func morning(profile: PlayerProfile, who_here: Array) -> Array:
	if profile.day < FIRST or (profile.count(DAY) > 0 and profile.day - profile.count(DAY) < EVERY):
		return []
	var score := fits(profile, profile.day)
	if score.is_empty() and profile.count(ID) == 0:
		score["new_kid"] = 1
	var all := names()
	var had := {}
	for entry: Dictionary in Record.between(profile, "nick", 0, profile.day - 1):
		had[str(entry.get("w", ""))] = true
	var best := -1
	var best_score := -1
	for index in all.size():
		var id := str((all[index] as Dictionary).get("id", ""))
		if not score.has(id) or index + 1 == profile.count(ID):
			continue
		# Never had before counts for more than fitting a little better.
		var value := int(score[id]) + (0 if had.has(id) else 10)
		if value > best_score:
			best = index
			best_score = value
	if best < 0:
		return []
	var entry: Dictionary = all[best]
	profile.set_count(ID, best + 1)
	profile.set_count(DAY, profile.day)
	Record.note(profile, "nick", {"w": str(entry.get("id", ""))})
	var name := str(entry.get("name", ""))
	for who: String in who_here:
		var line := profile.fresh_telling(who, StoryBook.said_by(entry.get("lines", []), who))
		if not line.is_empty():
			return ["%s: \"%s\"" % [str(StoryBook.cast().get(who, {}).get("name", who.capitalize())).split(" ")[0], line],
				[line, who]]
	return [str(Diary.data().get("nickname_quiet", "Word on the ward: they're calling you %s now.")) % name, []]

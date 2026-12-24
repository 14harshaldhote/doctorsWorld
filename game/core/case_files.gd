class_name CaseFiles
extends RefCounted
## The Files app on the doctor's phone (1.39.0): a hundred and fifty short
## true mysteries, three new ones a day (story/files.json). Each says what
## somebody saw in a hospital somewhere and asks one question; after an
## answer it says what it really was. Some come only after a scene of the
## long stories (Threads) that they're the truth behind, the next morning.
##
## What has come and what was answered is kept in counters, so a file keeps
## its day and its answer for good.

const BOOK := "files"
const A_DAY := 3
## Unread files wait, but not in heaps: no new ones on top of this many.
const MOST_WAITING := 6
## At most this many of a day's files follow a scene.
const FOLLOWING := 2
## The day a file came on, and the answer given (its number, from 1).
const CAME := "fl_day_"
const ANSWER := "fl_ans_"
## The last day files came, and the last day one more was asked for.
const LAST := "fl_last"
const MORE := "fl_more"
## From this day on a file waits for no scene.
const NO_WAITING := 46
const XP_RIGHT := 4
const XP_READ := 2
## Who reads a file aloud when asked to: the old clerk from the records room.
const READER := "tawde"


static func book() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func all() -> Array:
	return book().get("files", [])


## What is read aloud from a file: the story and its question, and once it's
## answered, what it really was. Empty when any of it has no recording.
static func aloud(profile: PlayerProfile, id: String) -> Array[String]:
	var entry := file(id)
	var lines: Array[String] = []
	for part: String in (["truth"] if is_read(profile, id) else ["text", "ask"]):
		var line := str(entry.get(part, ""))
		if VoiceBank.find(READER, line).is_empty():
			return []
		lines.append(line)
	return lines


static func drawers() -> Array:
	return book().get("drawers", [])


## One file, or {}.
static func file(id: String) -> Dictionary:
	for entry: Dictionary in all():
		if entry["id"] == id:
			return entry
	return {}


static func has_come(profile: PlayerProfile, id: String) -> bool:
	return profile.count(CAME + id) > 0


static func is_read(profile: PlayerProfile, id: String) -> bool:
	return profile.count(ANSWER + id) > 0


## True when the doctor's first answer was the right one.
static func was_right(profile: PlayerProfile, id: String) -> bool:
	return profile.count(ANSWER + id) == 1


## The day's files, once a day. Returns how many came.
static func deliver(profile: PlayerProfile) -> int:
	if profile.count(LAST) >= profile.day:
		return 0
	profile.set_count(LAST, profile.day)
	profile.keep_counts([LAST])
	return _bring(profile, mini(A_DAY, MOST_WAITING - unread(profile).size()))


## One more today, once everything has been read. True if it came.
static func one_more(profile: PlayerProfile) -> bool:
	if not can_have_more(profile):
		return false
	profile.set_count(MORE, profile.day)
	profile.keep_counts([MORE])
	return _bring(profile, 1) == 1


static func can_have_more(profile: PlayerProfile) -> bool:
	return profile.count(MORE) < profile.day and unread(profile).is_empty() and not _on_their_way(profile).is_empty()


static func _bring(profile: PlayerProfile, how_many: int) -> int:
	var came := 0
	var following := 0
	var drawers_used := {}
	for entry: Dictionary in _on_their_way(profile):
		if came >= how_many:
			break
		if entry.has("after") and following >= FOLLOWING:
			continue
		if drawers_used.has(entry["in"]) and not entry.has("after"):
			continue
		following += int(entry.has("after"))
		drawers_used[entry["in"]] = true
		profile.set_count(CAME + str(entry["id"]), maxi(1, profile.day))
		profile.keep_counts([CAME + str(entry["id"])])
		came += 1
	return came


## What hasn't come yet and could, in this career's order: first what follows
## a scene, then the ones everybody starts with, then the rest, shuffled.
static func _on_their_way(profile: PlayerProfile) -> Array[Dictionary]:
	var first: Array = book().get("first", [])
	var found: Array[Dictionary] = []
	var place := {}
	for entry: Dictionary in all():
		var id := str(entry["id"])
		if has_come(profile, id):
			continue
		var order := 1000 + absi(hash("%s|files|%s" % [profile.name, id])) % 100000
		if entry.has("after"):
			var scene := str(entry["after"])
			if Threads.played(profile, scene):
				if profile.count(Threads.PLAYED_ON + scene) >= profile.day:
					continue
				order = 0
			elif profile.day < NO_WAITING:
				continue
		elif id in first:
			order = 1 + first.find(id)
		place[id] = order
		found.append(entry)
	found.sort_custom(func(one: Dictionary, other: Dictionary) -> bool:
		if place[one["id"]] != place[other["id"]]:
			return place[one["id"]] < place[other["id"]]
		return str(one["id"]) < str(other["id"]))
	return found


## The files waiting to be read, the oldest first.
static func unread(profile: PlayerProfile) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for entry: Dictionary in all():
		if has_come(profile, str(entry["id"])) and not is_read(profile, str(entry["id"])):
			found.append(entry)
	found.sort_custom(func(one: Dictionary, other: Dictionary) -> bool:
		return _came(profile, one) < _came(profile, other))
	return found


## The files read, in one drawer or in all of them, the newest first.
static func read_ones(profile: PlayerProfile, drawer: String = "") -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for entry: Dictionary in all():
		if is_read(profile, str(entry["id"])) and (drawer.is_empty() or entry["in"] == drawer):
			found.append(entry)
	found.sort_custom(func(one: Dictionary, other: Dictionary) -> bool:
		return _came(profile, one) > _came(profile, other))
	return found


static func _came(profile: PlayerProfile, entry: Dictionary) -> int:
	return profile.count(CAME + str(entry["id"])) * 1000 + int(str(entry["id"]).substr(1))


## A file's answers in the order the phone shows them (the same every time):
## [[text, its number from 1]]. Number 1 is the right one.
static func answers(id: String) -> Array:
	var entry := file(id)
	var texts: Array = entry.get("answers", [])
	var shown := []
	for index: int in SeededRandom.new(absi(hash("answers|" + id)) % 1000003 + 1).shuffled(range(texts.size())):
		shown.append([str(texts[index]), index + 1])
	return shown


## Answers a file: once, and it stays, also when the day goes back to where
## it was last kept (Bookmark). Returns the experience it gave.
static func answer(profile: PlayerProfile, id: String, number: int) -> int:
	if file(id).is_empty() or not has_come(profile, id) or is_read(profile, id) or number < 1:
		return 0
	profile.set_count(ANSWER + id, number)
	profile.keep_counts([ANSWER + id])
	var gained := XP_RIGHT if number == 1 else XP_READ
	profile.keep_xp(gained)
	return gained


## What the phone says about the answer.
static func verdict(profile: PlayerProfile, id: String) -> String:
	var lines: Array = book().get("right" if was_right(profile, id) else "wrong", [""])
	return str(lines[int(id.substr(1)) % lines.size()])


static func read_count(profile: PlayerProfile) -> int:
	return read_ones(profile).size()


static func right_count(profile: PlayerProfile) -> int:
	return read_ones(profile).filter(func(entry: Dictionary) -> bool: return was_right(profile, str(entry["id"]))).size()


## What somebody who has read this many is called: [name, how many the next
## name takes (0: there isn't one)].
static func reader(profile: PlayerProfile) -> Array:
	var have := read_count(profile)
	var called := ""
	for step: Array in book().get("ranks", []):
		if have < int(step[0]):
			return [called, int(step[0])]
		called = str(step[1])
	return [called, 0]


## True when the file is the truth behind a scene this doctor was in.
static func was_there(profile: PlayerProfile, id: String) -> bool:
	var scene := str(file(id).get("after", ""))
	return not scene.is_empty() and Threads.played(profile, scene)

class_name Confessions
extends RefCounted
## Riverside Confessions, the hospital's gossip page, writing about the
## doctor (1.31.0). From Day 10, a post now and then about the doctor's day
## (a code, a death, theatre, a faint, a fall, too many tests, a prize, a
## vote, a strike, a nickname) or the night before (a late night, no
## dinner, chai with someone, a party). On a Chief's days the page posts
## only on Mondays, Wednesdays and Fridays.
##
## Its author is Mr. Lobo, on dialysis those same three mornings, four hours
## a time, in the chair by the window: every third post is a clue from that
## chair, vaguest first. After the fifth clue, once the doctor has met him,
## the page asks the doctor to guess who writes it. It never says yes. The
## page stops for good when the doctor tells Mr. Lobo to delete it.
##
## Each post once a career. What was posted is kept in the record ("conf",
## w = pool:index, t = minutes); every confession on the feed, the story's
## own included, is numbered by when it went up (number_feed), so the
## numbers only ever climb.

const BOOK := "confessions"
const KIND := "conf"
const PAGE := "confessions"
const FROM_DAY := 10
const GAP := 2
const CLUE_EVERY := 3
const GUESS_AFTER := 5
const GUESS_ID := "conf_guess"
const GUESS_AT := 21 * 60 + 30
const POST_FROM := 21 * 60
## Flags the guess leaves (Mr. Lobo remembers it when he tells the doctor).
const NAMED := "confessions_named"
const MISSED := "confessions_missed"
## Mr. Lobo's dialysis days, as Rival.weekday counts them.
const DIALYSIS := [0, 2, 4]
## The confession numbers: where they stood before the doctor's first day,
## and how many minutes a number takes (the page posts about everyone).
const NUMBER_FROM := 2150
const NUMBER_DAY := 9
const NUMBER_MINUTES := 40
const PREFIX := "Confession #"
## A busy night in casualty's tests.
const MANY_TESTS := 6


static func book() -> Dictionary:
	return StoryBook.chapter(BOOK) as Dictionary


static func pool(name: String) -> Array:
	return (book().get("events", {}) as Dictionary).get(name, [])


static func clues() -> Array:
	return book().get("clues", [])


## True once the doctor has told Mr. Lobo to shut the page.
static func shut(profile: PlayerProfile) -> bool:
	return profile.has_flag("ah_l_shut")


## True on a day the page may post.
static func posts_on(profile: PlayerProfile, day: int) -> bool:
	if day < FROM_DAY or shut(profile):
		return false
	var last := Record.last(profile, KIND)
	if not last.is_empty() and int(last.get("d", 0)) != day and day - int(last.get("d", 0)) < GAP:
		return false
	return day <= DayHooks.LAST_STORY_DAY or Rival.weekday(day) in DIALYSIS


## Writes the day's post into the record, once a day, and the guess when it's
## due.
static func write(profile: PlayerProfile, day: int) -> void:
	_settle_guess(profile)
	if not Record.of_day(profile, day, KIND).is_empty() or not posts_on(profile, day):
		return
	var at := POST_FROM + _roll(profile, "post", day) % 120
	var posts := profile.count("cf_posts") + 1
	var clue := profile.count("cf_clues")
	if posts % CLUE_EVERY == 0 and clue < clues().size():
		profile.set_count("cf_posts", posts)
		profile.set_count("cf_clues", clue + 1)
		Record.note(profile, KIND, {"w": "clue:%d" % clue, "t": at}, day)
		if clue + 1 >= GUESS_AFTER:
			_maybe_ask(profile, day)
		return
	for wanted: String in wishes(profile, day):
		var index := _fresh(profile, wanted)
		if index < 0:
			continue
		profile.set_count("cf_" + wanted, profile.count("cf_" + wanted) | (1 << index))
		profile.set_count("cf_posts", posts)
		Record.note(profile, KIND, {"w": "%s:%d" % [wanted, index], "t": at}, day)
		break
	if profile.count("cf_clues") >= GUESS_AFTER:
		_maybe_ask(profile, day)


# The page asks for a guess the evening after the fifth clue, once the doctor
# has met Mr. Lobo and before he tells them himself.
static func _maybe_ask(profile: PlayerProfile, day: int) -> void:
	if profile.count("cf_guess_day") > 0 or not profile.has_flag("played_ah_e_lobo_one") \
			or profile.has_flag("played_ah_e_lobo_two"):
		return
	profile.set_count("cf_guess_day", day + 1)


## The guess's flags, from the doctor's answer (also kept here so a day
## played again keeps them).
static func _settle_guess(profile: PlayerProfile) -> void:
	var reply: Variant = PhoneBook.state(profile)["replies"].get(GUESS_ID)
	if reply == null or profile.has_flag(NAMED) or profile.has_flag(MISSED):
		return
	profile.set_flag(NAMED if int(reply[0]) == 0 else MISSED)


## The doctor answered a message: the guess sets its flag at once.
static func answered(profile: PlayerProfile, item_id: String) -> void:
	if item_id == GUESS_ID:
		_settle_guess(profile)


## The pools that fit, most worth a post first: the day itself, then the
## night before.
static func wishes(profile: PlayerProfile, day: int) -> Array:
	var found: Array = []
	var saved := WardGroup._today(profile, day, "codes_saved")
	if WardGroup._today(profile, day, "codes_run") - saved > 0:
		found.append("code_lost")
	if saved > 0:
		found.append("code_saved")
	if WardGroup._today(profile, day, "deaths") > 0:
		found.append("death")
	var ops := Record.of_day(profile, day, "op")
	for outcome: String in ["failed", "won"]:
		for entry: Dictionary in ops:
			if str(entry.get("w", "")) == outcome:
				found.append("op_" + outcome)
				break
	if WardGroup._today(profile, day, "faints") > 0:
		found.append("faint")
	if WardGroup._today(profile, day, "spills") + WardGroup._today(profile, day, "falls") > 0:
		found.append("slip")
	for entry: Dictionary in Record.of_day(profile, day, "prize"):
		match str(entry.get("x", "")):
			"you":
				found.append("prize_won")
			"varun":
				found.append("prize_lost")
	for entry: Dictionary in Record.of_day(profile, day, "vote"):
		match str(entry.get("w", "")):
			"out":
				found.append("vote_out")
			"back", "mercy":
				found.append("vote_back")
	if Standing.price_today(profile, day) == "strike":
		found.append("strike")
	if not Record.of_day(profile, day, "nick").is_empty():
		found.append("nickname")
	if WardGroup._today(profile, day, "casualty_tests") >= MANY_TESTS:
		found.append("tests")
	var night := Record.of_day(profile, day - 1, "day")
	if not night.is_empty():
		var before: Dictionary = night[0]
		if int(before.get("b", -1)) >= Diary.LATE:
			found.append("late")
		if int(before.get("a", 1)) == 0:
			found.append("no_dinner")
		if not str(before.get("p", "")).is_empty():
			found.append("party")
		if not str(before.get("n", "")).is_empty():
			found.append("chai")
	found.append("generic")
	return found


static func _roll(profile: PlayerProfile, what: String, day: int) -> int:
	return absi(("%s|confess|%s|%d" % [what, profile.name, day]).hash())


static func _fresh(profile: PlayerProfile, name: String) -> int:
	var list := pool(name)
	var used := profile.count("cf_" + name)
	var order := SeededRandom.new(absi(hash("%s|confess|%s" % [profile.name, name])) % 1000003 + 1).shuffled(range(list.size()))
	for index: int in order:
		if index < 62 and used & (1 << index) == 0:
			return index
	return -1


# --- On the phone -------------------------------------------------------------------

## The page's posts from a day to a day, and its message asking for a guess,
## as phone items.
static func items(profile: PlayerProfile, first: int, last: int) -> Array:
	var found: Array = []
	for entry: Dictionary in Record.between(profile, KIND, first, last):
		var text := words(str(entry.get("w", "")))
		if text.is_empty():
			continue
		var day := int(entry.get("d", 0))
		var post := PhoneWriter.feed_post("cf_%d" % day, PAGE, PREFIX + "0: " + text, "", day,
			int(entry.get("t", POST_FROM)))
		post["likes"] = 600 + _roll(profile, "likes", day) % 3400
		found.append(post)
	var asked_on := profile.count("cf_guess_day")
	if asked_on > 0 and asked_on <= last:
		found.append_array(_guess(profile, asked_on))
	return found


## A kept post's words: "pool:index" or "clue:index".
static func words(id: String) -> String:
	var parts := id.split(":")
	if parts.size() != 2:
		return ""
	var list := clues() if parts[0] == "clue" else pool(parts[0])
	var index := int(parts[1])
	return str(list[index]) if index >= 0 and index < list.size() else ""


static func _guess(profile: PlayerProfile, day: int) -> Array:
	var found: Array = []
	var guess: Dictionary = book().get("guess", {})
	var options: Array = guess.get("reply", [])
	var asked := PhoneWriter.message(GUESS_ID, PAGE, PAGE, str(guess.get("text", "")), day, GUESS_AT)
	asked["reply"] = options
	found.append(asked)
	var reply: Variant = PhoneBook.state(profile)["replies"].get(GUESS_ID)
	if reply == null or options.is_empty():
		return found
	var pick := clampi(int(reply[0]), 0, options.size() - 1)
	var said := PhoneWriter.message(GUESS_ID + "#you", PAGE, "you", str(options[pick]), day, GUESS_AT)
	said["stamp"] = int(reply[1])
	found.append(said)
	var answers: Array = guess.get("answers", [])
	if pick < answers.size():
		var back := PhoneWriter.message(GUESS_ID + "#back", PAGE, PAGE, str(answers[pick]), day, GUESS_AT)
		var at_stamp := int(reply[1]) + 3
		back["stamp"] = at_stamp
		back["day"] = at_stamp / PhoneBook.STAMP_DAY
		back["at"] = at_stamp % PhoneBook.STAMP_DAY
		found.append(back)
	return found


## Numbers every confession on the feed by when it went up, so the numbers
## only ever climb (items oldest first).
static func number_feed(items: Array) -> void:
	var last := 0
	for item: Dictionary in items:
		if item["kind"] != "feed" or str(item["from"]) != PAGE:
			continue
		var text := str(item["text"])
		if not text.begins_with(PREFIX):
			continue
		var colon := text.find(":")
		if colon < 0:
			continue
		var minutes := int(item["day"]) * 24 * 60 + int(item["at"]) - NUMBER_DAY * 24 * 60
		var number := maxi(last + 1, NUMBER_FROM + maxi(0, minutes) / NUMBER_MINUTES)
		last = number
		item["text"] = PREFIX + grouped(number) + text.substr(colon)


## 12345 as "12,345".
static func grouped(number: int) -> String:
	var digits := str(number)
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return digits + out

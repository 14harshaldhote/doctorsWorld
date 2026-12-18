class_name WardGroup
extends RefCounted
## The Ward 4 group chat (1.31.0). When a day's work is over the ward talks
## about what happened that day, read from the day itself: a code lost or
## won, a faint, an operation, a crisis, a death, a busy or a clean day in
## casualty, a fall, a strike, a prize, a vote, a nickname; on a quiet day,
## the ward's own small news. Every few days somebody puts up a poll: the
## doctor's vote decides it, and the result comes the next morning. A poll
## left unanswered closes the next evening without them.
##
## Each exchange and each poll is said once a career (a pool used up goes
## quiet). Zoya writes only once she has arrived, Tom not on the day he is a
## patient, Grace not while she is a patient or off, and nobody mentions
## someone who isn't there.
##
## What was said is kept in the record ("grp", w = pool:index, t = minutes),
## written once per day (PhoneBook.note_day), so the phone can build the
## messages again whenever it likes.

const BOOK := "ward_group"
const KIND := "grp"
const CHAT := "ward4"
## The people in the group, as the story names them.
const PEOPLE := {"priya": "Priya", "tom": "Tom", "grace": "Grace", "zoya": "Zoya", "iyer": "Iyer"}
## The first day Zoya is on the ward, and the days Tom and Grace aren't.
const ZOYA_FROM := 14
const TOM_FROM := 3
const TOM_AWAY := [31]
const GRACE_DOWN := 35
const GRACE_BACK := 42
## When the group talks, and when a poll can first go up.
const TALK_FROM := 19 * 60 + 30
const POLL_FROM_DAY := 3
const POLL_EVERY := 4
## When a poll's result comes: the next morning, or a while after a late vote;
## and when an unanswered poll closes.
const RESULT_AT := 8 * 60 + 30
const RESULT_AFTER := 30
const CLOSES_AT := 21 * 60
## Pools that make a poll feel wrong the same evening.
const HEAVY := ["code_lost", "death", "op_failed", "crisis_wrong", "faint", "kaka_saved", "kaka_lost", "child_lost",
	"stop_kept", "stop_pushed"]
## Busy and clean casualty days.
const BUSY_SEEN := 10
const CLEAN_SEEN := 5

static var _names: RegEx


static func book() -> Dictionary:
	return StoryBook.chapter(BOOK) as Dictionary


static func pool(name: String) -> Array:
	return (book().get("events", {}) as Dictionary).get(name, [])


static func polls() -> Array:
	return book().get("polls", [])


## Writes the day's group talk into the record, once a day.
static func write(profile: PlayerProfile, day: int) -> void:
	if not Record.of_day(profile, day, KIND).is_empty():
		return
	var roll := _roll(profile, "talk", day)
	var said := ""
	for wanted: String in wishes(profile, day):
		var index := _fresh(profile, wanted, day)
		if index < 0:
			continue
		profile.set_count("grp_" + wanted, profile.count("grp_" + wanted) | (1 << index))
		Record.note(profile, KIND, {"w": "%s:%d" % [wanted, index], "t": TALK_FROM + roll % 120}, day)
		said = wanted
		break
	if said in HEAVY or not poll_day(profile, day):
		return
	var poll := _fresh_poll(profile, day)
	if poll >= 0:
		profile.set_count("grp_polls", profile.count("grp_polls") | (1 << poll))
		var at := TALK_FROM + roll % 120 + 25 if not said.is_empty() else 20 * 60 + roll % 60
		Record.note(profile, KIND, {"w": "poll:%d" % poll, "t": at}, day)


## The pools that fit the day, most newsworthy first.
static func wishes(profile: PlayerProfile, day: int) -> Array:
	var found: Array = []
	# The day's different code comes first (1.32.0, Codes).
	for entry: Dictionary in Record.of_day(profile, day, "code"):
		var pool := _special_pool(str(entry.get("g", "")), int(entry.get("s", 0)) == 1, str(entry.get("x", "")))
		if not pool.is_empty():
			found.append(pool)
	var saved := _today(profile, day, "codes_saved")
	var lost := _today(profile, day, "codes_run") - saved
	if lost > 0:
		found.append("code_lost")
	if saved > 0:
		found.append("code_saved")
	if _today(profile, day, "faints") > 0:
		found.append("faint")
	var ops := Record.of_day(profile, day, "op")
	for entry: Dictionary in ops:
		if str(entry.get("w", "")) == "failed":
			found.append("op_failed")
			break
	if not Record.of_day(profile, day, "mark").is_empty():
		found.append("crisis_wrong")
	if profile.count("crises_last_right") == day:
		found.append("crisis_right")
	if _today(profile, day, "deaths") > 0:
		found.append("death")
	for entry: Dictionary in ops:
		if str(entry.get("w", "")) == "won":
			found.append("op_won")
			break
	var seen := _today(profile, day, "casualty_seen")
	if seen >= BUSY_SEEN:
		found.append("busy")
	if seen >= CLEAN_SEEN and _today(profile, day, "casualty_right") >= seen:
		found.append("clean")
	if _today(profile, day, "spills") + _today(profile, day, "falls") > 0:
		found.append("slip")
	var price := Standing.price_today(profile, day)
	if not price.is_empty():
		found.append(price)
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
	if not Record.of_day(profile, day, "nick").is_empty():
		found.append("nickname")
	# The ward's own small news on about half the quiet days, so it lasts.
	if found.is_empty() and _roll(profile, "quiet", day) % 2 == 0:
		found.append("generic")
	return found


## The group's pool for the day's different code ("" for none).
static func _special_pool(kind: String, survived: bool, how: String) -> String:
	match kind:
		"colleague":
			return "kaka_saved" if survived else "kaka_lost"
		"child":
			return "child_saved" if survived else "child_lost"
		"stop":
			return "stop_kept" if how == "kept" else "stop_pushed"
	return ""


## True on the days a poll can go up: about one day in POLL_EVERY.
static func poll_day(profile: PlayerProfile, day: int) -> bool:
	return day >= POLL_FROM_DAY and day % POLL_EVERY == _roll(profile, "poll", 0) % POLL_EVERY


## Who can write in the group on a day.
static func here(who: String, day: int) -> bool:
	match who:
		"zoya":
			return day >= ZOYA_FROM
		"tom":
			return day >= TOM_FROM and day not in TOM_AWAY
		"grace":
			return day < GRACE_DOWN or day >= GRACE_BACK
	return true


## True if everyone who speaks in an exchange, or is named in it, is here.
static func fits(lines: Array, day: int) -> bool:
	for line: Array in lines:
		if not here(str(line[0]), day):
			return false
		for who: String in mentioned(str(line[1])):
			if not here(who, day):
				return false
	return true


## The group's people named in a line.
static func mentioned(text: String) -> Array[String]:
	if _names == null:
		_names = RegEx.create_from_string("\\b(Priya|Tom|Grace|Zoya|Iyer)\\b")
	var found: Array[String] = []
	for match_found: RegExMatch in _names.search_all(text):
		var who := match_found.get_string(1).to_lower()
		if who not in found:
			found.append(who)
	return found


# How much a counter moved today (from the morning snapshot).
static func _today(profile: PlayerProfile, day: int, counter: String) -> int:
	var morning: Dictionary = profile.morning if int(profile.morning.get("day", -1)) == day else {}
	var before: Variant = morning.get("counters", {})
	if typeof(before) != TYPE_DICTIONARY:
		return 0
	return maxi(0, profile.count(counter) - int((before as Dictionary).get(counter, 0)))


static func _roll(profile: PlayerProfile, what: String, day: int) -> int:
	return absi(("%s|group|%s|%d" % [what, profile.name, day]).hash())


# The first exchange of a pool not yet said that fits the day, in an order
# of the career's own, or -1.
static func _fresh(profile: PlayerProfile, name: String, day: int) -> int:
	var list := pool(name)
	var used := profile.count("grp_" + name)
	for index: int in _order(profile, name, list.size()):
		if index < 62 and used & (1 << index) == 0 and fits(list[index], day):
			return index
	return -1


static func _fresh_poll(profile: PlayerProfile, day: int) -> int:
	var list := polls()
	var used := profile.count("grp_polls")
	for index: int in _order(profile, "polls", list.size()):
		var poll: Dictionary = list[index]
		var lines: Array = [[str(poll.get("who", "")), str(poll.get("q", ""))]]
		lines.append_array(poll.get("results", []))
		# The result comes the next day: everyone in it must be here then too.
		if index < 62 and used & (1 << index) == 0 and fits(lines, day) and fits(lines, day + 1):
			return index
	return -1


static func _order(profile: PlayerProfile, name: String, size: int) -> Array:
	return SeededRandom.new(absi(hash("%s|group|%s" % [profile.name, name])) % 1000003 + 1).shuffled(range(size))


# --- On the phone -------------------------------------------------------------------

static func poll_id(day: int) -> String:
	return "wg_poll_%d" % day


## The group's messages from a day to a day, as phone items.
static func items(profile: PlayerProfile, first: int, last: int) -> Array:
	var found: Array = []
	var replies: Dictionary = PhoneBook.state(profile)["replies"]
	var unvoted := _unvoted_before(profile, first)
	for entry: Dictionary in Record.between(profile, KIND, first, last):
		var day := int(entry.get("d", 0))
		var at := int(entry.get("t", TALK_FROM))
		var parts := str(entry.get("w", "")).split(":")
		if parts.size() != 2:
			continue
		var index := int(parts[1])
		if parts[0] == "poll":
			unvoted = _add_poll(profile, found, replies, day, at, index, unvoted)
			continue
		var list := pool(parts[0])
		if index < 0 or index >= list.size():
			continue
		var step := 0
		for line: Array in list[index]:
			found.append(PhoneWriter.message("wg_%d_%d" % [day, step], CHAT, str(line[0]),
				PhoneBook.fill(profile, str(line[1])), day, at + step * (2 + _roll(profile, "gap", day) % 4)))
			step += 1
	return found


# A poll, the doctor's vote and how it came out. Returns how many polls went
# unanswered so far.
static func _add_poll(profile: PlayerProfile, found: Array, replies: Dictionary, day: int, at: int, index: int,
		unvoted: int) -> int:
	var list := polls()
	if index < 0 or index >= list.size():
		return unvoted
	var poll: Dictionary = list[index]
	var id := poll_id(day)
	var asked := PhoneWriter.message(id, CHAT, str(poll.get("who", "priya")), str(poll.get("q", "")), day, at)
	var options: Array = poll.get("options", [])
	asked["reply"] = options
	asked["until"] = PhoneBook.stamp(day + 1, CLOSES_AT)
	found.append(asked)
	var results: Array = poll.get("results", [])
	if results.is_empty():
		return unvoted
	var vote: Variant = replies.get(id)
	if vote != null:
		var pick := clampi(int(vote[0]), 0, options.size() - 1)
		var said := PhoneWriter.message(id + "#you", CHAT, "you", "Voted: " + str(options[pick]), day, at)
		said["stamp"] = int(vote[1])
		found.append(said)
		var result: Array = results[clampi(pick, 0, results.size() - 1)]
		var when := maxi(PhoneBook.stamp(day + 1, RESULT_AT), int(vote[1]) + RESULT_AFTER)
		found.append(_at(PhoneWriter.message(id + "#result", CHAT, str(result[0]), PhoneBook.fill(profile, str(result[1])),
			day, at), when))
		return unvoted
	# Nobody heard from the doctor: the poll closes without them, and the
	# group's own pick wins.
	var closes := PhoneBook.stamp(day + 1, CLOSES_AT)
	var lines: Array = book().get("unvoted", [])
	if unvoted < lines.size():
		var line: Array = lines[unvoted]
		if here(str(line[0]), day + 1):
			found.append(_at(PhoneWriter.message(id + "#closed", CHAT, str(line[0]), PhoneBook.fill(profile, str(line[1])),
				day, at), closes))
	var group_pick: Array = results[_roll(profile, "pick", day) % results.size()]
	found.append(_at(PhoneWriter.message(id + "#result", CHAT, str(group_pick[0]), PhoneBook.fill(profile, str(group_pick[1])),
		day, at), closes + 2))
	return unvoted + 1


# How many polls closed without the doctor before a day (each unanswered poll
# gets the next line, so none is said twice).
static func _unvoted_before(profile: PlayerProfile, day: int) -> int:
	var replies: Dictionary = PhoneBook.state(profile)["replies"]
	var count := 0
	for entry: Dictionary in Record.between(profile, KIND, 0, day - 1):
		if str(entry.get("w", "")).begins_with("poll:") and not replies.has(poll_id(int(entry.get("d", 0)))):
			count += 1
	return count


static func _at(item: Dictionary, at_stamp: int) -> Dictionary:
	item["stamp"] = at_stamp
	item["day"] = at_stamp / PhoneBook.STAMP_DAY
	item["at"] = at_stamp % PhoneBook.STAMP_DAY
	return item

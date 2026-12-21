class_name Headline
extends RefCounted
## The City Times front page, every Chief's morning (1.30.0). It reads the
## hospital: a board vote, the bill a low meter sent, yesterday's leaked
## words from the Chief's office, a mark a wrong call left, the prize Varun
## took, a crisis handled, an operation lost, a hard day of deaths, and the
## three meters at their worst or best; on a quiet day, the town's own news.
## No front page is printed twice in a career; once the pools that fit are
## used up, the morning has no front page.
##
## The day's front page is kept in the record ("paper", w = pool:index), so
## the phone's feed shows the same one later.

const BOOK := "stakes"
const KIND := "paper"
## The paper's name, as the morning says it.
const PAPER := "City Times"


static func pools() -> Dictionary:
	var all: Dictionary = ((StoryBook.chapter(BOOK) as Dictionary).get("headlines", {}) as Dictionary).duplicate()
	# The month's goal made or missed (1.33.0) has pages of its own.
	all.merge(Goals.data().get("headlines", {}))
	return all


## Today's front page: picks it once (noted in the record) and returns the
## words, or "" before the Chief's days.
static func today(profile: PlayerProfile, day: int) -> String:
	if day <= DayHooks.LAST_STORY_DAY:
		return ""
	var kept := Record.of_day(profile, day, KIND)
	if not kept.is_empty():
		return words(profile, str(kept[0].get("w", "")), day)
	for wanted: Array in wishes(profile, day):
		var pool := str(wanted[0])
		var index := _fresh(profile, pool)
		if index < 0:
			continue
		var id := "%s:%d" % [pool, index]
		if wanted.size() > 1:
			id += ":" + str(wanted[1])
		profile.set_count("hl_" + pool, profile.count("hl_" + pool) | (1 << index))
		Record.note(profile, KIND, {"w": id}, day)
		return words(profile, id, day)
	# Every page that fits has been printed: no front page worth the doctor's
	# morning (the paper never prints the same one twice).
	return ""


## The pools that fit this morning, most newsworthy first: [pool] or
## [pool, what fills it].
static func wishes(profile: PlayerProfile, day: int) -> Array:
	var found: Array = []
	var yesterday := day - 1
	for entry: Dictionary in Record.of_day(profile, yesterday, "vote"):
		found.append(["vote_" + str(entry.get("w", ""))])
	var price := Standing.price_today(profile, day)
	if not price.is_empty():
		found.append(["price_" + price])
	var leak := Stakes.leak(profile, yesterday)
	if not leak.is_empty():
		found.append(["leak", leak])
	for id: String in Marks.starting(profile, day):
		var pool := str(Marks.mark(id).get("headline", ""))
		if not pool.is_empty():
			found.append([pool])
	# The month's goal made or missed (1.33.0): the Chief's own news first.
	var goal := Goals.headline(profile, day)
	if not goal.is_empty():
		found.append(goal)
	for entry: Dictionary in Record.of_day(profile, day, "prize"):
		var who := str(entry.get("x", ""))
		if who != "tie":
			found.append(["you_prize" if who == "you" else "varun_prize", str(entry.get("w", ""))])
	var summary := Record.of_day(profile, yesterday, "day")
	var deaths := int(summary[0].get("x", 0)) if not summary.is_empty() else 0
	if deaths >= 2:
		found.append(["deaths", str(deaths)])
	for entry: Dictionary in Record.of_day(profile, yesterday, "op"):
		if str(entry.get("w", "")) == "failed":
			found.append(["op_failed"])
			break
	if profile.count("crises_last_right") == yesterday:
		found.append(["crisis_right"])
	var low := ""
	var high := ""
	for meter: String in Standing.METERS:
		if Standing.is_low(profile, meter) and (low.is_empty() or Standing.value(profile, meter) < Standing.value(profile, low)):
			low = meter
		if Standing.is_high(profile, meter) and (high.is_empty() or Standing.value(profile, meter) > Standing.value(profile, high)):
			high = meter
	if not low.is_empty():
		found.append([low + "_low"])
	if not high.is_empty():
		found.append([high + "_high"])
	found.append(["generic"])
	return found


## The first page of a pool not yet printed, in an order of its own for
## each career, or -1.
static func _fresh(profile: PlayerProfile, pool: String) -> int:
	var list: Array = pools().get(pool, [])
	var used := profile.count("hl_" + pool)
	var order := SeededRandom.new(absi(hash("%s|paper|%s" % [profile.name, pool])) % 1000003 + 1).shuffled(range(list.size()))
	for index: int in order:
		if index < 62 and used & (1 << index) == 0:
			return index
	return -1


## A kept front page's words: "pool:index" or "pool:index:filler".
static func words(profile: PlayerProfile, id: String, day: int) -> String:
	var parts := id.split(":")
	var list: Array = pools().get(parts[0], [])
	if parts.size() < 2 or list.is_empty():
		return ""
	var text := str(list[clampi(int(parts[1]), 0, list.size() - 1)])
	var filler := parts[2] if parts.size() > 2 else ""
	match parts[0]:
		"leak":
			text = text.replace("{quote}", Stakes.quote(filler))
		"deaths":
			text = text.replace("{n}", _number(int(filler)))
		"varun_prize", "you_prize":
			text = text.replace("{prize}", str(Rival.prize(filler).get("name", "a prize")))
	return text


## "Two", "Three"... up to twelve in words, then figures.
static func _number(count: int) -> String:
	var said := ["None", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Eleven", "Twelve"]
	return str(said[count]) if count >= 0 and count < said.size() else str(count)


## The front page of an earlier day, if one was printed, else "".
static func of_day(profile: PlayerProfile, day: int) -> String:
	var kept := Record.of_day(profile, day, KIND)
	return words(profile, str(kept[0].get("w", "")), day) if not kept.is_empty() else ""


## Every front page the paper can print (for the sense checks): leak and
## filler pages with an example filled in.
static func every_line() -> Array[String]:
	var found: Array[String] = []
	var all := pools()
	for pool: String in all:
		for text: Variant in all[pool]:
			found.append(str(text))
	return found

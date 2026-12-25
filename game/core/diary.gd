class_name Diary
extends RefCounted
## The doctor's diary (1.28.0): a page for every finished day, in the
## doctor's own dry voice, written from the career's record (Record) when the
## day is really over (after the evening, or after a day with no evening).
## The deaths by name, the code that came back, the operation, the answers
## given in the story, the chai, the call home that didn't happen, the late
## night. It reads on the phone's Diary app, and the first lines show on the
## lights-out card.
##
## No sentence is ever written twice in a career: every pool's sentences are
## tried in a fixed order per career, the ones never used first, and a
## sentence already written on an earlier day is passed over (a pool used
## up just leaves its sentence out). A day the pools can't fill still gets
## its plain line of numbers, so no page is ever empty.
##
## The diary also keeps the pages found in the locker: the doctor who had it
## before (story/diary.json "locker"). One turns up every week or so.
##
## Everything lives in story/diary.json.

## The most pages a career keeps (the oldest go first).
const KEEP := 600
## The longest page or found page kept from a save.
const MAX_TEXT := 1600
## Sentences on a page at most (before the plain line).
const MOST := 6
## The story's answers a page tells at most.
const MOST_ANSWERS := 3
## The kind of heard things the pools' sentences are noted under.
const HEARD := "diary"
## Who the diary's sentences are noted as said by (in PlayerProfile.said).
const WRITER := "diary"
## The minutes after the evening's midnight that count as a late night.
const LATE := 24 * 60 + 60
## Patients who came back to say thank you (counted by the ward), and the
## locker pages the doctor has opened on the phone.
const THANKS := "thank_visits"
const READ := "diary_locker_read"
## Counts a sentence says in words when they are small.
const COUNTS := ["count", "days", "seen", "right", "tests"]
const NUMBER_WORDS := ["none", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven",
	"twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty"]
## Parties whose names are ordinary words mid-sentence ("made it to hostel
## night"), unlike "Dr. Khan's reception".
const COMMON := ["Hostel", "Carrom", "Antakshari"]
## Words with a full stop that don't end a sentence.
const TITLES := ["Dr.", "Mr.", "Mrs.", "Ms.", "St."]


static func data() -> Dictionary:
	return StoryBook.chapter("diary")


# --- Writing a page -----------------------------------------------------------------

## Writes the page for a finished day (again, if it was written before: the
## same night played over) and returns it. Closes the day in the record
## first. `evening`: what Record.close_day takes, plus "did" and "hours".
static func write(profile: PlayerProfile, day: int, evening: Dictionary = {}) -> String:
	var summary := Record.close_day(profile, day, evening)
	var text := compose(profile, day, summary)
	_put_page(profile, {"d": day, "t": text})
	return text


## The page for a day from its record: the biggest things first, then the
## story's answers, casualty, the body, the evening, the night and how the
## doctor is carrying it all.
static func compose(profile: PlayerProfile, day: int, summary: Dictionary) -> String:
	var lines: Array[String] = []
	var fixed: String = str((data().get("fixed", {}) as Dictionary).get(str(day), ""))
	if not fixed.is_empty():
		lines.append(_fill(fixed, profile, {}))
	_add(lines, _promotion(profile, day))
	var lead := 0
	for line in _deaths(profile, day):
		if lead < 3:
			lines.append(line)
			lead += 1
	for entry: Dictionary in Record.of_day(profile, day, "code"):
		if int(entry.get("s", 0)) == 1 and lead < 3:
			_add(lines, pick(profile, "code_saved", {"name": str(entry.get("n", "")), "age": int(entry.get("a", 0))}))
			lead += 1
	for entry: Dictionary in Record.of_day(profile, day, "op"):
		if lead < 3:
			_add(lines, pick(profile, "op_" + str(entry.get("w", "won")), {"op": op_words(str(entry.get("n", ""))),
				"patient": str(entry.get("p", ""))}))
			lead += 1
	var said_flags := 0
	var flag_lines: Dictionary = data().get("flags", {})
	var words := AfterHours.tokens(AfterHours.side(profile))
	for entry: Dictionary in Record.of_day(profile, day, "flag"):
		var line := _fill(str(flag_lines.get(str(entry.get("w", "")), "")), profile, words)
		if said_flags < MOST_ANSWERS and not line.is_empty() and not _written(profile, line):
			lines.append(_note(profile, line))
			said_flags += 1
	# The lesson Zoya had in the lab before the day (Lessons), taught well or not.
	for entry: Dictionary in Record.of_day(profile, day, "drill"):
		if str(entry.get("g", "")) != "teach":
			continue
		var told: Dictionary = Lessons.lesson(str(entry.get("x", ""))).get("diary", {})
		var taught := _fill(str(told.get("well" if int(entry.get("s", 0)) == 1 else "badly", "")), profile, words)
		if not taught.is_empty() and not _written(profile, taught):
			lines.append(_note(profile, taught))
	var shut := Doors.diary_line(profile, day)
	if not shut.is_empty() and not _written(profile, shut):
		lines.append(_note(profile, shut))
	var opened := Envelope.diary_line(profile, day)
	if not opened.is_empty() and not _written(profile, opened):
		lines.append(_note(profile, opened))
	# What the mirror saw (1.47.0).
	_add(lines, Heart.diary_line(profile, day))
	# What somebody did in a mood (1.47.0).
	_add(lines, Storyteller.diary_line(profile, day))
	_add(lines, Web.diary_line(profile, day))
	_add(lines, Moods.diary_line(profile, day))
	var first := Firsts.diary_line(profile, day)
	if not first.is_empty() and not _written(profile, first):
		lines.append(_note(profile, first))
	# A small reply inside someone's long speech (Asides): the most telling.
	_add(lines, Asides.diary_line(profile, day))
	# The month's goal, made or missed (1.33.0).
	_add(lines, Goals.diary_line(profile, day))
	# A story grown from the record, the day it ends (1.33.0).
	_add(lines, Echoes.diary_line(profile, day))
	# The morning after a walk-in's operation (1.33.0).
	_add(lines, Bedside.diary_line(profile, day))
	# The night in Room 0 (1.33.0).
	_add(lines, RoomZero.diary_line(profile, day))
	# A gift from nobody (1.33.0).
	_add(lines, Donor.diary_line(profile, day))
	# What there was to lose (1.30.0): a mark a wrong call left, a story
	# from the Stakes, the board's vote.
	for line: String in [Marks.diary_line(profile, day), Stakes.diary_line(profile, day), vote_line(profile, day)]:
		if not line.is_empty() and not _written(profile, line):
			lines.append(_note(profile, line))
	_add(lines, _casualty(profile, summary))
	if int(summary.get("g", 0)) > 0:
		_add(lines, pick(profile, "fall", {}))
	elif int(summary.get("m", 0)) > 0:
		_add(lines, pick(profile, "spill", {}))
	for line in _evening(profile, day, summary):
		lines.append(line)
	if int(summary.get("b", -1)) >= LATE:
		_add(lines, pick(profile, "bed_late", {"clock": Life.clock(int(summary["b"]))}))
	_add(lines, _closing(profile, day, summary, lines.size()))
	while lines.size() > MOST:
		lines.remove_at(lines.size() - 2)
	if lines.is_empty():
		lines.append(plain_line(day, summary))
	return " ".join(lines)


## The plain line for a day nothing else could say: its numbers, in one
## sentence that names the day (so it is never written twice either).
static func plain_line(day: int, summary: Dictionary) -> String:
	var parts := PackedStringArray()
	if int(summary.get("s", 0)) > 0:
		parts.append("saw %d in casualty, %d right" % [int(summary["s"]), int(summary.get("r", 0))])
	if int(summary.get("x", 0)) > 0:
		parts.append("%d on the wall" % int(summary["x"]))
	if int(summary.get("b", -1)) > 0:
		parts.append("bed at %s" % Life.clock(int(summary["b"])))
	if parts.is_empty():
		return "Day %d: nothing worth writing, so I'm writing that." % day
	return "Day %d in numbers: %s." % [day, ", ".join(parts)]


static func _promotion(profile: PlayerProfile, day: int) -> String:
	var entries := Record.of_day(profile, day, "rank")
	if entries.is_empty():
		return ""
	return pick(profile, "rank", {"rank": Rank.title(int(entries[0].get("v", 0)))})


## A sentence for each name that went on the wall today (the first two; more
## than that, one sentence for them all): by how close the doctor was, from
## a code they ran, to a family they told, to a name heard about.
static func _deaths(profile: PlayerProfile, day: int) -> Array[String]:
	var lines: Array[String] = []
	var deaths := Record.of_day(profile, day, "death")
	if deaths.size() > 2:
		_add(lines, pick(profile, "deaths_many", {"count": deaths.size()}))
	var ran := {}
	for entry: Dictionary in Record.of_day(profile, day, "code"):
		if int(entry.get("s", 0)) == 0:
			ran[str(entry.get("n", ""))] = true
	var told := {}
	for entry: Dictionary in Record.of_day(profile, day, "told"):
		told[str(entry.get("n", ""))] = str(entry.get("w", ""))
	for index in mini(deaths.size(), 2):
		var entry: Dictionary = deaths[index]
		var name := str(entry.get("n", ""))
		var pool := "death_heard"
		if ran.has(name):
			pool = "death_ran"
		elif told.has(name):
			pool = "death_told_" + str(told[name]) if str(told[name]) in ["plain", "jargon", "nurse"] else "death_seen"
		elif str(entry.get("x", "")) == "you":
			pool = "death_fault"
		var what := str(entry.get("w", ""))
		var fill := {"name": name, "first": name.split(" ")[0], "age": int(entry.get("a", 0)),
			"what": what.to_lower(), "What": what.substr(0, 1).to_upper() + what.substr(1).to_lower()}
		var own: String = str((data().get("story_deaths", {}) as Dictionary).get(name, ""))
		if not own.is_empty() and not _written(profile, own):
			lines.append(_note(profile, own))
			continue
		var line := pick(profile, pool, fill)
		if line.is_empty():
			line = pick(profile, "death_heard", fill)
		_add(lines, line)
	return lines


static func _casualty(profile: PlayerProfile, summary: Dictionary) -> String:
	var seen := int(summary.get("s", 0))
	if seen < 3:
		return ""
	var right := int(summary.get("r", 0))
	var fill := {"seen": seen, "right": right, "tests": int(summary.get("t", 0))}
	if float(summary.get("t", 0)) / float(seen) >= 4.0:
		return pick(profile, "tests_many", fill)
	if float(right) / float(seen) >= 0.8:
		return pick(profile, "casualty_sharp", fill)
	if float(right) / float(seen) <= 0.5:
		return pick(profile, "casualty_rough", fill)
	return ""


## The evening: a party, or chai with someone, cricket, the call home (or how
## long it has been), going to bed hungry, the phone in bed.
static func _evening(profile: PlayerProfile, day: int, summary: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var did := str(summary.get("w", "")).split(",", false)
	if did.is_empty() and str(summary.get("p", "")).is_empty():
		return lines
	var party := str(summary.get("p", ""))
	if not party.is_empty() and "party" in did:
		var title := str(Life.party(party).get("title", "the party"))
		var said := title
		if title.get_slice(" ", 0) in COMMON:
			said = title.substr(0, 1).to_lower() + title.substr(1)
		_add(lines, pick(profile, "party", {"party": said, "Party": title}))
	elif not str(summary.get("n", "")).is_empty():
		var who := str(summary["n"])
		var woman := str(StoryBook.cast().get(who, {}).get("gender", "")) == "female"
		_add(lines, pick(profile, "chai", {"who": Life.short_name(who), "them": "her" if woman else "him",
			"their": "her" if woman else "his", "Theirs": "Hers" if woman else "His"}))
	elif "cricket" in did:
		_add(lines, pick(profile, "cricket", {}))
	if "call" in did:
		_add(lines, pick(profile, "call", {}))
	else:
		var away := Life.days_without_home(profile, day)
		if away >= 3:
			_add(lines, pick(profile, "no_call", {"days": away}))
	if lines.size() < 2:
		if int(summary.get("a", 1)) == 0:
			_add(lines, pick(profile, "no_food", {}))
		elif "scroll" in did:
			_add(lines, pick(profile, "scroll", {}))
		elif "study" in did:
			_add(lines, pick(profile, "study", {}))
	return lines


## The last sentence: how heavy the doctor's grief is tonight, or a plain
## end to the day.
static func _closing(profile: PlayerProfile, _day: int, summary: Dictionary, so_far: int) -> String:
	var grief := int(summary.get("v", 0))
	var bands: Array = data().get("grief_bands", [])
	for band: Array in bands:
		if grief >= int(band[0]):
			var line := pick(profile, str(band[1]), {})
			if not line.is_empty():
				return line
			break
	return pick(profile, "close" if so_far > 0 else "quiet_day", {})


## An operation's name as a sentence says it: "keyhole gallbladder",
## "laparotomy for blocked bowel".
static func op_words(title: String) -> String:
	return title.to_lower().replace(": ", " for ")


static func _add(lines: Array[String], line: String) -> void:
	if not line.is_empty():
		lines.append(line)


# --- Never twice --------------------------------------------------------------------

## A sentence from a pool, filled in, that this career has never had written:
## the pool's sentences never used come first (in this career's own order),
## then the ones used longest ago. "" when every one would be a repeat.
static func pick(profile: PlayerProfile, pool: String, fill: Dictionary) -> String:
	var options: Array = (data().get("pools", {}) as Dictionary).get(pool, [])
	if options.is_empty():
		return ""
	var dice := SeededRandom.new(absi(("%d|diary|%s" % [ShiftDay.hospital_seed(profile), pool]).hash()))
	var order := dice.shuffled(range(options.size()))
	var heard := profile.heard_list(HEARD)
	var fresh: Array = []
	var used: Array = []
	for index: int in order:
		var key := "%s#%d" % [pool, index]
		if key in heard:
			used.append([heard.find(key), index])
		else:
			fresh.append(index)
	used.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	for index: int in fresh + used.map(func(pair: Array) -> int: return int(pair[1])):
		var line := _fill(str(options[index]), profile, fill)
		if not _written(profile, line):
			profile.note_heard(HEARD, ["%s#%d" % [pool, index]])
			return _note(profile, line)
	return ""


## True when a sentence was written on an earlier day of this career.
static func _written(profile: PlayerProfile, line: String) -> bool:
	return profile.said_before(WRITER, line)


static func _note(profile: PlayerProfile, line: String) -> String:
	profile.note_said(WRITER, line)
	return line


## Fills a sentence's {names}: the doctor's own ({me}, {called}) and the
## page's. Small counts are written in words ("three names", not "3
## names"), and a sentence never starts with a small letter.
static func _fill(text: String, profile: PlayerProfile, fill: Dictionary) -> String:
	var out := text
	for key: String in fill:
		var value: Variant = fill[key]
		if key in COUNTS and typeof(value) == TYPE_INT and int(value) >= 0 and int(value) < NUMBER_WORDS.size():
			value = NUMBER_WORDS[int(value)]
		out = out.replace("{%s}" % key, str(value))
	out = out.replace("{me}", profile.first_name()).replace("{called}", profile.called())
	return _capitals(out)


## A capital letter at the start of every sentence.
static func _capitals(text: String) -> String:
	var out := text
	for at in out.length():
		if at == 0 or (at >= 2 and out[at - 1] == " " and out[at - 2] in [".", "!", "?"]):
			out[at] = out[at].to_upper()
	return out


# --- Pages ---------------------------------------------------------------------------

static func _put_page(profile: PlayerProfile, page: Dictionary) -> void:
	# The same day's page written again replaces it; a found page replaces
	# only itself.
	var kept: Array = profile.diary.filter(func(entry: Dictionary) -> bool:
		if page.has("p"):
			return not entry.has("p") or int(entry["p"]) != int(page["p"])
		return entry.has("p") or int(entry.get("d", -1)) != int(page["d"]))
	kept.append(page)
	kept.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("d", 0)) < int(b.get("d", 0)) or (int(a.get("d", 0)) == int(b.get("d", 0)) and not a.has("p") and b.has("p")))
	while kept.size() > KEEP:
		kept.pop_front()
	profile.diary = kept


## The doctor's own pages (not the found ones), newest first.
static func pages(profile: PlayerProfile) -> Array:
	var found := profile.diary.filter(func(entry: Dictionary) -> bool: return not entry.has("p"))
	found.reverse()
	return found


## The page for a day, or "".
static func page(profile: PlayerProfile, day: int) -> String:
	for entry: Dictionary in profile.diary:
		if not entry.has("p") and int(entry.get("d", -1)) == day:
			return str(entry.get("t", ""))
	return ""


## The first sentences of a page (for the lights-out card).
static func opening(text: String, count: int = 2) -> String:
	var sentences := sentences_of(text)
	return " ".join(sentences.slice(0, count))


## A page's sentences.
static func sentences_of(text: String) -> PackedStringArray:
	var found := PackedStringArray()
	var start := 0
	for at in text.length():
		if text[at] not in [".", "!", "?"] or (at + 1 < text.length() and text[at + 1] != " "):
			continue
		# "Dr. Iyer" and "Mrs. Raman" don't end a sentence.
		var space := text.rfind(" ", at)
		var word := text.substr(space + 1, at - space)
		if word in TITLES:
			continue
		found.append(text.substr(start, at + 1 - start).strip_edges())
		start = at + 1
	var rest := text.substr(start).strip_edges()
	if not rest.is_empty():
		found.append(rest)
	return found


## What the diary says about someone on the wall: the sentence that names
## them on the page of the day they died, or a line for a name the diary
## never wrote down (a death from before there was a diary).
static func about(profile: PlayerProfile, entry: Dictionary) -> String:
	var full := str(entry.get("full", ""))
	var text := page(profile, int(entry.get("day", -1)))
	if not full.is_empty():
		for sentence in sentences_of(text):
			if full in sentence:
				return sentence
	var lines: Array = data().get("wall_none", [])
	if lines.is_empty():
		return ""
	var first := full.split(" ")[0] if not full.is_empty() else "them"
	var roll := absi(("%s|%d" % [full, int(entry.get("day", 0))]).hash())
	return str(lines[roll % lines.size()]).replace("{first}", first)


# --- The locker -----------------------------------------------------------------------

## The pages in the locker, in the order they turn up.
static func locker() -> Array:
	return data().get("locker", [])


## The locker pages found so far, oldest first: {"d": day found, "p": index}.
static func found(profile: PlayerProfile) -> Array:
	return profile.diary.filter(func(entry: Dictionary) -> bool: return entry.has("p"))


## The morning a locker page turns up: the next page, when its day has come.
## Returns the line for the morning ("" on other days). Found pages stay
## found (they are not part of the morning snapshot).
static func morning(profile: PlayerProfile) -> String:
	var have := found(profile)
	var pages := locker()
	if have.size() >= pages.size():
		return ""
	var next: Dictionary = pages[have.size()]
	if profile.day < int(next.get("found", 1000000)):
		return ""
	for entry: Dictionary in have:
		if int(entry.get("d", -1)) == profile.day:
			return ""
	_put_page(profile, {"d": profile.day, "p": have.size(), "t": ""})
	return str(next.get("morning", ""))


## Locker pages found but not yet opened on the phone.
static func unread(profile: PlayerProfile) -> int:
	return maxi(0, found(profile).size() - profile.count(READ))


## A found locker page opened on the phone (the ones before it count as
## read too).
static func read_locker(profile: PlayerProfile, index: int) -> void:
	profile.set_count(READ, maxi(profile.count(READ), index + 1))


## The diary on a day the board voted on the chair, or "".
const VOTE_LINES := {
	"kept": "The board voted. Nobody against. Malhotra ticked the box so hard he tore the ballot.",
	"close": "Kept the chair by one vote. Iyer's. She wants a samosa. She'll get two.",
	"out": "Voted out of my own chair. Head of Department again, for ten days. Bhatt has the good pen.",
	"back": "Back in the chair. The fountain's under review. So am I, always.",
	"mercy": "Back in the chair because the board got tired of fountains. Not my finest comeback. Still a comeback.",
	"still_out": "Not yet, says the board. Ten more days of Bhatt's ideas. I'm keeping a list. It's long.",
}


static func vote_line(profile: PlayerProfile, day: int) -> String:
	for entry: Dictionary in Record.of_day(profile, day, "vote"):
		return str(VOTE_LINES.get(str(entry.get("w", "")), ""))
	return ""


# --- The casebook ---------------------------------------------------------------------

## The career in numbers, for the phone's casebook: [[label, value], ...].
static func casebook(profile: PlayerProfile) -> Array:
	var seen := illnesses(profile).size()
	var ops := Record.between(profile, "op", 0, 1000000)
	var won := ops.filter(func(entry: Dictionary) -> bool: return str(entry.get("w", "")) == "won").size()
	var rows := [
		["Illnesses seen", "%d of %d" % [seen, Conditions.ids().size()]],
		["Patients in casualty", str(profile.count("casualty_seen"))],
		["Called right", str(profile.count("casualty_right"))],
		["Codes run", "%d, %d came back" % [profile.count("codes_run"), profile.count("codes_saved")]],
		["Operations", "%d, %d went well" % [ops.size(), won]],
		["Names on the wall", str(profile.wall.size())],
		["Came back to say thank you", str(profile.count(THANKS))],
		["Pages from the locker", "%d of %d" % [found(profile).size(), locker().size()]],
		["Firsts", "%d of %d" % Firsts.tally(profile)],
	]
	var names := Nickname.given(profile)
	if not names.is_empty():
		rows.append(["What the ward calls you", ", ".join(PackedStringArray(names))])
	var record := Rival.record(profile)
	if not record.is_empty():
		rows.append(["Young Doctor of the Month", record.trim_prefix("Months won: ")])
	var prizes := Rival.prizes_won(profile)
	if not prizes.is_empty():
		rows.append(["Prizes", ", ".join(PackedStringArray(prizes))])
	return rows


## The illnesses seen so far, by name, most seen first (for the casebook).
static func illnesses(profile: PlayerProfile) -> Array:
	var found := []
	for id: String in Conditions.ids():
		var times := profile.count(ShiftDay.CASE + id)
		if times > 0:
			found.append([str(Conditions.get_condition(id).get("name", id)), times])
	found.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	return found


# --- Saves ---------------------------------------------------------------------------

## A saved diary read safely: pages {"d", "t"} and found pages {"d", "p",
## "t"}, text cut to MAX_TEXT, oldest first.
static func clean(raw: Variant) -> Array:
	var kept := []
	if typeof(raw) != TYPE_ARRAY:
		return kept
	for item: Variant in raw:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var source: Dictionary = item
		if typeof(source.get("d")) not in [TYPE_INT, TYPE_FLOAT] or typeof(source.get("t", "")) != TYPE_STRING:
			continue
		var entry := {"d": clampi(int(source["d"]), 0, 100000), "t": str(source.get("t", "")).substr(0, MAX_TEXT)}
		if source.has("p"):
			if typeof(source["p"]) not in [TYPE_INT, TYPE_FLOAT]:
				continue
			entry["p"] = clampi(int(source["p"]), 0, 1000)
		kept.append(entry)
	return kept.slice(maxi(0, kept.size() - KEEP))

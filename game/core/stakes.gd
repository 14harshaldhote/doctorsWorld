class_name Stakes
extends RefCounted
## The smaller stories of 1.30.0 that come to the doctor on the ward:
##   stakes_transfer    a CarePlus transfer with Varun's mistake in it (a ward
##                      day, Days 15 to 26, with Priya)
##   stakes_varun_call  Varun rings the Chief about one of Riverside's own
##                      (from Day 45, with Dr. Iyer); a doctor who has seen
##                      enough of his Monday reels can ask about Sundays
##   stakes_intercom    the City Times keeps printing the Chief's private
##                      words; after three, Grace has found out how
##   stakes_generator   the generator fails every Thursday; after three,
##                      Priya follows the smell of diesel to the basement
## Every mystery has an answer that makes sense, and nobody hands it over
## before the doctor has seen enough of it to ask.

const BOOK := "stakes"
const CHAPTER := "boardroom"
const TALKS := ["stakes_transfer", "stakes_varun_call", "stakes_intercom", "stakes_generator"]
## Who brings each story.
const WHO := {"stakes_transfer": "priya", "stakes_varun_call": "iyer", "stakes_intercom": "grace",
	"stakes_generator": "priya"}
## The counter that says each is done (the day it was).
const DONE := {"stakes_transfer": "fx_done", "stakes_varun_call": "vc_done", "stakes_intercom": "intercom_done",
	"stakes_generator": "gen_done"}
const TRANSFER_DAYS := [15, 26]
const CALL_FROM := 45
## Leaked words printed before Grace finds the intercom.
const LEAKS := 3
## Thursdays the generator fails before Priya goes looking.
const THURSDAYS := 3

static var _quotes := {}


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func is_talk(key: String) -> bool:
	return key in TALKS


## The stories waiting today, most pressing first, as talk ids (WardFeelings
## brings the first whose teller is free on the ward).
static func due(profile: PlayerProfile, night: bool) -> Array[String]:
	var found: Array[String] = []
	if night:
		return found
	var day := profile.day
	var chief := ChiefDays.is_chief_day(day)
	if chief and day >= ChiefDays.GRACE_BACK and profile.count(DONE["stakes_intercom"]) == 0 and leaks(profile) >= LEAKS:
		found.append("stakes_intercom")
	if chief and Rival.weekday(day) == 3 and profile.count(DONE["stakes_generator"]) == 0 \
			and profile.count("gen_thursdays") >= THURSDAYS:
		found.append("stakes_generator")
	if chief and day >= CALL_FROM and profile.count(DONE["stakes_varun_call"]) == 0:
		found.append("stakes_varun_call")
	if not chief and day >= TRANSFER_DAYS[0] and day <= TRANSFER_DAYS[1] and profile.count(DONE["stakes_transfer"]) == 0:
		found.append("stakes_transfer")
	return found


## A story's steps, with what the doctor has noticed set for it to read.
static func steps(profile: PlayerProfile, talk: String) -> Array:
	if talk == "stakes_varun_call":
		profile.set_flag("varun_clued", Rival.clues_seen(profile) >= Rival.CLUES_TO_ASK)
	return StoryBook.conversation(CHAPTER, talk)


## A story told: noted, so it never comes again.
static func done(profile: PlayerProfile, talk: String) -> void:
	if not DONE.has(talk):
		return
	profile.set_count(DONE[talk], profile.day)
	Record.note(profile, "stake", {"w": talk})


# --- The intercom ----------------------------------------------------------------------

## The Chief's own words from a hard call, by the reply's flag: the first
## sentence the doctor said.
static func quote(flag: String) -> String:
	if _quotes.is_empty():
		var book: Dictionary = StoryBook.chapter("chief")
		for talk: String in book:
			if talk.begins_with("hc_"):
				_collect(book[talk])
	var text := str(_quotes.get(flag, ""))
	for stop: String in [". ", "? ", "! "]:
		var at := text.find(stop)
		if at > 0:
			text = text.substr(0, at + 1)
	return text


static func _collect(item: Variant) -> void:
	if item is Array:
		for each: Variant in item:
			_collect(each)
	elif item is Dictionary:
		var step: Dictionary = item
		if step.has("choose"):
			for option: Dictionary in step["choose"]:
				var flag := str(option.get("flag", ""))
				if not flag.is_empty() and not _quotes.has(flag):
					_quotes[flag] = str(option.get("text", ""))
				_collect(option.get("then", []))
		for key: String in ["then", "else", "one_of"]:
			if step.has(key):
				_collect(step[key])


## The flag of the hard call a day's paper leaks, or "": every other hard
## call from the Chief's chair, until the intercom is found.
static func leak(profile: PlayerProfile, day: int) -> String:
	var fixed := profile.count(DONE["stakes_intercom"])
	if fixed > 0 and fixed <= day:
		return ""
	if day <= DayHooks.LAST_STORY_DAY or Standing.out(profile, day):
		return ""
	if absi(hash("%s|leak|%d" % [profile.name, day])) % 2 != 0:
		return ""
	for entry: Dictionary in Record.of_day(profile, day, "flag"):
		var flag := str(entry.get("w", ""))
		if flag.begins_with("hc_") and not quote(flag).is_empty():
			return flag
	return ""


## How many of the Chief's private words the paper has printed.
static func leaks(profile: PlayerProfile) -> int:
	var found := 0
	for entry: Dictionary in profile.record:
		if str(entry.get("k", "")) == Headline.KIND and str(entry.get("w", "")).begins_with("leak:"):
			found += 1
	return found


# --- The generator -------------------------------------------------------------------

## A Chief's Thursday morning, until the generator's secret is out: it has
## failed again (counted once a day). "" on any other morning.
static func thursday(profile: PlayerProfile, day: int) -> String:
	if not ChiefDays.is_chief_day(day) or Rival.weekday(day) != 3 or profile.count(DONE["stakes_generator"]) > 0:
		return ""
	if profile.count("gen_thursday_last") != day:
		profile.set_count("gen_thursday_last", day)
		profile.add_count("gen_thursdays", 1)
	var lines: Array = data().get("thursdays", [])
	return str(lines[(profile.count("gen_thursdays") - 1) % lines.size()]) if not lines.is_empty() else ""


# --- The diary and the phone ---------------------------------------------------------

static func diary_line(profile: PlayerProfile, day: int) -> String:
	for entry: Dictionary in Record.of_day(profile, day, "stake"):
		var text := str((data().get("diary", {}) as Dictionary).get(str(entry.get("w", "")), ""))
		if not text.is_empty():
			return text
	return ""


## Varun's word the day after: thanks for a quiet call, a sulk about a
## lawyer's letter, or a smile about Sundays. PhoneBook items.
static func items(profile: PlayerProfile, first: int, last: int) -> Array:
	var found: Array = []
	var texts: Dictionary = data().get("texts", {})
	for talk: String in ["stakes_transfer", "stakes_varun_call"]:
		var on := profile.count(DONE[talk])
		if on <= 0 or on + 1 < first or on + 1 > last:
			continue
		for flag: String in texts:
			if profile.has_flag(flag) and ((talk == "stakes_transfer") == flag.begins_with("fx_")):
				found.append(PhoneWriter.message("stake_%s" % flag, "varun", "varun", str(texts[flag]), on + 1, 8 * 60 + 50))
				break
	return found


## Every line these stories can write (for the sense checks).
static func every_line() -> Array[String]:
	var found: Array[String] = []
	for key: String in ["diary", "texts"]:
		for id: Variant in data().get(key, {}):
			found.append(str(data()[key][id]))
	for text: Variant in data().get("thursdays", []):
		found.append(str(text))
	return found

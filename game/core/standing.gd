class_name Standing
extends RefCounted
## How the hospital is doing once the doctor runs it: three numbers from 0
## to 100 that the Chief's hard calls push up and down.
##   staff   whether the people who work here would stay if asked elsewhere
##   money   whether the hospital can pay for what it promised
##   public  whether the town trusts the place with its relatives
## They are kept in the profile's counters, and each also raises a flag when
## it is low or high ("staff_low", "money_high"), so the story can notice.

const METERS := ["staff", "money", "public"]
const NAMES := {"staff": "Staff", "money": "Money", "public": "Public trust"}
const SHORT := {"staff": "Staff", "money": "Money", "public": "Trust"}
const START := 55
## At or below LOW a meter is in trouble; at or above HIGH it is a strength.
const LOW := 35
const HIGH := 72
## What the story's own choices did to the hospital before the first Chief's
## day: [condition, {meter: change}].
const HISTORY := [
	["strike_backed|strike_talks", {"staff": 8}],
	["strike_opposed", {"staff": -8}],
	["strike_agency", {"staff": -8, "money": -6}],
	["strike_no_agency", {"staff": 5}],
	["strike_rota_right", {"public": 5}],
	["strike_rota_gap", {"public": -6}],
	["sinha_together|sinha_told", {"public": 8}],
	["sinha_covered", {"public": -10}],
	["vote_night_doctor", {"staff": 6, "money": -5}],
	["vote_robot", {"money": 5, "staff": -4}],
	["candour_together|candour_rao", {"public": 5}],
	["candour_hidden|candour_lied", {"public": -6}],
	["beds_saved", {"public": 4}],
	["board_owned", {"money": 4}],
	["crash_credit_priya", {"staff": 4}],
	["mm_took_credit|mm_blame_zoya", {"staff": -5}],
]


static func value(profile: PlayerProfile, meter: String) -> int:
	return profile.count("standing_" + meter, START)


## True once the Chief's first morning has set the numbers up.
static func started(profile: PlayerProfile) -> bool:
	return profile.count("standing_set") > 0


## Sets the three numbers from what the doctor did on the way up. Does
## nothing the second time.
static func start(profile: PlayerProfile) -> void:
	if started(profile):
		return
	for meter: String in METERS:
		profile.set_count("standing_" + meter, START)
	for entry: Array in HISTORY:
		if WardStory.holds(profile, str(entry[0])):
			change(profile, entry[1])
	profile.set_count("standing_set", 1)
	sync_flags(profile)


## Moves the meters: {"staff": 5, "money": -4}. Returns what moved,
## {meter: [change, new value]}.
static func change(profile: PlayerProfile, changes: Dictionary) -> Dictionary:
	var moved := {}
	for meter: Variant in changes:
		if str(meter) not in METERS:
			continue
		var before := value(profile, str(meter))
		var after := clampi(before + int(changes[meter]), 0, 100)
		profile.set_count("standing_" + str(meter), after)
		moved[str(meter)] = [after - before, after]
	sync_flags(profile)
	return moved


static func is_low(profile: PlayerProfile, meter: String) -> bool:
	return value(profile, meter) <= LOW


static func is_high(profile: PlayerProfile, meter: String) -> bool:
	return value(profile, meter) >= HIGH


## Keeps the flags the story reads in step with the numbers.
static func sync_flags(profile: PlayerProfile) -> void:
	for meter: String in METERS:
		profile.set_flag(meter + "_low", is_low(profile, meter))
		profile.set_flag(meter + "_high", is_high(profile, meter))


## "Staff +6 · Money -4", for the line under a reply.
static func describe(moved: Dictionary) -> String:
	var parts := PackedStringArray()
	for meter: String in METERS:
		if moved.has(meter) and int(moved[meter][0]) != 0:
			parts.append("%s %+d" % [SHORT[meter], int(moved[meter][0])])
	return " · ".join(parts)


## "Staff 62 · Money 48 · Trust 71".
static func summary(profile: PlayerProfile) -> String:
	var parts := PackedStringArray()
	for meter: String in METERS:
		parts.append("%s %d" % [SHORT[meter], value(profile, meter)])
	return " · ".join(parts)


static func total(profile: PlayerProfile) -> int:
	var sum := 0
	for meter: String in METERS:
		sum += value(profile, meter)
	return sum


## The meter in the most trouble.
static func weakest(profile: PlayerProfile) -> String:
	var found := str(METERS[0])
	for meter: String in METERS:
		if value(profile, meter) < value(profile, found):
			found = meter
	return found


## The board's word on the three numbers: "strong" (none low, at least one
## high, a good total), "poor" (two low, or a low total), or "mixed". bar
## raises both totals: the board expects more as the years go by.
static func verdict(profile: PlayerProfile, bar: int = 0) -> String:
	var low := 0
	var high := 0
	for meter: String in METERS:
		low += int(is_low(profile, meter))
		high += int(is_high(profile, meter))
	if low == 0 and high >= 1 and total(profile) >= 180 + bar:
		return "strong"
	if low >= 2 or total(profile) < 130 + bar:
		return "poor"
	return "mixed"


# --- Something to lose (1.30.0) -----------------------------------------------------

## Where the meters drift back to: people forget favours, and grudges.
const MIDDLE := 55
## A meter low this many mornings in a row sends its bill.
const PRICE_AFTER := 2
## And sends no second bill within this many days.
const PRICE_GAP := 10
## What a low meter costs: staff walk out for a day, the town sends a TV
## crew and a crowd, or the money runs out and a ward shuts for a week.
const PRICES := {"staff": "strike", "public": "tv", "money": "shut"}
## The board votes on the Chief every VOTE_EVERY days in the chair, at the
## report; two meters low and the doctor is Head of Department again for
## OUT_FOR days, with a fresh vote at each report after that, and the chair
## back at the latest after MOST_VOTES of them.
const VOTE_FROM := 58
const VOTE_EVERY := 30
const OUT_FOR := 10
const MOST_VOTES := 3
## What a vote can come to (Standing.vote).
const VOTES := ["kept", "close", "out", "back", "mercy", "still_out"]
## The acting Chief while the doctor is out.
const ACTING := "Dr. Bhatt"


## The morning's drift: a meter above the middle slips a point for every
## fifteen it stands above it; one well below climbs back a point every
## other morning. Returns what moved.
static func settle(profile: PlayerProfile, day: int) -> Dictionary:
	var changes := {}
	for meter: String in METERS:
		var now := value(profile, meter)
		if now > MIDDLE:
			changes[meter] = -int(ceil(float(now - MIDDLE) / 15.0))
		elif now < MIDDLE - 10 and day % 2 == 0:
			changes[meter] = 1
	return change(profile, changes)


## Counts each meter's mornings low in a row (after the morning's drift),
## and says which meter sends its bill today: low PRICE_AFTER mornings
## running and no bill from it in PRICE_GAP days, the lowest first. "" for
## none. Noted once a day (price_<meter> = the day).
static func charge(profile: PlayerProfile, day: int) -> String:
	var due := ""
	for meter: String in METERS:
		if is_low(profile, meter):
			profile.add_count("standing_lowrun_" + meter, 1)
		else:
			profile.set_count("standing_lowrun_" + meter, 0)
		var last := profile.count("price_" + meter, -PRICE_GAP)
		if profile.count("standing_lowrun_" + meter) >= PRICE_AFTER and day - last >= PRICE_GAP:
			if due.is_empty() or value(profile, meter) < value(profile, due):
				due = meter
	if not due.is_empty():
		profile.set_count("price_" + due, day)
		profile.add_count("prices_" + due, 1)
		profile.set_count("standing_lowrun_" + due, 0)
	return due


## The bill today, by meter ("" for none): "strike", "tv" or "shut".
static func price_today(profile: PlayerProfile, day: int) -> String:
	for meter: String in METERS:
		if profile.count("price_" + meter, -1) == day:
			return str(PRICES[meter])
	return ""


## True on the days the board votes on the Chief: every VOTE_EVERY days
## from VOTE_FROM (each a report day), and at each report while the doctor
## is out and the ten days are up.
static func is_vote_day(profile: PlayerProfile, day: int) -> bool:
	if not ChiefDays.is_report_day(day):
		return false
	if out(profile, day):
		return day >= profile.count("chief_out_until")
	return day >= VOTE_FROM and (day - VOTE_FROM) % VOTE_EVERY == 0


## True while the board has the doctor out of the chair.
static func out(profile: PlayerProfile, day: int) -> bool:
	return profile.count("chief_out_from") > 0 and day >= profile.count("chief_out_from") \
		and profile.count("chief_out_back") < profile.count("chief_out_from")


## The vote, as the board meets: "kept" (no meter low), "close" (one low),
## "out" (two or more), or while out, "back" (none or one low), "mercy"
## (the last vote the board will hold) or "still_out". Moves the doctor
## out or back, and notes it in the record.
static func vote(profile: PlayerProfile, day: int) -> String:
	var low := 0
	for meter: String in METERS:
		low += int(is_low(profile, meter))
	var result := ""
	if out(profile, day):
		profile.add_count("chief_votes_out", 1)
		if low <= 1:
			result = "back"
		elif profile.count("chief_votes_out") >= MOST_VOTES:
			result = "mercy"
		else:
			result = "still_out"
			profile.set_count("chief_out_until", day + OUT_FOR)
		if result != "still_out":
			profile.set_count("chief_out_back", day)
			profile.add_count("comebacks", 1)
	else:
		result = "kept" if low == 0 else ("close" if low == 1 else "out")
		if result == "out":
			profile.set_count("chief_out_from", day)
			profile.set_count("chief_out_until", day + OUT_FOR)
			profile.set_count("chief_votes_out", 0)
			profile.add_count("votes_lost", 1)
	Record.note(profile, "vote", {"w": result})
	return result


## The acting Chief's decision on a morning the doctor is out: {"text",
## "standing"}. The first is always his fountain (the board talks about it
## after); the rest come in an order seeded by the day he took over.
static func acting(profile: PlayerProfile, day: int) -> Dictionary:
	var list: Array = (StoryBook.chapter("stakes") as Dictionary).get("acting", [])
	if list.is_empty():
		return {}
	var start := profile.count("chief_out_from")
	var order: Array = [0]
	order.append_array(SeededRandom.new(absi(hash("%s|acting|%d" % [profile.name, start])) % 1000003 + 1).shuffled(range(1, list.size())))
	return list[int(order[posmod(day - start - 1, order.size())])]


## The doctor's title now: a Chief out of the chair is Head of Department.
static func title(profile: PlayerProfile) -> String:
	if profile.rank() >= Rank.CHIEF and out(profile, profile.day):
		return Rank.title(Rank.CHIEF - 1)
	return Rank.title(profile.rank())

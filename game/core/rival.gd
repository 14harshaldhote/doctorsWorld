class_name Rival
extends RefCounted
## Dr. Varun Khanna: the batchmate who took the CarePlus job, climbing his
## own ladder across town. The race is the District Medical Association's
## Young Doctor of the Month (1.30.0): both of them are scored on patients,
## not paperwork. Points for right calls in casualty, codes brought back,
## crises handled, operations won and families told plainly; points off for
## wrong calls, deaths that were the doctor's doing or the waiting's, and
## jargon at a bedside. A month is each chapter of the story, then every ten
## Chief's days, so a time jump or a big promotion never decides it, only
## how the days are played. Varun scores a steady par with his own good and
## bad days, close to an average month: a careful month beats him, a
## careless or deadly one hands him the prize.
##
## Every month has a named prize (the Goa conference, the newspaper
## profile, the good parking spot), announced the morning it starts and
## given the morning after it ends, and the winner gets it: experience, a
## lighter heart, or the hospital's numbers once the doctor runs it. Losing
## costs something too, once there is a hospital to lose it from.
##
## Points are read from the career's counters, kept as they stood the
## morning the month began, so a day played over never counts twice.

const NAME := "Dr. Varun Khanna"
const SHORT := "Varun"
## The race starts with the ward; before that he is only a name on the map.
const FIRST_DAY := 4
## The first day of each stretch of the story; from the Chief's first
## morning a new stretch every ten days.
const STRETCHES := [4, 9, 14, 19, 24, 28]
const CHIEF_STRETCH := 10
## The last stretch of the story: the Chief's months count on from here.
const CHIEF_FIRST := 28
## What each thing the doctor does is worth, by the counter that counts it.
## A wrong call is a call seen and not right (4 for right, -2 for seen: +2
## and -2), a lost code is a code run and not saved, and so on.
const POINTS := {"casualty_right": 4, "casualty_seen": -2, "codes_saved": 4, "codes_run": -1, "crises_right": 6,
	"crises": -2, "ops_won": 3, "ops_failed": -3, "told_plain": 2, "told_jargon": -1, "told_nurse": -1,
	"deaths_you": -6, "deaths_wait": -3}
## The same counters in the groups the race card shows.
const GROUPS := [["Casualty", ["casualty_right", "casualty_seen"]], ["Codes", ["codes_saved", "codes_run"]],
	["Crises", ["crises_right", "crises"]], ["Theatre", ["ops_won", "ops_failed"]],
	["Families", ["told_plain", "told_jargon", "told_nurse"]], ["Deaths", ["deaths_you", "deaths_wait"]]]
## Varun's points a day in each stretch, in tenths: about what an average
## month scores (measured by playing the career through carefully and
## carelessly: careful months score 3 to 13 a day, careless ones -4 to 3).
const PAR := {4: 15, 9: 35, 14: 50, 19: 50, 24: 55, 28: 65}
## From Day 48 he gets better by half a point a day every twenty days, up to
## MOST_PAR: the competition across town doesn't stand still.
const PAR_RISE_FROM := 48
const PAR_RISE_EVERY := 20
const MOST_PAR := 90
## A difference this small is a tie.
const TIE := 3
## Saves from before the points race keep their counters under this number.
const VERSION := 2

## His day, by day (picked by the day's number): his points beyond par, and
## what he did.
const DAYS := [
	[5, "Varun did a keyhole gallbladder and posted it with a sunset filter."],
	[3, "Varun's consultant called him 'promising' in front of the department. He has framed the minutes."],
	[-2, "Varun was found asleep in the CarePlus MRI. Inside it. Switched off, thankfully."],
	[2, "Varun gave a talk called 'Leadership in Surgery'. He has led nothing."],
	[-3, "Varun's patient asked for a different doctor. Politely. In writing. With a copy to his mother."],
	[1, "Varun started a podcast called Scrubbed In, No Cap. Two episodes, eleven listeners, nine of them relatives."],
	[0, "Varun spent the day on a 'wellness retreat' paid for by CarePlus. He called it a soft reset. Very rested. Very insufferable."],
	[4, "Varun caught a missed fracture on nights. Annoyingly, a genuinely good catch."],
	[-1, "Varun argued with a scrub nurse. The scrub nurse won. Scrub nurses always win."],
	[2, "CarePlus put Varun's face on a hoarding at the highway signal. Twelve feet tall. Smiling."],
	[-2, "Varun lost a swab count and stayed three hours looking for it. It was in his pocket."],
	[2, "Varun has learnt your name. He says it in meetings now, na. Not kindly."],
	[4, "Varun did two operations back to back and called his mother between them. Both went well."],
	[-1, "A nursing student corrected Varun's scrub technique in the comments of his own reel."],
	[1, "Varun ate lunch standing up and posted it as a grindset reel. Caption: surgeons don't sit."],
	[-2, "Varun's consultant took credit for his case. Welcome to medicine, Varun."],
]
## On a Chief's Monday (from Day 35) Varun looks wrecked, and the reel says
## more than he means it to: he spends his Sundays at a free clinic in a
## village and tells nobody. One clue a Monday, in order, each a different
## detail. [caption, picture].
const MONDAYS := [
	["Mondays are for recovery. Don't ask what I recover from. #SurgeonLife", "village"],
	["Mud on the new shoes. Long story. Not telling it. #MondayMood", "shoes"],
	["Slept on a bus. Woke up with a goat looking at me. Not a metaphor. #Rest", "village"],
	["Ran out of BP cuffs. Don't ask where. Ordering more. Personally. #Leadership", "village"],
	["A grandmother gave me twelve bananas and a blessing. Didn't have change. #Grateful", "village"],
	["Some weekends you post. Some you don't. #NoCaption", "village"],
]
## Seeing this many of them on the phone is enough to ask him about Sundays.
const CLUES_TO_ASK := 3

const AHEAD := [
	"You're %d points ahead of Varun this month. He's 'not even counting'. He is counting.",
	"You lead Varun by %d points. His mother has stopped forwarding you his reels.",
	"%d points ahead of Varun. Somewhere at CarePlus, a gym selfie is being taken about this.",
]
const BEHIND := [
	"Varun is %d points ahead of you this month. He has already told the WhatsApp group.",
	"You're %d points behind Varun. Arre, he's posting about it. Of course he is.",
	"Varun leads by %d points. His hoarding at the signal looks even smugger today.",
]
const LEVEL := "Neck and neck with Varun this month. Both your mothers are praying. Separately."

## The prizes. Each story month has its own; from the Chief's first month
## they come round from CHIEF_PRIZES in an order seeded by the doctor's name.
##   name     the prize, in a sentence ("the Goa conference")
##   what     what it is, said the morning it is announced
##   won      the morning after: you got it
##   lost     the morning after: he did
##   win      what winning gives: {"xp", "grief", "standing"}
##   lose     what losing costs (a Chief's hospital only): {"standing"}
##   reel     his post when he wins it, and its picture
##   mum      Mum, when he wins it
const PRIZES := {
	"parking": {"name": "the reserved parking spot at the DMA hall",
		"what": "This month's Young Doctor prize: the reserved parking spot at the DMA hall. You don't own a car. Neither does the spot.",
		"won": "The DMA parking spot is yours. You have no car. Tom has offered to park his scooter in it 'for the vibes'.",
		"lost": "The DMA parking spot went to Varun. He has parked in it twice and posted it three times.",
		"win": {"xp": 150},
		"reel": ["Reserved. For excellence. And my car. #YoungDoctorOfTheMonth", "hoarding"],
		"mum": "Varun's mother sent a photo of his car in some special parking. I have replied 'nice'. Only 'nice'."},
	"textbook": {"name": "the signed surgery textbook",
		"what": "This month's Young Doctor prize: a surgery textbook signed by its author. He is ninety-one. He signs slowly.",
		"won": "The signed textbook is yours. The author wrote 'Keep cutting carefully'. Grace says that's a threat.",
		"lost": "The signed textbook went to Varun. He has read the signature. Only the signature.",
		"win": {"xp": 200},
		"reel": ["Signed by the legend himself. Some of us are destined for the classics. #Humbled", "certificate"],
		"mum": "Varun got some signed book. His mother says he reads it at dinner. I said you read patients. She didn't understand."},
	"goa": {"name": "the Goa conference",
		"what": "This month's Young Doctor prize: the DMA conference in Goa, all paid. Varun has already packed.",
		"won": "Goa is yours: a paid weekend, one case presentation and more sleep than the ward has given you all year.",
		"lost": "The Goa conference went to Varun. His boarding pass was on Instagram before the email reached you.",
		"win": {"xp": 150, "grief": -20},
		"reel": ["Goa, but make it academic. Thank you to everyone who believed in me. And to the others, who tried.", "beach"],
		"mum": "Varun's mother sent a photo from Goa. I have replied 'nice'. Only 'nice'."},
	"profile": {"name": "the newspaper profile",
		"what": "This month's Young Doctor prize: a City Times profile, 'Young Doctor to Watch'. With a photo. Brush your hair.",
		"won": "The City Times profile is out: 'Young Doctor to Watch'. Mum has bought eleven copies. The paperwallah is concerned.",
		"lost": "The City Times profile is Varun: 'Young Doctor to Watch'. The photo is from his good side. He has only good sides.",
		"win": {"xp": 250},
		"reel": ["Page three. Not that page three. The respectable one. #YoungDoctorToWatch", "news"],
		"mum": "Varun is in the newspaper. Page three. Your aunty cut it out and sent it to me. Why would she do that."},
	"fellowship": {"name": "the ultrasound fellowship",
		"what": "This month's Young Doctor prize: a paid weekend fellowship in emergency ultrasound. Learn to see through people. Medically.",
		"won": "The ultrasound fellowship is yours. One weekend, a certificate and the right to point at grey shapes with confidence.",
		"lost": "The ultrasound fellowship went to Varun. He now calls every shadow 'fascinating'.",
		"win": {"xp": 400},
		"reel": ["Ultrasound fellow. I see things now. Literally. #Fellowship", "certificate"],
		"mum": "Varun is doing some fellowship. His mother says it's 'very rare'. I said our family is also very rare. She didn't laugh."},
	"grant": {"name": "the DMA research grant",
		"what": "This month's Young Doctor prize: the DMA research grant, paid to the winner's hospital. Malhotra has started a spreadsheet.",
		"won": "The research grant is Riverside's. Mr. Malhotra smiled. Briefly. Then he budgeted the smile.",
		"lost": "The research grant went to CarePlus. Varun's thank-you post has more hashtags than the grant has rupees.",
		"win": {"xp": 200, "standing": {"money": 6}}, "lose": {"standing": {"money": -3}},
		"reel": ["Grateful for the DMA grant. Research is a team sport. I am the team. #Science", "certificate"],
		"mum": "Varun's hospital got some grant. His mother calls it 'his grant'. I didn't correct her. I wanted to."},
	"panel": {"name": "the TV health panel",
		"what": "This month's Young Doctor prize: a seat on the evening news health panel. The whole town watches. Mostly for the anchor.",
		"won": "You're on the TV health panel tonight. The town will see Riverside's Chief explain dengue without shouting. A first for the channel.",
		"lost": "Varun is on the TV health panel tonight, explaining why CarePlus is 'simply better'. Half your waiting room is watching it.",
		"win": {"xp": 150, "standing": {"public": 6}}, "lose": {"standing": {"public": -3}},
		"reel": ["Live on the health panel tonight. Wore the blue shirt. They trust blue. #OnAir", "stage"],
		"mum": "Varun was on TV. Your father watched it with the sound off. That's his protest."},
	"nurses_fund": {"name": "the nurses' training fund",
		"what": "This month's Young Doctor prize: the DMA nurses' training fund, for the winner's hospital. Grace has read the rules twice.",
		"won": "The nurses' training fund is Riverside's. Grace said 'good'. From Grace, that's a parade.",
		"lost": "The nurses' training fund went to CarePlus. Two of your nurses have asked about CarePlus's course. Politely. In writing.",
		"win": {"xp": 150, "standing": {"staff": 6}}, "lose": {"standing": {"staff": -3}},
		"reel": ["Investing in our nurses, because we care. Literally. CarePlus. #Team", "group"],
		"mum": "Varun's hospital won something for nurses. I said you have the best nurses. Grace once sent me a recipe."},
	"dinner": {"name": "the Governor's dinner",
		"what": "This month's Young Doctor prize: dinner at the Governor's house, with a speech. Three forks per person. Nobody knows why.",
		"won": "The Governor's dinner is yours. You used the right fork twice. The speech was four minutes. Iyer timed it.",
		"lost": "The Governor's dinner went to Varun. He gave a twelve-minute speech. The soup went cold. Twice.",
		"win": {"xp": 300, "grief": -10},
		"reel": ["Dinner with the Governor. Three forks. I used all of them. #Leadership", "food"],
		"mum": "Varun had dinner with the Governor. His mother told the whole building. The lift man knows."},
	"ambulance": {"name": "the donated ambulance",
		"what": "This month's Young Doctor prize: a new ambulance, donated to the winner's hospital by a jeweller. It plays a tune when it reverses.",
		"won": "The donated ambulance is Riverside's. It reverses to a wedding song. Priya has asked for it to be changed. Tom has asked for it to stay.",
		"lost": "The donated ambulance went to CarePlus. It drove past your gate this morning. Slowly. Playing its tune.",
		"win": {"xp": 150, "standing": {"public": 4, "money": 2}}, "lose": {"standing": {"public": -2}},
		"reel": ["New wheels for CarePlus. It plays music. So do I. #Ambulance", "hoarding"],
		"mum": "A new ambulance went to Varun's hospital. It has his name in small letters. His mother says big letters."},
}
const STORY_PRIZES := {4: "parking", 9: "textbook", 14: "goa", 19: "profile", 24: "fellowship"}
const CHIEF_PRIZES := ["grant", "panel", "nurses_fund", "dinner", "ambulance"]
## A tie: the DMA splits it.
const SPLIT := "Last month's Young Doctor prize, %s, was a tie. The DMA has split it. Neither of you is happy. Good."

## The batch group's own table at the end of a month: Neel's spreadsheet,
## with the three who aren't racing filling the rest.
const TABLE_REST := [
	["Neel, 2 (was on time twice)", "Rocky, 1 (found the library)", "Sana, disqualified (Ohio)"],
	["Neel, 3 (moisturised daily)", "Rocky, 1 (remembered his own name)", "Sana, 0 (asleep, different time zone)"],
	["Rocky, 4 (passed a mock test, cried)", "Neel, 2 (patient said he looks twelve)", "Sana, still in Minnesota, still cold"],
	["Sana, 5 (got an interview, flex)", "Neel, 1 (lost his stethoscope, found it on his neck)", "Rocky, 0 (library closed, he was inside)"],
	["Neel, 2 (sunscreen streak)", "Sana, 2 (Ohio has better coffee, she says)", "Rocky, minus 1 (fell asleep in a mock test)"],
]


## The first day of the stretch a day belongs to.
static func stretch_start(day: int) -> int:
	if day >= STRETCHES[STRETCHES.size() - 1]:
		var chief_first: int = STRETCHES[STRETCHES.size() - 1]
		return chief_first + ((day - chief_first) / CHIEF_STRETCH) * CHIEF_STRETCH
	var found := 0
	for start: int in STRETCHES:
		if day >= start:
			found = start
	return found


## The stretch's last day.
static func stretch_end(day: int) -> int:
	var start := stretch_start(day)
	if start >= STRETCHES[STRETCHES.size() - 1]:
		return start + CHIEF_STRETCH - 1
	var index := STRETCHES.find(start)
	return int(STRETCHES[index + 1]) - 1


## Varun's par for a day, in tenths of a point.
static func par(day: int) -> int:
	var start := stretch_start(day)
	var base := int(PAR.get(mini(start, STRETCHES[STRETCHES.size() - 1]), 65))
	if day >= PAR_RISE_FROM:
		base += 5 * (1 + (day - PAR_RISE_FROM) / PAR_RISE_EVERY)
	return mini(base, MOST_PAR)


## His day: [points beyond par, what he did].
static func day_entry(day: int) -> Array:
	return DAYS[absi(("varun_%d" % day).hash()) % DAYS.size()]


static func racing(profile: PlayerProfile) -> bool:
	return profile.day >= FIRST_DAY


## The prize for the month that starts on a day.
static func prize_for(profile: PlayerProfile, start: int) -> String:
	if STORY_PRIZES.has(start):
		return str(STORY_PRIZES[start])
	var month := maxi(0, (start - CHIEF_FIRST) / CHIEF_STRETCH)
	var round_of := month / CHIEF_PRIZES.size()
	var order := SeededRandom.new(absi(hash("%s|prizes|%d" % [profile.name, round_of])) % 1000003 + 1).shuffled(CHIEF_PRIZES)
	return str(order[month % CHIEF_PRIZES.size()])


static func prize(id: String) -> Dictionary:
	return PRIZES.get(id, {})


## As a ward day begins: a new stretch starts counting from the career's
## counters now. The month before is settled first: who scored more in it,
## and who gets its prize.
static func begin_day(profile: PlayerProfile) -> void:
	if not racing(profile):
		return
	var start := stretch_start(profile.day)
	var was := profile.count("rival_from")
	var current := profile.count("rival_v") == VERSION
	if was == start and current:
		return
	if current and was >= FIRST_DAY and was < start:
		_settle(profile, was)
	profile.set_count("rival_from", start)
	profile.set_count("rival_v", VERSION)
	# A career that reaches the race partway through a month (a save from
	# before there was a race, or before the points) only races him from
	# today.
	profile.set_count("rival_since", profile.day)
	for counter: String in POINTS:
		profile.set_count("rival_b_" + counter, profile.count(counter))
	profile.set_count("rival_announced", 0)


static func _settle(profile: PlayerProfile, was: int) -> void:
	var mine := _score(profile)
	var his_points := his(profile, stretch_end(was))
	var ahead := mine - his_points
	var key := "rival_won" if ahead >= TIE else ("rival_lost" if ahead <= -TIE else "rival_tied")
	profile.add_count(key, 1)
	var id := prize_for(profile, was)
	var who := "you" if ahead >= TIE else ("varun" if ahead <= -TIE else "tie")
	Record.note(profile, "prize", {"w": id, "x": who, "v": mine, "s": his_points, "b": was})
	profile.set_count("rival_settled", profile.day)
	var entry := prize(id)
	if who == "you":
		profile.add_count("prizes_won", 1)
		profile.set_flag("prize_" + id)
		var win: Dictionary = entry.get("win", {})
		if win.has("xp"):
			profile.total_xp += int(win["xp"])
		if win.has("grief"):
			Life.grieve(profile, int(win["grief"]))
		if win.has("standing") and Standing.started(profile):
			Standing.change(profile, win["standing"])
	elif who == "varun":
		var lose: Dictionary = entry.get("lose", {})
		if lose.has("standing") and Standing.started(profile):
			Standing.change(profile, lose["standing"])


## What the doctor has scored this stretch, by counter group: [[group,
## points]], and the total in yours(). Empty between months.
static func breakdown(profile: PlayerProfile) -> Array:
	return _groups(profile) if _counting(profile) else []


## The points by group since the month began, whatever day it is now (the
## month is settled the morning after it ends).
static func _groups(profile: PlayerProfile) -> Array:
	var found: Array = []
	if profile.count("rival_v") != VERSION:
		return found
	for group: Array in GROUPS:
		var sum := 0
		for counter: String in group[1]:
			sum += int(POINTS[counter]) * maxi(0, profile.count(counter) - profile.count("rival_b_" + counter))
		found.append([str(group[0]), sum])
	return found


static func _score(profile: PlayerProfile) -> int:
	var total := 0
	for entry: Array in _groups(profile):
		total += int(entry[1])
	return maxi(0, total)


static func _counting(profile: PlayerProfile) -> bool:
	return profile.count("rival_v") == VERSION and profile.count("rival_from") == stretch_start(profile.day)


## What the player has scored this stretch (never below nothing).
static func yours(profile: PlayerProfile) -> int:
	return _score(profile) if _counting(profile) else 0


## What Varun has scored this stretch by the end of a day.
static func his(profile: PlayerProfile, through_day: int) -> int:
	var start := stretch_start(through_day)
	if profile.count("rival_from") == start:
		start = maxi(start, profile.count("rival_since"))
	var tenths := 0
	for day in range(start, through_day + 1):
		tenths += par(day) + 10 * int(day_entry(day)[0])
	return maxi(0, int(round(tenths / 10.0)))


## How far ahead the player is at the end of a day (behind when negative).
static func lead(profile: PlayerProfile, through_day: int) -> int:
	return yours(profile) - his(profile, through_day)


## Varun's WhatsApp on the end card of Day 1, before the race begins.
const FIRST_MESSAGE := "Varun on WhatsApp: \"Day one at CarePlus: a car, a parking spot, a nameplate. Day one at Riverside? Let me guess. A pager.\" Your race starts on Day 4."


## The end-of-day card's line about the race, or "".
static func line(profile: PlayerProfile, day: int) -> String:
	if day == 1:
		# The first evening: he's not racing you yet, just letting you know.
		return FIRST_MESSAGE
	if not racing(profile) or not _counting(profile):
		return ""
	var ahead := lead(profile, day)
	var pick := absi(("race_%d" % day).hash())
	var said := LEVEL
	if absi(ahead) >= TIE:
		var text: String = (AHEAD if ahead > 0 else BEHIND)[pick % AHEAD.size()]
		said = text % absi(ahead)
	if day == stretch_end(day):
		said += " The month ends tonight. The prize: %s." % str(prize(prize_for(profile, stretch_start(day))).get("name", ""))
	return said


## The morning's word on the race, once a month: how last month's prize
## went (the morning it is settled) and what this month's prize is. [] on
## any other morning.
static func morning(profile: PlayerProfile) -> Array[String]:
	var said: Array[String] = []
	if not _counting(profile) or profile.count("rival_announced") > 0:
		return said
	profile.set_count("rival_announced", 1)
	if profile.count("rival_settled") == profile.day:
		var last := Record.last(profile, "prize")
		var entry := prize(str(last.get("w", "")))
		match str(last.get("x", "")):
			"you":
				said.append(str(entry.get("won", "")))
			"varun":
				said.append(str(entry.get("lost", "")))
			"tie":
				said.append(SPLIT % str(entry.get("name", "")))
	said.append(str(prize(prize_for(profile, stretch_start(profile.day))).get("what", "")))
	return said.filter(func(text: String) -> bool: return not text.is_empty())


## "Months won: you 2, Varun 1" (and the ties), or "" before a month is settled.
static func record(profile: PlayerProfile) -> String:
	var won := profile.count("rival_won")
	var lost := profile.count("rival_lost")
	var tied := profile.count("rival_tied")
	if won + lost + tied == 0:
		return ""
	var said := "Months won: you %d, %s %d" % [won, SHORT, lost]
	if tied > 0:
		said += ", %d level" % tied
	return said


## The prizes the doctor has won, for the casebook: "Goa conference, the
## newspaper profile", or "".
static func prizes_won(profile: PlayerProfile) -> Array[String]:
	var found: Array[String] = []
	for entry: Dictionary in profile.record:
		if str(entry.get("k", "")) == "prize" and str(entry.get("x", "")) == "you":
			found.append(str(prize(str(entry.get("w", ""))).get("name", "")))
	return found


## His title, the same rung as the player's (they graduated together),
## except that the Chief's job went to the player.
static func title(profile: PlayerProfile) -> String:
	if profile.rank_held >= Rank.CHIEF:
		return "Head of Surgery, CarePlus"
	return "%s, CarePlus" % Rank.title(profile.rank_held)


## The weekday of a Chief's day: 0 Monday to 6 Sunday. Day 28, the new
## intern's first morning, is a Monday, and the Chief's days run on with
## no time jumps.
## Varun's trolley-run time in seconds, from his reels (1.32): he posts a
## new one every week, a little quicker as the months go, never under
## RUN_FASTEST. The CarePlus corridor is shorter, which he never mentions.
const RUN_FIRST := 14.6
const RUN_GAIN := 0.05
const RUN_FASTEST := 11.8
## The doctor's best run, in tenths of a second (0: none yet).
const RUN_BEST := "run_best_tenths"
const RUN_BEAT := "runs_beat_varun"


static func run_time(profile: PlayerProfile, day: int) -> float:
	var week := maxi(0, day - FIRST_DAY) / 7
	var wiggle := float(absi(hash("varun_run|%d|%d" % [profile.count("hospital_seed"), week])) % 7 - 3) / 10.0
	var time := maxf(RUN_FASTEST, RUN_FIRST - RUN_GAIN * float(week * 7) + wiggle)
	return roundf(time * 10.0) / 10.0


## Notes a finished run's time and says how it stands: the time, the best,
## and Varun's. True in "beat" the first time Varun's time is beaten.
static func note_run(profile: PlayerProfile, day: int, seconds: float, arrived: bool) -> Dictionary:
	var tenths := int(roundf(seconds * 10.0))
	var before := profile.count(RUN_BEST)
	var best := arrived and (before == 0 or tenths < before)
	if best:
		profile.set_count(RUN_BEST, tenths)
	var his := run_time(profile, day)
	var first_beat := arrived and seconds < his and profile.count(RUN_BEAT) == 0
	if arrived and seconds < his:
		profile.add_count(RUN_BEAT, 1)
	var parts: Array[String] = []
	if arrived:
		parts.append("%.1f s%s" % [seconds, ", your best" if best else ""])
		if not best and before > 0:
			parts.append("best %.1f s" % (before / 10.0))
	parts.append("Varun's reel: %.1f s" % his)
	return {"text": " · ".join(parts), "best": best, "beat": first_beat}


static func weekday(day: int) -> int:
	return posmod(day - CHIEF_FIRST, 7)


## Which Monday clue a day's reel carries (0 for the first), or -1.
static func monday_clue(day: int) -> int:
	if day < CHIEF_FIRST + 7 or weekday(day) != 0:
		return -1
	var index := (day - CHIEF_FIRST) / 7 - 1
	return index if index < MONDAYS.size() else -1


## How many of the Monday reels the doctor has had on the phone and looked
## at (the feed opened after it was posted).
static func clues_seen(profile: PlayerProfile) -> int:
	var seen := PhoneBook.seen_stamp(profile, "feed")
	var found := 0
	for index in MONDAYS.size():
		var day: int = CHIEF_FIRST + 7 * (index + 1)
		if day > profile.day:
			break
		if PhoneBook.stamp(day, PhoneWriter.MONDAY_AT) <= seen:
			found += 1
	return found


## The phone's word on the race the morning a month is settled: his reel
## and Mum's text when he won the prize, the batch group's table either
## way, and a word from Sana when it was the doctor. PhoneBook items, for
## the days from first to last.
static func items(profile: PlayerProfile, first: int, last: int) -> Array:
	var found: Array = []
	for entry: Dictionary in Record.between(profile, "prize", first, last):
		var day := int(entry.get("d", 0))
		var id := str(entry.get("w", ""))
		var info := prize(id)
		var who := str(entry.get("x", ""))
		var mine := int(entry.get("v", 0))
		var his_points := int(entry.get("s", 0))
		if who == "varun":
			var reel: Array = info.get("reel", ["", "hoarding"])
			var post := PhoneWriter.message("prize_reel_%d" % day, "", "varun", str(reel[0]), day, 9 * 60 + 40)
			post["kind"] = "feed"
			post["photo"] = str(reel[1])
			post["likes"] = 2400 + absi(hash(id)) % 3000
			found.append(post)
			found.append(PhoneWriter.message("prize_mum_%d" % day, "family", "mum", str(info.get("mum", "")), day, 12 * 60 + 15))
		elif who == "you":
			found.append(PhoneWriter.message("prize_sana_%d" % day, "batch", "sana",
				"Congratulations from Ohio! %s. Varun, say congratulations. Varun. VARUN." % _cap(str(info.get("name", ""))), day, 9 * 60 + 55))
			found.append(PhoneWriter.message("prize_varun_%d" % day, "batch", "varun",
				"Congrats. Genuinely. The DMA's scoring is very... generous to government-style hospitals.", day, 10 * 60 + 20))
		found.append(PhoneWriter.message("prize_table_%d" % day, "batch", "neel", table(profile, int(entry.get("b", 0)), mine, his_points),
			day, 11 * 60 + 5))
	return found


## Neel's unofficial table for a month that ended.
static func table(profile: PlayerProfile, start: int, mine: int, his_points: int) -> String:
	var you := "%s, %d" % [profile.called(), mine]
	var him := "Varun, %d" % his_points
	var top := [you, him] if mine >= his_points else [him, you]
	var rest: Array = TABLE_REST[absi(start * 7 + 3) % TABLE_REST.size()]
	return "Batch table, month ending Day %d (unofficial, my spreadsheet): 1. %s. 2. %s. 3. %s. 4. %s. 5. %s." % [
		stretch_end(start), top[0], top[1], rest[0], rest[1], rest[2]]


static func _cap(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1) if not text.is_empty() else text

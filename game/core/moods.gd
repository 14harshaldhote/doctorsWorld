class_name Moods
extends RefCounted
## People's moods (1.47.0, story/moods.json). Every main colleague has a day
## of their own: glad, tired, cross, low or restless. It comes from how far
## they trust the doctor, what they need just now (Lives), what the doctor
## said to them in the last days, and who died yesterday. It shows in their
## face and in how they stand on the ward (WardFeelings), and on the Team
## page. And they act on it without being asked: they ask for a transfer, do
## the round alone, fall asleep standing up, or pull out the good chair.
##
## An act plays on a MomentCard and takes the day's "first" (Firsts), so a day
## never has more cards than before. Each comes once a career.

const BOOK := "moods"
const KIND := "act"
## The day somebody last took something the doctor said badly, or well.
const HURT := "hurt_"
const WARM := "warm_"
## The least a single answer has to change for somebody to carry it home.
const FELT := 3
## The day the last act came, and the last by each person.
const LAST := "act_day"
const LAST_BY := "act_day_"
const ALL := ["glad", "tired", "cross", "low", "restless"]
const FACES := {"glad": AvatarConfig.Mood.HAPPY, "tired": AvatarConfig.Mood.TIRED, "cross": AvatarConfig.Mood.ANGRY,
	"low": AvatarConfig.Mood.WORRIED, "restless": AvatarConfig.Mood.FOCUSED}
## How a mood stands about: [gesture, head movement].
const STANCES := {
	"glad": [["", "nod"], ["open_hands", "tilt"]],
	"tired": [["", "down"], ["shrug", "down"]],
	"cross": [["fold_arms", ""], ["fold_arms", "shake"]],
	"low": [["", "down"], ["chest", "down"]],
	"restless": [["think", "tilt"], ["think", "up"]],
}


static func data() -> Dictionary:
	return StoryBook.chapter(BOOK)


static func rule(key: String, fallback: Variant = 0) -> Variant:
	return (data().get("rules", {}) as Dictionary).get(key, fallback)


## Everybody who has moods of their own.
static func people() -> Array:
	return (data().get("lines", {}) as Dictionary).keys()


static func has(who: String) -> bool:
	return (data().get("lines", {}) as Dictionary).has(who)


## The doctor's answer moved somebody's trust (PlayerProfile.change_trust):
## a big enough one stays with them for a day or two.
static func felt(profile: PlayerProfile, who: String, delta: int) -> void:
	if absi(delta) < FELT or not has(who):
		return
	profile.set_count((WARM if delta > 0 else HURT) + who, profile.day)


static func _roll(profile: PlayerProfile, what: String, sides: int) -> int:
	return absi(("%d|%s" % [ShiftDay.hospital_seed(profile), what]).hash()) % maxi(1, sides)


## How strongly each mood pulls at somebody today: {mood: strength}.
static func pulls(profile: PlayerProfile, who: String) -> Dictionary:
	var day := profile.day
	var trust := profile.trust(who, 50)
	var deaths := 0
	var saves := 0
	for entry: Dictionary in Record.days_before(profile, day - 1, 1):
		deaths = int(entry.get("x", 0))
	for entry: Dictionary in Record.of_day(profile, day - 1, "code") + Record.of_day(profile, day, "code"):
		if int(entry.get("s", 0)) == 0:
			deaths += 1
		else:
			saves += 1
	var recent := int(rule("hurt_days", 2))
	var hurt := profile.count(HURT + who) > 0 and day - profile.count(HURT + who) < recent
	var warm := profile.count(WARM + who) > 0 and day - profile.count(WARM + who) < recent
	var wants := 0.0
	for need_name: String in ["money", "family", "ambition"]:
		wants = maxf(wants, Lives.need(profile, who, need_name, day))
	var found := {
		"glad": (trust - 50) * 0.9 + (22.0 if warm else 0.0) + 8.0 * saves - 14.0 * deaths,
		"tired": (Lives.need(profile, who, "rest", day) - 45.0) * 0.8,
		"cross": (50 - trust) * 1.3 + (26.0 if hurt else 0.0) - (18.0 if warm else 0.0),
		"low": 17.0 * deaths,
		"restless": (wants - 62.0) * 0.9,
	}
	var nature: Dictionary = (data().get("nature", {}) as Dictionary).get(who, {})
	var drift := int(rule("drift", 24))
	for mood: String in ALL:
		found[mood] = float(found[mood]) + float(nature.get(mood, 0)) + _roll(profile, "mood|%s|%s|%d" % [who, mood, day], drift)
	return found


## Somebody's mood today: one of ALL, or "fine".
static func of(profile: PlayerProfile, who: String) -> String:
	if not has(who):
		return "fine"
	var best := "fine"
	var most := float(rule("threshold", 28))
	var found := pulls(profile, who)
	for mood: String in ALL:
		if float(found[mood]) > most:
			best = mood
			most = float(found[mood])
	return best


## The face somebody wears on the ward today.
static func face(profile: PlayerProfile, who: String) -> int:
	return int(FACES.get(of(profile, who), CastLooks.mood(who)))


## How their mood stands about: [gesture, head movement], or [] when they're
## fine. `turn` counts up, so it isn't the same twice running.
static func stance(mood: String, turn: int) -> Array:
	var options: Array = STANCES.get(mood, [])
	return [] if options.is_empty() else options[turn % options.size()]


## The mood in a word, for the Team page.
static func word(mood: String) -> String:
	return str((data().get("words", {}) as Dictionary).get(mood, mood.capitalize()))


## What the Team page saw of somebody today.
static func line(profile: PlayerProfile, who: String) -> String:
	var mood := of(profile, who)
	var options: Array = data().get("fine", []) if mood == "fine" \
			else ((data()["lines"] as Dictionary)[who] as Dictionary).get(mood, [])
	if options.is_empty():
		return ""
	return str(options[(_roll(profile, "page|" + who, options.size()) + profile.day) % options.size()])


# --- What they do about it -----------------------------------------------------------

static func acts() -> Dictionary:
	return data().get("acts", {})


static func is_act(id: String) -> bool:
	return acts().has(id)


static func card(id: String) -> Dictionary:
	return acts().get(id, {})


static func seen(profile: PlayerProfile, id: String) -> bool:
	return profile.count("moment_" + id) > 0


## Whether an act could come from how things stand today, whoever is about.
static func ripe(profile: PlayerProfile, id: String) -> bool:
	var entry := card(id)
	var who := str(entry.get("who", ""))
	if entry.is_empty() or seen(profile, id) or profile.day < int(entry.get("from_day", 0)):
		return false
	var trust := profile.trust(who, 50)
	if trust < int(entry.get("min", 0)) or trust > int(entry.get("max", 100)):
		return false
	var last := profile.count(LAST_BY + who)
	if last > 0 and profile.day - last < int(rule("same_person_days", 5)):
		return false
	if str((entry.get("when", {}) as Dictionary).get("yesterday", "")) == "death" and not _death_yesterday(profile):
		return false
	return of(profile, who) in (entry.get("mood", []) as Array)


static func _death_yesterday(profile: PlayerProfile) -> bool:
	return profile.wall.any(func(entry: Dictionary) -> bool: return int(entry.get("day", 0)) == profile.day - 1)


## The act due now, or "": somebody on the floor whose mood has got the better
## of them. The strongest mood goes first.
static func due(profile: PlayerProfile, present: Callable) -> String:
	if profile.day < int(rule("from_day", 5)) or profile.count(Firsts.DAY) == profile.day:
		return ""
	var last := profile.count(LAST)
	if last > 0 and profile.day - last < int(rule("gap_days", 2)):
		return ""
	var best := ""
	var most := -INF
	for id: String in acts():
		if not present.call(str(card(id).get("who", ""))) or not ripe(profile, id):
			continue
		var who := str(card(id)["who"])
		var strength := float(pulls(profile, who)[of(profile, who)]) + _roll(profile, "act|" + id, 10)
		if strength > most:
			best = id
			most = strength
	return best


## The act is on its way to the card: it takes the day's "first".
static func queued(profile: PlayerProfile, id: String) -> void:
	Firsts.queued(profile)
	profile.set_count(LAST, profile.day)
	profile.set_count(LAST_BY + str(card(id).get("who", "")), profile.day)


## What the doctor chose (Feelings.choose has moved trust): grief eases a
## little, and the record keeps it for the diary.
static func chosen(profile: PlayerProfile, id: String, choice_id: String) -> void:
	for choice: Dictionary in card(id).get("choices", []):
		if str(choice.get("id", "")) == choice_id and choice.has("ease"):
			Life.grieve(profile, -int(choice["ease"]))
	Record.note(profile, KIND, {"w": id, "c": choice_id})


## The diary's sentence for what somebody did on a day, or "".
static func diary_line(profile: PlayerProfile, day: int) -> String:
	for entry: Dictionary in Record.of_day(profile, day, KIND):
		var found := str(card(str(entry.get("w", ""))).get("diary", ""))
		if not found.is_empty():
			return found
	return ""


## Every spoken line, for the checks: [{who, text}].
static func every_line() -> Array:
	var found := []
	for id: String in acts():
		var entry := card(id)
		found.append({"who": str(entry["line"]["say"]), "text": str(entry["line"]["text"])})
		for choice: Dictionary in entry.get("choices", []):
			found.append({"who": str(choice["line"]["say"]), "text": str(choice["line"]["text"])})
	return found

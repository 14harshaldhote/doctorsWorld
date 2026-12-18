class_name Codes
extends RefCounted
## The codes that are different (1.32.0). A code blue used to come about
## every second day, the same scene each time, and by the twentieth it was
## a chore. Now the doctor's own code comes about one day in four, from
## Day 6 (story/codes.json), and the first few are each a different kind,
## once a career, in order:
##
##   family     someone collapses with their family beside them: let them
##              stay and watch, or take them out
##   child      a small child, floppy from diarrhoea: fifteen and two, one
##              hand, a smaller chest
##   stop       an old woman with a signed do-not-resuscitate form: the
##              right thing is not to start
##   colleague  Ganpat-kaka, the porter who has pushed trolleys here for
##              thirty years
##
## A kind waits for the next code day if the doctor isn't in casualty for
## it, so none is ever lost. After the four, a code is a code. The day's
## code is settled when the shift is made (ShiftDay.make), from the career's
## seed and what has been played, so a day started again brings the same.

const BOOK := "codes"
## Which kinds have been played (a bit each, in SPECIALS order).
const PLAYED := "code_kinds"
const SPECIALS := ["family", "child", "stop", "colleague"]
## Grace is a patient on Day 35 and off until Day 42: the codes she comes
## down for wait until she's back.
const GRACE_DOWN := 35
const GRACE_BACK := 42


static func book() -> Dictionary:
	return StoryBook.chapter(BOOK) as Dictionary


static func first_day() -> int:
	return int(book().get("first_day", 6))


## The career's code days up to a day: the first on Day 6, then every three
## to five days (from the career's seed).
static func days_upto(profile: PlayerProfile, last: int) -> Array[int]:
	var found: Array[int] = []
	var gap: Array = book().get("gap", [3, 5])
	var dice := SeededRandom.new(absi(hash("codes|%d" % ShiftDay.hospital_seed(profile))) % 1000003 + 1)
	var day := first_day()
	while day <= last:
		found.append(day)
		day += dice.next_int_in(int(gap[0]), int(gap[1]))
	return found


static func is_code_day(profile: PlayerProfile, day: int) -> bool:
	return day >= first_day() and days_upto(profile, day).has(day)


static func played(profile: PlayerProfile, kind: String) -> bool:
	var bit := SPECIALS.find(kind)
	return bit >= 0 and (profile.count(PLAYED) >> bit) & 1 == 1


static func mark_played(profile: PlayerProfile, kind: String) -> void:
	var bit := SPECIALS.find(kind)
	if bit >= 0 and not played(profile, kind):
		profile.set_count(PLAYED, profile.count(PLAYED) | (1 << bit))


## The day's code: "" (none of the doctor's own today), "plain", or the
## first different kind not yet played whose day has come (Day 6's first
## code is always plain).
static func kind_on(profile: PlayerProfile, day: int) -> String:
	if not is_code_day(profile, day) or day == first_day():
		return "plain" if is_code_day(profile, day) else ""
	var specials: Dictionary = book().get("specials", {})
	for kind: String in SPECIALS:
		if played(profile, kind):
			continue
		var spec: Dictionary = specials.get(kind, {})
		if day < int(spec.get("from", 9999)):
			# In order: a later kind never jumps the queue.
			return "plain"
		if str(spec.get("needs", "")) == "grace_here" and day >= GRACE_DOWN and day < GRACE_BACK:
			continue
		return kind
	return "plain"


## What ShiftSim needs for the day's different code ({} for none).
static func special(profile: PlayerProfile, day: int) -> Dictionary:
	var kind := kind_on(profile, day)
	if kind in ["", "plain"]:
		return {}
	var spec: Dictionary = (book().get("specials", {}) as Dictionary).get(kind, {}).duplicate(true)
	spec["kind"] = kind
	return spec


## Fills a line's places: {called}, {first}, {age}, {their}, {company}
## ("his wife"), {company_cap} ("His wife") and {company_their} ("her
## mother's").
static func fill(text: String, patient: ShiftPatient) -> String:
	var company := str(patient.company.get("relation", ""))
	var with := ("%s %s" % [patient.their(), company]) if not company.is_empty() else "someone"
	var filled := text.replace("{called}", patient.called()).replace("{first}", str(patient.person.get("first", "")))
	filled = filled.replace("{age}", str(patient.age)).replace("{their}", patient.their())
	filled = filled.replace("{company_their}", with + "'s").replace("{company_cap}", with.substr(0, 1).to_upper() + with.substr(1))
	filled = filled.replace("{company}", with)
	return filled


## A line the patient's relative says ("" if none): said in the relative's
## own recorded voice.
static func relative_line(kind: String, moment: String) -> String:
	var said: Variant = ((book().get("relative", {}) as Dictionary).get(kind, {}) as Dictionary).get(moment, {})
	return str((said as Dictionary).get("text", "")) if said is Dictionary else ""


## Every relative's line, with who could say it, for the patient voices'
## recordings: [{kind, text, mood, sexes, ages}].
static func relative_catalogue() -> Array:
	var found := []
	var specials: Dictionary = book().get("specials", {})
	for kind: String in (book().get("relative", {}) as Dictionary):
		var lines: Dictionary = book()["relative"][kind]
		var spec: Dictionary = specials.get(kind, {})
		var ages: Array = spec.get("ages", [40, 60])
		var sexes := []
		var low := 18
		var high := 90
		for relation: String in spec.get("company", []):
			for named: String in (["wife", "husband"] if relation == "spouse" else [relation]):
				var sex := "f" if named in PatientMaker.WOMEN else "m"
				if not sex in sexes:
					sexes.append(sex)
		if kind == "child":
			# A small child's mother or father.
			sexes = ["f", "m"]
			low = PatientVoices.PARENT_AGES[0]
			high = PatientVoices.PARENT_AGES[1]
		else:
			low = maxi(18, int(ages[0]) - 35)
			high = int(ages[1]) + 5
		for moment: String in lines:
			var said: Dictionary = lines[moment]
			found.append({"kind": kind, "text": str(said.get("text", "")), "mood": str(said.get("mood", "worried")),
				"sexes": sexes, "ages": [low, high]})
	return found


# --- The talks round a code -------------------------------------------------------

static func is_talk(key: String) -> bool:
	return (book().get("talks", {}) as Dictionary).has(key)


static func steps(key: String) -> Array:
	return ((book().get("talks", {}) as Dictionary).get(key, []) as Array).duplicate(true)


## The talk before the compressions start ("" for none): the family who
## won't leave, the form that says stop.
static func before_talk(patient: ShiftPatient) -> String:
	match patient.special:
		"family":
			return "code_family_before"
		"stop":
			return "code_stop_before_" + _child_word(patient)
	return ""


## The talk after the code ("" for none), by how it went.
static func after_talk(profile: PlayerProfile, patient: ShiftPatient, survived: bool) -> String:
	var how := "saved" if survived else "lost"
	match patient.special:
		"family":
			return "code_family_%s_%s" % ["stay" if profile.has_flag("code_family_stay") else "out", how]
		"child":
			return "code_child_saved_" + patient.sex() if survived else "code_child_lost"
		"stop":
			return "code_stop_%s_%s" % ["kept" if kept(profile) else "pushed", _child_word(patient)]
		"colleague":
			return "code_colleague_" + how
	return ""


## The relative's line at the end ("" for none).
static func after_line(profile: PlayerProfile, patient: ShiftPatient, survived: bool) -> String:
	match patient.special:
		"family":
			return relative_line("family", ("stay_saved" if profile.has_flag("code_family_stay") else "out_saved")) \
				if survived else ""
		"child":
			return relative_line("child", "saved") if survived else ""
		"stop":
			return relative_line("stop", "kept" if kept(profile) else "pushed")
	return ""


## The relative's cry as the patient goes down ("" for none).
static func collapse_line(patient: ShiftPatient) -> String:
	match patient.special:
		"family":
			return relative_line("family", "collapse_" + patient.sex())
		"child", "stop":
			return relative_line(patient.special, "collapse")
	return ""


## The coach's first line for the compressions ("" for the usual).
static func cpr_start(profile: PlayerProfile, patient: ShiftPatient) -> String:
	match patient.special:
		"colleague":
			return "start_kaka"
		"family":
			if profile.has_flag("code_family_stay"):
				return "start_family_her" if patient.sex() == "f" else "start_family"
		"stop":
			return "start_stop"
	return ""


## The doctor kept the form's wishes (no CPR).
static func kept(profile: PlayerProfile) -> bool:
	return profile.has_flag("code_stop_kept")


static func _child_word(patient: ShiftPatient) -> String:
	return "son" if str(patient.company.get("relation", "")) == "son" else "daughter"

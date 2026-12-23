class_name CprTask
extends TrainingTask
## A cardiac arrest (stage 29, physics): someone has collapsed and the
## doctor runs the resuscitation. The chest is a real spring (SpringChest):
## hold to push, lift to let it come back up, about two a second.
##
##   check     tap and shout, call the crash team, look for breathing
##   compress  thirty compressions: 5 to 6 cm deep, 100 to 120 a minute,
##             all the way back up between each
##   breaths   two squeezes of the bag, a second each
##   rhythm    once the crash trolley is here: pads on, read the monitor,
##             shock or don't
##   charging  the defibrillator charges (keep pushing while it does)
##   clear     hands off, everyone clear, shock
##   decide    after the fourth rhythm check with no pulse: keep going,
##             or call it
##
## Each rhythm check after the first may find a pulse. The chance comes
## from how good the last round of CPR was and whether a shockable heart
## got its shock: doing it right is the score, but it doesn't buy a life
## (a doomed patient never comes back, however good the CPR). Rolls come
## from the patient's own seed, so the same arrest goes the same way.
##
## Every coaching line is a fixed call-out in LINES, so each is recorded
## whole and may repeat, like an operation's steps.

## Seconds after the call before the crash trolley arrives.
const HELP_ARRIVES := 9.0
const COMPRESSIONS := 30
## A small child, with two of us there: fifteen, then two breaths (1.32.0).
const CHILD_COMPRESSIONS := 15
const BREATHS := 2
## Squeezing the bag faster than this blows air into the stomach.
const BREATH_GAP := 0.8
const CHARGE_TIME := 3.0
## Rhythm checks before the team asks whether to stop, and the most there
## can be.
const CHECKS_BEFORE_ASKING := 4
const MOST_CHECKS := 5
## Rates a minute that count as right.
const RATE_FROM := 100.0
const RATE_TO := 120.0

## Every line the coach can say: {key: text}.
const LINES := {
	"start": "He's down! No pulse I can feel. Doctor, you're running this.",
	"start_her": "She's down! No pulse I can feel. Doctor, you're running this.",
	"shout": "No response. Nothing.",
	"help": "Crash team called. I'm bringing the trolley.",
	"breathing": "Not breathing. Just that gasping. That's not breathing.",
	"help_first": "Call for help first, Doctor. Two hands can't run an arrest.",
	"push": "Hands in the middle of the chest. Push hard, push fast.",
	"deeper": "Deeper. You're tickling him.",
	"deeper_her": "Deeper. You're tickling her.",
	"too_deep": "Too deep. Ease off a little.",
	"crack": "That was a rib. It happens. Keep going.",
	"faster": "Faster.",
	"slower": "Slower. Let the heart fill.",
	"recoil": "Let the chest come all the way up.",
	"good": "Good. Keep that.",
	"thirty": "Thirty. Two breaths.",
	"breath": "Squeeze. Slowly.",
	"breath_fast": "Slower, slower. You're filling the stomach.",
	"back_on": "Back on the chest.",
	"trolley": "Trolley's here. Pads on.",
	"trolley_late": "I've brought the trolley myself. Nobody called. Pads on.",
	"vf": "That's VF. Shockable.",
	"asystole": "Flat line. Asystole. Not shockable.",
	"vf_again": "Still VF.",
	"asystole_again": "Still asystole.",
	"charging": "Charging. Keep pushing while it charges.",
	"clear": "Charged. Hands off. Everyone clear!",
	"hands_on": "Hands off, Doctor! You'll shock yourself!",
	"shocked": "Shock delivered. Straight back on the chest.",
	"no_shock_vf": "That was VF, Doctor. It needed the shock.",
	"shock_flat": "You can't shock a flat line. Back on the chest.",
	"right_no_shock": "No shock. Back on the chest.",
	"adrenaline": "Adrenaline in. One milligram.",
	"adrenaline_early": "Adrenaline in. Bit early for a shockable heart, but in.",
	"adrenaline_due": "Doctor, adrenaline's due.",
	"pulse": "Wait. Pulse! I've got a pulse!",
	"ask": "Still nothing, Doctor. We've given it everything. Your call.",
	"keep_going": "One more round, then.",
	"called": "Time of death noted.",
	# The codes that are different (1.32.0, Codes): a small child, a colleague,
	# a family watching, a patient whose wishes the doctor overruled.
	"start_child": "Not breathing. No pulse. Doctor, start. Fifteen and two, one hand.",
	"push_child": "One hand, middle of the chest. A third of the way down. Fast.",
	"deeper_child": "A little deeper. A third of the chest.",
	"too_deep_child": "Too deep. Small chest, Doctor. Ease off.",
	"fifteen": "Fifteen. Two breaths.",
	"adrenaline_child": "Adrenaline in. Ten micrograms a kilo. I've done the maths twice.",
	"start_kaka": "He's down. No pulse. Doctor, it's Ganpat-kaka. Please.",
	"start_family": "He's down. No pulse. The family's right here, Doctor. You're running this.",
	"start_family_her": "She's down. No pulse. The family's right here, Doctor. You're running this.",
	"start_stop": "No pulse. Starting compressions. Because you said so.",
}

## The heart's rhythm, as the monitor shows it once the pads are on.
enum Rhythm { VF, ASYSTOLE, PULSE }

var phase := "check"
var chest := SpringChest.new()
## The coach's latest call-out key.
var said := ""
## Who the patient is, for the lines ("he" or "she").
var she := false
## Never comes back, however good the CPR.
var doomed := false
var rhythm: int = Rhythm.VF
## What the doctor has done in the check.
var shouted := false
var called_help := false
var checked_breathing := false
## Seconds since help was called (-1: not called).
var help_clock := -1.0
var trolley_here := false
var pads_on := false
## Compressions in this set of thirty, and breaths in this pair.
var in_set := 0
var breaths := 0
var since_breath := 99.0
## Rhythm checks so far, and the decisions made at them.
var checks := 0
var right_calls := 0
var wrong_calls := 0
var shocks := 0
## Tried to shock with hands on the chest.
var shocked_self := false
var adrenaline_given := false
var adrenaline_late := false
var adrenaline_early := false
## Seconds charging, and the compressions pushed while it charged.
var charge_clock := 0.0
var survived := false
var gave_up := false
## A shock just went in: the body jolts (the view reads and clears it).
var jolt := false
var _rng: SeededRandom
var _last_check_shocked := false
## Compressions at the start of this round, for its quality.
var _round_from := 0
var _helped_before_pushing := true
## Adrenaline came due at some point (a flat line, or VF after two shocks).
var _adrenaline_due := false
## Times the team has asked whether to stop.
var asks := 0
## A small child (1.32.0): fifteen and two, one hand, a smaller chest, and
## a heart that stopped for want of fluid and air, not a shockable one.
var child := false


## options (1.32.0): "child" (a small child's arrest) and "start" (the
## coach's first line, for a code that is different: a colleague, a family
## watching).
func _init(patient_seed: int = 1, is_doomed: bool = false, is_she: bool = false, cardiac: bool = true,
		options: Dictionary = {}) -> void:
	id = "cpr"
	she = is_she
	doomed = is_doomed
	child = bool(options.get("child", false))
	if child:
		chest = SpringChest.child()
	_rng = SeededRandom.new(patient_seed * 7919 + 13)
	var vf_chance := 0.6 if cardiac else 0.25
	rhythm = Rhythm.VF if _rng.chance(vf_chance) and not child else Rhythm.ASYSTOLE
	var first := str(options.get("start", ""))
	if not LINES.has(first):
		first = "start_child" if child else ("start_her" if she else "start")
	_call(first)


static func all_lines() -> Array[String]:
	var lines: Array[String] = []
	for key: String in LINES:
		lines.append(str(LINES[key]))
	return lines


# --- The doctor's actions ------------------------------------------------------

## The check: "shout", "help" or "breathing".
func check(step: String) -> void:
	if finished or phase != "check":
		return
	match step:
		"shout":
			shouted = true
			_call("shout")
		"help":
			if not called_help:
				called_help = true
				help_clock = 0.0
			_call("help")
		"breathing":
			checked_breathing = true
			_call("breathing")
			_start_compressions()


## Starts compressions straight away (skipping whatever's left of the check).
func begin() -> void:
	if finished or phase != "check":
		return
	_start_compressions()


## The hands on the chest: down or up. Only the chest knows depth.
func press(down: bool) -> void:
	if finished:
		return
	if down and phase == "check":
		_start_compressions()
	if phase in ["compress", "charging", "clear"]:
		chest.press(down)
	elif not down:
		chest.press(false)


## True while the last compression was deep enough and the pace is right.
func in_rhythm() -> bool:
	if chest.compressions.is_empty():
		return false
	var rate := chest.rate()
	var made: Dictionary = chest.compressions[-1]
	return chest.good_depth(float(made["peak"])) and rate >= RATE_FROM - 5.0 and rate <= RATE_TO + 5.0


## One squeeze of the bag.
func breathe() -> void:
	if finished or phase != "breaths":
		return
	if since_breath < BREATH_GAP:
		_call("breath_fast", true)
		since_breath = 0.0
		return
	breaths += 1
	since_breath = 0.0
	if breaths >= BREATHS:
		breaths = 0
		_after_breaths()
	else:
		_call("breath")


## Sticks the pads on, once the trolley is here.
func put_pads() -> void:
	if finished or phase != "rhythm" or pads_on:
		return
	pads_on = true
	_read_rhythm()


## The rhythm check's call: shock or not.
func decide_shock(shock: bool) -> void:
	if finished or phase != "rhythm" or not pads_on:
		return
	checks += 1
	if rhythm == Rhythm.VF:
		if shock:
			right_calls += 1
			phase = "charging"
			charge_clock = 0.0
			_call("charging")
			return
		wrong_calls += 1
		_last_check_shocked = false
		_call("no_shock_vf", true)
	else:
		if shock:
			wrong_calls += 1
			_call("shock_flat", true)
		else:
			right_calls += 1
			_call("right_no_shock")
		_last_check_shocked = false
	_new_round()


## Delivers the shock, once charged. Refused while the hands are on.
func shock() -> void:
	if finished or phase != "clear":
		return
	if chest.held or chest.depth > SpringChest.COUNTED:
		shocked_self = true
		_call("hands_on", true)
		return
	shocks += 1
	jolt = true
	_last_check_shocked = true
	_call("shocked")
	_new_round()


func give_adrenaline() -> void:
	if finished or adrenaline_given or not trolley_here or phase in ["check", "decide"]:
		return
	adrenaline_given = true
	if rhythm == Rhythm.VF and shocks < 2:
		adrenaline_early = true
		_call("adrenaline_early")
	else:
		adrenaline_late = checks > (1 if rhythm == Rhythm.ASYSTOLE else 3)
		_call("adrenaline_child" if child else "adrenaline")


## Whether "keep going" is still on offer at the question.
func can_keep_going() -> bool:
	return checks < MOST_CHECKS


## After the fourth check without a pulse: go on (true) or stop.
func keep_going(go_on: bool) -> void:
	if finished or phase != "decide":
		return
	if go_on and can_keep_going():
		_call("keep_going")
		phase = "rhythm"
		return
	gave_up = true
	_call("called")
	_end()


# --- Time ------------------------------------------------------------------------

func tick(delta: float) -> void:
	super.tick(delta)
	if finished:
		return
	since_breath += delta
	if help_clock >= 0.0 and not trolley_here:
		help_clock += delta
		if help_clock >= HELP_ARRIVES:
			trolley_here = true
	var done := chest.advance(delta)
	if phase == "charging":
		charge_clock += delta
		if charge_clock >= CHARGE_TIME:
			phase = "clear"
			_call("clear")
	for made in done:
		_on_compression(made)


# --- Reading it ---------------------------------------------------------------

func instruction() -> String:
	match phase:
		"check":
			return "Check them: shout, call for help, look for breathing"
		"compress":
			return "Hold to push, lift to let it rise: %d of %d" % [in_set, set_size()]
		"breaths":
			return "Squeeze the bag: breath %d of %d" % [breaths + 1, BREATHS]
		"rhythm":
			return "Read the rhythm: shock or no shock?" if pads_on else "Put the pads on"
		"charging":
			return "Charging: keep pushing"
		"clear":
			return "Hands off the chest, then shock"
		"decide":
			return "Keep going, or call it?"
	return "Pulse back" if survived else "Time of death"


## Compressions in a set: thirty, or fifteen for a small child.
func set_size() -> int:
	return CHILD_COMPRESSIONS if child else COMPRESSIONS


func progress() -> float:
	if finished:
		return 1.0
	return clampf(float(checks) / CHECKS_BEFORE_ASKING, 0.0, 1.0)


## How good the compressions were, 0 to 1, over a span of them.
func quality(from: int = 0) -> float:
	var span := chest.compressions.slice(from)
	if span.is_empty():
		return 0.0
	var deep := 0
	var recoiled := 0
	for made: Dictionary in span:
		if chest.good_depth(float(made["peak"])):
			deep += 1
		if not bool(made["leaned"]):
			recoiled += 1
	var timed := 0
	var gaps := 0
	for index in range(1, span.size()):
		var gap := float(span[index]["at"]) - float(span[index - 1]["at"])
		# Gaps across breaths or a rhythm check aren't the rate.
		if gap > 1.5:
			continue
		gaps += 1
		var per_minute := 60.0 / maxf(0.01, gap)
		if per_minute >= RATE_FROM - 5.0 and per_minute <= RATE_TO + 5.0:
			timed += 1
	var rate_part := float(timed) / gaps if gaps > 0 else 0.0
	return 0.5 * deep / span.size() + 0.3 * rate_part + 0.2 * recoiled / span.size()


func score() -> int:
	var points := 0
	# The check: 15.
	if shouted:
		points += 3
	if called_help and _helped_before_pushing:
		points += 7
	elif called_help:
		points += 3
	if checked_breathing:
		points += 5
	# The compressions: 40.
	points += int(round(40.0 * quality()))
	# The calls at each rhythm check, and hands off for the shock: 25.
	var calls := right_calls + wrong_calls
	if calls > 0:
		points += int(round(20.0 * right_calls / calls))
	if not shocked_self and calls > 0:
		points += 5
	# Adrenaline: 10, if it was due.
	if adrenaline_given and not adrenaline_late and not adrenaline_early:
		points += 10
	elif adrenaline_given:
		points += 5
	elif not _adrenaline_due:
		points += 10
	# Not too many cracked ribs: 10.
	points += maxi(0, 10 - chest.cracks * 3)
	return clampi(points, 0, 100)


# --- Inside ------------------------------------------------------------------

func _call(key: String, warns: bool = false) -> void:
	said = key
	_say(str(LINES[key]), warns)


func _start_compressions() -> void:
	if not called_help:
		_helped_before_pushing = false
	phase = "compress"
	in_set = 0
	_round_from = chest.compressions.size()
	if called_help:
		_call("push_child" if child else "push")
	else:
		# Nobody called: she says so (and fetches the trolley herself later).
		_call("help_first", true)


func _on_compression(made: Dictionary) -> void:
	if phase == "charging" or phase == "clear":
		return
	if phase != "compress":
		return
	in_set += 1
	var peak := float(made["peak"])
	if peak > chest.cracks_at and chest.cracks == 1:
		_call("crack", true)
	elif peak < chest.good_from - 0.4:
		_call("deeper_child" if child else ("deeper_her" if she else "deeper"), true)
	elif peak > chest.good_to + 0.3:
		_call("too_deep_child" if child else "too_deep", true)
	elif bool(made["leaned"]):
		_call("recoil", true)
	elif in_set == 6 and _adrenaline_due and not adrenaline_given:
		_call("adrenaline_due", true)
	elif in_set >= 4:
		var rate := chest.rate()
		if rate > 0.0 and rate < RATE_FROM - 5.0:
			_call("faster", true)
		elif rate > RATE_TO + 5.0:
			_call("slower", true)
		elif in_set % 10 == 0:
			_call("good")
	if in_set >= set_size():
		phase = "breaths"
		breaths = 0
		since_breath = BREATH_GAP
		chest.press(false)
		_call("fifteen" if child else "thirty")


func _after_breaths() -> void:
	if help_clock < 0.0 and not trolley_here:
		# Nobody called: by the end of the first round, the nurse goes herself.
		if in_set >= set_size() and checks == 0 and _rounds_done() >= 1:
			trolley_here = true
			_call("trolley_late", true)
			phase = "rhythm"
			return
	if trolley_here:
		if not pads_on:
			_call("trolley")
		phase = "rhythm"
		if pads_on:
			_read_rhythm()
		return
	phase = "compress"
	in_set = 0
	_call("back_on")


func _rounds_done() -> int:
	return chest.compressions.size() / set_size()


## Reads the monitor at a rhythm check: after the first, the heart may have
## come back.
func _read_rhythm() -> void:
	if checks > 0 and _pulse_back():
		rhythm = Rhythm.PULSE
		survived = true
		_call("pulse")
		_end()
		return
	if checks > 0:
		_change_rhythm()
	if checks >= MOST_CHECKS or (checks >= CHECKS_BEFORE_ASKING and asks == 0):
		phase = "decide"
		asks += 1
		_call("ask")
		return
	if rhythm == Rhythm.VF:
		_call("vf" if checks == 0 else "vf_again")
	else:
		_call("asystole" if checks == 0 else "asystole_again")


func _pulse_back() -> bool:
	if doomed:
		return false
	var chance := 0.0
	if child:
		# A child's heart stops for want of air and fluid: good CPR, oxygen
		# and adrenaline bring it back more often than a grown-up's flat line.
		chance = 0.3 + (0.12 if adrenaline_given else 0.0)
	elif rhythm == Rhythm.VF:
		chance = 0.38 if _last_check_shocked else 0.05
	else:
		chance = 0.1 + (0.08 if adrenaline_given else 0.0)
	var round_quality := quality(_round_from)
	chance *= clampf(0.3 + 0.9 * round_quality, 0.3, 1.2)
	return _rng.chance(chance)


## A heart that stays in arrest can slide from VF to a flat line.
func _change_rhythm() -> void:
	if rhythm == Rhythm.VF and _rng.chance(0.2):
		rhythm = Rhythm.ASYSTOLE


func _new_round() -> void:
	if phase == "decide":
		return
	phase = "compress"
	in_set = 0
	_round_from = chest.compressions.size()
	if trolley_here and (rhythm == Rhythm.ASYSTOLE or shocks >= 2):
		_adrenaline_due = true


func _end() -> void:
	if checked_breathing and called_help and _helped_before_pushing:
		_note(true, "You checked, called for help first and got on the chest.")
	elif not called_help:
		_note(false, "Nobody called the crash team. Without help there's no defibrillator.")
	elif not _helped_before_pushing:
		_note(false, "You pushed before calling for help. Shout first: the trolley takes time to come.")
	else:
		_note(false, "You skipped part of the check. Response, help, breathing: ten seconds, then push.")
	var good := quality()
	if good >= 0.75:
		_note(true, "Good compressions: deep enough, fast enough, the chest back up every time.")
	else:
		_note(false, "The compressions needed work. A third of the chest (about 4 to 5 cm), about two a second, all the way up between."
			if child else "The compressions needed work. 5 to 6 cm deep, about two a second, all the way up between.")
	if chest.cracks > 2:
		_note(false, "Too many cracked ribs. A small chest needs a third of its depth, no more."
			if child else "Too many cracked ribs. Deep is good; deeper than 6 cm just breaks things.")
	if wrong_calls > 0:
		_note(false, "Wrong call at the monitor. Shock VF; never shock a flat line.")
	elif right_calls > 0:
		_note(true, "Every rhythm called right.")
	if shocked_self:
		_note(false, "Hands on the chest when you went to shock. That's how doctors get shocked.")
	if adrenaline_early:
		_note(false, "Adrenaline went in before the second shock. In VF, shocks come first.")
	elif not adrenaline_given and _adrenaline_due:
		_note(false, "No adrenaline. A flat line needs it straight away; VF after the second shock.")
	if survived:
		_note(true, "Pulse back. Off to intensive care.")
	elif doomed and good >= 0.6:
		_note(true, "You did everything right. Some hearts don't restart.")
	_finish()

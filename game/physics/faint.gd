class_name Faint
extends RefCounted
## A faint that feels like one (1.27.0), from the inside.
##
## 1. The warning (WARN seconds): the doctor slows and sways; colour drains
##    from the edges in, the picture goes soft and pale, the edges close in
##    to a tunnel with specks of light at its rim; sounds go dull and far
##    away, the ears ring, and the doctor's own heart pounds, fast, then
##    slower and slower. A tap in time (between SIT_FROM and SIT_UNTIL)
##    sits the doctor down on the floor, head down, and it passes.
## 2. Out (BLACK seconds): the tunnel shuts, the sound goes, the body goes
##    down (the ward's DoctorFall). Someone rolls the doctor onto their
##    back and kneels beside them.
## 3. Coming round (EYES seconds), seen through the doctor's own eyes, flat
##    on the floor: dark red behind the eyelids, then a slit of blurred
##    light, a heavy blink, the ceiling fan swimming into shape and a
##    nurse's face leaning in; her voice muffled at first, then clearer.
## 4. Back in the room: lying there a moment, getting up slowly, and a haze
##    that takes a while to lift.
##
## This only keeps the clock and says what to show; the ward does the
## rest when tick() hands it an event:
## "hint" (tell the player they can sit), "sit" (sat down in time),
## "get_up" (up off the floor), "black" (out), "down" (the body falls),
## "lay" (onto the back), "helper" (someone kneels beside), "eyes" (first
## person), "line" (the nurse speaks), "lying" (back to the room), "rise"
## (getting up), "done".

const WARN := 6.0
## When a tap can still save it: not in the first moment (a tap already on
## its way), and not once the knees have gone.
const SIT_FROM := 0.6
const SIT_UNTIL := WARN - 0.4
const SIT_STAY := 5.5
const SIT_FADE := 5.0
const SIT_AFTER := 12.0
## Out cold: when the body goes down, is laid on its back, and someone is
## beside it.
const BLACK := 3.0
const DOWN_AT := 0.15
const LAY_AT := 2.0
const HELP_AT := 2.4
## Coming round, and when the nurse says her line.
const EYES := 7.5
const LINE_AT := 1.3
## Where a tap on the eyes view skips to (the eyes open, the line said).
const EYES_SKIP := 5.6
const LYING := 1.2
const AFTER := 25.0
## How much slower than a slip the doctor gets up after a faint, and after
## sitting it out.
const GET_UP_SLOW := 1.7
const SIT_UP_SLOW := 1.5
## A cancelled warning (something else took over the screen) clears this fast.
const CANCEL_FADE := 2.0
## How far the edges have closed in by the end of the warning; going out
## shuts the rest.
const TUNNEL_WARN := 0.55

## The haze still there as the doctor comes round, and after sitting it out.
const HAZE := {"blur": 0.2, "grey": 0.3, "edge_blur": 0.35, "muffle": 0.35, "ghost": 0.1, "dim": 0.05, "tunnel": 0.08,
	"heart": 0.15, "ringing": 0.05}
const SAT_HAZE := {"edge_blur": 0.25, "grey": 0.15, "muffle": 0.2, "heart": 0.1}

## "warn", "sit", "sit_rising", "out", "eyes", "lying", "rising", "after",
## "fading", then "done".
var stage := "warn"
var clock := 0.0
## The doctor sat down in time.
var saved := false
var _fired := {}
var _held := {}


## Moves on by delta seconds; gives back the events that came up.
func tick(delta: float) -> Array[String]:
	var events: Array[String] = []
	if stage == "done":
		return events
	clock += delta
	match stage:
		"warn":
			_once(events, "hint", 0.8)
			if clock >= WARN:
				_go("out", events, "black")
		"sit":
			if clock >= SIT_STAY:
				_go("sit_rising", events, "get_up")
		"out":
			_once(events, "down", DOWN_AT)
			_once(events, "lay", LAY_AT)
			_once(events, "helper", HELP_AT)
			if clock >= BLACK:
				_go("eyes", events, "eyes")
		"eyes":
			_once(events, "line", LINE_AT)
			if clock >= EYES:
				_go("lying", events, "lying")
		"lying":
			if clock >= LYING:
				_go("rising", events, "rise")
		"after":
			if clock >= (SIT_AFTER if saved else AFTER):
				_go("done", events, "done")
		"fading":
			if clock >= CANCEL_FADE:
				_go("done", events, "done")
	return events


## A tap on the screen: true if this took it. In time, it sits the doctor
## down; on the eyes view it skips ahead; otherwise, while the faint holds
## the screen, nothing else gets it.
func tap() -> bool:
	match stage:
		"warn":
			if clock >= SIT_FROM and clock <= SIT_UNTIL:
				_held = levels()
				saved = true
				stage = "sit"
				clock = 0.0
				return true
			return clock >= SIT_FROM
		"eyes":
			clock = maxf(clock, EYES_SKIP)
			return true
		"out", "lying", "rising", "sit", "sit_rising":
			return true
	return false


## The doctor is on their feet again.
func stood() -> void:
	if stage == "rising" or stage == "sit_rising":
		_held = levels()
		stage = "after"
		clock = 0.0


## Something else needs the screen during the warning: it passes.
func cancel() -> void:
	if stage != "warn":
		return
	_held = levels()
	stage = "fading"
	clock = 0.0


func done() -> bool:
	return stage == "done"


## While this holds the doctor: walking, the story's timers and taps wait.
func holding() -> bool:
	return stage in ["out", "eyes", "lying", "rising", "sit", "sit_rising"]


## Seen through the doctor's own eyes, lying on the floor.
func eyes() -> bool:
	return stage == "eyes"


## How fast the doctor can still walk (a share of their walk).
func walk_share() -> float:
	if stage != "warn":
		return 1.0
	return lerpf(1.0, 0.4, _ramp(clock / WARN, 0.0, 0.8))


## 0 to 1: how soft the floor feels (Balance.woozy).
func woozy() -> float:
	match stage:
		"warn":
			return _ramp(clock / WARN, 0.05, 0.9)
		"fading":
			return 1.0 - _ease(clock / CANCEL_FADE)
	return 0.0


## The view tipping, in radians (none with Reduce motion; the ward checks).
func roll() -> float:
	match stage:
		"warn":
			return 0.05 * _ramp(clock / WARN, 0.1, 1.0) * sin(clock * 1.3)
		"eyes":
			return 0.03 * (1.0 - _ease(clock / EYES)) * sin(clock * 0.8 + 0.6)
	return 0.0


## What the eyes and ears get now (SensesView's levels, plus heart_rate).
func levels() -> Dictionary:
	match stage:
		"warn":
			var u := clock / WARN
			return {"grey": 0.9 * _ramp(u, 0.05, 0.85), "wash": 0.35 * _ramp(u, 0.3, 0.95),
				"edge_blur": 0.8 * _ramp(u, 0.0, 0.7), "blur": 0.3 * _ramp(u, 0.25, 1.0), "ghost": 0.3 * _ramp(u, 0.1, 0.6),
				"tunnel": TUNNEL_WARN * pow(_ramp(u, 0.2, 1.0), 1.4), "sparkle": _ramp(u, 0.35, 0.8),
				"dim": 0.2 * _ramp(u, 0.5, 1.0),
				"muffle": 0.85 * _ramp(u, 0.05, 0.8), "ringing": 0.9 * _ramp(u, 0.2, 0.9), "heart": 0.9 * _ramp(u, 0.0, 0.3),
				"heart_rate": lerpf(112.0, 56.0, _ramp(u, 0.35, 1.0))}
		"out":
			var shut := _ease(clock / 0.5)
			return {"grey": 0.9, "wash": 0.35, "edge_blur": 0.8, "blur": 0.3, "ghost": 0.3, "tunnel": lerpf(TUNNEL_WARN, 1.0, shut),
				"sparkle": 1.0 - shut, "dim": lerpf(0.2, 1.0, shut), "black": shut, "muffle": 1.0, "deaf": shut,
				"ringing": 0.9 * (1.0 - _ease(clock / 1.2)), "heart": 0.9 * (1.0 - _ease(clock / 0.8)), "heart_rate": 56.0}
		"eyes":
			var s := _ease(clock / EYES)
			return {"lids": eyelids(clock), "lid_glow": 0.9 * _ease(clock / 0.9), "blur": lerpf(0.85, 0.2, s),
				"grey": lerpf(0.85, 0.3, s), "edge_blur": lerpf(0.5, 0.35, s), "ghost": lerpf(0.6, 0.1, s),
				"dim": lerpf(0.3, 0.05, s), "tunnel": lerpf(0.45, 0.08, s), "muffle": lerpf(0.95, 0.35, s),
				"deaf": 1.0 - _ease(clock / 2.0), "heart": lerpf(0.35, 0.15, s), "ringing": lerpf(0.3, 0.05, s),
				"heart_rate": lerpf(64.0, 80.0, s)}
		"lying", "rising":
			var haze := HAZE.duplicate()
			haze["heart_rate"] = 80.0
			return haze
		"sit":
			var gone := _ease(clock / SIT_FADE)
			var found := {}
			for key: String in _held:
				if key == "heart_rate":
					continue
				found[key] = lerpf(float(_held[key]), float(SAT_HAZE.get(key, 0.0)), gone)
			found["heart_rate"] = lerpf(float(_held.get("heart_rate", 90.0)), 84.0, gone)
			return found
		"sit_rising":
			var haze := SAT_HAZE.duplicate()
			haze["heart_rate"] = 84.0
			return haze
		"after":
			var found := {}
			var length := SIT_AFTER if saved else AFTER
			for key: String in _held:
				if key == "heart_rate":
					continue
				# Hearing and the heart settle first; the eyes take longest.
				var takes := length * (0.4 if key in ["muffle", "heart", "ringing", "ghost"] else 0.8)
				found[key] = float(_held[key]) * (1.0 - _ease(clock / takes))
			found["heart_rate"] = lerpf(float(_held.get("heart_rate", 80.0)), 72.0, _ease(clock / length))
			return found
		"fading":
			var found := {}
			for key: String in _held:
				if key != "heart_rate":
					found[key] = float(_held[key]) * (1.0 - _ease(clock / CANCEL_FADE))
			found["heart_rate"] = float(_held.get("heart_rate", 72.0))
			return found
	return {}


## The eyelids while coming round (1 shut): dark, a slit of light, a heavy
## blink, open a bit more, a quick blink, then open.
static func eyelids(at: float) -> float:
	if at < 0.9:
		return 1.0
	if at < 2.0:
		return lerpf(1.0, 0.72, _ease((at - 0.9) / 1.1))
	if at < 2.3:
		return lerpf(0.72, 1.0, _ease((at - 2.0) / 0.3))
	if at < 2.6:
		return 1.0
	if at < 3.6:
		return lerpf(1.0, 0.32, _ease((at - 2.6) / 1.0))
	if at < 3.75:
		return lerpf(0.32, 1.0, sin(PI * (at - 3.6) / 0.15))
	if at < 4.1:
		return lerpf(0.32, 0.1, _ease((at - 3.75) / 0.35))
	return lerpf(0.1, 0.0, _ease((at - 4.1) / (EYES - 4.1)))


func _once(events: Array[String], event: String, at: float) -> void:
	if clock >= at and not _fired.has(event):
		_fired[event] = true
		events.append(event)


func _go(next: String, events: Array[String], event: String) -> void:
	# Anything still owed from the stage being left comes first.
	match stage:
		"out":
			for owed: String in ["down", "lay", "helper"]:
				if not _fired.has(owed):
					_fired[owed] = true
					events.append(owed)
		"eyes":
			if not _fired.has("line"):
				_fired["line"] = true
				events.append("line")
	stage = next
	clock = 0.0
	events.append(event)


static func _ramp(share: float, from: float, to: float) -> float:
	return _ease((share - from) / maxf(0.0001, to - from))


static func _ease(share: float) -> float:
	var x := clampf(share, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

class_name Senses
extends RefCounted
## How the doctor's body colours what they see and hear (1.27.0), as levels
## for SensesView (each 0 to 1):
##
## - Tired: after a short night (Life.tremor from LAPSE_FROM), every so often
##   the eyes won't focus for a few seconds: the edges blur and the picture
##   doubles a little, then it clears.
## - A tough moment (shock()): a death, a code blue lost, the crowd at the
##   door: the edges blur and lose colour, a headache throbs at the edges in
##   time with the heart, sound goes dull. It fades by half every
##   STRESS_HALF seconds.
## - Racing (set by the ward while the doctor runs to a crash): the heart
##   loud and fast in the ears.
##
## A faint has its own levels (Faint); levels() gives the most of each of
## these and those (extra), so whichever is stronger shows. Nothing here
## ever covers the panels: SensesView draws under them.

const STRESS_HALF := 40.0
## Below this much stress, nothing shows.
const STRESS_FLOOR := 0.03
## Tired lapses: from this tiredness on; how long between them (seconds,
## random between the two), fading in, holding and clearing.
const LAPSE_FROM := 0.55
const LAPSE_EVERY := Vector2(16.0, 34.0)
const LAPSE_IN := 1.2
const LAPSE_HOLD := 1.6
const LAPSE_OUT := 1.8

## 0 to 1: how shaken the doctor is.
var stress := 0.0
## 0 to 1: Life.tremor, today's tiredness.
var tired := 0.0
## 0 to 1: the heart racing (running to a crash).
var racing := 0.0
## Levels from something else this frame (a faint, a knock on the head):
## combined with these by taking the most of each.
var extra := {}
## The heart's beats a minute now.
var heart_rate := 72.0
var _rng := SeededRandom.new(1)
var _lapse_at := -1.0
var _lapse_next := 20.0
var _clock := 0.0
var _beat := 0.0


## A new day: calm again, and the day's own rhythm of tired moments.
func new_day(seed: int, tiredness: float) -> void:
	_rng = SeededRandom.new(absi(seed) % 1000003 + 1)
	stress = 0.0
	racing = 0.0
	extra = {}
	tired = clampf(tiredness, 0.0, 1.0)
	_lapse_at = -1.0
	_lapse_next = _rng.range_float(LAPSE_EVERY.x * 0.5, LAPSE_EVERY.y)


## Something hard just happened: the doctor is at least this shaken.
func shock(amount: float) -> void:
	stress = maxf(stress, clampf(amount, 0.0, 1.0))


## Moves on by delta seconds. lapsing: whether a tired lapse may start now
## (the doctor walking about, nothing on screen to read).
func tick(delta: float, lapsing: bool) -> void:
	_clock += delta
	if stress > 0.0:
		stress *= pow(0.5, delta / STRESS_HALF)
		if stress < STRESS_FLOOR:
			stress = 0.0
	if _lapse_at >= 0.0:
		_lapse_at += delta
		if _lapse_at >= LAPSE_IN + LAPSE_HOLD + LAPSE_OUT:
			_lapse_at = -1.0
			_lapse_next = _rng.range_float(LAPSE_EVERY.x, LAPSE_EVERY.y)
	elif tired >= LAPSE_FROM and lapsing:
		_lapse_next -= delta
		if _lapse_next <= 0.0:
			_lapse_at = 0.0
	heart_rate = maxf(72.0 + 40.0 * stress, 72.0 + 68.0 * racing)
	if extra.has("heart_rate"):
		heart_rate = float(extra["heart_rate"])
	_beat = fmod(_beat + delta * heart_rate / 60.0, 1.0)


## How far into a tired lapse the eyes are: 0 clear, 1 at its worst.
func lapse() -> float:
	if _lapse_at < 0.0:
		return 0.0
	if _lapse_at < LAPSE_IN:
		return _ease(_lapse_at / LAPSE_IN)
	if _lapse_at < LAPSE_IN + LAPSE_HOLD:
		return 1.0
	return 1.0 - _ease((_lapse_at - LAPSE_IN - LAPSE_HOLD) / LAPSE_OUT)


## Starts a tired lapse now (tests and the look tool).
func start_lapse() -> void:
	_lapse_at = 0.0


## Everything to show and hear now.
func levels() -> Dictionary:
	var found := {}
	var eyes := lapse() * tired
	if eyes > 0.0:
		most(found, {"edge_blur": 0.62 * eyes, "blur": 0.16 * eyes, "ghost": 0.4 * eyes, "grey": 0.1 * eyes})
	if stress > 0.0:
		# A throb on each beat: quick to come, slow to go.
		var throb := pow(maxf(0.0, sin(PI * _beat)), 3.0)
		most(found, {"edge_blur": 0.5 * stress, "grey": 0.3 * stress, "dim": 0.06 * stress, "tunnel": 0.16 * stress,
			"pulse": stress * (0.35 + 0.65 * throb), "muffle": 0.45 * stress, "heart": 0.25 * stress})
	if racing > 0.0:
		most(found, {"heart": 0.6 * racing, "edge_blur": 0.12 * racing})
	most(found, extra)
	found.erase("heart_rate")
	return found


## Takes the most of each level of more into into (heart_rate left out).
static func most(into: Dictionary, more: Dictionary) -> void:
	for key: String in more:
		if key == "heart_rate":
			continue
		into[key] = maxf(float(into.get(key, 0.0)), float(more[key]))


static func _ease(share: float) -> float:
	var x := clampf(share, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

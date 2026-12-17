class_name Balance
extends RefCounted
## How the doctor's body carries its weight (physics for your doctor, step
## 2): a lean from the ankles that a spring keeps pulling upright.
##
## Speeding up tips the body forward into the walk, stopping rocks it back
## and then a little past upright; a turn leans into the corner. A bad
## night (Life.tremor) makes the doctor sway while standing and wobble a
## little with each step. Shoves (a shoulder bump, a slip on a wet floor, a
## stumble) kick the spring, and when the lean gets big the arms go out to
## catch it.
##
## lean.x leans forward (towards where the doctor faces), lean.y leans
## towards the doctor's own +X side; both in radians.

## Radians of lean per m/s² of speeding up or slowing down (and of turning).
const PUSH := 0.02
## The spring that pulls the body upright, and what slows its swing (a
## little under critical: stopping rocks back, then a touch past upright).
const STIFF := 72.0
const DAMP := 9.0
## A walking body tips a little into its walk: radians per m/s.
const SPEED_LEAN := 0.016
## Tired sway while standing (radians at the worst night), and the side to
## side wobble of a tired walk.
const SWAY := 0.045
const WOBBLE := 0.03
## About to faint (woozy 1): a slow, wide sway, walking or not (radians).
const WOOZY_SWAY := 0.11
## Never further than this, forward or back and to the side.
const MOST := Vector2(0.24, 0.34)
## From this lean the arms start to go out, all the way out by REFLEX_FULL.
const REFLEX_FROM := 0.07
const REFLEX_FULL := 0.2
## A slip on a wet floor: the shove (radians a second), and how long the
## arms stay out and the spring stays loose.
const SLIP_KICK := 2.6
const SLIP_TIME := 0.8

var lean := Vector2.ZERO
var rate := Vector2.ZERO
## 0 (slept well) to 1 (a terrible night): Life.tremor.
var tired := 0.0
## 0 to 1: the floor going soft before a faint (Faint).
var woozy := 0.0
## 0 to 1: how far out the arms are, catching the balance.
var reflex := 0.0
var slip_left := 0.0
var _clock := 0.0


## One step of the spring. accel: how the body's speed is changing, in the
## doctor's own frame (x: to its +X side, y: forward), m/s². speed: m/s.
## step_side: -1 to 1, which foot the weight is over (for a tired wobble).
func step(delta: float, accel: Vector2, speed: float, step_side: float = 0.0) -> void:
	if delta <= 0.0:
		return
	_clock += delta
	slip_left = maxf(0.0, slip_left - delta)
	var walking := clampf(speed / 0.8, 0.0, 1.0)
	var goal := Vector2(speed * SPEED_LEAN, 0.0)
	if tired > 0.0:
		var still := 1.0 - walking
		goal += Vector2(sin(_clock * 0.83) * 0.45, sin(_clock * 0.61 + 1.3)) * SWAY * tired * still
		goal.y += step_side * WOBBLE * tired * walking
	if woozy > 0.0:
		goal += Vector2(sin(_clock * 1.15) * 0.5, sin(_clock * 0.72 + 0.4)) * WOOZY_SWAY * woozy
	var drive := Vector2(accel.y, accel.x) * PUSH * STIFF
	var damp := DAMP * (0.35 if slip_left > 0.0 else 1.0)
	# Small steps, so a slow frame can't throw the spring.
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 1.0 / 60.0)
		left -= dt
		rate += (drive + (goal - lean) * STIFF - rate * damp) * dt
		lean += rate * dt
		if absf(lean.x) > MOST.x:
			lean.x = signf(lean.x) * MOST.x
			rate.x *= -0.2
		if absf(lean.y) > MOST.y:
			lean.y = signf(lean.y) * MOST.y
			rate.y *= -0.2
	var want := clampf((maxf(absf(lean.x) - 0.06, absf(lean.y)) - REFLEX_FROM) / (REFLEX_FULL - REFLEX_FROM), 0.0, 1.0)
	if slip_left > 0.0:
		want = 1.0
	reflex = move_toward(reflex, want, delta * (6.0 if want > reflex else 2.5))


## A kick to the spring, in radians a second (x forward, y to the +X side).
func shove(kick: Vector2) -> void:
	rate += kick


## A wet floor takes the feet: a hard kick to one side, arms out, and a
## loose wobble back to upright. side: -1 or 1 (the doctor's own X).
func slip(side: float) -> void:
	rate += Vector2(-0.6, side * SLIP_KICK)
	slip_left = SLIP_TIME


## Upright and still, as after a night's sleep or a jump to a new place.
func reset() -> void:
	lean = Vector2.ZERO
	rate = Vector2.ZERO
	reflex = 0.0
	slip_left = 0.0
	woozy = 0.0

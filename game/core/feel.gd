class_name Feel
extends RefCounted
## What the hand holding the phone feels (1.38.1), on an iPhone's own haptic
## engine (addons/dw_feel). Two things are felt: what the player's own hand
## does, and what matters right now. Rain, a siren down the road and other
## people's talk aren't.
##
## Each moment has a feel of its own. Metal and buttons are crisp, a body and
## a heart are dull. A touch is light, a decision firmer, danger hard. Many
## go along with a sound effect of the same name and are felt with the sound
## off as well. An iPad and a Mac have nothing to move; they play the same
## game without it. An Android phone has a plain motor, which gets the same
## beats, only without the crispness. Settings > Comfort turns it off.

## What each moment is made of: beats of [when, for how long (both in
## milliseconds, 0 for a single knock), how hard, how crisp (both 0 to 1)].
## "charge" and "applause" are longer and made in _made().
const MOMENTS := {
	# The player's hand on the game.
	"tap": [[0, 0, 0.65, 0.8]],
	"pick": [[0, 0, 0.6, 1.0]],
	"confirm": [[0, 0, 0.65, 0.5]],
	"stop": [[0, 0, 0.8, 0.9], [80, 0, 0.8, 0.9]],
	"tick": [[0, 0, 0.5, 1.0]],
	# Hands on a patient.
	"cut": [[0, 0, 0.5, 0.6]],
	"snap": [[0, 0, 0.8, 0.95]],
	"tear": [[0, 0, 0.95, 1.0], [35, 60, 0.45, 0.3]],
	"done": [[0, 0, 0.5, 0.25], [60, 90, 0.35, 0.2], [150, 90, 0.2, 0.15], [240, 90, 0.1, 0.1]],
	"push": [[0, 0, 0.72, 0.25]],
	"push_good": [[0, 0, 0.9, 0.3]],
	"crack": [[0, 0, 1.0, 0.7], [25, 40, 0.6, 0.2]],
	"shock": [[0, 0, 1.0, 1.0], [0, 130, 1.0, 0.5], [160, 0, 0.5, 0.2]],
	"heartbeat": [[0, 0, 0.6, 0.2], [120, 0, 0.42, 0.2]],
	# How it went.
	"chime": [[0, 0, 0.5, 0.5], [90, 0, 0.65, 0.8]],
	"buzz": [[0, 0, 0.75, 0.2], [100, 0, 0.5, 0.2]],
	"levelup": [[0, 0, 0.5, 0.3], [90, 0, 0.75, 0.6], [180, 0, 1.0, 0.9]],
	# Things that fall, hit and knock.
	"thud": [[0, 0, 0.8, 0.15], [55, 0, 0.4, 0.1]],
	"clatter": [[0, 0, 0.7, 1.0], [40, 0, 0.38, 1.0], [95, 0, 0.2, 0.9]],
	"bin": [[0, 0, 0.9, 0.25], [70, 0, 0.45, 0.5]],
	"splash": [[0, 70, 0.55, 0.15]],
	"knock": [[0, 0, 0.7, 0.4], [180, 0, 0.7, 0.4]],
	"bump": [[0, 0, 0.45, 0.2]],
	"plink": [[0, 0, 0.5, 1.0]],
	"bat": [[0, 0, 1.0, 0.8]],
	"dholak": [[0, 0, 0.7, 0.3], [130, 0, 0.5, 0.7], [240, 0, 0.8, 0.3]],
	"bleat": [[0, 60, 0.6, 0.5], [90, 60, 0.6, 0.5], [180, 90, 0.5, 0.5]],
	# Somebody wants the doctor.
	"pager": [[0, 120, 0.75, 0.5], [320, 120, 0.75, 0.5]],
	"ring": [[0, 350, 0.65, 0.4], [600, 350, 0.65, 0.4]],
	"message": [[0, 0, 0.75, 0.25]],
	"alarm": [[0, 0, 0.9, 0.7], [150, 0, 0.9, 0.7], [300, 0, 0.9, 0.7]],
	# The hospital in the player's own room (InsideView, TableView).
	"place": [[0, 0, 0.7, 0.5]],
	"wheels": [[0, 0, 0.5, 0.3], [60, 1000, 0.2, 0.35]],
	"limit": [[0, 0, 0.55, 0.95]],
	"quarter": [[0, 0, 0.45, 1.0]],
}
## Moments that last: made of steps this long (milliseconds).
const STEP := 100
const CHARGE_FOR := 3000
## A sound turned down this far isn't felt at all (dB).
const SILENT := 30.0
## Fainter than this nobody notices.
const LEAST := 0.25
## One thing at a time, unless the next is harder (milliseconds).
const APART := 45
## Something held is told again this often, and is let go when it has been
## quiet for longer than this (milliseconds).
const TOLD_AGAIN := 40
## With Reduce motion on, everything is this much softer.
const SOFTER := 0.65
## The haptic engine's code gets its orders here (see feel_ios.cpp), the
## newest few of them, and says there how it is.
const ORDERS := "DW_FEEL"
const STATE := "DW_FEEL_STATE"
const KEPT := 6
## An Android phone's motor needs this long to be felt at all: a single knock
## (milliseconds), and the least of a beat that lasts.
const MOTOR_KNOCK := 22
const MOTOR_LEAST := 45

## For tests: called with the moment and how hard, instead of a phone.
static var hand := Callable()
## An Android phone's motor, called with how long (milliseconds) and how hard
## (0 to 1). Not valid anywhere else.
static var motor := Input.vibrate_handheld if OS.get_name() == "Android" else Callable()
static var _last := -1000
static var _last_strength := 0.0
static var _held_at := -1000
static var _holding := false
static var _number := 0
static var _orders: PackedStringArray = []
static var _longer := {}


## True when there is something in the hand that can move.
static func here() -> bool:
	var state := OS.get_environment(STATE)
	return hand.is_valid() or motor.is_valid() or not state.is_empty() and state != "none"


## Goes with a sound effect: quieter ones are softer.
static func with_sound(sound: String, volume_db: float = 0.0) -> void:
	if MOMENTS.has(sound) or sound in ["charge", "applause"]:
		play(sound, clampf(1.0 + volume_db / SILENT, 0.0, 1.0))


## One moment, as hard as it is or softer.
static func play(moment: String, share: float = 1.0) -> void:
	if not _wanted():
		return
	var beats := beats_of(moment)
	var strength := 0.0
	for beat: Array in beats:
		strength = maxf(strength, float(beat[2]) * share)
	if strength < LEAST:
		return
	var now := Time.get_ticks_msec()
	if now - _last < APART and strength <= _last_strength:
		return
	_last = now
	_last_strength = strength
	share *= _softer()
	if hand.is_valid():
		hand.call(moment, strength * _softer())
		return
	if motor.is_valid():
		for beat: Array in beats:
			_knock(int(beat[0]), maxi(int(beat[1]), MOTOR_KNOCK), float(beat[2]) * share)
		return
	var told := PackedStringArray()
	for beat: Array in beats:
		told.append("%d,%d,%d,%d" % [int(beat[0]), int(beat[1]), roundi(100.0 * float(beat[2]) * share), roundi(100.0 * float(beat[3]))])
	_tell("play " + " ".join(told))


## Something that goes on under the finger: a blade, a thread, a pressure.
## Called every picture while it does, and let_go when it stops. The phone
## lets go by itself when nothing is said for a moment.
static func hold(strength: float, crisp: float) -> void:
	if not _wanted():
		return
	var now := Time.get_ticks_msec()
	if _holding and now - _held_at < TOLD_AGAIN:
		return
	_held_at = now
	_holding = true
	strength = clampf(strength, 0.0, 1.0) * _softer()
	if hand.is_valid():
		hand.call("hold", strength)
	elif motor.is_valid():
		_knock(0, MOTOR_LEAST, strength)
	else:
		_tell("hold %d %d" % [roundi(100.0 * strength), roundi(100.0 * clampf(crisp, 0.0, 1.0))])


static func let_go() -> void:
	if not _holding:
		return
	_holding = false
	if hand.is_valid():
		hand.call("rest", 0.0)
	elif not motor.is_valid():
		_tell("rest")


## The player has just turned it on or off: it answers, or goes to sleep.
static func turned(on: bool) -> void:
	if on:
		_last = -1000
		play("confirm")
	else:
		_holding = false
		if here() and not hand.is_valid() and not motor.is_valid():
			_tell("sleep")


static func beats_of(moment: String) -> Array:
	if MOMENTS.has(moment):
		return MOMENTS[moment]
	if not _longer.has(moment):
		_longer[moment] = _made(moment)
	return _longer[moment]


static func _made(moment: String) -> Array:
	var beats: Array = []
	match moment:
		"charge":
			# As long as the whine, harder and sharper all the way.
			for at in range(0, CHARGE_FOR, STEP):
				var share := at / float(CHARGE_FOR)
				beats.append([at, STEP, lerpf(0.25, 0.7, share), lerpf(0.2, 0.9, share)])
		"applause":
			var chance := RandomNumberGenerator.new()
			chance.seed = 7
			for clap in 8:
				beats.append([clap * 125 + chance.randi_range(0, 60), 0, chance.randf_range(0.3, 0.5), chance.randf_range(0.5, 0.9)])
	return beats


static func _wanted() -> bool:
	return GameSettings.current.vibration and here()


static func _softer() -> float:
	return SOFTER if GameSettings.current.reduce_motion else 1.0


## One beat of an Android phone's motor, now or in a moment.
static func _knock(at: int, how_long: int, strength: float) -> void:
	if at <= 0:
		motor.call(how_long, clampf(strength, 0.0, 1.0))
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.create_timer(at / 1000.0).timeout.connect(func() -> void:
			if motor.is_valid() and _wanted():
				motor.call(how_long, clampf(strength, 0.0, 1.0)))


static func _tell(order: String) -> void:
	_number += 1
	_orders.append("%d %s" % [_number, order])
	if _orders.size() > KEPT:
		_orders.remove_at(0)
	OS.set_environment(ORDERS, "DW1 " + ";".join(_orders))

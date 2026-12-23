class_name CameraPace
extends RefCounted
## How much of the camera's picture a phone is handed, so that the game keeps
## up with it (1.38.1). The picture is copied for every frame, and that was
## what made an iPhone SE stutter and get hot. A small screen gets half the
## picture each way, which is as much as it can show; a phone that still
## can't keep up the same; and one that is hot or slow even then gets a
## steady 30 frames a second, which is better to look at than anything
## between 20 and 50.

## A frame longer than this is a slow one, and so many of them in a row are
## a slow phone (seconds, frames).
const SLOW_FRAME := 0.027
const SLOW_FOR := 90
## No wider than this, in the screen's own dots, is a small screen.
const SMALL_SCREEN := 1400.0
## What the phone calls serious (TableLink.heat).
const HOT := 2

var amount := TableLink.WHOLE
var _slow := 0


## The camera starts, for a screen of this size.
func begin(screen: Vector2) -> void:
	if screen.x <= SMALL_SCREEN:
		amount = maxi(amount, TableLink.HALF)
	FrameBudget.steady(amount == TableLink.EASY)


## Every frame. True when less has to be handed over from now on.
func tick(delta: float, link: TableLink) -> bool:
	var before := amount
	_slow = _slow + 1 if delta > SLOW_FRAME and FrameBudget.target() > FrameBudget.MENU_FPS else maxi(0, _slow - 2)
	if link.heat >= HOT:
		amount = TableLink.EASY
	elif _slow > SLOW_FOR and amount < TableLink.EASY:
		amount += 1
		_slow = 0
	if amount != before:
		FrameBudget.steady(amount == TableLink.EASY)
	return amount != before


## The camera is put away: the rest of the game has its own pace.
static func end() -> void:
	FrameBudget.steady(false)

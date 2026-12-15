class_name TwoBone
extends RefCounted
## Reaching with a limb of two bones (physics for your doctor, step 2): a
## leg (thigh and shin) putting its foot on a spot on the floor, or an arm
## (upper arm and forearm) putting its hand on something.
##
## The character's joints hang straight down when they aren't turned, and
## turn the way every Node3D does (Y, then X, then Z): turning X swings the
## limb forward or back, turning Z swings it out to the side. solve() finds
## those two turns for the upper joint and the bend of the middle one.


## The turns that put the end of the limb at reach (from the upper joint,
## in the upper joint's parent's space, metres before any scale).
## upper, lower: the bone lengths. bend: +1 for a knee (the lower bone folds
## back), -1 for an elbow (it folds forward).
## Returns Vector3(upper joint X, upper joint Z, middle joint X).
static func solve(reach: Vector3, upper: float, lower: float, bend: float) -> Vector3:
	var length := reach.length()
	var most := upper + lower - 0.0005
	var least := absf(upper - lower) + 0.001
	var span := clampf(length, least, most)
	var aim := reach * (span / length) if length > 0.0001 else Vector3(0, -span, 0)
	# The middle joint's bend sets how far the end is from the top.
	var fold := bend * acos(clampf((span * span - upper * upper - lower * lower) / (2.0 * upper * lower), -1.0, 1.0))
	var down := upper + lower * cos(fold)
	var side := asin(clampf(aim.x / down, -1.0, 1.0)) if absf(down) > 0.01 else 0.0
	# Then the forward swing turns the folded limb onto the aim.
	var swing := atan2(aim.z, aim.y) - atan2(-lower * sin(fold), -down * cos(side))
	return Vector3(wrapf(swing, -PI, PI), side, fold)


## Where the end of a limb turned by solve()'s answer lands (the check the
## tests use, and the reverse of solve()).
static func end_of(turns: Vector3, upper: float, lower: float) -> Vector3:
	var top := Basis.from_euler(Vector3(turns.x, 0.0, turns.y))
	var knee := top * Vector3(0, -upper, 0)
	var shin := top * Basis.from_euler(Vector3(turns.z, 0.0, 0.0)) * Vector3(0, -lower, 0)
	return knee + shin

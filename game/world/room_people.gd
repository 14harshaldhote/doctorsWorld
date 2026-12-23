class_name RoomPeople
extends RefCounted
## Real people, cats and dogs in the player's room (1.36.0). The phone only
## says that somebody is there and where in the picture (TableLink.people):
## never who, how old or how they are, and nothing about them is kept.
##
## They matter for three things. Nothing sharp is held or used while a
## person is in the picture; whoever is there is always drawn in front of
## the theatre; and when they walk into it the operation waits. Somebody at
## the far end of a park is none of these: they are behind the theatre.

## How sure the phone has to be.
const SURE := 0.45
## Seconds without seeing somebody before they have gone: while the phone
## looks where they were, and while it looks elsewhere.
const GONE := 1.0
const FORGOTTEN := 4.0
## A person's shoulders and the part of them a phone looks for, in metres.
const WIDE := 0.5
const TALL := 0.85
const PET := 0.32
## Somebody sitting on the floor is still this tall in the middle.
const LOW := 0.4
## The same somebody, if they are found again this near the same line.
const SAME := 0.35
## Further from the phone than this they are passing by, in metres. It is a
## guess from how large they look, so it leaves room for a wrong one.
const NEAR := 6.0
const FURTHEST := 30.0
## A picture on the wall is left alone this far round it (radians).
const PICTURE := 0.2
## Standing still this long, it may be a photo or the television.
const STILL_FOR := 3.0

## Everybody there: {kind, at, half (Vector2, metres), seen, unseen, still}.
var there: Array[Dictionary] = []
## What the player said is only a picture, in the room.
var pictures: Array[Vector3] = []

var _finds := -1


## Takes in whoever has been found, and lets go of whoever has gone.
## ground: how high the floor is.
func watch(link: TableLink, delta: float, ground: float = -INF) -> void:
	for one in there:
		one["unseen"] = float(one["unseen"]) + delta
		one["seen"] = float(one["seen"]) + delta
		one["still"] = float(one["still"]) + delta
	if link.finds != _finds:
		_finds = link.finds
		for found: Array in link.people:
			if float(found[1]) >= SURE:
				_note(link, str(found[0]), found[2], ground)
	for index in range(there.size() - 1, -1, -1):
		var one := there[index]
		var shown := on_screen(link, one["at"], one["half"])
		var looked := shown.has_area() and Rect2(0, 0, 1, 1).has_point(shown.get_center())
		if float(one["unseen"]) > (GONE if looked else FORGOTTEN):
			there.remove_at(index)


## True while a real person is in the picture, and near.
func in_picture(link: TableLink) -> bool:
	return not _shown(link, true).is_empty()


## Where everybody is on the screen, as shares of it, to be drawn in front:
## with their outline known, only the pets.
func shown(link: TableLink, with_people: bool = true) -> Array[Rect2]:
	return _shown(link, false, with_people)


## True for a point on the screen (a share of it) that is on a person.
func on_person(link: TableLink, point: Vector2) -> bool:
	return _shown(link, true).any(func(rect: Rect2) -> bool: return rect.has_point(point))


## Somebody of this kind ("person" or "pet") on a piece of the theatre's
## floor, or null.
func within(plan: Transform2D, floor_there: Rect2, kind: String) -> Variant:
	var back := plan.affine_inverse()
	for one in there:
		var at := one["at"] as Vector3
		if (one["kind"] == "person") == (kind == "person") and float(one["seen"]) > 0.35 and float(one["unseen"]) < GONE \
				and floor_there.has_point(back * Vector2(at.x, at.z)):
			return one
	return null


## True when whoever is in the picture hasn't moved for a while: it may be
## a photo on the wall, and only the player can tell.
func may_be_a_picture(link: TableLink) -> bool:
	for one in there:
		if one["kind"] == "person" and float(one["still"]) > STILL_FOR and near(link, one) \
				and on_screen(link, one["at"], one["half"]).has_area():
			return true
	return false


## The player says it is only a picture.
func only_pictures(link: TableLink) -> void:
	for index in range(there.size() - 1, -1, -1):
		if there[index]["kind"] == "person" and on_screen(link, there[index]["at"], there[index]["half"]).has_area():
			pictures.append(there[index]["at"])
			there.remove_at(index)


static func near(link: TableLink, one: Dictionary) -> bool:
	return link.pose.origin.distance_to(one["at"]) < NEAR


## Where something of that size in the room is on the screen now, or an
## empty rectangle when it isn't.
static func on_screen(link: TableLink, at: Vector3, half: Vector2) -> Rect2:
	var seen := link.pose.affine_inverse() * at
	if seen.z > -0.2:
		return Rect2()
	var middle := _share(link, Vector2(seen.x, seen.y) / -seen.z)
	var size := Vector2(half.x * float(link.lens[0]), half.y * float(link.lens[1])) / -seen.z
	return Rect2(middle - size / 2.0, size).intersection(Rect2(0, 0, 1, 1))


func _shown(link: TableLink, only_people: bool, with_people: bool = true) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for one in there:
		if (only_people and one["kind"] != "person") or (not with_people and one["kind"] == "person") or not near(link, one):
			continue
		var rect := on_screen(link, one["at"], one["half"])
		if rect.get_area() > 0.0004:
			out.append(rect)
	return out


## A slope out of the lens as a share of the screen, and back.
static func _share(link: TableLink, slope: Vector2) -> Vector2:
	return Vector2((slope.x * float(link.lens[0]) - float(link.lens[2]) + 1.0) / 2.0,
		(1.0 - slope.y * float(link.lens[1]) + float(link.lens[3])) / 2.0)


static func _slope(link: TableLink, share: Vector2) -> Vector2:
	return Vector2((share.x * 2.0 - 1.0 + float(link.lens[2])) / float(link.lens[0]),
		(1.0 - share.y * 2.0 + float(link.lens[3])) / float(link.lens[1]))


func _note(link: TableLink, kind: String, rect: Rect2, ground: float) -> void:
	var from := link.people_from
	var middle := _slope(link, rect.get_center())
	var size := Vector2(rect.size.x * 2.0 / float(link.lens[0]), rect.size.y * 2.0 / float(link.lens[1]))
	# How far away they are is a guess from how large they look: by their
	# height when all of it is in the picture, and by their width.
	var away := (WIDE if kind == "person" else PET) / maxf(size.x, 0.02)
	if kind == "person" and rect.position.y > 0.02 and rect.end.y < 0.98:
		away = minf(away, TALL / maxf(size.y, 0.02))
	away = clampf(away, 0.35, FURTHEST)
	var way := (from.basis * Vector3(middle.x, middle.y, -1.0))
	# Nobody is under the floor, however small they look.
	var over := ground + (LOW if kind == "person" else 0.05)
	if from.origin.y > over and from.origin.y + way.y * away < over:
		away = maxf(0.35, (from.origin.y - over) / -way.y)
	var at := from.origin + way * away
	for picture in pictures:
		if (picture - from.origin).angle_to(way) < PICTURE:
			return
	var half := size * away / 2.0
	for one in there:
		var was := one["at"] as Vector3
		if (one["kind"] == "person") == (kind == "person") and (was - from.origin).angle_to(way) < SAME:
			if was.distance_to(at) > 0.35:
				one["still"] = 0.0
			one["at"] = was.lerp(at, 0.6)
			one["half"] = (one["half"] as Vector2).lerp(half, 0.6)
			one["unseen"] = 0.0
			return
	there.append({"kind": kind, "at": at, "half": half, "seen": 0.0, "unseen": 0.0, "still": 0.0})

class_name WardMoods
extends RefCounted
## People's moods (Moods) as the ward sees them: the face they wear while the
## doctor walks about, how they stand every now and then, and where they look
## when the doctor comes near. Somebody cross turns their eyes away, somebody
## glad looks up. In a talk or on a card everybody has their own face back,
## so a scene is played as it was written.

const LOOK_EVERY := 1.0
## How near the doctor has to be for somebody to look up, or away.
const NEAR := 3.2

var ward: Ward
## The faces the moods put on: {who: mood}.
var worn := {}
## Who is standing in their mood's way just now: {who: seconds left}.
var stood := {}
var _look_in := 0.0
var _stand_in := 3.0
var _turn := 0
var _rng := SeededRandom.new(147)


func _init(for_ward: Ward) -> void:
	ward = for_ward


func tick(delta: float) -> void:
	if ward.mode not in ["walk", "approach"] or ward.place not in ["ward", "casualty"] or ward.story.is_playing():
		clear()
		return
	for who: String in stood.keys():
		stood[who] = float(stood[who]) - delta
		if float(stood[who]) <= 0.0:
			_stand_down(who)
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOK_EVERY
		_wear()
	_stand_in -= delta
	if _stand_in <= 0.0:
		var every: Array = Moods.rule("every", [5.0, 9.0])
		_stand_in = lerpf(float(every[0]), float(every[1]), _rng.next_float())
		_stand_somebody()


## Everybody's own face and arms back: a talk or a card is starting.
func clear() -> void:
	for who: String in stood.keys():
		_stand_down(who)
	for who: String in worn.keys():
		var rig := ward.rig_for(who)
		if rig != null:
			if rig.mood == int(Moods.FACES.get(str(worn[who]), -1)):
				rig.set_mood(CastLooks.mood(who))
			rig.look_at_point(null)
	worn.clear()
	_look_in = 0.0


func _wear() -> void:
	for who: String in Moods.people():
		var rig := ward.rig_for(who)
		if rig == null or not rig.visible:
			continue
		var mood := Moods.of(ward.profile, who)
		var face := int(Moods.FACES.get(mood, CastLooks.mood(who)))
		if rig.mood != face:
			rig.set_mood(face)
		if mood == "fine":
			worn.erase(who)
			continue
		worn[who] = mood
		_look(rig, mood)


## Somebody cross looks past the doctor; somebody glad looks at them.
func _look(rig: AvatarRig, mood: String) -> void:
	var here := ward.player.global_position
	var away := rig.global_position - here
	away.y = 0.0
	if mood not in ["cross", "glad"] or away.length() > NEAR or away.length() < 0.1:
		rig.look_at_point(null)
	elif mood == "glad":
		rig.look_at_rig(ward.player)
	else:
		# To the side of the doctor, and never at them.
		var side := away.normalized().cross(Vector3.UP)
		rig.look_at_point(rig.face_point() + side * 2.0 - away.normalized() * 0.6)


func _stand_somebody() -> void:
	var free := []
	for who: String in worn:
		var rig := ward.rig_for(who)
		if rig != null and rig.visible and not rig.sitting and rig.gesture.is_empty() and rig.head_gesture.is_empty() \
				and rig.held().is_empty() and rig.held("L").is_empty() and not ward._routes.has(who) and not stood.has(who):
			free.append(who)
	if free.is_empty():
		return
	free.sort()
	var who := str(_rng.pick(free))
	_turn += 1
	var stance := Moods.stance(str(worn[who]), _turn)
	if stance.is_empty():
		return
	ward.rig_for(who).set_gesture(str(stance[0]), str(stance[1]))
	var length: Array = Moods.rule("for", [3.0, 5.5])
	stood[who] = lerpf(float(length[0]), float(length[1]), _rng.next_float())


func _stand_down(who: String) -> void:
	stood.erase(who)
	var rig := ward.rig_for(who)
	if rig != null:
		rig.set_gesture("")

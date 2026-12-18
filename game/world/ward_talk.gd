class_name WardTalk
extends RefCounted
## Corridor talk on Ward 4 and in casualty (1.29.0, Corridor): when the
## doctor walks within reach of a colleague who's standing about, that
## colleague turns and says one short line about the doctor's day, with
## their voice and the words in a message. A few a day at most, never in the
## middle of a conversation, a card, a task or a family's news, and not in
## the first minute of walking about.

## Seconds between looks for someone in reach.
const LOOK_EVERY := 0.5

var ward: Ward
## Seconds the doctor has been free to walk about today.
var _free := 0.0
## Seconds since the last corridor line.
var _since := 1000.0
var _look_in := 0.0
## For the screenshot tool and tests that want a quiet ward.
static var hold := false


func _init(for_ward: Ward = null) -> void:
	ward = for_ward


## A new shift: the first minute of walking is quiet again.
func reset() -> void:
	_free = 0.0
	_since = 1000.0
	_look_in = 0.0


func tick(delta: float) -> void:
	if hold or not _free_to_talk():
		return
	_free += delta
	_since += delta
	_look_in -= delta
	if _look_in > 0.0:
		return
	_look_in = LOOK_EVERY
	if _free < float(Corridor.rule("first_after", 40)) or _since < float(Corridor.rule("gap", 150)):
		return
	var line := Corridor.pick(ward.profile, near(), ward.night)
	if not line.is_empty():
		say(line)


## Says a line now: the colleague turns to the doctor, and the words go in a
## message with their voice. `line`: [text, who].
func say(line: Array) -> void:
	var who := str(line[1])
	Corridor.said(ward.profile, line)
	_since = 0.0
	var rig := ward.rig_for(who)
	if rig != null and not ward.is_walking(who):
		ward._face(rig, ward.player.position)
	ward._queue_toast("%s: \"%s\"" % [Life.short_name(who), str(line[0])], 4, false, [str(line[0]), who])


## The colleagues standing within reach of the doctor (cast ids).
func near() -> Array:
	var found: Array = []
	var reach := float(Corridor.rule("reach", 1.9))
	for id: String in Corridor.speakers():
		var rig := ward.rig_for(id)
		if rig == null or not rig.visible or rig.lying:
			continue
		var gap := rig.position - ward.player.position
		gap.y = 0.0
		if gap.length() <= reach:
			found.append(id)
	return found


func _free_to_talk() -> bool:
	if ward.mode != "walk" or ward.place not in ["ward", "casualty"]:
		return false
	if ward.story.is_playing() or ward.family != null or ward.wall != null or ward.view != null:
		return false
	if not ward._deaths.is_empty() or ward.faint != null or ward.fall != null:
		return false
	if ward.feelings != null and (ward.feelings.card != null or not ward.feelings.side.is_empty()):
		return false
	return ward.hud == null or not ward.hud.phone_open()

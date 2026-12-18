class_name HospitalPlaces
extends RefCounted
## The hospital on the phone's Maps app (1.30.0). An intern sees eight
## places; the building opens up as the doctor rises: the roof for a Senior
## Resident, the records room for a Surgeon, the old wing for a Head of
## Department, the Chief's corridor and a door with no number for the Chief.
## Until then each is a locked block on the plan, so there is always more of
## the building than the doctor has seen.
##
## Each new place has something that doesn't add up, and an answer that
## does (never handed over on the map):
## - the roof's chair is always warm: Sister Grace's five minutes, and she
##   takes the fire stairs down when she hears the door;
## - one shelf in the records room is dusted: the bed 6 file the last doctor
##   moved "downstairs", and somebody still reads it;
## - the old wing's second floor smells of diesel: where the night porter
##   keeps the Thursday cans (gone once the generator's secret is out);
## - the intercom light in the Chief's corridor: the canteen hears the office
##   (off once the intercom is found);
## - Room 0: on no plan, a keypad with four worn buttons; the code is in the
##   locker pages.

## [id, name, what it's like, x, y, w, h] on a 100 x 100 plan: the roof
## along the top, four floors of the main block, the basement at the bottom.
const BASE := [
	["ward", "Ward 4", "Six beds, one desk, and the wall of names by it.", 4, 13, 40, 24],
	["casualty", "Casualty", "Four cubicles and a waiting area that never empties.", 52, 13, 44, 24],
	["theatre", "Theatre", "Scrub sink on the left. Dr. Sethi's music on the right.", 52, 40, 44, 18],
	["skills", "Skills lab", "Mannequins that never complain. Enjoy it while it lasts.", 4, 40, 22, 18],
	["seminar", "Seminar room", "Slides, chai, and someone's laptop that won't connect.", 28, 40, 20, 18],
	["lobby", "Lobby", "Reception, the coffee machine and every rumour in the building.", 4, 61, 44, 12],
	["canteen", "Canteen", "Dal of the day. Same as yesterday's dal.", 52, 61, 44, 12],
	["morgue", "Morgue", "Basement. Service lift. Nobody takes the service lift for fun.", 4, 89, 28, 8],
]
## The places that open with a rank: [id, name, x, y, w, h, rank, what a
## locked one says].
const LATER := [
	["roof", "Roof", 4, 2, 92, 8, Rank.SENIOR_RESIDENT,
		"A door at the top of the stairs. A Senior Resident gets the key, and the quiet."],
	["old_wing", "Old wing", 4, 76, 44, 10, Rank.HEAD_OF_DEPARTMENT,
		"Behind a chain. Heads of Department only, and the chain is mostly for show."],
	["chief", "Chief's corridor", 52, 76, 44, 10, Rank.CHIEF,
		"The carpet starts here. So does the Chief's corridor."],
	["records", "Records room", 34, 89, 30, 8, Rank.SURGEON,
		"Past the morgue. 'Surgeons only', says the sign, in a nurse's handwriting."],
	["room0", "Room 0", 66, 89, 30, 8, Rank.CHIEF,
		"A door with no number. Nobody on the ward will say what's behind it."],
]
## A place that hasn't opened yet, on the plan.
const LOCKED := "Locked"


static func _rank(profile: PlayerProfile) -> int:
	return profile.rank() if profile != null else 0


## True once the doctor's rank has opened a place (every BASE place is open).
static func is_open(profile: PlayerProfile, id: String) -> bool:
	for place: Array in LATER:
		if str(place[0]) == id:
			return _rank(profile) >= int(place[6])
	return true


## The plan: [id, name, what it's like, x, y, w, h, open] for every place,
## locked ones named LOCKED.
static func all(profile: PlayerProfile) -> Array:
	var found: Array = []
	for place: Array in BASE:
		var entry := place.duplicate()
		entry.append(true)
		found.append(entry)
	for place: Array in LATER:
		var id := str(place[0])
		var open := is_open(profile, id)
		found.append([id, str(place[1]) if open else LOCKED, words(profile, id) if open else str(place[7]),
			place[2], place[3], place[4], place[5], open])
	return found


## What an opened place is like today: it changes with what the doctor has
## found out.
static func words(profile: PlayerProfile, id: String) -> String:
	var day := profile.day if profile != null else 0
	match id:
		"roof":
			return "Water tanks, one plastic chair, and the only quiet in the building. The chair is always warm when you get there."
		"records":
			return "Files to the ceiling, and dust on every one of them. One shelf has been wiped clean. Only one."
		"old_wing":
			if profile != null and Marks.active(profile, "ward_shut", day):
				if profile.has_flag("shut_careplus"):
					return "CarePlus has it for the week. Their posters went up before the cheque cleared."
				if profile.has_flag("shut_old_wing"):
					return "Shut for the week. The overflow is the government hospital's problem now."
			if profile != null and profile.count(Stakes.DONE["stakes_generator"]) > 0:
				return "Twelve overflow beds, a lift that groans, and paint from another decade. The second floor smells of paint now. Only paint."
			return "Twelve overflow beds, a lift that groans, and paint from another decade. The second floor smells of diesel, and nobody can say why."
		"chief":
			if profile != null and Standing.out(profile, day):
				return "Your office. For now, Dr. Bhatt's. He has moved the plant, and the plant has noticed."
			if profile != null and profile.count(Stakes.DONE["stakes_intercom"]) > 0:
				return "Your office, the boardroom, and Mrs. Rajan's door. The intercom light is off. The canteen has gone very quiet."
			return "Your office, the boardroom, and Mrs. Rajan's door. The little red light on your intercom never goes off."
		"room0":
			return "It isn't on the old plans or the new ones. A keypad, and four of its buttons worn smooth. Locked."
	for place: Array in BASE:
		if str(place[0]) == id:
			return str(place[2])
	return ""


## Every line the map can show (for the sense checks).
static func every_line() -> Array[String]:
	var found: Array[String] = []
	for place: Array in BASE:
		found.append(str(place[2]))
	for place: Array in LATER:
		found.append(str(place[7]))
	return found

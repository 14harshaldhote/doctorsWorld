class_name ShiftKeeper
extends RefCounted
## Packs the day's casualty (ShiftSim, its patients, its director and their
## seeds) into plain data and builds it again exactly as it was, for a day
## carried on after the game was closed (Bookmark, 1.39.0). Only plain values
## are ever read back: no scripts, no resources.

## What is packed, and how to make an empty one to fill in.
const KINDS := ["ShiftSim", "ShiftPatient", "Director", "SeededRandom"]
## Left out: shared with the career (joined up again by thaw), or looked up
## in the library of illnesses.
const SHARED := {"ShiftSim": ["names", "said"], "Director": ["flags"], "ShiftPatient": ["condition"]}
## What a later version added: a shift packed before it goes on without.
const ADDED := {"Director": ["side"]}
## How something packed is pointed at from inside other data.
const POINTER := "@"


static func freeze(sim: ShiftSim) -> Dictionary:
	if sim == null:
		return {}
	var found: Array[Object] = []
	var packed: Array = []
	_index(sim, found)
	# The list grows while it is walked: each one packed brings its own.
	var at := 0
	while at < found.size():
		var thing := found[at]
		var kind := _kind(thing)
		var values := {}
		for property: Dictionary in thing.get_property_list():
			var name := str(property["name"])
			if not (int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) or name in SHARED.get(kind, []):
				continue
			values[name] = _pack(thing.get(name), found)
		if thing is ShiftPatient:
			var patient := thing as ShiftPatient
			if patient.condition != Conditions.get_condition(patient.condition_id):
				values["condition"] = patient.condition.duplicate(true)
		packed.append([kind, values])
		at += 1
	return {"things": packed}


## The casualty as it was, joined to the career it belongs to, or null when
## the data doesn't fit this version of the game.
static func thaw(data: Dictionary, profile: PlayerProfile) -> ShiftSim:
	var packed: Variant = data.get("things")
	if typeof(packed) != TYPE_ARRAY or (packed as Array).is_empty():
		return null
	var made: Array[Object] = []
	for entry: Variant in packed:
		if typeof(entry) != TYPE_ARRAY or (entry as Array).size() != 2 or typeof(entry[1]) != TYPE_DICTIONARY:
			return null
		var thing := _empty(str(entry[0]))
		if thing == null:
			return null
		made.append(thing)
	if not made[0] is ShiftSim:
		return null
	for index in made.size():
		if not _fill(made[index], packed[index][1], made):
			return null
	var sim := made[0] as ShiftSim
	sim.names = ShiftDay.names_used(profile)
	sim.said = profile.said
	if sim.director != null:
		sim.director.flags = profile.flags
	for thing in made:
		if thing is ShiftPatient and (thing as ShiftPatient).condition.is_empty():
			(thing as ShiftPatient).condition = Conditions.get_condition((thing as ShiftPatient).condition_id)
	return sim


static func _kind(thing: Object) -> String:
	var script := thing.get_script() as Script
	return str(script.get_global_name()) if script != null else ""


static func _empty(kind: String) -> Object:
	match kind:
		"ShiftSim":
			return ShiftSim.new()
		"ShiftPatient":
			return ShiftPatient.new()
		"Director":
			return Director.new()
		"SeededRandom":
			return SeededRandom.new()
	return null


static func _index(thing: Object, found: Array[Object]) -> int:
	var at := found.find(thing)
	if at < 0:
		at = found.size()
		found.append(thing)
	return at


static func _pack(value: Variant, found: Array[Object]) -> Variant:
	match typeof(value):
		TYPE_OBJECT:
			var thing := value as Object
			return null if thing == null or _kind(thing) not in KINDS else {POINTER: _index(thing, found)}
		TYPE_ARRAY:
			var list := []
			for item: Variant in value:
				list.append(_pack(item, found))
			return list
		TYPE_DICTIONARY:
			var made := {}
			for key: Variant in value:
				made[key] = _pack(value[key], found)
			return made
	return value


static func _unpack(value: Variant, made: Array[Object]) -> Variant:
	match typeof(value):
		TYPE_ARRAY:
			var list := []
			for item: Variant in value:
				list.append(_unpack(item, made))
			return list
		TYPE_DICTIONARY:
			if (value as Dictionary).size() == 1 and value.has(POINTER):
				var at := int(value[POINTER])
				return made[at] if at >= 0 and at < made.size() else null
			var whole := {}
			for key: Variant in value:
				whole[key] = _unpack(value[key], made)
			return whole
	return value


## Every value has to be there and of the kind it was: a game that has
## changed since says no, and the day starts from the morning instead.
static func _fill(thing: Object, values: Dictionary, made: Array[Object]) -> bool:
	var kind := _kind(thing)
	for property: Dictionary in thing.get_property_list():
		var name := str(property["name"])
		if not (int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		if not values.has(name):
			if name in SHARED.get(kind, []) or name in ADDED.get(kind, []):
				continue
			return false
		var value: Variant = _unpack(values[name], made)
		var now: Variant = thing.get(name)
		if int(property["type"]) == TYPE_OBJECT:
			if value != null and typeof(value) != TYPE_OBJECT:
				return false
			thing.set(name, value)
		elif typeof(value) != typeof(now):
			return false
		elif typeof(now) == TYPE_ARRAY and (now as Array).is_typed():
			(now as Array).assign(value)
		else:
			thing.set(name, value)
	return true

class_name DoctorBody
extends CharacterBody3D
## The doctor's own body (physics for your doctor, step 1): a capsule in
## the Jolt physics world that the player's character lives in.
##
## The path finder (WalkArea, Crowd) still picks every walk. What changes is
## the last step: instead of the game setting the doctor's position, the
## body tries to go there (move()), sliding along anything solid it meets.
## It then puts the character (AvatarRig) where it ended up. Anything else
## that sets the character's position (a scene putting the doctor by a bed,
## the walk down to casualty) is a jump, and the body simply follows it.
##
## What it meets on the way:
## - the room: walls and every blocker of the walk area as solid boxes
##   (PhysicsWorld.from_walk_area). The capsule is a little slimmer than the
##   path finder's walking radius, so an ordinary walk never touches them;
##   a slide on a wet floor or a shove does.
## - people: shoulders touch when the doctor squeezes past someone (people()
##   says who was bumped; they step back, turn and look; the doctor's
##   shoulders turn the other way and the stride checks for a moment).
## - loose things standing on the floor (a drip stand, a dustbin, the wet
##   floor sign): the body walks into them and pushes them (props()); the
##   physics decides whether they rock back or go over.
##
## Nothing here can trap the doctor: if the body can't follow the walk for
## a while (STUCK_AFTER), the walk goes through, as it did before there was
## a body (ghosted counts those times; a game should never need one).

## Wide enough to bump a wall the path finder's own radius (0.28) keeps
## clear of, so only a slide or a shove ever touches one.
const RADIUS := 0.22
## The capsule floats this far off the floor, so sliding along the floor
## never counts as hitting it.
const LIFT := 0.08
## Seconds of getting nowhere before the walk is let through, and for how
## long it then goes through anything (longer while still inside something).
const STUCK_AFTER := 0.6
const GHOST_TIME := 0.8
const GHOST_MOST := 3.0
## Shoulders touch: someone's middle closer than this to the doctor's while
## the doctor walks at least BUMP_SPEED.
const BUMP_GAP := 0.56
const BUMP_SPEED := 0.9
## Seconds before the same person can be bumped again, and between any two
## bumps at all (a busy corridor is a few bumps, not a pinball machine).
const BUMP_AGAIN := 20.0
const BUMP_GAP_TIME := 3.0
## How long someone bumped steps back, turns and looks, and how far back.
const BUMP_TIME := 1.4
const STEP_BACK := 0.07
## The doctor's own stride checks to this share of its speed, for this long.
const CHECK_SHARE := 0.65
const CHECK_TIME := 0.28
## How hard a bump rocks the doctor's body (radians a second of lean).
const SHOVE := 0.9
## What reaches a loose thing on the floor: the capsule and an elbow's width
## (from the middle of the body to the edge of the thing's footprint), and
## how deep a touch is a full one (a graze at the edge of the reach pushes
## only a little). The push lands at the hip, HIP above the floor.
const PROP_REACH := 0.3
const DEPTH := 0.12
const HIP := 0.9

var rig: AvatarRig
## The weight of the body (step 2): lean, feet, swinging coat, a tired hand.
var weight: DoctorWeight
## The loose things standing on this floor that the body can walk into:
## pushed every physics frame they're touched (props()).
var watch: Array = []
## How fast the body moves along the floor (metres a second), and which way.
var speed := 0.0
var heading := Vector2.ZERO
## How many times the stuck guard let a walk through.
var ghosted := 0
var stuck_for := 0.0
var _ghost_left := 0.0
var _ghost_for := 0.0
var _last := Vector3.INF
var _check_left := 0.0
var _since_bump := 99.0
## Rig -> seconds until it can be bumped again.
var _cooldown := {}
## Rig -> {"away": Vector2, "left": float, "look": Variant, "twist": float}
var _reacting := {}


static func make(for_rig: AvatarRig) -> DoctorBody:
	var made := DoctorBody.new()
	made.name = "DoctorBody"
	made.rig = for_rig
	made.collision_layer = PhysicsWorld.DOCTOR
	made.collision_mask = PhysicsWorld.ROOM
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = clampf(for_rig.height_metres() * for_rig.scale.y, 1.3, 2.0) - LIFT
	shape.shape = capsule
	shape.position = Vector3(0, LIFT + capsule.height / 2.0, 0)
	made.add_child(shape)
	for_rig.body = made
	made.weight = DoctorWeight.new(for_rig)
	for_rig.poser = made.weight
	return made


## Follows the character wherever something else put it.
func sync() -> void:
	if rig == null or not is_inside_tree():
		return
	var at := rig.global_position
	if _last == Vector3.INF or at.distance_to(_last) > 0.0005:
		global_position = at
		_last = at
		speed = 0.0


## Walks the body by motion (along the floor) and puts the character where
## it got to. Returns how far it really went.
func move(motion: Vector3, delta: float) -> Vector3:
	if rig == null:
		return Vector3.ZERO
	if not is_inside_tree():
		rig.global_position += Vector3(motion.x, 0, motion.z)
		return Vector3(motion.x, 0, motion.z)
	sync()
	var wanted := Vector3(motion.x, 0.0, motion.z)
	if _check_left > 0.0:
		wanted *= CHECK_SHARE
	var start := global_position
	if _ghost_left > 0.0:
		_ghost(wanted, delta)
		return wanted
	var left := wanted
	for attempt in 3:
		if left.length() < 0.0002:
			break
		var hit := move_and_collide(left)
		if hit == null:
			break
		var normal := hit.get_normal()
		normal.y = 0.0
		if normal.length() < 0.01:
			break
		normal = normal.normalized()
		var rest := hit.get_remainder()
		left = rest - normal * rest.dot(normal)
		left.y = 0.0
	global_position.y = start.y
	var moved := global_position - start
	if wanted.length() > 0.001 and moved.length() < wanted.length() * 0.25:
		stuck_for += delta
		if stuck_for >= STUCK_AFTER:
			# The walk goes through: better a doctor who clips a corner than
			# one who stands there forever.
			ghosted += 1
			stuck_for = 0.0
			_ghost_left = GHOST_TIME
			_ghost_for = 0.0
			global_position = start
			_ghost(wanted, delta)
			return wanted
	else:
		stuck_for = 0.0
	rig.global_position = Vector3(global_position.x, rig.global_position.y, global_position.z)
	_last = rig.global_position
	if delta > 0.0:
		var flat := Vector2(moved.x, moved.z)
		speed = lerpf(speed, flat.length() / delta, minf(1.0, delta * 12.0))
		if flat.length() > 0.0001:
			heading = flat.normalized()
	return moved


## A step straight through, while the stuck guard lets the walk go.
func _ghost(wanted: Vector3, delta: float) -> void:
	global_position += wanted
	_ghost_for += delta
	_ghost_left -= delta
	if _ghost_left <= 0.0 and _ghost_for < GHOST_MOST and _inside_something():
		_ghost_left = delta
	rig.global_position = Vector3(global_position.x, rig.global_position.y, global_position.z)
	_last = rig.global_position
	if delta > 0.0:
		speed = lerpf(speed, Vector2(wanted.x, wanted.z).length() / delta, minf(1.0, delta * 12.0))


## The capsule overlaps something solid.
func _inside_something() -> bool:
	if not is_inside_tree():
		return false
	var shape := get_child(0) as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.transform = shape.global_transform
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## The stride checks for a while (a stumble).
func check(seconds: float) -> void:
	_check_left = maxf(_check_left, seconds)


## Standing still this frame (no walk moved the body).
func rest(delta: float) -> void:
	speed = lerpf(speed, 0.0, minf(1.0, delta * 12.0))


## Ticks the bumps under way and starts new ones with anyone the doctor's
## shoulders touch. Returns who was bumped this frame. area: the floor's
## walk area, so nobody steps back into a bed.
func people(everyone: Array, delta: float, area: WalkArea = null) -> Array[AvatarRig]:
	var bumped: Array[AvatarRig] = []
	_since_bump += delta
	_check_left = maxf(0.0, _check_left - delta)
	for someone: AvatarRig in _cooldown.keys():
		_cooldown[someone] = float(_cooldown[someone]) - delta
		if float(_cooldown[someone]) <= 0.0 or not is_instance_valid(someone):
			_cooldown.erase(someone)
	_tick_reactions(delta, area)
	if rig == null or not rig.visible or speed < BUMP_SPEED or _since_bump < BUMP_GAP_TIME:
		return bumped
	var me := Vector2(rig.global_position.x, rig.global_position.z)
	for other: Variant in everyone:
		var person := other as AvatarRig
		if person == null or person == rig or not is_instance_valid(person) or not person.is_visible_in_tree():
			continue
		if person.sitting or person.lying or person.unconscious or person.ragdoll != null:
			continue
		if _cooldown.has(person) or _reacting.has(person):
			continue
		if absf(person.global_position.y - rig.global_position.y) > Crowd.SAME_FLOOR:
			continue
		var them := Vector2(person.global_position.x, person.global_position.z)
		if them.distance_to(me) >= BUMP_GAP:
			continue
		# Only someone the doctor walks into or past, not someone behind.
		var to_them := them - me
		if heading.length() > 0.0 and to_them.normalized().dot(heading) < -0.2:
			continue
		_bump(person, to_them)
		bumped.append(person)
		break
	return bumped


func _bump(person: AvatarRig, to_them: Vector2) -> void:
	_since_bump = 0.0
	_cooldown[person] = BUMP_AGAIN
	_check_left = CHECK_TIME
	var away := to_them.normalized() if to_them.length() > 0.01 else heading
	# Which shoulder: the side they are on, from where the doctor is going.
	var side := signf(heading.x * to_them.y - heading.y * to_them.x) if heading.length() > 0.0 else 1.0
	var was: Variant = person.look_target()
	person.look_at_rig(rig)
	_reacting[person] = {"away": away, "left": BUMP_TIME, "look": was, "mine": person.look_target(),
		"twist": -0.3 * side, "start": person.twist}
	rig.twist = 0.22 * side
	# The doctor's body rocks away from them.
	if weight != null:
		weight.shove(Vector3(-away.x, 0.0, -away.y), SHOVE)
	Feel.play("bump")
	Sfx.play(person, "cloth", -14.0)


func _tick_reactions(delta: float, area: WalkArea) -> void:
	for person: AvatarRig in _reacting.keys():
		var state: Dictionary = _reacting[person]
		if not is_instance_valid(person):
			_reacting.erase(person)
			continue
		var left := float(state["left"]) - delta
		state["left"] = left
		var share := clampf(left / BUMP_TIME, 0.0, 1.0)
		# A quick step back in the first quarter, then still.
		var early := clampf((left - BUMP_TIME * 0.75) / (BUMP_TIME * 0.25), 0.0, 1.0)
		if early > 0.0 and delta > 0.0:
			var step: Vector2 = (state["away"] as Vector2) * STEP_BACK * 4.0 / BUMP_TIME * delta
			var at := Vector2(person.global_position.x, person.global_position.z) + step
			if area == null or area.is_walkable(at):
				person.global_position = Vector3(at.x, person.global_position.y, at.y)
		person.twist = float(state["start"]) + float(state["twist"]) * sin(share * PI)
		if left <= 0.0:
			person.twist = float(state["start"])
			# Back to where they were looking, unless something else (a talk)
			# has turned their head since.
			if person.look_target() == state["mine"]:
				person.look_at_point(state["look"])
			_reacting.erase(person)
	if rig != null and _reacting.is_empty():
		rig.twist = move_toward(rig.twist, 0.0, delta * 1.2)


func _physics_process(delta: float) -> void:
	if not watch.is_empty():
		props(watch, delta)


## Pushes the loose things the body walks into, as hard as it takes to keep
## them out of the doctor's way. Returns the ones first touched this frame.
## Only things standing on the floor: what sits on a desk is out of a
## walking body's reach (a tired hand is another matter, see Spills).
func props(things: Array, _delta: float) -> Array[LooseProp]:
	var touched: Array[LooseProp] = []
	if rig == null or speed < 0.2:
		return touched
	var me := Vector2(rig.global_position.x, rig.global_position.z)
	var going := Vector3(heading.x, 0, heading.y) * speed
	for item: Variant in things:
		var thing := item as LooseProp
		if thing == null or not is_instance_valid(thing) or not thing.is_inside_tree() or thing.knocked:
			continue
		if not thing.on_floor_near(rig.global_position.y):
			continue
		var gap := thing.reach_gap(me)
		if gap > PROP_REACH:
			continue
		var them := Vector2(thing.global_position.x, thing.global_position.z)
		var away := (them - me).normalized() if them.distance_to(me) > 0.01 else heading
		if thing.push(Vector3(away.x, 0, away.y), going, (PROP_REACH - gap) / DEPTH, rig.global_position.y + HIP):
			touched.append(thing)
	return touched


## What someone bumped says, as a toast ("Priya: "..."), or "" (nothing
## today: at most one bump line a day, each line once in a career, and
## nothing once their lines run out). who: their cast id, or "" for someone
## the story has no name for.
static func bump_line(profile: PlayerProfile, who: String) -> String:
	return str(bump_told(profile, who)[0])


## As bump_line(), with what to play: [toast, [line, who]] when the person
## has a voice ("said": the named people's own lines), [toast, []] for
## staff, patients and visitors (text only), ["", []] for nothing.
static func bump_told(profile: PlayerProfile, who: String) -> Array:
	if profile == null or profile.count("bump_line_day", -1) == profile.day:
		return ["", []]
	var book: Dictionary = StoryBook.chapter("physics").get("bumps", {})
	var names: Dictionary = book.get("names", {})
	var own := StoryBook.said_by(book.get("said", []), who) if not who.is_empty() else []
	var pool := who if not own.is_empty() else bump_pool(who)
	var line := profile.fresh_telling(who if not who.is_empty() else pool, own if not own.is_empty() else book.get(pool, []))
	if line.is_empty():
		return ["", []]
	profile.set_count("bump_line_day", profile.day)
	var name := str(names.get(pool, names.get("visitor", "")))
	if pool == "staff":
		name = str(StoryBook.cast().get(who, {}).get("name", name))
	return ["%s: \"%s\"" % [name, line], [line, who] if not own.is_empty() else []]


## Which lines someone bumped draws on, when they have none of their own:
## "staff", "patient" or "visitor".
static func bump_pool(who: String) -> String:
	var entry: Dictionary = StoryBook.cast().get(who, {})
	var role := str(entry.get("role", ""))
	var name := str(entry.get("name", ""))
	if role.begins_with("Patient"):
		return "patient"
	if name.begins_with("Dr.") or name.begins_with("Sister") or name.begins_with("Brother") \
			or "nurse" in role.to_lower() or "intern" in role.to_lower():
		return "staff"
	return "visitor"

class_name SpringChain
extends RefCounted
## The things that hang off the doctor and swing (physics for your doctor,
## step 2): the tails of the white coat, the stethoscope, the ID card, a
## ponytail or a braid or long hair.
##
## Each is a joint of the character (AvatarRig builds them: CoatTail,
## StethoSwing, BadgeSwing, HairSwing, HairTip) turned by a small spring.
## When the body speeds up the thing lags behind, when it stops the thing
## swings on, a turn flings it out; gravity keeps a hanging thing hanging
## down while the doctor leans. Each has limits, so a coat never swings
## through a leg and a stethoscope never through the chest.

class Link:
	var node: Node3D
	var rest := Vector3.ZERO
	## How hard the spring pulls it back, what slows it, how much the body's
	## speeding up throws it, and how much of plain gravity it hangs by
	## (1 for a dangling stethoscope, less for a stiff coat).
	var stiff := 40.0
	var damp := 5.0
	var push := 0.06
	var hang := 0.0
	## How far back it flows at a walk, radians per m/s.
	var drag := 0.0
	## Limits: Vector2(forward-back turn, sideways turn), least and most.
	var least := Vector2(-0.6, -0.5)
	var most := Vector2(0.6, 0.5)
	var angle := Vector2.ZERO
	var rate := Vector2.ZERO

var links: Array[Link] = []


## Adds a joint to swing. Returns the link, to set its limits.
func add(node: Node3D, stiff: float, damp: float, push: float, hang: float = 0.0, drag: float = 0.0) -> Link:
	var link := Link.new()
	link.node = node
	link.rest = node.rotation
	link.stiff = stiff
	link.damp = damp
	link.push = push
	link.hang = hang
	link.drag = drag
	links.append(link)
	return link


## Everything back at rest (a jump to a new place, a new morning).
func reset() -> void:
	for link in links:
		link.angle = Vector2.ZERO
		link.rate = Vector2.ZERO
		if is_instance_valid(link.node):
			link.node.rotation = link.rest


## Forgets joints that are gone (the character was rebuilt).
func prune() -> void:
	links = links.filter(func(link: Link) -> bool: return is_instance_valid(link.node))


## One step. accel: how the body's motion changes (world, m/s²); speed:
## how fast it walks (m/s), for the drag.
func step(delta: float, accel: Vector3, speed: float) -> void:
	if delta <= 0.0:
		return
	for link in links:
		if not is_instance_valid(link.node) or not link.node.is_inside_tree():
			continue
		var parent := link.node.get_parent() as Node3D
		var frame := parent.global_transform.basis.orthonormalized()
		var local := frame.inverse() * accel
		# The hanging end lags: speeding up forward swings it back (+X turn),
		# speeding up to the +X side swings it the other way (-Z turn).
		var drive := Vector2(local.z, -local.x) * link.push * link.stiff
		var goal := Vector2(speed * link.drag, 0.0)
		if link.hang > 0.0:
			# Gravity, seen from the parent: where a free end would hang.
			var down := frame.inverse() * Vector3.DOWN
			var free := Vector2(atan2(-down.z, -down.y), asin(clampf(down.x, -1.0, 1.0)))
			goal = goal.lerp(goal + free, link.hang)
		var left := minf(delta, 0.1)
		while left > 0.0:
			var dt := minf(left, 1.0 / 60.0)
			left -= dt
			link.rate += (drive + (goal - link.angle) * link.stiff - link.rate * link.damp) * dt
			link.angle += link.rate * dt
			for axis in 2:
				if link.angle[axis] < link.least[axis]:
					link.angle[axis] = link.least[axis]
					link.rate[axis] *= -0.25
				elif link.angle[axis] > link.most[axis]:
					link.angle[axis] = link.most[axis]
					link.rate[axis] *= -0.25
		link.node.rotation = link.rest + Vector3(link.angle.x, 0.0, link.angle.y)

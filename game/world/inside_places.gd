class_name InsidePlaces
extends RefCounted
## Who and what stands where round the operating table (1.36.0). In the
## drawn theatre everybody has their usual place; on the player's own floor
## the trolley and the team go where the phone has seen that there is room,
## closer together in a small one, and nobody stands in a wardrobe.
##
## Places are the theatre's own: the table's foot is the origin and the
## doctor stands at +z.

## The table and the doctor's own strip beside it have to be on clear floor.
const NEEDS: Array[Rect2] = [Rect2(-1.1, -0.38, 2.2, 0.76), Rect2(-0.4, 0.38, 1.4, 0.72)]
## Ways to have the trolley, best first: where it stands, how it is turned,
## where the doctor stands to reach it, and where its nurse stands.
const LAYOUTS := [
	{"trolley": Vector3(2.0, 0, 0.72), "turn": -PI / 2 + 0.2, "at": Vector3(1.24, 0, 0.86), "scrub": Vector3(2.72, 0, 0.5)},
	{"trolley": Vector3(1.56, 0, 0.74), "turn": -PI / 2 + 0.2, "at": Vector3(0.8, 0, 0.88), "scrub": Vector3(2.28, 0, 0.52)},
	{"trolley": Vector3(1.56, 0, 0.74), "turn": -PI / 2 + 0.2, "at": Vector3(0.8, 0, 0.88), "scrub": Vector3(1.4, 0, -0.42)},
	{"trolley": Vector3(0.3, 0, 1.92), "turn": PI, "at": Vector3(0.3, 0, 1.2), "scrub": Vector3(-0.72, 0, 1.86)},
]
## Where the others may stand, best first.
const SPOTS := {
	"lead": [Vector3(0.14, 0, -0.76), Vector3(-0.35, 0, -0.76), Vector3(0.66, 0, -0.76), Vector3(-0.66, 0, 0.74), Vector3(1.36, 0, -0.15)],
	"anaesthetist": [Vector3(-1.5, 0, 0.2), Vector3(-1.42, 0, 0.8), Vector3(-0.92, 0, 0.78), Vector3(-1.02, 0, -0.74), Vector3(-0.6, 0, -0.78)],
	"runner": [Vector3(1.0, 0, -0.84), Vector3(1.4, 0, -0.5), Vector3(-0.8, 0, -0.84)],
}
## How much floor somebody takes, and a trolley (its long side along x).
const BODY := Rect2(-0.2, -0.2, 0.4, 0.4)
const TROLLEY := Rect2(-0.68, -0.34, 1.36, 0.68)


## The floor each way of having the trolley takes, for FloorFit.
static func wishes() -> Array:
	var out := []
	for layout: Dictionary in LAYOUTS:
		out.append([_round(layout["trolley"], layout["turn"], TROLLEY), _round(layout["scrub"], 0.0, BODY)])
	return out


## The best free place for somebody, out of theirs and away from the others.
## Nobody has to vanish: with no place free they take their usual one.
static func spot_for(who: String, room: RoomMap, plan: Transform2D, taken: Array[Vector3]) -> Vector3:
	return best_of(SPOTS[who], room, plan, taken)


## The best of these places, the first of them best of all.
static func best_of(spots: Array, room: RoomMap, plan: Transform2D, taken: Array[Vector3]) -> Vector3:
	var best := spots[0] as Vector3
	var least := INF
	for index in spots.size():
		var at := spots[index] as Vector3
		var cost := trouble(at, room, plan) + index * 0.03
		for other in taken:
			cost += 2.0 if at.distance_to(other) < 0.5 else 0.0
		if cost < least:
			least = cost
			best = at
	return best


## How bad a place to stand it is: something in it, or never seen.
static func trouble(at: Vector3, room: RoomMap, plan: Transform2D) -> float:
	var got := room.share(plan, Rect2(BODY.position + Vector2(at.x, at.z), BODY.size))
	return got.y * 4.0 + (1.0 - got.x) * 0.4


## The upright box round a turned piece of floor.
static func _round(at: Vector3, turned: float, size: Rect2) -> Rect2:
	var plan := FloorFit.plan(Vector2(at.x, at.z), turned)
	var out := Rect2(plan * size.position, Vector2.ZERO)
	for corner: Vector2 in [Vector2(size.end.x, size.position.y), size.end, Vector2(size.position.x, size.end.y)]:
		out = out.expand(plan * corner)
	return out

class_name HeldStill
extends RefCounted
## How long the phone has been held still (1.38.1). Nothing is put down while
## somebody is still tilting the phone towards their desk: it would land
## where they were looking on the way.

## Turning and moving slower than this is still, hands being hands (radians
## and metres a second).
const TURNS := 0.45
const MOVES := 0.3
## Long enough to be meant (seconds).
const MEANT := 0.35

var seconds := 0.0
var _last: Variant = null


## Every new picture. bigger: TableLink.bigger.
func tick(pose: Transform3D, since: float, bigger: float = 1.0) -> void:
	if _last != null and since > 0.0:
		var was := _last as Transform3D
		var turned := was.basis.z.angle_to(pose.basis.z) / since
		var moved := was.origin.distance_to(pose.origin) / bigger / since
		seconds = seconds + since if turned < TURNS and moved < MOVES else 0.0
	_last = pose


func forget() -> void:
	seconds = 0.0
	_last = null


func meant() -> bool:
	return seconds >= MEANT

class_name AvatarRig
extends Node3D
## A low-poly character built entirely in code from an AvatarConfig.
##
## The body is a set of jointed parts (hips, torso, arms, legs, head) that are
## posed procedurally every frame: idle breathing, walking, sitting, blinking
## and talking. Faces show seven moods. Rebuilding is cheap, so the avatar
## creator simply rebuilds the whole character after every change.
##
## People move while they talk: arm gestures (explaining, shrugging,
## pointing, cheering...), head movements (nods, shakes, tilts), turning the
## head towards whoever they are looking at, and a mouth that opens with each
## spoken syllable. Characters can hold props (a pager, a letter) and wear a
## few outfits besides the doctor's coat (a graduation gown, home clothes,
## a patient's gown, a surgical gown with gloves for theatre).
##
## Units are metres. The feet stand on y = 0 and the character faces +Z.

const HEIGHT_SCALES := [0.92, 0.96, 1.0, 1.04, 1.08]
const BODY_WIDTHS := [0.88, 1.0, 1.16]
const HIP_HEIGHT := 0.705
## The head is drawn large for a friendly, chunky look.
const HEAD_SCALE := 1.18
const HEAD_RADIUS := 0.17
const HEAD_CENTRE := Vector3(0.0, 0.16, 0.01)
## The body from the hips up: height, and half its width there. The shoulders
## slope up to the neck. Half as deep again is the depth (DEEP).
const CHEST := [[-0.062, 0.18], [0.1, 0.164], [0.36, 0.193], [0.452, 0.19], [0.492, 0.142], [0.522, 0.07]]
const COAT_LINE := [[-0.11, 0.219], [0.14, 0.207], [0.37, 0.211], [0.462, 0.207], [0.506, 0.152], [0.536, 0.082]]
const DEEP := 0.66
static var _shoe_mesh: Mesh
const HAIR_TIE := Color("#8C3A46")
## Beards: how thick at the cheeks, and at the chin.
const STUBBLE := Vector2(0.005, 0.006)
const SHORT_BEARD := Vector2(0.011, 0.016)
const FULL_BEARD := Vector2(0.017, 0.05)

const EYE_DARK := Color("#1E1A1A")
const MOUTH := Color("#5A2A20")
const COAT := Color("#E8EEEE")
const COAT_SHADE := Color("#D9E2E4")
const SHOE := Color("#2B2B2B")
## The surgical gown and gloves worn in theatre.
const SURGICAL_GOWN := Color("#6E9FD1")
const GLOVE := Color("#E7D3A2")
const METAL := Color("#A9B8BB")
const TUBE := Color("#33454A")
const FRAME := Color("#1F2A2E")
const BADGE_TEAL := Color("#127C80")
## The white coat's tails: how far they hang below the coat, and how wide the
## open front is (radians either side of straight ahead).
const COAT_TAIL := 0.2
const COAT_OPEN := 1.0

## Head shape: x, y, z scale of the head sphere.
const FACE_SCALES := [
	Vector3(1.0, 0.98, 0.97), Vector3(0.93, 1.06, 0.95), Vector3(1.03, 1.0, 0.97),
	Vector3(0.99, 1.02, 0.95), Vector3(0.9, 1.1, 0.95), Vector3(1.1, 0.96, 0.98),
]
## Eye shape: width, height, half spacing, highlight size.
const EYE_SHAPES := [
	Vector4(1.0, 1.0, 0.06, 1.0), Vector4(1.15, 0.75, 0.06, 1.0), Vector4(1.0, 1.0, 0.07, 1.0),
	Vector4(1.0, 1.0, 0.051, 1.0), Vector4(1.3, 1.3, 0.062, 1.2), Vector4(0.78, 0.78, 0.058, 0.8),
	Vector4(1.05, 0.6, 0.06, 0.8), Vector4(1.12, 1.12, 0.06, 1.6),
]
## Brow style: length, thickness, arch height.
const BROW_STYLES := [
	Vector3(0.062, 0.012, 0.0), Vector3(0.064, 0.011, 0.009), Vector3(0.064, 0.02, 0.002),
	Vector3(0.058, 0.007, 0.004), Vector3(0.056, 0.011, 0.004), Vector3(0.07, 0.017, 0.0),
]
## Nose style: width, length, depth.
const NOSE_STYLES := [
	Vector3(0.022, 0.026, 0.028), Vector3(0.022, 0.055, 0.04), Vector3(0.034, 0.045, 0.034),
	Vector3(0.022, 0.07, 0.046), Vector3(0.016, 0.034, 0.026),
]
## Mood: left brow angle, brow lift, mouth points (shocked is a ring).
const MOODS := [
	{"brow": 0.0, "lift": 0.0, "mouth": [Vector2(-0.03, 0), Vector2(0.03, 0)]},
	{"brow": 0.05, "lift": 0.006, "mouth": [Vector2(-0.036, 0.008), Vector2(-0.018, -0.004), Vector2(0, -0.008), Vector2(0.018, -0.004), Vector2(0.036, 0.008)]},
	{"brow": 0.32, "lift": 0.004, "mouth": [Vector2(-0.03, -0.007), Vector2(-0.015, 0.0), Vector2(0, 0.002), Vector2(0.015, 0.0), Vector2(0.03, -0.007)]},
	{"brow": -0.16, "lift": -0.004, "mouth": [Vector2(-0.024, 0), Vector2(0.024, 0)]},
	{"brow": -0.06, "lift": -0.006, "mouth": [Vector2(-0.024, -0.002), Vector2(0, 0.001), Vector2(0.024, -0.002)]},
	{"brow": -0.36, "lift": -0.002, "mouth": [Vector2(-0.03, -0.009), Vector2(-0.015, -0.001), Vector2(0, 0.001), Vector2(0.015, -0.001), Vector2(0.03, -0.009)]},
	{"brow": 0.12, "lift": 0.018, "mouth": []},
]

## Arm gestures. Each arm is [shoulder forward, shoulder twist, arm out to
## the side, elbow bend, forearm swing, forearm tilt], written for the right
## arm; the left arm mirrors them. Negative "forward" and "bend" raise the
## arm and forearm in front of the body. "beat" moves the hands in time with
## speech; the other keys add their own motion.
const GESTURES := {
	"explain": {"R": [-0.45, 0.0, 0.2, -1.25, 0.25, 0.0], "beat": 0.16},
	"open_hands": {"R": [-0.38, 0.0, 0.32, -1.15, 0.4, 0.0], "L": [-0.38, 0.0, 0.32, -1.15, 0.4, 0.0], "beat": 0.1},
	"point": {"R": [-1.4, 0.0, 0.06, -0.1, 0.0, 0.0]},
	"shrug": {"R": [-0.12, 0.0, 0.42, -1.5, 0.55, 0.0], "L": [-0.12, 0.0, 0.42, -1.5, 0.55, 0.0], "shrug": 1.0,
		"tilt": 0.14},
	"chest": {"R": [-0.38, 0.0, -0.32, -2.0, -0.55, 0.0]},
	"wave": {"R": [-0.2, 0.0, 2.35, -0.3, 0.0, 0.0], "swing": 0.42},
	"cheer": {"R": [-0.25, 0.0, 2.65, -0.25, 0.0, 0.0], "L": [-0.25, 0.0, 2.65, -0.25, 0.0, 0.0], "bounce": 1.0},
	"clap": {"R": [-0.95, 0.0, -0.16, -1.05, -0.35, 0.0], "L": [-0.95, 0.0, -0.16, -1.05, -0.35, 0.0], "clap": 1.0},
	"think": {"R": [-0.3, 0.0, -0.3, -2.3, -0.35, 0.0], "L": [-0.32, 0.0, -0.2, -1.55, -1.0, 0.0], "tilt": 0.12},
	"offer": {"R": [-1.0, 0.0, 0.04, -0.42, 0.0, 0.0]},
	"sip": {"R": [-0.75, 0.0, -0.3, -1.75, -0.35, 0.0], "tilt": -0.06},
	"hand_over": {"R": [-1.62, 0.0, -0.12, -0.2, 0.0, 0.0]},
	"fold_arms": {"R": [-0.32, 0.0, -0.08, -1.7, -1.15, 0.0], "L": [-0.36, 0.0, -0.08, -1.62, -1.2, 0.0]},
	"raise": {"R": [-0.3, 0.0, 2.1, -0.35, 0.0, 0.0]},
	"wag": {"R": [-0.5, 0.0, 0.1, -1.75, 0.0, 0.0], "swing": 0.28},
	"hold": {"R": [-0.38, 0.0, 0.02, -1.22, 0.0, 0.0]},
	# Holding a cricket bat in both hands, low in front (car-park cricket).
	"bat": {"R": [-0.62, 0.0, -0.32, -0.42, 0.0, 0.0], "L": [-0.7, 0.0, -0.4, -0.3, 0.0, 0.0]},
}
## Both arms round something against the chest (Props.IN_ARMS).
const CRADLE := [-0.42, 0.0, -0.02, -1.3, -0.72, 0.0]
## Head movements: nods and shakes play once, the others hold for the line.
const HEAD_GESTURES := ["nod", "shake", "tilt", "down", "up"]
const ARM_REST := [0.0, 0.0, -0.09, -0.2, 0.0, 0.0]
## How far round the chest a character can reach (arms out, head turned),
## for the on-screen check. Generous, so nobody freezes at the edge.
const REACH := 1.6
## Nearer than this to the camera a bystander is not drawn (keep_clear()):
## in a talk, and while hands are at work.
const CLEAR_TALK := 1.7
const CLEAR_WORK := 1.65

## Emitted after the character has been rebuilt.
signal rebuilt

var config := AvatarConfig.new()
var mood: int = AvatarConfig.Mood.CALM
## How much the character is walking, from 0 (still) to 1 (full stride).
var moving := 0.0
var sitting := false
## Lying on a bed (the rig is turned onto its back by whoever lays it down).
var lying := false
var talking := false
## Seconds between blinks; 0 turns blinking off (for still screenshots).
var blink_every := 3.4
## "doctor" (scrubs, and the coat if the look has one), "casual" (home
## clothes), "kurta", "gown" (graduation) or "patient" (a hospital gown).
## Set before the rig is built.
var outfit := "doctor"
var gown_colour := Color("#1D1D24")
var trim_colour := Color("#7A2440")
var mortarboard := true
## The current arm gesture (a key of GESTURES) or "".
var gesture := ""
## The current head movement (one of HEAD_GESTURES) or "".
var head_gesture := ""
## Extra turn of the body at the waist, in radians (a cricket swing).
var twist := 0.0
## True while listening to someone: small nods now and then.
var listening := false
## Seen from the doctor's own eyes, on a real floor: their shadow is what a
## room's lamps leave of them, and not an oval (GroundShadow, 1.40.0).
var on_real_floor := false:
	set(value):
		if value == on_real_floor:
			return
		on_real_floor = value
		if _j_shadow != null:
			_cast_shadow(_j_shadow.get_parent() as Node3D)
			_j_shadow = joint("Shadow")

var _gesture_clock := 0.0
var _head_clock := 0.0
var _arm_now := {"L": ARM_REST.duplicate(), "R": ARM_REST.duplicate()}
var _arm_weight := {"L": 0.0, "R": 0.0}
var _shrug := 0.0
var _look_target: Variant = null
var _look := Vector2.ZERO
var _mouth_open := 0.0
var _since_syllable := 10.0
var _props := {}

var _joints := {}
var _eyes: Array[Node3D] = []
var _mouth: Node3D
var _walk_phase := 0.0
var _clock := 0.0
var _shown_moving := 0.0
# The joints posed every frame, found once per build.
var _j_hips: Node3D
var _j_torso: Node3D
var _j_head: Node3D
var _j_shadow: Node3D
var _wide := 1.0
# Whether the clothes hang (standing) or lie over the knees (_seat_clothes).
var _seated := false
var _on_lap := false
var _j_hip_l: Node3D
var _j_hip_r: Node3D
var _j_knee_l: Node3D
var _j_knee_r: Node3D
var _j_shoulder_l: Node3D
var _j_shoulder_r: Node3D
var _j_elbow_l: Node3D
var _j_elbow_r: Node3D
# Seconds of easing owed by frames skipped while off screen.
var _owed := 0.0
var _blinking := false
var _clear := false
var _rested := false
## A limp body holding this character (Ragdoll, stage 29): while it does,
## the rig doesn't pose itself; the ragdoll places every joint.
var ragdoll: Node = null
## The physics body that walks this character, when it has one (the
## player's doctor: DoctorBody). Walks go through it instead of setting the
## position straight.
var body: Node = null
## Something that poses this character on top of its own posing (the
## player's doctor: DoctorWeight, its lean, feet and swinging coat):
## before(delta) runs before the walk pose, after(delta) after everything.
var poser: Object = null
## Out cold: eyes shut, mouth slack.
var unconscious := false
## Somebody who has died: eyes closed, nothing moves, nothing breathes.
var at_rest := false:
	set(yes):
		if at_rest != yes:
			at_rest = yes
			_rested = false
			_blinking = true

# Characters made so far, to start each one's clock somewhere new.
static var _made := 0
# One camera's frustum, shared by every character for one frame.
static var _frustum_frame := -1
static var _frustum_camera := 0
static var _frustum_planes: Array[Plane] = []


func _init(start_config: AvatarConfig = null) -> void:
	if start_config != null:
		config = start_config.copy()
	# Everyone breathes and blinks on their own beat, not the whole ward at
	# once (the golden ratio spreads them evenly, the same way every run).
	_clock = fposmod(_made * 0.618034, 1.0) * 3.4
	_made += 1


func _ready() -> void:
	if not has_node("Model"):
		build()


## Rebuilds the whole character from a look.
func set_config(new_config: AvatarConfig) -> void:
	config = new_config.copy()
	build()


func set_mood(new_mood: int) -> void:
	mood = clampi(new_mood, 0, MOODS.size() - 1)
	if has_node("Model"):
		_build_face(joint("Head"))


## Starts an arm gesture ("" to drop it) and optionally a head movement.
func set_gesture(new_gesture: String, new_head: String = "") -> void:
	if new_gesture != gesture:
		gesture = new_gesture if GESTURES.has(new_gesture) else ""
		_gesture_clock = 0.0
	set_head_gesture(new_head)


func set_head_gesture(new_head: String) -> void:
	head_gesture = new_head if new_head in HEAD_GESTURES else ""
	_head_clock = 0.0


## Turns the head towards a point in the world, or straight ahead with null.
func look_at_point(point: Variant) -> void:
	_look_target = point


## Where the head is turned: a point, or null for straight ahead.
func look_target() -> Variant:
	return _look_target


## Turns the head towards another character's face.
func look_at_rig(other: AvatarRig) -> void:
	if other == null:
		_look_target = null
		return
	_look_target = other.face_point()


## The middle of the face in world space, for others to look at.
func face_point() -> Vector3:
	var head_height := (1.08 if sitting else 1.5) * scale.y * (HEIGHT_SCALES[config.height] as float)
	return global_position + Vector3(0, head_height, 0)


## Opens the mouth for one spoken syllable. Only the mouth: what is heard is
## always a recording (Speech).
func say_syllable() -> void:
	_mouth_open = 1.0
	_since_syllable = 0.0


## Puts a prop (Props.ITEMS) in a hand, or in both arms if it is one of
## those (a baby, a box).
func hold(item: String, side: String = "R") -> void:
	drop(side)
	var in_arms := item in Props.IN_ARMS
	var joined := joint("Torso") if in_arms else joint("Elbow" + side)
	if joined == null:
		return
	var prop := Props.make(item)
	prop.name = "Held" + side
	joined.add_child(prop)
	prop.position = Vector3(0, 0.27, 0.27) if in_arms else Vector3(0, -0.345, 0.02)
	_props[side] = item


func drop(side: String = "R") -> void:
	_props.erase(side)
	for joined: Node3D in [joint("Elbow" + side), joint("Torso")]:
		var old := joined.get_node_or_null("Held" + side) if joined != null else null
		if old != null:
			joined.remove_child(old)
			old.free()


## The prop in a hand, or "".
func held(side: String = "R") -> String:
	return str(_props.get(side, ""))


## Where in the walk cycle the legs and arms are (radians): a poser that
## places the feet itself sets it so the arms swing in time with them.
var walk_phase: float:
	get:
		return _walk_phase
	set(value):
		_walk_phase = value


## Jumps straight to the end of any gesture or head turn, for screenshots.
func settle() -> void:
	set_pose(_walk_phase, _shown_moving)
	_update_upper(0.0, true)


## A joint or part by name, for posing and tests (for example "Head").
func joint(joint_name: String) -> Node3D:
	return _joints.get(joint_name)


## Total height in metres, from the floor to the top of the head or hair.
func height_metres() -> float:
	var top := 0.0
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var box := _transform_to_self(mesh_node) * mesh_node.get_aabb()
		top = maxf(top, box.end.y)
	return top


# The node's transform relative to this rig, which works before the rig is
# in the scene tree (global transforms do not).
func _transform_to_self(node: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != self:
		if current is Node3D:
			result = (current as Node3D).transform * result
		current = current.get_parent()
	return result


func build() -> void:
	for child in get_children():
		if child.name == "Model":
			remove_child(child)
			child.free()
	_joints.clear()
	_eyes.clear()
	var width: float = BODY_WIDTHS[config.body]
	var height_scale: float = HEIGHT_SCALES[config.height]
	var skin := config.skin_colour()
	var scrubs := config.scrubs_colour()
	var trousers := scrubs.darkened(0.12)
	var doctor := outfit == "doctor"
	match outfit:
		"casual":
			trousers = Color("#3A4558")
		"kurta":
			scrubs = scrubs.lightened(0.25)
			trousers = Color("#EDE3D0")
		"gown":
			scrubs = gown_colour
			trousers = Color("#2B2B30")
		"patient":
			scrubs = Color("#A9CFE0")
			trousers = Color("#C4DDE8")
		"theatre":
			scrubs = SURGICAL_GOWN
			trousers = SURGICAL_GOWN.darkened(0.3)

	var model := Node3D.new()
	model.name = "Model"
	model.scale = Vector3.ONE * height_scale
	add_child(model)
	_joints["Model"] = model

	var hips := _add_joint(model, "Hips", Vector3(0, HIP_HEIGHT, 0))
	var torso := _add_joint(hips, "Torso", Vector3.ZERO)

	# Legs: thigh, knee, shin, shoe.
	for side: int in [-1, 1]:
		var suffix := "L" if side < 0 else "R"
		var hip := _add_joint(hips, "Hip" + suffix, Vector3(0.09 * width * side, 0.0, 0.0))
		LowPoly.put(hip, LowPoly.cylinder(0.072 * width, 0.062, 0.34, 6, trousers), Vector3(0, -0.17, 0))
		var knee := _add_joint(hip, "Knee" + suffix, Vector3(0, -0.34, 0))
		LowPoly.put(knee, LowPoly.cylinder(0.06, 0.052, 0.31, 6, trousers), Vector3(0, -0.155, 0))
		LowPoly.put(knee, _shoe(), Vector3(0, -0.365, 0.0))
	if outfit not in ["kurta", "gown", "theatre"]:
		hips.add_child(LowPoly.trunk([[-0.085, 0.09 * width, 0.062], [0.0, 0.157 * width, 0.103]], 8, trousers))

	# Torso in scrubs, with a V of skin at the neck and its trim.
	torso.add_child(LowPoly.trunk(_rings(CHEST, width), 8, scrubs, "Chest"))
	if outfit != "theatre":
		_build_neckline(torso, width, skin, scrubs)
	var coat := config.coat and doctor
	if coat:
		_build_coat(torso, width, scrubs)
	_build_outfit(hips, torso, width, scrubs)

	# Arms: sleeves are white with a coat, short scrub sleeves without.
	for side: int in [-1, 1]:
		var suffix := "L" if side < 0 else "R"
		var shoulder := _add_joint(torso, "Shoulder" + suffix, Vector3(0.215 * width * side, 0.46, 0.0),
			Vector3(0, 0, -0.09 * side))
		var long_sleeves := coat or outfit in ["gown", "kurta", "theatre"]
		var sleeve := COAT if coat else scrubs
		var forearm := sleeve if long_sleeves else skin
		var hand_colour := GLOVE if outfit == "theatre" else skin
		var cuff := 0.068 if outfit == "gown" else 0.05
		# Round over the shoulder, so it's still one body with an arm up.
		var top := 0.063 if coat else 0.059
		shoulder.add_child(LowPoly.trunk([[-0.3, cuff, cuff], [-0.12, 0.056, 0.058], [-0.025, top, top], [0.014, top * 0.66, top * 0.75]],
			6, sleeve))
		var elbow := _add_joint(shoulder, "Elbow" + suffix, Vector3(0, -0.3, 0))
		if long_sleeves:
			var wide := cuff * 1.15 if outfit == "gown" else 0.046
			elbow.add_child(LowPoly.trunk([[-0.25, wide, wide], [0.018, cuff * 0.96, cuff * 0.96]], 6, forearm))
			LowPoly.put(elbow, LowPoly.cylinder(0.034, 0.031, 0.05, 6, hand_colour), Vector3(0, -0.262, 0))
		else:
			# A bare arm: fuller under the elbow, thin at the wrist.
			elbow.add_child(LowPoly.trunk([[-0.276, 0.031, 0.024], [-0.2, 0.034, 0.031], [-0.07, 0.045, 0.045], [0.02, 0.04, 0.042]],
				6, forearm))
		LowPoly.put(elbow, _hand(side, hand_colour, "Hand" + suffix), Vector3(0, -0.31, 0))
		if side < 0 and config.watch and outfit not in ["gown", "theatre"]:
			var watch := Node3D.new()
			watch.name = "Watch"
			LowPoly.put(elbow, watch, Vector3(0, -0.235, 0))
			LowPoly.put(watch, LowPoly.box(Vector3(0.108, 0.034, 0.108), Color("#2B2F33")), Vector3.ZERO)
			LowPoly.put(watch, LowPoly.box(Vector3(0.03, 0.036, 0.03), Color("#E6E1D6")), Vector3(0, 0, 0.045))
			_joints["Watch"] = watch

	# Neck and head.
	LowPoly.put(torso, LowPoly.cylinder(0.052, 0.058, 0.11, 6, skin), Vector3(0, 0.53, 0))
	var head := _add_joint(torso, "Head", Vector3(0, 0.565, 0))
	head.scale = Vector3.ONE * HEAD_SCALE
	_build_head(head)
	if config.stethoscope and doctor:
		_build_stethoscope(torso)
	if outfit == "gown" and mortarboard:
		_build_mortarboard(head)
	_wide = width
	_seated = false
	_on_lap = false
	_cast_shadow(model)
	_find_joints()
	var props := _props.duplicate()
	_props.clear()
	for side: String in props:
		hold(props[side], side)
	set_pose(0.0, 0.0)
	_update_upper(0.0, true)
	rebuilt.emit()


## A shoe, seen from the side as a line from heel to toe, narrower in front.
## Everybody shares the one mesh.
static func _shoe() -> MeshInstance3D:
	if _shoe_mesh == null:
		var line := [Vector2(-0.066, 0.0), Vector2(0.128, 0.0), Vector2(0.142, 0.022), Vector2(0.1, 0.045), Vector2(0.05, 0.062), Vector2(-0.062, 0.072)]
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		var sides: Array[PackedVector3Array] = []
		for side: int in [-1, 1]:
			var points := PackedVector3Array()
			for at: Vector2 in line:
				points.append(Vector3(side * lerpf(0.053, 0.044, smoothstep(0.03, 0.14, at.x)), at.y, at.x))
			sides.append(points)
		for index in line.size():
			var next := (index + 1) % line.size()
			for corner: Vector3 in [sides[0][index], sides[1][next], sides[0][next], sides[0][index], sides[1][index], sides[1][next]]:
				tool.add_vertex(corner)
		for index in range(1, line.size() - 1):
			for corner: Vector3 in [sides[0][0], sides[0][index], sides[0][index + 1], sides[1][0], sides[1][index + 1], sides[1][index]]:
				tool.add_vertex(corner)
		tool.generate_normals()
		_shoe_mesh = tool.commit()
	return layer(_shoe_mesh, SHOE)


## A hand, as one mesh: a palm, four fingers a little bent, and a thumb in
## front of them.
static func _hand(side: int, colour: Color, part_name: String) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	LowPoly.soft_into(tool, Transform3D(Basis.IDENTITY, Vector3(0, 0.012, 0)), Vector3(0.072, 0.062, 0.034), 0.008)
	for finger in 4:
		var across := (finger - 1.5) * 0.0178
		var far: float = [0.05, 0.058, 0.055, 0.044][finger]
		var bent := Basis(Vector3.RIGHT, -0.16 - 0.04 * finger) * Basis(Vector3.BACK, across * 2.2)
		LowPoly.finger_into(tool, Transform3D(bent, Vector3(across * -side, -0.018 - far * 0.45, 0.003)), Vector3(0.0166, far, 0.021))
	var thumb := Basis(Vector3.BACK, 0.55 * -side) * Basis(Vector3.RIGHT, -0.3)
	LowPoly.finger_into(tool, Transform3D(thumb, Vector3(-0.04 * side, 0.0, 0.011)), Vector3(0.02, 0.054, 0.022))
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.name = part_name
	node.mesh = tool.commit()
	node.material_override = LowPoly.material(colour)
	return node


func _cast_shadow(model: Node3D) -> void:
	var before := _joints.get("Shadow") as Node3D
	var shadow: Node3D
	if on_real_floor:
		shadow = GroundShadow.under("person")
		shadow.scale = Vector3(_wide, 1.0, _wide)
	else:
		shadow = LowPoly.shadow_blob(0.26 * _wide, Vector2(1.0, 0.8))
	if is_instance_valid(before) and before.get_parent() == model:
		shadow.visible = before.visible
		model.remove_child(before)
		before.queue_free()
	model.add_child(shadow)
	_joints["Shadow"] = shadow


## Home clothes and graduation gowns: the parts the doctor's outfit lacks.
func _build_outfit(hips: Node3D, torso: Node3D, width: float, main: Color) -> void:
	match outfit:
		"casual":
			# A shirt collar.
			for side: int in [-1, 1]:
				LowPoly.put(torso, LowPoly.box(Vector3(0.08, 0.035, 0.05), main.lightened(0.15)),
					Vector3(0.045 * side, 0.475, 0.085), Vector3(0.3, 0, 0.45 * side))
		"kurta":
			var tunic := LowPoly.cylinder(0.19, 0.25, 0.44, 7, main, "Tunic")
			LowPoly.put(hips, tunic, Vector3(0, -0.2, 0), Vector3.ZERO, Vector3(width, 1.0, 0.72))
			var scarf := main.darkened(0.35) if main.get_luminance() > 0.5 else Color("#F5B841")
			torso.add_child(_scarf(width, scarf))
		"theatre":
			# The gown falls to the knees and ties at the back.
			var gown := LowPoly.cylinder(0.2, 0.25, 0.5, 8, main, "Gown")
			LowPoly.put(hips, gown, Vector3(0, -0.2, 0), Vector3.ZERO, Vector3(width, 1.0, 0.74))
			LowPoly.put(torso, LowPoly.box(Vector3(0.16, 0.02, 0.02), main.darkened(0.2)), Vector3(0, 0.06, -0.125))
			# It closes at the neck, and round the waist with a tie at the side.
			LowPoly.put(torso, LowPoly.cylinder(0.066, 0.115, 0.075, 8, main.lightened(0.06), "Collar"), Vector3(0, 0.515, 0),
				Vector3.ZERO, Vector3(1.0, 1.0, 0.9))
			LowPoly.put(torso, LowPoly.cylinder(0.172, 0.17, 0.034, 8, main.darkened(0.14), "Belt"), Vector3(0, 0.05, 0),
				Vector3.ZERO, Vector3(width, 1.0, 0.7))
			for end: int in [-1, 1]:
				LowPoly.put(torso, LowPoly.box(Vector3(0.022, 0.13, 0.008), main.darkened(0.14)), Vector3(0.085 * width + 0.02 * end, -0.02, 0.112),
					Vector3(-0.06, 0, 0.16 * end))
		"gown":
			var robe := LowPoly.cylinder(0.2, 0.27, 0.6, 8, gown_colour, "Gown")
			LowPoly.put(hips, robe, Vector3(0, -0.26, 0), Vector3.ZERO, Vector3(width, 1.0, 0.78))
			var front := 0.19 * 0.64 + 0.004
			for side: int in [-1, 1]:
				var stole := LowPoly.box(Vector3(0.055, 0.5, 0.012), trim_colour, "Stole")
				LowPoly.put(torso, stole, Vector3(0.055 * side * width, 0.24, front), Vector3(0, 0, 0.08 * side))
				LowPoly.put(torso, LowPoly.box(Vector3(0.056, 0.012, 0.014), Color("#C9A15A")),
					Vector3(0.055 * side * width + 0.01 * side, 0.0, front + 0.002))


## Clothes know about chairs. Standing, a long kurta or a gown hangs straight
## down; sitting, it lies over the thighs and falls a little way down in front
## of the knees. A white coat's tails are sat on.
func _seat_clothes() -> void:
	_seated = sitting
	var tails := joint("CoatTail")
	if tails != null:
		tails.visible = not sitting
	var skirt := _j_hips.get_node_or_null("Tunic") as MeshInstance3D
	if skirt == null:
		skirt = _j_hips.get_node_or_null("Gown") as MeshInstance3D
	if skirt == null:
		return
	skirt.visible = not sitting
	var lap := _j_hips.get_node_or_null("Lap") as Node3D
	if lap == null:
		if not sitting:
			return
		lap = LowPoly.trunk([[-0.13, 0.13 * _wide, 0.07], [-0.07, 0.176 * _wide, 0.108], [0.06, 0.196 * _wide, 0.098, 0.012],
			[0.34, 0.196 * _wide, 0.09, 0.01], [0.42, 0.178 * _wide, 0.05, 0.024]], 8, Color.WHITE, "Lap")
		LowPoly.put(_j_hips, lap, Vector3(0, 0.004, 0), Vector3(PI / 2, 0, 0))
		# The hem, in front of the shins.
		var hem := LowPoly.trunk([[-0.22 if outfit == "gown" else -0.16, 0.212 * _wide, 0.1], [0.02, 0.196 * _wide, 0.088]], 8, Color.WHITE)
		LowPoly.put(lap, hem, Vector3(0, 0.334, 0), Vector3(-PI / 2, 0, 0))
		for part: MeshInstance3D in [lap, hem]:
			part.material_override = skirt.material_override
	lap.visible = sitting
	_on_lap = sitting


## The scarf with a kurta. It lies on the chest and the back all the way, so
## it's still a scarf from close by and in bed. A woman's goes across, from
## one shoulder to the other hip; a man's hangs over his shoulder.
func _scarf(width: float, colour: Color) -> MeshInstance3D:
	var way: Array = []
	var across := config.facial_hair == 0 and config.hair_style in [5, 6, 7, 8, 9, 10]
	# Up over the front edge of the shoulder, and down behind it.
	var over: Array = []
	for back: float in [0.075, 0.0, -0.075]:
		over.append([Vector3(-0.112 * width, 0.485 if back != 0.0 else 0.512, back), Vector3(-0.5, 1.0, back * 9.0)])
	if across:
		for step: Vector2 in [Vector2(-38, 0.455), Vector2(-14, 0.35), Vector2(12, 0.235), Vector2(42, 0.13), Vector2(88, 0.085),
				Vector2(138, 0.13), Vector2(168, 0.235), Vector2(194, 0.35), Vector2(218, 0.455)]:
			way.append(_on_the_chest(deg_to_rad(step.x), step.y, width))
		over.reverse()
		way.append_array(over)
		return LowPoly.strip(way, 0.1, 0.014, colour, true, "Scarf")
	for step: Vector2 in [Vector2(-42, 0.07), Vector2(-40, 0.27), Vector2(-37, 0.45)]:
		way.append(_on_the_chest(deg_to_rad(step.x), step.y, width))
	way.append_array(over)
	for step: Vector2 in [Vector2(217, 0.45), Vector2(220, 0.3), Vector2(222, 0.16)]:
		way.append(_on_the_chest(deg_to_rad(step.x), step.y, width))
	return LowPoly.strip(way, 0.095, 0.014, colour, false, "Scarf")


## Rings for LowPoly.trunk from a line of heights and widths.
static func _rings(line: Array, width: float) -> Array:
	var made: Array = []
	for step: Array in line:
		made.append([step[0], float(step[1]) * width, float(step[1]) * DEEP])
	return made


## How wide such a line is at a height.
static func _wide_at(line: Array, high: float) -> float:
	for index in line.size() - 1:
		if high <= float(line[index + 1][0]):
			return lerpf(line[index][1], line[index + 1][1], clampf(inverse_lerp(line[index][0], line[index + 1][0], high), 0.0, 1.0))
	return float(line[-1][1])


## The front of the body or the coat at a height: the flat side of the trunk.
static func _front_at(line: Array, high: float) -> float:
	return _wide_at(line, high) * DEEP * cos(PI / 8.0)


## A V of skin at the neck, with the trim that runs down to its point.
func _build_neckline(torso: Node3D, width: float, skin: Color, main: Color) -> void:
	var way: Array = []
	for step: Vector2 in [Vector2(0.385, 0.06), Vector2(0.445, 0.62), Vector2(0.49, 1.0), Vector2(0.516, 1.05)]:
		way.append([Vector3(0, step.x, _front_at(CHEST, step.x) + 0.002), Vector3(0, 0.4 if step.x > 0.44 else 0.0, 1), step.y])
	torso.add_child(LowPoly.strip(way, 0.092, 0.004, skin))
	var trim: Array = []
	for step: Vector3 in [Vector3(-0.056, 0.51, 0.0), Vector3(-0.047, 0.488, 0), Vector3(-0.03, 0.445, 0), Vector3(0.0, 0.378, 0),
			Vector3(0.03, 0.445, 0), Vector3(0.047, 0.488, 0), Vector3(0.056, 0.51, 0.0)]:
		trim.append([Vector3(step.x, step.y, _front_at(CHEST, step.y) + 0.004), Vector3(0, 0.4 if step.y > 0.44 else 0.0, 1)])
	torso.add_child(LowPoly.strip(trim, 0.016, 0.006, main.darkened(0.14), false))


## A place on the chest, at an angle from straight ahead and a height over
## the hips, and which way is out there (for LowPoly.strip).
static func _on_the_chest(turn: float, high: float, width: float) -> Array:
	var round_it := _wide_at(CHEST, high) + 0.004
	return [Vector3(sin(turn) * round_it * width, high, cos(turn) * round_it * DEEP),
		Vector3(sin(turn) / width, 0.0, cos(turn) / DEEP)]


func _build_mortarboard(head: Node3D) -> void:
	var cap := Node3D.new()
	cap.name = "Mortarboard"
	head.add_child(cap)
	_joints["Mortarboard"] = cap
	var shape: Vector3 = FACE_SCALES[config.face]
	var top := HEAD_CENTRE.y + HEAD_RADIUS * shape.y * 0.82
	var lift := 0.06 if config.hair_style in [4, 7, 11] else 0.0
	LowPoly.put(cap, LowPoly.cylinder(HEAD_RADIUS * 1.02 * shape.x, HEAD_RADIUS * 1.06 * shape.x, 0.08, 8, gown_colour),
		Vector3(0, top + lift, -0.005), Vector3(-0.12, 0, 0))
	LowPoly.put(cap, LowPoly.box(Vector3(0.36, 0.02, 0.36), gown_colour.lightened(0.04), "Board"),
		Vector3(0, top + 0.05 + lift, -0.01), Vector3(-0.12, PI / 4, 0))
	LowPoly.put(cap, LowPoly.cylinder(0.006, 0.006, 0.13, 4, Color("#C9A15A"), "Tassel"),
		Vector3(0.16, top - 0.01 + lift, 0.06))


func _build_coat(torso: Node3D, width: float, scrubs: Color) -> void:
	var coat := Node3D.new()
	coat.name = "Coat"
	torso.add_child(coat)
	_joints["Coat"] = coat
	coat.add_child(LowPoly.trunk(_rings(COAT_LINE, width), 8, COAT))
	# The open front shows the scrubs underneath, and the V of the neck.
	var open: Array = []
	for step: Vector2 in [Vector2(-0.1, 1.15), Vector2(0.2, 1.0), Vector2(0.38, 1.0), Vector2(0.452, 1.15), Vector2(0.503, 1.35), Vector2(0.53, 1.2)]:
		open.append([Vector3(0, step.x, _front_at(COAT_LINE, step.x) + 0.0015), Vector3(0, 0.5 if step.x > 0.45 else 0.0, 1), step.y])
	coat.add_child(LowPoly.strip(open, 0.07 * width, 0.003, scrubs, false))
	var skin: Array = []
	for step: Vector2 in [Vector2(0.4, 0.08), Vector2(0.452, 0.7), Vector2(0.503, 1.2), Vector2(0.532, 1.1)]:
		skin.append([Vector3(0, step.x, _front_at(COAT_LINE, step.x) + 0.0035), Vector3(0, 0.5 if step.x > 0.45 else 0.0, 1), step.y])
	coat.add_child(LowPoly.strip(skin, 0.062, 0.003, config.skin_colour(), false))
	# The collar: round the neck, over the chest, and down to the first button.
	var collar: Array = []
	for side: int in [-1, 1]:
		var half: Array = []
		for step: Array in [[0.034, 0.21, 0.35], [0.055, 0.33, 1.0], [0.074, 0.43, 1.25], [0.08, 0.492, 1.0]]:
			half.append([Vector3(float(step[0]) * side * lerpf(1.0, width, 0.6), step[1], _front_at(COAT_LINE, step[1]) + 0.007),
				Vector3(0.25 * side, 0.6 if float(step[1]) > 0.45 else 0.0, 1), step[2]])
		half.append([Vector3(0.088 * side, 0.533, 0.0), Vector3(0.7 * side, 1, 0), 0.8])
		if side > 0:
			half.reverse()
		collar.append_array(half)
		if side < 0:
			collar.append([Vector3(0, 0.537, -0.062), Vector3(0, 1, -0.7), 0.8])
	coat.add_child(LowPoly.strip(collar, 0.05, 0.01, COAT_SHADE, false))
	var front := _front_at(COAT_LINE, 0.38) + 0.004
	# The ID card hangs from a clip, and swings (BadgeSwing).
	var clip := _add_joint(coat, "BadgeSwing", Vector3(0.1 * width, 0.382, front + 0.004))
	LowPoly.put(coat, LowPoly.box(Vector3(0.018, 0.012, 0.012), METAL), Vector3(0.1 * width, 0.384, front + 0.003))
	var badge := LowPoly.box(Vector3(0.065, 0.04, 0.01), Color.WHITE, "Badge")
	LowPoly.put(clip, badge, Vector3(0, -0.022, 0.0))
	LowPoly.put(badge, LowPoly.box(Vector3(0.065, 0.01, 0.012), BADGE_TEAL), Vector3(0, 0.015, 0.001))
	# The tails: open at the front, hanging to mid-thigh, and they swing
	# (CoatTail).
	var tails := _add_joint(coat, "CoatTail", Vector3(0, -0.09, 0))
	LowPoly.put(tails, LowPoly.band(0.221, 0.236, COAT_TAIL, COAT_OPEN, TAU - COAT_OPEN, 8, COAT), Vector3.ZERO,
		Vector3.ZERO, Vector3(width, 1.0, DEEP + 0.01))


func _build_stethoscope(torso: Node3D) -> void:
	var tool := Node3D.new()
	tool.name = "Stethoscope"
	torso.add_child(tool)
	_joints["Stethoscope"] = tool
	LowPoly.put(tool, LowPoly.torus(0.1, 0.116, TUBE, 10, 4), Vector3(0, 0.49, 0.025), Vector3(0.5, 0, 0))
	# The tube and the chest piece hang from the loop, and swing.
	var hang := _add_joint(tool, "StethoSwing", Vector3(0.03, 0.44, 0.15))
	LowPoly.put(hang, LowPoly.box(Vector3(0.012, 0.12, 0.012), TUBE), Vector3(0, -0.06, 0), Vector3(0, 0, 0.1))
	LowPoly.put(hang, LowPoly.cylinder(0.024, 0.024, 0.014, 8, METAL), Vector3(0.006, -0.13, 0.002), Vector3(PI / 2, 0, 0))


func _build_head(head: Node3D) -> void:
	var skin := config.skin_colour()
	var shape: Vector3 = FACE_SCALES[config.face]
	var skull := LowPoly.painted_sphere(HEAD_RADIUS, 8, 6, _skull_paint, "Skull")
	LowPoly.put(head, skull, HEAD_CENTRE, Vector3.ZERO, shape)
	if firm_jaw():
		# Square and wide faces get a firmer jaw.
		LowPoly.put(head, layer(HeadShell.jaw(config.face, shape), skin, "Jaw"), HEAD_CENTRE)
	for side: int in [-1, 1]:
		# An ear, with its hollow.
		var ear := Vector3((HEAD_RADIUS * shape.x - 0.001) * side, 0.143, 0.004)
		var turned := Vector3(0, (PI / 2 - 0.3) * side, 0.0)
		LowPoly.put(head, LowPoly.dome(0.034, 8, skin.darkened(0.06)), ear, turned, Vector3(0.78, 1.12, 0.62))
		LowPoly.put(head, LowPoly.dome(0.017, 5, skin.darkened(0.24)), ear + Vector3(0.0125 * side, 0.002, 0.004), turned, Vector3(0.7, 1.15, 0.5))
	_build_face(head)
	_build_hair(head)
	_build_facial_hair(head)
	_build_glasses(head)


## Colours one face of the skull: hair above the hairline, skin below it.
## Hair is painted on so no skin ever shows through gaps under the hair.
func _skull_paint(direction: Vector3) -> Color:
	var skin := config.skin_colour()
	if config.covers_hair():
		return skin
	var hair := config.hair_colour_value()
	if AvatarConfig.HAIR_STYLES[config.hair_style] == "Buzz cut":
		hair = hair.lerp(skin, 0.3)
	# Well inside the cut that lies over it (HeadShell), so that it only shows
	# where a theatre cap has pushed the hair flat.
	var line := 0.35
	if direction.z > 0.1:
		line = 0.9
	elif direction.z < -0.35:
		line = -0.3
	return hair if direction.y > line else skin


## The depth of the head's front surface at a point on the face.
func _face_depth(x: float, y: float) -> float:
	var shape: Vector3 = FACE_SCALES[config.face]
	var nx := x / (HEAD_RADIUS * shape.x)
	var ny := (y - HEAD_CENTRE.y) / (HEAD_RADIUS * shape.y)
	return HEAD_CENTRE.z + HEAD_RADIUS * shape.z * sqrt(maxf(0.0, 1.0 - nx * nx - ny * ny)) - 0.008


## The same for the head as it is drawn: flat pieces between its corners, with
## an edge down the middle of the face. For what lies right on the skin.
func _skin_depth(x: float, y: float) -> float:
	var shape: Vector3 = FACE_SCALES[config.face]
	var high := (y - HEAD_CENTRE.y) / (HEAD_RADIUS * shape.y)
	# The skull (LowPoly.painted_sphere) has 7 bands from top to bottom.
	var band := clampf(acos(clampf(high, -1.0, 1.0)) / PI * 7.0, 0.0, 6.999)
	var upper := floorf(band) * PI / 7.0
	var lower := upper + PI / 7.0
	var part := inverse_lerp(cos(upper), cos(lower), high)
	var round_it := lerpf(sin(upper), sin(lower), part)
	return HEAD_CENTRE.z + HEAD_RADIUS * shape.z * (round_it - absf(x) / (HEAD_RADIUS * shape.x) * (1.0 - cos(PI / 4)) / sin(PI / 4))


func _build_face(head: Node3D) -> void:
	var old := head.get_node_or_null("Face")
	if old != null:
		head.remove_child(old)
		old.free()
	_eyes.clear()
	_blinking = false
	var face := Node3D.new()
	face.name = "Face"
	head.add_child(face)
	_joints["Face"] = face
	var skin := config.skin_colour()
	var eye: Vector4 = EYE_SHAPES[config.eyes]
	var brow: Vector3 = BROW_STYLES[config.brows]
	var nose: Vector3 = NOSE_STYLES[config.nose]
	var feel: Dictionary = MOODS[mood]
	var brow_colour := config.facial_hair_colour().darkened(0.25)
	if brow_colour.get_luminance() > 0.45:
		brow_colour = brow_colour.darkened(0.45)

	for side: int in [-1, 1]:
		var x := eye.z * side
		var eye_y := 0.15
		var holder := Node3D.new()
		holder.name = "Eye" + ("L" if side < 0 else "R")
		LowPoly.put(face, holder, Vector3(x, eye_y, _face_depth(x, eye_y)))
		LowPoly.put(holder, LowPoly.dome(0.022, 10, EYE_DARK), Vector3.ZERO, Vector3.ZERO,
			Vector3(eye.x, eye.y, 0.6))
		LowPoly.put(holder, LowPoly.sphere(0.0068 * eye.w, Color.WHITE, 5, 1), Vector3(0.008, (0.008 if mood != AvatarConfig.Mood.TIRED else -0.005) * eye.y, 0.0165))
		_eyes.append(holder)
		if mood == AvatarConfig.Mood.TIRED:
			# Lids, half way down.
			LowPoly.put(holder, LowPoly.dome(0.0255, 6, skin.darkened(0.09), true), Vector3(0, 0.002, 0.001), Vector3.ZERO, Vector3(eye.x, eye.y, 0.66))
		var brow_y: float = 0.2 + float(feel["lift"])
		var points := PackedVector2Array([Vector2(-brow.x / 2, 0), Vector2(0, brow.z), Vector2(brow.x / 2, 0)])
		var brow_node := LowPoly.ribbon(points, brow.y, brow_colour, false, "Brow" + ("L" if side < 0 else "R"))
		LowPoly.put(face, brow_node, Vector3(x, brow_y, _face_depth(x, brow_y) + 0.004),
			Vector3(0, 0.12 * side, -feel["brow"] * side))

	var tip := _face_depth(0, 0.115)
	LowPoly.put(face, LowPoly.cylinder(0.0, nose.x, nose.y, 4, skin.darkened(0.1), "Nose"),
		Vector3(0, 0.118, tip + nose.z * 0.3), Vector3(-0.35, PI / 4, 0), Vector3(1, 1, nose.z / nose.x))

	var mouth_y := 0.072
	var mouth_z := _face_depth(0, mouth_y) + 0.003
	var mouth_points := PackedVector2Array(feel["mouth"])
	if mouth_points.is_empty():
		# An O of surprise.
		_mouth = LowPoly.dome(0.0165, 10, MOUTH)
		_mouth.name = "Mouth"
		LowPoly.put(face, _mouth, Vector3(0, mouth_y - 0.002, _skin_depth(0, mouth_y) - 0.001), Vector3(0.25, 0, 0), Vector3(0.82, 1.15, 0.24))
		return
	# It follows the face, which has an edge down its middle.
	var way: Array = []
	for index in mouth_points.size():
		var at := mouth_points[index]
		if index > 0 and mouth_points.size() == 2:
			way.append([Vector3(0, at.y, _skin_depth(0, mouth_y + at.y) - mouth_z + 0.002), Vector3.BACK])
		var corner := index == 0 or index == mouth_points.size() - 1
		way.append([Vector3(at.x, at.y, _skin_depth(at.x, mouth_y + at.y) - mouth_z + 0.002), Vector3.BACK, 0.55 if corner else 1.0])
	_mouth = LowPoly.strip(way, 0.0105, 0.0025, MOUTH, false, "Mouth")
	LowPoly.put(face, _mouth, Vector3(0, mouth_y, mouth_z))


func _build_hair(head: Node3D) -> void:
	var hair := Node3D.new()
	hair.name = "Hair"
	head.add_child(hair)
	_joints["Hair"] = hair
	var colour := config.hair_colour_value()
	var shape: Vector3 = FACE_SCALES[config.face]
	var centre := HEAD_CENTRE
	var style: String = AvatarConfig.HAIR_STYLES[config.hair_style]
	if style == "Buzz cut":
		colour = colour.lerp(config.skin_colour(), 0.3)
	var cut := HeadShell.hair(style, config.face, shape)
	if cut != null:
		LowPoly.put(hair, layer(cut, colour, "Cut"), centre)
	match style:
		"Long":
			var at := Vector3(0, 0.04, -0.12)
			var sheet := _add_joint(hair, "HairSwing", centre + at)
			sheet.add_child(layer(HeadShell.fall(config.face, shape, at), colour))
		"Ponytail":
			var tail := _add_joint(hair, "HairSwing", centre + Vector3(0, 0.075, -0.165 * shape.z))
			tail.add_child(LowPoly.rope([[Vector3(0, -0.004, 0.012), 0.03], [Vector3(0, 0.004, -0.022), 0.03]], 5, HAIR_TIE))
			tail.add_child(LowPoly.rope([[Vector3(0, 0.0, -0.012), 0.024], [Vector3(0, 0.012, -0.045), 0.04],
				[Vector3(0, -0.035, -0.086), 0.048], [Vector3(0, -0.14, -0.086), 0.038], [Vector3(0, -0.25, -0.046), 0.006]], 6, colour))
		"Bun":
			var up := Vector3(0, 0.88, -0.48)
			var foot := centre + Vector3(0, 0.148, -0.094)
			hair.add_child(LowPoly.rope([[foot - up * 0.012, 0.05], [foot + up * 0.014, 0.048]], 7, HAIR_TIE))
			hair.add_child(LowPoly.rope([[foot + up * 0.008, 0.036], [foot + up * 0.026, 0.074], [foot + up * 0.052, 0.062],
				[foot + up * 0.06, 0.066], [foot + up * 0.084, 0.032]], 7, colour))
		"Braid":
			# Two links: the top of the braid and its end swing on their own.
			var top := _add_joint(hair, "HairSwing", centre + Vector3(0, 0.02, -0.165 * shape.z))
			var end := _add_joint(top, "HairTip", Vector3(0, -0.195, -0.03))
			top.add_child(_plait(Vector3(0, 0.02, 0.0), Vector3(0, -0.195, -0.03), 0.043, 0.035, 4, colour))
			end.add_child(_plait(Vector3(0, 0.0, 0.0), Vector3(0, -0.11, 0.0), 0.035, 0.026, 2, colour))
			end.add_child(LowPoly.rope([[Vector3(0, -0.108, 0), 0.021], [Vector3(0, -0.126, 0.001), 0.021]], 5, HAIR_TIE))
			end.add_child(LowPoly.rope([[Vector3(0, -0.124, 0.001), 0.017], [Vector3(0, -0.15, 0.004), 0.026],
				[Vector3(0, -0.185, 0.01), 0.004]], 5, colour))
		"Headscarf":
			# Round the neck and over the shoulders.
			var broad := maxf(BODY_WIDTHS[config.body] * 0.95, 1.0)
			hair.add_child(LowPoly.trunk([[-0.14, 0.262 * broad, 0.19 * broad, -0.012], [-0.068, 0.266 * broad, 0.194 * broad, -0.012],
				[-0.012, 0.226 * broad, 0.178, -0.012], [0.045, 0.165, 0.15, -0.012], [0.1, 0.14, 0.12, -0.012]], 10, colour))


## A layer over the head (HeadShell) in one colour.
static func layer(mesh: Mesh, colour: Color, part_name: String = "") -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = LowPoly.material(colour)
	if not part_name.is_empty():
		made.name = part_name
	return made


## A length of braid: strands crossing over, so it goes thick and thin and a
## little from side to side.
static func _plait(from: Vector3, to: Vector3, thick: float, thin: float, turns: int, colour: Color) -> MeshInstance3D:
	var way: Array = []
	for step in turns * 2 + 1:
		var part := float(step) / (turns * 2)
		var at := from.lerp(to, part)
		if step % 2 == 1:
			at.x += 0.009 * (1.0 if step % 4 == 1 else -1.0)
		way.append([at, lerpf(thick, thin, part) * (1.0 if step % 2 == 1 else 0.68)])
	return LowPoly.rope(way, 5, colour)


## The beard this face wears: how thick at the cheeks, and at the chin.
func beard_size() -> Vector2:
	return {1: STUBBLE, 4: SHORT_BEARD, 5: FULL_BEARD}.get(config.facial_hair, Vector2.ZERO)


## Square and wide faces have a firmer jaw (HeadShell.jaw).
func firm_jaw() -> bool:
	return config.face == 2 or config.face == 5


## How far forward a beard reaches at a height on the face's centre line, so
## a mask can hang over it. -1 when there is no beard there.
func _beard_front(y: float) -> float:
	var size := beard_size()
	if config.facial_hair < 4:
		return -1.0
	var front := HeadShell.beard_front(FACE_SCALES[config.face], size.x, size.y, y - HEAD_CENTRE.y)
	return front + HEAD_CENTRE.z if front > 0.0 else -1.0


func _build_facial_hair(head: Node3D) -> void:
	if config.facial_hair == 0:
		return
	var beard := Node3D.new()
	beard.name = "FacialHair"
	head.add_child(beard)
	_joints["FacialHair"] = beard
	var colour := config.facial_hair_colour()
	var shape: Vector3 = FACE_SCALES[config.face]
	var firm := firm_jaw()
	var size := beard_size()
	match config.facial_hair:
		1:
			var stubble := config.skin_colour().lerp(colour, 0.35)
			LowPoly.put(beard, layer(HeadShell.beard(config.face, shape, size.x, size.y, firm), stubble, "Beard"), HEAD_CENTRE)
			return
		3:
			LowPoly.put(beard, layer(HeadShell.beard(config.face, shape, 0.012, 0.026, firm, 14.0), colour, "Beard"), HEAD_CENTRE)
		4, 5:
			LowPoly.put(beard, layer(HeadShell.beard(config.face, shape, size.x, size.y, firm), colour, "Beard"), HEAD_CENTRE)
	# The moustache lies on the lip and comes down at the corners.
	var way: Array = []
	for step: Vector3 in [Vector3(-0.052, 0.077, 0.35), Vector3(-0.034, 0.089, 0.95), Vector3(-0.012, 0.095, 1.1), Vector3(0.0, 0.092, 0.95),
			Vector3(0.012, 0.095, 1.1), Vector3(0.034, 0.089, 0.95), Vector3(0.052, 0.077, 0.35)]:
		way.append([Vector3(step.x, step.y, _face_depth(step.x, step.y) + 0.007), Vector3(step.x * 2.0, -0.1, 1.0), step.z])
	beard.add_child(LowPoly.strip(way, 0.023, 0.011, colour, false))


func _build_glasses(head: Node3D) -> void:
	if config.glasses == 0:
		return
	var glasses := Node3D.new()
	glasses.name = "Glasses"
	head.add_child(glasses)
	_joints["Glasses"] = glasses
	var eye: Vector4 = EYE_SHAPES[config.eyes]
	var style: String = AvatarConfig.GLASSES[config.glasses]
	var depth := _face_depth(eye.z, 0.15) + 0.014
	for side: int in [-1, 1]:
		var centre := Vector3(eye.z * side, 0.15, depth)
		match style:
			"Round":
				LowPoly.put(glasses, LowPoly.torus(0.026, 0.032, FRAME, 8, 4), centre, Vector3(PI / 2, 0, 0))
			"Square":
				_square_lens(glasses, centre, 0.028, Vector3(1.0, 1.0, 0.9))
			"Wide":
				_square_lens(glasses, centre, 0.024, Vector3(1.45, 1.0, 0.85))
			"Half-rim":
				LowPoly.put(glasses, LowPoly.box(Vector3(0.062, 0.009, 0.009), FRAME), centre + Vector3(0, 0.016, 0))
			"Big round":
				LowPoly.put(glasses, LowPoly.torus(0.034, 0.041, FRAME, 10, 4), centre, Vector3(PI / 2, 0, 0))
		# The arms leave the lenses and lie along the head, all the way back
		# to the ears.
		var temple_x: float = HEAD_RADIUS * FACE_SCALES[config.face].x * 0.93
		var lens_edge := eye.z + 0.03
		var way: Array = []
		for part: float in [0.0, 0.45, 0.8, 1.0]:
			var x := lerpf(lens_edge, temple_x, part)
			var z := lerpf(depth - 0.006, _face_depth(x, 0.156) + 0.005, minf(part * 2.0, 1.0))
			way.append([Vector3(x * side, 0.156, z), Vector3(x * side, 0.0, maxf(z, 0.02))])
		way.append([Vector3((temple_x + 0.012) * side, 0.158, 0.0), Vector3(side, 0, 0)])
		glasses.add_child(LowPoly.strip(way, 0.011, 0.005, FRAME))
	LowPoly.put(glasses, LowPoly.box(Vector3(eye.z * 2 - 0.06, 0.007, 0.007), FRAME), Vector3(0, 0.155, depth))


## A square lens frame: a four-sided ring turned to face forward.
func _square_lens(glasses: Node3D, centre: Vector3, size: float, stretch: Vector3) -> void:
	var holder := Node3D.new()
	LowPoly.put(glasses, holder, centre, Vector3(PI / 2, 0, 0), stretch)
	LowPoly.put(holder, LowPoly.torus(size, size + 0.006, FRAME, 4, 4), Vector3.ZERO, Vector3(0, PI / 4, 0))


func _find_joints() -> void:
	_j_hips = joint("Hips")
	_j_torso = joint("Torso")
	_j_head = joint("Head")
	_j_shadow = joint("Shadow")
	_j_hip_l = joint("HipL")
	_j_hip_r = joint("HipR")
	_j_knee_l = joint("KneeL")
	_j_knee_r = joint("KneeR")
	_j_shoulder_l = joint("ShoulderL")
	_j_shoulder_r = joint("ShoulderR")
	_j_elbow_l = joint("ElbowL")
	_j_elbow_r = joint("ElbowR")


func _add_joint(parent: Node3D, joint_name: String, position: Vector3, rotation: Vector3 = Vector3.ZERO) -> Node3D:
	var node := LowPoly.joint(parent, joint_name, position, rotation)
	_joints[joint_name] = node
	return node


## Poses the body for a point in the walk cycle. walk is 0 (still) to 1.
## Deterministic, so screenshots and tests can ask for an exact pose.
func set_pose(phase: float, walk: float, breath: float = 0.0) -> void:
	var hips := _j_hips
	if hips == null:
		return
	var swing := sin(phase)
	_j_shadow.visible = not sitting and not lying and ragdoll == null
	if sitting != _seated:
		_seat_clothes()
	if sitting:
		_j_hip_l.rotation.x = -1.5
		_j_hip_r.rotation.x = -1.5
		_j_knee_l.rotation.x = 1.5
		_j_knee_r.rotation.x = 1.5
		hips.position.y = 0.48
	else:
		_j_hip_l.rotation.x = -swing * 0.5 * walk
		_j_hip_r.rotation.x = swing * 0.5 * walk
		_j_knee_l.rotation.x = maxf(0.0, swing) * 0.75 * walk
		_j_knee_r.rotation.x = maxf(0.0, -swing) * 0.75 * walk
		hips.position.y = HIP_HEIGHT + absf(cos(phase)) * 0.028 * walk
	_j_shoulder_l.rotation.x = swing * 0.42 * walk
	_j_shoulder_r.rotation.x = -swing * 0.42 * walk
	# Hands rest beside the legs. Where the cloth is wide they'd be under it,
	# so they lie on top.
	var elbow := (-1.28 if _on_lap and _wide > 1.05 else -0.9) if sitting else -0.2 - 0.25 * walk
	_j_elbow_l.rotation.x = elbow
	_j_elbow_r.rotation.x = elbow
	var torso := _j_torso
	torso.scale = Vector3(1.0, 1.0 + breath * 0.012, 1.0 + breath * 0.008)
	torso.rotation.x = 0.05 * walk
	_j_head.rotation.x = -0.04 * walk + breath * 0.012


## The gesture an arm should take now: the active gesture's pose for that arm,
## the holding pose when the hand has a prop, or null to hang loose.
func _arm_goal(side: String) -> Variant:
	# Nobody waves with a baby in their arms.
	if held() in Props.IN_ARMS:
		return CRADLE
	var move: Dictionary = GESTURES.get(gesture, {})
	if move.has(side):
		return move[side]
	if move.has("R") and side == "L" and held("L").is_empty():
		return null
	if not held(side).is_empty():
		return GESTURES["hold"]["R"]
	return null


## Layers gestures, head movement and gaze over the walk/idle pose.
func _update_upper(delta: float, snap: bool = false) -> void:
	var hips := _j_hips
	if hips == null:
		return
	var rate := 1.0 if snap else 1.0 - exp(-delta * 8.0)
	var move: Dictionary = GESTURES.get(gesture, {})
	var t := _gesture_clock
	var speaking := talking and _since_syllable < 0.45
	for side: String in ["L", "R"]:
		var sign := -1.0 if side == "L" else 1.0
		var goal: Variant = _arm_goal(side)
		var now: Array = _arm_now[side]
		if goal != null:
			for index in 6:
				now[index] = lerpf(now[index], float(goal[index]), rate)
		_arm_weight[side] = lerpf(_arm_weight[side], 1.0 if goal != null else 0.0, rate)
		var weight: float = _arm_weight[side]
		var arm: Array = now.duplicate()
		if goal != null and move.has(side) and held() not in Props.IN_ARMS:
			if speaking and move.has("beat"):
				arm[3] += sin(t * 6.5 + (0.0 if side == "R" else 1.7)) * float(move["beat"])
				arm[0] += sin(t * 3.3) * float(move["beat"]) * 0.3
			if move.has("swing"):
				arm[5] += sin(t * 9.0) * float(move["swing"])
			if move.has("clap"):
				arm[2] -= (sin(t * 11.0) * 0.5 + 0.5) * 0.14
			if move.has("bounce"):
				arm[2] += sin(t * 7.0) * 0.12
		var shoulder := _j_shoulder_l if side == "L" else _j_shoulder_r
		var elbow := _j_elbow_l if side == "L" else _j_elbow_r
		shoulder.rotation = Vector3(
			lerpf(shoulder.rotation.x, arm[0], weight),
			lerpf(0.0, arm[1] * sign, weight),
			lerpf(ARM_REST[2] * sign, arm[2] * sign, weight))
		elbow.rotation = Vector3(
			lerpf(elbow.rotation.x, arm[3], weight),
			lerpf(0.0, arm[4] * sign, weight),
			lerpf(0.0, arm[5] * sign, weight))
	# Shrugs lift the shoulders; cheering bounces on the toes.
	_shrug = lerpf(_shrug, float(move.get("shrug", 0.0)), rate)
	_j_shoulder_l.position.y = 0.46 + 0.035 * _shrug
	_j_shoulder_r.position.y = 0.46 + 0.035 * _shrug
	if move.has("bounce") and not sitting:
		hips.position.y += absf(sin(t * 7.0)) * 0.035
	# Gaze: the head turns towards the target and the chest follows a little.
	var goal_look := Vector2.ZERO
	if _look_target != null and is_inside_tree():
		var local: Vector3 = global_transform.affine_inverse() * (_look_target as Vector3)
		var eye_height := (1.08 if sitting else 1.5) * (HEIGHT_SCALES[config.height] as float)
		if lying:
			# On a pillow the head only turns to the side, it doesn't nod.
			eye_height = local.y
		var flat := Vector2(local.x, local.z)
		if flat.length() > 0.05:
			var turn := 0.8 if lying else 1.15
			goal_look.x = clampf(atan2(local.x, local.z), -turn, turn)
			goal_look.y = clampf(-atan2(local.y - eye_height, flat.length()), -0.45, 0.45)
	_look = goal_look if snap else _look.lerp(goal_look, 1.0 - exp(-delta * 6.0))
	var head := _j_head
	var nod := 0.0
	var shake := 0.0
	var tilt := float(move.get("tilt", 0.0))
	match head_gesture:
		"nod":
			nod = sin(_head_clock * TAU * 2.2) * 0.17 * clampf(1.0 - _head_clock / 0.95, 0.0, 1.0)
		"shake":
			shake = sin(_head_clock * TAU * 2.4) * 0.3 * clampf(1.0 - _head_clock / 1.1, 0.0, 1.0)
		"tilt":
			tilt += 0.16
		"down":
			nod = 0.3
		"up":
			nod = -0.3
	if listening and head_gesture.is_empty():
		nod += maxf(0.0, sin(_clock * 2.2)) * maxf(0.0, sin(_clock * 0.71)) * 0.09
	if speaking:
		nod += sin(_clock * 8.5) * 0.03
	head.rotation.x += nod + _look.y
	head.rotation.y = _look.x * 0.75 + shake
	head.rotation.z = tilt
	_j_torso.rotation.y = _look.x * 0.25 + twist


func _process(delta: float) -> void:
	_clock += delta
	_gesture_clock += delta
	_head_clock += delta
	_since_syllable += delta
	_shown_moving = move_toward(_shown_moving, moving, delta * 4.0)
	_walk_phase = fmod(_walk_phase + delta * TAU * (0.6 + 1.0 * _shown_moving), TAU)
	_mouth_open = move_toward(_mouth_open, 0.0, delta * 7.0)
	# The clocks keep running, so whoever walks back into view is mid-stride
	# where they should be; only the posing waits.
	if not _on_screen():
		_owed += delta
		return
	delta += _owed
	_owed = 0.0
	if at_rest:
		_lie_at_rest()
		return
	if unconscious:
		_show_unconscious()
	if ragdoll != null:
		return
	if poser != null:
		poser.before(delta)
	set_pose(_walk_phase, _shown_moving, sin(_clock * 1.9) * (1.0 - _shown_moving))
	_update_upper(delta)
	if poser != null:
		poser.after(delta)
	var blink := unconscious or (blink_every > 0.0 and fmod(_clock, blink_every) < 0.12)
	if blink != _blinking:
		_blinking = blink
		for eye in _eyes:
			if is_instance_valid(eye):
				eye.scale.y = 0.15 if blink else 1.0
	if _mouth != null and is_instance_valid(_mouth):
		var open := _mouth_open
		if talking and _since_syllable > 0.6:
			# Talking without being heard: the mouth keeps going.
			open = absf(sin(_clock * 14.0))
		_mouth.scale.y = 1.0 + open * 1.5


## Once is enough: they stay as they are.
func _lie_at_rest() -> void:
	if _rested:
		return
	_rested = true
	set_mood(maxi(0, MOODS.find("calm")))
	set_gesture("")
	_look = Vector2.ZERO
	set_pose(0.0, 0.0)
	_update_upper(0.0, true)
	_show_unconscious()
	if _mouth != null and is_instance_valid(_mouth):
		_mouth.scale.y = 1.0


## Eyes shut and the mouth a little open, for someone out cold.
func _show_unconscious() -> void:
	_blinking = true
	for eye in _eyes:
		if is_instance_valid(eye):
			eye.scale.y = 0.15
	if _mouth != null and is_instance_valid(_mouth):
		_mouth.scale.y = 1.4


## Somebody standing right in front of the camera during a talk they have no
## part in isn't drawn: all anyone would see is the back of a head, over a
## corner of the picture. within: how near is too near, in metres (0: never).
func keep_clear(camera: Camera3D, within: float) -> void:
	var near := within > 0.0 and not lying and not sitting and (global_transform * Vector3(0.0, 1.45, 0.0)).distance_to(camera.global_position) < within
	if near == _clear:
		return
	_clear = near
	for node in find_children("*", "VisualInstance3D", true, false):
		(node as VisualInstance3D).layers = 0 if near else 1


## Whether anyone could see this character now. A busy ward holds sixty of
## them and most stand behind the camera or round a corner; posing those is
## wasted work. With no camera (tests, tools) everyone counts as seen.
func _on_screen() -> bool:
	if not is_visible_in_tree():
		return false
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return true
	var frame := Engine.get_process_frames()
	var id := camera.get_instance_id()
	if frame != _frustum_frame or id != _frustum_camera:
		_frustum_frame = frame
		_frustum_camera = id
		_frustum_planes.assign(camera.get_frustum())
	var chest := global_transform * Vector3(0.0, 1.0, 0.0)
	for plane in _frustum_planes:
		if plane.distance_to(chest) > REACH:
			return false
	return true

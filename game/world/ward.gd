class_name Ward
extends Node3D
## Days 4 to 8: a week on the surgical ward. Then, eight months later,
## Days 9 to 13 as a Junior Resident (their beats are in WardStory), with
## operations in the theatre and meetings in the seminar room, and quiet
## days after the last story day.
##
## Each day is a list of beats (DAYS): a conversation, somewhere to walk
## to, work with a patient (take a history, examine them, read an X-ray)
## and a conversation after. Who lies in which bed follows the story so far:
## what the doctor agreed with the administrator about beds, who got the
## side room, whether the rider was treated. Day 6 is a night on call. Day 8
## ends with the review and the promotion to Junior Resident.
##
## Floor: x runs from the X-ray viewer's wall (left) past six beds to the
## side room and the door (right); z from the back wall (-4) towards the
## camera (+4). The theatre and the seminar room are built far below the
## ward (THEATRE_AT, SEMINAR_AT) and shown only while the story is in them.
## Time passes only through update().
##
## Casualty (from Day 4) is through the ward's door, built far below too
## (CASUALTY_AT). Patients keep walking in all day (ShiftSim, ShiftDay);
## the doctor can go down between story beats, see people in its four
## cubicles and come back. While the doctor is free (walking, or standing
## about) the hospital clock runs (CLOCK_RATE); talking, a task or a menu
## stops it, and every piece of work on a patient costs fixed minutes. A
## story beat paged and left waiting more than LATE_AFTER minutes is late,
## and costs a little of the day's XP. Once the story is done, the day ends
## when the doctor hands over at the nurses' station.

signal save_requested
signal menu_choice(choice: String)
signal day_finished

const ACTIONS := ["arrive", "leave", "put", "card", "page", "room"]
const WALK_SPEED := 1.8
## How far the walking camera may lean from the doctor towards the next place.
const LEAN_MOST := 3.0
## How long the camera looks at the crowd after the crisis card.
const CROWD_MOMENT := 2.6
## Where the camera sits and looks for the crowd at the door.
const CROWD_VIEW := [Vector3(2.4, 3.2, 5.4), Vector3(6.8, 0.9, 1.3)]
const PEOPLE_SPEED := 1.5
const FIRST_DAY := 4
const NIGHT_DAY := 6
const REVIEW_DAY := 8
## The review conversation on each review day.
const REVIEWS := {8: "review", 13: "review_senior", 18: "review_surgeon", 23: "review_hod", 27: "board_vote"}
## Experience for an operation, by outcome, plus this much per star.
const OP_XP := {"won": 120, "struggled": 80, "failed": 40}
const OP_XP_PER_STAR := 10
## The theatre's table and the seminar room, out of sight below the ward.
const THEATRE_AT := Vector3(0, -40, 0)
const SEMINAR_AT := Vector3(0, -80, 0)
## Straight below the ward: only the height differs (see CasualtyRoom).
const CASUALTY_AT := Vector3(0, -120, 0)
## The corridor to the lifts, for trolley runs (stage 30).
const CORRIDOR_AT := Vector3(0, -160, 0)
## The rooms the long stories go to (StoryRoom), further down still.
const ROOMS_AT := Vector3(0, -200, 0)
## Hospital minutes that pass each real second while the doctor is free.
const CLOCK_RATE := 0.5
## A story beat may wait this many hospital minutes after its page.
const LATE_AFTER := 60
## The day's XP each late beat costs, and the least a day pays.
const LATE_XP := 10
const LEAST_SHIFT_XP := 60
## Rows on casualty's board (the rest are counted in its title).
const BOARD_ROWS := 4
## Seconds between casualty's messages, and how many may wait.
const TOAST_GAP := 3.2
const TOAST_QUEUE := 3
## Experience for a day's work, on top of each task's.
const SHIFT_XP := 120
## Each task gives this much experience plus half its score.
const TASK_XP := 20
## How close to a place a tap on the floor, or a walk, counts as going there.
const NEAR_TAP := 1.2
const NEAR_ARRIVE := 1.1
## The review gives at least this much, and always enough for the promotion.
const REVIEW_XP := 150
const DAY_END_DELAY := 3.4
const NIGHT_START := 20 * 60
## 02:10 the next morning, still on the night's clock.
const NIGHT_LATE := 26 * 60 + 10

## Beds: id -> [where, turn about y, label]. The trolley stands in the
## admissions bay with its head towards the door.
const BEDS := {
	"bed1": [Vector3(-7.0, 0, -2.85), 0.0, "Bed 1"],
	"bed2": [Vector3(-4.8, 0, -2.85), 0.0, "Bed 2"],
	"bed3": [Vector3(-2.6, 0, -2.85), 0.0, "Bed 3"],
	"bed4": [Vector3(-0.4, 0, -2.85), 0.0, "Bed 4"],
	"bed5": [Vector3(1.8, 0, -2.85), 0.0, "Bed 5"],
	"bed6": [Vector3(4.0, 0, -2.85), 0.0, "Bed 6"],
	"side": [Vector3(7.95, 0, -2.75), 0.0, "Side room"],
	"trolley": [Vector3(-5.2, 0, 1.75), -PI / 2, "Admissions"],
}
const DESK := Vector3(1.6, 0, 1.45)
## Somebody this near a bed has come to it.
const BY_THE_BED := 2.2
const LIGHTBOX := Vector3(-8.8, 0, -0.35)
## Inside the end walls (at x -9.1 and 9.5), where a talk camera can stand.
const ROOM_MIN_X := -8.8
const ROOM_MAX_X := 9.2
const DOOR := Vector3(8.7, 0, 1.0)
## Mrs. Raman on the wall (Day 5).
const STORY_DEATH := {"full": "Saroja Raman", "age": 78, "what": "Heart failure after a heart attack", "fault": "nobody"}
## Where the wall of names hangs, by the desk (its tag sits here).
const WALL_SPOT := Vector3(0.4, 1.9, 1.45)
const FAMILY := Vector3(6.9, 0, 2.7)

## The days. A beat can have:
##   "id"     its name (also the HUD row's key)
##   "row"    the line in the HUD's task list ("" or none: no row)
##   "if"     a story flag it needs ("!flag" for not set)
##   "go"     where to walk first: a bed id, "desk" or "lightbox"
##   "talk"   the conversation on arrival, and "with" who it is with
##   "tasks"  [[task id, case id], ...] played in turn
##   "after"  the conversation after the tasks
##   "coach"  who coaches the tasks (default Dr. Iyer)
##   "page"   the pager's message while walking there
##   "card"   [title, line]: a moment passing (the night's 02:10)
const DAYS := {
	4: [
		{"id": "handover", "talk": "handover", "with": "grace"},
		{"id": "rohit", "row": "See Rohit in bed 1", "go": "bed1", "talk": "rohit_round", "with": "rohit",
			"page": "Dr. Iyer: Bed one first. Your patient, your round."},
		{"id": "lakshmi", "row": "Admit the new patient", "go": "trolley", "talk": "lakshmi_arrive", "with": "lakshmi",
			"tasks": [["history", "lakshmi_history"], ["exam", "lakshmi_exam"]], "after": "lakshmi_after",
			"page": "Priya: New admission in the bay. Pain under the ribs."},
		{"id": "arjun", "row": "Lakshmi's son is calling", "go": "bed2", "talk": "arjun_call", "with": "lakshmi",
			"page": "Priya: Bed two's son on video. From Dubai. He's loud."},
		{"id": "beds", "row": "Mr. Malhotra wants a word", "go": "desk", "talk": "malhotra_beds", "with": "malhotra",
			"page": "Grace: The administrator is at my desk. Asking for you."},
	],
	5: [
		{"id": "morning", "talk": "day5_morning", "with": "iyer"},
		{"id": "saroja", "row": "Bed 6: Mrs. Raman", "go": "bed6", "talk": "saroja_round", "with": "saroja",
			"page": "Dr. Iyer: Bed six came in at four. Mrs. Raman. Go and sit with her a minute. Just sit."},
		{"id": "kunal", "row": "A VIP in admissions", "go": "trolley", "talk": "kunal_arrive", "with": "kunal",
			"tasks": [["exam", "kunal_exam"]], "after": "kunal_room",
			"page": "Priya: Admissions. He says his uncle is a minister."},
		{"id": "aarav", "row": "Read Aarav's X-ray", "go": "lightbox", "talk": "aarav_arrive", "with": "leela",
			"tasks": [["scan", "aarav_scan"]], "after": "aarav_after",
			"page": "Dr. Iyer: Lightbox. Leela Thomas is back, with Aarav."},
		# The week's first death: nobody could have stopped it (stage 25).
		{"id": "saroja_end", "row": "Bed 6. Now.", "go": "bed6", "talk": "saroja_son", "with": "venkat",
			"put": [["saroja", "bed6:rest"], ["priya", "bed6:other"]], "put_end": [["saroja", "off"], ["venkat", "off"], ["priya", "off"]],
			"page": "Priya: Bed six. Now. Please."},
		{"id": "saroja_wall", "row": "Dr. Iyer, at the desk", "go": "desk", "talk": "saroja_wall", "with": "iyer",
			"put": [["iyer", "desk:left"]], "page": "Dr. Iyer: Desk. Five minutes. Bring nothing."},
	],
	6: [
		{"id": "night", "talk": "night_start", "with": "sethi"},
		{"id": "banerjee", "row": "Night round: Mrs. Banerjee", "go": "banerjee", "talk": "banerjee_night", "with": "banerjee",
			"page": "Priya: Mrs. Banerjee can't sleep. She's asking for the doctor."},
		{"id": "late", "card": ["02:10", "The ward is asleep. Then the doors bang open."]},
		{"id": "rider", "row": "Emergency in admissions", "go": "trolley", "talk": "rider_arrive", "with": "rider",
			"tasks": [["exam", "rider_exam"]], "after": "rider_after", "coach": "priya", "music": "emergency",
			"page": "Priya: ADMISSIONS. NOW. He's bleeding."},
		{"id": "three_am", "walk": "night", "at": NIGHT_LATE + 54, "minutes": 12},
	],
	7: [
		{"id": "morning", "talk": "day7_morning", "with": "iyer"},
		{"id": "salim", "row": "See Salim in bed 4", "if": "rider_treated", "go": "bed4", "talk": "salim_morning",
			"with": "salim", "page": "Priya: Bed four is awake. He keeps asking for the night doctor."},
		{"id": "joseph", "row": "Mr. Fernandes in bed 6", "go": "bed6", "talk": "joseph_arrive", "with": "joseph",
			"tasks": [["exam", "joseph_exam"]], "after": "joseph_family",
			"page": "Dr. Iyer: Bed six. Bring patience. His children are here."},
		{"id": "rao", "row": "Dr. Rao's round", "go": "desk", "talk": "rao_round", "with": "rao",
			"page": "Grace: Dr. Rao and Mr. Malhotra. At my desk. Both of them. Hurry."},
	],
	8: [
		{"id": "letters", "talk": "letters", "with": "grace"},
		{"id": "review", "row": "Your review with Dr. Rao", "go": "desk", "talk": "review", "with": "rao",
			"page": "Dr. Iyer: We're ready for you. Don't run."},
	],
}
## The day's last beat once casualty is open: hand over at the desk.
const SIGN_OFF := {"id": "sign_off", "row": "Hand over and go home", "go": "desk", "minutes": 0,
	"page": "Grace: Story's done for today. Hand over at the desk when you're ready. Or don't, casualty is right there."}
## A day with no story of its own (none now: the Chief's days follow Day 28).
const QUIET := [
	{"id": "morning", "talk": "quiet_morning", "with": "iyer"},
	{"id": "films", "row": "Teaching films", "go": "lightbox", "tasks": [["scan", "teaching_scan"]],
		"after": "quiet_after", "page": "Dr. Iyer: Lightbox when you're ready. Teaching films."},
]
## The story's choices on each day, cleared when an unfinished day starts again.
const DAY_FLAGS := {
	4: ["lakshmi_privacy", "lakshmi_told", "lakshmi_asked", "beds_agreed", "beds_refused", "beds_checked",
		"rohit_honest"],
	5: ["kunal_room", "banerjee_room", "kunal_home", "aarav_battery_found", "saroja_died", "saroja_told_plain",
		"saroja_told_jargon", "saroja_told_priya"],
	6: ["banerjee_sat", "rider_treated", "rider_waited", "rider_called_sethi", "rider_named", "pooja_answered"],
	7: ["joseph_asked", "joseph_surgery", "joseph_home", "beds_saved", "rao_neutral", "rao_malhotra"],
	8: [],
}
## The cases worked each day, whose task flags are cleared with them.
const DAY_CASES := {
	4: ["lakshmi_history", "lakshmi_exam"],
	5: ["kunal_exam", "aarav_scan"],
	6: ["rider_exam"],
	7: ["joseph_exam"],
}

const WALL := Color("#EEF2EC")
const FLOOR := Color("#D9E2DC")
const FLOOR_TILES := [Color("#D9E2DC"), Color("#D0DAD4"), Color("#DFE7E1"), Color("#D5DEDD")]
const TEAL := Color("#127C80")
const DAY_SKY := Color("#A9C3C8")
const NIGHT_SKY := Color("#16222E")

var profile: PlayerProfile
var walk_area: WalkArea
var player: AvatarRig
var camera: FitCamera
var hud: LobbyHud
var talk_ui: ConversationUi
var overlay: StoryOverlay
var story: StoryPlayer
## id -> {rig, home}.
var people := {}
## The beds (by id) and the X-ray viewer ("scan").
var stations := {}
## "story", "walk", "approach", "task", "patient", "family", "code" (a code
## blue in casualty, before the CPR screen opens) or "end".
var mode := "story"
var night := false
## Today's beats, the one under way and the ids of those done.
var beats: Array[Dictionary] = []
var beat_index := -1
var done_beats: Array[String] = []
## A day being carried on (WardPlace), until its first part has begun:
## {walking, place, paged}.
var carried := {}
## The place the doctor was last put in (see _note_where).
var you_where := ""
## The bed of the patient being seen, for the task screens.
var active_bed := ""
var active := ""
var view: TrainingView
var conversation := ""
var talking_with := ""
## Tasks still to play in this beat, as [task id, case id].
var task_queue: Array = []
## Every task finished today, as {id, case, score}.
var results: Array[Dictionary] = []
var shift_xp := 0
## Where the story is: "ward", "casualty", "theatre", "seminar" or one of
## the long stories' rooms ("room:records").
var place := "ward"
var theatre_set: TheatreSet
var table: OperatingTable
var seminar: SeminarRoom
## The long stories' room while one plays in it ("room:records"), and the
## place that holds it (Threads).
var rooms: Node3D
var room: StoryRoom
## The operation under way (or last played today).
var operation: OperationTask
var casualty: CasualtyRoom
## Today's casualty (null before Day 4).
var shift: ShiftSim
## The card for the patient being seen, while it's open.
var panel: PatientPanel
## The casualty patient the doctor is walking to or seeing.
var seeing: ShiftPatient
## The cubicle of the patient on the card, kept after the decision frees it
## so the camera stays put while the result shows.
var _card_cubicle := -1
## Where a free walk is heading: "casualty" (the ward's door), "ward" (back
## through casualty's door), "cubicle" (to see `seeing`), or "".
var heading := ""
## Story beats reached late today, and casualty's XP today.
var late_beats := 0
var casualty_xp := 0
## Right calls in a row in casualty today, and the minute of the last (1.32).
var _streak := 0
var _streak_at := -9999
## The patient's answer being read aloud (Speech's line number), or 0.
var _answer_line := 0
## Who gave the last answer: the first one of each patient is always heard.
var _answered_by: ShiftPatient
## Deaths today waiting for the family scene: [{patient, text}].
var _deaths: Array[Dictionary] = []
## The family after a death, while it's open.
var family: FamilyCard
## A short scene of the doctor's own over everything else (1.47.0): the
## washroom mirror (Heart) or a walk through their own eyes. The hospital
## waits until it closes.
var eyes: OwnEyes
## The mirror the doctor is on the way to (a moment of Heart's), or "".
var mirror_next := ""
var _under_eyes: Array[Node] = []
var _after_eyes := Callable()
## The wall of names, while it's open.
var wall: WallPanel
## The director's moments, silliness and breathers, the colleagues who come
## to ask, and the songs (stage 26).
var feelings: WardFeelings
## Colleagues' short lines as the doctor walks past (1.29.0).
var passing: WardTalk
var _clock_carry := 0.0
var _paged_at := -1
var _toasts: Array[Dictionary] = []
var _toast_in := 0.0
var _shown_minute := -1
var _board_text := ""
var _shift_over_said := false
## The day casualty's diverting ambulances was last mentioned.
var _diverted_day := -1
## Stage 29 (physics): the patient whose arrest the doctor is running (null
## for none), where the doctor kneels, and the seconds left for the fall to
## settle before the CPR screen opens.
var code_patient: ShiftPatient
var cpr_spot: CprSpot
var _code_in := -1.0
var _code_survived := false
## The day's different code (1.32.0, Codes): the talk still to play before
## the compressions start (the family who won't leave, the form that says
## stop), and the relative standing by.
var _code_before := ""
var _code_watcher: AvatarRig
## Things a tired doctor knocks over (stage 29): the chai and the files at
## the nurses' station, the tray and the files at casualty's triage desk.
var spills := Spills.new()
## The glass of chai at the nurses' station. A tired doctor may also drink it.
var glass: LooseProp
var _sip := 0.0
## The doctor's body in the physics (DoctorBody, physics for your doctor):
## walks go through it.
var body: DoctorBody
## Loose things standing on the ward's floor that the body can walk into
## (the drip stand parked by the nurses' station).
var floor_props: Array[LooseProp] = []
## The rains, on a monsoon day (physics part 3), else null.
var monsoon: Monsoon
## The family at the door, in the flesh (physics part 3), on the crowd crisis.
var door_crowd: DoorCrowd
var _door_crowd_task: CrisisTask
## The moment after the card when the camera looks at the door.
var _door_crowd_in := -1.0
## Stage 30 (physics): the corridor for trolley runs, the patient the doctor
## is to push (once the card closes) and where to, and the one being pushed.
var corridor: TrolleyCorridor
var _run_due: ShiftPatient
var _run_going := ""
var run_patient: ShiftPatient

var _layer: CanvasLayer
var _environment: Environment
## The three windows between the beds: dark at night, grey in the rains.
var windows: Array[Node3D] = []
## The ceilings and front walls of the ward, casualty and the theatre.
var _lids: Array[RoomLid] = []
## The corridor behind the ward's far door: its walls.
var _beyond: Node3D
var _sky := DAY_SKY
var _lamps: Array[Node3D] = []
var _routes := {}
var _leaving := {}
var _press_at := Vector2.ZERO
var _pressed := false
var _camera_target := Vector3.ZERO
## The shot inside the room, eased every frame: where the camera is, how far
## it's set to one side and how wide it sees. TableView moves the camera on
## from there while the model is out.
var _shot_at := Vector3.ZERO
var _shot_offset := 0.0
var _shot_fov := 42.0
## The ward as a model on the player's table (1.34.0).
var tabletop: WardTable
## The day's patients at life size, from the doctor's own eyes (1.37.0), or
## null while the doctor sees them the usual way.
var bedside: InsideCubicle
## Ward 4's story patients from the doctor's own eyes (1.38.0), or null.
var rounds: InsideRound
var _to_bed: Button
## A talk that waits until the bed stands on the player's floor.
var _held_steps: Array = []
var _step := 0.0
## The side room's front wall and its sign: see _cut_away_side.
var _side_front: Array[GeometryInstance3D] = []
var _camera_mode := "follow"
var _camera_speaker := ""
var _intro_in := -1.0
var _clear_in := -1.0
var _beat_in := -1.0
var _end_in := -1.0
var _day_card_in := -1.0
var _queued_procedure := ""
## People put down this frame, checked for standing in someone else.
var _just_put: Array[AvatarRig] = []


func _init(for_profile: PlayerProfile = null) -> void:
	profile = for_profile if for_profile != null else PlayerProfile.new()


func _ready() -> void:
	add_to_group(TwoFingers.PRESSED)
	_environment = StageLighting.add_to(self, DAY_SKY, Vector3(-55, 28, 0))
	walk_area = WalkArea.new(Rect2(-8.55, -3.75, 17.6, 7.3), 0.28)
	_build_room()
	_build_stations()
	# The beds, the side room's walls and the family corner, solid now that
	# the doctor has a body to bump them with.
	PhysicsWorld.from_walk_area(get_node("Solids") as Node3D, walk_area)
	_build_people()
	player = AvatarRig.new(profile.avatar)
	player.name = "Player"
	add_child(player)
	body = DoctorBody.make(player)
	add_child(body)
	camera = FitCamera.new()
	camera.name = "Camera"
	camera.designed_fov = 42
	add_child(camera)
	# What the doctor's own eyes and ears are doing, under every panel.
	senses_view = SensesView.new()
	add_child(senses_view)
	_layer = CanvasLayer.new()
	_layer.name = "HudLayer"
	add_child(_layer)
	hud = LobbyHud.new(profile)
	hud.name = "Hud"
	_layer.add_child(hud)
	hud.menu_choice.connect(_on_menu_choice)
	# Casualty's results show up in the phone's Lab app as they come back.
	hud.live_lab = func() -> Array: return PhoneBook.casualty_lab(profile, shift)
	hud.live_place = func() -> Dictionary:
		var next := ""
		if mode != "end" and beat_index >= 0 and beat_index < beats.size():
			next = str(beats[beat_index].get("row", ""))
		return {"here": place if place in ["ward", "casualty", "theatre", "seminar"] else "", "next": next}
	talk_ui = ConversationUi.new()
	talk_ui.name = "Conversation"
	talk_ui.mode = ConversationUi.Mode.TALK
	_layer.add_child(talk_ui)
	hud.beside = talk_ui.card()
	hud.talk = talk_ui
	_build_to_bed()
	overlay = StoryOverlay.new(profile)
	overlay.name = "Overlay"
	_layer.add_child(overlay)
	overlay.fade("clear", 0.01)
	story = StoryPlayer.new(StoryRunner.new(profile), talk_ui, self)
	story.actors = _actors()
	story.finished.connect(_on_talk_finished)
	feelings = WardFeelings.new(self)
	feelings.setup()
	passing = WardTalk.new(self)
	tabletop = WardTable.new(self)
	_begin_day()
	StaticBatch.optimise(self)
	_lids = [
		RoomLid.over(self, Rect2(-9.0, -4.0, 18.4, 8.1), {"wall": WALL, "trim": TEAL, "boards": 6, "beyond": _beyond}),
		RoomLid.over(casualty, CasualtyRoom.ROOM, {"wall": CasualtyRoom.WALL, "trim": CasualtyRoom.TEAL, "boards": 5,
			"beyond": casualty.beyond}),
		RoomLid.over(theatre_set, TheatreSet.ROOM, {"wall": TheatreSet.WALL, "trim": TheatreSet.TEAL}),
	]
	_place_camera(1.0)


# --- The room -------------------------------------------------------------------

func _build_room() -> void:
	LowPoly.put(self, LowPoly.box(Vector3(18.6, 0.1, 8.2), FLOOR.darkened(0.1)), Vector3(0.3, -0.05, 0))
	LowPoly.put(self, LowPoly.tiles(20, 9, 0.93, FLOOR_TILES, false, 0.012), Vector3(-9.0, 0.003, 4.1), Vector3(-PI / 2, 0, 0))
	# The back wall, the end walls and a teal skirting.
	LowPoly.put(self, LowPoly.box(Vector3(18.8, 3.2, 0.2), WALL), Vector3(0.3, 1.6, -4.1))
	LowPoly.put(self, LowPoly.box(Vector3(0.2, 3.2, 8.2), WALL.darkened(0.04)), Vector3(-9.1, 1.6, 0))
	# The lower half of the walls is painted, up to where the trolleys hit.
	HospitalProps.dado(_wall(Vector3(0.3, 0, -4.0), 0.0), 18.8)
	HospitalProps.dado(_wall(Vector3(-9.0, 0, 0), PI / 2), 8.2)
	HospitalProps.dado(_wall(Vector3(9.4, 0, 0), -PI / 2), 8.2, [[DOOR.z - 0.86, DOOR.z + 0.86]])
	# The far end has the door to casualty in it, and a corridor beyond.
	_beyond = SwingDoor.doorway(self, 9.5, -4.1, 4.1, DOOR.z, WALL.darkened(0.04))
	var sign := LabStation.label3d("WARD 4 · SURGERY", 60, TEAL)
	sign.position = Vector3(-2.0, 2.93, -3.98)
	add_child(sign)
	# Windows between the beds.
	for x: float in [-5.9, -1.5, 2.9]:
		var window := HospitalProps.window(0.94, 1.0)
		LowPoly.put(self, window, Vector3(x, 1.95, -3.99))
		windows.append(window)
	# A clock over the nurses' station.
	var clock := LowPoly.joint(self, "Clock", Vector3(-3.7, 2.55, -3.96))
	LowPoly.put(clock, LowPoly.cylinder(0.2, 0.2, 0.05, 14, Color.WHITE), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	LowPoly.put(clock, LowPoly.torus(0.19, 0.22, TEAL, 16, 3), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	LowPoly.put(clock, LowPoly.box(Vector3(0.02, 0.13, 0.01), UiKit.INK), Vector3(0, 0.05, 0.035))
	_build_side_room()
	_build_desk()
	_build_family_corner()
	_build_door()
	ward_door = SwingDoor.new(get_node("Door") as Node3D)
	# What things knocked over land on (stage 29): the floor, the walls (an
	# unseen one along the front) and the nurses' station.
	var solids := Node3D.new()
	solids.name = "Solids"
	add_child(solids)
	PhysicsWorld.floor_slab(solids, 0.0, Rect2(-9.0, -4.0, 18.4, 8.1))
	PhysicsWorld.walls(solids, 0.0, Rect2(-9.0, -4.0, 18.4, 8.1), 3.2)
	PhysicsWorld.box(solids, DESK + Vector3(0, 0.5, 0), Vector3(2.9, 1.0, 0.7), "NursesStation")


## Where something flat goes on a wall: it belongs to the room, so it goes
## when the room does (TableView.leave_out_the_shell).
func _wall(at: Vector3, turn: float) -> Node3D:
	var made := LowPoly.joint(self, "OnWall", at, Vector3(0, turn, 0))
	made.add_to_group(TableView.ON_A_WALL)
	return made


func _build_side_room() -> void:
	# Glass on the ward side, a wall in front with a doorway, a sign.
	var glass := LowPoly.box(Vector3(0.06, 2.4, 3.1), Color("#CFEAF0"), "SideGlass")
	LowPoly.put(self, glass, Vector3(5.85, 1.2, -2.55))
	LowPoly.put(self, LowPoly.box(Vector3(0.1, 0.08, 3.1), Color("#8FA1A6")), Vector3(5.85, 2.42, -2.55))
	LowPoly.put(self, LowPoly.box(Vector3(0.1, 0.8, 3.1), WALL.darkened(0.06)), Vector3(5.85, 0.4, -2.55))
	# The front wall stands between the ward's cameras and the bed, so it
	# fades away whenever the camera looks into the room (_cut_away_side),
	# the way a doll's house opens at the front.
	var left := LowPoly.box(Vector3(0.45, 2.6, 0.12), WALL.darkened(0.06))
	LowPoly.put(self, left, Vector3(6.08, 1.3, -1.0))
	var right := LowPoly.box(Vector3(2.15, 2.6, 0.12), WALL.darkened(0.06))
	LowPoly.put(self, right, Vector3(8.43, 1.3, -1.0))
	var label := LabStation.label3d("SIDE ROOM", 34, TEAL, 0.004)
	label.position = Vector3(8.4, 2.2, -0.93)
	add_child(label)
	_side_front = [left, right, label]
	walk_area.add_blocker(Rect2(5.75, -4.0, 0.2, 3.05), 2.6)
	walk_area.add_blocker(Rect2(5.75, -1.1, 0.6, 0.2), 2.6)
	walk_area.add_blocker(Rect2(7.35, -1.1, 2.2, 0.2), 2.6)


func _build_desk() -> void:
	# The nurses' station: a long counter with a raised front, a computer,
	# files and a phone.
	var desk := LowPoly.joint(self, "Desk", DESK)
	LowPoly.put(desk, HospitalProps.station(2.8, TEAL, "NURSES' STATION"), Vector3.ZERO)
	walk_area.add_blocker(Rect2(DESK.x - 1.45, DESK.z - 0.35, 2.9, 0.7))
	# A glass of chai on one end of the counter, a stack of files on the
	# other: close to where the doctor walks round it.
	for entry: Array in [["chai", Vector3(-1.2, 1.06, 0.22)], ["files", Vector3(1.2, 1.045, 0.18)]]:
		var prop := LooseProp.make(str(entry[0]))
		prop.position = DESK + (entry[1] as Vector3)
		add_child(prop)
		spills.track(prop, "ward")
		if str(entry[0]) == "chai":
			glass = prop
	# A drip stand parked by the end of the counter (physics for your
	# doctor). Everyone's path goes round its pole, over its spread feet;
	# cut the corner and it rocks.
	var stand := LooseProp.make("drip")
	stand.position = DESK + Vector3(1.85, stand.size.y / 2.0 + 0.002, -0.5)
	add_child(stand)
	floor_props.append(stand)
	walk_area.add_blocker(Rect2(stand.position.x - 0.06, stand.position.z - 0.06, 0.12, 0.12), 0.0)


func _build_family_corner() -> void:
	var corner := LowPoly.joint(self, "Family", FAMILY)
	LowPoly.put(corner, HospitalProps.bench(1.8, Color("#F5B841")), Vector3(0, 0, 0.35), Vector3(0, PI, 0))
	LowPoly.put(corner, HospitalProps.cooler(), Vector3(1.35, 0, 0.1), Vector3(0, PI, 0))
	LowPoly.put(corner, PotPlant.make(1.0, "palm"), Vector3(-1.3, 0, 0.1))
	walk_area.add_blocker(Rect2(FAMILY.x - 1.6, FAMILY.z + 0.05, 3.2, 0.6), 0.95)


func _build_door() -> void:
	var door := LowPoly.joint(self, "Door", Vector3(9.38, 0, DOOR.z))
	HospitalProps.swing_leaf(door, Color("#7FB9CC"), TEAL)
	var label := LabStation.label3d("CASUALTY", 34, Color("#C0392B"), 0.004)
	label.position = Vector3(9.3, 2.62, DOOR.z)
	label.rotation.y = -PI / 2
	add_child(label)


func _build_stations() -> void:
	for bed_id: String in BEDS:
		var entry: Array = BEDS[bed_id]
		var bed := WardBed.new(bed_id, str(entry[2]), bed_id == "trolley")
		bed.position = entry[0]
		bed.rotation.y = float(entry[1])
		add_child(bed)
		stations[bed_id] = bed
		for rect in bed.blockers():
			walk_area.add_blocker(rect, WardBed.MATTRESS_TOP)
	var box := Lightbox.new()
	box.position = LIGHTBOX
	box.rotation.y = PI / 2
	add_child(box)
	stations["scan"] = box
	theatre_set = TheatreSet.new()
	theatre_set.position = THEATRE_AT
	theatre_set.visible = false
	add_child(theatre_set)
	table = OperatingTable.new(profile.avatar)
	table.position = THEATRE_AT
	table.visible = false
	add_child(table)
	stations["table"] = table
	seminar = SeminarRoom.new()
	seminar.position = SEMINAR_AT
	seminar.visible = false
	add_child(seminar)
	rooms = Node3D.new()
	rooms.name = "Rooms"
	rooms.position = ROOMS_AT
	add_child(rooms)
	casualty = CasualtyRoom.new()
	casualty.position = CASUALTY_AT
	casualty.visible = false
	casualty.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(casualty)
	casualty_door = SwingDoor.new(casualty.get_node_or_null("Door") as Node3D)
	for prop in casualty.props:
		spills.track(prop, "casualty")
	# Placed at the chest of whoever goes down, when they do.
	cpr_spot = CprSpot.new()
	cpr_spot.position = CASUALTY_AT
	cpr_spot.visible = false
	add_child(cpr_spot)
	stations["cpr"] = cpr_spot
	corridor = TrolleyCorridor.new()
	corridor.position = CORRIDOR_AT
	corridor.visible = false
	corridor.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(corridor)
	stations["run"] = corridor.station
	# Night: warm lamps at the desk and along the beds.
	for at: Vector3 in [DESK + Vector3(0, 1.9, 0), Vector3(-4.0, 2.3, -2.0), Vector3(3.0, 2.3, -2.0),
			Vector3(-5.6, 2.2, 1.6)]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("#FFD9A0")
		lamp.light_energy = 1.4
		lamp.omni_range = 4.5
		lamp.position = at
		lamp.visible = false
		add_child(lamp)
		_lamps.append(lamp)


func station_for(id: String) -> LabStation:
	if id in ["exam", "history"]:
		return stations.get(active_bed)
	if id in Procedures.ids():
		return table
	return stations.get(id)


func bed(bed_id: String) -> WardBed:
	return stations.get(bed_id) as WardBed


# --- People -------------------------------------------------------------------

func _build_people() -> void:
	for id: String in CastLooks.LOOKS:
		if id in CastLooks.OFF_THE_WARD or CastLooks.visits(id) or not AfterHours.in_this_career(id, profile):
			continue
		_call_in(id)
	# Mum, who turns up when the doctor hasn't called home for days (Life):
	# she looks like the player, as she does at home.
	_add_rig("mum", StorySet.family_looks(profile.avatar)["mum"], AvatarConfig.Mood.HAPPY, "kurta")
	for id: String in people:
		_hide(id)


## Makes somebody from the cast, out of sight. The people of the long stories
## come only on their own days (Threads.people).
func _call_in(id: String) -> void:
	if people.has(id) or not CastLooks.has(id):
		return
	var rig := _person(id, (CastLooks.LOOKS[id] as Array)[0], CastLooks.mood(id), CastLooks.outfit(id))
	rig.scale = Vector3.ONE * CastLooks.scale(id)


func _person(id: String, look: Dictionary, mood: int, outfit: String = "doctor") -> AvatarRig:
	var config := AvatarConfig.new()
	for key: String in look:
		config.set(key, look[key])
	return _add_rig(id, config, mood, outfit)


func _add_rig(id: String, config: AvatarConfig, mood: int, outfit: String) -> AvatarRig:
	var rig := AvatarRig.new(config)
	rig.name = id.capitalize().replace(" ", "")
	rig.outfit = outfit
	rig.mood = mood
	add_child(rig)
	people[id] = {"rig": rig, "home": Vector3.ZERO}
	return rig


func _actors() -> Dictionary:
	var found := {"you": player}
	for id: String in people:
		found[id] = people[id]["rig"]
	# The rider is Salim before anyone knows his name.
	found["rider"] = people["salim"]["rig"]
	return found


func rig_for(id: String) -> AvatarRig:
	if id == "you":
		return player
	if id == "rider":
		id = "salim"
	return people[id]["rig"] if people.has(id) else null


## Who is visible on the ward now.
func present(id: String) -> bool:
	var rig := rig_for(id)
	return rig != null and rig.visible


## Whether somebody is at work today, on the ward or anywhere else in the
## building. Enough for a card that takes place at the gate or in the
## doctors' room.
func about(id: String) -> bool:
	return present(id) or (StoryBook.cast().has(id) and not Threads.away(id, profile.day))


func _hide(id: String) -> void:
	var rig := rig_for(id)
	if rig == null:
		return
	_note_where(id, "off")
	_free_bed(rig)
	_routes.erase(id)
	rig.visible = false
	rig.sitting = false
	rig.lying = false
	rig.rotation = Vector3(0, rig.rotation.y, 0)


## Remembers the place somebody was put in, for a day carried on later
## (WardPlace).
func _note_where(id: String, where: String) -> void:
	var known := "salim" if id == "rider" else id
	if known == "you":
		you_where = where
	elif people.has(known):
		people[known]["where"] = where


func _free_bed(rig: AvatarRig) -> void:
	for bed_id: String in BEDS:
		var station := bed(bed_id)
		if station.patient == rig:
			station.clear()


## Puts someone somewhere at once. where is "off", a bed with a pose
## ("bed2:lie", "bed2:sit"), a place by a bed ("bed2:chair", "bed2:other",
## "bed2:foot", "bed2:head", "bed2:side"), or a mark ("desk", "lightbox"...).
func put(id: String, where: String) -> void:
	var rig := rig_for(id)
	if rig == null:
		return
	if rounds != null:
		rounds.forget(id)
	if where == "off":
		_hide(id)
		return
	_note_where(id, where)
	_free_bed(rig)
	_routes.erase(id)
	rig.visible = true
	rig.moving = 0.0
	rig.rotation = Vector3(0, rig.rotation.y, 0)
	rig.lying = false
	rig.sitting = false
	rig.at_rest = false
	var parts := where.split(":")
	var place_name := parts[0]
	var how := parts[1] if parts.size() > 1 else ""
	if BEDS.has(place_name):
		var station := bed(place_name)
		match how:
			"lie":
				station.lay_down(rig)
				return
			"rest":
				station.lay_down(rig)
				rig.at_rest = true
				return
			"sit":
				station.sit_up(rig)
				return
			"chair":
				rig.position = station.chair_point()
				rig.sitting = true
				rig.rotation.y = station.chair_facing()
				return
		rig.position = station.mark(how)
		_face(rig, station.pillow_point())
		_just_put.append(rig)
		return
	if place_name == "room":
		if room != null:
			room.seat(rig, how)
			rig.position += rooms.position
		return
	rig.position = mark(where)
	var facing: Variant = _mark_facing(where)
	if facing != null:
		_face(rig, facing as Vector3)
	if where.begins_with("family"):
		rig.sitting = true
		rig.rotation.y = PI
	if place_name == "seminar" and seminar.is_seat(how):
		rig.sitting = true
	_just_put.append(rig)


## Anyone just put down on top of someone else steps into the nearest free
## spot (see Crowd), once everyone for the moment has been placed.
func _settle_crowd() -> void:
	if _just_put.is_empty():
		return
	var moved := _just_put.duplicate()
	_just_put.clear()
	for rig: AvatarRig in moved:
		# At a bed seen from the doctor's own eyes everybody has a place.
		if is_instance_valid(rig) and not (rounds != null and rounds.showing() and rounds.places_them(rig)):
			Crowd.make_room(rig, story.actors.values(), Crowd.area_for(rig, walk_area))


func _face(rig: AvatarRig, point: Vector3) -> void:
	rig.rotation.y = atan2(point.x - rig.position.x, point.z - rig.position.z)


## Named places on the floor, for put() and for stories ("walk" to a mark).
## "theatre:lead" and "seminar:seat2" are places in those rooms.
func mark(mark_name: String) -> Variant:
	var parts := mark_name.split(":")
	if BEDS.has(parts[0]):
		return bed(parts[0]).mark(parts[1] if parts.size() > 1 else "side")
	if parts[0] == "theatre" and parts.size() > 1:
		return _theatre_mark(parts[1])
	if parts[0] == "seminar" and parts.size() > 1:
		return seminar.mark(parts[1])
	if parts[0] == "room" and parts.size() > 1:
		var spot: Variant = room.mark(parts[1]) if room != null else null
		return rooms.position + (spot as Vector3) if spot != null else null
	match mark_name:
		"desk":
			return DESK + Vector3(0, 0, 0.85)
		"desk:behind":
			return DESK + Vector3(0.3, 0, -0.75)
		"desk:left":
			return DESK + Vector3(-1.75, 0, 0.35)
		"desk:right":
			return DESK + Vector3(1.75, 0, 0.45)
		"desk:far":
			return DESK + Vector3(-1.1, 0, 1.25)
		"lightbox":
			return (stations["scan"] as LabStation).at(Vector3(0, 0, 0.85))
		"lightbox:left":
			return (stations["scan"] as LabStation).at(Vector3(-0.85, 0, 1.0))
		"lightbox:right":
			return (stations["scan"] as LabStation).at(Vector3(0.85, 0, 1.2))
		"lightbox:far":
			return (stations["scan"] as LabStation).at(Vector3(0.2, 0, 1.75))
		"door":
			return DOOR
		"family:1":
			return FAMILY + Vector3(-0.6, 0, 0.35)
		"family:2":
			return FAMILY + Vector3(0.0, 0, 0.35)
		"family:3":
			return FAMILY + Vector3(0.6, 0, 0.35)
	return null


func _mark_facing(mark_name: String) -> Variant:
	if mark_name.begins_with("theatre:"):
		return table.at(Vector3(0.2, 0, 0)) if not mark_name.ends_with("door") else table.at(Vector3(0, 0, 3))
	if mark_name.begins_with("seminar:"):
		return seminar.facing(mark_name.substr(8))
	match mark_name:
		"desk", "desk:far":
			return DESK
		"desk:behind":
			return DESK + Vector3(0, 0, 2.0)
		"desk:left", "desk:right":
			return DESK + Vector3(0, 0, 0.85)
		"lightbox", "lightbox:left", "lightbox:right", "lightbox:far":
			return (stations["scan"] as LabStation).at(Vector3(0, 1.5, 0))
		"door":
			return Vector3(0, 0, 0)
	return null


## Where the theatre team stands round the table: "you" (the operating
## doctor), "lead" (across the table), "scrub" (Tom, by his trolley),
## "anaesthetist" (at the head) and "door".
func _theatre_mark(which: String) -> Variant:
	match which:
		"you":
			return table.at(table.spot + Vector3(0, 0, 0.12))
		"lead":
			return table.at(Vector3(0.18, 0, -0.66))
		"scrub":
			return table.at(Vector3(0.95, 0, 0.62))
		"anaesthetist":
			return table.at(Vector3(-1.3, 0, 0.3))
		"door":
			return table.at(Vector3(-3.6, 0, 1.6))
	return null


## Applies a list of [who, where, condition?] placements (see WardStory).
## where can also be "hold:item[:L]" or "drop" for what someone carries.
func _apply_puts(list: Array) -> void:
	for entry: Array in list:
		if entry.size() > 2 and not WardStory.holds(profile, str(entry[2])):
			continue
		var who := str(entry[0])
		var where := str(entry[1])
		var rig := rig_for(who)
		if rig == null:
			continue
		if where.begins_with("hold:"):
			var held := where.split(":")
			rig.hold(held[1], held[2] if held.size() > 2 else "R")
		elif where == "drop":
			rig.drop()
		else:
			put(who, where)


## Where each patient is at the start of a day, following the story.
func _stage_day() -> void:
	for id: String in people:
		_hide(id)
	for bed_id: String in BEDS:
		bed(bed_id).clear()
	var banerjee_side := profile.has_flag("banerjee_room") or profile.has_flag("kunal_home")
	match profile.day:
		4:
			put("rohit", "bed1:lie")
			put("sunita", "bed1:chair")
			put("bg1", "bed3:lie")
			put("bg2", "bed4:lie")
			put("banerjee", "bed5:lie")
			put("bg3", "bed6:lie")
			put("grace", "desk:behind")
			put("iyer", "desk:left")
			put("you", "desk")
		5:
			if profile.has_flag("beds_agreed"):
				put("bg1", "bed1:lie")
				put("lakshmi", "bed2:lie")
			else:
				put("rohit", "bed1:sit")
				put("lakshmi", "bed2:lie")
				put("bg1", "bed3:lie")
			put("bg2", "bed4:lie")
			put("banerjee", "bed5:lie")
			# Mrs. Raman came in at four this morning (stage 25), until she dies.
			if not profile.has_flag("saroja_died"):
				put("saroja", "bed6:lie")
				put("venkat", "bed6:chair")
			put("grace", "desk:behind")
			put("iyer", "desk:left")
			put("you", "desk")
		6:
			put("bg1", "bed1:lie")
			put("lakshmi", "bed2:lie")
			put("bg3", "bed6:lie")
			if profile.has_flag("kunal_room"):
				put("kunal", "side:sit")
				put("banerjee", "bed5:lie")
			else:
				put("banerjee", "side:lie")
				if profile.has_flag("banerjee_room"):
					put("kunal", "bed5:sit")
			put("priya", "desk:behind")
			put("sethi", "desk:left")
			put("you", "desk")
		7:
			put("bg1", "bed1:lie")
			put("lakshmi", "bed2:sit")
			if profile.has_flag("rider_treated"):
				put("salim", "bed4:lie")
			put("banerjee", "side:lie" if banerjee_side else "bed5:lie")
			put("joseph", "bed6:lie")
			put("maria", "bed6:chair")
			put("peter", "bed6:other")
			put("grace", "desk:behind")
			put("iyer", "desk:left")
			put("you", "desk")
		_:
			if ChiefDays.is_chief_day(profile.day):
				_apply_puts(ChiefDays.staging(profile.day))
				# Staff who come in as patients change out of their scrubs.
				var patient_rig := rig_for(ChiefDays.patient_for(profile.day))
				if patient_rig != null and not ChiefDays.outfit(profile.day).is_empty():
					patient_rig.outfit = ChiefDays.outfit(profile.day)
					patient_rig.build()
			elif WardStory.STAGING.has(profile.day):
				_apply_puts(WardStory.STAGING[profile.day])
			elif profile.day > WardStory.FIRST_DAY:
				_apply_puts(WardStory.QUIET_STAGING)
			else:
				put("bg1", "bed1:lie")
				put("bg2", "bed3:lie")
				put("joseph", "bed6:lie")
				put("banerjee", "side:sit" if banerjee_side else "bed5:sit")
				if profile.has_flag("rider_treated"):
					put("salim", "bed4:sit")
				put("grace", "desk:behind")
				put("iyer", "desk:left")
				put("you", "desk")
	var you := rig_for("you")
	_face(you, DESK)


## Who moves where as a beat starts.
func _stage_beat(entry: Dictionary) -> void:
	_go_to_place(str(entry.get("where", "ward")))
	if str(entry.get("crisis", "")) == "crowd":
		_start_door_crowd()
	if entry.has("slide"):
		seminar.slide.text = str(entry["slide"])
	_apply_puts(entry.get("put", []))
	if entry.has("left_bed"):
		# Gone in the night, without his slippers (Threads).
		bed(str(entry["left_bed"])).leave_behind(true)
	for who: String in entry.get("gowned", []):
		var gowned := player if who == "you" else rig_for(who)
		if gowned != null:
			Theatre.dress_for_theatre(gowned, who != "khan")
	if entry.has("gowned"):
		theatre_set.show_operation("Theatre 2", str(entry.get("row", "")))
	match "%d:%s" % [profile.day, entry.get("id", "")]:
		"4:rohit":
			_send("iyer", bed("bed1").mark("other"), PEOPLE_SPEED)
		"4:lakshmi":
			put("lakshmi", "trolley:lie")
			put("priya", "trolley:other")
			_send("iyer", bed("trolley").mark("foot"), PEOPLE_SPEED)
		"4:arjun":
			put("lakshmi", "bed2:sit")
			put("priya", "off")
			put("iyer", "desk:left")
			(rig_for("lakshmi") as AvatarRig).hold("phone")
		"4:beds":
			put("malhotra", "desk:right")
			(rig_for("lakshmi") as AvatarRig).drop()
			put("lakshmi", "bed2:lie")
		"5:kunal":
			put("kunal", "trolley:sit")
			put("priya", "trolley:other")
			(rig_for("kunal") as AvatarRig).hold("phone", "L")
		"5:aarav":
			put("leela", "lightbox:right")
			put("aarav", "lightbox:far")
			put("iyer", "lightbox:left")
		"6:late":
			put("rider", "trolley:lie")
			put("priya", "trolley:other")
			put("sethi", "off")
		"7:joseph":
			_send("iyer", bed("bed6").at(Vector3(1.45, 0, -0.4)), PEOPLE_SPEED)
		"7:rao":
			put("rao", "desk:right")
			put("malhotra", "desk:far")
			put("iyer", "desk:left")
		"8:review":
			put("rao", "desk:right")
			put("sethi", "desk:far")
			put("iyer", "desk:left")
		_:
			if entry.get("id", "") == "films":
				put("iyer", "lightbox:left")


# --- The day ----------------------------------------------------------------------

func _begin_day() -> void:
	# A day always starts from its first beat. If it was begun before (the
	# game was closed halfway), the career goes back to how it stood that
	# morning, so XP, a promotion or a decision never counts twice. With a
	# mark from the middle of the day (Bookmark), the morning is only set up
	# again, and the doctor carries on from the mark.
	var mark := Bookmark.today(profile)
	carried = {}
	profile.begin_day()
	# The month's goal (1.33.0): what yesterday did for it, before the
	# morning moves the meters.
	Goals.before_morning(profile)
	if ChiefDays.is_chief_day(profile.day):
		ChiefDays.prepare(profile, profile.day)
	Rival.begin_day(profile)
	Goals.begin_day(profile)
	# A story grown from the record (1.33.0) starts when its time comes.
	if ChiefDays.is_chief_day(profile.day):
		Echoes.begin_day(profile)
		Echoes.prepare(profile)
		Bedside.begin_day(profile)
		# The anonymous donor's gift, when one is due (1.33.0).
		Donor.begin_day(profile)
	for flag: String in DAY_FLAGS.get(profile.day, WardStory.DAY_FLAGS.get(profile.day, [])):
		profile.set_flag(flag, false)
	for case_id: String in DAY_CASES.get(profile.day, WardStory.DAY_CASES.get(profile.day, [])):
		for flag: String in profile.flags.keys():
			if flag.begins_with(case_id + "_"):
				profile.set_flag(flag, false)
	var crisis := Crises.for_day(profile, profile.day)
	if not crisis.is_empty():
		for flag: String in profile.flags.keys():
			if flag.begins_with("crisis_%s_" % crisis):
				profile.set_flag(flag, false)
	night = profile.day == NIGHT_DAY or profile.day in WardStory.NIGHTS
	if night:
		profile.minutes = maxi(profile.minutes, NIGHT_START)
	_set_night(night)
	_start_shift()
	spills.new_day(profile.day, ShiftDay.hospital_seed(profile))
	senses.new_day(hash("senses|%d|%d" % [ShiftDay.hospital_seed(profile), profile.day]), Life.tremor(profile))
	glass.visible = not Life.glass_today(profile)
	_plan_falls()
	_reset_hands()
	for thing in floor_props + casualty.floor_props:
		if is_instance_valid(thing) and thing.is_inside_tree():
			thing.put_back()
	_start_rains()
	Threads.settle(profile, profile.day)
	CaseFiles.deliver(profile)
	beats = _beats_for(profile.day)
	var staged := Threads.staged(profile, profile.day)
	for id: String in Threads.people(beats) + staged.map(func(entry: Array) -> String: return str(entry[0])):
		if id != "you" and rig_for(id) == null:
			_call_in(id)
			_hide(id)
			story.actors[id] = rig_for(id)
	beat_index = -1
	done_beats.clear()
	results.clear()
	shift_xp = 0
	mode = "story"
	place = ""
	_go_to_place("ward")
	operation = null
	for bed_id: String in BEDS:
		bed(bed_id).leave_behind(false)
	_stage_day()
	for entry: Array in staged:
		put(str(entry[0]), str(entry[1]))
	hud.set_talking(true)
	if not mark.is_empty():
		if WardPlace.carry_on(self, mark):
			_show_carry_card()
			return
		# It doesn't fit (another version's day): from the morning, then.
		Bookmark.clear(profile)
		_begin_day()
		return
	if WardStory.TIME_JUMPS.has(profile.day):
		# Months pass between ranks: say so before the day starts.
		var jump: Array = WardStory.TIME_JUMPS[profile.day]
		profile.set_flag("jump_%d" % profile.day)
		overlay.fade("black", 0.01)
		overlay.card(str(jump[0]), str(jump[1]), 3.2)
		_day_card_in = 3.4
		_clear_in = 5.2
		_intro_in = 5.8
	else:
		_show_day_card()
		_clear_in = 2.0
		_intro_in = 2.5
	# The race's month (1.30.0): how last month's prize went, and this
	# month's prize.
	for line: String in _fresh_lines(Rival.morning(profile)):
		_queue_toast(line, 2, false)
	# The City Times, and what yesterday left behind (1.30.0).
	for line: String in _fresh_lines(stakes_morning()):
		_queue_toast(line, 3, false)
	# Last night (stage 27): how the doctor slept, and the tip from chai.
	if not night:
		for line: String in Life.morning(profile):
			_queue_toast(line, 2, false)
		# A page in the locker (1.28.0), or else the ward's new name for the
		# doctor, let slip by whoever is here.
		# A colleague's heads-up about today's crisis, or HR's word (texts,
		# 1.29.0).
		TrustDoors.morning(profile)
		Families.morning(profile)
		var page := Diary.morning(profile)
		var curt := [] if not page.is_empty() else TrustDoors.handover(profile,
			TrustDoors.handover_people().filter(func(who: String) -> bool: return present(who)))
		if not page.is_empty():
			_queue_toast(page, 3, false)
		elif not curt.is_empty():
			# Someone who has stopped trusting the doctor hands over in as few
			# words as possible.
			_queue_toast("%s: \"%s\"" % [Life.short_name(str(curt[1])), str(curt[0])], 3, false, curt)
		else:
			var here: Array = []
			for who: String in ["priya", "tom"]:
				if present(who):
					here.append(who)
			var nick := Nickname.morning(profile, here)
			if not nick.is_empty():
				_queue_toast(str(nick[0]), 3, false, nick[1])
	_refresh_hud()


## The morning's word on what the doctor stands to lose (1.30.0): the City
## Times front page on a Chief's day, the acting Chief's latest while the
## board has the doctor out, a TV crew at the gate, the marks yesterday's
## wrong call left, the generator's Thursday, and a crisis that follows on
## from the last.
## The lines of a list this career hasn't read on an earlier morning, noted
## as read (a prize, a mark or the acting Chief's news comes round again in
## a long career; its words don't).
func _fresh_lines(lines: Array[String]) -> Array[String]:
	var fresh: Array[String] = []
	for line: String in lines:
		if not profile.said_before("", line):
			profile.note_said("", line)
			fresh.append(line)
	return fresh


func stakes_morning() -> Array[String]:
	var said: Array[String] = []
	var day := profile.day
	var paper := Headline.today(profile, day)
	if not paper.is_empty():
		said.append("%s: %s" % [Headline.PAPER, paper])
	if Standing.out(profile, day):
		var acting := Standing.acting(profile, day)
		if not acting.is_empty():
			said.append(str(acting["text"]))
	if Standing.price_today(profile, day) == "tv":
		said.append(str(StoryBook.chapter(Marks.BOOK).get("tv_morning", "")))
	said.append_array(Marks.morning(profile, day))
	for line: String in [Stakes.thursday(profile, day), Crises.chain_line(profile, day)]:
		if not line.is_empty():
			said.append(line)
	return said


## Back in the middle of a day: the day and the time, and no fuss.
func _show_carry_card() -> void:
	overlay.fade("black", 0.01)
	overlay.card("Day %d · %s" % [profile.day, profile.clock_text()], WardPlace.line(profile), 2.6)
	_clear_in = 2.0
	_intro_in = 2.5
	_toasts.clear()
	_refresh_hud()


## Keeps the doctor's place and saves (WardPlace), as the game is closed or
## left for the first screen. Nothing changes in the middle of something:
## the last mark stays.
func keep_place() -> void:
	if WardPlace.keep(self):
		save_requested.emit()


func _show_day_card() -> void:
	overlay.card("Day %d · %s" % [profile.day, profile.clock_text()], _day_line(), 2.6)


func _beats_for(day: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if ChiefDays.is_chief_day(day):
		var chief: Array[Dictionary] = []
		chief.assign(ChiefDays.beats(profile, day))
		chief = Threads.with_beats(chief, profile, day)
		return _with_sign_off(chief, day)
	var source: Array = DAYS.get(day, WardStory.DAYS.get(day, QUIET))
	for beat: Dictionary in source:
		found.append(beat)
	# After hours: who asks the doctor out, and what it costs (AfterHours).
	found = AfterHours.with_beats(found, profile, day)
	# A part of one of the long stories, on some days (Threads).
	found = Threads.with_beats(found, profile, day)
	# The day's crisis comes before its last beat (before the evening's
	# closing beats, where a day has them: "closing").
	var crisis := Crises.beat(profile, day)
	if not crisis.is_empty():
		var at := found.size() - 1
		for index in found.size():
			if bool(found[index].get("closing", false)):
				at = index
				break
		found.insert(maxi(0, at), crisis)
	return _with_sign_off(found, day)


## With casualty open the day doesn't end by itself: once the story is
## done the doctor hands over at the nurses' station, whenever they like.
func _with_sign_off(found: Array[Dictionary], day: int) -> Array[Dictionary]:
	if ShiftDay.open(day):
		found.append(SIGN_OFF)
	return found


func _day_line() -> String:
	match profile.day:
		4:
			return "Surgical ward · Your first week"
		5:
			return "Surgical ward · Beds are short"
		6:
			return "On call tonight · Dr. Sethi is senior"
		7:
			return "Surgical ward · Dr. Rao's round"
		8:
			return "Review day"
	if ChiefDays.is_chief_day(profile.day):
		return ChiefDays.day_line(profile, profile.day)
	return str(WardStory.DAY_LINES.get(profile.day, "Surgical ward · A quiet day"))


func beat() -> Dictionary:
	return beats[beat_index] if beat_index >= 0 and beat_index < beats.size() else {}


func _beat_open(entry: Dictionary) -> bool:
	if not entry.has("if"):
		return true
	return WardStory.holds(profile, str(entry["if"]))


## Starts the next beat whose condition holds, or ends the day.
func _next_beat() -> void:
	if profile.day == Endings.DAY:
		# Day 28's verdict reads the record as it stands (Endings).
		Endings.judge(profile)
	beat_index += 1
	while beat_index < beats.size() and not _beat_open(beats[beat_index]):
		beat_index += 1
	if beat_index >= beats.size():
		_end_day()
		return
	var current := beat()
	# On the way to this part already when the game was closed: what comes
	# before it has been counted.
	var back := carried
	carried = {}
	var on_the_way := bool(back.get("walking", false))
	if ChiefDays.is_chief_day(profile.day) and not on_the_way:
		ChiefDays.before_beat(profile, current)
	task_queue = (current.get("tasks", []) as Array).duplicate(true)
	if place != "theatre":
		Music.cue(_place_music())
	_stage_beat(current)
	if current.has("at"):
		profile.minutes = maxi(profile.minutes, int(current["at"]))
	if current.has("card"):
		var lines: Array = current["card"]
		mode = "story"
		hud.set_talking(true)
		_pass_card_time(current)
		overlay.fade("black", 0.6)
		overlay.card(str(lines[0]), str(lines[1]), 2.6)
		_clear_in = 2.2
		_beat_in = 2.8
		_refresh_hud()
		return
	if current.has("walk"):
		walk_then(str(current["walk"]), {}, _finish_beat)
		return
	if current.has("go"):
		_paged_at = int(back["paged"]) if on_the_way else profile.minutes
		_back_to_walking()
		if not hud.pager_text().is_empty():
			Sfx.play(self, "pager", -6.0)
		if on_the_way and str(back.get("place", "")) == "casualty":
			enter_casualty()
		return
	_talk(str(current.get("talk", "")), str(current.get("with", "")))


## A card beat moves the clock on (the night's 02:10).
func _pass_card_time(entry: Dictionary) -> void:
	if entry.get("id", "") == "late":
		profile.minutes = maxi(profile.minutes, NIGHT_LATE)


func _finish_beat() -> void:
	var current := beat()
	done_beats.append(str(current.get("id", "")))
	_note_story_death(str(current.get("id", "")))
	if current.has("thread"):
		Threads.mark_played(profile, str(current["thread"]), profile.day)
	profile.pass_minutes(int(current.get("minutes", 25)))
	if feelings != null:
		feelings.breathe(WardFeelings.BEAT)
	WardPlace.keep(self, true)
	save_requested.emit()
	_next_beat()


## A death in the story goes on the wall like any other: Mrs. Raman, the
## first week's patient nobody could save.
func _note_story_death(beat_id: String) -> void:
	if beat_id != "saroja_end" or not profile.has_flag("saroja_died"):
		return
	for entry: Dictionary in profile.wall:
		if str(entry.get("full", "")) == STORY_DEATH["full"]:
			return
	var entry := STORY_DEATH.duplicate()
	entry["day"] = profile.day
	Fates.add_to_wall(profile.wall, entry)
	senses.shock(SHOCK["story_death"])
	profile.add_count("deaths", 1)
	profile.add_count("deaths_nobody", 1)
	Life.grieve(profile, int((Life.rule("grief", {}) as Dictionary).get("story", 0)))


func _refresh_hud() -> void:
	if place == "casualty":
		_refresh_casualty_hud()
		return
	var rows := []
	for index in beats.size():
		var entry := beats[index]
		if str(entry.get("row", "")).is_empty() or not _beat_open(entry):
			continue
		if index > beat_index:
			break
		rows.append([str(entry["row"]), str(entry.get("id", "")) in done_beats])
	hud.set_tasks(rows, "On call" if night else ("Review day" if REVIEWS.has(profile.day) else "Ward round"))
	var current := beat()
	var walking := mode == "walk" or mode == "approach"
	hud.set_pager(str(current.get("page", "")) if walking else "")
	hud.set_clock("Day %d · %s · %s" % [profile.day, profile.clock_text(), _place_title()])
	_shown_minute = profile.minutes
	if walking and current.has("go"):
		var also := " · the door goes to casualty" if shift != null and str(current.get("id", "")) == "sign_off" else ""
		hud.set_hint("Tap %s · tap the floor to walk%s" % [_place_phrase(_go_place()), also])
	else:
		hud.set_hint("")


## Where the doctor is, for the clock line.
func _place_title() -> String:
	match place:
		"casualty":
			return "Casualty"
		"theatre":
			return str(operation.procedure.get("theatre", "Theatre 2")) if operation != null else "Theatre 2"
		"seminar":
			return "Seminar room"
	if room != null:
		return StoryRoom.title(room.place)
	return "On call" if night else "Ward 4"


## Where the current beat sends the doctor: a bed id, "desk" or "lightbox".
func _go_place() -> String:
	var place := str(beat().get("go", ""))
	if place == "banerjee":
		var rig := rig_for("banerjee")
		for bed_id: String in BEDS:
			if bed(bed_id).patient == rig:
				return bed_id
		return "bed5"
	return place


## How the hint names a place: "Bed 2", "the admissions bay"...
func _place_phrase(place: String) -> String:
	match place:
		"trolley":
			return "the admissions bay"
		"side":
			return "the side room"
		"desk":
			return "the nurses' station"
		"lightbox":
			return "the X-ray viewer"
	return str(BEDS.get(place, ["", "", place])[2])


## The floating tag over a place: "Bed 1 · Rohit Kulkarni", "Nurses' station".
func _tag_text(place: String) -> String:
	match place:
		"trolley":
			return "Admissions"
		"desk":
			return "Nurses' station"
		"lightbox":
			return "X-ray viewer"
	var label := str(BEDS.get(place, ["", "", place])[2])
	var patient := bed(place).patient if BEDS.has(place) else null
	for id: String in people:
		if patient != null and people[id]["rig"] == patient:
			return label + " · " + str(StoryBook.cast().get(id, {}).get("name", ""))
	return label


func _talk(key: String, partner: String) -> void:
	var steps := AfterHours.steps(key, profile) if AfterHours.is_talk(key) else StoryBook.conversation("ward", key)
	if Review.is_talk(key):
		steps = Review.steps(profile)
	elif Envelope.is_talk(key):
		steps = Envelope.steps(profile, key)
	elif Stakes.is_talk(key):
		steps = Stakes.steps(profile, key)
	elif Codes.is_talk(key):
		steps = Codes.steps(key)
	elif Goals.is_talk(key):
		steps = Goals.steps(profile)
	elif Seasons.is_talk(key):
		steps = Seasons.steps(key)
	elif Echoes.is_talk(key):
		steps = Echoes.steps(key)
	elif Bedside.is_talk(key):
		steps = Bedside.steps(profile)
	elif Quiet.is_talk(key):
		steps = Quiet.steps(key)
	elif Threads.is_talk(key):
		steps = Threads.steps(key, profile)
	for chapter: String in WardStory.CHAPTERS + ["lives", "evenings", Stakes.CHAPTER]:
		if steps.is_empty():
			steps = StoryBook.conversation(chapter, key)
	# Consent before a walk-in's operation, the lump after it (Bedside).
	steps = Bedside.wrap(profile, key, steps)
	# The big days: what is this career's own (Spine).
	steps = Spine.wrap(profile, key, steps, _is_here)
	# A door an old answer closed (Doors): its scene instead of this one.
	var door := Doors.swap(profile, key)
	if not door.is_empty():
		steps = Doors.steps(door)
		Doors.closed(profile, door)
	if feelings != null and feelings.bodies != null:
		feelings.bodies.clear()
	mode = "story"
	conversation = key
	talking_with = partner
	story.focus = partner if story.runner.start_trust(partner) >= 0 else ""
	_camera_speaker = partner
	_camera_mode = "talk"
	hud.set_talking(true)
	_refresh_hud()
	_held_steps = steps
	if GameSettings.current.bedside and not tabletop.on():
		step_to_round(false)
	if rounds != null and rounds.waits():
		# Nobody starts before the bed is on the floor.
		return
	_held_steps = []
	story.play(steps)


## Whether somebody is standing on the ward (Spine asks before a walk-in).
func _is_here(who: String) -> bool:
	return present(who) and rig_for(who) != null


func _on_talk_finished(_skipped: bool) -> void:
	var finished := conversation
	conversation = ""
	talking_with = ""
	if Codes.is_talk(finished):
		_after_code_talk(finished)
		save_requested.emit()
		return
	if feelings != null and feelings.talk_finished(finished):
		# A colleague's ask (stage 26): they go back to what they were doing.
		_back_to_walking()
		save_requested.emit()
		return
	var current := beat()
	_after_talk(finished)
	want_mirror(Heart.after_talk(profile, finished))
	if finished == str(current.get("talk", "")):
		_apply_puts(current.get("put_talked", []))
		_run_tasks()
	elif finished == str(current.get("brief", "")) and place == "theatre":
		open_operation(_queued_procedure)
	elif finished == str(current.get("after", "")):
		_apply_puts(current.get("put_end", []))
		if current.has("gowned"):
			_leave_theatre()
		if door_crowd != null and str(current.get("crisis", "")) == "crowd":
			door_crowd.leave()
			var line := door_crowd.after_line()
			if not line.is_empty():
				_queue_toast(line, 2, false)
		_finish_beat()
	save_requested.emit()


## What a finished conversation changes on the ward.
func _after_talk(key: String) -> void:
	match key:
		"lakshmi_after":
			put("lakshmi", "bed2:lie")
			put("priya", "off")
		"kunal_room":
			(rig_for("kunal") as AvatarRig).drop("L")
			if profile.has_flag("kunal_room"):
				put("kunal", "side:sit")
			else:
				put("banerjee", "side:lie")
				if profile.has_flag("banerjee_room"):
					put("kunal", "bed5:sit")
				else:
					put("kunal", "off")
			put("malhotra", "off")
			put("priya", "off")
		"aarav_after":
			put("leela", "off")
			put("aarav", "off")
			put("iyer", "desk:left")
		"rider_after":
			put("rider", "bed4:lie" if profile.has_flag("rider_treated") else "off")
			put("priya", "desk:behind")
		"joseph_family":
			put("maria", "bed6:chair")
			put("peter", "bed6:other")
		"ah_overdose":
			_queue_toast(AboutTexts.CLOSE_TO_HOME, 3, false)
		"review", "review_senior", "review_surgeon", "review_hod", "board_vote":
			_promote()


## Plays the beat's tasks in turn, then its last conversation.
func _run_tasks() -> void:
	if not task_queue.is_empty():
		var next: Array = task_queue.pop_front()
		if str(next[0]) == "operate":
			_enter_theatre(str(next[1]))
		else:
			open_task(str(next[0]), str(next[1]))
		return
	var current := beat()
	if door_crowd != null and not door_crowd.moment_done and str(current.get("crisis", "")) == "crowd":
		# A moment to look at the door: the crowd easing back, or the line
		# broken and things on the floor.
		door_crowd.moment_done = true
		door_crowd.settle()
		senses.shock(float(SHOCK.get("crowd_" + door_crowd.outcome, 0.0)))
		_camera_mode = "crowd"
		_door_crowd_in = CROWD_MOMENT
		return
	if current.has("after"):
		_talk(str(current["after"]), str(current.get("with", "iyer")))
	else:
		_apply_puts(current.get("put_end", []))
		_finish_beat()


func _back_to_walking() -> void:
	mode = "walk"
	active = ""
	_camera_mode = "follow"
	hud.set_talking(bedside != null and bedside.showing())
	_refresh_hud()
	if rounds != null and rounds.showing():
		# The next one is in a bed as well: that bed can come here.
		var next := _go_place()
		rounds.offer_next(next if BEDS.has(next) and bed(next).patient != null and not _waits_for_card() else "")
		hud.set_talking(rounds.choosing_next)


## The review's promotion: up a rank, with experience topped up to the new
## rank's first level if the work so far fell short of it.
func _promote() -> void:
	var before := profile.total_xp
	var next := Rank.next(profile.rank_held)
	var needed := LevelCurve.total_xp_to_reach(Rank.FIRST_LEVELS[next]) if next >= 0 else 0
	profile.total_xp += maxi(REVIEW_XP, needed - profile.total_xp)
	profile.promote()
	profile.set_flag("promoted")
	Music.fanfare()
	overlay.celebrate()
	hud.refresh_profile()
	hud.toast("+%d XP · %s" % [profile.total_xp - before, Rank.title(profile.rank())])


func _end_day() -> void:
	_close_panel()
	if place == "casualty":
		_go_to_place("ward")
	mode = "end"
	heading = ""
	hud.set_talking(true)
	shift_xp = maxi(LEAST_SHIFT_XP, SHIFT_XP - LATE_XP * late_beats)
	profile.total_xp += shift_xp
	profile.set_flag("ward_day%d" % profile.day)
	if not night:
		profile.minutes = maxi(profile.minutes, 18 * 60 + 30)
	var title := "Day %d · %s" % [profile.day, "07:00" if night else profile.clock_text()]
	if REVIEWS.has(profile.day):
		title = "%s · %s" % [profile.full_title(), Standing.title(profile)]
	# What the day did, and under it what makes tomorrow worth starting.
	var line := _end_line() + "   +%d XP" % shift_xp
	var below := ShiftDay.summary_line(shift, casualty_xp)
	if not below.is_empty():
		line += "\n" + below
	if late_beats > 0:
		line += "\nLate %s today. People noticed." % ("once" if late_beats == 1 else "%d times" % late_beats)
	# The phone remembers the day (tonight's messages read it) before the card
	# says who is about to text.
	PhoneBook.note_day(profile, profile.day, shift)
	_end_in = overlay.end_card(title, line, DayHooks.end_card(profile, profile.day))
	var badges := Badges.check(profile)
	if not badges.is_empty():
		hud.toast(Badges.toast_text(badges))
	hud.refresh_profile()
	_refresh_hud()
	save_requested.emit()


func _end_line() -> String:
	match profile.day:
		4:
			if profile.has_flag("beds_agreed"):
				return "Two beds freed by noon. Mr. Malhotra is delighted."
			return "Rohit ate toast. Lakshmi's gallbladder is on tomorrow's list."
		5:
			if profile.has_flag("aarav_battery_found"):
				return "The battery is out. Aarav wants to keep it."
			return "The battery is out, just in time. Aarav is fine."
		6:
			if profile.has_flag("rider_treated"):
				return "Salim Sheikh is in recovery. Someone called Pooja is on her way."
			return "Salim Sheikh is in intensive care. He'll live, just."
		7:
			if profile.has_flag("beds_saved"):
				return "Ward 4 keeps its beds. For now."
			return "Mr. Fernandes has a tube and a plan. Ward 4's beds are on the board's agenda."
		8:
			return "Junior Resident, from Monday."
	if ChiefDays.is_chief_day(profile.day):
		return ChiefDays.end_line(profile, profile.day)
	var story_line := WardStory.end_line(profile, profile.day)
	return story_line if not story_line.is_empty() else "A quiet day. Quiet days are rare."


# --- Walking ----------------------------------------------------------------------

## A tap in the world: the place the beat sends the doctor, or the floor.
func tap(screen_point: Vector2) -> void:
	if mode == "end":
		overlay.skip_end_card()
		return
	if tabletop.tap(screen_point):
		return
	if bedside != null and bedside.showing():
		bedside.tap(screen_point)
		return
	if faint != null and faint.tap():
		# In time: sit down on the floor before the floor comes up.
		if faint.stage == "sit":
			_sit_down()
		return
	if view != null:
		if not view.result_open():
			view.heard += 1
			view.world_tap(screen_point)
		return
	if mode != "walk" and mode != "approach":
		return
	if place == "casualty":
		_tap_casualty(screen_point)
		return
	if _door_tapped(screen_point):
		_walk_to_door()
		return
	if not profile.wall.is_empty() and hud.tag_hit("place_wall", screen_point):
		open_wall()
		return
	if _glass_waits() and hud.tag_hit("place_glass", screen_point):
		_walk_to_glass()
		return
	var found := place_at(screen_point)
	if not found.is_empty():
		go_to(found)
		return
	var floor_point: Variant = _floor_under(screen_point)
	if floor_point == null:
		return
	mode = "walk"
	heading = ""
	var point := floor_point as Vector3
	_send("you", Vector3(point.x, 0, point.z), WALK_SPEED)


## The place to walk to under a screen point, or "". Its floating tag (or
## the tag's arrow at the edge of the screen), the bed, desk or viewer
## itself, the floor right beside it, and the people there all count.
func place_at(screen_point: Vector2) -> String:
	var place := _go_place()
	if place.is_empty():
		return ""
	if hud.tag_hit("place_" + place, screen_point):
		return place
	if _screen_of(_tag_point(place)).distance_to(screen_point) < UiKit.px(48):
		return place
	var floor_point: Variant = _floor_under(screen_point)
	if floor_point != null and near_place(floor_point as Vector3, place, NEAR_TAP):
		return place
	for rig: AvatarRig in _people_at(place):
		if _on_rig(rig, screen_point):
			return place
	return ""


## Where on the ward's floor a finger points, or null.
func _floor_under(screen_point: Vector2) -> Variant:
	var there: Variant = LabStation.ray_to_height(camera, screen_point, 0.0)
	return tabletop.ring.meant(there) if there != null else null


## Where the doctor stands at a place, and the middle of its furniture.
func _place_points(place: String) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var spot: Variant = mark(place) if place != "desk" else DESK + Vector3(-0.35, 0, 0.85)
	if spot != null:
		points.append(spot as Vector3)
	if BEDS.has(place):
		points.append(bed(place).at(Vector3.ZERO))
	elif place == "desk":
		points.append(DESK)
	elif place == "lightbox":
		points.append((stations["scan"] as LabStation).at(Vector3.ZERO))
	return points


## True when a point on the floor is within reach of a place.
func near_place(point: Vector3, place: String, reach: float) -> bool:
	for spot: Vector3 in _place_points(place):
		if Vector2(point.x - spot.x, point.z - spot.z).length() <= reach:
			return true
	return false


## The patient in a bed and whoever the current beat is with, if they are
## at that place.
func _people_at(place: String) -> Array[AvatarRig]:
	var found: Array[AvatarRig] = []
	if BEDS.has(place) and bed(place).patient != null and bed(place).patient.visible:
		found.append(bed(place).patient)
	var partner := rig_for(str(beat().get("with", "")))
	if partner != null and partner.visible and partner != player and near_place(partner.position, place, NEAR_TAP + 0.6):
		found.append(partner)
	return found


## True when a screen point is on someone's body.
func _on_rig(rig: AvatarRig, screen_point: Vector2) -> bool:
	var feet := tabletop.ring.seen(rig.global_position)
	var head := tabletop.ring.seen(rig.face_point() + Vector3(0, 0.12, 0))
	if camera.is_position_behind(head) or camera.is_position_behind(feet):
		return false
	var a := camera.unproject_position(feet)
	var b := camera.unproject_position(head)
	return Geometry2D.get_closest_point_to_segment(screen_point, a, b).distance_to(screen_point) < UiKit.px(40)


func _tag_point(place: String) -> Vector3:
	if BEDS.has(place):
		return bed(place).at(bed(place).tag_point)
	match place:
		"desk":
			return DESK + Vector3(0, 1.75, 0)
		"lightbox":
			return (stations["scan"] as LabStation).at(Vector3(0, 2.2, 0.1))
	return Vector3.ZERO


## Walks to the place the current beat needs.
func go_to(place: String) -> void:
	if place != _go_place() or story.is_playing() or mode not in ["walk", "approach"]:
		return
	if self.place == "casualty":
		return
	heading = ""
	mode = "approach"
	var spot: Vector3 = mark(place) if place != "desk" else DESK + Vector3(-0.35, 0, 0.85)
	_send("you", spot, WALK_SPEED)
	if not _routes.has("you"):
		_arrive()


func _arrive() -> void:
	var place := _go_place()
	player.moving = 0.0
	_check_late()
	if BEDS.has(place):
		_face(player, bed(place).pillow_point())
	else:
		var facing: Variant = _mark_facing(place)
		if facing != null:
			_face(player, facing as Vector3)
	active_bed = place if BEDS.has(place) else active_bed
	if place == "desk":
		_hand_on_counter()
	var current := beat()
	var partner := rig_for(str(current.get("with", "")))
	if place == "lightbox" and current.has("talk") and partner != null and partner.visible:
		# A talk by the films, not a look at them: turn to each other.
		_face(player, partner.position)
		_face(partner, player.position)
	if current.has("talk"):
		_talk(str(current["talk"]), str(current.get("with", "")))
	else:
		_run_tasks()


func _send(who: String, to: Vector3, speed: float) -> void:
	var id := "salim" if who == "rider" else who
	var rig := rig_for(id)
	if rig == null:
		return
	rig.sitting = false
	rig.lying = false
	var below := _in_casualty(rig)
	var path := Crowd.plan(rig, to, _everyone(), casualty.walk_area if below else walk_area,
		CASUALTY_AT.y if below else 0.0)
	if path.is_empty():
		_routes.erase(id)
		return
	_routes[id] = {"path": path, "speed": speed}


## True for someone on casualty's floor.
func _in_casualty(rig: Node3D) -> bool:
	return rig != null and rig.global_position.y < CASUALTY_AT.y + 1.0


## Everyone to walk round: the ward's people, and casualty's while it shows.
func _everyone() -> Array:
	var found := story.actors.values()
	if place == "casualty":
		found.append_array(casualty.rigs())
	return found


func is_walking(id: String) -> bool:
	return _routes.has("salim" if id == "rider" else id)


func _update_routes(delta: float) -> void:
	for id: String in _routes.keys():
		if not _routes.has(id):
			continue
		var rig := rig_for(id)
		var route: Dictionary = _routes[id]
		var below := _in_casualty(rig)
		var area := casualty.walk_area if below else walk_area
		var floor_y := CASUALTY_AT.y if below else 0.0
		var step := delta * faint.walk_share() if id == "you" and faint != null else delta
		if Crowd.advance(rig, route, step, _everyone(), area, floor_y):
			rig.moving = 0.0
			_routes.erase(id)
			Crowd.make_room(rig, _everyone(), Crowd.area_for(rig, area, floor_y))
			if _leaving.has(id):
				_leaving.erase(id)
				_hide(id)
			elif id == "you" and mode == "walk" and not heading.is_empty():
				_arrive_heading()
			elif id == "you" and mode == "approach":
				_arrive()
			elif id == "you" and mode == "walk" and place == "ward" and not _go_place().is_empty() \
					and near_place(player.position, _go_place(), NEAR_ARRIVE):
				# Walked right up to the place without tapping it: that counts.
				go_to(_go_place())
			elif id != "you":
				_face(rig, player.position)


# --- Tasks ------------------------------------------------------------------------

## Opens a task with a patient: "history", "exam" or "scan", for a case.
func open_task(task_id: String, which_case: String) -> void:
	active = task_id
	mode = "task"
	# A message from the walk would sit over the task's own panels.
	hud.hide_toast()
	var task: TrainingTask
	if task_id == "chart":
		# What the doctor found out before the chart was written decides some lines.
		var forced := {}
		var rules: Dictionary = beat().get("chart_force", {})
		for line_id: String in rules:
			forced[line_id] = WardStory.holds(profile, str(rules[line_id]))
		task = ChartTask.new(which_case, _case_seed("chart"), _case_level(beat()), forced)
	elif task_id == "triage":
		task = TriageTask.new(which_case, _case_seed("triage"), _case_level(beat()), profile)
	elif task_id == "rota":
		task = RotaTask.new(which_case, _case_seed("rota"), _case_level(beat()), profile)
	elif task_id == "crisis":
		task = CrisisTask.new(which_case, _case_seed("crisis_" + which_case), _case_level(beat()),
			{"story": Crises.STORY_DAYS.get(profile.day, "") == which_case, "profile": profile})
	else:
		task = TrainingTask.make(task_id, 7 + profile.day * 3, which_case)
	if task_id == "scan":
		view = ScanView.new(task, self)
	elif task_id == "chart":
		# At the nurses' station, side by side with the intern who wrote it.
		view = ChartView.new(task, self)
		talking_with = (task as ChartTask).actor
		_camera_speaker = talking_with
	elif task_id == "triage":
		# Out at the ambulance bay, with the nurse running the line.
		view = TriageView.new(task, self)
		talking_with = (task as TriageTask).actor
		_camera_speaker = talking_with
		Music.cue("emergency")
	elif task_id == "rota":
		# At the nurses' station, with the head nurse before she walks out.
		view = RotaView.new(task, self)
		talking_with = (task as RotaTask).actor
		_camera_speaker = talking_with
	elif task_id == "crisis":
		# Wherever it happens, with whoever is in the middle of it.
		view = CrisisView.new(task, self)
		if door_crowd != null and which_case == "crowd":
			_door_crowd_task = task as CrisisTask
			door_crowd.dress(_door_crowd_task.facts)
		talking_with = (task as CrisisTask).actor
		_camera_speaker = talking_with
	else:
		var station := bed(active_bed)
		if task_id == "history":
			# Patients sit up to talk, and lie down to be examined.
			put((task as HistoryTask).actor, active_bed + ":sit")
			station.frame_for("talk")
			view = HistoryView.new(task, self)
			view.trainer = (task as HistoryTask).actor
		else:
			var exam := task as ExamTask
			if exam.body == "trauma":
				Music.cue("emergency")
			if exam.body != "wrist":
				put(exam.actor, active_bed + ":lie")
				station.uncover(true)
			else:
				# Sitting on the edge, the sore forearm held out to the doctor.
				var arm_rig: AvatarRig = rig_for(exam.actor)
				if arm_rig != null:
					arm_rig.set_gesture("hold")
					arm_rig.settle()
			station.frame_for(exam.body)
			view = ExamView.new(task, self)
	var coach := str(beat().get("coach", ""))
	if not coach.is_empty() and task_id != "history":
		view.trainer = coach
	view.name = "Training"
	view.can_retry = false
	view.done_text = "Back to the ward"
	if view is ExamView:
		(view as ExamView).examined.connect(func(spot_id: String) -> void:
			if rounds != null:
				rounds.on_examined(spot_id))
	var spot := str(BEDS.get(active_bed, ["", "", "Ward"])[2])
	if task_id == "scan":
		spot = "X-ray viewer"
	elif task_id in ["chart", "rota"]:
		spot = "Nurses' station"
	elif task_id == "triage":
		spot = "Ambulance bay"
	elif task_id == "crisis":
		spot = (task as CrisisTask).spot
	var shift := "Major incident" if task_id == "triage" else ("On call" if night else "Ward round")
	if task_id == "crisis":
		shift = "Crisis"
	if task_id == "rota":
		shift = "Strike day" if which_case == "strike_rota" else "Night cover"
	view.kicker_override = "%s · %s" % [shift, spot]
	_layer.add_child(view)
	_layer.move_child(view, talk_ui.get_index())
	view.no_leaving()
	view.done_pressed.connect(_on_done)
	view.task_finished.connect(_on_task_finished)
	var station_now := station_for(task_id)
	if station_now != null:
		station_now.reset_task(task)
	player.visible = task_id in ["chart", "triage", "rota", "crisis"]
	hud.set_talking(true)
	_camera_mode = "talk" if task_id in ["chart", "triage", "rota", "crisis"] else "close"


func _on_task_finished(task: TrainingTask) -> void:
	if task is OperationTask:
		_on_operation_finished(task as OperationTask)
		return
	if task is CprTask:
		_on_code_finished(task as CprTask)
		return
	if task is TrolleyTask:
		_on_run_finished(task as TrolleyTask)
		return
	var case_id := ""
	var right := false
	var seen: Array[String] = []
	var patient := ""
	if task is HistoryTask:
		var history := task as HistoryTask
		case_id = history.case_id
		seen = history.asked
		patient = history.actor
		right = history.notes().size() > 0 and bool(history.notes()[0]["ok"])
	elif task is ExamTask:
		var exam := task as ExamTask
		case_id = exam.case_id
		seen = exam.examined
		patient = exam.actor
		right = exam.diagnosed_right()
	elif task is ScanTask:
		var scan := task as ScanTask
		case_id = scan.case_id
		right = scan.answered_right()
	elif task is ChartTask:
		var chart := task as ChartTask
		case_id = chart.case_id
		seen = chart.found()
		right = chart.all_right()
		# What reaches the patient: the theatre team only knows what was fixed.
		for line_id in chart.missed():
			profile.set_flag(case_id + "_missed_" + line_id)
	elif task is TriageTask:
		var triage := task as TriageTask
		case_id = triage.case_id
		right = triage.all_right()
		# Who was sent to wait when they couldn't, for the story after.
		for casualty_id in triage.under_triaged():
			seen.append("under_" + casualty_id)
		profile.set_flag(case_id + "_under", not triage.under_triaged().is_empty())
	elif task is RotaTask:
		var rota := task as RotaTask
		case_id = rota.case_id
		right = rota.all_right()
		# Which rules gave way, and whether anyone was left with nobody.
		for rule in rota.broken_rules():
			seen.append(rule)
		profile.set_flag(case_id + "_gap", not rota.uncovered().is_empty())
	elif task is CrisisTask:
		var crisis := task as CrisisTask
		# Crisis flags carry a prefix: "dengue" or "crowd" alone could be anything.
		case_id = "crisis_" + crisis.case_id
		right = crisis.all_right()
		for step_id in crisis.wrong_steps():
			seen.append("missed_" + step_id)
		DayHooks.record_crisis(profile, right)
		if not right:
			# A wrong call leaves a mark on the days after (1.30.0).
			Marks.crisis_wrong(profile, crisis.case_id)
		if right:
			# Kept for good (the badge for every kind), unlike the day's flags.
			profile.set_flag("ever_right_crisis_" + crisis.case_id)
	profile.set_flag(case_id + "_done")
	profile.set_flag(case_id + "_right", right)
	if ChiefDays.is_chief_day(profile.day):
		ChiefDays.after_task(profile, task)
	for item: String in seen:
		profile.set_flag(case_id + "_" + item)
	if not patient.is_empty() and story.runner.start_trust(patient) >= 0:
		profile.change_trust(patient, 3 if right else -2, story.runner.start_trust(patient))
	var xp := TASK_XP + task.score() / 2
	profile.total_xp += xp
	var best := profile.record_score(task.id, task.score())
	results.append({"id": task.id, "case": case_id, "score": task.score(), "right": right})
	profile.pass_minutes(15)
	view.show_result("+%d XP%s" % [xp, " · new best" if best else ""])
	hud.refresh_profile()
	_refresh_hud()
	save_requested.emit()


## The music for the ward as it is now: calm by day, quiet at night, or
## the beat's own ("music": "emergency" for a crash call).
func _place_music() -> String:
	if place != "theatre" and place != "seminar":
		var beat_track := str(beat().get("music", ""))
		if not beat_track.is_empty():
			return beat_track
	if room != null:
		return "night"
	return "night" if night else "hospital"


func _close_task() -> void:
	if place == "ward":
		Music.cue(_place_music())
	if BEDS.has(active_bed):
		bed(active_bed).uncover(false)
		var held_out := bed(active_bed).patient
		if held_out != null and held_out.gesture == "hold":
			held_out.set_gesture("")
	if view != null:
		_layer.remove_child(view)
		view.queue_free()
		view = null
	player.visible = true
	active = ""


func _on_done() -> void:
	var was := active
	_close_task()
	if was == "cpr":
		_end_code()
		return
	if was == "run":
		_end_run()
		return
	_camera_mode = "talk"
	if was in Procedures.ids():
		_leave_theatre()
	_run_tasks()


## True while a task screen is open.
func in_task() -> bool:
	return view != null


func is_talking() -> bool:
	return story.is_playing() or not _held_steps.is_empty()


# --- Theatre and meetings ---------------------------------------------------------

## Moves the story to "ward", "theatre", "seminar" or a long story's room
## ("room:records"): only that room shows, with its own light and music,
## after a quick fade.
func _go_to_place(where: String) -> void:
	if where == place:
		return
	var was := place
	place = where
	if where != "casualty":
		_shut_bedside()
	if where != "ward":
		shut_round()
	if where == "ward" and player != null and player.position.y < -1.0:
		# Back up from the theatre or the seminar room: the doctor comes out
		# by the nurses' station, not still sitting far below the ward.
		put("you", "desk")
	theatre_set.visible = where == "theatre"
	table.visible = where == "theatre"
	seminar.visible = where == "seminar"
	_open_room(where.trim_prefix("room:") if where.begins_with("room:") else "")
	casualty.visible = where == "casualty"
	casualty.process_mode = Node.PROCESS_MODE_INHERIT if where == "casualty" else Node.PROCESS_MODE_DISABLED
	_light(night and where == "ward")
	if room != null:
		room.light(_environment, get_node_or_null("Sun") as DirectionalLight3D)
		_sky = _environment.background_color
	if not was.is_empty():
		overlay.fade("black", 0.01)
		overlay.fade("clear", 0.8)
		Music.cue("theatre" if where == "theatre" else _place_music())
		_camera_mode = "talk" if where not in ["ward", "casualty"] else "follow"
		settle_camera.call_deferred()


## Builds the room a long story goes to, and lets the last one go.
func _open_room(which: String) -> void:
	if room != null:
		rooms.remove_child(room)
		room.queue_free()
		room = null
	if not StoryRoom.has(which):
		return
	room = StoryRoom.new(which, not night)
	rooms.add_child(room)
	# Nobody goes down to the records room in a theatre cap.
	Theatre.undress_from_theatre(player)
	StaticBatch.optimise(room)


## The doctor and the team walk into theatre for the beat's operation:
## gowned, masked, in place round the table, and the brief before it starts.
func _enter_theatre(procedure: String) -> void:
	var entry := beat()
	_queued_procedure = procedure
	var data := Procedures.get_procedure(procedure)
	if entry.has("casebook"):
		data = Procedures.for_patient(data, ChiefDays.beat_setup(entry))
	mode = "story"
	hud.set_talking(true)
	var patient := str(entry.get("patient", ""))
	if not patient.is_empty():
		put(patient, "off")
	var team := _team(entry)
	var spots := ["lead", "scrub", "anaesthetist"]
	for index in spots.size():
		var who := str(team[index]) if index < team.size() else ""
		if who.is_empty():
			continue
		put(who, "theatre:" + spots[index])
		Theatre.dress_for_theatre(rig_for(who), spots[index] != "anaesthetist")
	put("you", "theatre:you")
	Theatre.dress_for_theatre(player)
	_go_to_place("theatre")
	theatre_set.show_operation(str(data.get("theatre", "Theatre 2")), "%s · %s" % [data.get("title", ""), data.get("patient", "")])
	_refresh_hud()
	if entry.has("brief"):
		_talk(str(entry["brief"]), str(team[2]) if team.size() > 2 and not str(team[2]).is_empty() else str(team[0]))
	else:
		open_operation(procedure)


## Opens the operation on the table with its screen. What the team knows
## (what the doctor found out on the ward) and how hard the case is come
## from the beat; the case itself is laid out at random.
func open_operation(procedure: String) -> void:
	var entry := beat()
	active = procedure
	mode = "task"
	hud.hide_toast()
	var setup := {"procedure": procedure, "called": profile.called(), "difficulty": _case_level(entry)}
	if entry.has("casebook"):
		# A Chief's patient on the table, and the day's pressure on the team.
		setup["casebook"] = ChiefDays.beat_setup(entry)
		setup["intensity"] = ChiefDays.intensity(profile, profile.day)
	var known: Dictionary = entry.get("op_flags", {})
	for key: String in known:
		setup[key] = WardStory.holds(profile, str(known[key]))
	var team := _team(entry)
	setup["lead"] = str(team[0]) if not team.is_empty() else "iyer"
	setup["scrub_nurse"] = str(team[1]) if team.size() > 1 else "tom"
	setup["anaesthetist"] = str(team[2]) if team.size() > 2 else "khan"
	operation = OperationTask.new(_case_seed(procedure), setup)
	operation.tremor = Life.tremor(profile)
	operation.profile = profile
	view = OperationView.new(operation, self, profile)
	view.name = "Training"
	view.done_text = "Back to the ward"
	_layer.add_child(view)
	_layer.move_child(view, talk_ui.get_index())
	view.done_pressed.connect(_on_done)
	view.task_finished.connect(_on_task_finished)
	table.reset_task(operation)
	player.visible = false
	hud.set_talking(true)
	_camera_mode = "close"
	Music.cue("theatre")
	_refresh_hud()


## The beat's theatre team (lead, scrub nurse, anaesthetist), with the
## doctor's own picks swapped in: "team_swap": [[1, "neha", "team_neha"]].
func _team(entry: Dictionary) -> Array:
	var team: Array = (entry.get("team", ["iyer", "tom", "khan"]) as Array).duplicate()
	for swap: Array in entry.get("team_swap", []):
		if int(swap[0]) < team.size() and WardStory.holds(profile, str(swap[2])):
			team[int(swap[0])] = str(swap[1])
	return team


## A number that is the same for this career, day and case, so a case is
## laid out the same way until the day is played again.
func _case_seed(procedure: String) -> int:
	return absi(hash("%s|%d|%s|%d" % [profile.name, profile.day, procedure, profile.total_xp])) % 1000003 + 1


## The case's difficulty: one of the beat's "levels", picked by the seed,
## likelier to be hard the further the career has gone (see DayHooks).
func _case_level(entry: Dictionary) -> String:
	var levels: Array = entry.get("levels", [])
	if levels.is_empty():
		return ""
	var dice := SeededRandom.new(_case_seed("level" + str(entry.get("id", ""))))
	return DayHooks.pick_level(levels, DayHooks.weights_for(profile), dice.next_float())


func _on_operation_finished(op: OperationTask) -> void:
	var patient := str(beat().get("patient", op.patient_first().to_lower()))
	var xp := int(OP_XP[op.outcome]) + OP_XP_PER_STAR * op.stars()
	profile.total_xp += xp
	var best := profile.record_score(op.id, op.score())
	profile.set_flag("op_%s_done" % patient)
	for outcome: String in OP_XP:
		profile.set_flag("op_%s_%s" % [patient, outcome], outcome == op.outcome)
	for which: String in op.happened:
		profile.set_flag("op_%s_%s" % [patient, which])
	var lead := str(op.setup.get("lead", "iyer"))
	var trust := {"won": 4, "struggled": 1, "failed": -3}
	profile.change_trust(lead, int(trust[op.outcome]), story.runner.start_trust(lead))
	if op.decisions_wrong == 0 and str(op.setup.get("anaesthetist", "khan")) == "khan" \
			and ("pressure" in op.happened or "reaction" in op.happened or "airway" in op.happened):
		profile.change_trust("khan", 3, story.runner.start_trust("khan"))
	if story.runner.start_trust(patient) >= 0:
		profile.change_trust(patient, {"won": 5, "struggled": 1, "failed": -2}[op.outcome], story.runner.start_trust(patient))
	results.append({"id": op.id, "case": patient, "score": op.score(), "right": op.outcome == "won"})
	DayHooks.record_operation(profile, op.outcome, op.title(), op.patient_name())
	if op.outcome == "failed":
		senses.shock(SHOCK["op_failed"])
	if ChiefDays.is_chief_day(profile.day):
		ChiefDays.after_operation(profile, op.outcome, bool(beat().get("sim", false)))
	profile.pass_minutes(55 if op.outcome == "won" else 80)
	view.show_result("+%d XP%s" % [xp, " · new best" if best else ""])
	hud.refresh_profile()
	_refresh_hud()
	save_requested.emit()


## Out of theatre, back on the ward: everyone in their own clothes, and
## the patient where the beat puts them after the operation.
func _leave_theatre() -> void:
	var entry := beat()
	for who: String in ["you", "iyer", "tom", "khan", "sethi", "rao", "bhatt", "neha", "bose"]:
		var rig := rig_for(who)
		if rig != null:
			Theatre.undress_from_theatre(rig)
	for who: String in ["tom", "khan", "neha", "bose"]:
		put(who, "off")
	_go_to_place("ward")
	_apply_puts(entry.get("put_back", []))
	var partner := rig_for(str(entry.get("with", "")))
	if partner != null and partner.visible:
		_face(player, partner.position)


# --- Night ------------------------------------------------------------------------

func _set_night(on: bool) -> void:
	Music.cue(_place_music())
	_light(on)


## The light: the ward by day or at night. The theatre and the seminar room
## always have their own lights on.
func _light(on: bool) -> void:
	_sky = NIGHT_SKY if on else DAY_SKY
	_environment.background_color = _sky
	_environment.ambient_light_color = Color("#8FA6C8") if on else Color("#DDE8F0")
	_environment.ambient_light_energy = 0.26 if on else 0.42
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		sun.light_energy = 0.32 if on else 0.8
		sun.light_color = Color("#B8C8F0") if on else Color("#FFF4E3")
	for lamp in _lamps:
		lamp.visible = on
	for window in windows:
		HospitalProps.outside(window, "night" if on else ("rain" if monsoon != null else "day"))


# --- Story hooks ------------------------------------------------------------------

func perform(step: Dictionary) -> Variant:
	var who := str(step.get("who", ""))
	match str(step["do"]):
		"arrive":
			# In at the door, then across the ward to a mark.
			put(who, "door")
			var to: Variant = mark(str(step.get("at", "desk:right")))
			var from: Variant = rounds.way_in() if rounds != null else null
			if from != null:
				(rig_for(who) as AvatarRig).position = from
				to = rounds.clear_place(to as Vector3) if to != null else from
			_send(who, to as Vector3 if to != null else DOOR, PEOPLE_SPEED)
			return func() -> bool: return not is_walking(who)
		"leave":
			(rig_for(who) as AvatarRig).sitting = false
			if rounds != null:
				rounds.forget(who)
			var out: Variant = rounds.way_in() if rounds != null else null
			_send(who, out as Vector3 if out != null else DOOR, PEOPLE_SPEED)
			_leaving["salim" if who == "rider" else who] = true
			return func() -> bool: return not is_walking(who)
		"put":
			put(who, str(step.get("at", "off")))
			return 0.0
		"room":
			return room.act(str(step.get("what", ""))) if room != null else 0.0
		"card":
			# A card over a dark screen, then the ward comes back.
			var time := float(step.get("time", 2.4))
			overlay.card(str(step.get("title", "")), str(step.get("text", "")), time)
			_clear_in = time
			return time
		"page":
			hud.set_pager(story.runner.fill(str(step.get("text", ""))))
			Sfx.play(self, "pager", -6.0)
			return 0.6
	return null


func on_line(speaker: String, listener: String) -> void:
	_camera_speaker = speaker
	if rounds != null:
		rounds.on_line(speaker, listener)


# --- Input ------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if hud.menu_open():
		return
	if tabletop.input(event, _press_at, _pressed):
		return
	if bedside != null and bedside.input(event) or rounds != null and rounds.input(event):
		return
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_press_at = button.position
			_pressed = true
			if view != null and not view.result_open():
				view.heard += 1
				view.world_press(button.position)
		elif _pressed:
			_pressed = false
			if view != null and not view.result_open():
				view.world_release(button.position)
			if button.position.distance_to(_press_at) < 24.0:
				tap(button.position)
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _pressed and view != null and not view.result_open():
		view.world_move(motion.position)
		view.world_drag(motion.relative)


## Two fingers hold what stands there: the first one was no tap, and no cut
## (TwoFingers).
func let_go() -> void:
	if _pressed and view != null and not view.result_open():
		view.world_release(_press_at)
	_pressed = false
	_press_at = Vector2.INF


func _on_menu_choice(choice: String) -> void:
	if choice == "table":
		tabletop.toggle()
	elif choice != "resume":
		menu_choice.emit(choice)


# --- Every frame ------------------------------------------------------------------

func _process(delta: float) -> void:
	update(delta)


## Time passes only here, so tests and the screenshot tool can play the day.
func update(delta: float) -> void:
	if hud != null and hud.menu_open():
		# The game waits while the menu, the settings or the career map is open:
		# no patient gets worse behind it.
		return
	_step = delta
	tabletop.tick(delta)
	if bedside != null:
		bedside.tick(delta)
	if rounds != null:
		rounds.tick(delta)
	if tabletop.waits() or (bedside != null and bedside.waits()) or (rounds != null and rounds.waits()):
		# Looking for a table to stand on: the hospital waits, the phone doesn't.
		_place_camera(0.0)
		return
	if eyes != null:
		eyes.tick(delta)
		return
	if not mirror_next.is_empty() and _free_for_eyes():
		var moment := mirror_next
		mirror_next = ""
		open_eyes(MirrorMoment.new(moment, profile))
		return
	if not _held_steps.is_empty():
		var steps := _held_steps
		_held_steps = []
		story.play(steps)
	overlay.tick(delta)
	if room != null:
		room.tick(delta)
	if _clear_in > 0.0:
		_clear_in -= delta
		if _clear_in <= 0.0:
			overlay.fade("clear", 0.8)
	# The story waits while the doctor picks themselves up off the floor (or
	# is about to go down).
	var falling := fall != null or (faint != null and (faint.holding() or faint.stage == "warn"))
	if _intro_in > 0.0 and not falling:
		_intro_in -= delta
		if _intro_in <= 0.0:
			_next_beat()
	if _day_card_in > 0.0 and not falling:
		_day_card_in -= delta
		if _day_card_in <= 0.0:
			_show_day_card()
	if _beat_in > 0.0 and not falling:
		_beat_in -= delta
		if _beat_in <= 0.0:
			var current := beat()
			if current.has("talk") and not current.has("go"):
				_talk(str(current["talk"]), str(current.get("with", "")))
			elif current.has("go"):
				# A moment passing, then the walk to wherever it happens.
				_paged_at = profile.minutes
				_back_to_walking()
				if not hud.pager_text().is_empty():
					Sfx.play(self, "pager", -6.0)
			else:
				_finish_beat()
	if _end_in > 0.0:
		# A tap on the end-of-day card cuts it short.
		_end_in = minf(_end_in - delta, overlay.card_left())
		if _end_in <= 0.0:
			day_finished.emit()
			return
	_tick_shift(delta)
	if feelings != null:
		feelings.tick(delta)
	if passing != null:
		passing.tick(delta)
	if _answer_line != 0:
		# A recorded answer keeps its own clock (the story's lines tick theirs).
		if Speech.speaking(_answer_line):
			Speech.tick(delta)
		else:
			_answer_line = 0
	_settle_crowd()
	story.update(delta)
	_update_routes(delta)
	_settle_crowd()
	_tick_body(delta)
	_tick_fall(delta)
	_tick_senses(delta)
	_tick_hands(delta)
	if mode == "code" and view == null:
		_tick_code(delta)
	if mode == "walk" and player.moving > 0.05:
		_check_spill()
	if monsoon != null:
		_tick_rains(delta)
	if door_crowd != null:
		_tick_door_crowd(delta)
	if view != null:
		view.tick(delta)
		var station := station_for(active)
		if station != null and view != null:
			station.show_task(view.task, delta)
	_offer_bedside()
	_place_camera(UiKit.motion_weight(minf(1.0, delta * 4.0)))
	_update_tags()


func settle_camera() -> void:
	if not is_inside_tree():
		return
	_place_camera(1.0)
	_update_tags()


func _place_camera(weight: float) -> void:
	if faint != null and faint.eyes() and fall != null and fall.doll != null and is_instance_valid(fall.doll):
		tabletop.cut()
		_place_eyes()
		tabletop.view.hold(camera, _environment, _sky, false)
		_close_rooms(true)
		return
	if active == "run" and _camera_mode == "close":
		# Riding with the trolley: no easing, or the corridor swims.
		weight = 1.0
	var goal: Vector3
	var target: Vector3
	var offset := 0.0
	var fov := 42.0
	var partner := rig_for(talking_with)
	if _camera_mode == "close" and not active.is_empty() and station_for(active) != null:
		var station := station_for(active)
		goal = station.at(station.close_from)
		target = station.at(station.close_at)
		fov = station.close_fov
		offset = station.close_offset
	elif place == "casualty":
		var pose := casualty.camera_pose(player.position)
		if seeing != null and _card_cubicle >= 0 and mode == "patient":
			# With the card open on the right: the cubicle, from the aisle,
			# set left of the middle so the card doesn't cover the patient.
			var spot := casualty.doctor_spot(_card_cubicle)
			pose = [spot + Vector3(1.4, 2.4, 3.4), spot + Vector3(-0.2, 0.7, -0.8)]
			offset = 0.9
		goal = pose[0]
		target = pose[1]
	elif place != "ward":
		# The theatre team round the table, or the meeting round its table,
		# leaning a little towards whoever speaks.
		var pose := _room_pose()
		goal = pose[0]
		target = pose[1]
		var speaker := rig_for(_camera_speaker)
		if speaker != null and speaker.visible and speaker.position.y < -10.0:
			target = target.lerp(speaker.position + Vector3(0, 1.1 if speaker.sitting else 1.3, 0), 0.12 if room != null else 0.3)
		fov = 44.0
		if room != null:
			fov = StoryRoom.TALK["fov"]
			offset = StoryRoom.TALK["offset"]
	elif _camera_mode == "talk" and partner != null and partner.visible and bed_of(partner) != null:
		# A patient in bed: from the end of the bed, everyone round it.
		var home := bed_of(partner)
		goal = home.at(Vector3(0.35, 2.5, 3.0))
		target = home.at(Vector3(0.0, 0.8, -0.3))
		if _at_the_foot(home):
			# Somebody stands right there: from the corner, past their shoulder,
			# or all there is to see of the patient is the back of a head.
			var corner := -1.0 if not home.turned else 1.0
			goal = home.at(Vector3(1.45 * corner, 2.5, 3.0))
			target = home.at(Vector3(-0.05 * corner, 0.9, 0.0))
		fov = 44.0
		offset = 0.5
	elif _camera_mode == "talk" and partner != null and partner.visible \
			and _rest_point(partner).distance_to(LIGHTBOX) < 2.2 and player.position.distance_to(LIGHTBOX) < 2.2:
		# At the X-ray viewer, by the end wall: from out in the aisle, between
		# the beds and the trolley, looking back at everyone round the films.
		var box := stations["scan"] as LabStation
		goal = box.at(Vector3(-0.6, 2.1, 4.3))
		target = box.at(Vector3(-0.1, 1.15, 1.0))
		offset = 0.62
	elif _camera_mode == "talk" and partner != null and partner.visible:
		var me := player.position
		var other := _rest_point(partner)
		var middle := (me + other) / 2.0
		var across := Vector3(other.x - me.x, 0, other.z - me.z)
		across = across.normalized() if across.length() > 0.01 else Vector3(1, 0, 0)
		var side := Vector3(-across.z, 0, across.x)
		if side.z < -0.05 or (absf(side.z) <= 0.05 and side.x > 0.0):
			side = -side
		var looking := (side + Vector3(0, 0, 0.75)).normalized()
		var spot := middle + looking * 3.9
		if spot.x < ROOM_MIN_X or spot.x > ROOM_MAX_X:
			# By an end wall (the X-ray viewer): look from the room's side, not
			# from behind the wall.
			looking = (-side + Vector3(0, 0, 0.75)).normalized()
		var speaker := rig_for(_camera_speaker)
		var speaker_spot := speaker.position if speaker != null and speaker.visible else other
		var lean := middle.lerp(Vector3(speaker_spot.x, 0, speaker_spot.z), 0.25)
		var height := 0.95 if partner.sitting or partner.lying else 1.22
		goal = middle + looking * 3.9 + Vector3(0, 1.9, 0)
		target = lean + Vector3(0, height, 0)
		offset = 0.62
	elif _camera_mode == "crowd" and door_crowd != null:
		# The moment after the crisis card: the crowd at the door.
		# One wide view from in front of the desk, high, so a surge stays in
		# the picture and nobody at the desk stands in the way.
		goal = CROWD_VIEW[0]
		target = CROWD_VIEW[1]
	else:
		var focus := player.position
		var place := _go_place() if mode == "walk" or mode == "approach" else ""
		if heading == "casualty":
			# On the way to casualty: lean towards its door, not the story's place.
			focus = focus.lerp(Vector3(DOOR.x, 0, DOOR.z), 0.55)
		elif not place.is_empty():
			# Lean towards where the doctor is going, so it's on screen.
			var there := _tag_point(place)
			focus = focus.lerp(Vector3(there.x, 0, there.z), 0.55)
		# Never lean so far that the doctor walks off the screen (the place's
		# tag points the way from the edge when it's out of view).
		var lean := Vector3(focus.x - player.position.x, 0, focus.z - player.position.z)
		if lean.length() > LEAN_MOST:
			focus = player.position + lean.normalized() * LEAN_MOST
		focus.x = clampf(focus.x, -6.2, 6.4)
		focus.z = clampf(focus.z, -1.2, 1.4)
		goal = focus + Vector3(0, 5.6, 6.6)
		target = focus + Vector3(0, 0.3, -1.6)
		if mode == "fall":
			# On the floor, with a long line on the toast: look a little past
			# the doctor, so they sit lower on the screen, clear of it.
			target.z -= 0.8
	_camera_target = _camera_target.lerp(target, weight) if weight < 1.0 else target
	_shot_at = _shot_at.lerp(goal, weight) if weight < 1.0 else goal
	_shot_offset = lerpf(_shot_offset, offset, weight)
	_shot_fov = lerpf(_shot_fov, fov, weight)
	camera.position = _shot_at
	camera.h_offset = _shot_offset
	camera.designed_fov = _shot_fov
	camera.look_at(_camera_target)
	if faint != null and not GameSettings.current.reduce_motion:
		# The room tipping as the floor goes soft.
		camera.rotate_object_local(Vector3(0, 0, 1), faint.roll())
	tabletop.view.hold(camera, _environment, _sky, night and place == "ward")
	if view is OperationView:
		(view as OperationView).hold_camera(camera, _environment, _sky)
	if bedside != null:
		bedside.hold(camera, _step)
	if rounds != null:
		rounds.hold(camera, _step)
	_cut_away_side(place == "ward" and not (rounds != null and rounds.showing()) and (in_side_room(target) or in_side_room(player.position)), weight)
	var clear: float = {"talk": AvatarRig.CLEAR_TALK, "close": AvatarRig.CLEAR_WORK}.get(_camera_mode, 0.0) if place == "ward" else 0.0
	for id: String in people:
		var rig := rig_for(id)
		if rig != null and is_instance_valid(rig):
			rig.keep_clear(camera, clear if id != talking_with else 0.0)
	_close_rooms(tabletop.view.blend > 0.0 or bedside != null and bedside.showing() or rounds != null and rounds.showing() \
		or view is OperationView and (view as OperationView).first_person())


## Ceilings and front walls, while the camera is down among the people and
## no other view shows the room its own way.
func _close_rooms(away: bool) -> void:
	for lid in _lids:
		lid.follow(camera, _environment, away)


## True while somebody stands at the foot of a bed.
func _at_the_foot(home: WardBed) -> bool:
	var foot := home.mark("foot")
	for id: String in people:
		var rig := rig_for(id)
		if rig != null and rig != home.patient and rig.visible and not rig.sitting and not rig.lying \
				and Vector2(rig.position.x - foot.x, rig.position.z - foot.z).length() < 0.6:
			return true
	return false


## True while the camera would follow the doctor about, with no talk, task
## or card that needs a close shot (TableView shows the model then).
func wide_shot() -> bool:
	return _camera_mode == "follow" and mode in ["walk", "approach", "story"] and faint == null and fall == null \
		and seeing == null and view == null


func hud_layer() -> CanvasLayer:
	return _layer


## Everybody showing in the room, as {rig, as}: "you", a colleague's id,
## "bed" (lying or sitting in one), "waiting" (in casualty) or "nurse".
func faces() -> Array[Dictionary]:
	var found: Array[Dictionary] = [{"rig": player, "as": ["you"]}]
	var thinkers: Dictionary = TableView.data()["thoughts"]
	if place == "casualty":
		for patient in shift.patients if shift != null else []:
			var rig := casualty.rig_of(patient)
			if rig != null and is_instance_valid(rig) and rig.visible and patient.state in ["waiting", "seeing", "done"]:
				found.append({"rig": rig, "as": WardTable.lists_for(patient.age, patient.sex())})
	var beds: Array[AvatarRig] = []
	if place == "ward":
		for bed_id: String in BEDS:
			var rig := bed(bed_id).patient
			if rig != null and is_instance_valid(rig) and rig.visible:
				beds.append(rig)
				found.append({"rig": rig, "as": WardTable.lists_in_bed(_id_of(rig))})
	for id: String in people:
		var rig := rig_for(id)
		if rig == null or not rig.visible or rig in beds or absf(rig.position.y - player.position.y) > 10.0:
			continue
		if thinkers.has(id):
			found.append({"rig": rig, "as": [id]})
	return found


## True for a point inside the side room (behind its glass and front wall).
static func in_side_room(point: Vector3) -> bool:
	return point.x > 5.9 and point.z < -1.06


## Fades the side room's front wall out while the camera looks into the room
## or follows the doctor inside it, and back in once it looks elsewhere:
## otherwise a talk at the side room's bed is a close-up of a wall.
func _cut_away_side(open: bool, weight: float) -> void:
	for part in _side_front:
		part.transparency = lerpf(part.transparency, 1.0 if open else 0.0, weight)
		part.visible = part.transparency < 0.98


func _room_pose() -> Array:
	if place == "seminar":
		return seminar.camera_pose()
	if room != null:
		var pose := room.camera_pose()
		return [rooms.position + (pose[0] as Vector3), rooms.position + (pose[1] as Vector3)]
	return [table.at(Vector3(-1.6, 2.5, 3.3)), table.at(Vector3(0.2, 1.0, -0.2))]


## The bed someone is lying or sitting on, or null.
func bed_of(rig: AvatarRig) -> WardBed:
	for bed_id: String in BEDS:
		if bed(bed_id).patient == rig:
			return bed(bed_id)
	return null


## Where someone is on the floor: a lying patient's middle, not their feet.
func _rest_point(rig: AvatarRig) -> Vector3:
	if rig.lying:
		for bed_id: String in BEDS:
			if bed(bed_id).patient == rig:
				return bed(bed_id).at(Vector3(0, 0, -0.15))
	return Vector3(rig.position.x, 0, rig.position.z)


func _update_tags() -> void:
	var walking := mode == "walk" or mode == "approach"
	var in_ward := self.place == "ward"
	var place := _go_place() if walking and in_ward else ""
	hud.start_crowd()
	for key: String in ["bed1", "bed2", "bed3", "bed4", "bed5", "bed6", "side", "trolley", "desk", "lightbox"]:
		hud.set_tag("place_" + key, _tag_text(key), _screen_of(_tag_point(key)), walking and key == place, true, true)
	_update_casualty_tags(walking and not (bedside != null and bedside.showing()))


## A point behind the camera, put where it would be on screen if the camera
## turned to it (far off the edge on that side), so its tag can point there.
func _behind_point(point: Vector3) -> Vector2:
	var local := camera.global_transform.affine_inverse() * point
	var view := get_viewport().get_visible_rect().size
	var direction := Vector2(local.x, -local.y)
	if direction.length() < 0.001:
		direction = Vector2(0, 1)
	return view / 2.0 + direction.normalized() * view.length()


# --- Casualty ---------------------------------------------------------------------

## Today's casualty, from the day's first minute (none before Day 4).
func _start_shift() -> void:
	casualty.clear_all()
	_close_panel()
	shift = ShiftDay.make(profile, profile.day, profile.minutes)
	heading = ""
	late_beats = 0
	casualty_xp = 0
	_clock_carry = 0.0
	_paged_at = -1
	_toasts.clear()
	_toast_in = 0.0
	_board_text = ""
	_shift_over_said = false
	_diverted_day = -1
	_deaths.clear()
	_close_family()
	if feelings != null:
		feelings.reset()
	if passing != null:
		passing.reset()
	if shift != null and shift.forgotten_patient() != null:
		_queue_toast(Fates.handover_line(profile.day), 2, false)


## The free clock, casualty catching up with it, its bodies and messages.
func _tick_shift(delta: float) -> void:
	if shift == null:
		return
	# Not while another app is in front, either: nobody gets worse while the
	# doctor answers a message.
	var free := mode in ["walk", "approach"] and place in ["ward", "casualty"] and view == null \
		and not story.is_playing() and not FrameBudget.away
	if free:
		var end := ShiftDay.end_minute(night)
		if profile.minutes < end:
			_clock_carry += delta * CLOCK_RATE
			var whole := int(_clock_carry)
			if whole > 0:
				_clock_carry -= whole
				profile.pass_minutes(mini(whole, end - profile.minutes))
		elif not _shift_over_said:
			_shift_over_said = true
			var done := str(beat().get("id", "")) == "sign_off"
			_queue_toast("Your shift's over. Hand over at the nurses' station." if done
				else "Your shift's over, on paper. Today's story isn't.", 3, true)
	_catch_up()
	if place == "casualty":
		casualty.sync(shift, delta, [player])
	if profile.minutes != _shown_minute:
		_shown_minute = profile.minutes
		hud.set_clock("Day %d · %s · %s" % [profile.day, profile.clock_text(), _place_title()])
		if place == "casualty" and mode in ["walk", "approach"]:
			_refresh_casualty_hud()
	_tick_toasts(delta)
	_open_family()


## True once the doctor has done anything for a patient.
func _was_seen(patient: ShiftPatient) -> bool:
	return patient.decided() or patient.examined or not patient.asked.is_empty() or not patient.ordered.is_empty()


## The family scene for the next death, once the doctor is free to go (not
## in a conversation, a task or a patient's card).
func _open_family() -> void:
	if family != null or _deaths.is_empty() or mode not in ["walk", "approach"]:
		return
	var next: Dictionary = _deaths.pop_front()
	_stop_answer()
	mode = "family"
	player.moving = 0.0
	hud.set_talking(true)
	if bedside != null and bedside.showing():
		# In the player's own room there is no corridor to walk down.
		_show_family(next)
		return
	var patient: ShiftPatient = next["patient"]
	walk_then("family", {"them": "him" if patient.sex() == "m" else "her"}, _show_family.bind(next), patient)


func _show_family(next: Dictionary) -> void:
	family = FamilyCard.new(next["patient"], str(next["text"]))
	family.finished.connect(_on_family_done)
	_layer.add_child(family)
	_layer.move_child(family, overlay.get_index())


func _on_family_done(telling: String) -> void:
	profile.add_count("told_" + telling, 1)
	if family != null and family.patient != null:
		Record.note(profile, "told", {"n": family.patient.full_name(), "w": telling})
		want_mirror(Heart.after_family(profile, family.patient.fault))
	# Telling a family stays with the doctor for a while.
	senses.shock(SHOCK["family"])
	if telling == "plain":
		profile.change_trust("priya", 2)
	elif telling == "nurse":
		profile.change_trust("priya", -2)
	_close_family()
	_back_to_walking()


func _close_family() -> void:
	if family != null:
		_layer.remove_child(family)
		family.queue_free()
		family = null


## The wall of names, over the ward, until Done.
func open_wall() -> void:
	if wall != null:
		return
	mode = "family"
	player.moving = 0.0
	hud.set_talking(true)
	wall = WallPanel.new(profile.wall, profile)
	wall.closed.connect(func() -> void:
		_layer.remove_child(wall)
		wall.queue_free()
		wall = null
		_back_to_walking())
	_layer.add_child(wall)
	_layer.move_child(wall, overlay.get_index())


# --- The doctor's own ----------------------------------------------------------------

## A hard moment has just passed: the doctor goes to the washroom (Heart).
func want_mirror(moment: String) -> void:
	if not moment.is_empty() and not WardFeelings.hold and not OwnEyes.hold:
		mirror_next = moment


## True when nothing else has the doctor: no task, card, talk or fall, and
## no patient lying in the player's own room.
func _free_for_eyes() -> bool:
	return mode in ["walk", "approach"] and view == null and family == null and wall == null and not story.is_playing() \
		and fall == null and faint == null and code_patient == null and not hud.phone_open() \
		and not (bedside != null and bedside.showing()) and not (rounds != null and rounds.showing()) and not tabletop.on()


## A walk through the doctor's own eyes (EyesWalk), once a career, and then
## whatever comes after it. Straight on to that when the walk's been walked.
func walk_then(walk_id: String, words: Dictionary, then: Callable, patient: ShiftPatient = null) -> void:
	if OwnEyes.hold or EyesWalk.done(profile, walk_id):
		then.call()
		return
	var walk := EyesWalk.make(walk_id, profile, words)
	if walk is FamilyWalk and patient != null:
		(walk as FamilyWalk).who = FamilyCard.family_for(patient)
	open_eyes(walk, then)


## Opens a scene of the doctor's own over the ward.
func open_eyes(scene: OwnEyes, then: Callable = Callable()) -> void:
	player.moving = 0.0
	_stop_answer()
	eyes = scene
	_after_eyes = then
	scene.finished.connect(_close_eyes)
	for layer: Node in find_children("*", "CanvasLayer", false, false):
		if (layer as CanvasLayer).visible:
			(layer as CanvasLayer).visible = false
			_under_eyes.append(layer)
	scene.begin(self)


func _close_eyes() -> void:
	for layer in _under_eyes:
		if is_instance_valid(layer):
			(layer as CanvasLayer).visible = true
	_under_eyes.clear()
	eyes.end()
	eyes = null
	var then := _after_eyes
	_after_eyes = Callable()
	if then.is_valid():
		then.call()
	save_requested.emit()


## The family scene open now, for tests.
func family_card() -> FamilyCard:
	return family


## Steps casualty on to the clock and says what happened.
func _catch_up() -> void:
	if shift == null:
		return
	# Only a doctor who is here and free runs an arrest; anyone else's goes
	# to the crash team, as it always did.
	shift.responders = place == "casualty" and mode in ["walk", "approach", "patient"] and view == null \
		and family == null and code_patient == null and not story.is_playing() and faint == null
	for event in shift.advance_to(profile.minutes):
		_on_shift_event(event)
	if seeing != null and not seeing.is_here():
		if panel != null and not panel.showing_result():
			_close_panel()
			_back_to_walking()
		elif heading == "cubicle":
			heading = ""
			seeing = null
			_routes.erase("you")
			player.moving = 0.0


## Which of casualty's events the doctor hears about, and how loudly. Away
## from casualty only what matters: a red patient, someone turning, a crash,
## a result the doctor is waiting for.
func _on_shift_event(event: Dictionary) -> void:
	var patient: ShiftPatient = event.get("patient")
	var text := str(event.get("text", ""))
	if text.is_empty():
		return
	var here := place == "casualty"
	match str(event.get("kind", "")):
		"arrived":
			if patient != null and not patient.known_id.is_empty():
				ShiftDay.note_return(profile, patient.known_id)
			var red := patient != null and patient.triage() == "red"
			if red:
				_queue_toast(text, 2, true)
			elif here:
				_queue_notice("arrived", patient, text, 1, false)
		"result":
			# Not for the patient whose card is open: the card shows it. In
			# casualty the cubicle's name tag says so; away, a pop-up does.
			if patient != null and patient.state == "seeing" and not (seeing == patient and panel != null):
				patient.unread += 1
				if not here:
					_queue_notice("result", patient, text, 2, false)
		"worse":
			if here and patient != null and casualty.rig_of(patient) != null:
				_show_worse(patient)
			else:
				_queue_notice("worse", patient, text, 3, true)
		"crashed":
			_queue_toast(text, 4, true)
		"arrest":
			if patient != null and place == "casualty" and code_patient == null:
				_code_blue(patient, text)
			else:
				_queue_toast(text, 4, true)
		"revived":
			_queue_toast(text, 3, false)
		"run":
			_queue_toast(text, 2, false)
		"died":
			# Heard about anywhere: the name goes on the wall now. The family
			# of someone the doctor saw is waiting when the doctor is free
			# (two at most: a long jump of the clock can't stack a queue of
			# grief); someone nobody got to is a page.
			if patient != null:
				_streak = 0
				ShiftDay.note_death(profile, patient)
				Life.grieve(profile, Life.death_grief(bool(event.get("ran", false)), _was_seen(patient), patient.fault))
				if patient.special == "stop":
					# Her family was beside her, and hears it from Priya: no
					# bad news to break, only the board to update.
					_queue_toast(text, 2, false)
				elif (_was_seen(patient) or bool(event.get("ran", false))) and _deaths.size() < 2:
					_deaths.append({"patient": patient, "text": text})
				else:
					_queue_toast(text, 4, true)
					senses.shock(SHOCK["paged_death"])
		"critical":
			_queue_toast(text, 3, true)
		"back":
			_queue_toast(text, 2, false)
		"left":
			if here:
				_queue_toast(text, 1, false)
		"visit":
			# A cured patient from an earlier day, with sweets: casualty's
			# thanks, heard about anywhere.
			var gift := int(event.get("xp", 0))
			profile.total_xp += gift
			casualty_xp += gift
			hud.refresh_profile()
			ShiftDay.note_return(profile, str((event.get("entry", {}) as Dictionary).get("id", "")))
			profile.add_count(Diary.THANKS, 1)
			_queue_toast("%s +%d XP." % [text, gift], 1, false)
		"diverted":
			# Once a day is enough to know casualty is full, and it isn't
			# put the same way every time.
			if here and _diverted_day != profile.day:
				_diverted_day = profile.day
				var said: Array = Feelings.rule("diverted_lines", [])
				_queue_toast(str(said[absi(hash("diverted|%d" % profile.day)) % said.size()]) if not said.is_empty() else text, 1, false)
		"moment", "silly", "lift":
			if feelings != null:
				feelings.on_event(event)


## The rains (physics part 3): rain on the windows, two leaks into buckets,
## puddles by the door and round the buckets, a yellow sign. Buckets go in
## open floor away from everywhere people are put, so no story mark is ever
## under one.
func _start_rains() -> void:
	if monsoon != null:
		monsoon.queue_free()
		monsoon = null
	if not Monsoon.on(profile, profile.day):
		return
	monsoon = Monsoon.new(profile, profile.day, walk_area, ShiftDay.hospital_seed(profile) * 31 + profile.day)
	add_child(monsoon)
	var panes: Array = []
	for window in windows:
		panes.append(window.position)
	var marks: Array[Vector3] = [DOOR, DESK + Vector3(0, 0, 0.85), FAMILY]
	for id: String in BEDS:
		for how: String in ["side", "other", "foot"]:
			var at: Variant = bed(id).mark(how)
			if at is Vector3:
				marks.append(at as Vector3)
	for name_: String in ["desk:left", "desk:right", "desk:far", "desk:behind", "lightbox", "lightbox:left",
			"lightbox:right", "lightbox:far", "family:1", "family:2", "family:3"]:
		var at: Variant = mark(name_)
		if at is Vector3:
			marks.append(at as Vector3)
	var open_floor: Array = []
	var x := -8.0
	while x <= 8.4:
		var z := -2.0
		while z <= 2.6:
			var spot := Vector2(x, z)
			var clear := true
			for offset: Vector2 in [Vector2.ZERO, Vector2(0.6, 0), Vector2(-0.6, 0), Vector2(0, 0.6), Vector2(0, -0.6)]:
				if not walk_area.is_walkable(spot + offset):
					clear = false
			for at: Vector3 in marks:
				if spot.distance_to(Vector2(at.x, at.z)) < 1.4:
					clear = false
			if clear:
				open_floor.append(spot)
			z += 0.8
		x += 0.8
	# Water walked in at the door first (the sign goes by that one), then the
	# aisle.
	var puddle_spots: Array = [Vector2(DOOR.x - 1.3, DOOR.z + 0.1)]
	for spot: Vector2 in open_floor:
		if absf(spot.y - 0.6) < 1.2:
			puddle_spots.append(spot)
	monsoon.build(panes, open_floor, puddle_spots)
	# Overcast: greyer light through the windows by day.
	if not night:
		for window in windows:
			HospitalProps.outside(window, "rain")
		_environment.ambient_light_energy = 0.34
	var line := monsoon.morning_line()
	if not line.is_empty():
		_queue_toast(line, 1, false)


func _tick_rains(delta: float) -> void:
	var walking := _routes.has("you")
	if monsoon.tick(delta, player if place == "ward" and fall == null and faint == null else null, walking):
		_slipped()
	if monsoon.take_sign_knock():
		var line := monsoon.sign_line()
		if not line.is_empty():
			_queue_toast(line, 2, false)


## A wet floor took the doctor's feet (Monsoon): a hand goes out to the
## nearest bed or the counter, if one is in reach; far too tired to catch
## it, the slip is a fall (it has its own line), unless that hand held on.
func _slipped() -> void:
	profile.add_count("monsoon_slips", 1)
	var grab := grab_spot(player.global_position)
	if not grab.is_empty():
		_grab(grab["at"])
	var falls := Life.tremor(profile) >= FALL_FROM and _fall_rng.chance(FALL_CHANCE)
	var saved := falls and not grab.is_empty() and _fall_rng.chance(GRAB_SAVES)
	if saved:
		profile.add_count("grab_saves", 1)
	elif falls and _fall("slip", monsoon.slide_way() * SLIP_FALL):
		return
	var line := saved_line(profile, str(grab.get("what", ""))) if saved else ""
	if line.is_empty():
		line = monsoon.slip_line()
	if not line.is_empty():
		_queue_toast(line, 3, false)
		_toast_in = minf(_toast_in, 0.4)


## The crowd crisis (physics part 3): half the colony at the ward door,
## the guard holding them, the glass door wide open. The family already
## stands at the family marks (they don't move); the rains' sign, if it's
## raining, can go over too.
func _start_door_crowd() -> void:
	if door_crowd != null:
		door_crowd.queue_free()
	if ward_door != null:
		ward_door.close()
	door_crowd = DoorCrowd.new(profile, walk_area, _case_seed("crowd_push"))
	add_child(door_crowd)
	var seated: Array = []
	for name_: String in ["family:1", "family:2", "family:3"]:
		var at: Vector3 = mark(name_)
		seated.append(Vector2(at.x, at.z))
	var extra: Array = []
	if monsoon != null and monsoon.sign != null:
		extra.append(monsoon.sign)
	door_crowd.build(get_node_or_null("Door") as Node3D, seated, extra)
	_door_crowd_task = null
	_door_crowd_in = -1.0


func _tick_door_crowd(delta: float) -> void:
	if _door_crowd_task != null:
		door_crowd.read(_door_crowd_task)
		if _door_crowd_task.finished:
			_door_crowd_task = null
	if not door_crowd.push.leaving and str(beat().get("crisis", "")) != "crowd":
		# The beat ended some other way (a skip): they go anyway.
		door_crowd.leave()
	door_crowd.tick(delta)
	if _door_crowd_in > 0.0:
		_door_crowd_in -= delta
		if _door_crowd_in <= 0.0:
			_camera_mode = "talk"
			_run_tasks()


## The doctor's body (physics for your doctor): shoulders that touch when
## the doctor squeezes past someone, a drip stand rocked on the way by.
func _tick_body(delta: float) -> void:
	if not _routes.has("you"):
		body.rest(delta)
	body.weight.tired = Life.tremor(profile)
	if Life.glass_today(profile):
		# It wears off.
		senses.tired = body.weight.tired
	_tick_sip(delta)
	body.weight.tick(delta)
	var below := _in_casualty(player)
	var bumped := body.people(_everyone(), delta, casualty.walk_area if below else walk_area)
	if not bumped.is_empty():
		profile.add_count("bumps", 1)
	if not bumped.is_empty() and mode == "walk" and place in ["ward", "casualty"]:
		var told := DoctorBody.bump_told(profile, _id_of(bumped[0]))
		if not str(told[0]).is_empty():
			_queue_toast(str(told[0]), 1, false, told[1])
	var things: Array = (casualty.floor_props if below else floor_props).duplicate()
	if door_crowd != null:
		for thing in door_crowd.props:
			if monsoon == null or thing != monsoon.sign:
				things.append(thing)
	body.watch = things


## The cast id of someone on the ward, or "" (someone in casualty's queue).
func _id_of(rig: AvatarRig) -> String:
	for id: String in people:
		if people[id]["rig"] == rig:
			return id
	return ""


## A tired doctor walking past the chai or the files (stage 29): over it
## goes, and a nurse has something to say about it.
func _check_spill() -> void:
	if place not in ["ward", "casualty"] or heading == "glass":
		return
	var prop := spills.check(Life.tremor(profile), player.global_position, place)
	if prop == null:
		return
	# The doctor lurches and a hand goes out to steady itself; whatever the
	# hand hits goes over.
	body.weight.stumble_into(prop.global_position, _spilled.bind(prop))


func _spilled(prop: LooseProp) -> void:
	if not is_instance_valid(prop) or not prop.is_inside_tree():
		return
	var hand: Variant = body.weight.hand()
	var from: Vector3 = hand if hand != null else player.global_position
	var away := prop.global_position - from
	away.y = 0.0
	if away.length() < 0.02:
		away = prop.global_position - player.global_position
		away.y = 0.0
	prop.knock(away if away.length() > 0.02 else player.global_transform.basis.z, 1.0)
	var who_here: Array = []
	for nurse: String in ["grace", "priya"]:
		if present(nurse):
			who_here.append(nurse)
	var told := Spills.told(profile, prop.kind, place, who_here)
	profile.add_count("spills", 1)
	_queue_toast(str(told[0]), 3, false, told[1])
	_toast_in = minf(_toast_in, 0.4)


# --- Hands on things (physics for your doctor, step 4) ----------------------------

## A palm goes out to a door's plate this far from the spot in front of the
## door (about the hand's rise at walking pace, so it lands as the doctor
## gets there); the doctor goes through once it's this open (0 to 1), or
## after this long whatever happens.
const DOOR_REACH := 0.55
const DOOR_THROUGH := 0.45
const DOOR_WAIT_MOST := 0.8
## _door_wait once the door's open: go through.
const DOOR_OPENED := -2.0
## A hand grabs a bed's frame or the counter as a slip starts if one is this
## near (flat, from the doctor's middle), the body lurching towards it this
## hard, and that saves a fall this often.
const GRAB_REACH := 0.65
const GRAB_LURCH := 1.2
const GRAB_SAVES := 0.5
## A hand on the counter at the nurses' station: how far in front of the
## doctor, at the counter's top.
const COUNTER_TOP := 1.02

## The ward's glass door and casualty's, pushed open by a palm.
var ward_door: SwingDoor
var casualty_door: SwingDoor
## The palm on a door's plate, a hand resting on the counter, or null.
var _door_push: ArmReach
var _counter_hand: ArmReach
## Seconds waited at a door for it to open, or -1.
var _door_wait := -1.0


func _reset_hands() -> void:
	if ward_door != null and door_crowd == null:
		ward_door.close()
	if casualty_door != null:
		casualty_door.close()
	_door_wait = -1.0
	_door_push = null
	_counter_hand = null


func _tick_hands(delta: float) -> void:
	if ward_door != null:
		ward_door.tick(delta)
	if casualty_door != null:
		casualty_door.tick(delta)
	var arms := body.weight.arms
	if _door_push != null and not arms.has(_door_push):
		_door_push = null
	if _counter_hand != null and not arms.has(_counter_hand):
		_counter_hand = null
	if _counter_hand != null and (_routes.has("you") or mode not in ["approach", "walk", "story"]):
		# Off again: the hand comes back as the doctor moves on.
		_counter_hand.let_go()
		_counter_hand = null
	var door := _door_ahead()
	if door != null and _door_push == null and _routes.has("you") and not door.swinging():
		var spot := _door_spot()
		if Vector2(player.position.x - spot.x, player.position.z - spot.z).length() < DOOR_REACH:
			_push_door(door)
	if _door_wait >= 0.0:
		_door_wait += delta
		if door == null:
			_door_wait = -1.0
		elif door.open_share() >= DOOR_THROUGH or _door_wait >= DOOR_WAIT_MOST:
			_door_wait = DOOR_OPENED
			_arrive_heading()


## The door the doctor is walking out through (pushing it open), or null.
func _door_ahead() -> SwingDoor:
	if mode != "walk" or fall != null:
		return null
	if place == "ward" and heading == "casualty" and door_crowd == null:
		return ward_door
	if place == "casualty" and heading == "ward":
		return casualty_door
	return null


## Where the doctor stands to go through the door ahead.
func _door_spot() -> Vector3:
	return casualty.door_spot() if place == "casualty" else DOOR


func _push_door(door: SwingDoor) -> void:
	if door == null or door.door == null or not door.door.is_inside_tree():
		return
	var arm := body.weight.reach(door.plate(), "", door.push, 0.2)
	# The plate goes with the door as it swings away.
	arm.on = door.door
	arm.to = SwingDoor.PLATE
	arm.rise = 0.26
	_door_push = arm


## At the door before it's open: push it (if the hand isn't already on its
## way) and wait for it. True if waiting.
func _wait_for_door() -> bool:
	if _door_wait >= 0.0:
		return true
	var door := _door_ahead()
	if door == null or door.open_share() >= DOOR_THROUGH:
		return false
	if _door_push == null:
		_push_door(door)
	_door_wait = 0.0
	player.moving = 0.0
	return true


## Gone through a door: it swings shut behind, and any hand that was out
## stays on the other side of it.
func _through_door(door: SwingDoor) -> void:
	_door_wait = -1.0
	body.weight.arms.clear()
	_door_push = null
	_counter_hand = null
	if door != null:
		door.just_through()


## The nearest bed frame or counter edge to grab, within GRAB_REACH of
## where the doctor is: {"at": a point at the top of it, "what": "bed" or
## "counter"}, or empty.
func grab_spot(at: Vector3) -> Dictionary:
	var best := {}
	var best_gap := GRAB_REACH
	var flat := Vector2(at.x, at.z)
	for bed_id: String in BEDS:
		var each := bed(bed_id)
		if each == null or not each.visible:
			continue
		var half := Vector2(0.475, 1.0) if not each.trolley else Vector2(0.36, 1.0)
		var top := WardBed.MATTRESS_TOP - 0.02
		var local := each.global_transform.affine_inverse() * Vector3(at.x, top, at.z)
		var edge := Vector3(clampf(local.x, -half.x, half.x), top, clampf(local.z, -half.y, half.y))
		if absf(local.x) <= half.x and absf(local.z) <= half.y:
			continue
		var point := each.global_transform * edge
		var gap := flat.distance_to(Vector2(point.x, point.z))
		if gap < best_gap:
			best_gap = gap
			best = {"at": point, "what": "bed"}
	var counter := Vector3(clampf(at.x, DESK.x - 1.4, DESK.x + 1.4), COUNTER_TOP, clampf(at.z, DESK.z - 0.33, DESK.z + 0.33))
	var gap := flat.distance_to(Vector2(counter.x, counter.z))
	if gap < best_gap:
		best = {"at": counter, "what": "counter"}
	return best


## What's said when a grab saves a fall (what: "bed" or "counter"): each
## once in a career, then "".
static func saved_line(doctor: PlayerProfile, what: String) -> String:
	var book: Dictionary = StoryBook.chapter("physics").get("hands", {})
	return doctor.fresh_telling("hands_saved", book.get("saved_" + what, [])) if doctor != null else ""


func _grab(point: Vector3) -> void:
	var arm := body.weight.reach(point, "", Callable(), 0.5)
	arm.rise = 0.16
	arm.back = 0.4
	body.weight.shove(point - player.global_position, GRAB_LURCH)
	Sfx.play(player, "tap", -12.0)


## At the nurses' station: a hand on the counter in front, until the doctor
## moves on.
func _hand_on_counter() -> void:
	if body == null or fall != null:
		return
	# In front of the right shoulder, on the counter's near edge.
	var ahead := player.global_transform * Vector3(0.18, 0.0, 0.5)
	var front := Vector3(clampf(ahead.x, DESK.x - 1.3, DESK.x + 1.3), COUNTER_TOP, DESK.z + 0.27)
	var at := player.global_position
	if Vector2(at.x - front.x, at.z - front.z).length() > 0.75:
		return
	_counter_hand = body.weight.reach(front, "R", Callable(), -1.0)
	_counter_hand.rise = 0.4


# --- The doctor goes down (physics for your doctor, step 3) -----------------------

## A wet-floor slip is a fall from this tiredness (Life.tremor) on, this
## often, with this push on the legs (newtons times seconds).
const FALL_FROM := 0.8
const FALL_CHANCE := 0.5
const SLIP_FALL := 60.0
## A faint: only after a night this bad and no dinner, at most once in
## FAINT_GAP days, on this share of such days, after this many seconds of
## walking (between the two), knees first with this push.
const FAINT_FROM := 0.9
const FAINT_GAP := 10
const FAINT_CHANCE := 0.5
const FAINT_AFTER := Vector2(25.0, 90.0)
const FAINT_PUSH := 25.0

## The fall under way, or null.
var fall: DoctorFall
## Seconds of walking left before today's faint, or -1 for none today.
var faint_in := -1.0
var _fall_rng := SeededRandom.new(1)


## A new day's luck: whether the doctor faints today, and when.
func _plan_falls() -> void:
	_end_faint()
	if fall != null:
		fall.stop()
		fall.queue_free()
		fall = null
	_fall_rng = SeededRandom.new(absi(hash("fall|%d|%d" % [ShiftDay.hospital_seed(profile), profile.day])) % 1000003 + 1)
	faint_in = -1.0
	var since := profile.day - profile.count("faint_day", -FAINT_GAP)
	if Life.tremor(profile) >= FAINT_FROM and profile.count(Life.ATE) != 1 and since >= FAINT_GAP \
			and _fall_rng.chance(FAINT_CHANCE):
		faint_in = _fall_rng.range_float(FAINT_AFTER.x, FAINT_AFTER.y)


## Moves a fall on, and counts down to a faint while the doctor walks.
func _tick_fall(delta: float) -> void:
	if fall != null:
		fall.tick(delta)
		if fall.done():
			fall.queue_free()
			fall = null
			if faint != null:
				faint.stood()
			if mode == "fall":
				mode = "walk"
		return
	if faint_in > 0.0 and faint == null and mode == "walk" and _routes.has("you") and place in ["ward", "casualty"]:
		faint_in -= delta
		if faint_in <= 0.0:
			faint_in = -1.0
			start_faint()


## The doctor goes down, if nothing on screen needs them: never with a
## card, a talk, a task or the phone up, and at most once a day. True if
## the fall started.
func _fall(kind: String, push: Vector3) -> bool:
	if fall != null or faint != null or mode != "walk" or view != null or panel != null \
			or place not in ["ward", "casualty"]:
		return false
	if hud != null and (hud.menu_open() or hud.phone_open()):
		return false
	if profile.count("fall_day", -1) == profile.day:
		return false
	profile.set_count("fall_day", profile.day)
	profile.add_count("falls", 1)
	if kind == "faint":
		profile.set_count("faint_day", profile.day)
	_routes.erase("you")
	heading = ""
	mode = "fall"
	fall = DoctorFall.start(player, self, kind, push)
	fall.landed.connect(_fall_landed.bind(kind))
	return true


func _fall_landed(kind: String) -> void:
	if kind == "slip":
		# The back of the head meets the floor: stars, for a moment.
		_stars = STARS_TIME
	var who_here: Array = []
	if place == "ward":
		for nurse: String in ["grace", "priya"]:
			if present(nurse):
				who_here.append(nurse)
	var told := DoctorFall.told_with_voice(profile, kind, who_here)
	if not str(told[0]).is_empty():
		_queue_toast(str(told[0]), 3, false, told[1])
		_toast_in = minf(_toast_in, 0.4)


# --- A faint that feels like one (1.27.0) ----------------------------------------

## A slip's knock on the head: stars for this long.
const STARS_TIME := 1.2
## How shaken the doctor is after each tough moment (Senses.shock): the
## edges blur and lose colour, a headache throbs, sound goes dull, and it
## eases off over a minute or two.
const SHOCK := {"family": 0.85, "story_death": 0.9, "code_lost": 0.7, "paged_death": 0.4, "crowd_burst": 0.6,
	"crowd_rough": 0.35, "op_failed": 0.5}
## What the player is told as the world goes grey (an instruction, so it
## may come again on another faint).
const SIT_HINT := "Everything's going grey. Tap anywhere to sit down. Now."
## Where the nurse kneels: beside the shoulders, this far out from the
## middle of the body, this far down from the head.
const HELP_OUT := 0.7
const HELP_DOWN := 0.05
## The view through the doctor's eyes, flat on the floor.
const EYES_FOV := 64.0

## The faint under way (from the first grey to the haze lifting), or null.
var faint: Faint
## What the doctor's body does to what they see and hear (tired moments,
## tough moments, a racing heart), and the view that shows it.
var senses := Senses.new()
var senses_view: SensesView
## Seconds of stars left after a knock on the head.
var _stars := 0.0
## The nurse who kneels beside the doctor after a faint: {"rig", "id" (""
## for one who came in from the next ward), "home", "turn", "sitting",
## "made", "kneel", "route"}.
var _helper := {}
var _ceilings := {}


## Today's faint begins (the warning): true if it could. Never with
## anything on screen that needs the doctor, and at most one fall a day.
func start_faint() -> bool:
	if fall != null or faint != null or mode != "walk" or view != null or panel != null \
			or place not in ["ward", "casualty"]:
		return false
	if hud != null and (hud.menu_open() or hud.phone_open()):
		return false
	if profile.count("fall_day", -1) == profile.day:
		return false
	profile.set_count("fall_day", profile.day)
	profile.set_count("faint_day", profile.day)
	faint = Faint.new()
	return true


## Every frame: the faint, then what the doctor's eyes and ears get.
func _tick_senses(delta: float) -> void:
	if faint != null:
		_tick_faint(delta)
	_tick_helper(delta)
	var extra := faint.levels() if faint != null else {}
	if _stars > 0.0:
		_stars = maxf(0.0, _stars - delta)
		var knock := _stars / STARS_TIME
		Senses.most(extra, {"sparkle": 0.8 * knock, "blur": 0.3 * knock, "ghost": 0.25 * knock, "ringing": 0.35 * knock})
	senses.extra = extra
	# Running to a crash, the heart pounds; kneeling at the chest it's still
	# there, quieter.
	var racing := 0.0
	if mode == "code":
		racing = 1.0 if view == null else 0.4
	senses.racing = move_toward(senses.racing, racing, delta * (0.5 if racing > senses.racing else 0.12))
	var free := mode == "walk" and view == null and panel == null and family == null and place in ["ward", "casualty"]
	senses.tick(delta, free and fall == null and faint == null)
	if body != null and body.weight != null:
		body.weight.balance.woozy = faint.woozy() if faint != null else 0.0
	var levels := senses.levels()
	if view != null or panel != null or mode in ["task", "code"]:
		levels = for_work(levels)
	senses_view.heart_rate = senses.heart_rate
	senses_view.apply(levels, delta)


## A task or a card is up: whatever the doctor must look at and tap stays
## clear; only the heart and the dull ears are left.
static func for_work(levels: Dictionary) -> Dictionary:
	return {"heart": float(levels.get("heart", 0.0)), "muffle": float(levels.get("muffle", 0.0)) * 0.5}


## The faint's own clock, and what the ward does at each turn of it.
func _tick_faint(delta: float) -> void:
	if faint.stage == "warn" and (mode not in ["walk", "approach"] or view != null or panel != null \
			or (hud != null and hud.phone_open())):
		# Something else took over the screen: the moment passes.
		faint.cancel()
	for event: String in faint.tick(delta):
		match event:
			"hint":
				hud.toast(SIT_HINT, Faint.SIT_UNTIL - 0.8)
			"black":
				hud.hide_toast()
				hud.set_talking(true)
				_routes.erase("you")
				heading = ""
				mode = "fall"
				player.moving = 0.0
			"down":
				profile.add_count("falls", 1)
				profile.add_count("faints", 1)
				fall = DoctorFall.start(player, self, "faint", player.global_transform.basis.z * FAINT_PUSH)
				fall.hold = true
			"lay":
				_lay_doctor_flat()
			"helper":
				_bring_helper()
			"eyes":
				var ceiling := _ceiling()
				ceiling.visible = true
				_fan_in_view(ceiling)
				player.visible = false
				_place_camera(1.0)
			"line":
				_helper_speaks()
			"lying":
				_ceiling().visible = false
				player.visible = true
				_place_camera(1.0)
			"rise":
				if fall != null:
					fall.hold = false
					fall.slow = Faint.GET_UP_SLOW
				hud.set_talking(false)
			"get_up":
				if fall != null:
					fall.get_up(Faint.SIT_UP_SLOW)
			"done":
				faint = null
				return


## Tapped in time: down onto the floor on purpose, head down, and it
## passes. A nurse who sees it calls across (once each, voiced).
func _sit_down() -> void:
	_routes.erase("you")
	heading = ""
	mode = "fall"
	player.moving = 0.0
	if fall == null:
		fall = DoctorFall.sit(player, self)
	profile.add_count("faints_sat", 1)
	hud.hide_toast()
	var who_here: Array = []
	if place == "ward":
		for nurse: String in ["grace", "priya"]:
			if present(nurse):
				who_here.append(nurse)
	_tell_with_voice(DoctorFall.told_with_voice(profile, "sit", who_here), null)


## A narration on the toast, long enough to read, and the line in it said
## aloud (the speaker's lips moving with it, if they're here).
func _tell_with_voice(told: Array, speaker: AvatarRig) -> void:
	var text := str(told[0])
	if text.is_empty():
		return
	hud.toast(text, LobbyHud.reading_time(text))
	var say: Array = told[1]
	if say.size() != 2 or _answer_line != 0 or (SongPlayer.active != null and is_instance_valid(SongPlayer.active)):
		return
	var lips := Callable()
	if speaker != null:
		lips = func(_end: int) -> void:
			if is_instance_valid(speaker):
				speaker.say_syllable()
	Speech.say(str(say[0]), str(say[1]), Callable(), lips)


## Out cold on the floor: someone rolls the doctor onto their back, lying
## straight, with room beside them to kneel.
func _lay_doctor_flat() -> void:
	if fall == null or fall.doll == null or not is_instance_valid(fall.doll):
		return
	var below := _in_casualty(player)
	var area: WalkArea = casualty.walk_area if below else walk_area
	var at := fall.doll.torso_spot()
	var spot := area.closest_walkable(Vector2(at.x, at.z))
	var along := fall.doll.lying_along()
	fall.doll.lay_flat(CASUALTY_AT.y if below else 0.0, spot, lying_way(area, spot, Vector2(along.x, along.z)))


## Which way to lay someone at spot so their head, feet and someone kneeling
## beside them all fit on the floor: the way they lay if that fits, else the
## nearest way round that does.
static func lying_way(area: WalkArea, spot: Vector2, along: Vector2) -> Vector2:
	var first := along.normalized() if along.length() > 0.01 else Vector2(0, -1)
	for turn in 16:
		var angle := floorf((turn + 1) / 2.0) * (TAU / 16.0) * (1.0 if turn % 2 == 0 else -1.0)
		var way := first.rotated(angle)
		var side := Vector2(-way.y, way.x)
		if area.is_walkable(spot + way * 0.5) and area.is_walkable(spot - way * 0.9) \
				and (area.is_walkable(spot + way * 0.2 + side * HELP_OUT) or area.is_walkable(spot + way * 0.2 - side * HELP_OUT)):
			return way
	return first


## Someone kneels beside the doctor: Grace or Priya if she's on the ward,
## the triage nurse in casualty, else a nurse from the next ward.
func _bring_helper() -> void:
	_release_helper()
	if fall == null or fall.doll == null or not is_instance_valid(fall.doll):
		return
	var below := _in_casualty(player)
	var area: WalkArea = casualty.walk_area if below else walk_area
	var floor_y := CASUALTY_AT.y if below else 0.0
	var rig: AvatarRig = null
	var id := ""
	if below:
		rig = casualty.nurse
		id = "triage"
	else:
		for nurse: String in ["grace", "priya"]:
			if present(nurse) and not _leaving.has(nurse) and not _routes.has(nurse) and not _in_casualty(rig_for(nurse)):
				rig = rig_for(nurse)
				id = nurse
				break
	var made := rig == null
	if made:
		rig = AvatarRig.new(staff_nurse_look())
		rig.name = "StaffNurse"
		rig.mood = AvatarConfig.Mood.FOCUSED
		add_child(rig)
	_helper = {"rig": rig, "id": id, "home": rig.global_position, "turn": rig.global_rotation.y,
		"sitting": rig.sitting, "made": made, "kneel": null, "route": {}, "mood": rig.mood}
	# Nobody smiles down at a doctor who just hit the floor.
	rig.set_mood(AvatarConfig.Mood.WORRIED)
	var head := fall.doll.head_point()
	var along := fall.doll.lying_along()
	var side := along.cross(Vector3.UP).normalized()
	var chest := head - along * HELP_DOWN
	if not area.is_walkable(Vector2((chest + side * HELP_OUT).x, (chest + side * HELP_OUT).z)) \
			and area.is_walkable(Vector2((chest - side * HELP_OUT).x, (chest - side * HELP_OUT).z)):
		side = -side
	var spot := chest + side * HELP_OUT
	rig.visible = true
	rig.global_position = Vector3(spot.x, floor_y, spot.z)
	rig.global_rotation = Vector3(0.0, atan2(-side.x, -side.z), 0.0)
	rig.look_at_point(head)
	var kneel := KneelBeside.on(rig)
	kneel.look_point = _eye_point()
	_helper["kneel"] = kneel


## A nurse from the next ward, for when nobody from this one is about.
static func staff_nurse_look() -> AvatarConfig:
	var look := AvatarConfig.random(SeededRandom.new(57))
	look.coat = false
	look.stethoscope = false
	look.scrubs = 3
	look.facial_hair = 0
	look.hair_style = 7
	look.hair_colour = 1
	return look


## The nurse beside the doctor says something as the doctor comes round
## (each narration and line once in a career).
func _helper_speaks() -> void:
	var who: Array = []
	var id := str(_helper.get("id", ""))
	if id in ["grace", "priya"]:
		who.append(id)
	_tell_with_voice(DoctorFall.told_with_voice(profile, "faint", who), _helper.get("rig") as AvatarRig)


## The nurse gets up once the doctor is up, and goes back to what she was
## doing (or back out of the door, if she came from the next ward). If the
## story needs her before she's there, it has her.
func _tick_helper(delta: float) -> void:
	if _helper.is_empty():
		return
	var rig := _helper.get("rig") as AvatarRig
	if rig == null or not is_instance_valid(rig):
		_helper = {}
		return
	var kneel := _helper["kneel"] as KneelBeside
	if kneel != null:
		if faint == null or faint.stage in ["after", "fading"]:
			kneel.let_go()
		kneel.tick(delta)
		if kneel.done():
			kneel.off()
			_helper["kneel"] = null
			_walk_helper_back()
		return
	var id := str(_helper["id"])
	if people.has(id) and (_routes.has(id) or not rig.visible):
		rig.moving = 0.0
		_helper = {}
		return
	var route: Dictionary = _helper["route"]
	var below := _in_casualty(rig)
	var area: WalkArea = casualty.walk_area if below else walk_area
	var floor_y := CASUALTY_AT.y if below else 0.0
	if route.is_empty() or Crowd.advance(rig, route, delta, _everyone(), area, floor_y):
		_settle_helper(rig)


func _walk_helper_back() -> void:
	var rig := _helper["rig"] as AvatarRig
	var below := _in_casualty(rig)
	var area: WalkArea = casualty.walk_area if below else walk_area
	var to: Vector3 = DOOR if bool(_helper["made"]) else _helper["home"]
	var path := Crowd.plan(rig, to, _everyone(), area, CASUALTY_AT.y if below else 0.0)
	_helper["route"] = {"path": path, "speed": WALK_SPEED * 0.85} if not path.is_empty() else {}
	if path.is_empty():
		rig.global_position = _helper["home"]


## Back where she was (or gone, if she came from the next ward).
func _settle_helper(rig: AvatarRig) -> void:
	rig.moving = 0.0
	rig.look_at_point(null)
	if bool(_helper["made"]):
		rig.queue_free()
	else:
		rig.global_rotation = Vector3(0.0, float(_helper["turn"]), 0.0)
		rig.sitting = bool(_helper["sitting"])
		rig.set_mood(int(_helper["mood"]))
	_helper = {}


## At once (a new day, a jump elsewhere): the nurse back where she was.
func _release_helper() -> void:
	if _helper.is_empty():
		return
	var rig := _helper.get("rig") as AvatarRig
	if rig != null and is_instance_valid(rig):
		if _helper["kneel"] != null:
			(_helper["kneel"] as KneelBeside).off()
		if not bool(_helper["made"]):
			rig.global_position = _helper["home"]
		_settle_helper(rig)
	_helper = {}


## The faint is over, whatever stage it was at (the day ends).
func _end_faint() -> void:
	_release_helper()
	for ceiling: Ceiling in _ceilings.values():
		ceiling.visible = false
	if player != null:
		player.visible = true
	if faint != null and faint.holding() and hud != null:
		hud.set_talking(false)
	faint = null
	_stars = 0.0
	if body != null and body.weight != null:
		body.weight.balance.woozy = 0.0


## Where the doctor's eyes are, flat on the floor.
func _eye_point() -> Vector3:
	return fall.doll.head_point() + Vector3.UP * 0.17 + fall.doll.lying_along() * 0.03


## Which way the doctor looks, coming round: up at the ceiling, turned a
## little towards whoever is kneeling there.
func _eyes_look() -> Vector3:
	var look := (Vector3.UP + fall.doll.lying_along() * 0.12).normalized()
	var helper := _helper.get("rig") as AvatarRig
	if helper != null and is_instance_valid(helper):
		var face := helper.joint("Head").global_position + Vector3.UP * 0.1
		look = (look * 0.6 + (face - _eye_point()).normalized() * 0.4).normalized()
	return look


## A fan where the eyes land, across from the nurse, so the first thing
## that swims into shape is a ceiling fan.
func _fan_in_view(ceiling: Ceiling) -> void:
	if fall == null or fall.doll == null or not is_instance_valid(fall.doll):
		return
	var eye := _eye_point()
	var look := _eyes_look()
	var hit := eye + look * ((ceiling.global_position.y + Ceiling.HEIGHT - eye.y) / maxf(0.2, look.y))
	var away := Vector3.ZERO
	var helper := _helper.get("rig") as AvatarRig
	if helper != null and is_instance_valid(helper):
		away = eye - helper.global_position
		away.y = 0.0
		away = away.normalized()
	ceiling.fan_over(ceiling.to_local(hit + away * 0.9))


## The ceiling over wherever the doctor lies, built the first time.
func _ceiling() -> Ceiling:
	var key := "casualty" if _in_casualty(player) else "ward"
	if not _ceilings.has(key):
		if key == "ward":
			_ceilings[key] = Ceiling.make(self, Rect2(-9.0, -4.0, 18.4, 8.1), 0.0, WALL, 4)
		else:
			_ceilings[key] = Ceiling.make(casualty, CasualtyRoom.ROOM, 0.0, CasualtyRoom.WALL, 9)
	return _ceilings[key]


## Through the doctor's own eyes, flat on the floor: up at the ceiling, the
## head turned a little towards whoever is kneeling there.
func _place_eyes() -> void:
	var along := fall.doll.lying_along()
	var eye := _eye_point()
	var look := _eyes_look()
	# The head lolls against the floor, away from whoever is there, so her
	# face leans in the right way up (crown at the top, the fan above her)
	# rather than upside down.
	var up := along
	var helper := _helper.get("rig") as AvatarRig
	if helper != null and is_instance_valid(helper):
		var towards := helper.global_position - eye
		towards.y = 0.0
		up = (along - towards.normalized() * 1.6).normalized()
	_shot_at = eye
	_shot_offset = 0.0
	_shot_fov = EYES_FOV
	camera.h_offset = 0.0
	camera.designed_fov = EYES_FOV
	camera.position = eye
	_camera_target = eye + look
	camera.look_at(_camera_target, up)
	if not GameSettings.current.reduce_motion:
		camera.rotate_object_local(Vector3(0, 0, 1), faint.roll())


# --- Code blue (stage 29, physics) ------------------------------------------------

## How long a fall gets to settle before the doctor kneels, at most, and how
## fast the doctor runs over.
const CODE_SETTLE := 3.0
const RUN_SPEED := 3.2

## Someone's heart stops in casualty with the doctor in the room: they go
## down (CasualtyRoom, Ragdoll), the doctor runs over, and once the body
## lies still it's rolled flat and the CPR screen opens, through the
## doctor's eyes.
func _code_blue(patient: ShiftPatient, text: String) -> void:
	code_patient = patient
	_close_panel()
	_stop_answer()
	_routes.erase("you")
	heading = ""
	mode = "code"
	_code_in = CODE_SETTLE
	_code_survived = false
	hud.set_talking(true)
	_code_before = Codes.before_talk(patient)
	var cry := Codes.collapse_line(patient)
	if not cry.is_empty():
		# The day's different code (1.32.0): the family is right there.
		hud.toast("%s\n%s: \"%s\"" % [text, str(patient.company.get("first", "")), cry])
		Speech.say(cry, str(patient.company.get("voice", "")))
	else:
		# Someone who trusts the doctor comes running (1.29.0).
		var running := TrustDoors.code_line(profile)
		if running.is_empty():
			hud.toast(text)
		else:
			hud.toast("%s\n%s: \"%s\"" % [text, Life.short_name(str(running[1])), str(running[0])])
			Speech.say(str(running[0]), str(running[1]))
	Sfx.play(self, "pager", -4.0)
	Music.cue("emergency")
	# The body now (at most one is built a call, so another may come first).
	for attempt in 3:
		casualty.sync(shift, 0.0, [player])
		if casualty.ragdoll_of(patient) != null:
			break
	var doll := casualty.ragdoll_of(patient)
	var there := doll.chest_point() if doll != null else casualty.middle_point()
	var from_middle := casualty.middle_point() - there
	from_middle.y = 0.0
	var beside := there + (from_middle.normalized() if from_middle.length() > 0.01 else Vector3(0, 0, 1)) * 0.7
	_send("you", Vector3(beside.x, CASUALTY_AT.y, beside.z), RUN_SPEED)
	if not cry.is_empty():
		_code_watcher = casualty.add_watcher(patient, there)


## While the body falls: the CPR screen once it lies still (or after
## CODE_SETTLE of game time, whatever the physics is doing).
func _tick_code(delta: float) -> void:
	if code_patient == null:
		mode = "walk"
		return
	_code_in -= delta
	var doll := casualty.ragdoll_of(code_patient)
	if _code_in <= 0.0 or (doll != null and doll.settled() and _code_in < CODE_SETTLE - 1.0):
		if not _code_before.is_empty():
			# A word first (1.32.0): the family who won't leave, the form.
			var key := _code_before
			_code_before = ""
			_routes.erase("you")
			player.moving = 0.0
			_talk(key, "priya")
			return
		_start_cpr()


func _start_cpr() -> void:
	var patient := code_patient
	_routes.erase("you")
	player.moving = 0.0
	casualty.roll_flat(patient)
	var doll := casualty.ragdoll_of(patient)
	if doll != null:
		cpr_spot.kneel_by(doll, casualty.kneel_side(doll))
	else:
		cpr_spot.ragdoll = null
		cpr_spot.place_at(casualty.middle_point() + Vector3(0, 0.12, 0), Vector3(0, 0, 1))
	cpr_spot.visible = true
	var cardiac := patient.condition_id in ["heart_attack", "heart_failure", "hyperkalaemia", "scorpion_sting"]
	var task := CprTask.new(_case_seed("cpr") + patient.id, patient.doomed, patient.sex() == "f", cardiac,
		{"child": patient.special == "child", "start": Codes.cpr_start(profile, patient)})
	active = "cpr"
	mode = "task"
	view = CprView.new(task, self)
	view.name = "Training"
	view.can_retry = false
	view.done_text = "Back to casualty"
	view.kicker_override = "Code blue · %s" % ("Cubicle %d" % (patient.cubicle + 1) if patient.cubicle >= 0
		else "Waiting area")
	_layer.add_child(view)
	_layer.move_child(view, talk_ui.get_index())
	view.done_pressed.connect(_on_done)
	view.task_finished.connect(_on_task_finished)
	cpr_spot.reset_task(task)
	if bedside != null:
		bedside.kneel(cpr_spot, doll, _code_watcher)
	player.visible = false
	hud.hide_toast()
	hud.set_talking(true)
	_camera_mode = "close"


func _on_code_finished(cpr: CprTask) -> void:
	_code_survived = cpr.survived
	var xp := TASK_XP + cpr.score() / 2 + (TASK_XP if cpr.survived else 0)
	profile.total_xp += xp
	casualty_xp += xp
	profile.add_count("codes_run", 1)
	if cpr.survived:
		profile.add_count("codes_saved", 1)
	if code_patient != null:
		Record.note(profile, "code", {"n": code_patient.full_name(), "w": code_patient.condition_id,
			"s": 1 if cpr.survived else 0, "a": code_patient.age, "g": code_patient.special})
	var before := profile.best_score(cpr.id)
	var best := profile.record_score(cpr.id, cpr.score())
	view.show_result("+%d XP%s" % [xp, " · new best" if best else (" · best %d" % before if before >= 0 else "")])
	hud.refresh_profile()
	_refresh_hud()


## Done on the card: the arrest is over, either way. The doctor stands up
## where they knelt; the body goes (to intensive care, or the morgue).
func _end_code() -> void:
	var patient := code_patient
	code_patient = null
	if bedside != null:
		bedside.stand_up()
	cpr_spot.visible = false
	cpr_spot.ragdoll = null
	var knelt := cpr_spot.global_transform * Vector3(0, 0, 0.55)
	var stand := casualty.walk_area.closest_walkable(Vector2(knelt.x, knelt.z))
	player.position = Vector3(stand.x, CASUALTY_AT.y, stand.y)
	_face(player, cpr_spot.global_position)
	if shift != null and patient != null:
		for event in shift.resolve_arrest(patient, _code_survived):
			_on_shift_event(event)
		casualty.sync(shift, 0.0, [player])
	if not _code_survived:
		senses.shock(SHOCK["code_lost"])
	want_mirror(Heart.after_code(profile, _code_survived))
	Music.cue(_place_music())
	if patient != null and not patient.special.is_empty() and _code_after(patient, _code_survived):
		save_requested.emit()
		return
	_back_to_walking()
	save_requested.emit()


## The day's different code is over (1.32.0, Codes): it counts as played,
## the relative says their piece, and the talk after it plays. False when
## there's nothing to say (the walk carries on).
func _code_after(patient: ShiftPatient, survived: bool) -> bool:
	Codes.mark_played(profile, patient.special)
	match patient.special:
		"child":
			profile.set_flag("code_child_saved" if survived else "code_child_lost")
		"colleague":
			profile.set_flag("code_kaka_saved" if survived else "code_kaka_lost")
			if not survived:
				# Not a stranger: thirty years of trolleys.
				Life.grieve(profile, 15)
	var said := Codes.after_line(profile, patient, survived)
	if not said.is_empty():
		hud.toast("%s: \"%s\"" % [str(patient.company.get("first", "")), said], LobbyHud.reading_time(said))
		Speech.say(said, str(patient.company.get("voice", "")))
	var key := Codes.after_talk(profile, patient, survived)
	if key.is_empty():
		_clear_watcher()
		return false
	_talk(key, "grace" if patient.special == "colleague" and not survived else "priya")
	return true


## The relative goes back to the benches (or home) once it's over.
func _clear_watcher() -> void:
	if _code_watcher != null and is_instance_valid(_code_watcher):
		casualty.remove_watcher(_code_watcher)
	_code_watcher = null


## A talk round the day's different code has finished: before it, the
## compressions start (or, for a form kept, they never do); after it, back
## to casualty.
func _after_code_talk(key: String) -> void:
	if key.ends_with("_before") or key.contains("_before_"):
		if code_patient == null:
			_back_to_walking()
			return
		if code_patient.special == "family" and profile.has_flag("code_family_out"):
			# Priya takes them out, gently.
			_clear_watcher()
		if code_patient.special == "stop" and Codes.kept(profile):
			_let_go()
			return
		_start_cpr()
		return
	_clear_watcher()
	_back_to_walking()


## A signed form said no CPR, and the doctor kept it (1.32.0): nobody
## pushes on her chest. Her family sits with her; she goes quietly.
func _let_go() -> void:
	var patient := code_patient
	code_patient = null
	_code_survived = false
	profile.add_count("codes_allowed", 1)
	Record.note(profile, "code", {"n": patient.full_name(), "w": patient.condition_id, "s": 0, "a": patient.age,
		"g": "stop", "x": "kept"})
	if shift != null:
		for event in shift.resolve_arrest(patient, false, "allowed"):
			_on_shift_event(event)
		casualty.sync(shift, 0.0, [player])
	Music.cue(_place_music())
	if not _code_after(patient, false):
		_back_to_walking()


## No porter free: the doctor pushes the patient up to the lift themselves
## (stage 30). The corridor shows, the patient lies on the run's trolley,
## and the camera rides behind it.
func _start_run(patient: ShiftPatient, going: String) -> void:
	run_patient = patient
	_routes.erase("you")
	heading = ""
	mode = "task"
	active = "run"
	casualty.visible = false
	corridor.visible = true
	corridor.process_mode = Node.PROCESS_MODE_INHERIT
	var hard := 0 if profile.day < 13 else (1 if profile.day < 28 else 2)
	var task := TrolleyTask.new(_case_seed("run") + patient.id, going, patient.sex() == "f", hard, monsoon != null,
		TrolleyTask.day_shape(profile, profile.day, night))
	corridor.start(task, CasualtyRoom.body_for(patient))
	view = TrolleyView.new(task, self)
	view.name = "Training"
	view.can_retry = false
	view.done_text = "Back to casualty"
	view.kicker_override = "No porter · %s to %s" % [patient.called(), str(TrolleyTask.ENDS[task.going]).trim_prefix("the ")]
	_layer.add_child(view)
	_layer.move_child(view, talk_ui.get_index())
	view.done_pressed.connect(_on_done)
	view.task_finished.connect(_on_task_finished)
	corridor.station.reset_task(task)
	player.visible = false
	hud.hide_toast()
	hud.set_talking(true)
	Music.cue("emergency")
	_camera_mode = "close"
	settle_camera()


func _on_run_finished(run: TrolleyTask) -> void:
	var how := run.outcome()
	var xp := TASK_XP / 2 + run.score() / 4 + (TASK_XP / 2 if how == "quick" else 0)
	profile.total_xp += xp
	casualty_xp += xp
	profile.add_count("runs_pushed", 1)
	if how == "quick":
		profile.add_count("runs_quick", 1)
	profile.record_score(run.id, run.score())
	var timed := Rival.note_run(profile, profile.day, run.elapsed, run.arrived)
	view.show_result("+%d XP · %s" % [xp, str(timed["text"])])
	if bool(timed["beat"]):
		_queue_toast("Varun's time, beaten. Expect a reel about how the CarePlus corridor has more corners.", 3, false)
	hud.refresh_profile()
	_refresh_hud()


## Done on the card: back down to casualty through its door. The patient is
## upstairs; the run took its minutes.
func _end_run() -> void:
	var patient := run_patient
	var how := ""
	var station_task := corridor.task
	if station_task != null:
		how = station_task.outcome()
	run_patient = null
	corridor.clear()
	corridor.visible = false
	corridor.process_mode = Node.PROCESS_MODE_DISABLED
	casualty.visible = place == "casualty"
	player.position = Vector3(CasualtyRoom.DOOR.x, CASUALTY_AT.y, CasualtyRoom.DOOR.z)
	_face(player, casualty.middle_point())
	if shift != null and patient != null:
		for event in shift.resolve_run(patient, how):
			_on_shift_event(event)
	_spend(ShiftSim.RUN_MINUTES)
	if shift != null:
		casualty.fresh_view()
		casualty.sync(shift, 0.0, [player])
	Music.cue(_place_music())
	_back_to_walking()
	settle_camera()
	save_requested.emit()


## Queues a message: weight orders what's kept when too many come at once.
## say is [line, voice] to speak as it shows (a breather's chai, a goat).
func _queue_toast(text: String, weight: int, page: bool, say: Array = []) -> void:
	_toasts.append({"text": text, "weight": weight, "page": page, "say": say})
	_trim_toasts()


## Casualty's routine news (results back, someone looking worse, a new
## arrival) folds into one message while one of its kind is still waiting:
## "Results back for Mr. Baig and Ms. Rao." rather than a message each.
func _queue_notice(kind: String, patient: ShiftPatient, text: String, weight: int, page: bool) -> void:
	for entry: Dictionary in _toasts:
		if str(entry.get("kind", "")) != kind:
			continue
		var names: Array = entry["names"]
		if patient != null and not names.has(patient.called()):
			names.append(patient.called())
		entry["text"] = notice_text(kind, names, str(entry["first"]))
		entry["weight"] = maxi(int(entry["weight"]), weight)
		entry["page"] = bool(entry["page"]) or page
		return
	_toasts.append({"text": text, "weight": weight, "page": page, "say": [], "kind": kind,
		"names": [patient.called()] if patient != null else [], "first": text})
	_trim_toasts()


## A cubicle's name tag in casualty: "2 · Mr. Baig", and "· results back"
## once a result has come in that the doctor hasn't looked at.
static func cubicle_tag(cubicle: int, patient: ShiftPatient) -> String:
	if patient == null:
		return ""
	var text := "%d · %s" % [cubicle + 1, patient.called()]
	if patient.paged.has("worse") and not patient.decided():
		text += " · looks worse"
	elif patient.unread > 0:
		text += " · results back"
	return text


## The words for casualty's news about several patients at once (one name:
## the message as it came).
static func notice_text(kind: String, names: Array, first: String) -> String:
	if names.size() <= 1:
		return first
	var listed := ", ".join(names.slice(0, names.size() - 1)) + " and " + str(names[names.size() - 1])
	match kind:
		"result":
			return "Results back for %s." % listed
		"worse":
			return "%s look worse." % listed
		"arrived":
			return "New in casualty: %s." % listed
	return first


func _trim_toasts() -> void:
	while _toasts.size() > TOAST_QUEUE:
		var lightest := 0
		for index in _toasts.size():
			if int(_toasts[index]["weight"]) < int(_toasts[lightest]["weight"]):
				lightest = index
		_toasts.remove_at(lightest)


func _tick_toasts(delta: float) -> void:
	_toast_in = maxf(0.0, _toast_in - delta)
	if _toast_in > 0.0 or _toasts.is_empty() or mode not in ["walk", "approach", "patient"]:
		return
	if faint != null and faint.stage == "warn":
		# Nothing else gets said over the world going grey (and the way out).
		return
	var next: Dictionary = _toasts.pop_front()
	hud.toast(str(next["text"]))
	if bool(next["page"]):
		Sfx.play(self, "pager", -8.0)
	var say: Array = next.get("say", [])
	if say.size() == 2 and not str(say[0]).is_empty() and not str(say[1]).is_empty() and _answer_line == 0 \
			and (SongPlayer.active == null or not is_instance_valid(SongPlayer.active)):
		Speech.say(str(say[0]), str(say[1]))
	_toast_in = TOAST_GAP


## Messages waiting to be shown, for tests.
func toasts_waiting() -> Array:
	return _toasts.map(func(entry: Dictionary) -> String: return str(entry["text"]))


## A story beat reached long after its page is late (not the hand over).
func _check_late() -> void:
	var paged := _paged_at
	_paged_at = -1
	if paged < 0 or shift == null:
		return
	var current := beat()
	var waited := profile.minutes - paged
	if waited <= LATE_AFTER or str(current.get("id", "")) == "sign_off":
		return
	# Someone who trusts the doctor covers for them (1.29.0).
	var waiting_for := str(current.get("with", ""))
	var cover := TrustDoors.cover_line(profile, waiting_for)
	if not cover.is_empty():
		_queue_toast("%s: \"%s\"" % [Life.short_name(waiting_for), cover], 3, false, [cover, waiting_for])
		return
	late_beats += 1
	var who := str(StoryBook.cast().get(waiting_for, {}).get("name", "Everyone"))
	_queue_toast("You kept %s waiting %d minutes. Noted." % [who, waited], 3, false)


## The ward's door, by its tag or the floor in front of it.
func _door_tapped(screen_point: Vector2) -> bool:
	if shift == null or place != "ward":
		return false
	if hud.tag_hit("place_casualty", screen_point):
		return true
	var floor_point: Variant = _floor_under(screen_point)
	return floor_point != null and Vector2((floor_point as Vector3).x - DOOR.x, (floor_point as Vector3).z - DOOR.z).length() < 0.9


func _walk_to_door() -> void:
	heading = "casualty"
	mode = "walk"
	_send("you", DOOR, WALK_SPEED)
	if not _routes.has("you"):
		_arrive_heading()


## The chai on the counter: there for a tired doctor who hasn't had it yet
## and hasn't knocked it over.
func _glass_waits() -> bool:
	return place == "ward" and glass != null and glass.visible and not glass.knocked and Life.glass_waits(profile)


func _walk_to_glass() -> void:
	heading = "glass"
	mode = "walk"
	_send("you", Vector3(DESK.x - 1.1, 0, DESK.z + 0.8), WALK_SPEED)
	if not _routes.has("you"):
		_arrive_heading()


## Two swallows, standing up. The ward gets its edges back.
func drink_chai() -> void:
	if not _glass_waits():
		return
	_face(player, glass.global_position)
	glass.visible = false
	player.hold("glass", "R")
	player.set_gesture("sip")
	_sip = 2.4
	Sfx.play(self, "splash", -22.0)
	var said := Life.drink(profile)
	senses.tired = Life.tremor(profile)
	hud.toast(said, LobbyHud.reading_time(said))


func _tick_sip(delta: float) -> void:
	if _sip <= 0.0:
		return
	_sip -= delta
	if _sip <= 0.0 or _routes.has("you"):
		_sip = 0.0
		player.drop("R")
		player.set_gesture("")


func _arrive_heading() -> void:
	if _door_wait == DOOR_OPENED:
		_door_wait = -1.0
	elif _wait_for_door():
		return
	var going := heading
	heading = ""
	player.moving = 0.0
	match going:
		"casualty":
			enter_casualty()
		"ward":
			leave_casualty()
		"cubicle":
			_open_panel()
		"glass":
			drink_chai()


## Through the door into casualty.
func enter_casualty() -> void:
	if shift == null or place == "casualty" or mode not in ["walk", "approach"]:
		return
	_routes.erase("you")
	heading = ""
	player.position = casualty.world(CasualtyRoom.DOOR + Vector3(-0.5, 0, 0))
	player.rotation = Vector3(0, -PI / 2, 0)
	player.moving = 0.0
	_through_door(casualty_door)
	_board_text = ""
	_go_to_place("casualty")
	casualty.fresh_view()
	casualty.sync(shift, 0.0, [player])
	mode = "walk"
	hud.set_talking(false)
	if not profile.has_flag("casualty_intro"):
		profile.set_flag("casualty_intro")
		_toasts.push_front({"text": "Casualty. Four cubicles, one doctor: you. Tap someone waiting to see them.",
			"weight": 5, "page": false})
		_toast_in = 0.0
	_refresh_hud()
	settle_camera()
	if GameSettings.current.bedside:
		step_to_bedside(false)


## Back through the door to Ward 4.
func leave_casualty() -> void:
	if place != "casualty":
		return
	_close_panel()
	_routes.erase("you")
	heading = ""
	player.position = DOOR + Vector3(-0.6, 0, 0)
	player.rotation = Vector3(0, -PI / 2, 0)
	player.moving = 0.0
	_through_door(ward_door if door_crowd == null else null)
	_board_text = ""
	_go_to_place("ward")
	if mode == "patient":
		mode = "walk"
	hud.set_talking(false)
	_refresh_hud()
	settle_camera()


func _tap_casualty(screen_point: Vector2) -> void:
	if hud.tag_hit("cas_door", screen_point) or _near_casualty_door(screen_point):
		heading = "ward"
		mode = "walk"
		_send("you", casualty.door_spot(), WALK_SPEED)
		if not _routes.has("you"):
			_arrive_heading()
		return
	# A tag first (a lifted one can sit over someone else's head), then a body.
	var patient: ShiftPatient = null
	for cubicle in CasualtyRoom.CUBICLE_X.size():
		if patient == null and hud.tag_hit("cas_c%d" % cubicle, screen_point):
			patient = shift.in_cubicle(cubicle)
	for seat in CasualtyRoom.SEATS.size():
		if patient == null and hud.tag_hit("cas_s%d" % seat, screen_point):
			patient = casualty.patient_in_seat(seat)
	if patient == null:
		patient = casualty.patient_at(camera, screen_point)
	if patient != null:
		see_patient(patient)
		return
	var floor_point: Variant = LabStation.ray_to_height(camera, screen_point, CASUALTY_AT.y)
	if floor_point == null:
		return
	mode = "walk"
	heading = ""
	var point := floor_point as Vector3
	_send("you", Vector3(point.x, CASUALTY_AT.y, point.z), WALK_SPEED)


func _near_casualty_door(screen_point: Vector2) -> bool:
	var floor_point: Variant = LabStation.ray_to_height(camera, screen_point, CASUALTY_AT.y)
	if floor_point == null:
		return false
	var door := casualty.door_spot()
	return Vector2((floor_point as Vector3).x - door.x, (floor_point as Vector3).z - door.z).length() < 0.8


## Goes to see a casualty patient: a waiting one is brought into a free
## cubicle first. False if there's no cubicle free (the doctor is told).
func see_patient(patient: ShiftPatient) -> bool:
	if shift == null or patient == null or not patient.is_here() or patient.decided() or place != "casualty":
		return false
	if patient.state == "waiting" and not shift.take(patient):
		_toasts.push_front({"text": "All four cubicles are busy. Finish with someone first.", "weight": 5, "page": false})
		_toast_in = 0.0
		return false
	seeing = patient
	heading = "cubicle"
	mode = "walk"
	_send("you", casualty.doctor_spot(patient.cubicle), WALK_SPEED)
	if not _routes.has("you"):
		_arrive_heading()
	return true


func _open_panel() -> void:
	if seeing == null or not seeing.is_here() or seeing.state != "seeing":
		seeing = null
		return
	casualty.settle(seeing)
	_face(player, casualty.pillow_point(seeing.cubicle))
	_card_cubicle = seeing.cubicle
	seeing.unread = 0
	mode = "patient"
	hud.set_talking(true)
	panel = PatientPanel.new(seeing, profile.minutes)
	panel.acted.connect(_on_panel)
	_layer.add_child(panel)
	_layer.move_child(panel, overlay.get_index())
	show_card(bedside == null or bedside.reading)
	if not get_viewport().size_changed.is_connected(_fit_toast_to_panel):
		get_viewport().size_changed.connect(_fit_toast_to_panel)


# News while the card is up shows beside it, not behind it (again whenever
# the window changes size, on a Mac).
func _fit_toast_to_panel() -> void:
	if panel == null or hud == null:
		return
	if not panel.visible:
		hud.set_toast_span(0.0, 1.0)
		return
	var screen := get_viewport().get_visible_rect().size.x
	hud.set_toast_span(0.0, 1.0 - (-panel.sheet.offset_left + UiKit.px(24)) / maxf(1.0, screen))


func _close_panel() -> void:
	_stop_answer()
	if is_inside_tree() and get_viewport().size_changed.is_connected(_fit_toast_to_panel):
		get_viewport().size_changed.disconnect(_fit_toast_to_panel)
	if hud != null:
		hud.set_toast_span(0.0, 1.0)
	if panel != null:
		_layer.remove_child(panel)
		panel.queue_free()
		panel = null
	seeing = null
	_card_cubicle = -1
	casualty.held = -1


## What the patient card asked for.
func _on_panel(kind: String, value: String) -> void:
	if panel == null or seeing == null or shift == null:
		return
	match kind:
		"ask":
			if value in ShiftPatient.QUESTIONS and not seeing.asked.has(value):
				var answer := shift.ask(seeing, value)
				_spend(ShiftSim.ASK_MINUTES)
				_speak_answer(answer)
		"exam":
			if not seeing.examined:
				shift.examine(seeing)
				_spend(ShiftSim.EXAM_MINUTES)
		"order":
			if shift.order(seeing, value):
				_spend(ShiftSim.ORDER_MINUTES)
		"repeat":
			if shift.repeat_test(seeing):
				_spend(ShiftSim.ORDER_MINUTES)
		"treat_alert":
			var wrong := not str(seeing.alert.get("error", "")).is_empty()
			var said := shift.treat_alert(seeing)
			if not said.is_empty():
				Sfx.play(self, "buzz" if wrong else "chime", -8.0)
				panel.set_note(said, wrong)
				_spend(ShiftSim.ORDER_MINUTES)
		"readback":
			var heard := shift.answer_readback(seeing, value == "correct")
			if not heard.is_empty():
				Sfx.play(self, "chime" if value == "correct" else "buzz", -8.0)
				panel.readback_answered(heard)
		"decide":
			var result := shift.decide(seeing, int(value))
			if result.is_empty():
				return
			casualty.held = seeing.id
			var xp := ShiftDay.record(profile, result, seeing)
			if feelings != null:
				feelings.breathe(WardFeelings.SEEN)
			_note_call(bool(result["right"]))
			casualty_xp += xp
			hud.refresh_profile()
			Sfx.play(self, "chime" if bool(result["right"]) else "buzz", -6.0)
			panel.show_result(result, xp)
			_spend(ShiftSim.DECIDE_MINUTES)
			if result.has("run"):
				_run_due = seeing
				_run_going = str(result["run"])
		"bedside":
			step_to_bedside()
		"hide":
			if bedside != null:
				bedside.read(false)
		"close", "done":
			var due := _run_due
			_run_due = null
			_close_panel()
			if due != null and shift != null and due.state != "gone":
				_start_run(due, _run_going)
			else:
				_back_to_walking()
				if kind == "done":
					keep_place()


## Someone in casualty looks worse (1.32): shown, not told. They slump and
## go quiet, the monitor complains, the triage nurse waves the doctor over,
## and Priya calls the cubicle out loud (story/callouts.json). Their name
## tag says so until they're decided.
func _show_worse(patient: ShiftPatient) -> void:
	var rig := casualty.rig_of(patient)
	if rig != null:
		rig.mood = AvatarConfig.Mood.TIRED
		rig.set_gesture("", "down")
	casualty.wave_over()
	Sfx.play(self, "alarm", -14.0)
	var line := worse_callout(patient)
	if not line.is_empty():
		_queue_toast("Priya: \"%s\"" % line, 3, false, [line, "priya"])


## Priya's call-out for someone looking worse: their cubicle (or the bench)
## and he or she.
static func worse_callout(patient: ShiftPatient) -> String:
	var spot := "c%d" % (patient.cubicle + 1) if patient.cubicle >= 0 else "bench"
	var said: Variant = (StoryBook.chapter("callouts").get("worse", {}) as Dictionary).get("%s_%s" % [spot, patient.sex()])
	return str((said as Dictionary).get("text", "")) if said is Dictionary else ""


## Right calls in a row in casualty, each within STREAK_GAP minutes of the
## last: Priya notices at 3, 5 and 8 (told once each, then a short call-out).
## A wrong call or a death ends it.
const STREAK_GAP := 45
const STREAK_MARKS := [3, 5, 8]


func _note_call(right: bool) -> void:
	if not right or profile.minutes - _streak_at > STREAK_GAP:
		_streak = 0
	if not right:
		return
	_streak += 1
	_streak_at = profile.minutes
	profile.set_count("best_streak", maxi(profile.count("best_streak"), _streak))
	if _streak in STREAK_MARKS:
		var line := streak_line(profile, _streak)
		if not line.is_empty():
			_queue_toast("Priya: \"%s\"" % line, 2, false, [line, "priya"])


## What Priya says at a streak of right calls: a new line each time while
## they last, then the short one.
static func streak_line(doctor: PlayerProfile, count: int) -> String:
	var book := StoryBook.chapter("callouts")
	var told: Array[String] = []
	for entry: Variant in (book.get("streak", {}) as Dictionary).get(str(count), []):
		told.append(str((entry as Dictionary).get("text", "")))
	# Never heard before, today included: a second streak today gets the next.
	for telling: String in told:
		if not doctor.said.has(PlayerProfile.said_key("priya", telling)):
			doctor.note_said("priya", telling)
			return telling
	var short: Variant = (book.get("streak_short", {}) as Dictionary).get(str(count))
	return str((short as Dictionary).get("text", "")) if short is Dictionary else ""


## A patient's answer, read aloud in their own recorded voice (the voice of
## whoever answers for them). The patient's mouth moves on each word when
## the answer is theirs; a parent or workmate is standing out of view.
func _speak_answer(text: String) -> void:
	_stop_answer()
	if seeing == null or seeing.voice.is_empty() or text.strip_edges().is_empty():
		return
	var rig: AvatarRig = casualty.rig_of(seeing) if seeing.speaker == "self" else null
	if bedside != null:
		rig = bedside.mouth()
	var first := _answered_by != seeing
	_answered_by = seeing
	if not Aloud.answer(text, first):
		Speech.written(text, seeing.voice)
		return
	_answer_line = Speech.say(text, seeing.voice, Callable(), func(_end: int) -> void:
		if rig != null and is_instance_valid(rig):
			rig.say_syllable())


func _stop_answer() -> void:
	if _answer_line != 0:
		Speech.stop_line(_answer_line)
		_answer_line = 0


## The patient's answer being read aloud now, or 0 (for tests).
func answer_line() -> int:
	return _answer_line if Speech.speaking(_answer_line) else 0


## Work on a patient takes hospital minutes: the clock moves on and
## casualty catches up (a result may come back, someone may turn).
func _spend(minutes: int) -> void:
	profile.pass_minutes(minutes)
	_catch_up()
	if panel != null:
		panel.refresh(profile.minutes)


# --- At the bedside (1.37.0) -------------------------------------------------------------

## Stands the doctor beside the patient, at life size. The choice is
## remembered, unless it is only being followed.
func step_to_bedside(chosen: bool = true) -> void:
	if chosen:
		_remember_bedside(true)
	if bedside != null or place != "casualty" or shift == null or view != null or code_patient != null:
		return
	_routes.erase("you")
	heading = ""
	bedside = InsideCubicle.new(self)
	bedside.open()


## Back to seeing them the usual way.
func leave_bedside() -> void:
	Crossing.begin(self, Crossing.OUT)
	_remember_bedside(false)
	_shut_bedside()
	show_card(true)
	hud.set_talking(mode not in ["walk", "approach"])
	_refresh_hud()
	settle_camera()


func _shut_bedside() -> void:
	if bedside != null:
		var leaving := bedside
		bedside = null
		leaving.shut()


func _remember_bedside(yes: bool) -> void:
	GameSettings.current.bedside = yes
	if not SettingsPanel.save_path.is_empty():
		GameSettings.current.save_to(SettingsPanel.save_path)


## True while nothing else has the doctor: no code, no talk, no faint.
func bedside_free() -> bool:
	return mode in ["walk", "approach", "patient"] and view == null and faint == null and fall == null \
		and code_patient == null and family == null and wall == null and not story.is_playing() \
		and feelings.moment_card() == null


## The patient's card shows, or waits unseen at the foot of the bed.
func show_card(yes: bool) -> void:
	if panel == null:
		return
	panel.at_bedside(bedside != null)
	panel.visible = yes
	_fit_toast_to_panel()


## The next patient is brought to the bed the doctor stands at.
func see_at_bedside(patient: ShiftPatient) -> void:
	if patient == null:
		return
	if panel != null:
		_on_panel("close", "")
	if not see_patient(patient):
		return
	_routes.erase("you")
	player.position = casualty.doctor_spot(patient.cubicle)
	if panel == null:
		_arrive_heading()


## Lays something of the bedside's over the ward and under everything else.
func add_under_card(control: Control) -> void:
	_layer.add_child(control)
	_layer.move_child(control, hud.get_index())


## Lays something of a ward round's over the talk, whose replies stay in
## reach where nothing covers them.
func add_over_talk(control: Control) -> void:
	_layer.add_child(control)
	_layer.move_child(control, talk_ui.get_index() + 1)


func room_environment() -> Environment:
	return _environment


func room_sky() -> Color:
	return _sky


# --- Ward 4 from the doctor's own eyes (1.38.0) ---------------------------------------

## Stands the doctor by the bed they have come to, at life size. The choice
## is remembered with casualty's, unless it is only being followed.
func step_to_round(chosen: bool = true) -> void:
	if chosen:
		_remember_bedside(true)
	var where := round_bed()
	if rounds != null or where.is_empty():
		return
	if tabletop.on():
		tabletop.toggle()
		tabletop.cut()
	_routes.erase("you")
	_to_bed.visible = false
	rounds = InsideRound.new(self)
	rounds.open(where)


## Back to seeing the ward the usual way.
func leave_round() -> void:
	Crossing.begin(self, Crossing.OUT)
	_remember_bedside(false)
	shut_round()
	show_walking()


func shut_round() -> void:
	if rounds != null:
		var leaving := rounds
		rounds = null
		leaving.shut()


## The clock, the pager and the ways out again, if the doctor is walking.
func show_walking() -> void:
	hud.set_talking(mode not in ["walk", "approach"])
	_refresh_hud()
	settle_camera()


## True while nothing has the doctor that isn't about a patient in a bed.
func round_free() -> bool:
	return place == "ward" and faint == null and fall == null and code_patient == null and family == null and wall == null \
		and feelings.moment_card() == null and not tabletop.on() and not _waits_for_card()


## A card over a dark screen ("Fifty minutes later").
func _waits_for_card() -> bool:
	return overlay.card_left() > 0.0


## The bed the doctor is at, talking to somebody or examining them, or "".
func round_bed() -> String:
	if not round_free() or not (is_talking() or (view != null and active in ["history", "exam", "crisis"])):
		return ""
	var with := bed_of(rig_for(talking_with)) if is_talking() and rig_for(talking_with) != null else null
	var which := with.id if with != null else active_bed if view != null else _go_place()
	if not BEDS.has(which):
		return ""
	if bed(which).patient == null and str(beat().get("id", "")) != "saroja_end":
		return ""
	return which if near_place(player.position, which, BY_THE_BED) else ""


## Who lies in a bed, by name.
func name_in(which: WardBed) -> String:
	var partner := str(beat().get("with", ""))
	if rig_for(partner) != null and rig_for(partner) == which.patient:
		return story.runner.display_name(partner)
	for id: String in people:
		if people[id]["rig"] == which.patient:
			return story.runner.display_name(id)
	return which.label


## The bed the story sends the doctor to has come to them.
func come_to_bed(which: String) -> void:
	if which != _go_place() or story.is_playing() or mode not in ["walk", "approach"] or place != "ward":
		return
	heading = ""
	mode = "approach"
	_routes.erase("you")
	player.position = bed(which).mark("side")
	_arrive()


## True for somebody whose way ends this near a place.
func comes_to(id: String, place_there: Vector3, within: float) -> bool:
	if not _routes.has(id):
		return false
	var path: PackedVector2Array = (_routes[id] as Dictionary)["path"]
	return not path.is_empty() and path[-1].distance_to(Vector2(place_there.x, place_there.z)) < within


## Somebody on their way is there.
func arrive_now(id: String) -> void:
	if not _routes.has(id):
		return
	var path: PackedVector2Array = (_routes[id] as Dictionary)["path"]
	var rig := rig_for(id)
	if not path.is_empty() and rig != null:
		rig.position = Vector3(path[-1].x, rig.position.y, path[-1].y)
	rig.moving = 0.0
	_routes.erase(id)


## Sends somebody across the ward to the doctor's bed.
func send_over(id: String, there: Vector3) -> void:
	_send(id, there, PEOPLE_SPEED)


## Whoever says the line on show, by their name in the story.
func speaking() -> String:
	return _camera_speaker


## The way to a patient's bedside, wherever the usual shot shows one.
func _offer_bedside() -> void:
	var over := view != null and view.result_open()
	var yes := (rounds == null or not rounds.showing()) and not over and not round_bed().is_empty() and not hud.menu_open()
	if yes:
		# Under an emergency's monitor, over everything else.
		var under := UiKit.px(ExamView.MONITOR_SIZE.y + 8) if view is ExamView and (view as ExamView).monitor != null else 0.0
		_to_bed.offset_top = UiKit.px(12) + UiKit.safe_insets().y + under
		_to_bed.offset_bottom = _to_bed.offset_top
	if yes == _to_bed.visible:
		return
	_to_bed.visible = yes
	if rounds == null or not rounds.showing():
		talk_ui.make_room(UiKit.px(48) if yes else 0.0, 0.0)


func _build_to_bed() -> void:
	_to_bed = UiKit.ghost_button(str(InsideRound.said()["step_in"]), 40, 14)
	_to_bed.name = "ToBed"
	_to_bed.theme = UiKit.theme()
	_to_bed.focus_mode = Control.FOCUS_NONE
	_to_bed.anchor_left = 1.0
	_to_bed.anchor_right = 1.0
	_to_bed.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_to_bed.offset_right = -UiKit.px(14) - UiKit.safe_insets().x
	_to_bed.offset_left = _to_bed.offset_right
	_to_bed.visible = false
	_to_bed.pressed.connect(step_to_round)
	_layer.add_child(_to_bed)
	hud.corner = _to_bed


## The task list becomes casualty's board: who's waiting, sickest first,
## a dot of their triage colour and how long they've waited. Short, so it
## stays clear of the room (the cubicles have their own tags).
func _refresh_casualty_hud() -> void:
	var rows := []
	var waiting := shift.waiting().size()
	for patient in shift.board():
		if patient.state != "waiting" or rows.size() >= BOARD_ROWS:
			continue
		var waited := patient.waited(profile.minutes)
		var when := "just in" if waited < 5 else "%d min" % (waited / 5 * 5)
		rows.append(["%s · %s" % [patient.called(), when], false, -1,
			PatientPanel.TRIAGE_COLOURS.get(patient.triage(), UiKit.MINT)])
	var text := "%s|%d" % [str(rows), waiting]
	if text != _board_text:
		_board_text = text
		hud.set_tasks(rows, "Casualty · %d waiting" % waiting if waiting > 0 else "Casualty · nobody waiting")
	var walking := mode == "walk" or mode == "approach"
	hud.set_pager(str(beat().get("page", "")) if walking else "")
	hud.set_clock("Day %d · %s · Casualty" % [profile.day, profile.clock_text()])
	_shown_minute = profile.minutes
	# (Nothing written over a goat.)
	hud.set_hint("Tap someone to see them · the door goes back to Ward 4" if walking and feelings.goat == null else "")


## The door's tag on the ward, and everyone's tags in casualty.
func _update_casualty_tags(walking: bool) -> void:
	var in_ward := place == "ward" and shift != null
	var in_casualty := place == "casualty" and shift != null
	var waiting: Array[ShiftPatient] = []
	if shift != null:
		waiting = shift.waiting()
	var red := waiting.any(func(patient: ShiftPatient) -> bool: return patient.triage() == "red")
	var door := DOOR + Vector3(0.3, 1.6, 0)
	hud.set_tag("place_casualty", "Casualty · %d waiting" % waiting.size(), _screen_of(door),
		walking and in_ward and (red or not hud.quiet), red)
	var names := profile.wall.size()
	hud.set_tag("place_wall", "The wall · %d" % names, _screen_of(WALL_SPOT),
		walking and place == "ward" and names > 0)
	# Seen from near the counter, where a tired doctor would smell it.
	var by_glass := place == "ward" and glass != null \
		and Vector2(player.position.x - glass.position.x, player.position.z - glass.position.z).length() < 3.2
	hud.set_tag("place_glass", "Chai", _screen_of(DESK + Vector3(-1.2, 1.35, 0.22)), walking and by_glass and not hud.quiet and _glass_waits())
	var story_waits := str(beat().get("id", "sign_off")) != "sign_off"
	# People sit close on the benches: the tags make way for each other, the
	# door's and the cubicles' first, then the waiting, sickest first.
	hud.start_crowd()
	hud.set_tag("cas_door", "Ward 4", _screen_of(casualty.door_tag_point()), walking and in_casualty, story_waits,
		story_waits)
	hud.crowd_note("cas_door")
	if in_casualty and walking:
		# And off the doctor.
		var feet := _screen_of(player.position)
		var head := _screen_of(player.position + Vector3(0, 1.8, 0))
		var half := UiKit.px(16)
		hud.crowd_block(Rect2(minf(feet.x, head.x) - half, head.y, absf(feet.x - head.x) + half * 2.0, feet.y - head.y))
	for cubicle in CasualtyRoom.CUBICLE_X.size():
		var patient := shift.in_cubicle(cubicle) if in_casualty else null
		var shown := patient != null and walking
		var text := cubicle_tag(cubicle, patient)
		hud.set_tag("cas_c%d" % cubicle, text, _screen_of(casualty.cubicle_tag_point(cubicle)), shown,
			patient != null and patient.triage() == "red", false, true)
	var tagged := {}
	if in_casualty:
		for patient in shift.board():
			var seat := casualty.seat_of(patient)
			if seat < 0:
				continue
			tagged[seat] = true
			hud.set_tag("cas_s%d" % seat, patient.called(), _screen_of(casualty.tag_point(patient)), walking,
				patient.triage() == "red", false, true)
	for seat in CasualtyRoom.SEATS.size():
		if not tagged.has(seat):
			hud.set_tag("cas_s%d" % seat, "", Vector2.ZERO, false)


## Where a place in the ward is on the screen, wherever it is drawn (WardRing).
func _screen_of(point: Vector3) -> Vector2:
	point = tabletop.ring.seen(point)
	return camera.unproject_position(point) if not camera.is_position_behind(point) else _behind_point(point)

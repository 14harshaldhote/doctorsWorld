class_name PracticeTheatre
extends Theatre
## The practice theatre, from the first screen (1.35.0): Theatre 2 after
## hours, with Dr. Iyer's team round a rubber patient, and the doctor
## standing at the table from the start (InsideTheatre). The operation is a
## new one every time. Nothing in it counts: no experience, no scores, no
## trust. Only what has been said is kept, so nobody ever repeats a joke.

## Seconds the title stays up; the player's own room waits for it.
const TITLE_FOR := 2.2

## The seed of the next operation, or -1 for a new one each time (tests).
var next_seed := -1


## real: the doctor whose save this is, or null before there is one. The
## theatre plays with a copy, which shares only what has been said.
func _init(real: PlayerProfile = null) -> void:
	var stand_in := PlayerProfile.new()
	if real != null:
		stand_in = PlayerProfile.from_dict(real.to_dict())
		stand_in.said = real.said
	super(stand_in)


static func _data() -> Dictionary:
	return InsideTheatre.data()["practice"]


## What the dummy changes in the operation (Procedures.for_patient). Its
## last words, Dr. Iyer's, are ones this doctor hasn't heard, however many
## times they operate in one evening; then a short one that may come back.
static func patient(doctor: PlayerProfile = null) -> Dictionary:
	var data := _data()
	var made := {"patient": data["patient"], "first": data["patient"], "pronoun": "he",
		"timeout": {"patient": {"reads": data["reads"], "said": data["said"]}},
		"end_lines": {}, "outcome_lines": data["outcomes"]}
	for outcome: String in ["won", "struggled"]:
		var lines := (data[outcome] as Array).map(func(entry: Dictionary) -> String: return str(entry["text"]))
		var fresh := lines.filter(func(line: String) -> bool:
			return doctor == null or not doctor.said.has(PlayerProfile.said_key("iyer", line)))
		made["end_lines"][outcome] = [lines[-1]] if fresh.is_empty() else [fresh[0]]
	return made


func _begin_day() -> void:
	for id: String in ["rohit", "sunita"]:
		if people.has(id):
			(people[id]["rig"] as AvatarRig).visible = false
	hud.set_talking(true)
	_gather_team()
	_operate()
	var card: Array = _data()["card"]
	overlay.card(str(card[0]), str(card[1]), TITLE_FOR)
	(view as OperationView).inside.view.not_before = TITLE_FOR
	_clear_in = 1.6


func _operate() -> void:
	open_task("appendix")
	var screen := view as OperationView
	screen.done_text = str(_data()["done"])
	screen.step_in()


func _open_view(task: OperationTask) -> OperationView:
	var made := super(task)
	made.practice = true
	return made


func _make_operation() -> OperationTask:
	var with_seed := next_seed if next_seed >= 0 else randi() % 100000
	var made := OperationTask.new(with_seed, {"scrub": 100, "called": profile.called(), "casebook": patient(profile)}.merged(operation_setup, true))
	# So that what the surgeon says at the end is noted, and not said again.
	made.profile = profile
	return made


func _board_text() -> String:
	return str(_data()["board"])


func _on_task_finished(_task: TrainingTask) -> void:
	view.show_result(str(_data()["reward"]))
	save_requested.emit()


func _on_retry() -> void:
	_close_task()
	_gather_team()
	_operate()


func _on_leave() -> void:
	_on_done()


func _on_done() -> void:
	_close_task()
	save_requested.emit()
	day_finished.emit()

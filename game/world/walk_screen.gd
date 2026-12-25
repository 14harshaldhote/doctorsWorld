class_name WalkScreen
extends Node3D
## A walk of the doctor's own as a screen by itself (EyesWalk): the gate on
## the first morning, before there is a ward to come from.

signal finished

var walk: EyesWalk


func _init(for_profile: PlayerProfile = null, walk_id: String = "gate") -> void:
	name = "WalkScreen"
	walk = EyesWalk.make(walk_id, for_profile if for_profile != null else PlayerProfile.new())


func _ready() -> void:
	walk.finished.connect(func() -> void: finished.emit())
	walk.begin(self)


func _process(delta: float) -> void:
	walk.tick(delta)

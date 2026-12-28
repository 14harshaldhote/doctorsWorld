class_name PhoneSide
extends RefCounted
## The game's line to the code that only runs on the phone itself: the
## camera with the phone's place in the room (TableLink), reminders
## (ReminderBackend) and what the hand feels (Feel). The game tells it
## something under a name and reads what it says under another, in the same
## words on every phone.
##
## On an iPhone or iPad the line is the app's own environment variables: the
## code in addons/dw_table, dw_reminders and dw_feel reads and writes them,
## and needs nothing of the engine. On an Android phone it is a small plugin
## in the app (addons/dw_android). Anywhere else nobody is listening, and
## tests read the variables themselves.

const PLUGIN := "DoctorsWorldPhone"

## The Android plugin, or null.
static var _plugin: Object = Engine.get_singleton(PLUGIN) if Engine.has_singleton(PLUGIN) else null


## True where there is somebody to tell.
static func here() -> bool:
	return _plugin != null or OS.get_name() == "iOS"


## True on an Android phone.
static func android() -> bool:
	return _plugin != null


static func tell(what: String, order: String) -> void:
	if _plugin != null:
		_plugin.call("tell", what, order)
	else:
		OS.set_environment(what, order)


## What the phone says under this name, or nothing.
static func told(what: String) -> String:
	return str(_plugin.call("told", what)) if _plugin != null else OS.get_environment(what)

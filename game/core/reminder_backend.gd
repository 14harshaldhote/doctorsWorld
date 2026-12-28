class_name ReminderBackend
extends RefCounted
## Hands the reminder plan to the phone (PhoneSide). There a small piece of
## its own code (addons/dw_reminders on an iPhone, Reminders.java in
## addons/dw_android on an Android phone) schedules it with the phone's own
## notifications, then says whether the player allowed reminders. Nothing
## leaves the device. Elsewhere there is nothing to send to. Tests swap in a
## fake (see Reminders.backend).

const PAYLOAD := "DW_REMINDERS"
const STATUS := "DW_REMINDERS_STATUS"

## The last plan handed over, for tests and for not repeating ourselves.
var last_sent := ""


func supported() -> bool:
	return PhoneSide.here()


## "granted", "denied", "undetermined", "unsupported", or "unknown" before
## the phone has said.
func status() -> String:
	var said := PhoneSide.told(STATUS)
	return said if not said.is_empty() else "unknown"


func send(payload: String) -> void:
	if payload == last_sent:
		return
	last_sent = payload
	if supported():
		PhoneSide.tell(PAYLOAD, payload)

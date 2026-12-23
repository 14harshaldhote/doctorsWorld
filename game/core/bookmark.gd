class_name Bookmark
extends RefCounted
## Where the doctor is in the middle of a day (1.39.0), so a game closed
## halfway carries on from there instead of from the morning.
##
## The mark is a copy of the career at a quiet moment (what a day can change,
## PlayerProfile.MORNING_KEYS) together with the ward as it stood: which part
## of the story comes next, casualty with everybody in it, and who is where.
## The ward makes one whenever a part of the day is done and the doctor is
## free (Ward.keep_place). What happens after the mark, half a conversation
## or half an operation, is played again.
##
## Kept in the career's save, packed small. A mark that can't be read, or is
## from another day, is simply not there: the day starts from the morning,
## as it always did.

const VERSION := 1
## The most a packed mark can hold, unpacked, in bytes.
const MOST := 8 * 1024 * 1024
const MOST_TEXT := 2 * 1024 * 1024


## Keeps the place: the career as it is now, and the ward's own notes.
static func keep(profile: PlayerProfile, ward: Dictionary) -> void:
	profile.here = {"v": VERSION, "day": profile.day, "snap": profile.snapshot(), "ward": ward}
	profile.here_packed = ""


static func clear(profile: PlayerProfile) -> void:
	profile.here = {}
	profile.here_packed = ""


## The mark for today, or {}.
static func today(profile: PlayerProfile) -> Dictionary:
	return profile.here if int(profile.here.get("day", -1)) == profile.day else {}


## The mark as it goes into the save: one line of text, or "".
static func pack(profile: PlayerProfile) -> String:
	if today(profile).is_empty():
		return ""
	if profile.here_packed.is_empty():
		var raw := var_to_bytes(profile.here)
		var text := Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))
		profile.here_packed = "%d|%s|%s" % [raw.size(), text.md5_text(), text]
	return profile.here_packed


## Reads a mark from a save. Plain values only (var_to_bytes without
## objects), and the shape is checked before anything uses it.
static func unpack(profile: PlayerProfile, text: Variant) -> void:
	clear(profile)
	if typeof(text) != TYPE_STRING or (text as String).is_empty() or (text as String).length() > MOST_TEXT:
		return
	# Whole, or not at all: the text brings its own check.
	var parts := (text as String).split("|")
	if parts.size() != 3 or not parts[0].is_valid_int() or parts[2].is_empty() or parts[2].md5_text() != parts[1]:
		return
	var size := int(parts[0])
	if size <= 0 or size > MOST:
		return
	var raw := Marshalls.base64_to_raw(parts[2]).decompress(size, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != size:
		return
	var data: Variant = bytes_to_var(raw)
	if typeof(data) != TYPE_DICTIONARY or data.get("v") != VERSION or typeof(data.get("day")) != TYPE_INT \
			or typeof(data.get("snap")) != TYPE_DICTIONARY or typeof(data.get("ward")) != TYPE_DICTIONARY:
		return
	if int(data["day"]) != profile.day:
		return
	profile.here = data
	profile.here_packed = text

extends RefCounted
## Stands in for the recordings (Speech.use_stand_in), so tests can follow
## any line at all: it "says" it on tick() at a steady pace and sends what a
## recording would: start, each word, the end. Nothing is heard.

## Every line said: {text, voice (who says it), rate, id}.
var spoken: Array[Dictionary] = []
## Letters a second at normal speed.
var pace := 15.0
## True: lines never start (a recording that won't play).
var mute := false
## False: no word marks are sent.
var marks := true

var _line := {}
var _words: Array[int] = []


func speak(text: String, who: String, rate: float, id: int) -> void:
	_cancel()
	spoken.append({"text": text, "voice": who, "rate": rate, "id": id})
	if mute:
		return
	_line = {"text": text, "id": id, "time": 0.0, "started": false, "rate": rate}
	_words.clear()
	for index in text.length():
		if text[index] != " " and (index == 0 or text[index - 1] == " "):
			_words.append(index)


func stop() -> void:
	_cancel()


func is_speaking() -> bool:
	return not _line.is_empty()


## The letter of the spoken text the voice has reached (-1 when silent).
func reached() -> float:
	if _line.is_empty():
		return -1.0
	return float(_line["time"]) * pace * float(_line["rate"])


func last() -> Dictionary:
	return spoken[spoken.size() - 1] if not spoken.is_empty() else {}


func tick(delta: float) -> void:
	if _line.is_empty():
		return
	var id := int(_line["id"])
	if not bool(_line["started"]):
		_line["started"] = true
		Speech.on_event("start", id, 0)
		if not _same(id):
			return
	_line["time"] = float(_line["time"]) + delta
	while marks and not _words.is_empty() and _words[0] <= reached():
		Speech.on_event("word", id, _words.pop_front())
		if not _same(id):
			return
	if reached() >= str(_line["text"]).length():
		_line = {}
		Speech.on_event("end", id, 0)


func _same(id: int) -> bool:
	return not _line.is_empty() and int(_line["id"]) == id


func _cancel() -> void:
	if _line.is_empty():
		return
	var id := int(_line["id"])
	_line = {}
	Speech.on_event("cancel", id, 0)

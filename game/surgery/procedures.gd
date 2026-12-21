class_name Procedures
extends RefCounted
## Every operation in the game as data: its steps, what each step needs
## from Tom's tray, what the doctor does (trace a cut, hold, tap something,
## decide, stitch), what the team says, the time-out board, what can go
## wrong and where things are inside. OperationTask plays any of them.
##
## Lines can name the patient with {name}, and use {he}, {He}, {his}, {His},
## {him} and {Him}, so one complication reads right for any patient. {called}
## is how the team addresses the doctor.
##
## Skin positions are centimetres in a 20 by 14 window, as in OperationTask.

## What can go wrong in any operation. A procedure lists which of these it
## can roll ("pool") and may change their lines ("lines").
const COMPLICATIONS := {
	"bleeding": {
		"title": "Stop the bleeding",
		"condition": "BLEEDING",
		"kind": "call",
		"tool": "clamp",
		"drain": 4.0,
		"call": "Bleeder! It's pumping. Stop it, quickly!",
		"act": "tap",
		"target": "bleeder",
		"start": "There, the bleeding vessel. Clamp it!",
		"hit": "Got it. Bleeding's stopped.",
		"miss": "Not there. Where it's spurting!",
		"fixed": "Bleeding's stopped. Breathe. Back to work.",
		"helps": {
			"swab": "Pressing on it. It's still pumping. Stop it at the source!",
			"suction": "I can see it now. Stop it at the source!",
		},
		"instruction": "Tap the bleeding vessel to clamp it",
		"hint": "Look for the spot that pulses with the heartbeat. That's the vessel. Clamp exactly there.",
		"vitals": {"hr": 126.0, "sys": 84.0, "dia": 48.0, "spo2": 97.0, "rr": 14.0},
		"note_failed": "The bleeding went on too long.",
	},
	"burst": {
		"title": "Wash it out",
		"condition": "BURST APPENDIX",
		"kind": "call",
		"tool": "suction",
		"drain": 1.5,
		"call": "It's burst. Pus everywhere. We need to clear this out before anything else.",
		"act": "hold",
		"seconds": 3.0,
		"start": "Keep the suction on it. Don't stop until it's clear.",
		"let_go": "Keep the suction on! It's filling up again.",
		"hold_label": "Hold the suction",
		"fixed": "Clear. Two swabs to mop the corners. Now, the appendix.",
		"swabs": 2,
		"helps": {"swab": "A swab won't do it. There's too much. We need to clear it all."},
		"swab_helps_only": true,
		"instruction": "Hold the suction on until it's clear",
		"vitals": {"hr": 108.0, "sys": 104.0, "dia": 64.0, "spo2": 97.0, "rr": 14.0},
	},
	"pressure": {
		"title": "Pressure falling",
		"condition": "PRESSURE FALLING",
		"kind": "decide",
		"speaker": "khan",
		"drain": 3.0,
		"line": "Pressure's falling. {bp}. Heart rate climbing. What do you want to do?",
		"options": [
			{"id": "fluids", "text": "Fluids, fast"},
			{"id": "deeper", "text": "Deepen the anaesthetic"},
			{"id": "carry_on", "text": "Carry on, it'll settle"},
		],
		"right": "fluids",
		"fixed": "Fluids running. Legs up... Pressure's coming back. Good call.",
		"wrong": {"deeper": [20.0, "Deeper drops it further! {He} needs fluid in the tank. Think!"]},
		"wrong_default": [12.0, "It isn't settling. It's falling. Decide!"],
		"bot_wrong": ["carry_on", "deeper"],
		"hint": "Fast heart, low pressure: the tank is running dry. What fills a tank?",
		"vitals": {"hr": 114.0, "sys": 80.0, "dia": 44.0, "spo2": 97.0, "rr": 14.0},
		"note_failed": "{His} blood pressure wasn't brought back up.",
		"note_wrong": "pressure drop",
	},
	"reaction": {
		"title": "Allergic reaction",
		"condition": "ALLERGIC REACTION",
		"kind": "decide",
		"speaker": "khan",
		"drain": 4.0,
		"line": "Rash across {his} chest. Pressure's dropping and {his} oxygen's falling. It's the antibiotic!",
		"options": [
			{"id": "adrenaline", "text": "Stop the antibiotic, give adrenaline"},
			{"id": "fluids", "text": "Run fluids and watch"},
			{"id": "carry_on", "text": "Keep going, we're nearly there"},
		],
		"right": "adrenaline",
		"fixed": "Antibiotic off. Adrenaline in... The rash is fading. Oxygen's coming up.",
		"wrong": {"fluids": [8.0, "Fluids alone won't stop a reaction. It's getting worse!"]},
		"wrong_default": [15.0, "{His} airway is swelling. We are not nearly anywhere!"],
		"bot_wrong": ["fluids", "carry_on"],
		"hint": "A rash, falling pressure and falling oxygen right after a new drug. Stop the drug first.",
		"vitals": {"hr": 132.0, "sys": 76.0, "dia": 40.0, "spo2": 88.0, "rr": 14.0},
		"note_failed": "The allergic reaction wasn't treated in time.",
		"note_wrong": "reaction",
	},
	"faint": {
		"title": "{He}'s fainting",
		"condition": "FAINTING",
		"kind": "decide",
		"speaker": "khan",
		"drain": 2.5,
		"line": "{He}'s gone grey and sweaty. Heart rate {hr}, and slowing. Pressure {bp}. Your call, {called}.",
		"options": [
			{"id": "flat", "text": "Stop. Lay {him} flat, legs up"},
			{"id": "adrenaline", "text": "Adrenaline, now"},
			{"id": "carry_on", "text": "Keep going, nearly done"},
		],
		"right": "flat",
		"fixed": "Legs up... colour's back. Heart rate seventy. {He} just fainted. Happens to the toughest people.",
		"wrong": {"adrenaline": [14.0, "Adrenaline? The heart is slow, not stopped. It's a faint! Lay {him} flat."]},
		"wrong_default": [10.0, "{He}'s grey and sweating. Stop and look at {him}!"],
		"bot_wrong": ["carry_on", "adrenaline"],
		"hint": "A SLOW heart with low pressure isn't bleeding. Bleeding makes the heart race. What does a faint need?",
		"vitals": {"hr": 46.0, "sys": 82.0, "dia": 48.0, "spo2": 97.0, "rr": 16.0},
		"note_failed": "The faint wasn't recognised and {he} wasn't laid flat.",
		"note_wrong": "faint",
	},
	"gas": {
		"title": "Too much gas",
		"condition": "PRESSURE FALLING",
		"kind": "decide",
		"speaker": "khan",
		"drain": 3.0,
		"line": "{His} pressure's dropping. {bp}. The belly is tight as a drum and the gas reads 19. What now?",
		"options": [
			{"id": "release", "text": "Let some gas out"},
			{"id": "fluids", "text": "Fluids, fast"},
			{"id": "carry_on", "text": "Carry on, it'll settle"},
		],
		"right": "release",
		"fixed": "Gas down to twelve... pressure's recovering. Too much gas squeezes the big veins shut.",
		"wrong": {"fluids": [8.0, "Fluids won't help while the gas squeezes {his} veins flat. Look at the gas!"]},
		"wrong_default": [12.0, "It's not settling. The gas is crushing the veins. Do something about it!"],
		"bot_wrong": ["fluids", "carry_on"],
		"hint": "The pressure dropped after the belly was filled. The gas gauge reads 19. What's squeezing the veins?",
		"vitals": {"hr": 112.0, "sys": 82.0, "dia": 46.0, "spo2": 96.0, "rr": 14.0},
		"note_failed": "The gas pressure was never let down.",
		"note_wrong": "gas pressure drop",
	},
	"bile": {
		"title": "Bile spill",
		"condition": "BILE LEAK",
		"kind": "call",
		"tool": "suction",
		"drain": 1.2,
		"call": "It's torn! Bile and stones everywhere. Clear it before the stones get lost.",
		"act": "hold",
		"seconds": 2.5,
		"start": "Suction on. Keep going until it's clear.",
		"let_go": "Don't stop! The stones are drifting.",
		"hold_label": "Hold the suction",
		"fixed": "Clear. Every stone you can see is out. Lost stones cause abscesses later.",
		"helps": {"swab": "A swab just smears it. Suck it clear."},
		"swab_helps_only": true,
		"instruction": "Hold the suction on until the bile is clear",
		"hint": "Spilled bile is cleared with suction, held on until it's gone.",
		"vitals": {"hr": 98.0, "sys": 112.0, "dia": 70.0, "spo2": 98.0, "rr": 14.0},
	},
	# The Chief's walk-ins only (1.33.0): ChiefDays.casebook_setup adds them
	# to the procedure's pool ("extra_pool"). "lead" speaks as the operation's
	# lead surgeon.
	"surprise": {
		"title": "Something nobody expected",
		"condition": "UNEXPECTED FINDING",
		"kind": "decide",
		"speaker": "lead",
		"drain": 1.0,
		"line": "Stop a moment, {called}. Look, just there. A hard lump, stuck where nothing should be stuck. Nobody knew it was there.",
		"options": [
			{"id": "sample", "text": "Finish the operation. Send a piece to the lab, and tell {him} after"},
			{"id": "take_all", "text": "Take the whole lump out while we're in"},
			{"id": "close", "text": "Close up now. Scans first, then decide"},
		],
		"right": "sample",
		"fixed": "Agreed. A small piece for the lab, the job we came for finished, and the rest is {his} decision, awake.",
		"wrong": {
			"take_all": [14.0, "The whole thing? We don't know what it is or how far it goes. And {he} signed for one operation, not two!"],
			"close": [8.0, "Close with the job half done? That's a second anaesthetic for nothing. Finish what {he} agreed to."],
		},
		"wrong_default": [10.0, "We can't stand here admiring it. Decide."],
		"bot_wrong": ["take_all", "close"],
		"hint": "{He} agreed to one operation. Finish that one, take a sample of the rest, and let {him} decide the next step awake.",
		"vitals": {"hr": 84.0, "sys": 118.0, "dia": 74.0, "spo2": 98.0, "rr": 14.0},
		"note_failed": "The lump nobody expected was left undecided too long.",
		"note_wrong": "surprise find",
		"note_right": "You found something nobody expected, took a sample and kept to what {he} agreed to.",
	},
	"airway": {
		"title": "The tube's slipped",
		"condition": "OXYGEN FALLING",
		"kind": "decide",
		"speaker": "khan",
		"drain": 4.0,
		"line": "Oxygen's falling fast. The left side of the chest isn't moving. I think the breathing tube has slipped.",
		"options": [
			{"id": "stop", "text": "Hands off. Let the tube be fixed first"},
			{"id": "oxygen", "text": "Turn the oxygen up and keep going"},
			{"id": "carry_on", "text": "Finish fast, we're nearly there"},
		],
		"right": "stop",
		"fixed": "Hands off... tube's back where it belongs. Both sides moving. Oxygen's climbing. Thank you for stopping.",
		"wrong": {"oxygen": [10.0, "More oxygen down a tube in the wrong place goes nowhere. Stop, and let me fix it!"]},
		"wrong_default": [16.0, "Nothing on that table matters until {he} can breathe. Stop!"],
		"bot_wrong": ["oxygen", "carry_on"],
		"hint": "Oxygen falling, and one side of the chest still: the breathing tube has moved. Stop operating so it can be put right.",
		"vitals": {"hr": 118.0, "sys": 104.0, "dia": 66.0, "spo2": 86.0, "rr": 14.0},
		"note_failed": "{His} breathing tube wasn't put right in time.",
		"note_wrong": "slipped tube",
	},
}

const TIMEOUT_TEXT := {"confirm": "Confirm", "stop": "Stop, that's wrong", "unsure": "Not sure"}


## A procedure by id, with the defaults filled in. Unknown ids give the
## appendectomy.
static func get_procedure(id: String) -> Dictionary:
	var made: Dictionary
	match id:
		"wound":
			made = _wound()
		"gallbladder":
			made = _gallbladder()
		"hernia":
			made = _hernia()
		"hip":
			made = _hip()
		"spleen":
			made = _spleen()
		"obstruction":
			made = _obstruction()
		"bile_leak":
			made = _bile_leak()
		_:
			made = _appendix()
	var defaults := {
		"pronoun": "he", "theatre": "Theatre 2", "lead": "iyer", "tray": Instruments.ALL.duplicate(),
		"count": true, "opens": "retract", "pool": ["bleeding", "pressure"], "lines": {}, "slots": {},
		"antibiotic": "co-amoxiclav", "base_swabs": 3,
	}
	for key: String in defaults:
		if not made.has(key):
			made[key] = defaults[key]
	return made


## A procedure for somebody else: a patient from the Chief's casebook in
## place of the one the story wrote it for. who gives:
##   "patient", "first"   the new names ("Grace Mathew", "Grace")
##   "pronoun", "theatre", "lead", "antibiotic"   only if they change
##   "swaps"     [[old, new], ...] put through every line (the old patient's
##               job, what they ate, what was found inside them)
##   "timeout"   {row id: {field: value}} laid over the board's rows
##   "end_lines", "outcome_lines", "notes"   laid over the procedure's own
##   "extra_pool"   more complications this patient's operation may roll
## The old patient's names are swapped everywhere first.
static func for_patient(procedure: Dictionary, who: Dictionary) -> Dictionary:
	var swaps: Array = []
	var old_full := str(procedure.get("patient", ""))
	var old_first := str(procedure.get("first", old_full))
	if not old_full.is_empty() and who.has("patient"):
		swaps.append([old_full, str(who["patient"])])
	if not old_first.is_empty() and who.has("first"):
		swaps.append([old_first, str(who["first"])])
	swaps.append_array(who.get("swaps", []))
	var made: Dictionary = _swapped(procedure, swaps)
	for key: String in ["patient", "first", "pronoun", "theatre", "lead", "antibiotic", "count_line"]:
		if who.has(key):
			made[key] = who[key]
	for key: String in ["end_lines", "outcome_lines", "notes"]:
		if who.has(key):
			var merged: Dictionary = (made.get(key, {}) as Dictionary).duplicate()
			merged.merge(who[key], true)
			made[key] = merged
	for extra: String in who.get("extra_pool", []):
		var pool: Array = (made.get("pool", []) as Array).duplicate()
		if extra not in pool:
			pool.append(extra)
		made["pool"] = pool
	var rows: Dictionary = who.get("timeout", {})
	for row: Dictionary in made.get("timeout", []):
		if rows.has(str(row.get("id", ""))):
			row.merge(rows[str(row["id"])], true)
	return made


## A deep copy of value with every [old, new] pair swapped in its text.
static func _swapped(value: Variant, swaps: Array) -> Variant:
	match typeof(value):
		TYPE_STRING:
			var text := str(value)
			for pair: Array in swaps:
				text = text.replace(str(pair[0]), str(pair[1]))
			return text
		TYPE_DICTIONARY:
			var made: Dictionary = (value as Dictionary).duplicate()
			for key: Variant in made:
				made[key] = _swapped(made[key], swaps)
			return made
		TYPE_ARRAY:
			# A copy of the same kind of list (some are lists of text only).
			var list: Array = (value as Array).duplicate()
			for index in list.size():
				list[index] = _swapped(list[index], swaps)
			return list
	return value


static func ids() -> Array[String]:
	return ["appendix", "wound", "gallbladder", "hernia", "hip", "spleen", "obstruction", "bile_leak"]


## A complication's data, with the procedure's own lines laid over it.
static func complication(procedure: Dictionary, which: String) -> Dictionary:
	var made: Dictionary = (COMPLICATIONS.get(which, {}) as Dictionary).duplicate(true)
	var own: Dictionary = (procedure.get("lines", {}) as Dictionary).get(which, {})
	made.merge(own, true)
	return made


# --- Rohit's appendectomy (Day 3) ------------------------------------------

static func _appendix() -> Dictionary:
	return {
		"id": "appendix",
		"title": "Appendectomy",
		"patient": "Rohit Kulkarni",
		"first": "Rohit",
		"pronoun": "he",
		"guide": [Vector2(14.6, 7.3), Vector2(11.4, 11.7), Vector2(0.35, 0.25)],
		"wound_centre": Vector2(13.0, 9.5),
		"complication_after": "find",
		"delayed": "burst",
		"steps": [
			{"id": "incision", "tool": "scalpel", "title": "Open the skin", "act": "trace", "swab": true,
				"call": "Small cut, low on the right, along the line I drew. Your hands. Ask Tom for what you need.",
				"instruction": "Trace the dotted line in one stroke, end to end",
				"hint": "The scalpel cuts skin. Then follow the dotted line in one smooth stroke."},
			{"id": "retract", "tool": "retractor", "title": "Hold it open", "act": "hold", "seconds": 2.0, "swab": true,
				"call": "Good. Now I need to see inside. Hold the edges apart for me.",
				"start": "Hold it there. Steady...", "let_go": "Don't let go! I need it open the whole time.",
				"hold_label": "Hold it open", "instruction": "Press and hold to keep the wound open",
				"hint": "Something that holds the edges apart. Then press and hold, without letting go."},
			{"id": "find", "tool": "forceps", "title": "Find the appendix", "act": "tap", "target": "appendix", "swab": true,
				"call": "Find the appendix. Follow the big bowel down to where it ends. Gently.",
				"hit": "There it is. Lift it up for me.",
				"miss": "That's small bowel. Gently! Follow the big one down to its end.", "traps": {"bowel": 4.0},
				"instruction": "Tap the appendix: the small tube where the big bowel ends",
				"hint": "The appendix is the thin tube at the very end of the big, pale bowel. Not the pink loops."},
			{"id": "clamp", "tool": "clamp", "title": "Clamp the base", "act": "tap", "target": "base",
				"call": "There it is. Close off its base, where it joins the bowel.",
				"hit": "Clamped. I'm tying it off.", "miss": "The clamp goes at its base, where it joins the bowel.",
				"traps": {"bowel": 4.0}, "instruction": "Tap the base of the appendix, where it joins the bowel",
				"hint": "The base is the end that's attached, not the free tip."},
			{"id": "cut", "tool": "scissors", "title": "Cut it free", "act": "tap", "target": "cut",
				"call": "Tied. Now cut it free, just above the clamp.",
				"hit": "And it's out. Into the dish.", "miss": "Just above the clamp. Not the bowel!",
				"traps": {"bowel": 4.0}, "instruction": "Tap just above the clamp to cut",
				"hint": "Cut on the appendix side of the clamp, so the tie stays on the bowel."},
			{"id": "close", "tool": "needle_holder", "title": "Close the skin", "act": "stitch",
				"call": "It's out. Now close the skin. Neat stitches, end to end.",
				"hint": "Stitches go across the cut, evenly spaced, from one end to the other."},
		],
		"timeout": [
			{"id": "patient", "label": "Patient", "reads": "Rohit Kulkarni, 19", "said": "Patient: Rohit Kulkarni, nineteen.", "right": "confirm"},
			{"id": "procedure", "label": "Operation", "reads": "Appendix removal", "said": "Operation: removal of the appendix.", "right": "confirm"},
			{"id": "side", "label": "Side", "reads": "LEFT lower belly", "said": "Side: left lower belly.", "right": "stop",
				"kind": "side", "catch": "Good catch. His notes say right. Tom, fix the board. That's what a time-out is for.",
				"stopped": "Wait. Left? It's his RIGHT side. Read the notes, not the board.",
				"note": "The board said LEFT and you confirmed it. Dr. Iyer stopped you at the incision. The time-out is there to catch exactly that.",
				"note_caught": "You caught the wrong side on the board at the time-out."},
			{"id": "allergy", "label": "Allergies", "reads": "None known", "said": "Allergies: none known.", "right": "allergy",
				"kind": "allergy", "known": "allergy_known"},
		],
		"end_lines": {
			"won": "Last stitch. Well done, everyone. Rohit, you can have your appendix in a jar.",
			"struggled": "Done. That was harder than it needed to be. But it's done.",
			"failed": "It's done.",
		},
		"outcome_lines": {
			"won": "Rohit is fine. You did that.",
			"struggled": "You got there. Not prettily.",
			"failed": "Dr. Iyer had to take over.",
		},
		"notes": {
			"burst": "The appendix burst while he waited. Putting the operation off made it longer and riskier.",
		},
	}


# --- Deepa's hand: a wound repair under local anaesthetic (Day 9) ------------

static func _wound() -> Dictionary:
	return {
		"id": "wound",
		"title": "Wound repair",
		"patient": "Deepa Rawat",
		"first": "Deepa",
		"pronoun": "she",
		"theatre": "Minor theatre",
		"awake": true,
		"count": false,
		"opens": "",
		"tray": ["syringe", "forceps", "scalpel", "clamp", "scissors", "needle_holder", "suction", "swab"],
		"pool": ["bleeding", "faint"],
		"complication_after": "explore",
		"extreme_after": "wash",
		"guide": [Vector2(9.0, 10.6), Vector2(16.6, 8.2), Vector2(0.2, 0.6)],
		"wound_centre": Vector2(12.8, 9.6),
		"skin": Color("#C98F6B"),
		"steps": [
			{"id": "numb", "tool": "syringe", "title": "Numb the edges", "act": "tap", "sequence": ["edge_a", "edge_b"],
				"call": "Your patient, your hands. I'm only watching. She's awake, so first things first.",
				"hits": ["One side numb.", "Both sides numb. She won't feel the rest."],
				"miss": "Into the skin either side of the cut, not into the cut itself.",
				"instruction": "Tap either side of the cut to numb it",
				"hint": "An awake patient feels everything. Local anaesthetic first, from the syringe, either side of the wound."},
			{"id": "wash", "tool": "syringe", "title": "Wash it out", "act": "hold", "seconds": 2.5,
				"call": "Numb. Now, before you look for anything, what does a kitchen wound need?",
				"start": "Flush it. Plenty of saline. Kitchens are not clean.", "let_go": "Keep washing! There's still grit in it.",
				"hold_label": "Wash it out", "instruction": "Press and hold to wash the wound out",
				"hint": "Dirty wounds are washed out with lots of saline before anything else. The syringe again."},
			{"id": "explore", "tool": "forceps", "title": "Find the glass", "act": "tap", "target": "glass",
				"call": "Clean. She said the bowl shattered. Glass hides. Find it before you close over it.",
				"hit": "Got it. A sliver the size of a rice grain. That would have festered for months.",
				"miss": "That's fat. Glass glints. Look for the light.",
				"traps": {"tendon": 8.0},
				"trap_lines": {"tendon": "Careful! That's a tendon. White, shiny, it moves when she bends her finger. Don't pull on it."},
				"trap_notes": {"tendon": "You grabbed the tendon while hunting for glass. Tendons are white and move with the fingers; glass glints."},
				"instruction": "Tap the piece of glass in the wound",
				"hint": "Glass catches the light and doesn't move. Tendons are white bands that slide when she bends a finger."},
			{"id": "close", "tool": "needle_holder", "title": "Close the wound", "act": "stitch",
				"call": "Nothing left inside. Close it. Small, even stitches. She chops onions for a living.",
				"hint": "Across the cut, evenly spaced, end to end."},
		],
		"timeout": [
			{"id": "patient", "label": "Patient", "reads": "Deepa Rawat, 34", "said": "Patient: Deepa Rawat, thirty-four.",
				"right": "confirm", "wrong_reads": "Deepa Rawat, 43", "wrong_said": "Patient: Deepa Rawat, forty-three.",
				"wrong_note": "The board said she was 43. She's 34. Wrong details on a board are how the wrong patient gets operated on."},
			{"id": "side", "label": "Side", "reads": "RIGHT forearm", "said": "Side: right forearm.", "right": "confirm",
				"kind": "side", "wrong_reads": "LEFT forearm", "wrong_said": "Side: left forearm.",
				"catch": "Good. It's her right arm. Tom, fix the board.",
				"stopped": "Stop. Which arm is cut? Her RIGHT. Look at the patient, not the board.",
				"note": "The board said LEFT and you confirmed it. Dr. Iyer stopped you before the first needle.",
				"note_caught": "You caught the wrong arm on the board at the time-out."},
			{"id": "tetanus", "label": "Tetanus", "reads": "Up to date", "said": "Tetanus: up to date.", "right": "known",
				"kind": "known", "known": "tetanus_known",
				"stop_known": "Twenty years since her last jab? Then she gets a booster before she leaves. Good.",
				"unsure": "Not sure? Then she gets a booster to be safe.",
				"unsure_known": "You asked her. It's been twenty years. Say so. But fine, she'll get a booster.",
				"confirm": "Up to date. Noted.",
				"note_confirm_known": "She told you her last tetanus jab was twenty years ago, and you confirmed 'up to date'. A dirty kitchen wound needs a booster.",
				"note_confirm": "Nobody asked about tetanus, and the board said 'up to date'. Grace caught it later. A dirty wound needs a booster.",
				"note_known": "You asked about tetanus and stopped the board. She got her booster."},
		],
		"slots": {
			"glass": [Vector2(13.6, 9.0), Vector2(11.4, 10.1), Vector2(15.0, 8.7)],
			"tendon": [Vector2(12.2, 9.9), Vector2(14.3, 9.3)],
			"fat": [Vector2(10.6, 10.4), Vector2(15.6, 8.6), Vector2(12.9, 9.5)],
			"bleeder": [Vector2(11.8, 10.0), Vector2(14.6, 8.9)],
		},
		"fixed_targets": {"edge_a": Vector2(12.3, 8.1), "edge_b": Vector2(13.4, 11.2)},
		"parts": [
			{"id": "gape", "kind": "disc", "at": "wound", "size": Vector2(0.075, 0.016), "colour": Color("#8E2626"), "show": "open&!closing", "angle": true},
			{"id": "gape_deep", "kind": "disc", "at": "wound", "size": Vector2(0.066, 0.011), "colour": Color("#5A1414"), "show": "open&!closing", "angle": true, "lift": 0.002},
			{"id": "grit", "kind": "dots", "at": "wound", "colour": Color("#6B5A3E"), "show": "!done:wash&!closing"},
			{"id": "tendon", "kind": "tube", "colour": Color("#F2F0E6"), "size": Vector2(0.0042, 0.036), "show": "open&!closing", "tap": true, "angle": true, "lift": 0.008},
			{"id": "fat", "kind": "blob", "colour": Color("#F0D98A"), "size": Vector2(0.0075, 0.0), "show": "open&!closing", "tap": true, "lift": 0.009},
			{"id": "glass", "kind": "sliver", "colour": Color("#E6FBFF"), "size": Vector2(0.012, 0.004), "show": "!done:explore&!closing", "tap": true, "glow": true, "lift": 0.013},
			{"id": "glass2", "kind": "sliver", "colour": Color("#E6FBFF"), "size": Vector2(0.01, 0.0035), "show": "!done:explore&!closing", "tap": true, "glow": true, "extreme": true, "lift": 0.013},
			{"id": "numbed", "kind": "dots", "at": "edges", "colour": Color("#F4D0B8"), "show": "done:numb&!closing"},
		],
		"extreme": {"sequence": {"explore": ["glass", "glass2"]}},
		"end_lines": {
			"won": "Last stitch. Neat. She'll be chopping onions in ten days.",
			"struggled": "Done. It'll heal. She'll have a story and a scar.",
			"failed": "It's done.",
		},
		"outcome_lines": {
			"won": "Deepa's hand is whole again.",
			"struggled": "Closed. Not your neatest work.",
			"failed": "Dr. Iyer had to finish it.",
		},
		"lines": {
			"bleeding": {"call": "There! Something's spurting from the edge. Stop it!"},
		},
	}


# --- Mrs. Ansari's keyhole gallbladder (Day 11) ------------------------------

static func _gallbladder() -> Dictionary:
	return {
		"id": "gallbladder",
		"title": "Keyhole gallbladder",
		"patient": "Farida Ansari",
		"first": "Farida",
		"pronoun": "she",
		"keyhole": true,
		"opens": "fill",
		"tray": ["port", "camera", "forceps", "clip", "scissors", "hook", "suction", "needle_holder"],
		"pool": ["bleeding", "bile"],
		"complication_after": "free",
		"extreme_after": "find",
		"base_swabs": 0,
		"count_line": "Count before closing. Ports: three in, three out. Stones in the bag. Instruments: all present.",
		"guide": [Vector2(11.9, 11.2), Vector2(13.3, 11.2), Vector2(0.0, 0.25)],
		"wound_centre": Vector2(12.6, 8.8),
		"steps": [
			{"id": "ports", "tool": "port", "title": "Put the ports in", "act": "tap", "sequence": ["port1", "port2", "port3"],
				"call": "Keyhole. Three small ports: the navel, under the breastbone, and the right side. Your lead.",
				"hits": ["Navel port in.", "Second port.", "Third port. Ready for the gas."],
				"miss": "On the marks, {called}. Ports go where I drew them.",
				"instruction": "Tap the three marks to put the ports in",
				"hint": "Ports are the tubes the instruments go through. One at each purple mark."},
			{"id": "fill", "tool": "camera", "title": "Fill and look", "act": "fill",
				"call": "Ports in. Gas in, camera in. Fill her up to working pressure. Twelve to fifteen. Not more.",
				"start": "Gas flowing. Watch the gauge.",
				"low": "Not enough room to work. Fill it more.",
				"over": "Too much! Nineteen! That squeezes her veins.",
				"good": "Fourteen. Camera in... There's the liver. Good view.",
				"hold_label": "Hold to fill",
				"instruction": "Hold to fill with gas. Let go between 12 and 15",
				"hint": "Hold, and watch the gauge on the button. Let go as soon as it's in the green, 12 to 15."},
			{"id": "find", "tool": "forceps", "title": "Find the gallbladder", "act": "tap", "target": "gallbladder",
				"call": "Find the gallbladder. Lift it up so we can see underneath.",
				"hit": "There. Lifted. Now we can see what's beneath it.",
				"miss": "That's liver. The gallbladder is the green pear hanging under it.",
				"traps": {"duodenum": 6.0},
				"trap_lines": {"duodenum": "That's the bowel! Grasping it can tear it. The gallbladder is green."},
				"instruction": "Tap the gallbladder: the green pear under the liver",
				"hint": "Under the dark red liver hangs a small green pear. That's the gallbladder."},
			{"id": "clip_duct", "tool": "clip", "title": "Clip the duct", "act": "tap", "target": "duct",
				"call": "The critical view. Three tubes in there. Clip the one that drains the gallbladder. Only that one.",
				"hit": "Clipped. Follow it with your eyes: it runs into the gallbladder. That's the cystic duct.",
				"miss": "Not that. Follow each tube with your eyes. Which one runs into the gallbladder?",
				"traps": {"cbd": 25.0, "artery": 6.0},
				"trap_lines": {
					"cbd": "STOP! That's the main bile duct! It runs past the gallbladder, not into it. Clip that and her liver can't drain!",
					"artery": "That one pulses. That's the artery. We want the duct, the one that runs into the gallbladder.",
				},
				"trap_notes": {"cbd": "You went for the main bile duct. It runs past the gallbladder; the cystic duct runs into it. Clipping the main duct is the injury surgeons fear most."},
				"instruction": "Tap the duct that runs INTO the gallbladder",
				"hint": "The duct you want has one end in the gallbladder. The thick tube that carries on past is the main duct. Leave it alone."},
			{"id": "clip_artery", "tool": "clip", "title": "Clip the artery", "act": "tap", "target": "artery",
				"call": "Now its blood supply. The thin one that pulses.",
				"hit": "Clipped. No blood to it now.", "miss": "The thin red one, the one that pulses.",
				"traps": {"cbd": 25.0},
				"trap_lines": {"cbd": "No! The main duct again! The artery is the thin red one."},
				"trap_notes": {"cbd": "You went for the main bile duct. It runs past the gallbladder; the cystic duct runs into it. Clipping the main duct is the injury surgeons fear most."},
				"instruction": "Tap the thin artery that pulses",
				"hint": "Thin, red, beating with the heart. That's the artery."},
			{"id": "divide", "tool": "scissors", "title": "Cut between the clips", "act": "tap", "target": "between",
				"call": "Both clipped. Cut them, between the clips.",
				"hit": "Divided. Clips holding.", "miss": "Between the clips, {called}.",
				"traps": {"cbd": 25.0},
				"trap_notes": {"cbd": "You went for the main bile duct. It runs past the gallbladder; the cystic duct runs into it. Clipping the main duct is the injury surgeons fear most."},
				"instruction": "Tap between the clips to cut",
				"hint": "Cut between the two pairs of clips, so both ends stay closed."},
			{"id": "free", "tool": "hook", "title": "Peel it off the liver", "act": "hold", "seconds": 2.5,
				"call": "Peel it off the liver bed. Gently, with the hook. Steady pressure.",
				"start": "That's it. Steady. Peel, don't tear.", "let_go": "Don't stop halfway! It's bleeding from the bed.",
				"hold_label": "Hold to peel", "instruction": "Press and hold to peel the gallbladder off",
				"hint": "The hook burns through the thin layer joining it to the liver. Hold steadily until it's free."},
			{"id": "remove", "tool": "forceps", "title": "Out it comes", "act": "tap", "target": "bag",
				"call": "Free. Into the bag, and out through the navel port.",
				"hit": "In the bag. Out it comes. Stones and all.", "miss": "Into the bag, {called}.",
				"instruction": "Tap the bag to drop the gallbladder in",
				"hint": "The white bag. Drop it in so no stones spill on the way out."},
			{"id": "close", "tool": "needle_holder", "title": "Close the navel port", "act": "stitch",
				"call": "Gas out. Close the navel port. The others just need glue.",
				"hint": "A few stitches across the little cut at the navel."},
		],
		"timeout": [
			{"id": "patient", "label": "Patient", "reads": "Farida Ansari, 45", "said": "Patient: Farida Ansari, forty-five.",
				"right": "confirm", "wrong_reads": "Farida Ansari, 54", "wrong_said": "Patient: Farida Ansari, fifty-four.",
				"wrong_note": "The board had her age wrong. Small errors on a board grow into big ones."},
			{"id": "procedure", "label": "Operation", "reads": "Keyhole gallbladder removal", "said": "Operation: keyhole removal of the gallbladder.",
				"right": "confirm", "wrong_reads": "Keyhole appendix removal", "wrong_said": "Operation: keyhole removal of the appendix.",
				"wrong_note": "The board named the wrong operation and you confirmed it."},
			{"id": "thinners", "label": "Blood thinners", "reads": "None", "said": "Blood thinners: none.", "right": "known",
				"kind": "known", "known": "aspirin_known",
				"stop_known": "She took aspirin this morning? Then I'll have platelets ready, and you be gentle with the liver bed.",
				"unsure": "Not sure? I'll keep blood ready, just in case.",
				"unsure_known": "You asked her. She took aspirin. Say so. I'll keep blood ready.",
				"confirm": "None. Good.",
				"note_confirm_known": "She told you she took aspirin this morning, and you confirmed 'none'. The liver bed oozed more than it should have.",
				"note_confirm": "Nobody asked about blood thinners. She'd taken aspirin. The liver bed oozed.",
				"note_known": "You knew about the aspirin and told the team. Blood was ready.",
				"confirm_effect": "bleeding"},
			{"id": "allergy", "label": "Allergies", "reads": "None known", "said": "Allergies: none known.", "right": "allergy",
				"kind": "allergy", "allergic": false, "asked": "allergy_asked"},
		],
		"slots": {
			"layout": ["left", "right"],
		},
		"fixed_targets": {"port1": Vector2(12.6, 11.2), "port2": Vector2(9.4, 6.6), "port3": Vector2(16.0, 7.0),
			"bag": Vector2(16.2, 11.0)},
		"view_centre": Vector2(12.6, 8.8),
		"lines": {
			"bleeding": {"call": "Bleeding from the liver bed! Find it and clip it!", "tool": "clip",
				"start": "There, where it's welling up. Clip it!", "hit": "Clipped. Dry again."},
		},
		"end_lines": {
			"won": "Glue on the ports. Four tiny scars and no gallbladder. Lovely work.",
			"struggled": "Done. That was a long hour. She'll be fine.",
			"failed": "It's done.",
		},
		"outcome_lines": {
			"won": "Farida's gallbladder is in a jar.",
			"struggled": "Out, the hard way.",
			"failed": "Dr. Iyer had to take over.",
		},
	}


# --- Raju's stuck hernia (Day 12) --------------------------------------------

static func _hernia() -> Dictionary:
	return {
		"id": "hernia",
		"title": "Hernia repair",
		"patient": "Raju Yadav",
		"first": "Raju",
		"pronoun": "he",
		"tray": ["scalpel", "forceps", "retractor", "needle_holder", "scissors", "clamp", "mesh", "swab"],
		"pool": ["bleeding", "pressure"],
		"complication_after": "reduce",
		"extreme_after": "retract",
		"guide": [Vector2(8.4, 9.6), Vector2(14.8, 11.6), Vector2(0.1, -0.5)],
		"wound_centre": Vector2(11.6, 10.0),
		"steps": [
			{"id": "incision", "tool": "scalpel", "title": "Open the groin", "act": "trace", "swab": true,
				"call": "The lump's been stuck since last night. Open over it, along my line. You lead.",
				"instruction": "Trace the dotted line in one stroke, end to end",
				"hint": "Scalpel, then the dotted line in one smooth stroke."},
			{"id": "retract", "tool": "retractor", "title": "Hold it open", "act": "hold", "seconds": 2.0, "swab": true,
				"call": "Open it up. I want to see the sac.",
				"start": "Hold. Steady.", "let_go": "Keep it open! I can't see.",
				"hold_label": "Hold it open", "instruction": "Press and hold to keep it open",
				"hint": "The retractor holds the edges apart. Hold it until it's done."},
			{"id": "find", "tool": "forceps", "title": "Open the sac", "act": "tap", "target": "sac",
				"call": "Find the sac, the thin bag the bowel slipped into. Open it.",
				"hit": "Sac's open. And there's the loop of bowel that was trapped.",
				"miss": "Not that. The sac is the pale, thin bag over the lump.",
				"traps": {"cord": 8.0},
				"trap_lines": {"cord": "That's the cord! It carries the blood supply to his testicle. Leave it alone."},
				"trap_notes": {"cord": "You grabbed the spermatic cord instead of the sac. Damage it and he can lose a testicle."},
				"instruction": "Tap the hernia sac: the thin pale bag",
				"hint": "The sac is the thin, pale bag. The cord is the firm rope beside it with a vessel running along it."},
			{"id": "check", "tool": "", "title": "Is the bowel alive?", "act": "decide", "variant": "bowel",
				"call": "Look at that loop. Look properly. Is it alive?",
				"instruction": "Read the bowel. Then decide",
				"hint": "Alive bowel is pink, shiny, moves and has a pulse in its fan. Bruised bowel can recover with warmth. Dead bowel is black and has to go."},
			{"id": "reduce", "tool": "forceps", "title": "Put it back", "act": "hold", "seconds": 2.0,
				"call": "It's alive. Ease it back into the belly where it belongs.",
				"start": "Gently. Steady pressure.", "let_go": "It's slipping back out. Keep going!",
				"hold_label": "Hold to ease it back", "instruction": "Press and hold to ease the bowel back",
				"hint": "Slow, steady pressure. Hold until it's all the way back."},
			{"id": "mesh", "tool": "mesh", "title": "Patch the weak spot", "act": "tap", "target": "defect",
				"call": "Now the weak spot it came through. Mesh over it, flat, no gaps.",
				"hit": "Mesh is in. That hole won't let anything through again.",
				"miss": "Over the hole it came through, {called}.",
				"traps": {"cord": 6.0},
				"trap_lines": {"cord": "Not over the cord! Lay it beside the cord, over the hole."},
				"instruction": "Tap the weak spot to lay the mesh over it",
				"hint": "The weak spot is the dark ring the bowel pushed through. Not the cord beside it."},
			{"id": "close", "tool": "needle_holder", "title": "Close", "act": "stitch",
				"call": "Close him up. He lays bricks for a living; make it strong.",
				"hint": "Across the cut, evenly, end to end."},
		],
		"timeout": [
			{"id": "patient", "label": "Patient", "reads": "Raju Yadav, 38", "said": "Patient: Raju Yadav, thirty-eight.",
				"right": "confirm", "wrong_reads": "Raju Yadav, 83", "wrong_said": "Patient: Raju Yadav, eighty-three.",
				"wrong_note": "The board had him as 83. He's 38. A wrong age on a board means somebody copied the wrong file."},
			{"id": "side", "label": "Side", "reads": "LEFT groin", "said": "Side: left groin.", "right": "confirm",
				"kind": "side", "wrong_reads": "RIGHT groin", "wrong_said": "Side: right groin.",
				"catch": "Right, it's the LEFT. The lump is on his left. Tom, fix the board.",
				"stopped": "Stop! The lump is on his LEFT. Look at the patient, not the board.",
				"note": "The board said RIGHT and you confirmed it. Dr. Iyer stopped you before the cut.",
				"note_caught": "You caught the wrong side on the board at the time-out."},
			{"id": "fasting", "label": "Last meal", "reads": "Nothing since last night", "said": "Last meal: nothing since last night.",
				"right": "known", "kind": "known", "known": "ate_known",
				"stop_known": "A paratha at five? Then his stomach is full. I'll put him to sleep fast and protect his airway. Thank you.",
				"unsure": "Not sure? Then I'll treat him as if he's eaten. Safer.",
				"unsure_known": "You asked him: a paratha at five. Say so! I'll protect his airway.",
				"confirm": "Empty stomach. Good.",
				"note_confirm_known": "He told you he ate at five, and you confirmed an empty stomach. A full stomach can come up into the lungs under anaesthetic.",
				"note_confirm": "Nobody asked when he last ate. He'd had a paratha at five. A full stomach can come up into the lungs.",
				"note_known": "You knew he'd eaten and told Dr. Khan. She protected his airway."},
			{"id": "allergy", "label": "Allergies", "reads": "None known", "said": "Allergies: none known.", "right": "allergy",
				"kind": "allergy", "allergic": false, "asked": "allergy_asked"},
		],
		"variants": {
			"bowel": {
				"pink": {"say": "Pink. Shiny. A ripple runs along it. You can see the pulse in its fan.", "right": "reduce",
					"look": "Colour: pink. Shine: glossy. Moving: yes. Pulse in its fan: strong."},
				"dusky": {"say": "Dark. Purple-ish. Dull. Barely moving. A faint pulse... maybe.", "right": "warm",
					"look": "Colour: dusky purple. Shine: dull. Moving: barely. Pulse in its fan: faint.",
					"after": "pink"},
				"dead": {"say": "Black-green. Dull. Not moving. No pulse. And that smell.", "right": "resect",
					"look": "Colour: black-green. Shine: none. Moving: no. Pulse in its fan: none."},
			},
		},
		"decisions": {
			"check": {
				"options": [
					{"id": "reduce", "text": "It's fine. Push it back"},
					{"id": "warm", "text": "Warm swabs. Wait five minutes"},
					{"id": "resect", "text": "It's dead. Cut out the loop"},
				],
				"right_lines": {
					"reduce": "Agreed. Pink and moving. It's alive.",
					"warm": "Good. Warm swabs, and we wait... Five minutes... Look. Pink. It's moving. It's back.",
					"resect": "Agreed. It's dead. I'll take the dead loop out and join the ends. Then it's yours again.",
				},
				"wrong_lines": {
					"pink:warm": [3.0, "It's pink and moving. Don't waste his anaesthetic time."],
					"pink:resect": [12.0, "Cut out healthy bowel? It's pink and moving! Look before you cut."],
					"dusky:reduce": [14.0, "Push back bowel that might be dying? Give it a chance first. Warmth."],
					"dusky:resect": [10.0, "Not so fast. Bruised isn't dead. Warm it, give it five minutes."],
					"dead:reduce": [22.0, "That loop is dead! Put it back and it bursts inside him tonight."],
					"dead:warm": [6.0, "No pulse, black, that smell. No amount of warmth brings that back."],
				},
				"notes": {
					"right": "You read the trapped bowel right: colour, shine, movement and pulse.",
					"wrong": "You misread the trapped bowel. Colour, shine, movement and pulse tell you if it's alive.",
				},
			},
		},
		"slots": {
			"cord_side": ["below", "above"],
		},
		"parts": [
			{"id": "gape", "kind": "disc", "at": "wound", "size": Vector2(0.07, 0.03), "colour": Color("#8E2626"), "show": "open&!closing", "angle": true},
			{"id": "gape_deep", "kind": "disc", "at": "wound", "size": Vector2(0.06, 0.024), "colour": Color("#5A1414"), "show": "open&!closing", "angle": true, "lift": 0.002},
			{"id": "sac", "kind": "blob", "colour": Color("#EBD3C8"), "size": Vector2(0.016, 0.6), "show": "open&!done:find&!closing", "tap": true},
			{"id": "loop", "kind": "ring", "colour": "bowel", "size": Vector2(0.011, 0.03), "show": "done:find&!done:reduce&!closing", "lift": 0.012},
			{"id": "loop2", "kind": "ring", "at": "loop2", "colour": "bowel", "size": Vector2(0.009, 0.024), "show": "done:find&!done:reduce&!closing", "lift": 0.014},
			{"id": "cord", "kind": "tube", "colour": Color("#C9A88A"), "size": Vector2(0.005, 0.05), "show": "open&!closing", "tap": true, "angle": true},
			{"id": "defect", "kind": "ring", "colour": Color("#4A1010"), "size": Vector2(0.003, 0.012), "show": "done:reduce&!done:mesh&!closing", "tap": true},
			{"id": "mesh_in", "kind": "sliver", "at": "defect", "colour": Color("#DDE8F0"), "size": Vector2(0.03, 0.022), "show": "done:mesh&!closing"},
		],
		"end_lines": {
			"won": "Strong repair. He'll be back on the scaffolding in six weeks. Not a day before.",
			"struggled": "Done. Harder than it needed to be. He'll heal.",
			"failed": "It's done.",
		},
		"outcome_lines": {
			"won": "Raju's hernia is fixed for good.",
			"struggled": "Fixed. It took a while.",
			"failed": "Dr. Iyer had to take over.",
		},
	}


# --- Mrs. Gomes's broken hip (Day 15) -----------------------------------------
# Dr. Bhatt's bone team borrows the general surgery senior: a sliding screw and
# plate through the side of the thigh, under X-ray, with her awake on a spinal.

static func _hip() -> Dictionary:
	return {
		"id": "hip",
		"title": "Hip fixation",
		"patient": "Philomena Gomes",
		"first": "Mrs. Gomes",
		"pronoun": "she",
		"theatre": "Theatre 3",
		"lead": "bhatt",
		"awake": true,
		"tray": ["scalpel", "retractor", "wire", "drill", "plate", "clamp", "swab", "needle_holder"],
		"pool": ["bleeding", "pressure"],
		"unknown_brings": {"warfarin_known": "bleeding"},
		"complication_after": "drill",
		"extreme_after": "retract",
		"antibiotic": "co-amoxiclav",
		"guide": [Vector2(8.6, 10.6), Vector2(16.4, 10.6), Vector2(0.0, 0.2)],
		"wound_centre": Vector2(12.5, 10.6),
		"view_centre": Vector2(12.4, 8.6),
		"count_line": "Count before closing. Swabs all back. Wire, drill bit, screwdriver: all on the tray.",
		"steps": [
			{"id": "incision", "tool": "scalpel", "title": "Open the side of the thigh", "act": "trace", "swab": true,
				"call": "She's awake behind the screen, with the spinal working. Straight down the side of the thigh, along my line.",
				"instruction": "Trace the dotted line in one stroke, end to end",
				"hint": "Scalpel, then the line down the side of the thigh, in one stroke."},
			{"id": "retract", "tool": "retractor", "title": "Down to the bone", "act": "hold", "seconds": 2.0, "swab": true,
				"call": "Through the muscle to the bone. Hold it open while I bring the X-ray in.",
				"start": "Hold. The X-ray's coming over.", "let_go": "Keep it open! I've lost the bone.",
				"hold_label": "Hold it open", "instruction": "Press and hold to keep the bone in view",
				"hint": "The retractor holds the muscle apart. Hold it until the X-ray is in."},
			{"id": "xray", "tool": "", "title": "Is the break lined up?", "act": "decide", "variant": "film",
				"call": "X-ray on. Front view, then side view. Is the break lined up?",
				"instruction": "Read both X-ray views. Then decide",
				"hint": "A break can look fine from the front and gape from the side. Check both views before you fix anything."},
			{"id": "wire", "tool": "wire", "title": "Aim the guide wire", "act": "tap", "target": "aim_centre",
				"call": "Guide wire. The big screw will follow it exactly, so put its tip where the screw should end.",
				"hit": "Dead centre, and deep. In old bone, that's the only place a screw holds.",
				"miss": "On one of the marks, {called}. Where should the tip end?",
				"traps": {"aim_high": 10.0, "aim_joint": 18.0, "aim_neck": 8.0},
				"trap_lines": {
					"aim_high": "Too high. In soft old bone a screw up there cuts out through the top of the head.",
					"aim_joint": "That's out through the joint! The tip would grind her hip socket every step she takes.",
					"aim_neck": "Too short. Only in the neck, the threads never reach the head, so nothing holds the break.",
				},
				"trap_notes": {
					"aim_high": "You aimed the wire high in the head. In soft bone, a high screw cuts out.",
					"aim_joint": "You aimed the wire out through the joint. It would have ground into the socket.",
					"aim_neck": "You aimed the wire short, in the neck. The screw has to reach deep into the head to hold.",
				},
				"instruction": "Tap where the wire's tip should end",
				"hint": "Dead centre of the head, and deep, just short of the joint. Not high, not short, never through."},
			{"id": "measure", "tool": "", "title": "Pick the screw", "act": "decide", "variant": "gauge",
				"call": "Measure. The screw stops five millimetres short of the wire tip. What length?",
				"instruction": "Read the gauge. Then pick the screw",
				"hint": "Take five off what the gauge reads. Longer pokes into the joint as the break settles; much shorter barely grips."},
			{"id": "drill", "tool": "drill", "title": "Drill over the wire", "act": "hold", "seconds": 2.5,
				"call": "Drill over the wire, to that depth. Steady. Don't push the wire through ahead of you.",
				"start": "Steady. Let the drill do the work.", "let_go": "Don't stop halfway! The wire bends if you stop and start.",
				"hold_label": "Hold the drill", "instruction": "Press and hold to drill over the wire",
				"hint": "Hold it steady until the channel is done. Stopping halfway bends the wire."},
			{"id": "plate", "tool": "plate", "title": "Screw and plate", "act": "hold", "seconds": 2.0,
				"call": "Screw in, then the plate slides over it. Hold the plate flat on the bone while Tom drives the screws.",
				"start": "Flat. Hold it there.", "let_go": "Keep it flat! A tilted plate pulls out.",
				"hold_label": "Hold the plate", "instruction": "Press and hold the plate against the bone",
				"hint": "Hold the plate flat on the side of the bone until all the screws are in."},
			{"id": "close", "tool": "needle_holder", "title": "Close", "act": "stitch",
				"call": "Last X-ray: perfect. Close her up. She wants to walk to her son's wedding in March.",
				"hint": "Across the cut, evenly, end to end."},
		],
		"timeout": [
			{"id": "patient", "label": "Patient", "reads": "Philomena Gomes, 81", "said": "Patient: Philomena Gomes, eighty-one.",
				"right": "confirm", "wrong_reads": "Philomena Gomes, 61", "wrong_said": "Patient: Philomena Gomes, sixty-one.",
				"wrong_note": "The board had her as 61. She's 81. At her age, twenty years changes every dose."},
			{"id": "side", "label": "Side", "reads": "LEFT hip", "said": "Side: left hip.", "right": "confirm",
				"kind": "side", "wrong_reads": "RIGHT hip", "wrong_said": "Side: right hip.",
				"catch": "Left. Her left leg is the short one, turned out. Tom, fix the board, and mark the leg again.",
				"stopped": "Stop! It's her LEFT hip. Look at the arrow on her leg, not the board.",
				"note": "The board said RIGHT and you confirmed it. Dr. Bhatt stopped you before the cut.",
				"note_caught": "You caught the wrong side on the board at the time-out."},
			{"id": "thinners", "label": "Blood thinners", "reads": "None", "said": "Blood thinners: none.", "right": "known",
				"kind": "known", "known": "warfarin_known",
				"stop_known": "Warfarin, stopped yesterday, with vitamin K. Her clotting this morning is 1.4. Good enough to cut.",
				"unsure": "Not sure? Then nobody cuts until I've checked her clotting... 2.6. She had her warfarin last night. Vitamin K, plasma, and blood in the room.",
				"unsure_known": "You checked her chart yourself. Warfarin, stopped. Say so! Clotting's 1.4. We can go.",
				"confirm": "None. Good.",
				"note_confirm_known": "You knew she was on warfarin and confirmed 'none'. Her clotting was only checked after she started bleeding.",
				"note_confirm": "Her warfarin was still on the chart, and the board said 'none'. She bled more than she should have.",
				"note_known": "You knew her warfarin had been stopped and told the team. Her clotting was checked before the cut.",
				"confirm_effect": "bleeding"},
			{"id": "allergy", "label": "Allergies", "reads": "None known", "said": "Allergies: none known.", "right": "allergy",
				"kind": "allergy", "allergic": true, "known": "allergy_known"},
		],
		"variants": {
			"film": {
				"lined": {"say": "Front view: the break is closed. Side view: the head sits straight on the neck.", "right": "fix",
					"look": "Front view: break closed. Side view: head straight on the neck. Angle: matches her good hip."},
				"rotated": {"say": "Front view looks fine. But on the side view the head is tipped back, and the break gapes.", "right": "reduce",
					"look": "Front view: looks lined up. Side view: head tipped back, break gaping.", "after": "lined"},
				"stuck": {"say": "They pulled and turned the leg once already. Still gaping, on both views. Something's caught in the break.",
					"right": "open", "look": "Front view: gaping. Side view: gaping. Pulled and turned once already: no change.",
					"after": "lined"},
			},
			"gauge": {
				"g100": {"say": "Wire tip just under the joint. The gauge reads 100.", "right": "95",
					"look": "Gauge on the wire: 100 mm. The screw stops 5 mm short of the tip."},
				"g105": {"say": "Wire tip just under the joint. The gauge reads 105.", "right": "100",
					"look": "Gauge on the wire: 105 mm. The screw stops 5 mm short of the tip."},
				"g95": {"say": "Small bones, small hip. Wire tip just under the joint. The gauge reads 95.", "right": "90",
					"look": "Gauge on the wire: 95 mm. The screw stops 5 mm short of the tip."},
			},
		},
		"decisions": {
			"xray": {
				"options": [
					{"id": "fix", "text": "Lined up. Fix it as it is"},
					{"id": "reduce", "text": "Pull the leg, turn the foot in, look again"},
					{"id": "open", "text": "Lever it into place through the cut"},
				],
				"right_lines": {
					"fix": "Agreed. Lined up. Now we fix it exactly like that.",
					"reduce": "Pull... turn the foot in... and look. Lined up. The side view is where breaks hide. Good eye.",
					"open": "Agreed. Pulling again won't free it. A lever through the cut... there. Lined up.",
				},
				"wrong_lines": {
					"lined:reduce": [4.0, "It's already lined up. Every extra pull on an old hip costs her blood."],
					"lined:open": [10.0, "Open up a break that's lined up? More blood and more infection, for nothing."],
					"rotated:fix": [16.0, "Look at the side view! Fix it like that and the screw cuts out in a month."],
					"rotated:open": [8.0, "Not yet. A pull and a turn will do it. Try the simple thing first."],
					"stuck:fix": [18.0, "Fix a gaping break? It will never heal. Look at both views."],
					"stuck:reduce": [6.0, "They already pulled and turned once. The same again won't free what's caught."],
				},
				"notes": {
					"right": "You read both X-ray views before fixing the break.",
					"wrong": "You misread the X-ray. A break can look fine from the front and gape from the side.",
				},
			},
			"measure": {
				"options": [
					{"id": "90", "text": "90 mm"},
					{"id": "95", "text": "95 mm"},
					{"id": "100", "text": "100 mm"},
				],
				"right_lines": {
					"90": "Ninety. Five short of the tip. Tom, ninety, and set the drill to match.",
					"95": "Ninety-five. Five short of the tip. Tom, ninety-five, and set the drill to match.",
					"100": "A hundred. Five short of the tip. Tom, a hundred, and set the drill to match.",
				},
				"wrong_lines": {
					"g100:100": [10.0, "That's the gauge itself. As the break settles, a screw that long pokes into the joint. Five short."],
					"g100:90": [6.0, "Ten short? The threads would barely grip the head. Five short of the gauge."],
					"g105:95": [6.0, "Ten short. It'd barely hold. The gauge reads 105."],
					"g105:90": [10.0, "Fifteen short? That hardly reaches the head. Read the gauge again."],
					"g95:95": [10.0, "That's the gauge itself. Too long: it ends up in the joint. Five short."],
					"g95:100": [16.0, "Longer than the wire? That goes straight through into her hip socket."],
				},
				"notes": {
					"right": "You picked the right screw: five millimetres short of the wire's tip.",
					"wrong": "You picked the wrong screw length. It stops five millimetres short of the wire tip.",
				},
			},
		},
		"parts": [
			{"id": "gape", "kind": "disc", "at": "wound", "size": Vector2(0.082, 0.026), "colour": Color("#8E2626"), "show": "open&!closing", "angle": true},
			{"id": "gape_deep", "kind": "disc", "at": "wound", "size": Vector2(0.07, 0.018), "colour": Color("#5A1414"), "show": "open&!closing", "angle": true, "lift": 0.013},
			{"id": "bone_in", "kind": "tube", "at": "wound", "size": Vector2(0.008, 0.13), "colour": Color("#E8E0CC"), "show": "open&!closing", "angle": true, "lift": 0.014},
		],
		"lines": {
			"bleeding": {"call": "It's welling up from the muscle! Find the vessel and clamp it!",
				"start": "There, where it's pumping. Clamp it!", "hit": "Clamped. Dry again."},
			"pressure": {"line": "Her pressure's dropping. {bp}. The spinal's taken her pressure with it, and she's eighty-one. What do you want?",
				"options": [
					{"id": "fluids", "text": "Fluids, fast"},
					{"id": "sedate", "text": "Sedate her, she's anxious"},
					{"id": "carry_on", "text": "Carry on, it'll settle"},
				],
				"wrong": {"sedate": [14.0, "Sedation drops it further! It's the spinal, not nerves. She needs fluid."]},
				"bot_wrong": ["carry_on", "sedate"],
				"fixed": "Fluids running, legs up a little... pressure's back. Spinals do that in the old. Good call."},
		},
		"end_lines": {
			"won": "Screw dead centre, plate flat. She'll stand up tomorrow. That's the whole point at eighty-one.",
			"struggled": "Done. It took longer than her bones would like. She'll be fine.",
			"failed": "It's done.",
		},
		"outcome_lines": {
			"won": "Mrs. Gomes's hip is fixed, and she can stand tomorrow.",
			"struggled": "Fixed, slowly.",
			"failed": "Dr. Bhatt had to take over.",
		},
	}


# --- Imran's spleen (Night 16) ------------------------------------------------
# A trauma laparotomy at two in the morning: Dr. Sethi in from home, the belly
# full of blood, pack it, find it, and decide whether the spleen can be saved.

static func _spleen() -> Dictionary:
	return {
		"id": "spleen",
		"title": "Emergency laparotomy",
		"patient": "Imran Ali",
		"first": "Imran",
		"pronoun": "he",
		"theatre": "Theatre 1",
		"lead": "sethi",
		"pool": ["pressure", "bleeding"],
		"delayed": "pressure",
		"complication_after": "pack",
		"extreme_after": "suction",
		"antibiotic": "co-amoxiclav",
		"guide": [Vector2(6.6, 7.4), Vector2(17.6, 7.4), Vector2(0.0, 0.12)],
		"wound_centre": Vector2(12.0, 7.4),
		# Framed up and left of the wound, so the spleen clears the panels.
		"view_centre": Vector2(11.0, 6.8),
		"count_line": "Count before closing. Swabs: every pack out and counted. Instruments: all present.",
		"steps": [
			{"id": "incision", "tool": "scalpel", "title": "Open the belly", "act": "trace", "swab": true,
				"call": "His belly is full of blood. Long cut down the middle, top to bottom. Fast and straight.",
				"instruction": "Trace the dotted line in one stroke, end to end",
				"hint": "Scalpel, then the long line down the middle in one stroke."},
			{"id": "retract", "tool": "retractor", "title": "Hold it open", "act": "hold", "seconds": 2.0, "swab": true,
				"call": "Open it up. Wide.",
				"start": "Hold. Here it comes.", "let_go": "Keep it open! I can't see anything but red.",
				"hold_label": "Hold it open", "instruction": "Press and hold to keep it open",
				"hint": "Hold the edges apart until it's done."},
			{"id": "suction", "tool": "suction", "title": "Clear the blood", "act": "hold", "seconds": 3.0,
				"call": "Two litres in there, at least. Clear it so we can see where it's coming from.",
				"start": "Keep going. Don't stop.", "let_go": "Don't stop! It's filling again.",
				"hold_label": "Hold the suction", "instruction": "Hold the suction on until it's clear",
				"hint": "Suction clears blood. Hold it on until you can see."},
			{"id": "pack", "tool": "swab", "title": "Pack the bleeding corner", "act": "tap", "target": "pack_spleen",
				"call": "Big swabs. Where's it coming from? Pack that corner first, hard. I'll pack the other three.",
				"hit": "Packed. Press... The pressure's coming up. Anaesthesia can catch up now.",
				"miss": "In a corner, {called}. Which one is bleeding?",
				"traps": {"pack_liver": 6.0, "pack_low_left": 5.0, "pack_low_right": 5.0},
				"trap_lines": {
					"pack_liver": "That's the liver side. Look where the blood keeps welling up: high on his left, under the broken ribs.",
					"pack_low_left": "Too low. The blood is coming from up under his left ribs, where he landed on the scaffold.",
					"pack_low_right": "Wrong corner altogether. Up on his left, under the ribs. Where it hurt him most.",
				},
				"trap_notes": {"pack_liver": "You packed the liver side first. His broken ribs and the pain at his left shoulder said spleen."},
				"instruction": "Tap the corner that's bleeding to pack it",
				"hint": "Broken left ribs, pain at the tip of his left shoulder, blood welling up high on the left. That's the spleen."},
			{"id": "look", "tool": "", "title": "Can the spleen be saved?", "act": "decide", "variant": "spleen",
				"call": "Packs out of that corner. Slowly. Look at the spleen and tell me.",
				"instruction": "Read the spleen and the monitor. Then decide",
				"hint": "A small tear that oozes, with the pressure holding, can be saved. A crack into the stalk, or pieces, with the pressure falling, can't."},
			{"id": "clamp", "tool": "clamp", "title": "Clamp the stalk", "act": "tap", "target": "stalk",
				"call": "Clamp the stalk, where the vessels go in. Hug the spleen. The tail of the pancreas lies right against it.",
				"call_after": {
					"save": "While I stitch the tear, a soft clamp across the stalk so it stops bleeding. Hug the spleen. Mind the pancreas.",
					"remove": "Clamp the stalk, where the vessels go in. Hug the spleen. The tail of the pancreas lies right against it.",
				},
				"hit": "On the stalk, clear of the pancreas. That's the hard part done.",
				"miss": "On the stalk, {called}. The vessels going into the spleen.",
				"traps": {"pancreas": 20.0},
				"trap_lines": {"pancreas": "Not that! That's the tail of the pancreas. Crush it and it leaks juices that digest everything round it."},
				"trap_notes": {"pancreas": "You clamped the tail of the pancreas. It lies against the spleen's stalk, and a crushed pancreas leaks."},
				"instruction": "Tap the spleen's stalk to clamp it",
				"hint": "The stalk is the bundle of vessels going into the spleen. The pale yellow strip beside it is the pancreas."},
			{"id": "wash", "tool": "suction", "title": "Wash out and look again", "act": "hold", "seconds": 2.5,
				"call": "Warm water in, suction out. Then we look everywhere again. People who fall off scaffolds rarely break one thing.",
				"start": "Keep it on. Look as you go.", "let_go": "Keep going until it runs clear.",
				"hold_label": "Hold the suction", "instruction": "Hold the suction on until it runs clear",
				"hint": "Hold the suction on until the water runs clear."},
			{"id": "close", "tool": "needle_holder", "title": "Close", "act": "stitch",
				"call": "Dry. Close him. Strong stitches; he's twenty-four and he'll cough.",
				"hint": "Across the cut, evenly, end to end. It's a long one."},
		],
		"timeout": [
			{"id": "patient", "label": "Patient", "reads": "Imran Ali, 24", "said": "Patient: Imran Ali, twenty-four.",
				"right": "confirm", "wrong_reads": "Imran Ali, 42", "wrong_said": "Patient: Imran Ali, forty-two.",
				"wrong_note": "The board had him as 42. He's 24. A wrong age at two in the morning means a wrong file was opened."},
			{"id": "procedure", "label": "Operation", "reads": "Open the belly: bleeding spleen", "said": "Operation: open the belly for a bleeding spleen.",
				"right": "confirm", "wrong_reads": "Open the belly: burst appendix", "wrong_said": "Operation: open the belly for a burst appendix.",
				"wrong_note": "The board named the wrong operation and you confirmed it."},
			{"id": "allergy", "label": "Allergies", "reads": "None known", "said": "Allergies: none known.", "right": "allergy",
				"kind": "allergy", "allergic": false, "asked": "allergy_asked"},
		],
		"variants": {
			"spleen": {
				"tear": {"say": "A small tear at the edge. Oozing, not pumping. His pressure's holding at 110.", "right": "save",
					"look": "Spleen: one small tear at the edge. Bleeding: oozing. Pressure: holding, 110."},
				"deep": {"say": "A deep crack, right into the stalk. It bleeds again the moment the pack lifts. Pressure 84, on the second unit.",
					"right": "remove", "look": "Spleen: deep crack into the stalk. Bleeding: again as the pack lifts. Pressure: 84, falling."},
				"shattered": {"say": "In pieces. Pumping from the stalk. Pressure 70, and the blood bank is sending its last two units.",
					"right": "remove", "look": "Spleen: in pieces. Bleeding: pumping. Pressure: 70, falling fast."},
			},
		},
		"decisions": {
			"look": {
				"options": [
					{"id": "save", "text": "Save it: stitch the tear"},
					{"id": "remove", "text": "Take the spleen out"},
					{"id": "wait", "text": "Packs back in. Wait ten minutes"},
				],
				"right_lines": {
					"save": "Agreed. He's twenty-four; he'll want his spleen. I'll stitch it. You keep it still.",
					"remove": "Agreed. That spleen can't hold a stitch, and he can't afford to bleed again. It comes out.",
				},
				"wrong_lines": {
					"tear:remove": [8.0, "Take out a spleen that can be saved? He'd fight infections harder for the rest of his life. Look again."],
					"tear:wait": [4.0, "It's only oozing. Fix it now, while we're in."],
					"deep:save": [14.0, "A crack into the stalk won't hold stitches. He'd bleed again tonight, on the ward, with nobody watching."],
					"deep:wait": [10.0, "Wait for what? His pressure's falling while we watch."],
					"shattered:save": [18.0, "Stitch what? It's in pieces! He's bleeding to death."],
					"shattered:wait": [16.0, "Ten minutes? He hasn't got ten minutes."],
				},
				"notes": {
					"right": "You read the spleen and the monitor together, and made the right call.",
					"wrong": "You misjudged the spleen. A small oozing tear can be saved; a crack into the stalk or pieces, with the pressure falling, can't.",
				},
			},
		},
		"parts": [
			{"id": "gape", "kind": "disc", "at": "wound", "size": Vector2(0.115, 0.052), "colour": Color("#8E2626"), "show": "open&!closing", "angle": true},
			{"id": "gape_deep", "kind": "disc", "at": "wound", "size": Vector2(0.105, 0.045), "colour": Color("#5A1414"), "show": "open&!closing", "angle": true, "lift": 0.013},
		],
		"lines": {
			"bleeding": {"call": "There's more! Pumping from behind the spleen! Clamp it!",
				"start": "There, where it's pumping. Clamp it!", "hit": "Got it. Dry."},
			"pressure": {"line": "Pressure's falling again. {bp}. Heart rate {hr}. He's lost a lot. What do you want?",
				"fixed": "Blood running through the warmer, fast... pressure's coming back. Keep going."},
		},
		"end_lines": {
			"won": "Dry, clean and closed. At two in the morning. Go and tell his wife. You've earned that part.",
			"struggled": "He's alive. It was untidy. We'll talk about it in daylight.",
			"failed": "It's done.",
		},
		"outcome_lines": {
			"won": "Imran stopped bleeding, and he's alive.",
			"struggled": "Alive. It was close.",
			"failed": "Dr. Sethi had to take over.",
		},
	}


# --- Mrs. Kurup's blocked bowel (Day 19) ---------------------------------------
# The doctor's first list as a Surgeon: their own patient, their own team,
# Dr. Iyer assisting and keeping quiet, mostly. The bowel is blocked by scar
# from an operation in this hospital in 2004, and by what was left behind.

static func _obstruction() -> Dictionary:
	return {
		"id": "obstruction",
		"title": "Laparotomy: blocked bowel",
		"patient": "Shanta Kurup",
		"first": "Mrs. Kurup",
		"pronoun": "she",
		"theatre": "Theatre 2",
		"lead": "iyer",
		"tray": ["scalpel", "retractor", "forceps", "scissors", "clamp", "needle_holder", "swab", "suction"],
		"pool": ["bleeding", "pressure"],
		# Nobody careful at the head end and nobody asked about her chest: her
		# asthma and two days of vomiting catch up with her under the gas.
		"unknown_brings": {"chest_safe": "pressure"},
		"complication_after": "free",
		"extreme_after": "retract",
		"antibiotic": "co-amoxiclav",
		"guide": [Vector2(7.4, 7.6), Vector2(16.6, 7.6), Vector2(0.0, 0.1)],
		"wound_centre": Vector2(12.0, 7.6),
		# Framed up and left of the wound, so the loops clear the panels.
		"view_centre": Vector2(11.1, 7.0),
		"count_line": "Count before closing. Swabs: all ours, out and counted. Plus one from 2004, in a pot, labelled.",
		"steps": [
			{"id": "incision", "tool": "scalpel", "title": "Open the belly", "act": "trace", "swab": true,
				"call": "Your list, your patient, your cut. I'm only holding things today. Down the middle, beside her old scar.",
				"instruction": "Trace the dotted line in one stroke, end to end",
				"hint": "Scalpel, then the line down the middle in one stroke. Old scars hide stuck bowel, so go steady."},
			{"id": "retract", "tool": "retractor", "title": "Hold it open", "act": "hold", "seconds": 2.0, "swab": true,
				"call": "Open it up. Gently; the bowel's swollen and thin, and it's stuck to everything.",
				"start": "Steady. There's the bowel.", "let_go": "Keep it open. We can't see where it's stuck.",
				"hold_label": "Hold it open", "instruction": "Press and hold to keep it open",
				"hint": "Hold the edges apart until it's done."},
			{"id": "run", "tool": "forceps", "title": "Find where it's blocked", "act": "tap", "target": "transition",
				"call": "Run the bowel. Follow the fat loops down until they go flat. Where fat meets flat, that's where it's stuck.",
				"hit": "There. Fat above, flat below. And something hard in the middle of it.",
				"miss": "Where the fat loops turn flat, {called}. That's the blockage.",
				"traps": {"loop_fat": 8.0, "colon": 5.0},
				"trap_lines": {
					"loop_fat": "Careful! That loop's stretched thin as a balloon. Grab it and it splits. Follow it down, don't squeeze it.",
					"colon": "That's the large bowel, and it's empty. The block is before it. Follow the fat loops.",
				},
				"trap_notes": {"loop_fat": "You grabbed a swollen loop of bowel. Stretched bowel tears; you follow it, you don't squeeze it."},
				"instruction": "Tap where the fat loops turn flat",
				"hint": "Blocked bowel is fat before the block and flat after it. Find the place where one turns into the other."},
			{"id": "look", "tool": "", "title": "What's blocking it?", "act": "decide", "variant": "swab",
				"call": "Scar, wrapped round something. Cotton threads. A swab. An old one.",
				"instruction": "Read what you've found. Then decide",
				"hint": "Pink and whole: peel it. Thin but whole: peel and stitch. Worn through: cut that piece out."},
			{"id": "free", "tool": "scissors", "title": "Cut the band", "act": "tap", "target": "band",
				"call": "Cut the band of scar that's strangling the loop. Close to the swab, away from the bowel wall.",
				"call_after": {
					"peel": "Cut the band of scar that's holding it. Close to the swab, away from the bowel wall.",
					"repair": "Cut the band first, so the loop comes free. Then peel, then stitch. Away from the thin patch.",
					"resect": "Cut the band so the loop comes up, swab and all. Then we take that piece out and join the ends.",
				},
				"hit": "Band's cut. Look: the loop's filling, pinking up. It can breathe again.",
				"miss": "On the band, {called}. The white strip of scar across the loop.",
				"traps": {"bowel_wall": 14.0},
				"trap_lines": {"bowel_wall": "Not the bowel! That's the wall, not the band. A hole there spills into her belly."},
				"trap_notes": {"bowel_wall": "You cut into the bowel wall instead of the scar band. A hole in the bowel leaks into the belly."},
				"instruction": "Tap the band of scar to cut it",
				"hint": "The band is the tight white strip across the loop. The bowel wall is pink and soft beside it."},
			{"id": "remove", "tool": "forceps", "title": "Ease it out", "act": "hold", "seconds": 2.5,
				"call": "Now ease it out. Slowly. It's been in there twenty-two years; it can take ten more seconds.",
				"call_after": {
					"peel": "Now ease it off. Slowly. It's been in there twenty-two years; it can take ten more seconds.",
					"repair": "Peel it off, slowly, then I'll hold while you stitch over the thin patch.",
					"resect": "Lift the piece out, swab and all. Slowly. Then we join the ends.",
				},
				"start": "Slowly. It's coming.", "let_go": "Don't stop halfway. Keep a steady pull.",
				"hold_label": "Hold to ease it out", "instruction": "Press and hold to ease it out",
				"hint": "Slow, steady, and don't let go until it's free."},
			{"id": "wash", "tool": "suction", "title": "Wash out", "act": "hold", "seconds": 2.5,
				"call": "Warm water in, suction out. Then run the whole bowel again, end to end. Twice, today.",
				"start": "Keep going. Look as you go.", "let_go": "Keep going until it runs clear.",
				"hold_label": "Hold the suction", "instruction": "Hold the suction on until it runs clear",
				"hint": "Hold the suction on until the water runs clear."},
			{"id": "close", "tool": "needle_holder", "title": "Close", "act": "stitch",
				"call": "Close her. And then, Doctor, we need to talk about whose name is on her 2004 notes.",
				"hint": "Across the cut, evenly, end to end."},
		],
		"timeout": [
			{"id": "patient", "label": "Patient", "reads": "Shanta Kurup, 64", "said": "Patient: Shanta Kurup, sixty-four.",
				"right": "confirm", "wrong_reads": "Shanta Kurup, 46", "wrong_said": "Patient: Shanta Kurup, forty-six.",
				"wrong_note": "The board had her as 46. She's 64. A wrong age means somebody opened the wrong file."},
			{"id": "procedure", "label": "Operation", "reads": "Open the belly: blocked bowel", "said": "Operation: open the belly for a blocked bowel.",
				"right": "confirm", "wrong_reads": "Keyhole: gallbladder", "wrong_said": "Operation: keyhole gallbladder.",
				"wrong_note": "The board named her old operation, not today's, and you confirmed it. Her gallbladder came out in 2004."},
			{"id": "chest", "label": "Chest", "reads": "No problems", "said": "Chest: no problems.", "right": "known",
				"kind": "known", "known": "lungs_known",
				"stop_known": "Asthma, two inhalers? Then I go gently, her inhaler goes down the tube, and I keep her well filled. Thank you.",
				"unsure": "Not sure? Then I'll listen to her chest myself before she sleeps... There. A wheeze. Inhaler first.",
				"unsure_known": "You asked her: asthma, two inhalers. Say so! Inhaler first, then sleep.",
				"confirm": "Clear chest. Good.",
				"note_confirm_known": "She told you about her asthma, and you confirmed 'no problems'. The anaesthetist found out when she wheezed.",
				"note_confirm": "Nobody asked about her chest, and the board said 'no problems'. She has asthma and two inhalers.",
				"note_known": "You knew about her asthma and told the anaesthetist. Her chest was ready before she slept."},
			{"id": "allergy", "label": "Allergies", "reads": "None known", "said": "Allergies: none known.", "right": "allergy",
				"kind": "allergy", "allergic": false, "asked": "allergy_asked"},
		],
		"variants": {
			"swab": {
				"loose": {"say": "It sits on the bowel. The bowel under it is pink and whole.", "right": "peel",
					"look": "The swab: wrapped in scar, sitting on the bowel. The bowel under it: pink, shiny, whole."},
				"stuck": {"say": "It's stuck to the wall. The wall's paper-thin there, but whole.", "right": "repair",
					"look": "The swab: stuck to the bowel wall. The wall under it: thin as paper, but whole. No leak."},
				"eroded": {"say": "It's worn right through. Cotton inside the bowel, and the loop's grey.", "right": "resect",
					"look": "The swab: worn through the wall, cotton inside the bowel. The loop round it: grey, soft, leaking."},
			},
		},
		"decisions": {
			"look": {
				"options": [
					{"id": "peel", "text": "Peel it off and let the bowel go"},
					{"id": "repair", "text": "Peel it, then stitch over the thin patch"},
					{"id": "resect", "text": "Cut out that piece of bowel and join the ends"},
				],
				"right_lines": {
					"peel": "Agreed. Pink, shiny, whole. Peel it and the bowel will forgive us.",
					"repair": "Agreed. Peel it, and a row of stitches over the thin patch so it can't give way next week.",
					"resect": "Agreed. That piece can't be saved. Out it comes, and we join healthy bowel to healthy bowel.",
				},
				"wrong_lines": {
					"loose:repair": [3.0, "Stitch what? The wall's whole and healthy. Extra stitches are extra holes."],
					"loose:resect": [12.0, "Cut out healthy bowel? It's pink and whole! Look before you cut."],
					"stuck:peel": [10.0, "And leave a paper-thin patch? It'll split when she eats her first meal. Stitch over it."],
					"stuck:resect": [7.0, "Thin isn't dead. Peel it and protect the patch; she keeps her bowel."],
					"eroded:peel": [18.0, "Peel it off a hole? It's worn through! She'd be leaking into her belly by tonight."],
					"eroded:repair": [12.0, "Stitch grey, soft bowel? Stitches won't hold in that. That piece has to come out."],
				},
				"notes": {
					"right": "You read what the old swab had done to the bowel, and made the right call.",
					"wrong": "You misjudged the bowel under the swab. Whole and pink: peel. Thin but whole: peel and stitch. Worn through: cut it out.",
				},
			},
		},
		"parts": [
			{"id": "gape", "kind": "disc", "at": "wound", "size": Vector2(0.105, 0.05), "colour": Color("#8E2626"), "show": "open&!closing", "angle": true},
			{"id": "gape_deep", "kind": "disc", "at": "wound", "size": Vector2(0.095, 0.043), "colour": Color("#5A1414"), "show": "open&!closing", "angle": true, "lift": 0.013},
		],
		"lines": {
			"bleeding": {"call": "Bleeding from the scar tissue! Find the vessel and clamp it!",
				"start": "There, where it's pumping. Clamp it!", "hit": "Got it. Dry."},
			"pressure": {"line": "Her pressure's falling. {bp}. And she's wheezing: the gas has tightened her chest. What do you want?",
				"options": [
					{"id": "fluids", "text": "Her inhaler down the tube, and fluids"},
					{"id": "sedate", "text": "Deeper gas, to settle her"},
					{"id": "carry_on", "text": "Carry on, it'll settle"},
				],
				"wrong": {"sedate": [14.0, "Deeper gas drops her pressure further! Open her airways and fill her up."]},
				"bot_wrong": ["carry_on", "sedate"],
				"fixed": "Inhaler in, fluids running... the wheeze is easing, pressure's back. Asthma and two days of vomiting. Good call."},
		},
		"end_lines": {
			"won": "Clean, dry, and the bowel's moving again. Your first list, Surgeon. Well done.",
			"struggled": "Done. Harder than it had to be. She'll heal. So will you.",
			"failed": "It's done.",
		},
		"outcome_lines": {
			"won": "Mrs. Kurup's bowel is free, and the 2004 swab is in a pot.",
			"struggled": "Free, the hard way.",
			"failed": "Dr. Iyer had to take over.",
		},
	}


# --- Mrs. Sinha's bile leak (Day 25) -------------------------------------------

static func _bile_leak() -> Dictionary:
	return {
		"id": "bile_leak",
		"title": "Keyhole look: bile leak",
		"patient": "Rekha Sinha",
		"first": "Mrs. Sinha",
		"pronoun": "she",
		"theatre": "Theatre 2",
		"lead": "iyer",
		"keyhole": true,
		"opens": "fill",
		"tray": ["port", "camera", "forceps", "clip", "suction", "scissors", "hook", "needle_holder"],
		"pool": ["bleeding", "pressure"],
		"complication_after": "wash",
		"extreme_after": "find",
		"base_swabs": 0,
		"antibiotic": "co-amoxiclav",
		"count_line": "Count before closing. Ports: three in, three out. Clips: all accounted for, one more than Saturday.",
		"guide": [Vector2(11.9, 11.2), Vector2(13.3, 11.2), Vector2(0.0, 0.25)],
		"wound_centre": Vector2(12.6, 8.8),
		"view_centre": Vector2(12.6, 8.8),
		"fixed_targets": {"port1": Vector2(12.6, 11.2), "port2": Vector2(9.4, 6.6), "port3": Vector2(16.0, 7.0)},
		"steps": [
			{"id": "ports", "tool": "port", "title": "Back in through the old holes", "act": "tap", "sequence": ["port1", "port2", "port3"],
				"call": "Keyhole again, through Saturday's three holes. They're barely healed; go gently. Your lead.",
				"hits": ["Navel port in.", "Second port.", "Third port. Ready for the gas."],
				"miss": "On the old scars, {called}. Same three holes.",
				"instruction": "Tap the three old scars to put the ports back in",
				"hint": "The ports go back through the three little scars from her first operation, one at each purple mark."},
			{"id": "fill", "tool": "camera", "title": "Fill and look", "act": "fill",
				"call": "Gas in, camera in. Twelve to fifteen. Her belly's tight already; don't overdo it.",
				"start": "Gas flowing. Watch the gauge.",
				"low": "Not enough room. Fill it more.",
				"over": "Too much! Her pressure won't like that.",
				"good": "Fourteen. Camera in... Oh. That's a lot of bile.",
				"hold_label": "Hold to fill",
				"instruction": "Hold to fill with gas. Let go between 12 and 15",
				"hint": "Hold, and watch the gauge on the button. Let go as soon as it's in the green, 12 to 15."},
			{"id": "wash", "tool": "suction", "title": "Wash it out", "act": "hold", "seconds": 2.5,
				"call": "Green-brown, everywhere. A litre at least. Warm water in, suction out, until we can see.",
				"start": "Keep going. It's clearing.", "let_go": "Keep the suction on. It's filling up again.",
				"hold_label": "Hold the suction", "instruction": "Hold the suction on until it runs clear",
				"hint": "Hold the suction on until the bile is gone and you can see what's underneath."},
			{"id": "find", "tool": "forceps", "title": "Find the leak", "act": "tap", "target": "source",
				"call": "Clear. Now watch. Where does fresh bile come from? Wait for the trickle.",
				"hit": "There. A fresh green trickle, every few seconds.",
				"miss": "Watch for the trickle, {called}. Where does new bile come from?",
				"traps": {"duodenum": 6.0, "liver": 3.0},
				"trap_lines": {
					"duodenum": "That's the bowel! Grab it and it tears. The leak is higher up, where the gallbladder was.",
					"liver": "That's liver. It bleeds if you poke it. Watch for the green trickle.",
				},
				"trap_notes": {"duodenum": "You grabbed the duodenum while looking for the leak. Bowel tears; you watch, then touch."},
				"instruction": "Tap where the fresh bile trickles from",
				"hint": "Wait and watch. New bile shows up as a fresh green trickle. Tap where it starts."},
			{"id": "look", "tool": "", "title": "Where is it leaking?", "act": "decide", "variant": "leak",
				"call": "Look at it properly before you touch anything.",
				"instruction": "Read where the bile comes from. Then decide",
				"hint": "A slipped clip: clip the stump again. A tiny duct in the liver bed: clip that. A hole in the main duct: don't touch it. Drain it and call the liver team."},
			{"id": "fix", "tool": "clip", "title": "Stop the leak", "act": "tap", "target": "fix",
				"tool_after": {"drain": "forceps"},
				"call": "Close it off.",
				"call_after": {
					"reclip": "A new clip on the stump, below the one that slipped. Two this time. Dr. Sethi's notes said two last time.",
					"clip_bed": "Clip that little duct where it trickles out of the liver bed. Just that one.",
					"drain": "Forceps, and the drain. Lay it beside the duct, not on it. Nothing touches that duct but the liver team.",
				},
				"hit": "Clipped. Watch... dry. No more trickle.",
				"hit_after": {
					"drain": "Drain's in, beside it. The bile has a way out, and the liver team has a stent ready for the morning.",
				},
				"miss": "On the leak, {called}. Where the trickle was.",
				"traps": {"cbd": 25.0},
				"trap_lines": {"cbd": "STOP! That's the main bile duct! Nothing goes on that duct. Nothing."},
				"trap_notes": {"cbd": "You went for the main bile duct. Clip or grab that and her liver can't drain."},
				"instruction": "Tap the leak to close it off",
				"instruction_after": {"drain": "Tap beside the duct to lay the drain"},
				"hint": "On the leak itself. Keep clear of the thick main duct that runs past."},
			{"id": "close", "tool": "needle_holder", "title": "Close the navel port", "act": "stitch",
				"call": "Gas out. Close the navel port. And then, Doctor, someone needs to tell her why we were in there twice.",
				"hint": "A few stitches across the little cut at the navel."},
		],
		"timeout": [
			{"id": "patient", "label": "Patient", "reads": "Rekha Sinha, 52", "said": "Patient: Rekha Sinha, fifty-two.",
				"right": "confirm", "wrong_reads": "Rekha Sinha, 25", "wrong_said": "Patient: Rekha Sinha, twenty-five.",
				"wrong_note": "The board had her as 25. She's 52. Somebody copied it backwards."},
			{"id": "procedure", "label": "Operation", "reads": "Keyhole look: bile leak", "said": "Operation: keyhole look for a bile leak.",
				"right": "confirm", "wrong_reads": "Keyhole gallbladder removal", "wrong_said": "Operation: keyhole gallbladder removal.",
				"wrong_note": "The board named Saturday's operation. Her gallbladder is already out; that's why she's back."},
			{"id": "allergy", "label": "Allergies", "reads": "None known", "said": "Allergies: none known.", "right": "allergy",
				"kind": "allergy", "allergic": true, "known": "allergy_known"},
		],
		"variants": {
			"leak": {
				"stump": {"say": "The stump of the gallbladder's duct. One clip on it. And another clip lying loose beside it.", "right": "reclip",
					"look": "The duct's stump: one clip where there should be two, a second clip lying loose. Bile beads at the end."},
				"bed": {"say": "Not the stump. Both clips are on. It's coming out of the liver itself, where the gallbladder sat.", "right": "clip_bed",
					"look": "The stump: two clips, dry. The liver bed: a duct the size of a thread, weeping bile."},
				"duct": {"say": "Both clips on, bed dry. It's coming from the side of the main duct. A burn mark, and a hole.", "right": "drain",
					"look": "The stump: dry. The liver bed: dry. The main bile duct: a scorch mark on its side, and a small hole."},
			},
		},
		"decisions": {
			"look": {
				"options": [
					{"id": "reclip", "text": "Clip the stump again"},
					{"id": "clip_bed", "text": "Clip the little duct in the liver bed"},
					{"id": "drain", "text": "Don't touch it: drain it, call the liver team"},
				],
				"right_lines": {
					"reclip": "Agreed. One clip slipped, so two go on. Below it, on healthy duct.",
					"clip_bed": "Agreed. A little duct straight out of the liver. One in a hundred people have one. Clip it.",
					"drain": "Agreed. A hole in the main duct is a job for the liver team and a stent. We drain it and keep our hands off.",
				},
				"wrong_lines": {
					"stump:clip_bed": [6.0, "The bed's dry. Look where the bile beads: the end of the stump. And the loose clip."],
					"stump:drain": [5.0, "A drain and a referral for a slipped clip? Clip it. It's two seconds."],
					"bed:reclip": [5.0, "The stump has two clips and it's dry. Look where it weeps: the liver bed."],
					"bed:drain": [4.0, "It's a little duct in the bed. Clip it and she goes home Sunday."],
					"duct:reclip": [16.0, "The stump's dry! Clip near that main duct and you'll close it. Look at the burn."],
					"duct:clip_bed": [16.0, "That's not the bed. That's the main duct. A clip on it and her liver can't drain."],
				},
				"notes": {
					"right": "You found where the bile came from and chose the right fix.",
					"wrong": "You misread the leak. A slipped clip: clip again. A duct in the liver bed: clip it. A hole in the main duct: drain it, and the liver team stents it.",
				},
			},
		},
		"lines": {
			"bleeding": {"call": "Bleeding from the liver bed! Find it and clip it!", "tool": "clip",
				"start": "There, where it's welling up. Clip it!", "hit": "Clipped. Dry again."},
			"pressure": {"line": "Her pressure's dropping. {bp}. Three days of bile in her belly: she's septic. What do you want?",
				"options": [
					{"id": "fluids", "text": "Fluids fast, and the antibiotic now"},
					{"id": "deeper", "text": "Deeper gas, she's light"},
					{"id": "carry_on", "text": "Carry on, it'll settle"},
				],
				"fixed": "Fluids in, antibiotic running... pressure's lifting. Bile makes people very sick, very quietly."},
		},
		"end_lines": {
			"won": "Washed out, ports glued. She'll be sitting up tonight and complaining by Sunday.",
			"struggled": "Done. Harder than it should have been. She'll mend.",
			"failed": "It's done.",
		},
		"outcome_lines": {
			"won": "Mrs. Sinha's leak is stopped.",
			"struggled": "Stopped, the hard way.",
			"failed": "Dr. Iyer had to take over.",
		},
	}

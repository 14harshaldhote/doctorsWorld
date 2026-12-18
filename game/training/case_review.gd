class_name CaseReview
extends RefCounted
## The week's worst case, back as a drill with Dr. Iyer (Drills.planned): a
## patient from the last seven days whose plan was wrong, on a card as they
## came in, with what was chosen and what happened. Three questions, the way
## a death review asks them: what was it, which test would have said so,
## and what should have been done. Every answer and every reason comes from
## the condition itself (story/conditions.json), so nothing is made up.
## What Dr. Iyer says is under "case_review" in story/crisis_lines.json.

const ID := "case_review"
## Illnesses easily taken for each other, for the review's first
## question (only the ones that fit the patient's age and sex are asked).
const LOOK_ALIKES := {
	"appendicitis": ["renal_colic", "cholecystitis", "ectopic", "pyelonephritis", "gastro", "testicular_torsion"],
	"dengue": ["malaria", "typhoid", "chikungunya", "leptospirosis", "scrub_typhus"],
	"renal_colic": ["appendicitis", "pyelonephritis", "cholecystitis", "ectopic", "urinary_retention"],
	"asthma": ["copd", "anaphylaxis", "pneumonia", "heart_failure", "panic_attack", "pneumothorax"],
	"heart_attack": ["chest_wall", "panic_attack", "pneumothorax", "perforated_ulcer", "pancreatitis", "heart_failure"],
	"dka": ["gastro", "pancreatitis", "hypoglycaemia", "cholera", "pneumonia"],
	"gastro": ["cholera", "dka", "appendicitis", "hepatitis", "typhoid"],
	"viper_bite": ["krait_bite", "scorpion_sting", "dog_bite", "dvt"],
	"wrist_fracture": ["shoulder_dislocation", "hip_fracture", "dog_bite"],
	"malaria": ["dengue", "typhoid", "leptospirosis", "scrub_typhus", "chikungunya", "meningitis"],
	"brain_bleed": ["stroke", "meningitis", "head_injury", "hypoglycaemia"],
	"ectopic": ["appendicitis", "renal_colic", "pyelonephritis", "cholecystitis", "urinary_retention"],
	"pneumonia": ["tb", "heart_failure", "copd", "asthma", "pneumothorax"],
	"chest_wall": ["heart_attack", "pneumothorax", "panic_attack", "pneumonia"],
	"typhoid": ["malaria", "dengue", "hepatitis", "scrub_typhus", "leptospirosis"],
	"leptospirosis": ["dengue", "malaria", "hepatitis", "typhoid", "scrub_typhus"],
	"scrub_typhus": ["typhoid", "dengue", "leptospirosis", "malaria", "chikungunya"],
	"tb": ["pneumonia", "copd", "heart_failure", "asthma"],
	"chikungunya": ["dengue", "malaria", "scrub_typhus", "typhoid"],
	"meningitis": ["brain_bleed", "malaria", "febrile_seizure", "stroke", "heat_stroke"],
	"pyelonephritis": ["renal_colic", "appendicitis", "typhoid", "urinary_retention", "malaria"],
	"cholera": ["gastro", "child_diarrhoea", "dka", "hepatitis"],
	"hepatitis": ["leptospirosis", "cholecystitis", "malaria", "typhoid"],
	"febrile_seizure": ["meningitis", "hypoglycaemia", "croup", "head_injury"],
	"croup": ["asthma", "febrile_seizure", "anaphylaxis", "swallowed_coin", "pneumonia"],
	"child_diarrhoea": ["cholera", "gastro", "febrile_seizure"],
	"diabetic_foot": ["dvt", "burns", "dog_bite", "sickle_crisis"],
	"cholecystitis": ["pancreatitis", "hepatitis", "appendicitis", "perforated_ulcer", "heart_attack"],
	"pancreatitis": ["perforated_ulcer", "cholecystitis", "heart_attack", "bowel_obstruction"],
	"perforated_ulcer": ["pancreatitis", "cholecystitis", "bowel_obstruction", "appendicitis", "heart_attack"],
	"bowel_obstruction": ["strangulated_hernia", "perforated_ulcer", "pancreatitis", "gastro"],
	"strangulated_hernia": ["bowel_obstruction", "testicular_torsion", "appendicitis", "renal_colic"],
	"testicular_torsion": ["strangulated_hernia", "renal_colic", "appendicitis", "pyelonephritis"],
	"variceal_bleed": ["perforated_ulcer", "hepatitis", "nosebleed", "pancreatitis"],
	"hip_fracture": ["shoulder_dislocation", "wrist_fracture", "stroke", "dvt"],
	"shoulder_dislocation": ["wrist_fracture", "hip_fracture", "chest_wall"],
	"head_injury": ["brain_bleed", "stroke", "hypoglycaemia", "meningitis"],
	"burns": ["heat_stroke", "anaphylaxis", "diabetic_foot"],
	"dog_bite": ["viper_bite", "scorpion_sting", "krait_bite"],
	"scorpion_sting": ["viper_bite", "krait_bite", "heart_attack", "anaphylaxis"],
	"krait_bite": ["viper_bite", "stroke", "organophosphate", "scorpion_sting"],
	"pneumothorax": ["asthma", "heart_attack", "chest_wall", "pneumonia"],
	"stroke": ["brain_bleed", "hypoglycaemia", "head_injury", "meningitis"],
	"hypoglycaemia": ["stroke", "panic_attack", "dka", "heat_stroke", "head_injury"],
	"hyperkalaemia": ["heart_attack", "dka", "heart_failure", "organophosphate"],
	"heart_failure": ["pneumonia", "copd", "heart_attack", "asthma"],
	"copd": ["asthma", "heart_failure", "pneumonia", "tb"],
	"anaphylaxis": ["asthma", "panic_attack", "scorpion_sting", "croup"],
	"organophosphate": ["krait_bite", "heat_stroke", "hypoglycaemia", "gastro"],
	"heat_stroke": ["meningitis", "malaria", "hypoglycaemia", "organophosphate"],
	"eclampsia": ["stroke", "hypoglycaemia", "meningitis", "brain_bleed"],
	"panic_attack": ["heart_attack", "asthma", "hypoglycaemia", "anaphylaxis"],
	"sickle_crisis": ["malaria", "appendicitis", "dvt", "hip_fracture"],
	"nosebleed": ["variceal_bleed", "head_injury", "dengue"],
	"swallowed_coin": ["croup", "asthma", "bowel_obstruction"],
	"dvt": ["diabetic_foot", "hip_fracture", "viper_bite", "sickle_crisis"],
	"urinary_retention": ["renal_colic", "pyelonephritis", "strangulated_hernia", "bowel_obstruction"],
}
## What happened after the wrong plan, as the card says it.
const WHAT_HAPPENED := {
	"died": "{called} died.",
	"harmed": "Your plan hurt {them}.",
	"back": "{they_cap} came back, worse.",
	"worse": "{they_cap} got worse on your plan.",
	"fine": "{they_cap} got better anyway. Luck, not medicine.",
}


## The review as Crises builds a crisis: a title, the card and the steps.
## The case is a record from the career (profile.patients).
static func build(dice: SeededRandom, context: Dictionary) -> Dictionary:
	var entry: Dictionary = context.get("case", {})
	var condition := Conditions.get_condition(str(entry.get("condition", "")))
	if condition.is_empty():
		return {}
	var person := {"first": entry.get("first", ""), "last": entry.get("last", ""), "sex": entry.get("sex", "m")}
	var age := int(entry.get("age", 40))
	var called := NameMaker.called(person, age)
	var plans: Array = condition.get("plans", [])
	var chosen := int(entry.get("plan", -1))
	var facts: Array[String] = []
	facts.append("Came in: %s." % str(condition.get("board", "")))
	facts.append("Exam: %s" % str(condition.get("exam", "")))
	if chosen >= 0 and chosen < plans.size():
		facts.append("You chose: %s." % str((plans[chosen] as Dictionary).get("text", "")))
	facts.append(outcome_text(entry))
	var steps: Array[Dictionary] = []
	steps.append(_what_step(dice, str(entry.get("condition", "")), condition, age, str(entry.get("sex", "m"))))
	var test := _test_step(dice, condition, str(entry.get("sex", "m")))
	if not test.is_empty():
		steps.append(test)
	steps.append(_plan_step(dice, condition, plans))
	return {"title": "Case review", "spot": "Skills lab", "card": "%s, %d · Day %d" % [called, age, int(entry.get("day", 0))],
		"facts": facts, "steps": steps, "actor": "iyer"}


## What happened to the patient, on the card.
static func outcome_text(entry: Dictionary) -> String:
	var person := {"first": entry.get("first", ""), "last": entry.get("last", ""), "sex": entry.get("sex", "m")}
	var she := str(entry.get("sex", "m")) == "f"
	var text := str(WHAT_HAPPENED.get(str(entry.get("outcome", "")), ""))
	return text.format({"called": NameMaker.called(person, int(entry.get("age", 40))), "them": "her" if she else "him",
		"they_cap": "She" if she else "He"})


## What it was: the illness's name among three others that could pass for
## it, for someone this age and sex. The closest look-alikes come first:
## ones described in the same words (the complaint, the exam, what the
## patient says), then ones that send the same tests back abnormal, come in
## as urgently, and go to the same place after.
static func _what_step(dice: SeededRandom, id: String, condition: Dictionary, age: int, sex: String) -> Dictionary:
	var own_tests: Array = (condition.get("results", {}) as Dictionary).keys()
	var own_words := _words(condition)
	var name := str(condition.get("name", id))
	var scored: Array = []
	for other_id: String in Conditions.ids():
		var other := Conditions.get_condition(other_id)
		if other_id == id or str(other.get("name", other_id)) == name or not _fits(other_id, age, sex):
			continue
		var score := 0
		for word: String in _words(other):
			score += 3 if own_words.has(word) else 0
		for test: Variant in (other.get("results", {}) as Dictionary).keys():
			score += 2 if test in own_tests else 0
		score += 1 if str(other.get("triage", "")) == str(condition.get("triage", "")) else 0
		score += 1 if str(other.get("go", "")) == str(condition.get("go", "")) else 0
		scored.append([score, other_id])
	scored.sort_custom(func(a: Array, b: Array) -> bool:
		return int(a[0]) > int(b[0]) or (int(a[0]) == int(b[0]) and str(a[1]) < str(b[1])))
	# The known look-alikes first, then the closest by their words.
	var alike: Array = []
	for other_id: String in LOOK_ALIKES.get(id, []):
		if _fits(other_id, age, sex):
			alike.append([0, other_id])
	var close := dice.shuffled(alike)
	close.append_array(dice.shuffled(scored.slice(0, 5)))
	var options := [Crises._opt("it", name)]
	var names_used := {name: true}
	for pair: Variant in close:
		var other_id := str((pair as Array)[1])
		var other_name := str(Conditions.get_condition(other_id).get("name", other_id))
		if options.size() >= 4 or names_used.has(other_name):
			continue
		names_used[other_name] = true
		options.append(Crises._opt(other_id, other_name))
	return Crises._one(dice, "what", "Looking back, what was it?", options, "it",
		{"why": "The answer: %s." % name, "good": "%s. The card had it all along." % name})


## True when an illness could pass for this patient's: the same sex where
## it matters, and a child's illness only for a child (and the other way).
static func _fits(id: String, age: int, sex: String) -> bool:
	var other := Conditions.get_condition(id)
	if other.is_empty() or Conditions.weight(id) <= 0:
		return false
	var only := str(other.get("sex", ""))
	if not only.is_empty() and only != sex:
		return false
	var ages: Array = other.get("age", [0, 120])
	if age >= 16 and int(ages[1]) < 12:
		return false
	return not (age < 12 and int(ages[0]) >= 16)


## Words that don't tell one illness from another.
const PLAIN_WORDS := ["with", "that", "this", "there", "they", "them", "their", "have", "from", "since", "when", "what",
	"been", "into", "just", "very", "were", "will", "your", "about", "after", "before", "then", "than", "some", "much",
	"more", "still", "only", "also", "every", "where", "which", "while", "would", "could", "nothing", "anything",
	"something", "doctor", "today", "yesterday", "night", "morning", "evening", "days", "hours", "week", "said", "says",
	"keep", "kept", "know", "think", "feel", "felt", "like", "went", "come", "came", "good", "back", "worse", "better"]


## The telling words in how an illness comes in, on the exam and in what
## the patient says.
static func _words(condition: Dictionary) -> Dictionary:
	var text := str(condition.get("board", "")) + " " + str(condition.get("exam", ""))
	for answer: Variant in (condition.get("answers", {}) as Dictionary).values():
		text += " " + str(answer)
	var found := {}
	var cleaned := ""
	for letter in text.to_lower():
		cleaned += letter if (letter >= "a" and letter <= "z") else " "
	for word in cleaned.split(" ", false):
		if word.length() >= 4 and word not in PLAIN_WORDS:
			found[word] = true
	return found


## Which test would have shown it: one that comes back abnormal for this
## illness, among three that come back normal. {} if no test shows it.
static func _test_step(dice: SeededRandom, condition: Dictionary, sex: String) -> Dictionary:
	var results: Dictionary = condition.get("results", {})
	var showing: Array[String] = []
	var normal: Array[String] = []
	for test: String in Conditions.ORDER:
		if results.has(test):
			showing.append(test)
		elif test not in (condition.get("key", []) as Array):
			normal.append(test)
	if showing.is_empty() or normal.size() < 3:
		return {}
	var right := str(dice.pick(showing))
	var options := [Crises._opt(right, str(Conditions.TESTS[right]["name"]))]
	var explain := {}
	for test: Variant in dice.shuffled(normal).slice(0, 3):
		options.append(Crises._opt(str(test), str(Conditions.TESTS[test]["name"])))
		explain[str(test)] = "%s would have come back normal." % str(Conditions.TESTS[test]["name"])
	var shown := "%s: %s" % [str(Conditions.TESTS[right]["name"]), Conditions.result(condition, right, sex)]
	return Crises._one(dice, "test", "Which test would have told you?", options, right,
		{"why": shown, "good": shown, "explain": explain})


## What should have been done: the condition's four plans, the right one
## with its reason, each wrong one with what it does.
static func _plan_step(dice: SeededRandom, condition: Dictionary, plans: Array) -> Dictionary:
	var options := []
	var answer := ""
	var explain := {}
	var why := ""
	for index in plans.size():
		var plan: Dictionary = plans[index]
		var option_id := "p%d" % index
		options.append(Crises._opt(option_id, str(plan.get("text", ""))))
		if bool(plan.get("right", false)):
			answer = option_id
			why = str(plan.get("why", ""))
		else:
			explain[option_id] = str(plan.get("why", ""))
	return Crises._one(dice, "plan", "And the plan it needed?", options, answer,
		{"why": why, "good": why, "explain": explain})


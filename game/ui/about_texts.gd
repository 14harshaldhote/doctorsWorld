class_name AboutTexts
extends RefCounted
## The words behind Settings > About: the safety page (playing in your own
## room, breaks, and who to ring), the privacy policy, and the
## acknowledgements (thanks, the free software the game is made with, and
## every licence that comes with it). The privacy policy is also in
## docs/PRIVACY.md, word for word, for the App Store; a test keeps the two
## the same.

const SAFETY_TITLE := "Safety"
## [heading, [paragraphs]]
const SAFETY := [
	["The hospital in your own room", [
		"With the camera on you can walk round an operation in your own room, or round Ward 4 on your own table. " \
			+ "The patients are made up. Your furniture isn't.",
		"Clear two steps of floor each way: wires, toys, bags, pets and small cousins. Stay away from stairs, " \
			+ "balconies, windows, kitchens, water and roads. Put the lights on, and don't do it in socks on tiles.",
		"Walk slowly and forwards, and look where you're going. Nothing in the theatre needs you to hurry: the " \
			+ "clocks wait while you walk. The game shows you more of your real room the faster you move, and stops if " \
			+ "you go too fast, backwards, too far, too close to something, or towards a step down.",
		"It notices most furniture, people, cats and dogs. It misses glass, wires, water, plain white walls and " \
			+ "anything you haven't pointed it at. Those are still your job, and so is your little brother.",
		"Scalpels, scissors and needles go down when a real person is in the picture. They're for the patient, who " \
			+ "is made up. Your friends aren't.",
		"If you're under 13, have a grown-up in the room. If walking about isn't for you, or there's no space, stay " \
			+ "seated: tap a sign and the theatre comes to you. It's the same operation, for the same marks."]],
	["Outdoors", [
		"Tell the game you're outside, so it can be stricter. Pick flat, hard ground in the shade: paving or " \
			+ "concrete, not a lawn. Keep well away from roads, water, open drains, steps and terrace edges.",
		"Don't play alone in the dark, and don't hold a phone up at strangers. Take somebody along who isn't looking " \
			+ "at a screen. The game never sends you anywhere: everything is within three steps of the bed."]],
	["Eyes, arms and breaks", [
		"The theatre asks you to rest after a quarter of an hour on your feet, or ten minutes outdoors. Sit down when it does, or before. If " \
			+ "you feel sick, dizzy or tired, stop, and come back tomorrow. The hospital will still be short-staffed.",
		"The phone can get warm with the camera on. If it does, give it a rest too.",
		"Settings has Reduce motion, for anyone who feels ill when the picture moves, and bigger text for tired eyes. " \
			+ "Nothing big in the game flashes more than three times a second.",
		"Don't play while you're driving, riding or crossing a road. We've seen how that shift starts."]],
	["It's a game, not medical training", [
		"The illnesses and operations are simplified, and some of it is only there because it's funny. Never treat a " \
			+ "real person with something you learned here. In a real emergency, ring your local number. In India " \
			+ "it's 112."]],
	["If any of this is real for you", [
		"Some of the people in this story get hurt: by illness, by other people, and once or twice by themselves. If " \
			+ "that's close to something in your own life, you can skip any conversation with Skip, and you can put the " \
			+ "game down for as long as you like.",
		"You can also talk to a real person. In India, Tele-MANAS is free, day and night: 14416 or 1-800-91-4416. " \
			+ "Childline, for anyone under 18, is 1098. The National Commission for Women's helpline is 14490.",
		"Anywhere else, findahelpline.com lists free helplines for your country. If you or someone else is in " \
			+ "danger now, ring the emergency number."]],
]

## Shown quietly after the hardest scene in the story (Day 21).
const CLOSE_TO_HOME := "If that was close to home, you can talk to somebody. In India, Tele-MANAS is free, day and night: 14416. " \
	+ "More numbers are in Settings, under Safety."

## Google asks every game that uses its room finder to say this where the
## player sees it: here, and before the camera opens on an Android phone.
const ARCORE := "This game runs on Google Play Services for AR (ARCore), which is provided by Google LLC and governed by the " \
	+ "Google Privacy Policy."

const PRIVACY_TITLE := "Privacy policy"
const PRIVACY_UPDATED := "Last updated 28 December 2026. This policy covers Doctors World on iPhone, iPad and Android."
const CONTACT := "github.com/14harshaldhote/doctorsWorld/issues"
## [heading, [paragraphs]]
const PRIVACY := [
	["The short version", [
		"Doctors World collects nothing about you. There are no accounts, no ads, no analytics and no tracking, " \
			+ "and the game never sends anything over the internet. What the game knows stays on your device."]],
	["What stays on your device", [
		"Your doctor's name and look, your progress through the story, your choices, scores and records, and your " \
			+ "settings. The game keeps them in its own storage on your device so you can carry on where you left off.",
		"If your device is backed up (to iCloud or to a computer), the save goes with the backup, under your own " \
			+ "account. Deleting the game deletes all of it."]],
	["Voices, microphone and camera", [
		"Every voice you hear was recorded for the game and comes inside it. A line that has no recording is " \
			+ "only shown. The game never uses the microphone, your contacts, your photos or your location.",
		"The camera is used for three things, and only when you ask for them: putting Ward 4 on your own table, " \
			+ "standing the operating theatre on your own floor, and bringing a patient's bed there. Your device asks " \
			+ "you first. If you say no, the ward stands on a drawn desk, and the theatre and the beds bring their own " \
			+ "walls instead. An Android phone that can't follow a room is never asked and has those from the start.",
		"While any of them is out, your device's own table and floor finder (Apple's ARKit, or Google's ARCore on Android) " \
			+ "works out where the table or the floor is and how you're holding your device, and the game draws over the camera's picture. The " \
			+ "theatre and the beds also use that, how bright the room is, and a finder of people, cats and dogs (Apple's Vision, or " \
			+ "on Android a small program inside the game), to stop you before you walk into something and to keep sharp things away from real " \
			+ "people. It only learns that somebody is there and where in the picture, not who. A small " \
			+ "program inside the game works out how far away the things on your table are, so that your mug can stand " \
			+ "in front of the ward. Each " \
			+ "picture is written over the last one in a temporary file, which is deleted when you put the ward away " \
			+ "or step out. No picture is ever kept, and none leaves your device.",
		"On Android: " + ARCORE + " It's a part of your phone, or comes from the Play Store the first time you use " \
			+ "the camera. The game uses none of its online parts. Google's policy is at policies.google.com/privacy."]],
	["Reminders", [
		"Reminders are off until you say yes. If you turn them on, the game works out what to say from your " \
			+ "progress (for example, which patient is waiting) and asks your device to show it later. Your device's " \
			+ "own notification centre does the rest. Nothing goes to a server, and nobody else can see or send them.",
		"You can turn them off in the game's Settings, or for Doctors World in your device's Settings app."]],
	["Nobody else", [
		"The game contains no advertising, analytics or social media code from other companies, and it shares " \
			+ "nothing with anyone. It has nothing to share."]],
	["Children", [
		"The game collects no personal information from anyone, children included."]],
	["If this changes", [
		"If the game ever needs to handle your information differently, this policy will change first, with a new " \
			+ "date at the top."]],
	["Questions", [
		"Ask on the game's page: " + CONTACT]],
]

const THANKS_TITLE := "Acknowledgements"
## [heading, [paragraphs]]
const THANKS := [
	["For the night shift", [
		"Doctors World is for everyone who works nights in a hospital, and for the families waiting in the " \
			+ "corridor outside."]],
	["Everything in it is made up", [
		"Every patient, doctor, illness and hospital in the game is invented, and any likeness to real people is " \
			+ "a coincidence. It's a game, not medical advice. If you're unwell, see a real doctor."]],
	["Made with free and open software", [
		"Godot Engine runs the whole game. Copyright (c) 2014-present Godot Engine contributors, and (c) 2007-2014 " \
			+ "Juan Linietsky and Ariel Manzur. MIT licence, below. The parts Godot is built from, and their " \
			+ "licences, are on the next two pages.",
		"The voices were performed for this game with Chatterbox Turbo, an open voice model by Resemble AI (MIT " \
			+ "licence); Sister Priya with the full Chatterbox model, by the same makers under the same licence. " \
			+ "Each character's voice began as a sample made with Kokoro, an open voice model by hexgrad " \
			+ "(Apache License 2.0), run with kokoro-onnx by thewh1teagle (MIT licence).",
		"What tells your real mug from the table behind it is Depth Anything V2 (Small), an open model by Lihe Yang, " \
			+ "Bingyi Kang, Zilong Huang, Zhen Zhao, Xiaogang Xu, Jiashi Feng and Hengshuang Zhao, in the version Apple " \
			+ "made for iPhones (both Apache License 2.0).",
		"On Android phones the ward finds your table with ARCore, by Google, and notices people, cats and dogs with " \
			+ "EfficientDet-Lite0, an open model by Mingxing Tan, Ruoming Pang and Quoc V. Le at Google, run with LiteRT " \
			+ "(both Apache License 2.0).",
		"The fonts are Fredoka, copyright 2016 The Fredoka Project Authors, and Nunito, copyright 2014 The Nunito " \
			+ "Project Authors, both under the SIL Open Font License 1.1 (on the licence page).",
		"The music, sound effects, characters, rooms and story were made for Doctors World."]],
]
## The pages of the acknowledgements, in order.
const THANKS_PAGES := ["Thanks", "Godot's parts", "Licence texts"]
## Licences the game's own credits name, shown even if Godot's list leaves
## them out.
const NAMED_LICENCES := ["Apache-2.0", "OFL-1.1", "Expat"]


## A paragraph or heading made safe for a RichTextLabel.
static func escape(text: String) -> String:
	return text.replace("[", "[lb]")


static func _sections(sections: Array) -> String:
	var parts := PackedStringArray()
	for section: Array in sections:
		var paragraphs := PackedStringArray()
		for paragraph: String in section[1]:
			paragraphs.append(escape(paragraph))
		parts.append("[font_size=%d][b]%s[/b][/font_size]\n%s" % [UiKit.scaled_text(19), escape(str(section[0])),
			"\n\n".join(paragraphs)])
	return "\n\n".join(parts)


static func safety() -> String:
	return _sections(SAFETY)


static func privacy() -> String:
	return "[color=#B8D6D2]%s[/color]\n\n%s" % [escape(PRIVACY_UPDATED), _sections(PRIVACY)]


## One page of the acknowledgements, by index into THANKS_PAGES.
static func thanks_page(index: int) -> String:
	match index:
		1:
			return godot_parts()
		2:
			return licence_texts()
	return "%s\n\n[font_size=%d][b]Godot Engine licence[/b][/font_size]\n\n%s" % [_sections(THANKS),
		UiKit.scaled_text(19), escape(Engine.get_license_text())]


## Every part of Godot Engine with its copyright holders and licence.
static func godot_parts() -> String:
	var parts := PackedStringArray(["Godot Engine is built from these parts, each under its own licence."])
	for component: Dictionary in Engine.get_copyright_info():
		var holders := PackedStringArray()
		var licences := PackedStringArray()
		for part: Dictionary in component.get("parts", []):
			for holder: String in part.get("copyright", []):
				if not holders.has(holder):
					holders.append(holder)
			var licence := str(part.get("license", ""))
			if not licence.is_empty() and not licences.has(licence):
				licences.append(licence)
		var lines := PackedStringArray(["[b]%s[/b]" % escape(str(component.get("name", "")))])
		for holder: String in holders:
			lines.append("Copyright (c) " + escape(holder))
		lines.append("Licence: " + escape(", ".join(licences)))
		parts.append("\n".join(lines))
	return "\n\n".join(parts)


## The full text of every licence named on the other pages.
static func licence_texts() -> String:
	var texts := Engine.get_license_info()
	var names: Array = texts.keys()
	for named: String in NAMED_LICENCES:
		if not names.has(named):
			push_warning("Godot's licence list has no %s" % named)
	names.sort()
	var parts := PackedStringArray()
	for licence: String in names:
		parts.append("[font_size=%d][b]%s[/b][/font_size]\n\n%s" % [UiKit.scaled_text(19), escape(licence),
			escape(str(texts[licence]).strip_edges())])
	return "\n\n".join(parts)

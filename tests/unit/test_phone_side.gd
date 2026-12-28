extends TestCase
## The game's line to the phone's own code (PhoneSide): the same words on an
## iPhone and on an Android phone, and the same bytes in the one file with
## the camera's picture.

const PARTS := "res://addons/dw_android/src/doctorsworld/phone/"


## Stands in for the Android plugin (PhonePlugin.java).
class Plugin:
	extends RefCounted
	var heard: Array = []
	var says := {}

	func tell(what: String, order: String) -> void:
		heard.append([what, order])

	func told(what: String) -> String:
		return str(says.get(what, ""))


var _vibration := GameSettings.current.vibration


func cleanup() -> void:
	super.cleanup()
	PhoneSide._plugin = null
	GameSettings.current.vibration = _vibration
	Feel._last = -1000
	Feel._holding = false


func _plugin() -> Plugin:
	var plugin := Plugin.new()
	PhoneSide._plugin = plugin
	GameSettings.current.vibration = true
	Feel._last = -1000
	return plugin


func test_nobody_listens_on_a_computer() -> void:
	expect(not PhoneSide.here(), "no phone")
	expect(not TableLink.new().supported(), "no camera")
	expect(not ReminderBackend.new().supported(), "no reminders")
	expect(not Feel.here(), "nothing to feel")


func test_an_android_phone_gets_the_same_words_as_an_iphone() -> void:
	var phone := _plugin()
	phone.says = {TableLink.STATE: "off", Feel.STATE: "clicks 0 0", ReminderBackend.STATUS: "undetermined"}
	expect(PhoneSide.here() and PhoneSide.android(), "somebody is there")
	var link := TableLink.new()
	expect(link.supported(), "the camera can")
	link.start(Vector2(2400, 1080), TableLink.HALF)
	expect_equal(phone.heard[-1], [TableLink.ORDER, "DW1 look 2400 1080 2 0 0 0 " + TableLink.path()], "it is asked to look for a table")
	link.stop()
	expect_equal(phone.heard[-1], [TableLink.ORDER, "DW1 off"])
	phone.says[TableLink.STATE] = "unsupported"
	expect(not link.supported(), "a phone that can't follow a room has the drawn ones")
	var reminders := ReminderBackend.new()
	expect(reminders.supported(), "it can remind")
	expect_equal(reminders.status(), "undetermined")
	reminders.send("DW1\nask")
	expect_equal(phone.heard[-1], [ReminderBackend.PAYLOAD, "DW1\nask"])
	expect(Feel.here(), "it can be felt")
	Feel.play("tap")
	expect_equal(phone.heard[-1][0], Feel.ORDERS)
	expect(str(phone.heard[-1][1]).contains(" play 0,0,"), "a tap: %s" % phone.heard[-1][1])
	phone.says[Feel.STATE] = "none"
	expect(not Feel.here(), "a tablet without a motor plays without it")
	expect_equal(OS.get_environment(TableLink.ORDER), "", "none of it goes to an iPhone")


## Before the camera opens, an Android player reads whose room finder it is.
func test_google_is_named_before_the_camera_opens() -> void:
	_plugin()
	var view := InsideView.new()
	var bar := InsideBar.new()
	var over := Control.new()
	add_node(view)
	add_node(bar)
	add_node(over)
	var keeper := RoomKeeper.new(view, bar, over, null)
	add_node(keeper)
	keeper.ask_where()
	expect(keeper.card._lines.has(AboutTexts.ARCORE), "on the card")
	PhoneSide._plugin = null
	keeper.ask_where()
	expect(not keeper.card._lines.has(AboutTexts.ARCORE), "and on no iPhone")
	expect(AboutTexts.PRIVACY.any(func(part: Array) -> bool: return "\n".join(part[1]).contains(AboutTexts.ARCORE)), "and in the policy")


## Both phones write the file the game reads (TableLink.read).
func test_the_android_parts_keep_to_the_same_file() -> void:
	var page := FileAccess.get_file_as_string(PARTS + "Page.java")
	for number: Array in [["MAGIC", "0x%X" % TableLink.MAGIC], ["HEADER", TableLink.HEADER], ["ROOM", TableLink.ROOM], ["FLATS", TableLink.FLATS],
			["EDGE", TableLink.EDGE], ["POINTS", TableLink.POINTS], ["SEEN", TableLink.SEEN], ["FRONT", TableLink.FRONT]]:
		expect(page.contains("int %s = %s;" % number), "%s is %s there too" % number)
	var plugin := FileAccess.get_file_as_string(PARTS + "PhonePlugin.java")
	for word: String in [TableLink.ORDER, TableLink.STATE, TableLink.FRAME, ReminderBackend.PAYLOAD, ReminderBackend.STATUS,
			Feel.ORDERS, Feel.STATE]:
		expect(plugin.contains("case \"%s\":" % word), "it knows %s" % word)
	expect(plugin.contains("return \"%s\";" % PhoneSide.PLUGIN), "and its own name")


## What the export step promises is there to be copied.
func test_the_android_build_has_all_its_parts() -> void:
	var step := FileAccess.get_file_as_string("res://addons/dw_android/export_plugin.gd")
	expect(step.contains("doctorsworld.phone.PhonePlugin") and FileAccess.file_exists(PARTS + "PhonePlugin.java"), "the plugin")
	expect(step.contains("doctorsworld.phone.Reminder\"") and FileAccess.file_exists(PARTS + "Reminder.java"), "the reminders")
	expect(FileAccess.get_file_as_string(PARTS + "Finder.java").contains("\"addons/dw_android/people.tflite\""), "the network by its name")
	expect(FileAccess.get_file_as_bytes("res://addons/dw_android/people.tflite").size() > 4000000, "and the network itself")
	expect(FileAccess.get_file_as_string("res://project.godot").contains("res://addons/dw_android/plugin.cfg"), "the step is switched on")
	var preset := ConfigFile.new()
	expect_equal(preset.load("res://export_presets.cfg"), OK)
	expect(preset.get_value("preset.2.options", "gradle_build/use_gradle_build"), "a build that can take them")


func test_android_need_not_start_the_game_again_for_a_new_wallpaper() -> void:
	var plugin: GDScript = load("res://addons/dw_android/export_plugin.gd")
	var before := "<activity android:name=\".GodotApp\" android:configChanges=\"orientation|screenSize|uiMode\" android:exported=\"false\" />"
	var after: String = plugin.living_with(before)
	expect(after.contains("\"orientation|screenSize|uiMode|mcc|mnc|"), "Godot's own words must stay in front: " + after)
	for word: String in ["fontScale", "assetsPaths", "colorMode"]:
		expect_equal(after.count(word), 1, word + " must be there once")
	expect_equal(plugin.living_with(after), after, "a second export must not add them again")
	expect(after.ends_with("\" android:exported=\"false\" />"), "the rest must stay as it was")
	expect_equal(plugin.living_with("<activity />"), "<activity />", "nothing to add to")


func test_a_phones_keyboard_leaves_the_name_in_sight() -> void:
	var page := add_node(NameScreen.new(PlayerProfile.new())) as NameScreen
	await tree.process_frame
	await tree.process_frame
	var rest := page.name_field.get_global_rect()
	for part: float in [0.45, 0.6, 0.68]:
		NameScreen.keyboard_override = page.size.y * part
		page.name_field.grab_focus()
		for frame in 90:
			page._process(1.0 / 60.0)
		var now := page.name_field.get_global_rect()
		expect(now.end.y <= page.size.y * (1.0 - part), "a keyboard over %d%% of the screen hides the name" % int(part * 100.0))
		expect(now.position.y >= 0.0, "the name must not leave at the top (%d%%)" % int(part * 100.0))
		expect(now.position.y <= rest.position.y + 0.5, "the card never goes down")
	NameScreen.keyboard_override = 0.0
	for frame in 90:
		page._process(1.0 / 60.0)
	expect_near(page.name_field.get_global_rect().position.y, rest.position.y, 1.0, "back where it was")
	NameScreen.keyboard_override = -1.0

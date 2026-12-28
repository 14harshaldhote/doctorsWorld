extends TestCase
## Settings > About: the privacy policy (the same, word for word, as the
## copy on GitHub for the App Store) and the acknowledgements, with every
## part of Godot and every licence the game comes with.

const FOLDER := "user://test_about"

var _settings_before: GameSettings = GameSettings.current
var _save_path_before: String = SettingsPanel.save_path


func cleanup() -> void:
	super()
	GameSettings.current = _settings_before
	SettingsPanel.save_path = _save_path_before
	for file: String in ["settings.json", "settings.json.tmp"]:
		if FileAccess.file_exists(FOLDER + "/" + file):
			DirAccess.remove_absolute(FOLDER + "/" + file)


func _panel() -> SettingsPanel:
	GameSettings.current = GameSettings.new()
	SettingsPanel.save_path = FOLDER + "/settings.json"
	return add_node(SettingsPanel.new()) as SettingsPanel


func test_the_privacy_policy_promises_what_the_game_does() -> void:
	var words := AboutTexts.privacy()
	for promise: String in ["collects nothing about you", "no ads", "no analytics", "no tracking",
			"never sends anything over the internet", "Deleting the game deletes all of it", "never uses the microphone",
			"Reminders are off until you say yes", "Nothing goes to a server", "children included", AboutTexts.CONTACT]:
		expect(words.contains(promise), "the policy says: %s" % promise)
	var everything := ""
	for path: String in ["res://game", "res://addons"]:
		everything += _all_code(path)
	for never: String in ["HTTPRequest", "HTTPClient", "StreamPeerTCP", "WebSocketPeer", "PacketPeerUDP"]:
		expect(not everything.contains(never), "and the game really has no %s" % never)


func test_the_safety_page_says_what_keeps_a_player_safe() -> void:
	var words := AboutTexts.safety()
	for promise: String in ["Clear two steps of floor", "stairs", "under 13", "seated", "a quarter of an hour", "Reduce motion",
			"Never treat a real person", "112", "14416", "1-800-91-4416", "1098", "14490", "findahelpline.com"]:
		expect(words.contains(promise), "the safety page says: %s" % promise)
	expect(AboutTexts.CLOSE_TO_HOME.contains("14416"))
	var panel := _panel()
	var safety := panel.open_reader("Safety")
	expect(safety.page_text().contains("Your furniture isn't"), "and it opens from the settings")
	expect(panel.about_row.find_child("Safety", true, false) != null, "with its own button")


func test_somebody_to_ring_after_the_hardest_scene() -> void:
	var doctor := PlayerProfile.new()
	doctor.name = "Kiran Rao"
	doctor.day = 21
	doctor.created = true
	var ward := add_node(Ward.new(doctor)) as Ward
	ward._after_talk("ah_overdose")
	expect(ward.toasts_waiting().has(AboutTexts.CLOSE_TO_HOME))


func test_the_copy_on_github_says_the_same_word_for_word() -> void:
	var copy := FileAccess.get_file_as_string("res://docs/PRIVACY.md")
	expect(not copy.is_empty(), "docs/PRIVACY.md exists, for the App Store")
	expect(copy.contains(AboutTexts.PRIVACY_UPDATED), "with the same date")
	for section: Array in AboutTexts.PRIVACY:
		expect(copy.contains("## " + str(section[0])), "the heading %s" % section[0])
		for paragraph: String in section[1]:
			expect(copy.contains(paragraph), "the paragraph starting \"%s\"" % paragraph.left(40))


## Xcode stops at a function nobody has, and Apple at a reason that is empty.
func test_the_iphone_project_needs_nothing_done_by_hand() -> void:
	var missing := FileAccess.get_file_as_string("res://addons/dw_ios_link/missing_ios.cpp")
	for which: String in ["SDL_IsIPad", "SDL_IsAppleTV"]:
		expect(missing.contains("bool %s(void) {" % which), "%s is added to the export" % which)
	expect(missing.count("weak, used") == 2, "and gives way to Godot's own")
	expect(FileAccess.get_file_as_string("res://project.godot").contains("res://addons/dw_ios_link/plugin.cfg"),
		"the export step is switched on")
	var preset := ConfigFile.new()
	expect_equal(preset.load("res://export_presets.cfg"), OK)
	for what: String in ["camera", "microphone", "photolibrary"]:
		var reason := str(preset.get_value("preset.0.options", "privacy/%s_usage_description" % what, ""))
		expect(reason.length() > 40, "a reason for the %s" % what)
		expect(what == "camera" or reason.contains("doesn't use"), "the game doesn't use the %s, and says so" % what)


func test_the_acknowledgements_credit_everything_the_game_is_made_with() -> void:
	var thanks := AboutTexts.thanks_page(0)
	for credit: String in ["Godot Engine", "Juan Linietsky", "Chatterbox", "Resemble AI", "Kokoro", "hexgrad", "kokoro-onnx",
			"Fredoka", "Nunito",
			"ARCore", "EfficientDet-Lite0", "LiteRT", "SIL Open Font License", "night shift", "not medical advice", "Permission is hereby granted"]:
		expect(thanks.contains(credit), "the thanks page mentions %s" % credit)
	var parts := AboutTexts.godot_parts()
	for component: Dictionary in Engine.get_copyright_info():
		expect(parts.contains(AboutTexts.escape(str(component["name"]))), "Godot's part %s is listed" % component["name"])
	var licences := AboutTexts.licence_texts()
	for licence: String in AboutTexts.NAMED_LICENCES:
		expect(Engine.get_license_info().has(licence), "Godot carries the %s text" % licence)
		expect(licences.contains(AboutTexts.escape(str(Engine.get_license_info()[licence]).strip_edges().left(200))),
			"and the licence page prints it: %s" % licence)


func test_about_opens_from_the_settings_and_reads_properly() -> void:
	var panel := _panel()
	var privacy := panel.open_reader("Privacy")
	expect(privacy.is_inside_tree() and privacy.get_parent() == panel, "the privacy policy opens over the settings")
	expect(privacy.page_text().contains("collects nothing about you"), "and shows the policy")
	expect(not privacy.page_text().contains("[b]"), "formatted, not raw codes")
	privacy.done_button.pressed.emit()
	expect(panel.reader == null, "Done closes it, back to the settings")
	var thanks := panel.open_reader("Acknowledgements")
	expect_equal(thanks.page_chips.size(), AboutTexts.THANKS_PAGES.size(), "a chip for each page")
	expect(thanks.page_text().contains("Kokoro"), "thanks first")
	thanks.show_page(1)
	expect(thanks.page_text().contains("FreeType"), "then Godot's parts")
	thanks.show_page(2)
	var licences := thanks.page_text()
	expect(licences.contains("Apache License") and licences.contains("Open Font License (OFL)"), "then the licence texts")
	expect(licences.contains("[yyyy]"), "square brackets in a licence print as written")
	thanks.close()


func test_bigger_text_makes_the_reading_bigger() -> void:
	var panel := _panel()
	var normal := panel.open_reader("Privacy").text.get_theme_font_size("normal_font_size")
	panel.reader.close()
	GameSettings.current.text_size = 2
	var bigger := panel.open_reader("Privacy").text.get_theme_font_size("normal_font_size")
	expect(bigger > normal, "Larger text reads larger (%d, %d)" % [normal, bigger])


static func _all_code(folder: String) -> String:
	var found := ""
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gd") or file.ends_with(".cpp"):
			found += FileAccess.get_file_as_string(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		found += _all_code(folder.path_join(sub))
	return found


## Voices from a free plan that doesn't allow selling must never come back by
## accident: recordings made elsewhere sit in tools/voice_eleven, and each
## maker is named on the About screen once its licence has been read.
func test_voices_may_be_sold() -> void:
	expect(not DirAccess.dir_exists_absolute("res://tools/voice_eleven"),
			"no recordings from elsewhere without a licence to sell them")


func test_apple_is_told_what_the_app_does_with_secrets() -> void:
	var preset := ConfigFile.new()
	expect_equal(preset.load("res://export_presets.cfg"), OK)
	var more := str(preset.get_value("preset.0.options", "application/additional_plist_content", ""))
	expect(more.contains("ITSAppUsesNonExemptEncryption") and more.contains("<false/>"),
			"saves are signed, not encrypted, so there is nothing to declare")


## The three builds are the same game: one version, one name, and the
## phones that cut their own icons get pictures to cut.
func test_the_android_build_is_the_same_game() -> void:
	var preset := ConfigFile.new()
	expect_equal(preset.load("res://export_presets.cfg"), OK)
	expect_equal(preset.get_value("preset.2", "platform"), "Android")
	var version := str(ProjectSettings.get_setting("application/config/version"))
	expect_equal(preset.get_value("preset.0.options", "application/short_version"), version)
	expect_equal(preset.get_value("preset.1.options", "application/short_version"), version)
	expect_equal(preset.get_value("preset.2.options", "version/name"), version)
	expect_equal(int(preset.get_value("preset.2.options", "version/code")),
			int(float(preset.get_value("preset.0.options", "application/version"))), "and one build number")
	expect_equal(preset.get_value("preset.2", "include_filter"), preset.get_value("preset.0", "include_filter"))
	expect_equal(preset.get_value("preset.2", "exclude_filter"), preset.get_value("preset.0", "exclude_filter"))
	for which: String in ["foreground", "background", "monochrome"]:
		var path := str(preset.get_value("preset.2.options", "launcher_icons/adaptive_%s_432x432" % which))
		expect(FileAccess.file_exists(path), path)
	var asks: Array = []
	for asked: String in preset.get_section_keys("preset.2.options"):
		if asked.begins_with("permissions/"):
			asks.append(asked.get_file())
	expect_equal(asks, ["vibrate", "camera", "post_notifications", "receive_boot_completed"], "it asks the phone for nothing else")
	expect(not ProjectSettings.get_setting("application/config/quit_on_go_back"), "back never throws the game away")

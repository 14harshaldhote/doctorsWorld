@tool
extends EditorExportPlugin
## On an Android export, puts the Java in src into Godot's Android build
## template (Project > Install Android Build Template, a copy of Godot's own
## in res://android/build, never in git) and says what it needs: ARCore,
## which finds the table and says where the phone is, and LiteRT, which runs
## the small network that notices people, cats and dogs (people.tflite).
##
## The game talks to that code through PhoneSide. Neither the camera nor
## ARCore is a must: a phone without them installs the game all the same and
## gets the drawn rooms.

const SOURCE := "res://addons/dw_android/src/doctorsworld/phone"
const NETWORK := "res://addons/dw_android/people.tflite"
## Where the template keeps its Java. Mine goes next to Godot's.
const PLACES := ["res://android/build/src/main/java", "res://android/build/src"]
const NEEDS := ["com.google.ar:core:1.51.0", "com.google.ai.edge.litert:litert:1.4.0"]

## Android starts an app all over again when something about the phone changes
## that the app never said it can live with, and Godot can't be started twice:
## the game would close by itself. So it lives with all of these: a SIM that
## wakes up, another letter size, new colours after another wallpaper.
const LIVES_WITH := ["mcc", "mnc", "touchscreen", "fontScale", "fontWeightAdjustment", "colorMode", "grammaticalGender", "assetsPaths"]
const LETTER := ["res://android/build/src/main/AndroidManifest.xml", "res://android/build/AndroidManifest.xml"]

## The room finder reads the phone's own sense of movement faster than Android
## 12 hands it out without a word in the manifest. Nobody is asked anything.
const FEATURES := """
	<uses-permission android:name="android.permission.HIGH_SAMPLING_RATE_SENSORS" />
	<uses-feature android:name="android.hardware.camera" android:required="false" />
	<uses-feature android:name="android.hardware.camera.autofocus" android:required="false" />
	<uses-feature android:name="android.hardware.camera.ar" android:required="false" />
"""
const PARTS := """
		<meta-data android:name="com.google.ar.core" android:value="optional" tools:replace="android:value" />
		<meta-data android:name="org.godotengine.plugin.v2.DoctorsWorldPhone" android:value="doctorsworld.phone.PhonePlugin" />
		<receiver android:name="doctorsworld.phone.Reminder" android:exported="false">
			<intent-filter>
				<action android:name="android.intent.action.BOOT_COMPLETED" />
				<action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
			</intent-filter>
		</receiver>
"""


func _get_name() -> String:
	return "DoctorsWorldPhone"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid


func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray(NEEDS)


func _get_android_manifest_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
	return FEATURES


func _get_android_manifest_application_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
	return PARTS


func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	if not features.has("android"):
		return
	var place := ""
	for one: String in PLACES:
		if place.is_empty() and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(one)):
			place = one
	if place.is_empty():
		push_error("Doctors World on Android: install the Android build template first, or there is no camera, no reminder and nothing to feel.")
		return
	var to := place.path_join("doctorsworld/phone")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to))
	for file: String in DirAccess.get_files_at(SOURCE):
		if file.ends_with(".java"):
			DirAccess.copy_absolute(ProjectSettings.globalize_path(SOURCE.path_join(file)), ProjectSettings.globalize_path(to.path_join(file)))
	_live_with_changes()
	add_file(NETWORK, FileAccess.get_file_as_bytes(NETWORK), false)


## Adds LIVES_WITH to what the template's own activity says it handles.
func _live_with_changes() -> void:
	for path: String in LETTER:
		if FileAccess.file_exists(path):
			var text := FileAccess.get_file_as_string(path)
			var better := living_with(text)
			if better != text:
				var file := FileAccess.open(path, FileAccess.WRITE)
				file.store_string(better)
			if better.contains("fontScale"):
				return
	push_error("Doctors World on Android: the template's AndroidManifest.xml has no configChanges any more, so changing the wallpaper closes the game.")


static func living_with(text: String) -> String:
	const KEY := "android:configChanges=\""
	var from := text.find(KEY)
	if from < 0:
		return text
	from += KEY.length()
	var to := text.find("\"", from)
	var words := text.substr(from, to - from).split("|")
	for word: String in LIVES_WITH:
		if not words.has(word):
			words.append(word)
	return text.substr(0, from) + "|".join(words) + text.substr(to)

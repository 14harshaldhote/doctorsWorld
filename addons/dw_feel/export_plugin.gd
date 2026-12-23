@tool
extends EditorExportPlugin
## On an iOS export, adds feel_ios.cpp to the Xcode project's generated C++
## file and links the framework it uses: Core Haptics, which moves the
## phone's haptic engine. The game writes what should be felt into an
## environment variable (see Feel), so it needs no engine headers and builds
## with any Godot version.

const SOURCE := "res://addons/dw_feel/feel_ios.cpp"
const FRAMEWORKS := ["CoreHaptics"]


func _get_name() -> String:
	return "DoctorsWorldFeel"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAppleEmbedded


func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	var code := FileAccess.get_file_as_string(SOURCE)
	if code.is_empty():
		push_error("Doctors World feel: %s is missing; the build will have nothing to feel." % SOURCE)
		return
	add_apple_embedded_platform_cpp_code("\n" + code + "\n")
	for framework: String in FRAMEWORKS:
		add_apple_embedded_platform_linker_flags("-framework " + framework)

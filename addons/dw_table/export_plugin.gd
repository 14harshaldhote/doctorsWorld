@tool
extends EditorExportPlugin
## On an iOS export, adds table_ios.cpp to the Xcode project's generated C++
## file and links the frameworks it uses: ARKit finds the table and says
## where the phone is, Vision whether somebody is in the picture,
## AVFoundation asks for the camera, CoreVideo hands the picture over. The
## game talks to that code through three environment variables and one
## temporary file (see TableLink), so it needs no engine headers and builds
## with any Godot version.

const SOURCE := "res://addons/dw_table/table_ios.cpp"
## What stands in front of the ward (1.44.0): the sums, and the network they
## work with, which goes into the app as it is.
const SUMS := "res://addons/dw_table/things.cpp"
const NETWORK := "res://addons/dw_table/depth/DepthThings.mlmodelc"
const FRAMEWORKS := ["ARKit", "AVFoundation", "CoreML", "CoreVideo", "CoreGraphics", "Vision"]


func _get_name() -> String:
	return "DoctorsWorldTable"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAppleEmbedded


func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	var code := FileAccess.get_file_as_string(SOURCE)
	if code.is_empty():
		push_error("Doctors World table: %s is missing; the build will only have the drawn desk." % SOURCE)
		return
	add_apple_embedded_platform_cpp_code("\n" + FileAccess.get_file_as_string(SUMS) + "\n" + code + "\n")
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(NETWORK)):
		add_apple_embedded_platform_bundle_file(NETWORK)
	else:
		push_error("Doctors World table: %s is missing; real things won't stand in front of the ward." % NETWORK)
	for framework: String in FRAMEWORKS:
		add_apple_embedded_platform_linker_flags("-framework " + framework)

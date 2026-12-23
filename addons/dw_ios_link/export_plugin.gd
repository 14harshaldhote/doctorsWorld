@tool
extends EditorExportPlugin
## On an iOS export, adds missing_ios.cpp to the Xcode project's generated
## C++ file: two small functions that Godot 4.7.2's iOS library calls but
## doesn't have (SDL_IsIPad and SDL_IsAppleTV). Without them Xcode can stop
## at "Undefined symbol". Once a newer Godot has them, this folder can go.

const SOURCE := "res://addons/dw_ios_link/missing_ios.cpp"


func _get_name() -> String:
	return "DoctorsWorldIosLink"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAppleEmbedded


func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	var code := FileAccess.get_file_as_string(SOURCE)
	if code.is_empty():
		push_error("Doctors World: %s is missing; Xcode may stop at \"Undefined symbol: _SDL_IsIPad\"." % SOURCE)
		return
	add_apple_embedded_platform_cpp_code("\n" + code + "\n")

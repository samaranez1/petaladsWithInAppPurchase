@tool
extends EditorPlugin

var export_plugin: AndroidExportPlugin

func _enter_tree() -> void:
	export_plugin = AndroidExportPlugin.new()
	add_export_plugin(export_plugin)

func _exit_tree() -> void:
	remove_export_plugin(export_plugin)
	export_plugin = null

class AndroidExportPlugin extends EditorExportPlugin:
	var _plugin_name := "GodotPetal"
	var _huawei_repo := "https://developer.huawei.com/repo/"
	var _agcp_version := "1.9.6.300"

	func _get_name() -> String:
		return _plugin_name

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		if debug:
			return PackedStringArray(["GodotPetal/bin/debug/GodotPetal-debug.aar"])
		return PackedStringArray(["GodotPetal/bin/release/GodotPetal-release.aar"])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray([
			"com.huawei.hms:ads-prime:13.4.91.300",
			"com.huawei.hms:iap:6.13.0.300",
			"com.huawei.agconnect:agconnect-core:1.9.6.300",
		])

	func _get_android_dependencies_maven_repos(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray([_huawei_repo])

	func _get_android_manifest_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
		return '<uses-permission android:name="android.permission.INTERNET" />\n<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />'

	func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
		if not (get_export_platform() is EditorExportPlatformAndroid):
			return
		_patch_android_gradle()
		_install_agc_config()

	func _patch_android_gradle() -> void:
		_patch_settings_gradle()
		_patch_build_gradle()

	func _patch_settings_gradle() -> void:
		var path := "res://android/build/settings.gradle"
		var text := _read_text(path)
		if text.is_empty():
			return
		var changed := false
		if not text.contains(_huawei_repo):
			text = text.replace(
				"        maven { url \"https://plugins.gradle.org/m2/\" }",
				"        maven { url \"https://plugins.gradle.org/m2/\" }\n        maven { url \"https://developer.huawei.com/repo/\" }"
			)
			changed = true
		if not text.contains("id 'com.huawei.agconnect'"):
			text = text.replace(
				"        id 'org.jetbrains.kotlin.android' version versions.kotlinVersion",
				"        id 'org.jetbrains.kotlin.android' version versions.kotlinVersion\n        id 'com.huawei.agconnect' version '%s'" % _agcp_version
			)
			changed = true
		if changed:
			_write_text(path, text)

	func _patch_build_gradle() -> void:
		var path := "res://android/build/build.gradle"
		var text := _read_text(path)
		if text.is_empty() or text.contains("apply plugin: 'com.huawei.agconnect'"):
			return
		text = text.replace(
			"apply from: 'config.gradle'",
			"apply from: 'config.gradle'\n\napply plugin: 'com.huawei.agconnect'"
		)
		_write_text(path, text)

	func _install_agc_config() -> void:
		var source := ""
		if FileAccess.file_exists("res://agconnect-services.json"):
			source = "res://agconnect-services.json"
		elif FileAccess.file_exists("res://addons/GodotPetal/agconnect-services.json"):
			source = "res://addons/GodotPetal/agconnect-services.json"
		if source.is_empty():
			return
		var input := FileAccess.open(source, FileAccess.READ)
		var output := FileAccess.open("res://android/build/agconnect-services.json", FileAccess.WRITE)
		if input == null or output == null:
			return
		output.store_buffer(input.get_buffer(input.get_length()))
		input.close()
		output.close()

	func _read_text(path: String) -> String:
		if not FileAccess.file_exists(path):
			return ""
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			return ""
		var text := file.get_as_text()
		file.close()
		return text

	func _write_text(path: String, text: String) -> void:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			return
		file.store_string(text)
		file.close()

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
	var _agcp_version := "1.9.6.301"
	var _default_agp_version := "8.6.1"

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
			"com.huawei.hms:ads-prime:3.4.91.300",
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
		_install_version_catalog()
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
		_write_text(path, _ensure_huawei_repo(text))

	func _patch_build_gradle() -> void:
		var path := "res://android/build/build.gradle"
		var text := _read_text(path)
		if text.is_empty():
			return
		text = _ensure_buildscript_classpaths(text)
		text = _ensure_huawei_repo(text)
		var apply_line := "apply plugin: 'com.huawei.agconnect'"
		if not text.contains(apply_line):
			var marker := "apply from: 'config.gradle'"
			if text.contains(marker):
				text = text.replace(marker, marker + "\n" + apply_line)
			else:
				var cp_index := _find_classpath_line(text, "com.huawei.agconnect:agcp:", 0, -1)
				var block_end := -1
				if cp_index != -1:
					block_end = _find_block_end(text, cp_index)
				if block_end != -1:
					text = text.insert(block_end + 1, "\n" + apply_line + "\n")
				else:
					text = apply_line + "\n" + text
		_write_text(path, text)

	func _agcp_classpath() -> String:
		return "classpath 'com.huawei.agconnect:agcp:%s'" % _agcp_version

	func _agp_classpath() -> String:
		return "classpath \"com.android.tools.build:gradle:%s\"" % _agp_version()

	func _agp_version() -> String:
		var text := _read_text("res://android/build/config.gradle")
		var marker := "androidGradlePlugin"
		var at := text.find(marker)
		if at == -1:
			return _default_agp_version
		var colon := text.find(":", at + marker.length())
		var equals := text.find("=", at + marker.length())
		var separator := colon
		if equals != -1 and (separator == -1 or equals < separator):
			separator = equals
		if separator == -1:
			return _default_agp_version
		var rest := text.substr(separator + 1)
		var single_at := rest.find("'")
		var double_at := rest.find("\"")
		var quote_at := single_at
		if double_at != -1 and (single_at == -1 or double_at < single_at):
			quote_at = double_at
		if quote_at == -1:
			return _default_agp_version
		var quote := rest.substr(quote_at, 1)
		var value_start := quote_at + 1
		var value_end := rest.find(quote, value_start)
		if value_end == -1:
			return _default_agp_version
		var version := rest.substr(value_start, value_end - value_start).strip_edges()
		if version.is_empty():
			return _default_agp_version
		return version

	func _ensure_buildscript_classpaths(text: String) -> String:
		var agp_line := _agp_classpath()
		var agcp_line := _agcp_classpath()
		var need_agp := not _has_classpath(text, "com.android.tools.build:gradle:")
		var need_agcp := not _has_classpath(text, "com.huawei.agconnect:agcp:")
		if not need_agp and not need_agcp:
			return text
		var buildscript_start := text.find("buildscript {")
		if buildscript_start == -1:
			return ("buildscript {\n    repositories {\n        google()\n        mavenCentral()\n        maven { url \"%s\" }\n    }\n    dependencies {\n        %s\n        %s\n    }\n}\n\n" % [_huawei_repo, agp_line, agcp_line]) + text
		if need_agp:
			text = _insert_buildscript_dependency(text, agp_line, "")
		if need_agcp:
			text = _insert_buildscript_dependency(text, agcp_line, "com.android.tools.build:gradle:")
		return text

	func _insert_buildscript_dependency(text: String, dependency_line: String, after_coordinate: String) -> String:
		var deps_start := _find_buildscript_dependencies_start(text)
		if deps_start == -1:
			var buildscript_start := text.find("buildscript {")
			var buildscript_end := _find_block_end(text, buildscript_start)
			if buildscript_end == -1:
				return text
			return text.insert(buildscript_end, "\n    dependencies {\n        " + dependency_line + "\n    }")
		var deps_end := _find_block_end(text, deps_start)
		if deps_end == -1:
			return text
		var deps_line_end := text.find("\n", deps_start)
		if deps_line_end == -1 or deps_line_end > deps_end:
			return text
		var insert_at := deps_line_end + 1
		if not after_coordinate.is_empty():
			var anchor := _find_classpath_line(text, after_coordinate, insert_at, deps_end)
			if anchor != -1:
				var anchor_line_end := text.find("\n", anchor)
				if anchor_line_end == -1 or anchor_line_end > deps_end:
					insert_at = deps_end
				else:
					insert_at = anchor_line_end + 1
		return text.insert(insert_at, "        " + dependency_line + "\n")

	func _find_buildscript_dependencies_start(text: String) -> int:
		var buildscript_start := text.find("buildscript {")
		if buildscript_start == -1:
			return -1
		var buildscript_end := _find_block_end(text, buildscript_start)
		var dependencies_start := text.find("dependencies {", buildscript_start)
		if dependencies_start == -1:
			return -1
		if buildscript_end != -1 and dependencies_start > buildscript_end:
			return -1
		return dependencies_start

	func _find_block_end(text: String, start: int) -> int:
		var brace := text.find("{", start)
		if brace == -1:
			return -1
		var depth := 0
		for i in range(brace, text.length()):
			var character := text.substr(i, 1)
			if character == "{":
				depth += 1
			elif character == "}":
				depth -= 1
				if depth == 0:
					return i
		return -1

	func _find_classpath_line(text: String, coordinate: String, from: int, to: int) -> int:
		var double_at := text.find("classpath \"%s" % coordinate, from)
		var single_at := text.find("classpath '%s" % coordinate, from)
		var at := -1
		if double_at == -1:
			at = single_at
		elif single_at == -1:
			at = double_at
		else:
			at = min(double_at, single_at)
		if at == -1:
			return -1
		if to != -1 and at > to:
			return -1
		return at

	func _has_classpath(text: String, coordinate: String) -> bool:
		if _find_classpath_line(text, coordinate, 0, -1) != -1:
			return true
		if coordinate.begins_with("com.android.tools.build:gradle:"):
			return text.contains("classpath libs.android.gradle.plugin") or text.contains("classpath(libs.android.gradle.plugin)")
		if coordinate.begins_with("com.huawei.agconnect:agcp:"):
			return text.contains("classpath libs.huawei.agconnect.plugin") or text.contains("classpath(libs.huawei.agconnect.plugin)")
		return false

	func _ensure_huawei_repo(text: String) -> String:
		var repo_double := "maven { url \"%s\" }" % _huawei_repo
		var repo_single := "maven { url '%s' }" % _huawei_repo
		var lines := text.split("\n", false)
		var output := PackedStringArray()
		var repo_seen := false
		for i in range(lines.size()):
			var line: String = lines[i]
			output.append(line)
			var stripped := line.strip_edges()
			if stripped.ends_with("repositories {"):
				repo_seen = false
			if stripped == repo_double or stripped == repo_single:
				repo_seen = true
			if stripped != "mavenCentral()" and stripped != "gradlePluginPortal()":
				continue
			if i + 1 < lines.size():
				var next_stripped := lines[i + 1].strip_edges()
				if next_stripped == repo_double or next_stripped == repo_single:
					repo_seen = true
					continue
			if repo_seen:
				continue
			var indent_end := line.find(stripped)
			output.append(line.substr(0, indent_end) + repo_double)
			repo_seen = true
		return "\n".join(output)

	func _install_version_catalog() -> void:
		var dir_path := "res://android/build/gradle"
		if not DirAccess.dir_exists_absolute(dir_path):
			DirAccess.make_dir_recursive_absolute(dir_path)
		var path := dir_path + "/libs.versions.toml"
		var text := _read_text(path)
		if text.is_empty():
			_write_text(path, _version_catalog_text())
			return
		text = _ensure_toml_entry(text, "versions", "agp = \"%s\"" % _agp_version())
		text = _ensure_toml_entry(text, "versions", "agcp = \"%s\"" % _agcp_version)
		text = _ensure_toml_entry(text, "libraries", "android-gradle-plugin = { module = \"com.android.tools.build:gradle\", version.ref = \"agp\" }")
		text = _ensure_toml_entry(text, "libraries", "huawei-agconnect-plugin = { module = \"com.huawei.agconnect:agcp\", version.ref = \"agcp\" }")
		text = _ensure_toml_entry(text, "plugins", "agcp = { id = \"com.huawei.agconnect.agcp\", version.ref = \"agcp\" }")
		_write_text(path, text)

	func _version_catalog_text() -> String:
		return "[versions]\nagp = \"%s\"\nagcp = \"%s\"\n\n[libraries]\nandroid-gradle-plugin = { module = \"com.android.tools.build:gradle\", version.ref = \"agp\" }\nhuawei-agconnect-plugin = { module = \"com.huawei.agconnect:agcp\", version.ref = \"agcp\" }\n\n[plugins]\nagcp = { id = \"com.huawei.agconnect.agcp\", version.ref = \"agcp\" }\n" % [_agp_version(), _agcp_version]

	func _ensure_toml_entry(text: String, section: String, entry: String) -> String:
		var section_header := "[%s]" % section
		var lines := text.split("\n", false)
		var start := -1
		for i in range(lines.size()):
			if lines[i].strip_edges() == section_header:
				start = i
				break
		if start == -1:
			if not text.ends_with("\n"):
				text += "\n"
			return text + ("\n%s\n%s\n" % [section_header, entry])
		var key := entry.split("=", true, 1)[0].strip_edges()
		var end := lines.size()
		for i in range(start + 1, lines.size()):
			var stripped := lines[i].strip_edges()
			if stripped.begins_with("[") and stripped.ends_with("]"):
				end = i
				break
		for i in range(start + 1, end):
			var stripped := lines[i].strip_edges()
			if stripped.is_empty() or stripped.begins_with("#"):
				continue
			if stripped.split("=", true, 1)[0].strip_edges() == key:
				return text
		var insert_at := end
		while insert_at > start + 1 and lines[insert_at - 1].strip_edges().is_empty():
			insert_at -= 1
		var output := PackedStringArray()
		for i in range(lines.size()):
			if i == insert_at:
				output.append(entry)
			output.append(lines[i])
		if insert_at == lines.size():
			output.append(entry)
		return "\n".join(output)

	func _install_agc_config() -> void:
		var target := "res://android/build/agconnect-services.json"
		if FileAccess.file_exists(target):
			return
		var source := ""
		if FileAccess.file_exists("res://agconnect-services.json"):
			source = "res://agconnect-services.json"
		elif FileAccess.file_exists("res://addons/GodotPetal/agconnect-services.json"):
			source = "res://addons/GodotPetal/agconnect-services.json"
		if source.is_empty():
			return
		var input := FileAccess.open(source, FileAccess.READ)
		if input == null:
			return
		var output := FileAccess.open(target, FileAccess.WRITE)
		if output == null:
			input.close()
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

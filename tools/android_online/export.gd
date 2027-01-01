@tool
extends EditorPlugin

var android_export := AndroidExport.new()

func _enter_tree() -> void:
	add_export_plugin(android_export)

func _exit_tree() -> void:
	remove_export_plugin(android_export)

class AndroidExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "FlogansAndroidEOS"

	func _supports_platform(platform:EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	const BUILD := "res://android/build/"
	const DATA := BUILD + "dataLib/src/main/"
	const SDK := "res://addons/gd-eos/bin/android/eossdk-StaticSTDC-release.aar"

	# EOS requires the Java API backports in the app module, even on API 26+.
	const DESUGARING := """
android.compileOptions.coreLibraryDesugaringEnabled = true
dependencies {
    coreLibraryDesugaring "com.android.tools:desugar_jdk_libs:2.1.5"
}
"""

	func _prepare_gradle() -> bool:
		var gradle := FileAccess.open(BUILD + "build.gradle",FileAccess.READ_WRITE)
		if not gradle or gradle.get_length() == 0:
			return false
		if DESUGARING in gradle.get_as_text():
			return true
		gradle.seek_end()
		return gradle.store_string(DESUGARING)

	# Godot 4.8 compiles the launcher in dataLib. Its compileOnly dependencies
	# and the app's runtime dependencies both include libs/{debug,release}.
	func _prepare_activity(debug:bool) -> void:
		var aar := BUILD + ("libs/debug/" if debug else "libs/release/") + SDK.get_file()
		if DirAccess.copy_absolute(SDK,aar) != OK:
			push_error("Cannot stage the EOS SDK in the Android build template.")
			return
		if not _prepare_gradle():
			push_error("Cannot enable core library desugaring in the Android Gradle template.")
			return
		var path := DATA + "java/com/godot/game/GodotApp.java"
		var source := FileAccess.get_file_as_string(path)
		var anchor := "super.onCreate(savedInstanceState);"
		var init := "com.epicgames.mobile.eossdk.EOSSDK.init(this);"
		if init in source:
			return
		if source.count(anchor) != 1:
			push_error("Unexpected launcher source. Check the Godot 4.8 Gradle template.")
			return
		var activity := FileAccess.open(path,FileAccess.WRITE)
		if not activity:
			push_error("Cannot configure EOS in the staged launcher.")
			return
		activity.store_string(source.replace(anchor,'System.loadLibrary("EOSSDK");\n\t\t' + init + "\n\t\t" + anchor))

	func _get_android_dependencies(_platform:EditorExportPlatform, _debug:bool) -> PackedStringArray:
		return [
			"androidx.appcompat:appcompat:1.5.1",
			"androidx.constraintlayout:constraintlayout:2.1.4",
			"androidx.security:security-crypto:1.0.0",
			"androidx.browser:browser:1.4.0",
			"androidx.webkit:webkit:1.7.0",
		]

	func _export_begin(features:PackedStringArray, debug:bool, _path:String, _flags:int) -> void:
		if "android" not in features:
			return
		var config := ConfigFile.new()
		if config.load("res://eos.cfg") != OK:
			push_error("Missing eos.cfg in the staged project.")
			return
		var client := str(config.get_value("eos","client_id","")).to_lower()
		if client.is_empty() or not client.is_valid_filename() or client.xml_escape() != client:
			push_error("Invalid EOS client ID in the staged project.")
			return
		var xml := FileAccess.open(DATA + "res/values/flogans_eos.xml",FileAccess.WRITE)
		if not xml:
			push_error("Install the Android Gradle build template in the staged project.")
			return
		xml.store_line('<resources><string name="eos_login_protocol_scheme">eos.%s</string></resources>' % client)
		_prepare_activity(debug)

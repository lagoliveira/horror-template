extends SceneTree
## Smoke test for preferences and the options panel (S1-08).
##
## Run with:
##   godot --headless --path . --script res://tests/settings_smoke.gd
##
## Covers: default values and limits, volume application on buses, change
## signal, persistence in user://settings.cfg, restoring defaults, and the
## reusable options scene (constructed sliders, open/close). Exits with code 0
## on success and 1 on the first failure.
##
## The test saves and restores the original values so it doesn't contaminate
## real sessions or other tests.

const OPTIONS_SCENE := "res://scenes/ui/options_menu.tscn"
const MUSIC_BUS := &"Music"

var _settings: Node
var _failed: bool = false
var _changed_count: int = 0


func _initialize() -> void:
	_settings = root.get_node_or_null("SettingsManager")
	_check(_settings != null, "SettingsManager available")

	if _settings == null:
		_finish()
		return

	_settings.changed.connect(_on_changed)
	_run()


func _run() -> void:
	# One frame ensures autoload _ready has already captured volumes from the layout.
	await process_frame

	var snapshot := _snapshot()
	_test_limits(snapshot)
	_test_bus_apply(snapshot)
	_test_language()
	await _test_persistence(snapshot)
	await _test_options_scene()
	_restore(snapshot)

	await process_frame

	if _failed:
		quit(1)
		return

	print("OK: settings S1-08 validated")
	quit(0)


## Stores all current values for restore at the end of the test.
func _snapshot() -> Dictionary:
	return {
		"look_sensitivity": float(_settings.get("look_sensitivity")),
		"invert_y": bool(_settings.get("invert_y")),
		"field_of_view": float(_settings.get("field_of_view")),
		"master": float(_settings.call("get_bus_volume", &"Master")),
		"music": float(_settings.call("get_bus_volume", MUSIC_BUS)),
		"language": String(_settings.get("language")),
	}


## Restores the snapshot and saves, leaving the user file as it was.
func _restore(snapshot: Dictionary) -> void:
	_settings.call("set_look_sensitivity", snapshot["look_sensitivity"])
	_settings.call("set_invert_y", snapshot["invert_y"])
	_settings.call("set_field_of_view", snapshot["field_of_view"])
	_settings.call("set_bus_volume", &"Master", snapshot["master"])
	_settings.call("set_bus_volume", MUSIC_BUS, snapshot["music"])
	_settings.call("set_language", snapshot["language"])
	_settings.call("save_settings")


## Checks that setters respect limits and emit `changed`.
func _test_limits(snapshot: Dictionary) -> void:
	_changed_count = 0
	_settings.call("set_look_sensitivity", 99.0)
	_check(
		is_equal_approx(float(_settings.get("look_sensitivity")), 3.0),
		"sensitivity above the maximum is clamped"
	)
	_settings.call("set_look_sensitivity", 0.0)
	_check(
		is_equal_approx(float(_settings.get("look_sensitivity")), 0.25),
		"sensitivity below the minimum is clamped"
	)
	_settings.call("set_field_of_view", 500.0)
	_check(
		is_equal_approx(float(_settings.get("field_of_view")), 100.0),
		"FOV above the maximum is clamped"
	)
	_settings.call("set_field_of_view", 1.0)
	_check(
		is_equal_approx(float(_settings.get("field_of_view")), 60.0),
		"FOV below the minimum is clamped"
	)
	_settings.call("set_invert_y", true)
	_check(bool(_settings.get("invert_y")), "invert Y turns on the preference")
	_check(_changed_count > 0, "changes emit the changed signal")

	_settings.call("set_look_sensitivity", snapshot["look_sensitivity"])
	_settings.call("set_field_of_view", snapshot["field_of_view"])
	_settings.call("set_invert_y", snapshot["invert_y"])


## Checks that linear volume becomes dB on top of the layout and that 0% mutes the bus.
func _test_bus_apply(snapshot: Dictionary) -> void:
	var index := AudioServer.get_bus_index(MUSIC_BUS)
	_check(index >= 0, "Music bus exists for the volume test")

	if index < 0:
		return

	var base_db := AudioServer.get_bus_volume_db(index)
	_settings.call("set_bus_volume", MUSIC_BUS, 0.5)
	var half_db := AudioServer.get_bus_volume_db(index)
	_check(
		is_equal_approx(half_db, base_db + linear_to_db(0.5)),
		"50% applies -6 dB on top of the layout volume"
	)
	_check(not AudioServer.is_bus_mute(index), "50% does not mute the bus")

	_settings.call("set_bus_volume", MUSIC_BUS, 0.0)
	_check(AudioServer.is_bus_mute(index), "0% mutes the bus")

	_settings.call("set_bus_volume", MUSIC_BUS, snapshot["music"])
	_check(not AudioServer.is_bus_mute(index), "restoring volume re-enables the bus")


## Checks language switching, the supported list, and rejection of invalid codes.
func _test_language() -> void:
	_check(
		_settings.call("get_supported_languages").size() == 3,
		"three supported languages"
	)
	_check(bool(_settings.call("set_language", "en")), "set_language accepts en")
	_check(TranslationServer.get_locale() == "en", "en locale is applied")
	_check(
		not bool(_settings.call("set_language", "xx")),
		"set_language rejects unsupported locale"
	)
	_check(
		String(_settings.get("language")) == "en",
		"invalid locale does not change the current language"
	)
	_settings.call("set_language", "pt_BR")


## Saves values, alters memory, and reloads from file to prove persistence.
func _test_persistence(snapshot: Dictionary) -> void:
	_settings.call("set_look_sensitivity", 1.5)
	_settings.call("set_invert_y", true)
	_settings.call("set_field_of_view", 82.0)
	_settings.call("set_bus_volume", MUSIC_BUS, 0.42)
	_settings.call("set_language", "es")
	_settings.call("save_settings")

	_settings.call("set_look_sensitivity", 1.0)
	_settings.call("set_invert_y", false)
	_settings.call("set_field_of_view", 75.0)
	_settings.call("set_bus_volume", MUSIC_BUS, 1.0)
	_settings.call("set_language", "pt_BR")

	_settings.call("load_settings")

	_check(
		is_equal_approx(float(_settings.get("look_sensitivity")), 1.5),
		"persistence restores sensitivity"
	)
	_check(bool(_settings.get("invert_y")), "persistence restores Y inversion")
	_check(
		is_equal_approx(float(_settings.get("field_of_view")), 82.0),
		"persistence restores FOV"
	)
	_check(
		is_equal_approx(float(_settings.call("get_bus_volume", MUSIC_BUS)), 0.42),
		"persistence restores bus volume"
	)
	_check(
		String(_settings.get("language")) == "es",
		"persistence restores language"
	)
	_check(TranslationServer.get_locale() == "es", "load_settings applies the language")

	_settings.call("reset_defaults")
	_check(
		is_equal_approx(float(_settings.get("look_sensitivity")), 1.0)
		and is_equal_approx(float(_settings.get("field_of_view")), 75.0)
		and not bool(_settings.get("invert_y")),
		"reset restores input/camera defaults"
	)
	_check(
		is_equal_approx(float(_settings.call("get_bus_volume", MUSIC_BUS)), 1.0),
		"reset restores default volume"
	)
	_check(
		String(_settings.get("language")) == "en",
		"reset restores default language"
	)

	_restore(snapshot)
	await process_frame


## Instantiates the options scene, checks constructed controls and open/close.
func _test_options_scene() -> void:
	var packed := load(OPTIONS_SCENE) as PackedScene
	_check(packed != null, "options_menu.tscn loads")

	if packed == null:
		return

	var options := packed.instantiate()
	root.add_child(options)
	await process_frame

	var audio_rows := options.get_node_or_null("%AudioRows") as VBoxContainer
	var controls_rows := options.get_node_or_null("%ControlsRows") as VBoxContainer
	var accessibility_rows := options.get_node_or_null("%AccessibilityRows") as VBoxContainer
	_check(audio_rows != null, "audio tab exists")
	_check(audio_rows != null and audio_rows.get_child_count() == 8, "8 audio controls")
	_check(
		controls_rows != null and controls_rows.get_child_count() == 8,
		"8 remappable actions"
	)

	var first_control_row: HBoxContainer = null

	if controls_rows != null:
		first_control_row = controls_rows.get_child(0) as HBoxContainer

	_check(first_control_row != null, "control row exists")
	_check(
		first_control_row != null and first_control_row.get_child_count() == 3,
		"control row has action, keyboard, and gamepad"
	)
	_check(
		accessibility_rows != null and accessibility_rows.get_child_count() == 5,
		"5 accessibility controls"
	)

	var language_option := options.get_node_or_null("%LanguageOption") as OptionButton
	_check(language_option != null, "language selector exists")
	_check(
		language_option != null and language_option.item_count == 4,
		"language selector has automatic + 3 languages"
	)

	options.call("_on_language_selected", 1)
	_check(
		String(_settings.get("language")) == "en",
		"selector switches language to en"
	)
	_check(TranslationServer.get_locale() == "en", "selector applies en locale")
	options.call("_on_language_selected", 2)

	var closed := [false]
	options.closed.connect(func() -> void: closed[0] = true)

	_check(not options.visible, "panel starts hidden")
	options.call("open")
	_check(options.visible, "open shows the panel")

	options.call("close")
	_check(not options.visible, "close hides the panel")
	_check(closed[0], "close emits closed signal")

	options.queue_free()
	await process_frame


func _on_changed() -> void:
	_changed_count += 1


## Exits when the autoload does not exist (installation failure).
func _finish() -> void:
	quit(1)


## Records the result; failures use push_error to appear in the runner log.
func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
		return

	_failed = true
	push_error("FAIL: " + message)

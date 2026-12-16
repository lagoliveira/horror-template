extends Node
## Persistent player preferences (S1-08, expanded in S1-10).
##
## Centralizes per-bus volume, look sensitivity, Y-axis inversion, FOV, and the
## accessibility options: text scale, reduced motion, narration subtitles, sound
## captions, gamepad haptics, and remapping of the main keys. Applies volumes to
## the AudioServer, keys to the InputMap, and scale to the UI tree; the remaining
## values are queried by the camera, the lore reader, the HUD, and the
## SettingsManager itself when vibrating the controller.
##
## Persists to `user://settings.cfg`; volumes are linear multipliers over the
## volume defined in `default_bus_layout.tres`, so changing the layout does not
## erase the player's adjustment.
##
## Autoload: SettingsManager. Does not store gameplay state and does not alter
## scenes.

signal changed

const SETTINGS_PATH := "user://settings.cfg"
const SECTION_AUDIO := "audio"
const SECTION_INPUT := "input"
const SECTION_CAMERA := "camera"
const SECTION_ACCESSIBILITY := "accessibility"
const SECTION_UI := "ui"

## Buses with volume control exposed in the menu.
const BUS_NAMES: Array[StringName] = [&"Master", &"Music", &"SFX", &"UI", &"Ambience"]

const MIN_VOLUME := 0.0
const MAX_VOLUME := 1.0
const MUTE_THRESHOLD := 0.001
const MIN_LOOK_SENSITIVITY := 0.25
const MAX_LOOK_SENSITIVITY := 3.0
const MIN_FOV := 60.0
const MAX_FOV := 100.0

const DEFAULT_LOOK_SENSITIVITY := 1.0
const DEFAULT_INVERT_Y := false
const DEFAULT_FOV := 75.0

## UI text scale: 100% to 150% (S1-10).
const MIN_TEXT_SCALE := 1.0
const MAX_TEXT_SCALE := 1.5
const DEFAULT_TEXT_SCALE := 1.0
const DEFAULT_REDUCE_MOTION := false
const DEFAULT_SUBTITLES := true
## Non-verbal sound captions in the HUD (doors, creaks, knocks).
const DEFAULT_SOUND_CAPTIONS := true
## Short vibration on gameplay events when a gamepad is connected.
const DEFAULT_HAPTICS := true

## Interface language. Empty means automatic (system locale).
const DEFAULT_LANGUAGE := "en"
const SUPPORTED_LANGUAGES: Array[String] = ["en", "pt_BR", "es"]

## Actions with a key remappable by the menu. Pause and zoom remain fixed.
const BINDABLE_ACTIONS: Array[StringName] = [
	&"move_forward",
	&"move_backward",
	&"move_left",
	&"move_right",
	&"run",
	&"interact",
	&"flashlight",
	&"check_status",
]

## Default template keys. They serve as fallback and as the base for "Restore".
const DEFAULT_KEY_BINDINGS := {
	&"move_forward": KEY_W,
	&"move_backward": KEY_S,
	&"move_left": KEY_A,
	&"move_right": KEY_D,
	&"run": KEY_SHIFT,
	&"interact": KEY_E,
	&"flashlight": KEY_F,
	&"check_status": KEY_T,
}

## Default gamepad buttons per action. Analog axes (sticks and triggers)
## remain fixed in the InputMap; only buttons are remappable.
const DEFAULT_JOYPAD_BINDINGS := {
	&"move_forward": JOY_BUTTON_DPAD_UP,
	&"move_backward": JOY_BUTTON_DPAD_DOWN,
	&"move_left": JOY_BUTTON_DPAD_LEFT,
	&"move_right": JOY_BUTTON_DPAD_RIGHT,
	&"run": JOY_BUTTON_LEFT_SHOULDER,
	&"interact": JOY_BUTTON_X,
	&"flashlight": JOY_BUTTON_Y,
	&"check_status": JOY_BUTTON_B,
}

## Sentinel for "no gamepad button". Index 0 is the A button, valid.
const NO_JOYPAD_BUTTON := -1

## Short labels for the most common buttons; unknown buttons use "GAMEPAD_BUTTON_N".
const JOYPAD_BUTTON_LABELS := {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "GAMEPAD_BACK",
	JOY_BUTTON_GUIDE: "GAMEPAD_GUIDE",
	JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad ↑",
	JOY_BUTTON_DPAD_DOWN: "D-pad ↓",
	JOY_BUTTON_DPAD_LEFT: "D-pad ←",
	JOY_BUTTON_DPAD_RIGHT: "D-pad →",
	JOY_BUTTON_MISC1: "GAMEPAD_MISC_1",
	JOY_BUTTON_PADDLE1: "GAMEPAD_PADDLE_1",
	JOY_BUTTON_PADDLE2: "GAMEPAD_PADDLE_2",
	JOY_BUTTON_PADDLE3: "GAMEPAD_PADDLE_3",
	JOY_BUTTON_PADDLE4: "GAMEPAD_PADDLE_4",
	JOY_BUTTON_TOUCHPAD: "GAMEPAD_TOUCHPAD",
}

## Linear multiplier per bus (0..1), applied over the layout volume.
var _bus_volume: Dictionary[StringName, float] = {}
## Base layout volume at boot, before applying preferences.
var _base_db: Dictionary[StringName, float] = {}

## Mouse and analog sensitivity multiplier (1.0 = default).
var look_sensitivity: float = DEFAULT_LOOK_SENSITIVITY
## Inverts the vertical look axis.
var invert_y: bool = DEFAULT_INVERT_Y
## Base camera FOV in degrees.
var field_of_view: float = DEFAULT_FOV

## Scale applied to interface fonts (1.0 = 100%, 1.5 = 150%).
var ui_text_scale: float = DEFAULT_TEXT_SCALE
## Turns off camera bob and shake for comfort.
var reduce_motion: bool = DEFAULT_REDUCE_MOTION
## Shows the transcript when a lore entry has audio narration.
var subtitles_enabled: bool = DEFAULT_SUBTITLES
## Shows non-verbal sound captions in the HUD.
var sound_captions_enabled: bool = DEFAULT_SOUND_CAPTIONS
## Vibrates the gamepad on gameplay events.
var haptics_enabled: bool = DEFAULT_HAPTICS
## Diagnostics: accepted vibration pulses (even without a connected controller).
## Used by smoke tests to verify wiring in headless.
var haptic_pulse_count: int = 0
## Current interface language (locale code; empty = automatic).
var language: String = DEFAULT_LANGUAGE

## Current physical key per remappable action.
var _key_bindings: Dictionary[StringName, int] = {}
## Current gamepad button per remappable action.
var _joypad_bindings: Dictionary[StringName, int] = {}


## Captures the layout reference volume, loads saved preferences, and starts
## applying text scale to controls created after boot.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_capture_base_volumes()
	_key_bindings = _default_bindings()
	_joypad_bindings = _default_joypad_bindings()
	load_settings()
	EventBus.haptic_requested.connect(_on_haptic_requested)
	get_tree().node_added.connect(_on_node_added)


## Stores each bus's original volume and assumes a multiplier of 1.0.
func _capture_base_volumes() -> void:
	for bus in BUS_NAMES:
		var index := AudioServer.get_bus_index(bus)
		_base_db[bus] = AudioServer.get_bus_volume_db(index) if index >= 0 else 0.0
		_bus_volume[bus] = 1.0


## Loads the settings file, sanitizes values, and applies everything. A missing
## or invalid file keeps defaults.
func load_settings() -> void:
	var config := ConfigFile.new()

	if config.load(SETTINGS_PATH) != OK:
		_key_bindings = _default_bindings()
		_joypad_bindings = _default_joypad_bindings()
		language = DEFAULT_LANGUAGE
		_apply_language()
		apply_all()
		return

	for bus in BUS_NAMES:
		var key := String(bus).to_lower()
		_bus_volume[bus] = clampf(
			float(config.get_value(SECTION_AUDIO, key, 1.0)),
			MIN_VOLUME,
			MAX_VOLUME
		)

	look_sensitivity = clampf(
		float(config.get_value(SECTION_INPUT, "look_sensitivity", DEFAULT_LOOK_SENSITIVITY)),
		MIN_LOOK_SENSITIVITY,
		MAX_LOOK_SENSITIVITY
	)
	invert_y = bool(config.get_value(SECTION_INPUT, "invert_y", DEFAULT_INVERT_Y))
	field_of_view = clampf(
		float(config.get_value(SECTION_CAMERA, "fov", DEFAULT_FOV)),
		MIN_FOV,
		MAX_FOV
	)

	ui_text_scale = clampf(
		float(config.get_value(SECTION_ACCESSIBILITY, "text_scale", DEFAULT_TEXT_SCALE)),
		MIN_TEXT_SCALE,
		MAX_TEXT_SCALE
	)
	reduce_motion = bool(
		config.get_value(SECTION_ACCESSIBILITY, "reduce_motion", DEFAULT_REDUCE_MOTION)
	)
	subtitles_enabled = bool(
		config.get_value(SECTION_ACCESSIBILITY, "subtitles", DEFAULT_SUBTITLES)
	)
	sound_captions_enabled = bool(
		config.get_value(
			SECTION_ACCESSIBILITY,
			"sound_captions",
			DEFAULT_SOUND_CAPTIONS
		)
	)
	haptics_enabled = bool(
		config.get_value(SECTION_ACCESSIBILITY, "haptics", DEFAULT_HAPTICS)
	)

	language = String(config.get_value(SECTION_UI, "language", DEFAULT_LANGUAGE))

	if not language.is_empty() and not SUPPORTED_LANGUAGES.has(language):
		language = DEFAULT_LANGUAGE

	_apply_language()

	_read_saved_bindings(config.get_value(SECTION_INPUT, "bindings", {}))
	_read_saved_joypad_bindings(
		config.get_value(SECTION_INPUT, "joypad_bindings", {})
	)
	apply_all()


## Writes the current preferences. Write failures are reported without crashing
## the game; the menu keeps working with the in-memory values.
func save_settings() -> void:
	var config := ConfigFile.new()

	for bus in BUS_NAMES:
		config.set_value(
			SECTION_AUDIO,
			String(bus).to_lower(),
			_bus_volume.get(bus, 1.0)
		)

	config.set_value(SECTION_INPUT, "look_sensitivity", look_sensitivity)
	config.set_value(SECTION_INPUT, "invert_y", invert_y)
	config.set_value(SECTION_INPUT, "bindings", _key_bindings.duplicate())
	config.set_value(
		SECTION_INPUT,
		"joypad_bindings",
		_joypad_bindings.duplicate()
	)
	config.set_value(SECTION_CAMERA, "fov", field_of_view)
	config.set_value(SECTION_ACCESSIBILITY, "text_scale", ui_text_scale)
	config.set_value(SECTION_ACCESSIBILITY, "reduce_motion", reduce_motion)
	config.set_value(SECTION_ACCESSIBILITY, "subtitles", subtitles_enabled)
	config.set_value(
		SECTION_ACCESSIBILITY,
		"sound_captions",
		sound_captions_enabled
	)
	config.set_value(SECTION_ACCESSIBILITY, "haptics", haptics_enabled)
	config.set_value(SECTION_UI, "language", language)

	var error := config.save(SETTINGS_PATH)

	if error != OK:
		push_error("Failed to save settings to %s (error %d)." % [SETTINGS_PATH, error])


## Applies volumes, keys, and text scale. Called at boot and after loading.
func apply_all() -> void:
	for bus in BUS_NAMES:
		_apply_bus_volume(bus)

	_apply_key_bindings()
	_apply_joypad_bindings()
	_apply_text_scale()


## Returns the linear multiplier for the bus (0..1). Unknown bus returns 1.0.
func get_bus_volume(bus: StringName) -> float:
	return _bus_volume.get(bus, 1.0)


## Sets the bus linear volume and applies it to the AudioServer immediately.
func set_bus_volume(bus: StringName, value: float) -> void:
	if not _bus_volume.has(bus):
		return

	var clamped := clampf(value, MIN_VOLUME, MAX_VOLUME)

	if is_equal_approx(_bus_volume[bus], clamped):
		return

	_bus_volume[bus] = clamped
	_apply_bus_volume(bus)
	changed.emit()


## Sets the look sensitivity multiplier, with a safe limit.
func set_look_sensitivity(value: float) -> void:
	var clamped := clampf(value, MIN_LOOK_SENSITIVITY, MAX_LOOK_SENSITIVITY)

	if is_equal_approx(look_sensitivity, clamped):
		return

	look_sensitivity = clamped
	changed.emit()


## Enables/disables vertical look axis inversion.
func set_invert_y(enabled: bool) -> void:
	if invert_y == enabled:
		return

	invert_y = enabled
	changed.emit()


## Sets the base camera FOV, with a safe limit.
func set_field_of_view(value: float) -> void:
	var clamped := clampf(value, MIN_FOV, MAX_FOV)

	if is_equal_approx(field_of_view, clamped):
		return

	field_of_view = clamped
	changed.emit()


## Sets the interface font scale (1.0 to 1.5) and reapplies it to the tree.
func set_text_scale(value: float) -> void:
	var clamped := clampf(value, MIN_TEXT_SCALE, MAX_TEXT_SCALE)

	if is_equal_approx(ui_text_scale, clamped):
		return

	ui_text_scale = clamped
	_apply_text_scale()
	changed.emit()


## Enables/disables camera bob/shake reduction.
func set_reduce_motion(enabled: bool) -> void:
	if reduce_motion == enabled:
		return

	reduce_motion = enabled
	changed.emit()


## Enables/disables narration subtitles in the lore reader.
func set_subtitles_enabled(enabled: bool) -> void:
	if subtitles_enabled == enabled:
		return

	subtitles_enabled = enabled
	changed.emit()


## Enables/disables non-verbal sound captions in the HUD.
func set_sound_captions_enabled(enabled: bool) -> void:
	if sound_captions_enabled == enabled:
		return

	sound_captions_enabled = enabled
	changed.emit()


## Enables/disables gamepad vibration.
func set_haptics_enabled(enabled: bool) -> void:
	if haptics_enabled == enabled:
		return

	haptics_enabled = enabled
	changed.emit()


## Executes a short pulse on all connected controllers when the preference is
## enabled. Without a gamepad the request is counted but produces no physical effect.
func _on_haptic_requested(weak: float, strong: float, duration: float) -> void:
	if not haptics_enabled or duration <= 0.0:
		return

	haptic_pulse_count += 1
	var weak_magnitude := clampf(weak, 0.0, 1.0)
	var strong_magnitude := clampf(strong, 0.0, 1.0)

	for device in Input.get_connected_joypads():
		Input.start_joy_vibration(
			device,
			weak_magnitude,
			strong_magnitude,
			duration
		)


## Returns a copy of the supported locales (translation codes).
func get_supported_languages() -> Array[String]:
	return SUPPORTED_LANGUAGES.duplicate()


## Changes the interface language. Empty code means automatic (system).
## Returns false for an unsupported code, without changing the current language.
func set_language(code: String) -> bool:
	if not code.is_empty() and not SUPPORTED_LANGUAGES.has(code):
		return false

	if language == code:
		return true

	language = code
	_apply_language()
	changed.emit()
	return true


## Applies the language to the TranslationServer. In automatic mode, resolves the
## system locale to one of the supported languages and uses en as the last resort.
func _apply_language() -> void:
	TranslationServer.set_locale(
		language if not language.is_empty() else _system_locale()
	)


## Maps the system locale to the closest supported variant.
func _system_locale() -> String:
	var locale := OS.get_locale()

	if locale.begins_with("pt"):
		return "pt_BR"

	if locale.begins_with("es"):
		return "es"

	if locale.begins_with("en"):
		return "en"

	return DEFAULT_LANGUAGE


## Returns the physical key for the action, or 0 when the action is not remappable.
func get_key_binding(action: StringName) -> int:
	return int(_key_bindings.get(action, 0))


## Returns the readable name of the current key (e.g. "W", "Shift").
func get_key_binding_label(action: StringName) -> String:
	var key := get_key_binding(action)

	if key == 0:
		return "—"

	return OS.get_keycode_string(key)


## Remaps an action's key. If the key already belongs to another remappable
## action, the two swap keys. Returns false for an invalid action/key.
func set_key_binding(action: StringName, key: int) -> bool:
	if not _key_bindings.has(action) or key == 0:
		return false

	if _key_bindings[action] == key:
		return true

	var previous: int = _key_bindings[action]

	for other in BINDABLE_ACTIONS:
		if other != action and _key_bindings.get(other, 0) == key:
			_key_bindings[other] = previous
			break

	_key_bindings[action] = key
	_apply_key_bindings()
	changed.emit()
	return true


## Restores the default keys without saving; the caller decides when to save.
func reset_key_bindings() -> void:
	_key_bindings = _default_bindings()
	_apply_key_bindings()
	changed.emit()


## Returns the action's gamepad button, or -1 when there is no button.
func get_joypad_binding(action: StringName) -> int:
	return int(_joypad_bindings.get(action, NO_JOYPAD_BUTTON))


## Returns the short label for the gamepad button (e.g. "A", "D-pad ↑").
func get_joypad_binding_label(action: StringName) -> String:
	var button := get_joypad_binding(action)

	if button < 0:
		return "—"

	var label: String = String(JOYPAD_BUTTON_LABELS.get(button, ""))

	if label.is_empty():
		return tr("GAMEPAD_BUTTON_N") % button

	return tr(label)


## Remaps an action's gamepad button. If the button already belongs to another
## remappable action, the two swap buttons. Returns false for an invalid action/button.
func set_joypad_binding(action: StringName, button: int) -> bool:
	if not _joypad_bindings.has(action) or button < 0:
		return false

	if _joypad_bindings[action] == button:
		return true

	var previous: int = _joypad_bindings[action]

	for other in BINDABLE_ACTIONS:
		if other != action and _joypad_bindings.get(other, NO_JOYPAD_BUTTON) == button:
			_joypad_bindings[other] = previous
			break

	_joypad_bindings[action] = button
	_apply_joypad_bindings()
	changed.emit()
	return true


## Restores the default gamepad buttons without saving.
func reset_joypad_bindings() -> void:
	_joypad_bindings = _default_joypad_bindings()
	_apply_joypad_bindings()
	changed.emit()


## Restores all defaults, applies them, and saves.
func reset_defaults() -> void:
	for bus in BUS_NAMES:
		_bus_volume[bus] = 1.0

	look_sensitivity = DEFAULT_LOOK_SENSITIVITY
	invert_y = DEFAULT_INVERT_Y
	field_of_view = DEFAULT_FOV
	ui_text_scale = DEFAULT_TEXT_SCALE
	reduce_motion = DEFAULT_REDUCE_MOTION
	subtitles_enabled = DEFAULT_SUBTITLES
	sound_captions_enabled = DEFAULT_SOUND_CAPTIONS
	haptics_enabled = DEFAULT_HAPTICS
	language = DEFAULT_LANGUAGE
	_apply_language()
	_key_bindings = _default_bindings()
	_joypad_bindings = _default_joypad_bindings()

	apply_all()
	save_settings()
	changed.emit()


## Converts the multiplier to dB over the layout volume; 0 becomes a real mute.
func _apply_bus_volume(bus: StringName) -> void:
	var index := AudioServer.get_bus_index(bus)

	if index < 0:
		return

	var value: float = _bus_volume.get(bus, 1.0)
	AudioServer.set_bus_mute(index, value <= MUTE_THRESHOLD)
	AudioServer.set_bus_volume_db(
		index,
		_base_db.get(bus, 0.0) + linear_to_db(maxf(value, MUTE_THRESHOLD))
	)


## Typed copy of the defaults; avoids untyped Dictionary implicit conversion.
func _default_bindings() -> Dictionary[StringName, int]:
	var bindings: Dictionary[StringName, int] = {}

	for action in DEFAULT_KEY_BINDINGS:
		bindings[action] = int(DEFAULT_KEY_BINDINGS[action])

	return bindings


## Typed copy of the default gamepad buttons.
func _default_joypad_bindings() -> Dictionary[StringName, int]:
	var bindings: Dictionary[StringName, int] = {}

	for action in DEFAULT_JOYPAD_BINDINGS:
		bindings[action] = int(DEFAULT_JOYPAD_BINDINGS[action])

	return bindings


## Normalizes the saved dictionary (String or StringName keys) to the known
## actions, keeping the default when the value is invalid.
func _read_saved_bindings(value: Variant) -> void:
	var saved: Dictionary = value if value is Dictionary else {}

	for action in BINDABLE_ACTIONS:
		var default_key: int = int(DEFAULT_KEY_BINDINGS.get(action, 0))
		var key := int(saved.get(action, saved.get(String(action), default_key)))

		_key_bindings[action] = key if key != 0 else default_key


## Normalizes saved gamepad buttons, keeping the default when invalid.
func _read_saved_joypad_bindings(value: Variant) -> void:
	var saved: Dictionary = value if value is Dictionary else {}

	for action in BINDABLE_ACTIONS:
		var default_button: int = int(
			DEFAULT_JOYPAD_BINDINGS.get(action, NO_JOYPAD_BUTTON)
		)
		var button := int(
			saved.get(action, saved.get(String(action), default_button))
		)

		_joypad_bindings[action] = button if button >= 0 else default_button


## Replaces only keyboard events for each action, preserving gamepad and mouse.
func _apply_key_bindings() -> void:
	for action in BINDABLE_ACTIONS:
		var key := get_key_binding(action)

		if key == 0 or not InputMap.has_action(action):
			continue

		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				InputMap.action_erase_event(action, event)

		var key_event := InputEventKey.new()
		key_event.physical_keycode = key
		InputMap.action_add_event(action, key_event)


## Replaces only gamepad button events, preserving analog axes, keyboard, and
## mouse.
func _apply_joypad_bindings() -> void:
	for action in BINDABLE_ACTIONS:
		var button := get_joypad_binding(action)

		if button < 0 or not InputMap.has_action(action):
			continue

		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadButton:
				InputMap.action_erase_event(action, event)

		var button_event := InputEventJoypadButton.new()
		button_event.button_index = button
		InputMap.action_add_event(action, button_event)


## Applies text scale to the current tree and the global fallback.
func _apply_text_scale() -> void:
	UIScale.apply_tree(get_tree().root, ui_text_scale)


## Applies scale to controls that enter the tree after boot (menus instantiated
## on demand, rows created at runtime).
func _on_node_added(node: Node) -> void:
	if node is Control:
		UIScale.apply_control(node as Control, ui_text_scale)

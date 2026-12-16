extends SceneTree
## Smoke test for base accessibility (S1-10).
##
## Run with:
##   godot --headless --path . --script res://tests/accessibility_smoke.gd
##
## Covers: text scale limits and application to controls, persistence of
## scale/reduce motion/subtitles, remapping of keys and gamepad buttons
## (including swap on conflict), and the lore reader with narration +
## subtitles. Saves and restores the player snapshot so it doesn't contaminate
## real sessions.

const LORE_READER_SCENE := "res://scenes/ui/lore_reader.tscn"
const OPTIONS_SCENE := "res://scenes/ui/options_menu.tscn"
const HUD_SCENE := "res://scenes/ui/hud.tscn"
const NARRATION_STREAM := "res://assets/audio/ui/ui_confirm.wav"

const ACTIONS: Array[StringName] = [
	&"move_forward",
	&"move_backward",
	&"move_left",
	&"move_right",
	&"run",
	&"interact",
	&"flashlight",
	&"check_status",
]

var _settings: Node
var _item_manager: Node
var _event_bus: Node
var _failed: bool = false
var _changed_count: int = 0


func _initialize() -> void:
	_settings = root.get_node_or_null("SettingsManager")
	_item_manager = root.get_node_or_null("ItemManager")
	_event_bus = root.get_node_or_null("EventBus")
	_check(_settings != null, "SettingsManager available")
	_check(_item_manager != null, "ItemManager available")
	_check(_event_bus != null, "EventBus available")

	if _settings == null or _item_manager == null or _event_bus == null:
		quit(1)
		return

	_settings.changed.connect(_on_changed)
	_run()


func _run() -> void:
	await process_frame

	var snapshot := _snapshot()
	# Capture labels are translated; fixes en during the assertions.
	_settings.call("set_language", "en")
	_test_text_scale_limits(snapshot)
	await _test_text_scale_application()
	_test_key_binding()
	_test_joypad_binding()
	_test_persistence(snapshot)
	await _test_options_joypad_capture()
	await _test_caption_and_haptics()
	await _test_lore_subtitles()
	_restore(snapshot)

	await process_frame

	if _failed:
		quit(1)
		return

	print("OK: accessibility S1-10 validated")
	quit(0)


## Stores current scales, toggles, and bindings for restore at the end.
func _snapshot() -> Dictionary:
	var key_bindings := {}
	var joypad_bindings := {}

	for action in ACTIONS:
		key_bindings[action] = int(_settings.call("get_key_binding", action))
		joypad_bindings[action] = int(
			_settings.call("get_joypad_binding", action)
		)

	return {
		"text_scale": float(_settings.get("ui_text_scale")),
		"reduce_motion": bool(_settings.get("reduce_motion")),
		"subtitles": bool(_settings.get("subtitles_enabled")),
		"sound_captions": bool(_settings.get("sound_captions_enabled")),
		"haptics": bool(_settings.get("haptics_enabled")),
		"language": String(_settings.get("language")),
		"bindings": key_bindings,
		"joypad_bindings": joypad_bindings,
	}


## Restores the snapshot and saves, leaving the user file as it was.
func _restore(snapshot: Dictionary) -> void:
	_settings.call("set_text_scale", snapshot["text_scale"])
	_settings.call("set_reduce_motion", snapshot["reduce_motion"])
	_settings.call("set_subtitles_enabled", snapshot["subtitles"])
	_settings.call("set_sound_captions_enabled", snapshot["sound_captions"])
	_settings.call("set_haptics_enabled", snapshot["haptics"])
	_settings.call("set_language", snapshot["language"])
	_apply_bindings(snapshot["bindings"])
	_apply_joypad_bindings(snapshot["joypad_bindings"])
	_settings.call("save_settings")


func _apply_bindings(bindings: Dictionary) -> void:
	for action in ACTIONS:
		_settings.call("set_key_binding", action, int(bindings[action]))


func _apply_joypad_bindings(bindings: Dictionary) -> void:
	for action in ACTIONS:
		_settings.call("set_joypad_binding", action, int(bindings[action]))


## Checks text scale limits and the changed signal.
func _test_text_scale_limits(_snapshot: Dictionary) -> void:
	_changed_count = 0
	_settings.call("set_text_scale", 9.0)
	_check(
		is_equal_approx(float(_settings.get("ui_text_scale")), 1.5),
		"text scale above the maximum is clamped to 150%"
	)
	_settings.call("set_text_scale", 0.1)
	_check(
		is_equal_approx(float(_settings.get("ui_text_scale")), 1.0),
		"text scale below the minimum is clamped to 100%"
	)
	_check(_changed_count > 0, "text scale emits changed")


## Checks that scale multiplies the base font without accumulating on reapplication.
func _test_text_scale_application() -> void:
	_settings.call("set_text_scale", 1.5)

	var label := Label.new()
	label.add_theme_font_size_override("font_size", 20)
	root.add_child(label)
	await process_frame

	_check(
		label.get_theme_font_size("font_size") == 30,
		"150% turns font 20 into 30"
	)

	_settings.call("set_text_scale", 1.0)
	await process_frame
	_check(
		label.get_theme_font_size("font_size") == 20,
		"returning to 100% restores the base font without accumulating"
	)

	label.queue_free()
	await process_frame


## Checks remapping, swap on conflict, and restoring default keys.
func _test_key_binding() -> void:
	_settings.call("reset_key_bindings")
	_check(
		int(_settings.call("get_key_binding", &"move_forward")) == KEY_W,
		"forward starts on W"
	)
	_check(
		String(_settings.call("get_key_binding_label", &"move_forward")) == "W",
		"key label shows W"
	)

	_check(
		bool(_settings.call("set_key_binding", &"move_forward", KEY_Q)),
		"remap forward to Q"
	)
	_check(_has_key_event(&"move_forward", KEY_Q), "InputMap receives Q on forward")
	_check(not _has_key_event(&"move_forward", KEY_W), "InputMap removes W from forward")

	# Q already belongs to forward; mapping backward to Q swaps the two.
	_settings.call("set_key_binding", &"move_backward", KEY_Q)
	_check(
		int(_settings.call("get_key_binding", &"move_forward")) == KEY_S,
		"conflict swaps forward to S (backward's old key)"
	)
	_check(
		int(_settings.call("get_key_binding", &"move_backward")) == KEY_Q,
		"backward receives Q on conflict"
	)

	_settings.call("reset_key_bindings")
	_check(
		int(_settings.call("get_key_binding", &"move_forward")) == KEY_W
		and int(_settings.call("get_key_binding", &"move_backward")) == KEY_S,
		"restoring keys returns W/S"
	)


## Checks gamepad button remapping, swap on conflict, reset, and
## preservation of analog axes.
func _test_joypad_binding() -> void:
	_settings.call("reset_joypad_bindings")
	_check(
		int(_settings.call("get_joypad_binding", &"move_forward")) == JOY_BUTTON_DPAD_UP,
		"forward starts on D-pad ↑"
	)
	_check(
		String(_settings.call("get_joypad_binding_label", &"move_forward")) == "D-pad ↑",
		"button label shows D-pad ↑"
	)
	_check(
		int(_settings.call("get_joypad_binding", &"interact")) == JOY_BUTTON_X
		and String(_settings.call("get_joypad_binding_label", &"interact")) == "X",
		"interact starts on X button"
	)
	_check(
		bool(_settings.call("set_joypad_binding", &"move_forward", JOY_BUTTON_A)),
		"remap forward to A"
	)
	_check(
		_has_joypad_button_event(&"move_forward", JOY_BUTTON_A),
		"InputMap accepts A button on forward"
	)
	_check(
		String(_settings.call("get_joypad_binding_label", &"move_forward")) == "A",
		"zero index label shows A"
	)
	_settings.call("reset_joypad_bindings")

	_check(
		bool(_settings.call("set_joypad_binding", &"move_forward", JOY_BUTTON_RIGHT_SHOULDER)),
		"remap forward to RB"
	)
	_check(
		_has_joypad_button_event(&"move_forward", JOY_BUTTON_RIGHT_SHOULDER),
		"InputMap receives RB on forward"
	)
	_check(
		not _has_joypad_button_event(&"move_forward", JOY_BUTTON_DPAD_UP),
		"InputMap removes D-pad ↑ from forward"
	)
	_check(
		_has_joypad_motion_event(&"move_forward", 1, -1.0),
		"remapping a button preserves forward's analog stick"
	)

	# RB already belongs to forward; mapping backward to RB swaps the two.
	_settings.call("set_joypad_binding", &"move_backward", JOY_BUTTON_RIGHT_SHOULDER)
	_check(
		int(_settings.call("get_joypad_binding", &"move_forward")) == JOY_BUTTON_DPAD_DOWN,
		"conflict swaps forward to D-pad ↓ (backward's old button)"
	)
	_check(
		int(_settings.call("get_joypad_binding", &"move_backward")) == JOY_BUTTON_RIGHT_SHOULDER,
		"backward receives RB on conflict"
	)

	_settings.call("reset_joypad_bindings")
	_check(
		int(_settings.call("get_joypad_binding", &"move_forward")) == JOY_BUTTON_DPAD_UP
		and int(_settings.call("get_joypad_binding", &"move_backward")) == JOY_BUTTON_DPAD_DOWN,
		"restoring buttons returns D-pad ↑/↓"
	)


## Saves accessibility + keys + buttons, alters memory, and reloads.
func _test_persistence(_snapshot: Dictionary) -> void:
	_settings.call("set_text_scale", 1.25)
	_settings.call("set_reduce_motion", true)
	_settings.call("set_subtitles_enabled", false)
	_settings.call("set_sound_captions_enabled", false)
	_settings.call("set_haptics_enabled", false)
	_settings.call("set_key_binding", &"move_forward", KEY_Q)
	_settings.call("set_joypad_binding", &"move_forward", JOY_BUTTON_RIGHT_SHOULDER)
	_settings.call("save_settings")

	_settings.call("set_text_scale", 1.0)
	_settings.call("set_reduce_motion", false)
	_settings.call("set_subtitles_enabled", true)
	_settings.call("set_sound_captions_enabled", true)
	_settings.call("set_haptics_enabled", true)
	_settings.call("set_key_binding", &"move_forward", KEY_W)
	_settings.call("set_joypad_binding", &"move_forward", JOY_BUTTON_DPAD_UP)

	_settings.call("load_settings")

	_check(
		is_equal_approx(float(_settings.get("ui_text_scale")), 1.25),
		"persistence restores text scale"
	)
	_check(bool(_settings.get("reduce_motion")), "persistence restores reduce motion")
	_check(
		not bool(_settings.get("subtitles_enabled")),
		"persistence restores subtitles off"
	)
	_check(
		not bool(_settings.get("sound_captions_enabled")),
		"persistence restores sound captions off"
	)
	_check(
		not bool(_settings.get("haptics_enabled")),
		"persistence restores haptics off"
	)
	_check(
		int(_settings.call("get_key_binding", &"move_forward")) == KEY_Q,
		"persistence restores remapped key"
	)
	_check(
		int(_settings.call("get_joypad_binding", &"move_forward")) == JOY_BUTTON_RIGHT_SHOULDER,
		"persistence restores gamepad button"
	)


## Checks menu capture: clicking Gamepad and pressing RB records the button.
func _test_options_joypad_capture() -> void:
	var packed := load(OPTIONS_SCENE) as PackedScene
	_check(packed != null, "options_menu.tscn loads for capture")

	if packed == null:
		return

	var options := packed.instantiate()
	root.add_child(options)
	_settings.call("set_joypad_binding", &"move_forward", JOY_BUTTON_DPAD_UP)
	await process_frame
	options.call("open")
	await process_frame

	var buttons: Dictionary = options.get("_joypad_buttons")
	var button := buttons.get(&"move_forward") as Button
	_check(button != null, "forward gamepad button exists")
	_check(
		options.get_node_or_null("%ControlsHeader") != null,
		"keyboard/gamepad header exists"
	)
	var captions_check := options.get("_sound_captions_check") as CheckButton
	var haptics_check := options.get("_haptics_check") as CheckButton
	_check(
		captions_check != null and haptics_check != null,
		"sound captions and haptics options exist"
	)

	if captions_check != null:
		options.call("_on_sound_captions_toggled", true)
		_check(
			bool(_settings.get("sound_captions_enabled")),
			"sound captions checkbox turns on the preference"
		)

	if haptics_check != null:
		options.call("_on_haptics_toggled", true)
		_check(
			bool(_settings.get("haptics_enabled")),
			"haptics checkbox turns on the preference"
		)

	if button == null:
		options.call("close")
		options.queue_free()
		await process_frame
		return

	options.call("_on_joypad_bind_pressed", &"move_forward", button)
	_check(button.text == "Press...", "button enters capture mode")
	# The handler ignores events right after the click; in the test, zero the guard
	# so it doesn't depend on real time between headless mode frames.
	options.set("_capture_started_msec", 0)

	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_RIGHT_SHOULDER
	press.pressed = true
	press.device = 0
	options.call("_handle_joypad_capture", press)
	await process_frame

	_check(
		int(_settings.call("get_joypad_binding", &"move_forward"))
		== JOY_BUTTON_RIGHT_SHOULDER,
		"menu capture records the gamepad button"
	)
	_check(button.text == "RB", "menu button shows RB after capture")

	options.call("close")
	options.queue_free()
	await process_frame


## Checks sound captions on the HUD and the haptics preference.
func _test_caption_and_haptics() -> void:
	var packed := load(HUD_SCENE) as PackedScene
	_check(packed != null, "hud.tscn loads for sound captions")

	if packed == null:
		return

	var hud := packed.instantiate()
	root.add_child(hud)
	await process_frame
	hud.visible = true
	_settings.call("set_sound_captions_enabled", true)

	var panel := hud.get_node_or_null("%CaptionPanel") as PanelContainer
	var label := hud.get_node_or_null("%CaptionLabel") as Label
	_check(panel != null and label != null, "caption panel and label exist")

	_event_bus.emit_signal(
		"caption_requested",
		&"CAPTION_SIGNATURE_OPEN",
		1.0
	)
	await process_frame
	_check(panel != null and panel.visible, "sound caption appears on the HUD")
	_check(
		label != null and label.text == tr("CAPTION_SIGNATURE_OPEN"),
		"caption resolves the key in the current language"
	)

	_event_bus.emit_signal(
		"caption_requested",
		&"CAPTION_SIGNATURE_SECOND_BEAT",
		1.0
	)
	var queue: Array = hud.get("_caption_queue")
	_check(queue.size() == 1, "second caption enters the queue")
	hud.call("_on_caption_timeout")
	_check(
		label != null and label.text == tr("CAPTION_SIGNATURE_SECOND_BEAT"),
		"queue advances to the second caption"
	)

	_settings.call("set_sound_captions_enabled", false)
	_check(panel == null or not panel.visible, "turning off captions hides the panel")
	_event_bus.emit_signal(
		"caption_requested",
		&"CAPTION_SIGNATURE_OPEN",
		1.0
	)
	_check(
		panel == null or not panel.visible,
		"caption is ignored with the option off"
	)

	_settings.call("set_haptics_enabled", true)
	_settings.set("haptic_pulse_count", 0)
	_event_bus.emit_signal("haptic_requested", 0.2, 0.5, 0.3)
	_check(
		int(_settings.get("haptic_pulse_count")) == 1,
		"haptics accepted with the option on"
	)
	_settings.call("set_haptics_enabled", false)
	_event_bus.emit_signal("haptic_requested", 0.2, 0.5, 0.3)
	_check(
		int(_settings.get("haptic_pulse_count")) == 1,
		"haptics ignored with the option off"
	)

	_settings.call("set_sound_captions_enabled", true)
	_settings.call("set_haptics_enabled", true)
	hud.queue_free()
	await process_frame


## Checks lore narration and transcript visibility with subtitles on/off.
func _test_lore_subtitles() -> void:
	var packed := load(LORE_READER_SCENE) as PackedScene
	_check(packed != null, "lore_reader.tscn loads")

	if packed == null:
		return

	var reader := packed.instantiate()
	root.add_child(reader)
	await process_frame

	var body := reader.get_node_or_null("%BodyLabel") as RichTextLabel
	var narration := reader.get_node_or_null("NarrationPlayer") as AudioStreamPlayer
	_check(body != null, "lore body exists")
	_check(narration != null, "narration player exists")

	var stream := load(NARRATION_STREAM) as AudioStream
	_check(stream != null, "test stream loads")

	var lore := LoreEntry.new()
	lore.id = &"lore_a11y"
	lore.title = "Accessibility test"
	lore.body = "Narration transcript."
	lore.audio = stream

	_settings.call("set_subtitles_enabled", true)
	reader.call("_show_entry", lore)
	_check(bool(body.get("visible")), "subtitles on shows the transcript")
	_check(narration.stream == stream, "narration uses the LoreEntry audio")

	_settings.call("set_subtitles_enabled", false)
	_check(
		not bool(body.get("visible")),
		"subtitles off hides the lore transcript with audio"
	)

	var text_only := LoreEntry.new()
	text_only.id = &"lore_a11y_text"
	text_only.title = "Text only"
	text_only.body = "Without audio, the text remains visible."
	reader.call("_show_entry", text_only)
	_check(
		bool(body.get("visible")),
		"lore without audio keeps the text even with subtitles off"
	)

	reader.call("close")
	_check(not narration.playing, "closing the reader stops narration")

	reader.queue_free()
	await process_frame
	# Lets the audio server release playback before terminating the process.
	await create_timer(0.2, true).timeout


## Returns true when the action has a keyboard event with the given key.
func _has_key_event(action: StringName, key: int) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and int(event.physical_keycode) == key:
			return true

	return false


## Returns true when the action has a gamepad button with the given index.
func _has_joypad_button_event(action: StringName, button: int) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and int(event.button_index) == button:
			return true

	return false


## Returns true when the action keeps an analog axis with the given value.
func _has_joypad_motion_event(action: StringName, axis: int, axis_value: float) -> bool:
	for event in InputMap.action_get_events(action):
		if not event is InputEventJoypadMotion:
			continue

		if int(event.axis) == axis and is_equal_approx(float(event.axis_value), axis_value):
			return true

	return false


func _on_changed() -> void:
	_changed_count += 1


## Records the result; failures use push_error to appear in the runner log.
func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
		return

	_failed = true
	push_error("FAIL: " + message)

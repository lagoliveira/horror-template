extends SceneTree
## Manual UI flow smoke test (S1-01..S1-03).
##
## Run with:
##   godot --headless --path . --script res://tests/ui_smoke.gd
## Covers boot in MENU, confirmation via interact, new game, pause/resume, lore
## queue, pending ending, and screen visibility. Exits with code 0 on success
## and 1 on the first failure.
##
## Autoloads are accessed via root.get_node() because --script compiles before
## the creation of global singletons; class names (LoreEntry etc.) remain
## available through the project's class cache.

## Fake interaction target: avoids instantiating PickupItem in --script mode,
## where scripts referencing autoloads do not compile before the singletons.
class FakeTarget extends Node:
	var interaction_prompt: String = "Pick up"
	var requires_interaction: bool = true


var _step: int = 0
var _game_manager: Node
var _event_bus: Node
var _item_manager: Node
var _reader: Node
var _pause_menu: Node
var _ending_screen: Node


func _initialize() -> void:
	# Scene texts store the raw key; translation happens on output. Fixing
	# en keeps assertions independent of the machine locale.
	TranslationServer.set_locale("en")
	_game_manager = root.get_node_or_null("GameManager")
	_event_bus = root.get_node_or_null("EventBus")
	_item_manager = root.get_node_or_null("ItemManager")

	_check(_game_manager != null, "GameManager available")
	_check(_event_bus != null, "EventBus available")
	_check(_item_manager != null, "ItemManager available")

	change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _process(_delta: float) -> bool:
	_step += 1

	match _step:
		5:
			_check(_get_state() == &"MENU", "boot enters MENU")
			_check(_interact_mirrors_ui_accept(), "interact is mirrored in ui_accept")
			_check_options_menu(current_scene, "main menu")
			_press_interact()
		10:
			_check(_get_state() == &"RUNNING", "new game enters RUNNING")
			_check(
				current_scene != null
				and current_scene.scene_file_path == "res://scenes/main/game.tscn",
				"game.tscn loaded"
			)
			_pause_menu = current_scene.get_node_or_null("UILayer/PauseMenu")
			_check(_pause_menu != null, "PauseMenu exists")
			_event_bus.emit_signal("pause_requested")
		12:
			_check(_get_state() == &"PAUSED", "pause enters PAUSED")
			_check(_get_pause_reason() == &"menu", "pause reason is menu")
			_check(bool(_pause_menu.get("visible")), "PauseMenu visible when paused")
			_check_options_menu(_pause_menu, "pause")
			_press_interact_gamepad()
		14:
			_check(_get_state() == &"RUNNING", "gamepad interact resumes from pause")
			_setup_lore()
		18:
			_check(_get_state() == &"PAUSED", "lore pauses the game")
			_check(_get_pause_reason() == &"lore", "pause reason is lore")
			_reader = current_scene.get_node_or_null("UILayer/LoreReader")
			_check(_reader != null and bool(_reader.get("visible")), "LoreReader visible")
			_reader.call("close")
		20:
			_check(bool(_reader.get("visible")), "second lore enters the queue")
			_reader.call("close")
		22:
			_check(_get_state() == &"ENDING", "pending ending triggers on resume")
			_ending_screen = current_scene.get_node_or_null("UILayer/EndingScreen")
			_check(
				_ending_screen != null and bool(_ending_screen.get("visible")),
				"EndingScreen visible"
			)
			_game_manager.call("start_new_game")
		28:
			_check(_get_state() == &"RUNNING", "restart from ending returns to RUNNING")
			_check(
				current_scene != null
				and current_scene.scene_file_path == "res://scenes/main/game.tscn",
				"restart reloads game.tscn"
			)
			_check(int(_item_manager.call("get_collected_item_count")) == 0, "restart clears items")
			_check(int(_item_manager.call("get_unlocked_lore_count")) == 0, "restart clears lore")
			_check_hud()
			_test_prompt()
		30:
			_check_prompt_visible()
			_event_bus.emit_signal("interaction_focus_changed", null)
			_event_bus.emit_signal("status_requested")
		32:
			_check_status_visible()
			_event_bus.emit_signal("status_requested")
			_game_manager.call("trigger_game_over", &"smoke")
		34:
			_check(_get_state() == &"GAME_OVER", "trigger_game_over enters GAME_OVER")
			_check_game_over_visible()
			_game_manager.call("go_to_menu")
		38:
			_check(_get_state() == &"MENU", "go_to_menu returns to MENU")
			_check(
				current_scene != null
				and current_scene.scene_file_path == "res://scenes/ui/main_menu.tscn",
				"main_menu.tscn loaded"
			)
			quit(0)

	return false


## Opens and closes the options panel within a screen (menu or pause).
func _check_options_menu(screen: Node, label: String) -> void:
	var options: Node = screen.get_node_or_null("OptionsMenu") if screen != null else null
	_check(options != null, "options panel exists on %s" % label)

	if options == null:
		return

	options.call("open")
	_check(bool(options.get("visible")), "options open on %s" % label)
	options.call("close")
	_check(not bool(options.get("visible")), "options close on %s" % label)


## Checks that the HUD is visible in RUNNING and that the hint uses the
## correct gamepad buttons (B for status and Start for pause).
func _check_hud() -> void:
	var hud: Node = current_scene.get_node_or_null("UILayer/HUD")
	_check(hud != null and bool(hud.get("visible")), "HUD visible in RUNNING")

	if hud == null:
		return

	var hint: Node = hud.get_node_or_null("ControlsHint")
	var hint_text: String = _visible_text(hint)
	_check(
		hint_text.contains("B") and hint_text.contains("Start") and not hint_text.contains("L3"),
		"controls hint shows B and Start on the gamepad"
	)


## Creates a fake target and publishes focus so the HUD builds the prompt. The
## node is freed right after the signal, since the HUD has already copied the
## text to the label.
func _test_prompt() -> void:
	var target := FakeTarget.new()
	_event_bus.emit_signal("interaction_focus_changed", target)
	target.free()


## Checks the contextual prompt's text and visibility.
func _check_prompt_visible() -> void:
	var hud: Node = current_scene.get_node_or_null("UILayer/HUD")
	_check(hud != null, "HUD exists for the prompt")
	var prompt: Node = hud.get_node_or_null("InteractionPrompt")
	_check(prompt != null and bool(prompt.get("visible")), "interaction prompt visible")
	var prompt_text: String = String(prompt.get("text")) if prompt != null else ""
	_check(prompt_text.contains("Pick up"), "prompt contains the item verb")
	_check(
		prompt_text.contains("E / X") and not prompt_text.contains("L3"),
		"prompt shows the gamepad X button"
	)


## Checks the status panel opened by status_requested.
func _check_status_visible() -> void:
	var hud: Node = current_scene.get_node_or_null("UILayer/HUD")
	_check(hud != null, "HUD exists for the status")
	var status: Node = hud.get_node_or_null("StatusPanel")
	_check(status != null and bool(status.get("visible")), "status panel visible")

	var hint: Node = hud.get_node_or_null("StatusPanel/Margin/VBox/Hint")
	var hint_text: String = _visible_text(hint)
	_check(hint_text.contains("B"), "status panel shows the gamepad B button")


## Checks the game over screen after player_died.
func _check_game_over_visible() -> void:
	var screen: Node = current_scene.get_node_or_null("UILayer/GameOverScreen")
	_check(
		screen != null and bool(screen.get("visible")),
		"GameOverScreen visible"
	)


## Registers an item with two lore; the second requires the first and releases an ending.
func _setup_lore() -> void:
	var lore_a := LoreEntry.new()
	lore_a.id = &"smoke_a"
	lore_a.title = "A"
	lore_a.body = "A"

	var lore_b := LoreEntry.new()
	lore_b.id = &"smoke_b"
	lore_b.title = "B"
	lore_b.body = "B"
	lore_b.required_lore_ids.append(&"smoke_a")
	lore_b.ending_id = &"smoke_ending"

	var item := ItemDefinition.new()
	item.id = &"smoke_item"
	item.display_name = "Test item"
	item.lore_entries.append(lore_a)
	item.lore_entries.append(lore_b)

	_item_manager.call("register_item", item)
	_item_manager.call("collect", &"smoke_item")


## Resolves the displayed text of a scene node (which keeps the raw key in text).
func _visible_text(node: Node) -> String:
	if node == null:
		return ""

	return node.atr(String(node.get("text")))


## Reads the global state via dynamic call so it doesn't depend on the
## autoload identifier at compile time.
func _get_state() -> StringName:
	return StringName(_game_manager.call("get_state"))


## Reads the pause reason via dynamic call.
func _get_pause_reason() -> StringName:
	return StringName(_game_manager.call("get_pause_reason"))


## Returns true when all "interact" events are also in "ui_accept", allowing
## menus to be confirmed with E and with the gamepad button.
func _interact_mirrors_ui_accept() -> bool:
	for event in InputMap.action_get_events(&"interact"):
		if not InputMap.action_has_event(&"ui_accept", event):
			return false

	return true


## Physically simulates E to validate that the focused control receives ui_accept.
func _press_interact() -> void:
	var press := InputEventKey.new()
	press.physical_keycode = KEY_E
	press.pressed = true
	Input.parse_input_event(press)

	var release := InputEventKey.new()
	release.physical_keycode = KEY_E
	release.pressed = false
	Input.parse_input_event(release)

	Input.flush_buffered_events()


## Simulates the gamepad interaction button (X/Square) to validate ui_accept.
func _press_interact_gamepad() -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_X
	press.pressed = true
	press.device = 0
	Input.parse_input_event(press)

	var release := InputEventJoypadButton.new()
	release.button_index = JOY_BUTTON_X
	release.pressed = false
	release.device = 0
	Input.parse_input_event(release)

	Input.flush_buffered_events()


## Fails with a clear message when a check does not pass.
func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
		return

	push_error("FAIL: " + message)
	quit(1)

extends SceneTree
## Headless test runner for the template (S1-06).
##
## Run with:
##   godot --headless --path . --script res://tests/runner.gd
##
## Covers unit cases (ItemManager and LevelManager) and integration cases (menu
## boot, new game, queued lore, pending ending, pause/resume, game over, sectors,
## and death/ending triggers). Exits with code 0 when everything passes and 1 if
## any check fails.
##
## Autoloads are accessed via root.get_node() because --script compiles the test
## before the global singletons exist. Class names (ItemDefinition, LoreEntry,
## SectorData, and LevelManager) come from the project's global cache.

const GAME_SCENE := "res://scenes/main/game.tscn"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const SECTOR_01_DATA := "res://resources/levels/sector_01_data.tres"
const ITEM_A := "res://resources/items/item_a.tres"
const ITEM_B := "res://resources/items/item_b.tres"


var _game_manager: Node
var _event_bus: Node
var _item_manager: Node

var _passed: int = 0
var _failed: int = 0
var _case: String = ""

var _item_collected_count: int = 0
var _lore_unlocked_count: int = 0
var _ending_id: StringName = &""


func _initialize() -> void:
	_game_manager = root.get_node_or_null("GameManager")
	_event_bus = root.get_node_or_null("EventBus")
	_item_manager = root.get_node_or_null("ItemManager")

	_check(_game_manager != null, "GameManager available")
	_check(_event_bus != null, "EventBus available")
	_check(_item_manager != null, "ItemManager available")

	if _game_manager == null or _event_bus == null or _item_manager == null:
		_finish()
		return

	_event_bus.connect("item_collected", _on_item_collected)
	_event_bus.connect("lore_unlocked", _on_lore_unlocked)
	_event_bus.connect("ending_requested", _on_ending_requested)
	_run()


## Runs the cases in the order in which they depend on scene state.
func _run() -> void:
	await process_frame

	_case = "unit/resource contracts"
	_test_resource_contracts()

	_case = "unit/ItemManager"
	_test_item_manager_unit()

	_case = "unit/LevelManager"
	_test_level_manager_unit()

	_case = "integration/menu"
	await _test_main_menu_boot()

	_case = "integration/content"
	await _test_content_flow()

	_case = "integration/pause and game over"
	await _test_pause_and_game_over()

	_case = "integration/sectors and triggers"
	await _test_sector_and_triggers()

	_finish()


## Unit: ensures resources have not gone back to exposing reserved fields without
## a consumer (S1-14). The property list is the source of truth for saves and
## for the inspector; keeping the contract lean avoids dead data in derived
## games.
func _test_resource_contracts() -> void:
	var character := CharacterDefinition.new()
	character.character_id = &"teste"
	_check(character.is_valid(), "minimal CharacterDefinition is valid")

	var character_props := _property_names(character)
	_check(not character_props.has("stats"), "CharacterDefinition without orphaned stats")
	_check(not character_props.has("stamina"), "CharacterDefinition without orphaned stamina")
	_check(
		not character_props.has("input_profile"),
		"CharacterDefinition without orphaned input_profile"
	)
	_check(
		not character_props.has("camera_mode"),
		"CharacterDefinition without orphaned camera_mode"
	)
	_check(character_props.has("movement"), "CharacterDefinition keeps movement")

	var item := ItemDefinition.new()
	item.id = &"item_teste"
	_check(item.is_valid(), "minimal ItemDefinition is valid")
	_check(
		not _property_names(item).has("effects"),
		"ItemDefinition without orphaned effects"
	)


## Names of an object's exported/script properties, excluding Node internals.
func _property_names(object: Object) -> PackedStringArray:
	var names := PackedStringArray()

	for property in object.get_property_list():
		var name: String = property["name"]

		if name.begins_with("_") or name.contains("/"):
			continue

		names.append(name)

	return names


## Unit: registration, idempotent collection, lore unlocking, completion, and
## ending readiness using the real demo resources.
func _test_item_manager_unit() -> void:
	_item_manager.call("reset_session")
	_item_collected_count = 0
	_lore_unlocked_count = 0

	var item_a := load(ITEM_A) as ItemDefinition
	var item_b := load(ITEM_B) as ItemDefinition
	_check(item_a != null, "item_a loads")
	_check(item_b != null, "item_b loads")

	if item_a == null or item_b == null:
		return

	_item_manager.call("register_item", item_a)
	_item_manager.call("register_item", item_b)

	_check(int(_item_manager.call("get_registered_item_count")) == 2, "2 items registered")
	_check(int(_item_manager.call("get_registered_lore_count")) == 2, "2 lore registered")
	_check(_item_manager.call("get_item", &"item_a") != null, "lookup for item_a")
	_check(_item_manager.call("get_lore_entry", &"lore_a") != null, "lookup for lore_a")
	_check(_item_manager.call("get_item", &"ausente") == null, "missing lookup returns null")

	_check(
		not bool(_item_manager.call("is_lore_complete", &"lore_b")),
		"lore_b does not complete before lore_a"
	)

	_check(bool(_item_manager.call("collect", &"item_a")), "first collect of A returns true")
	_check(int(_item_manager.call("get_collected_item_count")) == 1, "A counts 1 collected item")
	_check(_item_collected_count == 1, "A emits item_collected once")
	_check(bool(_item_manager.call("has_lore", &"lore_a")), "A unlocks lore_a")
	_check(_lore_unlocked_count == 1, "A emits lore_unlocked once")

	_check(not bool(_item_manager.call("collect", &"item_a")), "second collect of A returns false")
	_check(int(_item_manager.call("get_collected_item_count")) == 1, "collect of A is idempotent")
	_check(_item_collected_count == 1, "A does not re-emit item_collected")
	_check(_lore_unlocked_count == 1, "A does not re-emit lore_unlocked")

	_check(bool(_item_manager.call("collect", &"item_b")), "collect of B returns true")
	_check(bool(_item_manager.call("has_lore", &"lore_b")), "B unlocks lore_b")
	_check(int(_item_manager.call("get_collected_item_count")) == 2, "A+B count 2 items")
	_check(_lore_unlocked_count == 2, "A+B emit 2 lore_unlocked")
	_check(
		bool(_item_manager.call("is_lore_complete", &"lore_b")),
		"lore_b completes with lore_a unlocked"
	)

	var ready_endings: Array = _item_manager.call("get_ready_ending_ids")
	_check(ready_endings.has(&"ending_truth"), "complete lore releases ending_truth")
	_check(ready_endings.size() == 1, "ending_truth is not duplicated")

	_check(
		not bool(_item_manager.call("unlock_lore", &"lore_a")),
		"repeated lore unlock returns false"
	)
	_check(_lore_unlocked_count == 2, "repeated unlock does not re-emit signal")

	_item_manager.call("reset_session")
	_check(int(_item_manager.call("get_collected_item_count")) == 0, "reset clears collected")
	_check(int(_item_manager.call("get_unlocked_lore_count")) == 0, "reset clears lore")
	_check(
		int(_item_manager.call("get_registered_item_count")) == 2,
		"reset keeps item registrations"
	)
	_check(
		int(_item_manager.call("get_registered_lore_count")) == 2,
		"reset keeps lore registrations"
	)


## Unit: sector validation and duplicate handling without emitting expected
## errors to the log.
##
## The LevelManager script is loaded at runtime (and not by its class identifier)
## because it references the GameManager autoload and does not compile before
## the singletons in --script mode.
func _test_level_manager_unit() -> void:
	var level_manager_script := load("res://scripts/main/level_manager.gd") as GDScript
	var valid := load(SECTOR_01_DATA) as SectorData
	var invalid := SectorData.new()

	_check(level_manager_script != null, "LevelManager script loads")

	if level_manager_script == null or valid == null:
		return

	var manager: Node = level_manager_script.new()
	_check(manager != null, "LevelManager instantiates without a scene")

	if manager == null:
		return

	_check(
		not bool(manager.call("try_register_sector", null)),
		"null sector is rejected"
	)
	_check(
		not bool(manager.call("try_register_sector", invalid)),
		"sector without id/scene is rejected"
	)
	_check(
		bool(manager.call("try_register_sector", valid)),
		"valid sector is registered"
	)
	_check(
		not bool(manager.call("try_register_sector", valid)),
		"duplicate sector is rejected without overwriting"
	)
	manager.free()


## Integration: menu boot, interact mirroring in ui_accept, and entering the
## game by physically injecting the E key.
func _test_main_menu_boot() -> void:
	_ending_id = &""
	change_scene_to_file(MENU_SCENE)
	await _wait_frames(3)

	_check(_get_state() == &"MENU", "boot lands in MENU")
	_check(_current_scene_path() == MENU_SCENE, "main_menu.tscn is the current scene")
	_check(_interact_mirrors_ui_accept(), "interact mirrors ui_accept")

	_press_interact_key()
	await _wait_frames(4)

	_check(_get_state() == &"RUNNING", "E starts new game in RUNNING")
	_check(_current_scene_path() == GAME_SCENE, "game.tscn loaded")


## Integration: sector loading, lore queue, automatic ending, and restart.
func _test_content_flow() -> void:
	_check(await _wait_for_sector(&"sector_01"), "game.tscn loads sector_01")
	_check(_current_scene_path() == GAME_SCENE, "composition root is game.tscn")
	_check(_get_state() == &"RUNNING", "gameplay starts in RUNNING")
	_check(int(_item_manager.call("get_registered_item_count")) == 2, "sector registers 2 items")
	_check(int(_item_manager.call("get_registered_lore_count")) == 2, "sector registers 2 lore")
	_check(_hud_visible(), "HUD visible in RUNNING")
	_check(_get_player() != null, "Player exists in the composition root")

	# Lore queue: two unlocks in the same frame keep the reader open once.
	_setup_lore_queue()
	await _wait_frames(2)

	_check(_get_state() == &"PAUSED", "lore queue pauses the game")
	_check(_get_pause_reason() == &"lore", "queue pause has reason lore")
	_check(_lore_reader_visible(), "first lore in the queue opens the reader")
	_check(_close_lore_reader(), "closes the first lore in the queue")
	await _wait_frames(2)
	_check(_lore_reader_visible(), "second lore in the queue stays open")
	_check(_close_lore_reader(), "closes the second lore in the queue")
	await _wait_frames(2)
	_check(_get_state() == &"RUNNING", "lore queue resumes RUNNING once")

	var pickup_a := _find_pickup(&"item_a")
	_check(pickup_a != null, "pickup for item_a exists")
	if pickup_a == null:
		return

	pickup_a.call("interact", _get_player())
	await _wait_frames(2)
	_check(bool(_item_manager.call("has_lore", &"lore_a")), "collecting A unlocks lore_a")
	_check(_get_state() == &"PAUSED", "lore A pauses the game")
	_check(_close_lore_reader(), "closes lore A reader")
	await _wait_frames(2)
	_check(_get_state() == &"RUNNING", "closing lore A resumes RUNNING")

	var pickup_b := _find_pickup(&"item_b")
	_check(pickup_b != null, "pickup for item_b exists")
	if pickup_b == null:
		return

	pickup_b.call("interact", _get_player())
	await _wait_frames(2)
	_check(bool(_item_manager.call("has_lore", &"lore_b")), "collecting B unlocks lore_b")
	_check(_get_state() == &"PAUSED", "lore B pauses the game")
	_check(_close_lore_reader(), "closes lore B reader")
	await _wait_frames(2)

	_check(_get_state() == &"RUNNING", "signature moment holds the ending")
	await create_timer(3.4).timeout
	_check(_get_state() == &"ENDING", "A+B triggers the ending after the reaction")
	_check(_ending_id == &"ending_truth", "automatic ending is ending_truth")
	_check(_ending_screen_visible(), "EndingScreen visible")

	_game_manager.call("start_new_game")
	_check(await _wait_for_sector(&"sector_01"), "restart after ending reloads sector_01")
	_check(_get_state() == &"RUNNING", "restart after ending returns to RUNNING")
	_check(
		int(_item_manager.call("get_collected_item_count")) == 0,
		"restart clears collected items"
	)
	_check(
		int(_item_manager.call("get_unlocked_lore_count")) == 0,
		"restart clears unlocked lore"
	)


## Integration: pause via EventBus, resume via gamepad, game over, and return to menu.
func _test_pause_and_game_over() -> void:
	_check(_get_state() == &"RUNNING", "pause precondition is RUNNING")

	_event_bus.emit_signal("pause_requested")
	await _wait_frames(2)
	_check(_get_state() == &"PAUSED", "pause_requested enters PAUSED")
	_check(_get_pause_reason() == &"menu", "menu pause has reason menu")
	_check(_pause_menu_visible(), "PauseMenu visible when paused")

	_press_interact_gamepad()
	await _wait_frames(2)
	_check(_get_state() == &"RUNNING", "gamepad interact resumes from pause")

	_game_manager.call("trigger_game_over", &"runner")
	await _wait_frames(2)
	_check(_get_state() == &"GAME_OVER", "trigger_game_over enters GAME_OVER")
	_check(_game_over_screen_visible(), "GameOverScreen visible")

	_game_manager.call("go_to_menu")
	await _wait_frames(4)
	_check(_get_state() == &"MENU", "go_to_menu returns to MENU")
	_check(_current_scene_path() == MENU_SCENE, "go_to_menu loads main_menu.tscn")


## Integration: sector switching, spawn positioning, and death/ending triggers.
func _test_sector_and_triggers() -> void:
	_game_manager.call("start_new_game")
	_check(await _wait_for_sector(&"sector_01"), "new game reloads sector_01")

	var gate := _find_script_node("sector_gate.gd")
	_check(gate != null, "sector_01 has SectorGate")
	if gate == null:
		return

	gate.call("interact", _get_player())
	_check(await _wait_for_sector(&"sector_02"), "SectorGate loads sector_02")
	_check(_get_state() == &"RUNNING", "sector switch keeps RUNNING")
	_check(
		_get_player() != null
		and _get_player().global_position.distance_to(Vector3(0, 0.1, 6)) < 1.0,
		"Player repositioned at sector_02 spawn"
	)

	var ending_trigger := _find_script_node("ending_trigger.gd") as Area3D
	_check(ending_trigger != null, "sector_02 has EndingTrigger")
	if ending_trigger == null:
		return

	_check(_trigger_wiring_ok(ending_trigger), "EndingTrigger detects the Player layer")
	_ending_id = &""
	var player := _get_player()

	if player == null:
		_check(false, "Player available for EndingTrigger")
		return

	player.global_position = Vector3(0, 0.1, 6)
	await physics_frame

	for _i in 60:
		player.global_position.z -= 0.25
		await physics_frame

		if _get_state() == &"ENDING":
			break

	_check(_get_state() == &"ENDING", "EndingTrigger triggers the ending on entry")
	_check(_ending_id == &"ending_escape", "EndingTrigger emits ending_escape")
	_check(_ending_screen_visible(), "EndingScreen visible after trigger")

	_game_manager.call("start_new_game")
	_check(await _wait_for_sector(&"sector_01"), "restart after trigger reloads sector_01")

	var death_trigger := _find_script_node("death_trigger.gd") as Area3D
	_check(death_trigger != null, "DeathTrigger available after restart")
	if death_trigger == null:
		return

	_check(_trigger_wiring_ok(death_trigger), "DeathTrigger detects the Player layer")
	player = _get_player()

	if player == null:
		_check(false, "Player available for DeathTrigger")
		return

	player.global_position = Vector3(8, 0.1, -5.5)
	await physics_frame

	for _i in 20:
		player.global_position.z -= 0.15
		await physics_frame

		if _get_state() == &"GAME_OVER":
			break

	_check(_get_state() == &"GAME_OVER", "DeathTrigger triggers game over on entry")
	_check(_game_over_screen_visible(), "GameOverScreen visible after trigger")

	_game_manager.call("go_to_menu")
	await _wait_frames(4)
	_check(_get_state() == &"MENU", "runner ends in MENU")


## Unlocks two lore in the same frame to exercise the LoreReader queue.
func _setup_lore_queue() -> void:
	var lore_a := LoreEntry.new()
	lore_a.id = &"runner_queue_a"
	lore_a.title = "Queue A"
	lore_a.body = "A"

	var lore_b := LoreEntry.new()
	lore_b.id = &"runner_queue_b"
	lore_b.title = "Queue B"
	lore_b.body = "B"
	lore_b.required_lore_ids.append(&"runner_queue_a")

	# Unlocks lore directly: the reader queue does not depend on an extra item,
	# which would contaminate the count used by the signature moment.
	_item_manager.call("register_lore", lore_a)
	_item_manager.call("register_lore", lore_b)
	_item_manager.call("unlock_lore", &"runner_queue_a")
	_item_manager.call("unlock_lore", &"runner_queue_b")


## Waits for LevelManager to finish loading the expected sector.
func _wait_for_sector(sector_id: StringName, max_frames: int = 600) -> bool:
	for _i in max_frames:
		await process_frame

		var level_manager := get_first_node_in_group(&"level_manager")

		if level_manager == null:
			continue

		if bool(level_manager.call("is_loading")):
			continue

		if StringName(level_manager.call("get_current_sector_id")) == sector_id:
			return true

	return false


## Waits N process frames.
func _wait_frames(count: int) -> void:
	for _i in count:
		await process_frame


## Returns the current global state.
func _get_state() -> StringName:
	return StringName(_game_manager.call("get_state"))


## Returns the current pause reason.
func _get_pause_reason() -> StringName:
	return StringName(_game_manager.call("get_pause_reason"))


## Returns the current scene path, or empty when there is no scene.
func _current_scene_path() -> String:
	return current_scene.scene_file_path if current_scene != null else ""


## Returns the Player of the current scene.
func _get_player() -> Node3D:
	return current_scene.get_node_or_null("Player") as Node3D if current_scene != null else null


## Returns true when the HUD is visible.
func _hud_visible() -> bool:
	var hud := current_scene.get_node_or_null("UILayer/HUD") if current_scene != null else null

	return hud != null and bool(hud.get("visible"))


## Returns true when the lore reader is visible.
func _lore_reader_visible() -> bool:
	return _ui_visible("UILayer/LoreReader")


## Returns true when the pause menu is visible.
func _pause_menu_visible() -> bool:
	return _ui_visible("UILayer/PauseMenu")


## Returns true when the game over screen is visible.
func _game_over_screen_visible() -> bool:
	return _ui_visible("UILayer/GameOverScreen")


## Returns true when the ending screen is visible.
func _ending_screen_visible() -> bool:
	return _ui_visible("UILayer/EndingScreen")


## Helper for the visibility of a Control in the UILayer.
func _ui_visible(path: String) -> bool:
	if current_scene == null:
		return false

	var control := current_scene.get_node_or_null(path) as Control

	return control != null and control.visible


## Closes the lore reader if it is visible.
func _close_lore_reader() -> bool:
	if current_scene == null:
		return false

	var reader := current_scene.get_node_or_null("UILayer/LoreReader") as Control

	if reader == null or not reader.visible:
		return false

	reader.call("close")
	return true


## Returns the PickupItem with the given item_id, or null.
func _find_pickup(item_id: StringName) -> Node:
	for node in _collect_script_nodes("pickup_item.gd"):
		if StringName(node.get("item_id")) == item_id:
			return node

	return null


## Returns the first node in the current sector whose script ends with the suffix.
func _find_script_node(script_suffix: String) -> Node:
	var nodes := _collect_script_nodes(script_suffix)

	return nodes[0] if not nodes.is_empty() else null


## Collects nodes under LevelContainer whose script matches the suffix.
func _collect_script_nodes(script_suffix: String) -> Array[Node]:
	var result: Array[Node] = []

	if current_scene == null:
		return result

	var container := current_scene.get_node_or_null("LevelContainer")

	if container != null:
		_collect_recursive(container, script_suffix, result)

	return result


## Walks the tree accumulating nodes with the desired script.
func _collect_recursive(node: Node, script_suffix: String, result: Array[Node]) -> void:
	for child in node.get_children():
		var script := child.get_script() as Script

		if script != null and script.resource_path.ends_with(script_suffix):
			result.append(child)

		_collect_recursive(child, script_suffix, result)


## Checks a trigger's mask and body_entered connection.
func _trigger_wiring_ok(trigger: Area3D) -> bool:
	var player := _get_player()

	if player == null:
		return false

	return (
		trigger.collision_mask == player.collision_layer
		and trigger.body_entered.get_connections().size() > 0
	)


## Returns true when every interact event also exists in ui_accept.
func _interact_mirrors_ui_accept() -> bool:
	for event in InputMap.action_get_events(&"interact"):
		if not InputMap.action_has_event(&"ui_accept", event):
			return false

	return true


## Physically simulates E, the player's real path for confirming menus.
func _press_interact_key() -> void:
	var press := InputEventKey.new()
	press.physical_keycode = KEY_E
	press.pressed = true
	Input.parse_input_event(press)

	var release := InputEventKey.new()
	release.physical_keycode = KEY_E
	release.pressed = false
	Input.parse_input_event(release)

	Input.flush_buffered_events()


## Simulates the gamepad X/Square button to validate ui_accept.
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


## Counters used by the ItemManager unit case.
func _on_item_collected(_item_id: StringName) -> void:
	_item_collected_count += 1


func _on_lore_unlocked(_lore_id: StringName) -> void:
	_lore_unlocked_count += 1


func _on_ending_requested(ending_id: StringName) -> void:
	_ending_id = ending_id


## Records a check; failures use push_error and fail the exit code.
func _check(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", message)
		return

	_failed += 1
	push_error("FAIL [%s]: %s" % [_case, message])


## Prints the summary and exits with the appropriate code.
func _finish() -> void:
	print("")
	print("Runner summary: %d passed, %d failed." % [_passed, _failed])

	if _failed > 0:
		quit(1)
		return

	print("Runner: OK")
	quit(0)

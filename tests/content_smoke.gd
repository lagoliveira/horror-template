extends SceneTree
## Smoke test for demo content (S1-04).
##
## Run with:
##   godot --headless --path . --script res://tests/content_smoke.gd
##
## Covers: loading sector 01, registering 2 items/2 lore, collecting A and B,
## automatic ending for complete lore, restart, SectorGate switching sectors and
## repositioning the player, EndingTrigger, and DeathTrigger. Exits with code 0
## on success and 1 if any check fails.
##
## Autoloads are accessed via root.get_node() and content nodes by script path,
## because --script compiles the test before the global singletons.

var _game_manager: Node
var _event_bus: Node
var _item_manager: Node

var _ending_id: StringName = &""
var _failed: bool = false
## Spies for the signature moment accessibility signals.
var _caption_keys: Array[StringName] = []
var _haptic_count: int = 0


func _initialize() -> void:
	_game_manager = root.get_node_or_null("GameManager")
	_event_bus = root.get_node_or_null("EventBus")
	_item_manager = root.get_node_or_null("ItemManager")

	_check(_game_manager != null, "GameManager available")
	_check(_event_bus != null, "EventBus available")
	_check(_item_manager != null, "ItemManager available")

	_event_bus.connect("ending_requested", _on_ending_requested)
	_event_bus.connect("caption_requested", _on_caption_requested)
	_event_bus.connect("haptic_requested", _on_haptic_requested)
	_run()


## Main test flow. Coroutine: each await returns control to the loop.
func _run() -> void:
	change_scene_to_file("res://scenes/main/game.tscn")
	await process_frame
	await process_frame

	_check(await _wait_for_sector(&"sector_01"), "sector_01 loaded")
	_check(_get_state() == &"RUNNING", "game boot enters RUNNING")
	_check(int(_item_manager.call("get_registered_item_count")) == 2, "2 items registered")
	_check(int(_item_manager.call("get_registered_lore_count")) == 2, "2 lore registered")
	_check(_count_script_nodes("pickup_item.gd") == 2, "sector 01 has 2 pickups")
	_check(_has_pickup(&"item_a"), "pickup for item_a exists")
	_check(_has_pickup(&"item_b"), "pickup for item_b exists")
	_check(_find_script_node("sector_gate.gd") != null, "sector 01 has SectorGate")
	_check(_find_script_node("death_trigger.gd") != null, "sector 01 has DeathTrigger")
	var signature := _find_script_node("signature_moment.gd")
	_check(signature != null, "sector 01 has SignatureMoment")

	var door_panel := current_scene.get_node_or_null(
		"LevelContainer/Sector01/DoorPanel"
	) as Node3D
	var light_cold := current_scene.get_node_or_null(
		"LevelContainer/Sector01/LightCold"
	) as Light3D
	_check(door_panel != null, "passage panel available")
	_check(light_cold != null, "corridor light available")
	var door_start := door_panel.position if door_panel != null else Vector3.ZERO

	var pickup_a := _find_pickup(&"item_a")
	_check(pickup_a != null, "pickup for item_a accessible")
	pickup_a.call("interact", _get_player())
	await process_frame
	await process_frame

	_check(bool(_item_manager.call("has_lore", &"lore_a")), "collecting A unlocks lore_a")
	_check(
		(_item_manager.call("get_ready_ending_ids") as Array).is_empty(),
		"lore_a alone does not release ending"
	)
	_check(_get_state() == &"PAUSED", "lore A pauses the game")
	_check(_get_pause_reason() == &"lore", "lore pause has reason lore")
	_check(_close_lore_reader(), "lore reader closed lore A")
	await process_frame
	await process_frame
	_check(_get_state() == &"RUNNING", "closing lore A resumes RUNNING")

	var pickup_b := _find_pickup(&"item_b")
	_check(pickup_b != null, "pickup for item_b accessible")
	pickup_b.call("interact", _get_player())
	await process_frame
	await process_frame

	_check(bool(_item_manager.call("has_lore", &"lore_b")), "collecting B unlocks lore_b")
	_check(_get_state() == &"PAUSED", "lore B pauses the game")

	# Closing the lore reader must not play ui_resume at beat t=0.
	var ui_player := root.get_node_or_null("SoundManager/UIPlayer") as AudioStreamPlayer

	if ui_player != null:
		ui_player.stop()
		ui_player.stream = null

	_check(_close_lore_reader(), "lore reader closed lore B")
	await process_frame
	await process_frame

	_check(_get_state() == &"RUNNING", "signature moment holds the ending")
	_check(
		ui_player == null or ui_player.stream == null,
		"closing lore does not play ui_resume"
	)

	await create_timer(1.6).timeout
	_check(_get_state() == &"RUNNING", "reaction runs before ending")
	_check(
		door_panel != null and door_panel.position.distance_to(door_start) > 0.5,
		"passage panel opened"
	)
	_check(light_cold != null and light_cold.light_energy <= 0.05, "corridor light failed")

	var pressure: AudioStreamPlayer = null
	var second_beat: AudioStreamPlayer3D = null
	var second_pulse: AudioStreamPlayer = null

	if signature != null:
		pressure = signature.get_node_or_null("SignaturePressure") as AudioStreamPlayer
		second_beat = signature.get_node_or_null(
			"SignatureSecondBeat"
		) as AudioStreamPlayer3D
		second_pulse = signature.get_node_or_null(
			"SignatureSecondPulse"
		) as AudioStreamPlayer

	var music_player := root.get_node_or_null("SoundManager/MusicPlayer") as AudioStreamPlayer
	_check(pressure != null and pressure.stream != null, "pressure layer loaded")
	_check(signature != null and bool(signature.get("_pressure_fired")), "pressure fired on beat")
	_check(
		second_beat != null and second_beat.stream != null,
		"positional second beat loaded"
	)
	_check(
		second_pulse != null and second_pulse.stream != null,
		"non-positional pulse loaded"
	)
	_check(
		music_player != null and music_player.volume_db <= -8.0,
		"music ducked during the beat"
	)

	var distant := current_scene.get_node_or_null(
		"LevelContainer/Sector01/SignatureDistant"
	) as AudioStreamPlayer3D
	var light_failure: AudioStreamPlayer = null

	if signature != null:
		light_failure = signature.get_node_or_null(
			"SignatureLightFailure"
		) as AudioStreamPlayer

	_check(
		distant != null
		and distant.stream != null
		and distant.stream.resource_path.ends_with("sfx_signature_distant_door_01.wav"),
		"L2 uses its own distant door"
	)
	_check(
		light_failure != null and light_failure.stream != null,
		"L3 electrical failure loaded"
	)
	_check(
		signature != null and bool(signature.get("_light_failure_fired")),
		"electrical failure fired"
	)
	_check(
		_caption_keys.has(&"CAPTION_SIGNATURE_OPEN"),
		"opening caption emitted"
	)

	await create_timer(1.9).timeout
	_check(_get_state() == &"ENDING", "A+B triggers the ending after the reaction")
	_check(_ending_id == &"ending_truth", "automatic ending is ending_truth")
	_check(_ending_screen_visible(), "EndingScreen visible")
	_check(
		signature != null and bool(signature.get("_second_beat_fired")),
		"second beat fired"
	)
	_check(
		_caption_keys.has(&"CAPTION_SIGNATURE_SECOND_BEAT"),
		"second beat caption emitted"
	)
	_check(_haptic_count >= 2, "two beats request haptics")
	_check(
		music_player == null or is_equal_approx(music_player.volume_db, 0.0),
		"music returns after beat window"
	)

	_game_manager.call("start_new_game")
	_check(await _wait_for_sector(&"sector_01"), "restart reloads sector_01")
	_check(_get_state() == &"RUNNING", "restart returns to RUNNING")
	_check(
		int(_item_manager.call("get_collected_item_count")) == 0,
		"restart clears collected items"
	)
	_check(
		int(_item_manager.call("get_unlocked_lore_count")) == 0,
		"restart clears unlocked lore"
	)

	var gate: Node = _find_script_node("sector_gate.gd")
	_check(gate != null, "gate available after restart")
	gate.call("interact", _get_player())
	_check(await _wait_for_sector(&"sector_02"), "SectorGate loads sector_02")
	_check(_get_state() == &"RUNNING", "sector change keeps RUNNING")
	_check(
		_get_player().global_position.distance_to(Vector3(0, 0.1, 6)) < 1.0,
		"player repositioned at sector_02 spawn"
	)

	var ending_trigger := _find_script_node("ending_trigger.gd") as Area3D
	_check(ending_trigger != null, "sector 02 has EndingTrigger")
	_check(_trigger_wiring_ok(ending_trigger), "EndingTrigger detects the player layer")
	_ending_id = &""
	var ending_player := _get_player()
	ending_player.global_position = Vector3(0, 0.1, 6)
	await physics_frame

	for _i in 60:
		ending_player.global_position.z -= 0.25
		await physics_frame

		if _get_state() == &"ENDING":
			break

	_check(_get_state() == &"ENDING", "EndingTrigger triggers ending on entry")
	_check(_ending_id == &"ending_escape", "EndingTrigger emits ending_escape")

	_game_manager.call("start_new_game")
	_check(await _wait_for_sector(&"sector_01"), "restart after EndingTrigger loads sector_01")

	var death_trigger := _find_script_node("death_trigger.gd") as Area3D
	_check(death_trigger != null, "DeathTrigger available after restart")
	_check(_trigger_wiring_ok(death_trigger), "DeathTrigger detects the player layer")
	var player := _get_player()
	player.global_position = Vector3(8, 0.1, -5.5)
	await physics_frame

	for _i in 20:
		player.global_position.z -= 0.15
		await physics_frame

		if _get_state() == &"GAME_OVER":
			break

	_check(_get_state() == &"GAME_OVER", "DeathTrigger triggers game over on entry")

	# QA-S1-21-01 regression: restarting during the wait must not leak the
	# automatic ending into the new session (the wait coroutine must be invalidated).
	_game_manager.call("start_new_game")
	_check(await _wait_for_sector(&"sector_01"), "restart after death loads sector_01")

	var pickup_a_hold := _find_pickup(&"item_a")
	_check(pickup_a_hold != null, "pickup A available in the wait test")
	pickup_a_hold.call("interact", _get_player())
	await process_frame
	await process_frame
	_check(_close_lore_reader(), "closes lore A in the wait test")
	await process_frame
	await process_frame

	var pickup_b_hold := _find_pickup(&"item_b")
	_check(pickup_b_hold != null, "pickup B available in the wait test")
	pickup_b_hold.call("interact", _get_player())
	await process_frame
	await process_frame
	_check(_close_lore_reader(), "closes lore B in the wait test")
	await process_frame
	await process_frame

	_game_manager.call("pause_game", &"menu")
	_game_manager.call("start_new_game")
	_check(await _wait_for_sector(&"sector_01"), "restart during wait reloads sector_01")
	_ending_id = &""
	await create_timer(3.6).timeout
	_check(_get_state() == &"RUNNING", "restart cancels the in-flight wait")
	_check(_ending_id.is_empty(), "restart does not emit a ghost ending")
	_check(
		int(_item_manager.call("get_collected_item_count")) == 0,
		"restart during wait clears items"
	)

	print("OK: content S1-04 validated")
	quit(1 if _failed else 0)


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


## Returns the current global state.
func _get_state() -> StringName:
	return StringName(_game_manager.call("get_state"))


## Returns the current pause reason (menu, lore, or empty).
func _get_pause_reason() -> StringName:
	return StringName(_game_manager.call("get_pause_reason"))


## Closes the LoreReader in the game scene, if visible. Returns true when
## there was an open reader to close.
func _close_lore_reader() -> bool:
	var reader := current_scene.get_node_or_null("UILayer/LoreReader") as Control

	if reader == null or not reader.visible:
		return false

	reader.call("close")
	return true


## Returns the Player of the current scene.
func _get_player() -> Node3D:
	return current_scene.get_node_or_null("Player") as Node3D


## Returns true when the ending screen is visible in the game scene.
func _ending_screen_visible() -> bool:
	var screen := current_scene.get_node_or_null("UILayer/EndingScreen") as Control

	return screen != null and screen.visible


## Counts nodes in the current sector whose script ends with the given suffix.
func _count_script_nodes(script_suffix: String) -> int:
	return _collect_script_nodes(script_suffix).size()


## Returns true when a PickupItem with the given item_id exists.
func _has_pickup(item_id: StringName) -> bool:
	return _find_pickup(item_id) != null


## Returns the PickupItem with the given item_id, or null if it doesn't exist.
func _find_pickup(item_id: StringName) -> Node:
	for node in _collect_script_nodes("pickup_item.gd"):
		if StringName(node.get("item_id")) == item_id:
			return node

	return null


## Returns the first node in the current sector whose script ends with the suffix.
func _find_script_node(script_suffix: String) -> Node:
	var nodes := _collect_script_nodes(script_suffix)

	return nodes[0] if not nodes.is_empty() else null


## Recursively collects nodes under LevelContainer whose script matches the suffix.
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


## Returns true when the trigger has the player mask and body_entered connected.
## Validates PlayerTriggerArea base wiring without depending on physical teleportation.
func _trigger_wiring_ok(trigger: Area3D) -> bool:
	var player := _get_player()
	var mask_ok: bool = trigger.collision_mask == player.collision_layer
	var signal_ok: bool = trigger.body_entered.get_connections().size() > 0

	return mask_ok and signal_ok


## Stores the last emitted ending to validate the progression chain.
func _on_ending_requested(ending_id: StringName) -> void:
	_ending_id = ending_id


## Records the caption keys requested by the signature moment.
func _on_caption_requested(caption_key: StringName, _duration: float) -> void:
	_caption_keys.append(caption_key)


## Counts haptic requests emitted by the signature moment.
func _on_haptic_requested(_weak: float, _strong: float, _duration: float) -> void:
	_haptic_count += 1


## Records the failure without interrupting the coroutine; the final quit uses _failed.
func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
		return

	_failed = true
	push_error("FAIL: " + message)

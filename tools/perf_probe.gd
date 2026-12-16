extends SceneTree
## Reusable performance probe (Phase 1 / team-polish).
##
## Measures the template's playable loop without modifying scenes, game scripts,
## or project.godot. Runs as a test main loop (--script) and switches scenes on
## its own, exactly as tests/runner.gd does.
##
## Typical usage (with a real window and GPU, to measure render):
##   godot --path . --disable-vsync --script res://tools/perf_probe.gd -- \
##       --scenario=sector01
##
## Headless usage (dummy renderer): measures CPU/physics/memory, but NOT render.
##
## Available scenarios:
##   menu             - main menu scene
##   sector01         - game.tscn with sector_01 idle at spawn
##   sector01_active  - sector_01 with movement/sprint/camera/flashlight active
##   sector02         - game.tscn with a real transition to sector_02
##   sector02_active  - sector_02 with movement/sprint/camera/flashlight active
##   pause            - sector_01 with the tree paused (pause overlay)
##   game_over        - sector_01 in the GAME_OVER state
##   ending           - sector_01 in the ENDING state
##   startup          - load times to the menu and to the playable sector
##   leak_cycles      - switches sectors N times and watches object growth
##
## Output: stable lines prefixed with PERF_ for parsing (see
## production/reports/polish-01-performance.md). Never uses push_warning/push_error.

const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const SECTOR_01 := &"sector_01"
const SECTOR_02 := &"sector_02"

## Default warmup and measurement window, in frames.
const DEFAULT_WARMUP_FRAMES := 120
const DEFAULT_MEASURE_FRAMES := 600

var _args: Dictionary = {}
var _scenario: String = "menu"
var _warmup_frames: int = DEFAULT_WARMUP_FRAMES
var _measure_frames: int = DEFAULT_MEASURE_FRAMES

var _t0_usec: int = 0
var _last_frame_usec: int = 0
var _recording: bool = false
var _samples: Array[Dictionary] = []

## Player node and camera component of the current scenario (when applicable).
var _player: Node = null
var _camera_component: Node = null

## "Active" mode: enables movement input, sprint, flashlight, and camera sweep.
var _active: bool = false
var _sweep_yaw: bool = false


func _initialize() -> void:
	_t0_usec = Time.get_ticks_usec()
	_last_frame_usec = _t0_usec
	_parse_args()
	_configure_window()
	process_frame.connect(_on_process_frame)
	_run.call_deferred()


## Reads arguments after `--` (OS.get_cmdline_user_args), in --key=value format.
func _parse_args() -> void:
	for raw in OS.get_cmdline_user_args():
		if not raw.begins_with("--"):
			continue

		var body: String = raw.substr(2)
		var eq: int = body.find("=")

		if eq < 0:
			_args[body] = ""
			continue

		_args[body.substr(0, eq)] = body.substr(eq + 1)

	if _args.has("scenario"):
		_scenario = String(_args["scenario"])

	if _args.has("warmup"):
		_warmup_frames = maxi(0, int(_args["warmup"]))

	if _args.has("frames"):
		_measure_frames = maxi(1, int(_args["frames"]))


## Sets vsync and max_fps. Window size is left to the window manager /
## --resolution flag: forcing window_set_size in this environment makes the
## window stop presenting and invalidates frame time (it would measure CPU only).
##
## IMPORTANT: the probe ALWAYS measures uncapped. We force `max_fps = 0` even in
## headless mode, otherwise the production policy (`application/run/max_fps`)
## would cap the test loop and skew frame_ms (e.g., a 16.67 ms ceiling). Vsync is
## also disabled when there is a real window.
func _configure_window() -> void:
	Engine.max_fps = 0

	if DisplayServer.get_name() == "headless":
		return

	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


## Runs the requested scenario and exits with code 0 (load failure = code 1).
func _run() -> void:
	await process_frame

	# Give the window a few frames to stabilize before measuring.
	await _wait_frames(3)

	if DisplayServer.get_name() != "headless":
		var size := DisplayServer.window_get_size()
		print("PERF_WINDOW display=%s width=%d height=%d" % [DisplayServer.get_name(), size.x, size.y])

	var ok := true

	match _scenario:
		"menu":
			ok = await _scenario_menu()
		"sector01":
			ok = await _scenario_sector(SECTOR_01, false)
		"sector01_active":
			ok = await _scenario_sector(SECTOR_01, true)
		"sector02":
			ok = await _scenario_sector(SECTOR_02, false)
		"sector02_active":
			ok = await _scenario_sector(SECTOR_02, true)
		"pause":
			ok = await _scenario_state(&"pause")
		"game_over":
			ok = await _scenario_state(&"game_over")
		"ending":
			ok = await _scenario_state(&"ending")
		"startup":
			ok = await _scenario_startup()
		"leak_cycles":
			ok = await _scenario_leak_cycles()
		_:
			print("PERF_ERROR reason=unknown_scenario nome=", _scenario)
			ok = false

	await _shutdown(0 if ok else 1)


# ---------------------------------------------------------------------------
# Scenarios
# ---------------------------------------------------------------------------


## Main menu: the project's lightweight initial scene.
func _scenario_menu() -> bool:
	if change_scene_to_file(MENU_SCENE) != OK:
		print("PERF_ERROR reason=failed_to_load_menu")
		return false

	if not await _wait_for_scene(MENU_SCENE, 300):
		print("PERF_ERROR reason=menu_did_not_load")
		return false

	await _wait_frames(10)
	await _measure("menu")
	return true


## Requested sector: boots game.tscn, waits for the sector, and measures idle or
## in motion. For sector_02, performs the real transition from sector_01.
func _scenario_sector(target_sector: StringName, active: bool) -> bool:
	if not await _boot_game(SECTOR_01):
		return false

	if target_sector == SECTOR_02:
		if not await _switch_sector(SECTOR_02):
			print("PERF_ERROR reason=sector_02_transition_failed")
			return false

	await _wait_frames(10)

	if active:
		_start_active_mode()

	await _measure(String(_scenario))
	return true


## Screen states: pause, game over, and ending from sector_01.
func _scenario_state(kind: StringName) -> bool:
	if not await _boot_game(SECTOR_01):
		return false

	await _wait_frames(5)

	var game_manager := get_root().get_node_or_null("GameManager")

	if game_manager == null:
		print("PERF_ERROR reason=game_manager_missing")
		return false

	match kind:
		&"pause":
			game_manager.call("pause_game", &"menu")
		&"game_over":
			game_manager.call("trigger_game_over", &"perf_probe")
		&"ending":
			game_manager.call("trigger_ending", &"ending_truth")

	await _wait_frames(10)
	await _measure(String(_scenario))
	return true


## Load times: to the menu and to the playable sector, measured from the first
## script frame (does not include engine startup itself).
func _scenario_startup() -> bool:
	if change_scene_to_file(MENU_SCENE) != OK:
		print("PERF_ERROR reason=failed_to_load_menu")
		return false

	if not await _wait_for_scene(MENU_SCENE, 300):
		print("PERF_ERROR reason=menu_did_not_load")
		return false

	var menu_ms := _elapsed_ms(_t0_usec)
	await _wait_frames(5)

	var game_manager := get_root().get_node_or_null("GameManager")

	if game_manager == null:
		print("PERF_ERROR reason=game_manager_missing")
		return false

	var request_usec := Time.get_ticks_usec()
	game_manager.call("start_new_game")

	if not await _wait_for_playable(SECTOR_01, 900):
		print("PERF_ERROR reason=sector_not_playable")
		return false

	var sector_from_request_ms := _elapsed_ms(request_usec)
	var sector_from_init_ms := _elapsed_ms(_t0_usec)

	var fmt: String = (
		"PERF_LOAD scenario=startup menu_ready_ms=%.1f sector_from_request_ms=%.1f "
		+ "sector_from_init_ms=%.1f"
	)
	print(fmt % [menu_ms, sector_from_request_ms, sector_from_init_ms])
	return true


## Switches sectors repeatedly and watches for object/memory growth.
## Does not measure FPS: it is a node leak/recreation test across sector switches.
func _scenario_leak_cycles() -> bool:
	if not await _boot_game(SECTOR_01):
		return false

	await _wait_frames(30)
	var base := _snapshot()

	var mid := {}
	var peak_nodes := 0
	var peak_orphans := 0

	for cycle in 20:
		if not await _switch_sector(SECTOR_02):
			print("PERF_ERROR reason=sector_02_transition_failed cycle=", cycle)
			return false

		if not await _switch_sector(SECTOR_01):
			print("PERF_ERROR reason=sector_01_transition_failed cycle=", cycle)
			return false

		var snap := _snapshot()
		peak_nodes = maxi(peak_nodes, int(snap["object_nodes"]))
		peak_orphans = maxi(peak_orphans, int(snap["orphan_nodes"]))

		if cycle == 9:
			mid = snap

	await _wait_frames(30)
	var final := _snapshot()

	var line: String = (
		"PERF_LEAK cycles=20 "
		+ "base_objects=%d final_objects=%d delta_objects=%d "
		+ "base_nodes=%d final_nodes=%d mid_nodes=%d peak_nodes=%d "
		+ "base_orphans=%d final_orphans=%d peak_orphans=%d "
		+ "base_mem_mb=%.2f final_mem_mb=%.2f delta_mem_mb=%.2f "
		+ "base_resources=%d final_resources=%d"
	)
	print(
		line
		% [
			int(base["objects"]),
			int(final["objects"]),
			int(final["objects"]) - int(base["objects"]),
			int(base["object_nodes"]),
			int(final["object_nodes"]),
			int(mid.get("object_nodes", -1)),
			peak_nodes,
			int(base["orphan_nodes"]),
			int(final["orphan_nodes"]),
			peak_orphans,
			float(base["mem_static"]) / 1048576.0,
			float(final["mem_static"]) / 1048576.0,
			(float(final["mem_static"]) - float(base["mem_static"])) / 1048576.0,
			int(base["resources"]),
			int(final["resources"]),
		]
	)
	return true


# ---------------------------------------------------------------------------
# Boot, transitions, and simulated input
# ---------------------------------------------------------------------------


## Boots game.tscn, waits for the requested sector, and prepares player references.
func _boot_game(sector_id: StringName) -> bool:
	if change_scene_to_file(GAME_SCENE) != OK:
		print("PERF_ERROR reason=failed_to_load_game")
		return false

	if not await _wait_for_playable(sector_id, 900):
		print("PERF_ERROR reason=sector_not_playable id=", sector_id)
		return false

	return true


## Repositions and waits for LevelManager to finish switching to the target sector.
func _switch_sector(sector_id: StringName) -> bool:
	var level_manager := get_first_node_in_group(&"level_manager")

	if level_manager == null:
		return false

	level_manager.call("request_sector_change", sector_id, &"default")

	if not await _wait_for_sector(sector_id, 900):
		return false

	await _wait_frames(3)
	return true


## Waits for the sector to be loaded and the Player initialized and in RUNNING.
func _wait_for_playable(sector_id: StringName, max_frames: int) -> bool:
	for _i in max_frames:
		if await _is_playable(sector_id):
			return true

		await process_frame

	return false


## Checks the current sector, that no load is in progress, and that the Player is ready.
func _is_playable(sector_id: StringName) -> bool:
	var level_manager := get_first_node_in_group(&"level_manager")

	if level_manager == null:
		return false

	if bool(level_manager.call("is_loading")):
		return false

	if StringName(level_manager.call("get_current_sector_id")) != sector_id:
		return false

	if current_scene == null or current_scene.scene_file_path != GAME_SCENE:
		return false

	_resolve_player()

	if _player == null:
		return false

	if not bool(_player.get("is_initialized")):
		return false

	return bool(_player.call("is_gameplay_enabled"))


## Stores references to the current scenario's Player and camera component.
func _resolve_player() -> void:
	_player = null
	_camera_component = null

	if current_scene == null:
		return

	_player = current_scene.get_node_or_null("Player")

	if _player == null:
		return

	_camera_component = _player.call("get_component", &"Camera")


## Enables active mode: walk, sprint, flashlight on, and smooth camera sweep.
func _start_active_mode() -> void:
	_active = true
	_sweep_yaw = true

	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	Input.action_press(&"flashlight")


## Disables active mode at the end of the scenario (does not alter game state itself).
func _stop_active_mode() -> void:
	_active = false
	_sweep_yaw = false

	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	Input.action_release(&"flashlight")


# ---------------------------------------------------------------------------
# Sampling
# ---------------------------------------------------------------------------


## Called on every main loop iteration. Collects wall-time and monitors.
func _on_process_frame() -> void:
	var now := Time.get_ticks_usec()

	if _recording and _samples.size() < _measure_frames:
		_samples.append(_collect_sample(now))

	if _active:
		_tick_active_input()

	_last_frame_usec = now


## Applies camera sweep and releases the flashlight key after the first frame.
func _tick_active_input() -> void:
	# Release "flashlight" after one frame so the one-shot is consumed once.
	if Input.is_action_pressed(&"flashlight"):
		Input.action_release(&"flashlight")

	if not _sweep_yaw or _camera_component == null:
		return

	var yaw: float = float(_camera_component.get("yaw"))
	_camera_component.set("yaw", wrapf(yaw + 0.012, -PI, PI))


## Runs warmup + measurement window and publishes the scenario summary.
func _measure(label: String) -> void:
	await _wait_frames(_warmup_frames)

	_samples.clear()
	_recording = true
	_last_frame_usec = Time.get_ticks_usec()

	await _wait_frames(_measure_frames)
	_recording = false

	if _active:
		_stop_active_mode()

	_emit_summary(label)


## Builds a dictionary with the frame monitors. Unavailable values
## (dummy renderer) appear as 0; the summary marks render=off in that case.
func _collect_sample(now_usec: int) -> Dictionary:
	var delta_usec: int = now_usec - _last_frame_usec

	return {
		"dt_us": delta_usec,
		"fps": Performance.get_monitor(Performance.TIME_FPS),
		"time_process": Performance.get_monitor(Performance.TIME_PROCESS),
		"time_physics": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS),
		"time_navigation": Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS),
		"mem_static": Performance.get_monitor(Performance.MEMORY_STATIC),
		"mem_static_max": Performance.get_monitor(Performance.MEMORY_STATIC_MAX),
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"object_nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphan_nodes": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"objects_in_frame": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"video_mem": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		"texture_mem": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		"buffer_mem": Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED),
		"phys3d_active": Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
		"phys3d_pairs": Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),
		"phys3d_islands": Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT),
	}


## Single memory/object snapshot (used by the leak scenario).
func _snapshot() -> Dictionary:
	return {
		"mem_static": Performance.get_monitor(Performance.MEMORY_STATIC),
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"object_nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphan_nodes": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
	}


## Computes window statistics and prints a parseable PERF_SUMMARY line.
func _emit_summary(label: String) -> void:
	if _samples.is_empty():
		print("PERF_ERROR reason=no_samples scenario=", label)
		return

	var dts: Array[float] = []
	var draw_calls: Array[float] = []
	var primitives: Array[float] = []
	var objects_in_frame: Array[float] = []
	var fps_values: Array[float] = []

	for sample in _samples:
		# The first delta after recording starts may include the setup itself.
		var dt_ms: float = float(sample["dt_us"]) / 1000.0

		if dt_ms <= 0.0:
			continue

		dts.append(dt_ms)
		draw_calls.append(float(sample["draw_calls"]))
		primitives.append(float(sample["primitives"]))
		objects_in_frame.append(float(sample["objects_in_frame"]))
		# FPS derived from the real delta: Godot's TIME_FPS monitor returns 1.0 in
		# headless mode (dummy renderer), so it cannot be used to measure CPU.
		fps_values.append(1000.0 / dt_ms)

	var last: Dictionary = _samples[_samples.size() - 1]
	var headless := DisplayServer.get_name() == "headless"
	var counts := _count_scene_nodes()

	# `%` has higher precedence than `+` in GDScript, so we build the full format
	# string in a variable before applying the arguments.
	var fmt: String = (
		"PERF_SUMMARY scenario=%s frames=%d headless=%s display=%s window=%dx%d "
		+ "frame_ms_mean=%.3f frame_ms_p50=%.3f frame_ms_p95=%.3f frame_ms_max=%.3f "
		+ "fps_mean=%.1f fps_p50=%.1f fps_min=%.1f fps_max=%.1f "
		+ "draw_calls_mean=%.1f draw_calls_max=%.1f "
		+ "primitives_mean=%.0f primitives_max=%.0f objects_in_frame_mean=%.1f "
		+ "mem_static_mb=%.2f mem_static_max_mb=%.2f objects=%d resources=%d "
		+ "object_nodes=%d orphan_nodes=%d "
		+ "video_mem_mb=%.2f texture_mem_mb=%.2f buffer_mem_mb=%.2f "
		+ "phys3d_active=%d phys3d_pairs=%d phys3d_islands=%d "
		+ "scene_total_nodes=%d scene_meshes=%d scene_lights=%d "
		+ "scene_shadow_lights=%d scene_shadow_lights_sector=%d "
		+ "scene_areas=%d scene_static_bodies=%d scene_character_bodies=%d"
	)

	print(
		fmt
		% [
			label,
			dts.size(),
			"true" if headless else "false",
			DisplayServer.get_name(),
			DisplayServer.window_get_size().x,
			DisplayServer.window_get_size().y,
			_mean(dts),
			_percentile(dts, 50.0),
			_percentile(dts, 95.0),
			_max(dts),
			_mean(fps_values),
			_percentile(fps_values, 50.0),
			_min(fps_values),
			_max(fps_values),
			_mean(draw_calls),
			_max(draw_calls),
			_mean(primitives),
			_max(primitives),
			_mean(objects_in_frame),
			float(last["mem_static"]) / 1048576.0,
			float(last["mem_static_max"]) / 1048576.0,
			int(last["objects"]),
			int(last["resources"]),
			int(last["object_nodes"]),
			int(last["orphan_nodes"]),
			float(last["video_mem"]) / 1048576.0,
			float(last["texture_mem"]) / 1048576.0,
			float(last["buffer_mem"]) / 1048576.0,
			int(last["phys3d_active"]),
			int(last["phys3d_pairs"]),
			int(last["phys3d_islands"]),
			int(counts["total"]),
			int(counts["meshes"]),
			int(counts["lights"]),
			int(counts["shadow_lights"]),
			int(counts["shadow_lights_sector"]),
			int(counts["areas"]),
			int(counts["static_bodies"]),
			int(counts["character_bodies"]),
		]
	)


## Counts relevant nodes in the current scene to contextualize draw calls/lights.
func _count_scene_nodes() -> Dictionary:
	var counts := {
		"total": 0,
		"meshes": 0,
		"lights": 0,
		"shadow_lights": 0,
		"shadow_lights_sector": 0,
		"areas": 0,
		"static_bodies": 0,
		"character_bodies": 0,
	}

	if current_scene == null:
		return counts

	# The player's flashlight also casts shadows, but is not a "sector light".
	# The ≤3 shadowed-light budget is per sector, so we separate the two.
	var player := current_scene.get_node_or_null("Player")
	_count_recursive(current_scene, counts, player)
	return counts


## Recursive node counting by node type. `player` (when present) is used to
## exclude the player's flashlight from the sector's shadowed-light count.
func _count_recursive(node: Node, counts: Dictionary, player: Node) -> void:
	counts["total"] = int(counts["total"]) + 1

	if node is MeshInstance3D:
		counts["meshes"] = int(counts["meshes"]) + 1
	elif node is Light3D:
		counts["lights"] = int(counts["lights"]) + 1

		if (node as Light3D).shadow_enabled:
			counts["shadow_lights"] = int(counts["shadow_lights"]) + 1

			var inside_player := player != null and (node == player or player.is_ancestor_of(node))

			if not inside_player:
				counts["shadow_lights_sector"] = int(counts["shadow_lights_sector"]) + 1
	elif node is Area3D:
		counts["areas"] = int(counts["areas"]) + 1
	elif node is StaticBody3D:
		counts["static_bodies"] = int(counts["static_bodies"]) + 1
	elif node is CharacterBody3D:
		counts["character_bodies"] = int(counts["character_bodies"]) + 1

	for child in node.get_children():
		_count_recursive(child, counts, player)


# ---------------------------------------------------------------------------
# Utilities
# ---------------------------------------------------------------------------


## Waits N process frames.
func _wait_frames(count: int) -> void:
	for _i in count:
		await process_frame


## Waits for the current scene to become the given path.
func _wait_for_scene(path: String, max_frames: int) -> bool:
	for _i in max_frames:
		if current_scene != null and current_scene.scene_file_path == path:
			return true

		await process_frame

	return false


## Waits for LevelManager to finish loading the given sector.
func _wait_for_sector(sector_id: StringName, max_frames: int) -> bool:
	for _i in max_frames:
		var level_manager := get_first_node_in_group(&"level_manager")

		if level_manager != null:
			if not bool(level_manager.call("is_loading")):
				if StringName(level_manager.call("get_current_sector_id")) == sector_id:
					return true

		await process_frame

	return false


## Returns elapsed milliseconds since a timestamp in microseconds.
func _elapsed_ms(since_usec: int) -> float:
	return float(Time.get_ticks_usec() - since_usec) / 1000.0


## Stops the music and releases audio before exiting, avoiding the held-playback
## warning the engine emits in windowed builds (pre-existing).
func _shutdown(exit_code: int) -> void:
	if _active:
		_stop_active_mode()

	var sound_manager := get_root().get_node_or_null("SoundManager")

	if sound_manager != null:
		sound_manager.call("stop_music")

	await _wait_frames(8)
	quit(exit_code)


## Simple arithmetic mean; returns 0 for an empty list.
func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0

	var total := 0.0

	for value in values:
		total += value

	return total / float(values.size())


## Maximum of a list; returns 0 for an empty list.
func _max(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0

	var result := values[0]

	for value in values:
		result = maxf(result, value)

	return result


## Minimum of a list; returns 0 for an empty list.
func _min(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0

	var result := values[0]

	for value in values:
		result = minf(result, value)

	return result


## Percentile via linear interpolation over a sorted copy.
func _percentile(values: Array[float], pct: float) -> float:
	if values.is_empty():
		return 0.0

	var sorted := values.duplicate()
	sorted.sort()

	if sorted.size() == 1:
		return sorted[0]

	var rank: float = (pct / 100.0) * float(sorted.size() - 1)
	var low: int = int(floor(rank))
	var high: int = mini(low + 1, sorted.size() - 1)
	var weight: float = rank - float(low)

	return sorted[low] * (1.0 - weight) + sorted[high] * weight

extends Node
## Composition root of game.tscn (ADR-0005).
##
## Starts the session, ensures the RUNNING state, and asks LevelManager for the initial
## sector. Knows neither sectors nor game content: only orchestrates entry.
## Does not create the Player or load sectors directly (that is LevelManager's job).


const INITIAL_SECTOR: StringName = &"sector_01"
const INITIAL_SPAWN: StringName = &"default"
const RELEASE_SMOKE_ARG := "--release-smoke"


@onready var level_manager: LevelManager = get_node_or_null("LevelManager") as LevelManager


## Ensures the session is RUNNING (when the scene is opened directly) and
## requests the initial sector. When coming from the menu, start_new_game() has already reset the session
## and left the state as RUNNING. Without LevelManager, logs an error and does not load.
func _ready() -> void:
	if GameManager.get_state() != &"RUNNING":
		GameManager.start_new_game()

	if GameManager.get_state() != &"RUNNING":
		return

	if level_manager == null:
		push_error("game.tscn requires a LevelManager.")
		return

	level_manager.request_sector_change(INITIAL_SECTOR, INITIAL_SPAWN)

	if _is_release_smoke():
		_run_release_smoke()


## Returns true when the binary was started with `-- --release-smoke`.
func _is_release_smoke() -> bool:
	return OS.get_cmdline_user_args().has(RELEASE_SMOKE_ARG)


## Release validation: waits for the initial sector and exits with a stable marker.
func _run_release_smoke() -> void:
	if ProjectSettings.has_setting("autoload/_mcp_game_helper") \
		or get_tree().root.get_node_or_null("_mcp_game_helper") != null:
		push_error("RELEASE_SMOKE_FAILED: _mcp_game_helper present in the binary.")
		get_tree().quit(1)
		return

	for _i in 600:
		await get_tree().process_frame

		if level_manager == null:
			break

		if level_manager.is_loading():
			continue

		if level_manager.get_current_sector_id() == INITIAL_SECTOR:
			print("RELEASE_SMOKE_OK: ", INITIAL_SECTOR)
			get_tree().quit(0)
			return

	push_error("RELEASE_SMOKE_FAILED: initial sector did not load.")
	get_tree().quit(1)

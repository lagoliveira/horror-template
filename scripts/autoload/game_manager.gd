extends Node
## Global state and high-level transitions (ADR-0003, ADR-0004, ADR-0005).
##
## Exclusive owner of the BOOT/MENU/RUNNING/PAUSED/GAME_OVER/ENDING machine and
## of high-level scene transitions. Does not touch audio, does not store lore,
## and does not load sectors: sectors belong to the LevelManager and the lore
## corpus to the ItemManager. Ending progression is evaluated by querying the
## ItemManager.
##
## Pause: the reason (menu or lore) is recorded so the UI knows which overlay to
## show. Endings evaluated during a pause remain pending and are triggered when
## the game resumes, avoiding lost progression. An environmental reaction can
## request a delay before the automatic ending (hold_next_ending) so the world
## change can be perceived; explicit endings do not wait.
## Every state change is communicated via EventBus.game_state_changed.


const STATE_BOOT: StringName = &"BOOT"
const STATE_MENU: StringName = &"MENU"
const STATE_RUNNING: StringName = &"RUNNING"
const STATE_PAUSED: StringName = &"PAUSED"
const STATE_GAME_OVER: StringName = &"GAME_OVER"
const STATE_ENDING: StringName = &"ENDING"

const PAUSE_MENU: StringName = &"menu"
const PAUSE_LORE: StringName = &"lore"

const GAME_SCENE: String = "res://scenes/main/game.tscn"
const MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"


var _state: StringName = STATE_BOOT
var _pause_reason: StringName = &""
var _pending_ending_id: StringName = &""
## Delay requested by an environmental reaction before showing the pending ending.
## See SignatureMoment: the passage opens and the light fails before the outcome.
var _ending_hold_seconds: float = 0.0
## Ending delay generation. Incremented when scheduling or invalidating; the
## wait coroutine only fires if the captured generation is still current.
## Without this, a restart/death during the wait would leak the ending into the
## new session.
var _ending_epoch: int = 0


func _ready() -> void:
	# processes even with the tree paused, so the game can be resumed.
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.pause_requested.connect(_on_pause_requested)
	EventBus.resume_requested.connect(resume_game)
	# Deferred: the LoreReader reacts to the same signal and pauses before evaluation.
	EventBus.lore_unlocked.connect(_on_lore_unlocked, CONNECT_DEFERRED)


## Starts a new session. From PAUSED/GAME_OVER/ENDING in the game scene, reloads
## game.tscn to clear the session state. From MENU/BOOT, loads the game scene.
## Redundant calls in RUNNING are a no-op. When game.tscn is run directly (F6),
## current_scene is still null during _ready; in that case it does not reload,
## only initializes the session.
func start_new_game() -> void:
	var game_scene_current: bool = _is_game_scene_current()
	var direct_game_boot: bool = (
		_state == STATE_BOOT
		and get_tree().current_scene == null
	)
	var should_reload: bool = game_scene_current and (
		_state == STATE_PAUSED
		or _state == STATE_GAME_OVER
		or _state == STATE_ENDING
	)

	ItemManager.reset_session()
	_pending_ending_id = &""
	_pause_reason = &""
	_reset_ending_hold()
	get_tree().paused = false
	_set_state(STATE_RUNNING)

	if direct_game_boot or (game_scene_current and not should_reload):
		return

	if not ResourceLoader.exists(GAME_SCENE):
		push_error("Main scene not found: %s" % GAME_SCENE)
		return

	get_tree().change_scene_to_file(GAME_SCENE)


## Enters the MENU state without changing the scene. Used by MainMenu at boot
## and by go_to_menu() before loading the menu scene.
func enter_menu_state() -> void:
	get_tree().paused = false
	_pending_ending_id = &""
	_pause_reason = &""
	_reset_ending_hold()
	_set_state(STATE_MENU)


## Returns to the menu: enters MENU, unpauses the tree, releases the mouse, and
## loads menu.tscn if it is not already the current scene.
func go_to_menu() -> void:
	enter_menu_state()

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if _is_menu_scene_current():
		return

	if not ResourceLoader.exists(MENU_SCENE):
		push_warning("Menu scene does not exist yet: %s" % MENU_SCENE)
		return

	get_tree().change_scene_to_file(MENU_SCENE)


## Pauses the game only from RUNNING. The reason distinguishes menu pause
## (&"menu") from lore reader pause (&"lore"), allowing the UI to choose the
## correct overlay.
func pause_game(reason: StringName = PAUSE_MENU) -> void:
	if _state != STATE_RUNNING:
		return

	_pause_reason = reason
	get_tree().paused = true

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_set_state(STATE_PAUSED)


## Resumes the game only from PAUSED. If an ending was evaluated during the
## pause, it is triggered now, after the reading UI has already been closed.
func resume_game() -> void:
	if _state != STATE_PAUSED:
		return

	get_tree().paused = false
	_pause_reason = &""
	_set_state(STATE_RUNNING)

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if not _pending_ending_id.is_empty():
		var ending_id: StringName = _pending_ending_id
		_pending_ending_id = &""
		_request_ending(ending_id)


## Requests that the next automatic ending wait for an environmental reaction
## (for example, the passage that opens on the second item). The delay is
## consumed on the first pending evaluation and does not block explicit
## trigger endings.
func hold_next_ending(seconds: float) -> void:
	_ending_hold_seconds = maxf(_ending_hold_seconds, maxf(0.0, seconds))


## Triggers or schedules an automatic ending, respecting the requested delay.
func _request_ending(ending_id: StringName) -> void:
	if ending_id.is_empty():
		return

	if _ending_hold_seconds <= 0.0:
		trigger_ending(ending_id)
		return

	var hold_seconds: float = _ending_hold_seconds
	_ending_hold_seconds = 0.0
	_ending_epoch += 1
	_trigger_ending_after(hold_seconds, ending_id, _ending_epoch)


## Invalidates any scheduled wait and clears the request. Called when starting a
## session, returning to the menu, dying, or ending; prevents an ending from an
## old session from appearing in the new session.
func _reset_ending_hold() -> void:
	_ending_hold_seconds = 0.0
	_ending_epoch += 1


## Waits for the reaction to finish before showing the ending. If the player
## pauses during the wait, the ending becomes pending again for the next resume.
func _trigger_ending_after(
	seconds: float,
	ending_id: StringName,
	epoch: int,
) -> void:
	await get_tree().create_timer(seconds).timeout

	if epoch != _ending_epoch:
		return

	if _state == STATE_RUNNING:
		trigger_ending(ending_id)
		return

	if _state == STATE_PAUSED and _pending_ending_id.is_empty():
		_pending_ending_id = ending_id


## Single game over entry point (ADR-0004). Only valid in RUNNING; the state
## guard makes the call idempotent. Releases the mouse, enters GAME_OVER, and
## emits EventBus.player_died(cause). The death UI/sequence takes over after.
func trigger_game_over(cause: StringName) -> void:
	if _state != STATE_RUNNING:
		return

	_pending_ending_id = &""
	_pause_reason = &""
	_reset_ending_hold()
	get_tree().paused = false
	_set_state(STATE_GAME_OVER)

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	EventBus.player_died.emit(cause)


## Single ending entry point (ADR-0004). Only valid in RUNNING; the state guard
## makes the call idempotent. Releases the mouse, enters ENDING, and emits
## EventBus.ending_requested(ending_id). The ending UI/sequence takes over after.
func trigger_ending(ending_id: StringName) -> void:
	if _state != STATE_RUNNING:
		return

	_pending_ending_id = &""
	_pause_reason = &""
	_reset_ending_hold()
	get_tree().paused = false
	_set_state(STATE_ENDING)

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	EventBus.ending_requested.emit(ending_id)


## Returns the current global state (one of the STATE_* constants).
func get_state() -> StringName:
	return _state


## Returns the current pause reason: &"menu", &"lore", or empty outside PAUSED.
func get_pause_reason() -> StringName:
	return _pause_reason


## Converts a gameplay pause intent into a menu pause.
func _on_pause_requested() -> void:
	pause_game(PAUSE_MENU)


## Reacts to a lore unlock and evaluates ending progression by querying the
## ItemManager. Deferred to run after the LoreReader has opened and paused. If
## the game is in RUNNING, triggers the ending; if in PAUSED, stores it as
## pending to trigger in resume_game(). Does not duplicate lore state.
func _on_lore_unlocked(_lore_id: StringName) -> void:
	var ready_endings: Array[StringName] = ItemManager.get_ready_ending_ids()

	if ready_endings.is_empty():
		return

	var ending_id: StringName = ready_endings[0]

	if _state == STATE_RUNNING:
		_request_ending(ending_id)
	elif _state == STATE_PAUSED and _pending_ending_id.is_empty():
		_pending_ending_id = ending_id


## Returns true when the current scene is the game scene (game.tscn).
func _is_game_scene_current() -> bool:
	var current_scene: Node = get_tree().current_scene

	return (
		current_scene != null
		and current_scene.scene_file_path == GAME_SCENE
	)


## Returns true when the current scene is the menu scene (main_menu.tscn).
func _is_menu_scene_current() -> bool:
	var current_scene: Node = get_tree().current_scene

	return (
		current_scene != null
		and current_scene.scene_file_path == MENU_SCENE
	)


## Changes the state and emits EventBus.game_state_changed only when the state
## actually changes, avoiding redundant signals.
func _set_state(new_state: StringName) -> void:
	if _state == new_state:
		return

	var previous: StringName = _state
	_state = new_state
	EventBus.game_state_changed.emit(previous, _state)

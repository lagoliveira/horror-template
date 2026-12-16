class_name LevelManager
extends Node
## Loads and unloads sectors without recreating the Player (ADR-0005).
##
## Only changes sectors while RUNNING. Global state arrives via EventBus; the
## GameManager does not reference this node directly. It is the composition root of the
## sector flow: validates/registers SectorData, loads the scene asynchronously,
## unloads the previous sector, and repositions the Player at the spawn.


const STATE_RUNNING: StringName = &"RUNNING"
const DEFAULT_SPAWN: StringName = &"default"


@export_group("References")
## Node3D that receives the current sector instance.
@export var level_container_path: NodePath
## Persistent Player, repositioned on every change (never recreated).
@export var player_path: NodePath
## Fallback Node3D for positioning the Player when the sector spawn is missing.
@export var player_spawn_path: NodePath

@export_group("Sectors")
## List of SectorData registered in _ready(). Resources of other types are
## ignored silently.
@export var sectors: Array[Resource] = []


var _sectors: Dictionary[StringName, SectorData] = {}

var _level_container: Node3D
var _player: Node3D
var _player_spawn: Node3D

var _current_sector: Node3D
var _current_sector_id: StringName = &""
var _current_spawn_id: StringName = &""
var _visited_sectors: Array[StringName] = []

# Last known global state, used as a guard for request_sector_change.
var _game_state: StringName = &""
# Prevents concurrent changes while an asynchronous load is in progress.
var _is_loading: bool = false


## Enters the "level_manager" group, resolves references, registers sectors, and
## starts listening for global state changes.
func _ready() -> void:
	add_to_group(&"level_manager")
	_resolve_nodes()

	for sector in sectors:
		if sector is SectorData:
			register_sector(sector)

	_game_state = GameManager.get_state()
	EventBus.game_state_changed.connect(_on_game_state_changed)


## Leaves the group and disconnects the signal, avoiding a dangling connection on reload.
func _exit_tree() -> void:
	remove_from_group(&"level_manager")

	if EventBus.game_state_changed.is_connected(_on_game_state_changed):
		EventBus.game_state_changed.disconnect(_on_game_state_changed)


## Attempts to register a sector without emitting an error. Returns true when the sector is
## valid and the id does not exist yet; false for null/invalid data or a duplicate.
## Used by regression tests and by callers that handle the failure locally.
func try_register_sector(data: SectorData) -> bool:
	if data == null or not data.is_valid():
		return false

	if _sectors.has(data.id):
		return false

	_sectors[data.id] = data
	return true


## Registers a sector by id. Rejects null/invalid data and duplicate ids,
## logging an error instead of silently overwriting.
func register_sector(data: SectorData) -> void:
	if try_register_sector(data):
		return

	if data == null or not data.is_valid():
		push_error("Invalid SectorData cannot be registered.")
		return

	push_error("Duplicate sector: %s" % data.id)


## Requests a change to a sector/spawn. Rejects outside RUNNING, when a change is already
## in progress, or for an unknown sector, logging a warning/error. On success, starts
## asynchronous loading (does not block the main thread).
func request_sector_change(sector_id: StringName, spawn_id: StringName) -> void:
	if _game_state != STATE_RUNNING:
		push_warning("Sector change rejected outside RUNNING: %s" % _game_state)
		return

	if _is_loading:
		push_warning("A sector change is already in progress.")
		return

	var data := _sectors.get(sector_id) as SectorData

	if data == null:
		push_error("Unknown sector: %s" % sector_id)
		return

	_is_loading = true
	_load_sector_async(data, spawn_id)


## Returns the current sector ID (empty before the first load).
func get_current_sector_id() -> StringName:
	return _current_sector_id


## Returns the display name of the current sector (empty before the first load).
func get_current_sector_display_name() -> String:
	var data := _sectors.get(_current_sector_id) as SectorData

	if data == null:
		return ""

	return data.display_name


## Returns the ID of the spawn used in the last change.
func get_current_spawn_id() -> StringName:
	return _current_spawn_id


## Returns a copy of the sector history visited in this session.
func get_visited_sectors() -> Array[StringName]:
	return _visited_sectors.duplicate()


## Returns true while an asynchronous sector change is in progress.
func is_loading() -> bool:
	return _is_loading


## Resolves LevelContainer, Player, and PlayerSpawn from the exported paths.
## Missing Container/Player is an error; missing PlayerSpawn is only a warning.
func _resolve_nodes() -> void:
	_level_container = get_node_or_null(level_container_path) as Node3D
	_player = get_node_or_null(player_path) as Node3D
	_player_spawn = get_node_or_null(player_spawn_path) as Node3D

	if _level_container == null:
		push_error("LevelManager requires a LevelContainer.")
	if _player == null:
		push_error("LevelManager requires the Player.")
	if _player_spawn == null:
		push_warning("LevelManager has no PlayerSpawn; using the origin as fallback.")


## Loads the sector scene on a separate thread, waiting across frames until completion.
## On any error, clears _is_loading and keeps the current sector intact (does not leave
## the game in a broken state).
func _load_sector_async(data: SectorData, spawn_id: StringName) -> void:
	var scene_path := data.scene.resource_path
	var request_error := ResourceLoader.load_threaded_request(scene_path)

	if request_error != OK:
		push_error("Failed to request sector %s (error %d)." % [data.id, request_error])
		_is_loading = false
		return

	var status := ResourceLoader.load_threaded_get_status(scene_path)

	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		status = ResourceLoader.load_threaded_get_status(scene_path)

	if status != ResourceLoader.THREAD_LOAD_LOADED:
		push_error("Failed to load sector %s (status %d)." % [data.id, status])
		_is_loading = false
		return

	var packed := ResourceLoader.load_threaded_get(scene_path) as PackedScene

	if packed == null:
		push_error("Sector %s is not a valid PackedScene." % data.id)
		_is_loading = false
		return

	_apply_sector(packed, data, spawn_id)
	_is_loading = false


## Unloads the previous sector, instantiates the new one, updates the history, repositions
## the Player, and publishes music/sector. Failure to instantiate keeps the current sector.
func _apply_sector(packed: PackedScene, data: SectorData, spawn_id: StringName) -> void:
	if _current_sector != null and is_instance_valid(_current_sector):
		_current_sector.queue_free()

	_current_sector = packed.instantiate() as Node3D

	if _current_sector == null:
		push_error("Failed to instantiate sector %s." % data.id)
		return

	_level_container.add_child(_current_sector)

	_current_sector_id = data.id
	_current_spawn_id = spawn_id

	if not _visited_sectors.has(data.id):
		_visited_sectors.append(data.id)

	_move_player_to_spawn(data, spawn_id)

	if not data.music_context.is_empty():
		EventBus.music_context_changed.emit(data.music_context)

	EventBus.sector_changed.emit(data.id)


## Moves the Player to the requested spawn, falling back to the sector's first spawn
## and finally to the scene's PlayerSpawn. Does not touch the Player's rotation.
func _move_player_to_spawn(data: SectorData, spawn_id: StringName) -> void:
	if _player == null:
		return

	var target_position := Vector3.ZERO
	var has_position := false

	if data.spawn_points.has(spawn_id):
		target_position = _read_spawn_position(data.spawn_points[spawn_id])
		has_position = true
	elif not data.spawn_points.is_empty():
		target_position = _read_spawn_position(data.spawn_points.values()[0])
		has_position = true

	if not has_position and _player_spawn != null:
		target_position = _player_spawn.global_position

	_player.global_position = target_position


## Interprets a spawn that may be an explicit Vector3 or a Node3D. Unexpected
## values log a warning and fall back to the origin.
func _read_spawn_position(value: Variant) -> Vector3:
	if value is Vector3:
		return value

	if value is Node3D:
		return (value as Node3D).global_position

	push_warning("Invalid spawn point; using the origin.")
	return Vector3.ZERO


## Keeps the last known global state for the sector change guard.
func _on_game_state_changed(_previous: StringName, current: StringName) -> void:
	_game_state = current

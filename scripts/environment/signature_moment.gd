class_name SignatureMoment
extends Node
## One-time environmental reaction when an exploration condition is completed (S1-21).
##
## It does not block doors or change sector flow: when the number of collected
## items reaches the threshold, it visually opens the passage panel, turns off the
## corridor light, silences the ambience, and plays a distant sound. The start is deferred
## until the game returns to RUNNING, so the reaction happens in view of the player
## instead of behind the lore reader.
##
## The final state is reapplied if the sector is reloaded with the condition already
## met (for example, when returning from sector 02), without repeating audio or signals.

## Number of collected items that triggers the moment.
@export var required_item_count: int = 2
## Visual passage panel that slides open.
@export var door_panel_path: NodePath
## Local offset applied to the panel when opening.
@export var door_open_offset: Vector3 = Vector3(2.0, 0.0, 0.0)
## Duration of the panel slide.
@export var door_open_seconds: float = 1.2
## Corridor light that flickers and goes out.
@export var light_path: NodePath
## Total duration of the light failure sequence.
@export var light_failure_seconds: float = 1.4
## Positional player for the distant passage sound.
@export var distant_player_path: NodePath
## Corridor electrical failure player (L3).
@export var light_failure_player_path: NodePath
## Non-positional pressure layer: works when the player's back is turned.
@export var pressure_player_path: NodePath
## Second positional beat, at ~1.8 s, to reward players who turn around.
@export var second_beat_player_path: NodePath
## Short non-positional pulse that confirms the second beat from behind.
@export var second_pulse_player_path: NodePath
## Ambience requested from SoundManager; empty disables the layer.
@export var ambience_id: StringName = &""
## How long the automatic ending waits for the reaction to finish before appearing. The S1-21 QA
## measured 2.4 s as too short for the player to turn (~157°); 3.2 s keeps the
## door/light readable without dragging out the silence too much.
@export var ending_hold_seconds: float = 3.2
## Delay of the second beat within the ending window.
@export var second_beat_delay_seconds: float = 1.8
## Duck applied to music during the window; 0 disables it.
@export var music_duck_db: float = -10.0
## Total duration of the duck (attack + hold + return).
@export var music_duck_seconds: float = 2.8

## Sound caption keys. The HUD translates and queues them one at a time; the text
## describes the sound, not its meaning, so as not to spoil the player's reading.
const CAPTION_OPEN_KEY: StringName = &"CAPTION_SIGNATURE_OPEN"
const CAPTION_SECOND_BEAT_KEY: StringName = &"CAPTION_SIGNATURE_SECOND_BEAT"
const CAPTION_OPEN_SECONDS: float = 2.0
const CAPTION_SECOND_BEAT_SECONDS: float = 1.4

var _armed: bool = false
var _triggered: bool = false
var _door_panel: Node3D
var _light: Light3D
var _distant_player: AudioStreamPlayer3D
var _light_failure_player: AudioStreamPlayer
var _pressure_player: AudioStreamPlayer
var _second_beat_player: AudioStreamPlayer3D
var _second_pulse_player: AudioStreamPlayer
var _door_start: Vector3
var _second_beat_tween: Tween
## Diagnostic flags for the smoke test; actual playback is skipped headless.
var _pressure_fired: bool = false
var _second_beat_fired: bool = false
var _light_failure_fired: bool = false


func _ready() -> void:
	# The tree pauses when the lore reader opens; the moment must continue.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_door_panel = get_node_or_null(door_panel_path) as Node3D
	_light = get_node_or_null(light_path) as Light3D
	_distant_player = get_node_or_null(distant_player_path) as AudioStreamPlayer3D
	_light_failure_player = (
		get_node_or_null(light_failure_player_path) as AudioStreamPlayer
	)
	_pressure_player = get_node_or_null(pressure_player_path) as AudioStreamPlayer
	_second_beat_player = (
		get_node_or_null(second_beat_player_path) as AudioStreamPlayer3D
	)
	_second_pulse_player = (
		get_node_or_null(second_pulse_player_path) as AudioStreamPlayer
	)

	if _door_panel != null:
		_door_start = _door_panel.position

	EventBus.item_collected.connect(_on_item_collected)
	EventBus.game_state_changed.connect(_on_game_state_changed)

	if _is_condition_met():
		_triggered = true
		_apply_final_state()


## Disconnects global signals when leaving the tree (reloaded sector) and cancels
## the pending second beat/duck so they do not leak into the new session.
func _exit_tree() -> void:
	if EventBus.item_collected.is_connected(_on_item_collected):
		EventBus.item_collected.disconnect(_on_item_collected)

	if EventBus.game_state_changed.is_connected(_on_game_state_changed):
		EventBus.game_state_changed.disconnect(_on_game_state_changed)

	if _second_beat_tween != null and _second_beat_tween.is_valid():
		_second_beat_tween.kill()

	_second_beat_tween = null

	if is_instance_valid(SoundManager):
		SoundManager.stop_music_duck()


## Arms the reaction on collection. The actual start is deferred because the same collection opens
## the lore reader and pauses the tree at the end of the frame. The ending hold is only
## requested when an automatic ending is ready, preventing it from leaking into an
## unrelated future ending.
func _on_item_collected(_item_id: StringName) -> void:
	if _armed or _triggered or not _is_condition_met():
		return

	_armed = true
	_arm_ending_hold.call_deferred()
	_start_if_running.call_deferred()


## Asks GameManager for the ending hold only if progression has unlocked one.
func _arm_ending_hold() -> void:
	if not _armed or _triggered:
		return

	if not ItemManager.get_ready_ending_ids().is_empty():
		GameManager.hold_next_ending(ending_hold_seconds)


## Starts the reaction when the game is RUNNING (collection without the lore reader).
func _start_if_running() -> void:
	if not _armed or _triggered:
		return

	if GameManager.get_state() == &"RUNNING":
		_start()


## Resume after the lore reader: the player sees the reaction before the ending.
func _on_game_state_changed(_previous: StringName, current: StringName) -> void:
	if not _armed or _triggered or current != &"RUNNING":
		return

	_start()


## Returns true when the session has already collected enough items.
func _is_condition_met() -> bool:
	return ItemManager.get_collected_item_count() >= required_item_count


## Marks the reaction as executed and triggers the one-time audiovisual response.
func _start() -> void:
	if _triggered:
		return

	_triggered = true
	_play_moment()


## Executes the one-time audiovisual response: pressure, door, light, ambience, and distant
## sound; schedules the second beat to fill the ending window.
func _play_moment() -> void:
	_play_pressure()
	_emit_caption(CAPTION_OPEN_KEY, CAPTION_OPEN_SECONDS)
	_duck_music()
	_open_door()
	_fail_light()
	EventBus.ambience_requested.emit(ambience_id)
	_play_if_audible(_distant_player)
	_schedule_second_beat()


## Plays the non-positional layer that works when the player's back is turned and requests
## the first vibration pulse (low beat).
func _play_pressure() -> void:
	_pressure_fired = true
	_play_if_audible(_pressure_player)
	EventBus.haptic_requested.emit(0.20, 0.55, 0.40)


## Lowers the music so the dark silence does not compete with the beat.
func _duck_music() -> void:
	if music_duck_db >= 0.0 or music_duck_seconds <= 0.0:
		return

	if is_instance_valid(SoundManager):
		SoundManager.duck_music(music_duck_db, music_duck_seconds)


## Schedules the second beat within the window; the tween is killed with the node/sector.
func _schedule_second_beat() -> void:
	if second_beat_delay_seconds <= 0.0:
		_play_second_beat()
		return

	if _second_beat_tween != null and _second_beat_tween.is_valid():
		_second_beat_tween.kill()

	_second_beat_tween = create_tween()
	_second_beat_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_second_beat_tween.tween_interval(second_beat_delay_seconds)
	_second_beat_tween.tween_callback(_play_second_beat)


## Second beat: metal in the corridor + non-positional confirmation pulse.
func _play_second_beat() -> void:
	if not _triggered:
		return

	_second_beat_fired = true
	_play_if_audible(_second_beat_player)
	_play_if_audible(_second_pulse_player)
	_emit_caption(CAPTION_SECOND_BEAT_KEY, CAPTION_SECOND_BEAT_SECONDS)
	EventBus.haptic_requested.emit(0.15, 0.28, 0.22)


## Sends a sound caption to the HUD; the preference is checked in the HUD.
func _emit_caption(caption_key: StringName, duration: float) -> void:
	EventBus.caption_requested.emit(caption_key, duration)


## Starts playback only at runtime with real audio; headless only exercises the
## wiring so it does not leave live streams on teardown.
func _play_if_audible(player: Node) -> void:
	if player == null or DisplayServer.get_name() == "headless":
		return

	if player is AudioStreamPlayer:
		(player as AudioStreamPlayer).play()
	elif player is AudioStreamPlayer3D:
		(player as AudioStreamPlayer3D).play()


## Slides the passage panel out of the opening.
func _open_door() -> void:
	if _door_panel == null:
		return

	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(
		_door_panel,
		"position",
		_door_start + door_open_offset,
		door_open_seconds
	)


## Flickers and turns off the corridor light. If the light uses LightFlicker, disables the
## procedural flicker so the tween can control the energy until blackout.
func _fail_light() -> void:
	_light_failure_fired = true
	_play_if_audible(_light_failure_player)

	if _light == null:
		return

	if _light.get("enabled") != null:
		_light.set("enabled", false)

	var base_energy := _light.light_energy
	var flicker_total := maxf(0.2, light_failure_seconds - 0.25)
	var step := flicker_total / 6.0
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

	for _i in 3:
		tween.tween_property(_light, "light_energy", base_energy * 0.12, step)
		tween.tween_property(_light, "light_energy", base_energy, step)

	tween.tween_property(_light, "light_energy", 0.0, 0.25)


## Applies the final state without animation or audio (reloaded sector).
func _apply_final_state() -> void:
	if _door_panel != null:
		_door_panel.position = _door_start + door_open_offset

	if _light != null:
		if _light.get("enabled") != null:
			_light.set("enabled", false)

		_light.light_energy = 0.0

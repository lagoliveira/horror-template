class_name AudioComponent
extends Component
## Footstep sounds tied to movement (ADR-0003).
##
## The SoundManager handles UI and music; this component handles character
## audio. Consumes context.movement_velocity/is_grounded instead of recalculating
## movement. Without an assigned stream, the component stays silent.


## Footstep player in the scene; if absent, an AudioStreamPlayer3D is created at
## runtime on the SFX bus.
@export var footstep_player_path: NodePath
## Base interval between steps (seconds), modulated by speed.
@export var step_interval: float = 0.45
## Minimum horizontal speed to emit footsteps.
@export var min_speed: float = 0.5
## Footstep stream. Assigned on the Player; if null, the component stays silent.
@export var footstep_stream: AudioStream

@export_group("Footstep Variation")
## Walking footstep variants; empty uses the template's CC0 placeholders.
@export var walk_variants: Array[AudioStream] = []
## Running footstep variants; empty uses the template's CC0 placeholders.
@export var run_variants: Array[AudioStream] = []
## Horizontal speed (units/s) from which running variants are used.
@export var run_speed_threshold: float = 4.0
## Pitch jitter per step, as a fraction (0.04 = ±4%).
@export_range(0.0, 0.2, 0.005) var pitch_jitter: float = 0.04


const DEFAULT_WALK_PATHS: Array[String] = [
	"res://assets/audio/sfx/footstep.wav",
	"res://assets/audio/sfx/footstep_walk_02.wav",
	"res://assets/audio/sfx/footstep_walk_03.wav",
]
const DEFAULT_RUN_PATHS: Array[String] = [
	"res://assets/audio/sfx/footstep_run_01.wav",
	"res://assets/audio/sfx/footstep_run_02.wav",
]


var _footstep_player: AudioStreamPlayer3D
var _step_timer: float = 0.0
var _walk_variants: Array[AudioStream] = []
var _run_variants: Array[AudioStream] = []
var _variant_index: int = 0


func component_id() -> StringName:
	return &"Audio"


## Resolves the footstep player; if absent, creates one on the SFX bus so it
## does not depend on the scene. The stream is optional and can be assigned later.
func on_initialized() -> void:
	_footstep_player = get_node_or_null(footstep_player_path) as AudioStreamPlayer3D

	if _footstep_player == null:
		_footstep_player = AudioStreamPlayer3D.new()
		_footstep_player.name = "FootstepPlayer"
		_footstep_player.bus = &"SFX"
		add_child(_footstep_player)

	# The stream may come from the scene (player.tscn); does not overwrite a stream
	# already configured directly on the player.
	if _footstep_player.stream == null and footstep_stream != null:
		_footstep_player.stream = footstep_stream

	_load_variants()


## Loads the footstep variants: uses the exported arrays when filled and,
## otherwise, the template's CC0 placeholders. Missing files are ignored so the
## component does not break in partial installations.
func _load_variants() -> void:
	_walk_variants.clear()
	_run_variants.clear()

	if walk_variants.is_empty():
		_append_loaded(DEFAULT_WALK_PATHS, _walk_variants)
	else:
		_append_non_null(walk_variants, _walk_variants)

	if run_variants.is_empty():
		_append_loaded(DEFAULT_RUN_PATHS, _run_variants)
	else:
		_append_non_null(run_variants, _run_variants)


## Loads existing paths into the target pool.
func _append_loaded(paths: Array[String], target: Array[AudioStream]) -> void:
	for path in paths:
		var stream := load(path) as AudioStream

		if stream != null:
			target.append(stream)


## Copies non-null streams from an exported array into the internal pool.
func _append_non_null(source: Array[AudioStream], target: Array[AudioStream]) -> void:
	for stream in source:
		if stream != null:
			target.append(stream)


## Emits footsteps based on horizontal speed and floor contact.
## Resets the timer when stopped or airborne; plays only if there is a stream. The
## interval decreases with increasing speed, within a limited range.
func update_from_context(delta: float) -> void:
	if not is_initialized or _footstep_player == null:
		return

	if not context.is_grounded:
		_step_timer = 0.0
		return

	var horizontal_velocity := Vector2(
		context.movement_velocity.x,
		context.movement_velocity.z
	)
	var speed := horizontal_velocity.length()

	if speed < min_speed:
		_step_timer = 0.0
		return

	_step_timer -= delta

	if _step_timer > 0.0:
		return

	var speed_factor := clampf(speed / 3.0, 0.75, 1.5)
	_step_timer = step_interval / speed_factor

	var stream := _pick_step_stream(speed)

	if stream == null:
		return

	_footstep_player.stream = stream
	_footstep_player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	_footstep_player.play()


## Picks the variant round-robin according to speed: running above the
## threshold, walking below. Without variants, keeps the scene's base stream.
func _pick_step_stream(speed: float) -> AudioStream:
	var pool: Array[AudioStream] = _walk_variants

	if speed >= run_speed_threshold and not _run_variants.is_empty():
		pool = _run_variants

	if pool.is_empty():
		return footstep_stream

	_variant_index = (_variant_index + 1) % pool.size()

	return pool[_variant_index]

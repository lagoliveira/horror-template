class_name CameraComponent
extends Component
## Only logic that alters CameraRig/Camera3D (ADR-0001 and ADR-0002).
##
## Consumes and clears context.input_state.look_delta in update_look(), applied
## in CharacterBase._process. Publishes context.camera_yaw for movement. The
## CameraRig/Camera3D nodes are scene nodes, referenced by export; there is no
## get_node at runtime to locate other components.
##
## Visual polish (contained): subtle sway/head-bob based on the character's real
## movement and short shake on death. Both are optional via export for
## accessibility/comfort and do not alter gameplay.

@export_group("References")
## Path to the Node3D that applies yaw (horizontal rotation).
@export var camera_rig_path: NodePath
## Path to the Camera3D that applies pitch and FOV.
@export var camera_path: NodePath

@export_group("Sensitivity")
## Mouse sensitivity (radians per pixel of look_delta).
@export_range(0.0001, 0.02, 0.0001, "or_greater") var mouse_sensitivity: float = 0.0025

@export_group("Limits")
## Lower pitch limit in degrees.
@export_range(-89.0, 0.0, 1.0) var minimum_pitch_degrees: float = -85.0
## Upper pitch limit in degrees.
@export_range(0.0, 89.0, 1.0) var maximum_pitch_degrees: float = 85.0

@export_group("Zoom")
## Default FOV applied in on_initialized().
@export_range(1.0, 179.0, 1.0) var default_fov: float = 75.0
## Target FOV while zoom is held.
@export_range(1.0, 179.0, 1.0) var zoom_fov: float = 45.0
## FOV interpolation speed toward the target.
@export_range(0.1, 30.0, 0.1) var zoom_speed: float = 8.0

@export_group("Camera Feedback")
## Enables subtle sway/head-bob while walking (turn off for comfort).
@export var bob_enabled: bool = true
## Vertical bob amplitude (meters).
@export_range(0.0, 0.08, 0.001) var bob_amplitude: float = 0.010
## Lateral sway amplitude (meters).
@export_range(0.0, 0.08, 0.001) var bob_sway: float = 0.006
## Base bob frequency (cycles per second).
@export_range(0.1, 6.0, 0.1) var bob_frequency: float = 1.7
## Frequency multiplier when running.
@export_range(1.0, 3.0, 0.05) var bob_run_multiplier: float = 1.45
## Return-to-rest speed.
@export_range(1.0, 20.0, 0.5) var bob_return_speed: float = 8.0
## Enables short shake on death events.
@export var shake_enabled: bool = true
## Shake intensity (meters).
@export_range(0.0, 0.2, 0.005) var shake_intensity: float = 0.030
## Shake duration in seconds.
@export_range(0.05, 1.0, 0.05) var shake_duration: float = 0.22

var camera_rig: Node3D
var camera: Camera3D

## Accumulated yaw in radians; mirrored in context.camera_yaw.
var yaw: float = 0.0
## Accumulated pitch in radians, limited by the limit exports.
var pitch: float = 0.0

# Visual feedback state (does not affect gameplay).
var _base_camera_position: Vector3 = Vector3.ZERO
var _bob_time: float = 0.0
var _shake_time_left: float = 0.0
## Persistent preferences resolved once at initialization.
var _settings: Node


func component_id() -> StringName:
	return &"Camera"


## Resolves CameraRig/Camera3D and applies the initial state (yaw/pitch, FOV, and
## make_current). Without valid references, logs an error and the component
## stays inert; the camera does not alter the rest of the character.
func on_initialized() -> void:
	camera_rig = get_node_or_null(camera_rig_path) as Node3D
	camera = get_node_or_null(camera_path) as Camera3D
	_settings = get_node_or_null("/root/SettingsManager")

	if camera_rig == null:
		push_error("CameraComponent needs a valid CameraRig.")
		return

	if camera == null:
		push_error("CameraComponent needs a valid Camera3D.")
		return

	yaw = camera_rig.rotation.y
	pitch = camera.rotation.x
	camera.fov = _base_fov()
	camera.make_current()
	_base_camera_position = camera.position

	_apply_rotation()
	context.camera_yaw = yaw

	# Shake reactive to death (comfort: no shake on the ending).
	if not EventBus.player_died.is_connected(_on_player_died):
		EventBus.player_died.connect(_on_player_died)


func _exit_tree() -> void:
	if EventBus.player_died.is_connected(_on_player_died):
		EventBus.player_died.disconnect(_on_player_died)


## Consumes look_delta (mouse + analog) and applies yaw/pitch with FOV smoothing.
## Clears look_delta after consuming and publishes camera_yaw for movement.
## Without valid references or before initialization, it is a no-op.
func update_look(delta: float) -> void:
	if not is_initialized or camera_rig == null or camera == null:
		return

	var state := context.input_state
	var look_delta := state.look_delta
	var sensitivity := mouse_sensitivity
	var invert := 1.0
	var base_fov := default_fov

	if _settings != null:
		sensitivity *= float(_settings.get("look_sensitivity"))
		invert = -1.0 if bool(_settings.get("invert_y")) else 1.0
		base_fov = float(_settings.get("field_of_view"))

	if not look_delta.is_zero_approx():
		yaw = wrapf(yaw - look_delta.x * sensitivity, -PI, PI)
		pitch = clampf(
			pitch - look_delta.y * sensitivity * invert,
			deg_to_rad(minimum_pitch_degrees),
			deg_to_rad(maximum_pitch_degrees)
		)
		state.look_delta = Vector2.ZERO

	# Zoom follows the base FOV to keep the same zoom-in ratio.
	var zoom_ratio := zoom_fov / maxf(default_fov, 0.001)
	var target_fov := base_fov * zoom_ratio if state.zoom_held else base_fov
	camera.fov = lerpf(camera.fov, target_fov, clampf(zoom_speed * delta, 0.0, 1.0))

	_apply_rotation()
	_apply_camera_feedback(delta)
	context.camera_yaw = yaw


## Effective base FOV: player preference when SettingsManager exists; otherwise
## the default_fov export (useful in isolated test scenes).
func _base_fov() -> float:
	if _settings == null:
		return default_fov

	return float(_settings.get("field_of_view"))


## Returns the current yaw in radians.
func get_yaw() -> float:
	return yaw


## Returns the current pitch in radians.
func get_pitch() -> float:
	return pitch


## Applies yaw on the rig and pitch on the camera, keeping the two nodes separate
## so horizontal rotation does not tilt the horizon.
func _apply_rotation() -> void:
	if camera_rig != null:
		camera_rig.rotation.y = yaw

	if camera != null:
		camera.rotation.x = pitch


## Applies bob/sway and shake as a local camera offset. Does not alter pitch/yaw
## rotation (controlled by _apply_rotation) or gameplay state.
func _apply_camera_feedback(delta: float) -> void:
	if camera == null:
		return

	var offset := Vector3.ZERO
	var roll := 0.0

	if _reduce_motion():
		# Comfort: no bob, sway, or shake; camera returns to rest.
		_bob_time = 0.0
		_shake_time_left = 0.0
	else:
		if bob_enabled:
			offset = _compute_bob_offset(delta)
			# Subtle roll coupled to lateral sway (very small to avoid nausea).
			roll = offset.x * 0.12

		if shake_enabled and _shake_time_left > 0.0:
			_shake_time_left = maxf(_shake_time_left - delta, 0.0)
			var t := _shake_time_left / maxf(shake_duration, 0.001)
			var amp := shake_intensity * t
			offset.x += randf_range(-amp, amp)
			offset.y += randf_range(-amp * 0.6, amp * 0.6)

	camera.position = _base_camera_position + offset
	# Preserves pitch (X) set by _apply_rotation; applies only roll (Z).
	camera.rotation = Vector3(camera.rotation.x, 0.0, roll)


## Accessibility preference resolved in SettingsManager; without the manager,
## the default behavior remains.
func _reduce_motion() -> bool:
	if _settings == null:
		return false

	return bool(_settings.get("reduce_motion"))


## Computes the bob offset from the body's actual horizontal speed.
## Uses velocity (not input) so it does not sway while standing against a wall.
func _compute_bob_offset(delta: float) -> Vector3:
	# No bob when gameplay is disabled (pause/menu/game over).
	if character != null and character.has_method(&"is_gameplay_enabled"):
		if not character.is_gameplay_enabled():
			_bob_time = lerpf(_bob_time, 0.0, clampf(bob_return_speed * delta, 0.0, 1.0))
			var cur := camera.position - _base_camera_position
			return cur.lerp(Vector3.ZERO, clampf(bob_return_speed * delta, 0.0, 1.0))

	var horizontal_speed := _get_horizontal_speed()
	if horizontal_speed > 0.15:
		var freq := bob_frequency
		# Heuristic: above walking speed, treat as running.
		if horizontal_speed > 3.6:
			freq *= bob_run_multiplier
		_bob_time += delta * freq * TAU
		return Vector3(
			sin(_bob_time) * bob_sway,
			sin(_bob_time * 2.0) * bob_amplitude,
			0.0
		)

	# Smooth return to rest to avoid camera jumps.
	_bob_time = lerpf(_bob_time, 0.0, clampf(bob_return_speed * delta, 0.0, 1.0))
	var current := camera.position - _base_camera_position
	return current.lerp(Vector3.ZERO, clampf(bob_return_speed * delta, 0.0, 1.0))


func _get_horizontal_speed() -> float:
	var body := character as CharacterBody3D
	if body == null:
		return 0.0
	var v := body.velocity
	v.y = 0.0
	return v.length()


func _on_player_died(_cause: StringName) -> void:
	if shake_enabled:
		_shake_time_left = shake_duration

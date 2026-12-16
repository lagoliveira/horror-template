class_name MovementComponent
extends Component
## Sole owner of move_and_slide() (ADR-0002).
##
## Reads context.move_intent, converts it to a world direction using
## context.camera_yaw, applies gravity/acceleration, and publishes
## context.movement_velocity and context.is_grounded. Does not read input and
## does not decide intent: it only executes movement from the context state.


@export_group("Fallback")
## Used only when CharacterDefinition does not provide MovementData.
@export var walk_speed: float = 3.0
@export var run_speed: float = 5.0
@export var acceleration: float = 12.0
@export var deceleration: float = 16.0
@export var gravity: float = 9.8
@export var max_fall_speed: float = 30.0


var _body: CharacterBody3D
var _movement_data: MovementData


func component_id() -> StringName:
	return &"Movement"


## Resolves the CharacterBody3D and the movement data from the definition (if
## any). Without a CharacterBody3D, logs an error and physics_step() becomes a
## no-op.
func on_initialized() -> void:
	_body = character as CharacterBody3D

	if _body == null:
		push_error("MovementComponent needs a CharacterBody3D.")
		return

	if context.definition != null:
		_movement_data = context.definition.movement


## Physics step: applies gravity and horizontal movement and calls
## move_and_slide() exactly once. Publishes velocity and is_grounded in the
## context so consumers (audio/camera) do not recalculate movement.
func physics_step(delta: float) -> void:
	if not is_initialized or _body == null:
		return

	_apply_gravity(delta)
	_apply_horizontal_movement(delta)

	_body.move_and_slide()

	context.movement_velocity = _body.velocity
	context.is_grounded = _body.is_on_floor()


## Zeroes horizontal velocity to decelerate quickly without teleporting.
## Used by CharacterBase on the gameplay-enabled-to-disabled transition.
func stop() -> void:
	if _body == null:
		return

	_body.velocity.x = 0.0
	_body.velocity.z = 0.0
	context.movement_velocity = _body.velocity


## Applies gravity when off the floor and limits falling to max_fall_speed.
## On the floor, zeroes any residual negative vertical velocity.
func _apply_gravity(delta: float) -> void:
	if _body.is_on_floor():
		if _body.velocity.y < 0.0:
			_body.velocity.y = 0.0

		return

	_body.velocity.y = maxf(
		_body.velocity.y - _gravity() * delta,
		-_max_fall_speed()
	)


## Converts move_intent (local) into a world direction using camera_yaw and
## brings horizontal velocity toward the target with acceleration/deceleration.
## Yaw is read from the previous frame (written in _process) — at most one frame
## of latency is accepted.
func _apply_horizontal_movement(delta: float) -> void:
	var intent := context.move_intent
	var local_direction := Vector3(intent.x, 0.0, intent.y)

	if local_direction.length_squared() > 1.0:
		local_direction = local_direction.normalized()

	var direction := local_direction.rotated(Vector3.UP, context.camera_yaw)
	var speed := _run_speed() if context.input_state.run else _walk_speed()
	var target_velocity := direction * speed
	var current_acceleration := _acceleration()

	if local_direction.is_zero_approx():
		current_acceleration = _deceleration()

	_body.velocity.x = move_toward(
		_body.velocity.x,
		target_velocity.x,
		current_acceleration * delta
	)
	_body.velocity.z = move_toward(
		_body.velocity.z,
		target_velocity.z,
		current_acceleration * delta
	)


## Movement values: uses MovementData when present, otherwise the exported
## fallback. Kept as helpers to avoid repeating the ternary in the hot path.
func _walk_speed() -> float:
	return _movement_data.walk_speed if _movement_data != null else walk_speed


func _run_speed() -> float:
	return _movement_data.run_speed if _movement_data != null else run_speed


func _acceleration() -> float:
	return _movement_data.acceleration if _movement_data != null else acceleration


func _deceleration() -> float:
	return _movement_data.deceleration if _movement_data != null else deceleration


func _gravity() -> float:
	return _movement_data.gravity if _movement_data != null else gravity


func _max_fall_speed() -> float:
	return _movement_data.max_fall_speed if _movement_data != null else max_fall_speed

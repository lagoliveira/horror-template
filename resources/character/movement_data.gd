class_name MovementData
extends Resource
## Ground movement parameters consumed by MovementComponent.
##
## Configuration data only: the component that owns move_and_slide() reads these
## values; nothing here applies physics or reads input. When absent, the
## component falls back to the exported defaults in itself.


@export_group("Speed")
## Target horizontal speed when walking (units/s).
@export_range(0.1, 20.0, 0.1) var walk_speed: float = 3.0
## Target horizontal speed when running (units/s), applied when the run input
## is active.
@export_range(0.1, 20.0, 0.1) var run_speed: float = 5.0

@export_group("Acceleration")
## Rate at which speed approaches the target when there is movement intent.
@export_range(0.1, 100.0, 0.1) var acceleration: float = 12.0
## Rate at which speed approaches zero when there is no movement intent.
@export_range(0.1, 100.0, 0.1) var deceleration: float = 16.0

@export_group("Gravity")
## Falling acceleration applied when the body is not on the floor (units/s²).
@export_range(0.0, 50.0, 0.1) var gravity: float = 9.8
## Lower limit of vertical speed (terminal fall speed).
@export_range(0.0, 100.0, 0.1) var max_fall_speed: float = 30.0

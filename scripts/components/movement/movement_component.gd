class_name MovementComponent
extends Component
## Único dono de move_and_slide() (ADR-0002).
##
## Lê context.move_intent, converte para direção mundial usando
## context.camera_yaw, aplica gravidade/aceleração e publica
## context.movement_velocity e context.is_grounded. Não lê input e não decide
## intenção: apenas executa o movimento a partir do estado do contexto.


@export_group("Fallback")
## Usados apenas quando a CharacterDefinition não fornece MovementData.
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


## Resolve o CharacterBody3D e os dados de movimento da definição (se houver).
## Sem CharacterBody3D, registra erro e o physics_step() se torna no-op.
func on_initialized() -> void:
	_body = character as CharacterBody3D

	if _body == null:
		push_error("MovementComponent precisa de um CharacterBody3D.")
		return

	if context.definition != null:
		_movement_data = context.definition.movement


## Passo de física: aplica gravidade e movimento horizontal e chama
## move_and_slide() exatamente uma vez. Publica velocity e is_grounded no
## contexto para os consumidores (áudio/câmera) não recalcularem movimento.
func physics_step(delta: float) -> void:
	if not is_initialized or _body == null:
		return

	_apply_gravity(delta)
	_apply_horizontal_movement(delta)

	_body.move_and_slide()

	context.movement_velocity = _body.velocity
	context.is_grounded = _body.is_on_floor()


## Zera a velocidade horizontal para desacelerar rapidamente sem teleportar.
## Usado pelo CharacterBase na transição de gameplay habilitado para desabilitado.
func stop() -> void:
	if _body == null:
		return

	_body.velocity.x = 0.0
	_body.velocity.z = 0.0
	context.movement_velocity = _body.velocity


## Aplica gravidade quando fora do chão e limita a queda a max_fall_speed.
## No chão, zera a velocidade vertical negativa residual.
func _apply_gravity(delta: float) -> void:
	if _body.is_on_floor():
		if _body.velocity.y < 0.0:
			_body.velocity.y = 0.0

		return

	_body.velocity.y = maxf(
		_body.velocity.y - _gravity() * delta,
		-_max_fall_speed()
	)


## Converte move_intent (local) em direção mundial usando camera_yaw e aproxima
## a velocidade horizontal do alvo com aceleração/desaceleração. O yaw é lido do
## frame anterior (escrito em _process) — latência de no máximo um frame aceita.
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


## Valores de movimento: usa MovementData quando presente, senão o fallback
## exportado. Mantidos como helpers para não repetir o ternário no hot path.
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

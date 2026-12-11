class_name CameraComponent
extends Component
## Única lógica que altera CameraRig/Camera3D (ADR-0001 e ADR-0002).
##
## Consome e zera context.input_state.look_delta em update_look(), aplicado no
## _process do CharacterBase. Publica context.camera_yaw para o movimento. Os
## nós CameraRig/Camera3D são de cena, referenciados por export; não há get_node
## em runtime para localizar outros componentes.
##
## Polimento visual (contido): sway/head-bob sutil baseado no movimento real do
## personagem e shake curto em morte. Ambos são opcionais por export para
## acessibilidade/conforto e não alteram gameplay.

@export_group("Referências")
## Caminho para o Node3D que aplica yaw (rotação horizontal).
@export var camera_rig_path: NodePath
## Caminho para a Camera3D que aplica pitch e FOV.
@export var camera_path: NodePath

@export_group("Sensibilidade")
## Sensibilidade do mouse (radianos por pixel de look_delta).
@export_range(0.0001, 0.02, 0.0001, "or_greater") var mouse_sensitivity: float = 0.0025

@export_group("Limites")
## Limite inferior de pitch em graus.
@export_range(-89.0, 0.0, 1.0) var minimum_pitch_degrees: float = -85.0
## Limite superior de pitch em graus.
@export_range(0.0, 89.0, 1.0) var maximum_pitch_degrees: float = 85.0

@export_group("Zoom")
## FOV padrão aplicado em on_initialized().
@export_range(1.0, 179.0, 1.0) var default_fov: float = 75.0
## FOV alvo enquanto o zoom está segurado.
@export_range(1.0, 179.0, 1.0) var zoom_fov: float = 45.0
## Velocidade de interpolação do FOV em direção ao alvo.
@export_range(0.1, 30.0, 0.1) var zoom_speed: float = 8.0

@export_group("Feedback de Câmera")
## Habilita sway/head-bob sutil ao caminhar (desligue para conforto).
@export var bob_enabled: bool = true
## Amplitude vertical do bob (metros).
@export_range(0.0, 0.08, 0.001) var bob_amplitude: float = 0.010
## Amplitude lateral do sway (metros).
@export_range(0.0, 0.08, 0.001) var bob_sway: float = 0.006
## Frequência base do bob (ciclos por segundo).
@export_range(0.1, 6.0, 0.1) var bob_frequency: float = 1.7
## Multiplicador de frequência ao correr.
@export_range(1.0, 3.0, 0.05) var bob_run_multiplier: float = 1.45
## Velocidade de retorno ao repouso.
@export_range(1.0, 20.0, 0.5) var bob_return_speed: float = 8.0
## Habilita shake curto em eventos de morte.
@export var shake_enabled: bool = true
## Intensidade do shake (metros).
@export_range(0.0, 0.2, 0.005) var shake_intensity: float = 0.030
## Duração do shake em segundos.
@export_range(0.05, 1.0, 0.05) var shake_duration: float = 0.22

var camera_rig: Node3D
var camera: Camera3D

## Yaw acumulado em radianos; espelhado em context.camera_yaw.
var yaw: float = 0.0
## Pitch acumulado em radianos, limitado pelos exports de limite.
var pitch: float = 0.0

# Estado do feedback visual (não afeta gameplay).
var _base_camera_position: Vector3 = Vector3.ZERO
var _bob_time: float = 0.0
var _shake_time_left: float = 0.0
## Preferências persistentes resolvidas uma vez na inicialização.
var _settings: Node


func component_id() -> StringName:
	return &"Camera"


## Resolve CameraRig/Camera3D e aplica o estado inicial (yaw/pitch, FOV e
## make_current). Sem referências válidas, registra erro e o componente fica
## inerte; a câmera não altera o resto do personagem.
func on_initialized() -> void:
	camera_rig = get_node_or_null(camera_rig_path) as Node3D
	camera = get_node_or_null(camera_path) as Camera3D
	_settings = get_node_or_null("/root/SettingsManager")

	if camera_rig == null:
		push_error("CameraComponent precisa de um CameraRig válido.")
		return

	if camera == null:
		push_error("CameraComponent precisa de uma Camera3D válida.")
		return

	yaw = camera_rig.rotation.y
	pitch = camera.rotation.x
	camera.fov = _base_fov()
	camera.make_current()
	_base_camera_position = camera.position

	_apply_rotation()
	context.camera_yaw = yaw

	# Shake reativo a morte (conforto: sem shake no ending).
	if not EventBus.player_died.is_connected(_on_player_died):
		EventBus.player_died.connect(_on_player_died)


func _exit_tree() -> void:
	if EventBus.player_died.is_connected(_on_player_died):
		EventBus.player_died.disconnect(_on_player_died)


## Consome look_delta (mouse + analógico) e aplica yaw/pitch com suavização de
## FOV. Zera look_delta após consumir e publica camera_yaw para o movimento.
## Sem referências válidas ou antes da inicialização, é no-op.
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

	# O zoom acompanha o FOV base para manter a mesma proporção de aproximação.
	var zoom_ratio := zoom_fov / maxf(default_fov, 0.001)
	var target_fov := base_fov * zoom_ratio if state.zoom_held else base_fov
	camera.fov = lerpf(camera.fov, target_fov, clampf(zoom_speed * delta, 0.0, 1.0))

	_apply_rotation()
	_apply_camera_feedback(delta)
	context.camera_yaw = yaw


## FOV base efetivo: preferência do jogador quando o SettingsManager existe;
## caso contrário, o export default_fov (útil em cenas isoladas de teste).
func _base_fov() -> float:
	if _settings == null:
		return default_fov

	return float(_settings.get("field_of_view"))


## Retorna o yaw atual em radianos.
func get_yaw() -> float:
	return yaw


## Retorna o pitch atual em radianos.
func get_pitch() -> float:
	return pitch


## Aplica yaw no rig e pitch na câmera, mantendo os dois nós separados para que
## a rotação horizontal não incline o horizonte.
func _apply_rotation() -> void:
	if camera_rig != null:
		camera_rig.rotation.y = yaw

	if camera != null:
		camera.rotation.x = pitch


## Aplica bob/sway e shake como offset local da câmera. Não altera rotação de
## pitch/yaw (controladas por _apply_rotation) nem estado de gameplay.
func _apply_camera_feedback(delta: float) -> void:
	if camera == null:
		return

	var offset := Vector3.ZERO
	var roll := 0.0

	if _reduce_motion():
		# Conforto: sem bob, sway ou shake; câmera volta ao repouso.
		_bob_time = 0.0
		_shake_time_left = 0.0
	else:
		if bob_enabled:
			offset = _compute_bob_offset(delta)
			# Roll sutil acoplado ao sway lateral (muito pequeno para evitar náusea).
			roll = offset.x * 0.12

		if shake_enabled and _shake_time_left > 0.0:
			_shake_time_left = maxf(_shake_time_left - delta, 0.0)
			var t := _shake_time_left / maxf(shake_duration, 0.001)
			var amp := shake_intensity * t
			offset.x += randf_range(-amp, amp)
			offset.y += randf_range(-amp * 0.6, amp * 0.6)

	camera.position = _base_camera_position + offset
	# Preserva pitch (X) definido por _apply_rotation; aplica apenas roll (Z).
	camera.rotation = Vector3(camera.rotation.x, 0.0, roll)


## Preferência de acessibilidade resolvida no SettingsManager; sem manager, o
## comportamento padrão permanece.
func _reduce_motion() -> bool:
	if _settings == null:
		return false

	return bool(_settings.get("reduce_motion"))


## Calcula offset de bob a partir da velocidade horizontal real do corpo.
## Usa velocidade (não input) para não balançar parado contra parede.
func _compute_bob_offset(delta: float) -> Vector3:
	# Sem bob quando gameplay desabilitado (pausa/menu/game over).
	if character != null and character.has_method(&"is_gameplay_enabled"):
		if not character.is_gameplay_enabled():
			_bob_time = lerpf(_bob_time, 0.0, clampf(bob_return_speed * delta, 0.0, 1.0))
			var cur := camera.position - _base_camera_position
			return cur.lerp(Vector3.ZERO, clampf(bob_return_speed * delta, 0.0, 1.0))

	var horizontal_speed := _get_horizontal_speed()
	if horizontal_speed > 0.15:
		var freq := bob_frequency
		# Heurística: acima da velocidade de caminhada, trata como corrida.
		if horizontal_speed > 3.6:
			freq *= bob_run_multiplier
		_bob_time += delta * freq * TAU
		return Vector3(
			sin(_bob_time) * bob_sway,
			sin(_bob_time * 2.0) * bob_amplitude,
			0.0
		)

	# Retorno suave ao repouso para evitar salto de câmera.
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

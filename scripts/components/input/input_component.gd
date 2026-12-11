class_name InputComponent
extends Component
## Único leitor de Input/InputEvent do personagem (ADR-0002).
##
## Acumula mouse em _unhandled_input, amostra as ações em collect_physics() e
## publica um InputState no CharacterContext. Nenhum outro componente ou estado
## chama Input.* para gameplay. Publica intenções, não aplica estado de gameplay.


@export_group("Ações de Movimento")
## Ações canônicas do InputMap para o eixo de movimento. O perfil de input é
## resolvido no project.godot, não aqui.
@export var move_left_action: StringName = &"move_left"
@export var move_right_action: StringName = &"move_right"
@export var move_forward_action: StringName = &"move_forward"
@export var move_backward_action: StringName = &"move_backward"

@export_group("Ações de Look")
## Ações de analógico para o look (o mouse é tratado por InputEventMouseMotion).
@export var look_left_action: StringName = &"look_left"
@export var look_right_action: StringName = &"look_right"
@export var look_up_action: StringName = &"look_up"
@export var look_down_action: StringName = &"look_down"

@export_group("Ações")
@export var run_action: StringName = &"run"
@export var interact_action: StringName = &"interact"
@export var status_action: StringName = &"check_status"
@export var pause_action: StringName = &"pause"
@export var flashlight_action: StringName = &"flashlight"
@export var zoom_action: StringName = &"zoom"

@export_group("Look")
## Velocidade do analógico convertida para "pixels" de look por segundo.
@export_range(1.0, 3000.0, 1.0) var gamepad_look_speed: float = 600.0

@export_group("Mouse")
## Captura o mouse ao habilitar o gameplay (ignorado em headless).
@export var capture_mouse: bool = true


## Espelha _gameplay_enabled do CharacterBase. Quando false, publica InputState
## zerado, mantendo a leitura de eventos apenas para a UI.
var gameplay_enabled: bool = true

var _mouse_captured: bool = false


func component_id() -> StringName:
	return &"Input"


## Acumula o movimento relativo do mouse em look_delta quando o gameplay está
## ativo e o mouse está capturado. Eventos de mouse não são ações do InputMap.
func _unhandled_input(event: InputEvent) -> void:
	if not is_initialized or not gameplay_enabled:
		return

	var mouse_motion := event as InputEventMouseMotion

	if mouse_motion != null:
		if _mouse_captured:
			context.input_state.look_delta += mouse_motion.relative
			get_viewport().set_input_as_handled()

		return


## Amostra todas as ações e grava no InputState do contexto. Chamado no início
## do pipeline de física. Com gameplay desabilitado, reseta o estado em vez de
## ler ações, garantindo que menu/pausa não movam o personagem.
func collect_physics() -> void:
	if not is_initialized:
		return

	var state := context.input_state

	if not gameplay_enabled:
		state.reset()
		return

	state.move = Input.get_vector(
		move_left_action,
		move_right_action,
		move_forward_action,
		move_backward_action
	)

	var gamepad_look := Input.get_vector(
		look_left_action,
		look_right_action,
		look_up_action,
		look_down_action
	)

	state.look_delta += gamepad_look * gamepad_look_speed * get_physics_process_delta_time()

	state.run = Input.is_action_pressed(run_action)
	state.interact_pressed = Input.is_action_just_pressed(interact_action)
	state.interact_held = Input.is_action_pressed(interact_action)
	state.pause_pressed = Input.is_action_just_pressed(pause_action)
	state.status_pressed = Input.is_action_just_pressed(status_action)
	state.flashlight_pressed = Input.is_action_just_pressed(flashlight_action)
	state.zoom_held = Input.is_action_pressed(zoom_action)


## Habilita/desabilita o gameplay e ajusta a captura do mouse. Ao desabilitar,
## reseta o InputState para não deixar intenções residuais.
func set_gameplay_enabled(enabled: bool) -> void:
	gameplay_enabled = enabled

	if context != null and not enabled:
		context.input_state.reset()

	if enabled:
		_capture_mouse_if_requested()
	else:
		_release_mouse()


## Retorna true quando o gameplay está habilitado para o componente.
func is_gameplay_enabled() -> bool:
	return gameplay_enabled


## Retorna true quando o mouse está capturado por este componente.
func is_mouse_captured() -> bool:
	return _mouse_captured


## Captura o mouse se solicitado; nunca captura em headless (sem DisplayServer).
func _capture_mouse_if_requested() -> void:
	if not capture_mouse:
		return

	if DisplayServer.get_name() == "headless":
		return

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_mouse_captured = true


## Libera o mouse apenas se ele foi capturado por este componente, evitando
## mexer no modo de mouse controlado por outra tela.
func _release_mouse() -> void:
	if not _mouse_captured:
		return

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_mouse_captured = false


## Garante que o mouse seja liberado ao sair da árvore (cena recarregada).
func _exit_tree() -> void:
	_release_mouse()

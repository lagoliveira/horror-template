class_name CharacterBase
extends CharacterBody3D
## Composition root do personagem (ADR-0001 e ADR-0002).
##
## É o único dono do pipeline: inicializa contexto/componentes/HSM, executa o
## gameplay em _physics_process e o look da câmera em _process. Não lê input
## diretamente, não chama move_and_slide() e não implementa _update() de estado.
## Componentes e estados apenas executam/decidem; a ordem aqui é determinística.


const STATE_RUNNING: StringName = &"RUNNING"

const COMPONENT_INPUT: StringName = &"Input"
const COMPONENT_MOVEMENT: StringName = &"Movement"
const COMPONENT_CAMERA: StringName = &"Camera"
const COMPONENT_INTERACTION: StringName = &"Interaction"
const COMPONENT_AUDIO: StringName = &"Audio"
const COMPONENT_LIGHT: StringName = &"Light"

const EVENT_TO_MOVE: StringName = &"to_move"
const EVENT_TO_IDLE: StringName = &"to_idle"


## Definição data-driven do personagem; obrigatória e validada na inicialização.
@export var character_definition: CharacterDefinition

@onready var component_container: ComponentContainer = (
	get_node_or_null("Components") as ComponentContainer
)

@onready var character_state_machine: CharacterStateMachine = (
	get_node_or_null("CharacterStateMachine") as CharacterStateMachine
)

## Contexto compartilhado, criado em _initialize() e injetado nos componentes.
var character_context: CharacterContext
var is_initialized: bool = false

# true somente quando o estado global é RUNNING; ver _on_game_state_changed.
var _gameplay_enabled: bool = false


func _ready() -> void:
	if not _initialize():
		return

	EventBus.game_state_changed.connect(_on_game_state_changed)
	# Sincroniza com o estado atual: se o player nascer antes do GameManager,
	# o gameplay começa desabilitado até o próximo sinal.
	_on_game_state_changed(&"", GameManager.get_state())


func _exit_tree() -> void:
	# Desconecta para não deixar conexão pendurada em cena recarregada.
	if EventBus.game_state_changed.is_connected(_on_game_state_changed):
		EventBus.game_state_changed.disconnect(_on_game_state_changed)


func _physics_process(delta: float) -> void:
	if not is_initialized or not _gameplay_enabled:
		return

	_run_gameplay_pipeline(delta)


func _process(delta: float) -> void:
	if not is_initialized:
		return

	# O look roda fora da física para suavidade visual; update_look consome e
	# zera context.input_state.look_delta.
	var camera := get_component(COMPONENT_CAMERA) as CameraComponent

	if camera != null:
		camera.update_look(delta)

	if component_container != null:
		for component in component_container.get_components():
			component._process_component(delta)


## Inicializa o personagem de forma idempotente. Valida os filhos e a definição,
## aplica camadas, cria o contexto, inicializa componentes e HSM e dispara o hook
## _on_character_initialized(). Retorna false (com erro) se algo essencial falta,
## deixando o personagem inerte em vez de parcialmente configurado.
func _initialize() -> bool:
	if is_initialized:
		return true

	if component_container == null:
		push_error("CharacterBase precisa de um filho 'Components' com ComponentContainer.")
		return false

	if character_state_machine == null:
		push_error("CharacterBase precisa de um filho 'CharacterStateMachine'.")
		return false

	if character_definition == null:
		push_error("CharacterBase precisa de uma CharacterDefinition.")
		return false

	if not character_definition.is_valid():
		push_error("CharacterDefinition atribuída ao CharacterBase é inválida.")
		return false

	_apply_definition_config()

	character_context = CharacterContext.new()

	if not character_context.initialize(self, character_definition):
		push_error("Não foi possível inicializar o CharacterContext.")
		return false

	if not component_container.initialize(self, character_context):
		push_error("Não foi possível inicializar o ComponentContainer.")
		return false

	character_context.set_component_container(component_container)
	component_container.notify_character_ready()
	_setup_state_machine()

	is_initialized = true
	_on_character_initialized()
	return true


## Resolve as camadas de física pelos nomes semânticos da definição, usando a
## tabela canônica de PhysicsLayers. Nunca usa números de camada soltos.
func _apply_definition_config() -> void:
	var layer_name: StringName = StringName(
		character_definition.physics_layers.get("layer", &"player")
	)
	var mask_names: Array = character_definition.physics_layers.get("mask", [])

	set_collision_layer(PhysicsLayers.mask_for([layer_name]))
	set_collision_mask(PhysicsLayers.mask_for(mask_names))


## Configura a HSM em modo MANUAL: registra as transições Idle <-> Move, injeta o
## contexto e ativa o HSM. A ordem importa: setup/transições antes de initialize,
## e set_active(true) por último para o estado inicial entrar.
func _setup_state_machine() -> void:
	var idle_state := character_state_machine.get_node_or_null("IdleState") as LimboState
	var move_state := character_state_machine.get_node_or_null("MoveState") as LimboState

	if idle_state == null or move_state == null:
		push_error("CharacterStateMachine precisa dos estados IdleState e MoveState.")
		return

	character_state_machine.setup(character_context)
	character_state_machine.add_transition(idle_state, move_state, EVENT_TO_MOVE)
	character_state_machine.add_transition(move_state, idle_state, EVENT_TO_IDLE)
	character_state_machine.initialize(self)
	character_state_machine.set_active(true)


## Executa a ordem canônica do gameplay (ADR-0002): 1) input, 2) HSM, 3) único
## move_and_slide(), 4) interação, 5) áudio, 6) luz, 7) intenções globais e 8)
## hooks dos componentes. Qualquer componente ausente é ignorado (opcional).
func _run_gameplay_pipeline(delta: float) -> void:
	var input := get_component(COMPONENT_INPUT) as InputComponent

	if input != null:
		input.collect_physics()

	if character_state_machine != null and character_state_machine.is_active():
		character_state_machine.update(delta)

	var movement := get_component(COMPONENT_MOVEMENT) as MovementComponent

	if movement != null:
		movement.physics_step(delta)

	var interaction := get_component(COMPONENT_INTERACTION) as InteractionComponent

	if interaction != null:
		interaction.evaluate()

	var audio := get_component(COMPONENT_AUDIO) as AudioComponent

	if audio != null:
		audio.update_from_context(delta)

	var light := get_component(COMPONENT_LIGHT) as LightComponent

	if light != null:
		light.update_from_context(delta)

	_handle_global_intents()

	if component_container != null:
		for component in component_container.get_components():
			component._physics_process_component(delta)


## Converte intenções one-shot do InputState em sinais globais (pausa/status) e
## limpa os one-shots ao final, garantindo que cada pressionamento seja
## consumido exatamente uma vez.
func _handle_global_intents() -> void:
	if character_context == null:
		return

	var state := character_context.input_state

	if state.pause_pressed:
		EventBus.pause_requested.emit()

	if state.status_pressed:
		EventBus.status_requested.emit()

	state.clear_one_shot()


## Reage à mudança de estado global (ADR-0002, seção 6). Mantém _gameplay_enabled
## e propaga ao InputComponent. Na transição de habilitado para desabilitado,
## zera a velocidade horizontal do corpo uma única vez via MovementComponent.stop().
func _on_game_state_changed(_previous: StringName, current: StringName) -> void:
	var enabled := current == STATE_RUNNING
	var was_enabled := _gameplay_enabled

	_gameplay_enabled = enabled

	var input := get_component(COMPONENT_INPUT) as InputComponent

	if input != null:
		input.set_gameplay_enabled(enabled)

	if was_enabled and not enabled:
		var movement := get_component(COMPONENT_MOVEMENT) as MovementComponent

		if movement != null:
			movement.stop()


## Atalho para obter um componente pelo ID. Retorna null durante a
## inicialização ou quando o componente opcional não existe.
func get_component(component_id: StringName) -> Node:
	if component_container == null:
		return null

	return component_container.get_component(component_id)


## Retorna true quando o gameplay está habilitado (estado global RUNNING).
func is_gameplay_enabled() -> bool:
	return _gameplay_enabled


## Hook para subclasses reagirem ao fim da inicialização. O padrão é no-op;
## Player sobrescreve para emitir EventBus.player_spawned.
func _on_character_initialized() -> void:
	pass

class_name CharacterContext
extends RefCounted
## Estado compartilhado de um personagem durante a sessão.
##
## O contexto não lê input nem aplica física. Ele apenas carrega o estado que os
## componentes e a HSM trocam entre si (ADR-0001 e ADR-0002). É o único canal de
## comunicação entre componentes, estados e o CharacterBase.


## Personagem dono do contexto.
var character: Node3D
## Definição usada na inicialização; fornece MovementData e camadas de física.
var definition: CharacterDefinition
## Container de componentes, usado para lookup por ID.
var component_container: Node

## Intenções publicadas pelo InputComponent (leitor único de input).
var input_state: InputState = InputState.new()

## Direção desejada no espaço local (x = strafe, y = forward), escrita pelos
## estados da HSM e consumida pelo MovementComponent.
var move_intent: Vector2 = Vector2.ZERO
## Resultado do último physics_step(): true quando o corpo está no chão.
var is_grounded: bool = false
## Velocidade resultante publicada pelo MovementComponent para áudio/câmera.
var movement_velocity: Vector3 = Vector3.ZERO
## Yaw da câmera em radianos, escrito pelo CameraComponent e usado pelo
## MovementComponent para converter intenção local em direção mundial.
var camera_yaw: float = 0.0
## Alvo de interação atual (ou null), escrito pelo InteractionComponent.
var interaction_target: Node = null

var is_initialized: bool = false


## Inicializa o contexto com personagem e definição válidos. Retorna true em caso
## de sucesso ou chamada repetida; retorna false e registra erro se algum
## argumento for nulo ou a definição for inválida.
func initialize(p_character: Node3D, p_definition: CharacterDefinition) -> bool:
	if is_initialized:
		return true

	if p_character == null:
		push_error("CharacterContext precisa de um personagem.")
		return false

	if p_definition == null:
		push_error("CharacterContext precisa de uma CharacterDefinition.")
		return false

	if not p_definition.is_valid():
		push_error("CharacterDefinition inválida no CharacterContext.")
		return false

	character = p_character
	definition = p_definition
	is_initialized = true
	return true


## Registra o container de componentes após ele ser inicializado. Chamado uma vez
## pelo CharacterBase; não valida o argumento para permitir o encadeamento atual.
func set_component_container(container: Node) -> void:
	component_container = container


## Retorna o componente registrado para component_id, ou null se o container
## ainda não foi definido ou o ID não existe.
func get_component(component_id: StringName) -> Node:
	if component_container == null:
		return null

	return component_container.get_component(component_id)


## Limpa o alvo de interação. Usado quando o foco é perdido, evitando que
## consumidores mantenham referência a um alvo já inválido.
func clear_interaction_target() -> void:
	interaction_target = null

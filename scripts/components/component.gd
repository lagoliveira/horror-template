class_name Component
extends Node
## Base de todo comportamento de personagem (ADR-0001).
##
## O componente não agenda o próprio processamento: o CharacterBase executa o
## pipeline e chama os métodos explícitos ou os hooks _process_component e
## _physics_process_component. Componentes nunca localizam outros via get_node();
## dependências vêm por injeção em initialize().


## Personagem dono do componente, injetado por ComponentContainer.initialize().
var character: Node3D
## Estado compartilhado do personagem, injetado na inicialização.
var context: CharacterContext
## Container de componentes, usado para lookup por ID (get_component).
var container: Node

var is_initialized: bool = false


## Injeta as dependências do componente uma única vez. Retorna true em caso de
## sucesso e em chamadas repetidas (idempotente); retorna false e registra erro
## quando personagem, contexto ou container é nulo. Não agenda processamento.
func initialize(
	p_character: Node3D,
	p_context: CharacterContext,
	p_container: Node
) -> bool:
	if is_initialized:
		return true

	if p_character == null:
		push_error("Component %s precisa de um personagem." % name)
		return false

	if p_context == null:
		push_error("Component %s precisa de um CharacterContext." % name)
		return false

	if p_container == null:
		push_error("Component %s precisa de um ComponentContainer." % name)
		return false

	character = p_character
	context = p_context
	container = p_container
	is_initialized = true
	return true


## ID único do componente usado pelo container. O padrão é o nome do nó;
## subclasses estáveis devem retornar um ID PascalCase explícito.
func component_id() -> StringName:
	return name


## Atalho para obter outro componente pelo ID. Retorna null antes da injeção ou
## quando o ID não existe; consumidores devem tratar o caso nulo (componente
## opcional ausente).
func get_component(component_id: StringName) -> Node:
	if container == null:
		return null

	return container.get_component(component_id)


## Hook chamado uma vez após a injeção ser concluída. Subclasses sobrescrevem
## para resolver referências de cena; o padrão é no-op.
func on_initialized() -> void:
	pass


## Hook chamado quando o personagem inteiro terminou de inicializar (contexto,
## componentes e HSM prontos). O padrão é no-op.
func on_character_ready() -> void:
	pass


## Hook opcional executado ao fim do pipeline de física do CharacterBase.
## O padrão é no-op; não substitui _physics_process próprio.
func _physics_process_component(_delta: float) -> void:
	pass


## Hook opcional executado no _process do CharacterBase. O padrão é no-op;
## não substitui _process próprio.
func _process_component(_delta: float) -> void:
	pass

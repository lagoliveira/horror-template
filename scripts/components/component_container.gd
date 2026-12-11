class_name ComponentContainer
extends Node
## Registro e injeção de componentes (ADR-0001).
##
## O container descobre os filhos que são Component, valida IDs únicos e injeta
## personagem, contexto e container. Ele não agenda processamento: é um
## registro, não um scheduler. O pipeline pertence ao CharacterBase.


## Personagem dono dos componentes, injetado por CharacterBase.
var character: Node3D
## Contexto compartilhado, injetado pelo CharacterBase.
var context: CharacterContext

var is_initialized: bool = false

var _components: Dictionary[StringName, Component] = {}


## Inicializa o registro e injeta as dependências nos filhos Component. Retorna
## true em caso de sucesso ou chamada repetida; retorna false e registra erro se
## personagem ou contexto for nulo. Componentes com ID vazio/duplicado ou que
## falham na injeção são reportados e ignorados, sem derrubar o container.
func initialize(p_character: Node3D, p_context: CharacterContext) -> bool:
	if is_initialized:
		return true

	if p_character == null:
		push_error("ComponentContainer precisa de um personagem.")
		return false

	if p_context == null:
		push_error("ComponentContainer precisa de um CharacterContext.")
		return false

	character = p_character
	context = p_context

	_register_child_components()

	is_initialized = true
	return true


## Retorna o componente registrado para component_id, ou null se ausente.
## Consumidores devem assumir que qualquer componente é opcional.
func get_component(component_id: StringName) -> Node:
	return _components.get(component_id) as Node


## Retorna true se houver um componente registrado com o ID dado.
func has_component(component_id: StringName) -> bool:
	return _components.has(component_id)


## Retorna uma lista com todos os componentes registrados, na ordem do
## dicionário. Útil para rodar hooks sem acoplar a IDs específicos.
func get_components() -> Array[Component]:
	var result: Array[Component] = []
	result.assign(_components.values())
	return result


## Retorna quantos componentes foram registrados com sucesso.
func get_component_count() -> int:
	return _components.size()


## Notifica todos os componentes de que o personagem está pronto, chamando
## on_character_ready() uma única vez por componente.
func notify_character_ready() -> void:
	for component in _components.values():
		component.on_character_ready()


## Varre os filhos, injeta dependências e registra os Component válidos. IDs
## vazios ou duplicados e falhas de initialize() geram push_error e o componente
## problemático é mantido fora do registro.
func _register_child_components() -> void:
	for child in get_children():
		if child is not Component:
			continue

		var component := child as Component
		var component_id := component.component_id()

		if component_id.is_empty():
			push_error("Componente sem ID: %s" % component.name)
			continue

		if _components.has(component_id):
			push_error("ID de componente duplicado: %s" % component_id)
			continue

		if not component.initialize(character, context, self):
			push_error("Falha ao inicializar o componente: %s" % component_id)
			continue

		_components[component_id] = component
		component.on_initialized()

class_name InteractionComponent
extends Component
## Foco e hold para interação contextual (ADR-0002).
##
## Usa um RayCast3D fornecido pela cena e chama métodos do alvo por duck typing:
## interact(character) e, opcionalmente, interact_hold(character, delta). Não
## conhece tipos concretos de interativo nem altera o estado global.


@export_group("Referências")
## RayCast3D que define direção/alcance do foco de interação.
@export var raycast_path: NodePath

@export_group("Alcance")
## Distância de interação aplicada ao target_position do raycast.
@export_range(0.1, 20.0, 0.1) var interaction_distance: float = 3.0


var _raycast: RayCast3D
var _focus: Node = null


func component_id() -> StringName:
	return &"Interaction"


## Resolve o RayCast3D, ajusta o alcance e restringe a máscara a interactable e
## item. Sem raycast, registra erro e o componente fica inerte.
func on_initialized() -> void:
	_raycast = get_node_or_null(raycast_path) as RayCast3D

	if _raycast == null:
		push_error("InteractionComponent precisa de um RayCast3D válido.")
		return

	_raycast.target_position = Vector3(0.0, 0.0, -interaction_distance)
	_raycast.collision_mask = PhysicsLayers.mask_for([&"interactable", &"item"])
	_raycast.enabled = true


## Atualiza o foco de interação e despacha a intenção do frame. Emite
## EventBus.interaction_focus_changed apenas quando o foco muda. Se houver
## interact_pressed, chama interact(); senão, se interact_held e o alvo suportar,
## chama interact_hold(). Alvo nulo encerra sem erro.
func evaluate() -> void:
	if not is_initialized or _raycast == null:
		return

	var new_focus := _find_focus()

	if new_focus != _focus:
		_focus = new_focus
		context.interaction_target = _focus
		EventBus.interaction_focus_changed.emit(_focus)

	if _focus == null:
		return

	var state := context.input_state

	if state.interact_pressed and _focus.has_method(&"interact"):
		_focus.interact(character)
	elif state.interact_held and _focus.has_method(&"interact_hold"):
		_focus.interact_hold(character, get_physics_process_delta_time())


## Retorna o alvo de foco atual, ou null quando não há interação disponível.
func get_focus() -> Node:
	return _focus


## Resolve o alvo a partir da colisão do raycast, aceitando o próprio collider ou
## seu pai (para interativos cujo colisor é filho). Retorna null se não houver
## colisão ou se o candidato não expõe interact/interact_hold.
func _find_focus() -> Node:
	if not _raycast.is_colliding():
		return null

	var collider := _raycast.get_collider() as Node

	if collider == null:
		return null

	if _is_interactable(collider):
		return collider

	var parent: Node = collider.get_parent()

	if parent != null and _is_interactable(parent):
		return parent

	return null


## Retorna true se o candidato implementa o contrato de interação por duck
## typing (interact ou interact_hold).
func _is_interactable(candidate: Node) -> bool:
	return (
		candidate.has_method(&"interact")
		or candidate.has_method(&"interact_hold")
	)

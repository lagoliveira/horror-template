class_name InteractionComponent
extends Component
## Focus and hold for contextual interaction (ADR-0002).
##
## Uses a RayCast3D provided by the scene and calls target methods by duck typing:
## interact(character) and, optionally, interact_hold(character, delta). Does not
## know concrete interactive types or alter global state.


@export_group("References")
## RayCast3D that defines the interaction focus direction/range.
@export var raycast_path: NodePath

@export_group("Range")
## Interaction distance applied to the raycast's target_position.
@export_range(0.1, 20.0, 0.1) var interaction_distance: float = 3.0


var _raycast: RayCast3D
var _focus: Node = null


func component_id() -> StringName:
	return &"Interaction"


## Resolves the RayCast3D, sets the range, and restricts the mask to interactable
## and item. Without a raycast, logs an error and the component stays inert.
func on_initialized() -> void:
	_raycast = get_node_or_null(raycast_path) as RayCast3D

	if _raycast == null:
		push_error("InteractionComponent needs a valid RayCast3D.")
		return

	_raycast.target_position = Vector3(0.0, 0.0, -interaction_distance)
	_raycast.collision_mask = PhysicsLayers.mask_for([&"interactable", &"item"])
	_raycast.enabled = true


## Updates the interaction focus and dispatches the frame's intent. Emits
## EventBus.interaction_focus_changed only when focus changes. If
## interact_pressed, calls interact(); otherwise, if interact_held and the target
## supports it, calls interact_hold(). A null target finishes without error.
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


## Returns the current focus target, or null when no interaction is available.
func get_focus() -> Node:
	return _focus


## Resolves the target from the raycast collision, accepting the collider itself
## or its parent (for interactives whose collider is a child). Returns null if
## there is no collision or the candidate does not expose interact/interact_hold.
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


## Returns true if the candidate implements the interaction contract by duck
## typing (interact or interact_hold).
func _is_interactable(candidate: Node) -> bool:
	return (
		candidate.has_method(&"interact")
		or candidate.has_method(&"interact_hold")
	)
